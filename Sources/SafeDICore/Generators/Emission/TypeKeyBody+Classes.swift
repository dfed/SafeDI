// Distributed under the MIT License
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all
// copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.

extension TypeKeyLayout {
	// MARK: Classes

	/// The type of a path declaration.
	func type(of value: PathValue, label readLabel: String) -> TypeDescription? {
		switch value {
		case .none:
			nil
		case let .statement(body, index):
			property(of: bodies[body].statements[index], label: readLabel)?.typeDescription
		case let .forwarded(body, label):
			parameterProperties(ofBody: body).first(where: { $0.label == label })?.typeDescription
		case let .cycleParameter(body, label):
			bodies[body].cycleParameters.first(where: { $0.label == label })?.typeDescription
		}
	}

	/// Partitions the places into classes: by what each builds and how, its reads, the shape of its body and the classes its
	/// body calls, and the form of the declaration each read resolves to.
	mutating func computeClasses() {
		let count = bodies.count
		let families = bodies.map(\.isInSendableFamily)
		var structuralKeys = [[Int]: Int]()
		var classes = [Int](repeatedly: 0, count: count)
		var parts = StructuralKeyParts()
		// A row read from the module's pass is keyed by the pass's key, unless a body this layout read itself builds
		// alike, whose key it then takes so the two can share a class: places alike start with one header.
		var readHeaders = Set<Int>()
		if !skeletonsByBody.isEmpty {
			for body in bodies.indices.dropFirst() where skeletonsByBody[body] == nil {
				if let header = structuralHeader(of: body, isInSendableFamily: families[body], parts: &parts) {
					readHeaders.insert(header)
				}
			}
		}
		for body in bodies.indices.dropFirst() {
			let keysOwnBody = skeletonsByBody[body] != nil && structuralHeader(of: body, isInSendableFamily: families[body], parts: &parts).map(readHeaders.contains) == true
			let key = structuralKey(of: body, isInSendableFamily: families[body], parts: &parts, readsSkeleton: !keysOwnBody)
			classes[body] = structuralKeys[key] ?? {
				let id = structuralKeys.count + 1
				structuralKeys[key] = id
				return id
			}()
		}
		var refined = refine(classes)
		// Places alike in every other way are one class only where each read resolves to declarations of one form, or none.
		var groupsByClass = [Int: [FormGroup]]()
		var groupedClasses = [[Int]: Int]()
		var classesWithForms = [Int](repeatedly: 0, count: count)
		for body in bodies.indices.dropFirst() {
			// A read a place written as text lists (`AliasPlaceRecord.listedReads`) shares only where its declaration spells
			// one type at every member (`everyReadChecks`), so a read that resolves to nothing at one place and to a
			// declaration at another, as a seam call passes `nil` beneath the value it builds and the value beside it, keeps
			// the places apart: `nil` is no form that joins another there. A read of a variant of the per-type plan of the
			// root's cycles, whose function takes only the parameters its record lists (`CycleVariantRecord.parameters`),
			// that it takes none of and that resolves to nothing at the variant, keeps the variant apart from a place of its
			// type that is no variant and whose read resolves to a declaration, as a seam's deferred parameter answers the
			// type built outside the cycle while the cycle builds it again beneath its own declaration: no parameter could
			// hand the variant that declaration. Variants of one function still join, whichever declaration each resolves
			// to. Any other read resolving to nothing joins any form, which the class's function takes as a parameter.
			var labelsListedByText = Set<String>()
			for statement in bodies[body].statements {
				if case let .alias(record) = statement {
					labelsListedByText.formUnion(record.listedReads.map(\.label))
				}
			}
			// A loop, not a closure: a closure in a mutating function copies the whole layout each time it is made.
			let isVariant = variantBodies.contains(body)
			var forms = [String?]()
			var variantReadsNothing = [Bool]()
			forms.reserveCapacity(reads[body].count)
			variantReadsNothing.reserveCapacity(reads[body].count)
			for label in reads[body] {
				let form = type(of: resolution(of: label, atPlace: body), label: label)?.unwrapped.asSource
				forms.append(form ?? (labelsListedByText.contains(label) ? "" : nil))
				variantReadsNothing.append(isVariant && form == nil && !bodies[body].cycleParameterLabels.contains(label))
			}
			var groups = groupsByClass[refined[body], default: []]
			var groupIndex = groups.firstIndex { group in
				group.admits(forms: forms, isVariant: isVariant, variantReadsNothing: variantReadsNothing)
			}
			if let existing = groupIndex {
				groups[existing].add(forms: forms, isVariant: isVariant, variantReadsNothing: variantReadsNothing)
			} else {
				groupIndex = groups.count
				groups.append(FormGroup(forms: forms, isVariant: isVariant, variantReadsNothing: variantReadsNothing))
			}
			groupsByClass[refined[body]] = groups
			let key = [refined[body], groupIndex ?? 0]
			classesWithForms[body] = groupedClasses[key] ?? {
				let id = groupedClasses.count + 1
				groupedClasses[key] = id
				return id
			}()
		}
		refined = refine(classesWithForms)
		// Classes are numbered in the order the walk first reaches a member.
		var numbering = [Int: Int]()
		classByBody = [Int](repeatedly: 0, count: count)
		membersByClass = [[]]
		for body in bodies.indices.dropFirst() {
			let id = numbering[refined[body]] ?? {
				let id = membersByClass.count
				numbering[refined[body]] = id
				membersByClass.append([])
				return id
			}()
			classByBody[body] = id
			membersByClass[id].append(body)
		}
		// Every lookup in a class's body asks whether its function is handed a label, so each class's labels are kept once.
		// A loop rather than nested closures, which in this mutating method copied the whole layout for every class.
		var parameterLabelsByClass = [Set<String>]()
		parameterLabelsByClass.reserveCapacity(membersByClass.count)
		for members in membersByClass {
			if let first = members.first {
				parameterLabelsByClass.append(Set(parameterProperties(ofBody: first).map(\.label)))
			} else {
				parameterLabelsByClass.append([])
			}
		}
		self.parameterLabelsByClass = parameterLabelsByClass
	}

	/// The properties `body`'s function is handed: a place's (`BuiltPlaceRecord.parameterProperties`), or the parameters of
	/// a function a place written as text declares; none for the root's.
	func parameterProperties(ofBody body: Int) -> [Property] {
		bodies[body].record?.parameterProperties ?? bodies[body].callingFunction?.parameters ?? []
	}

	/// The id of the first part of `body`'s structural key, what it builds and how, or `nil` for a body with no record.
	func structuralHeader(of body: Int, isInSendableFamily: Bool, parts: inout StructuralKeyParts) -> Int? {
		structuralHeaderPart(of: body, isInSendableFamily: isInSendableFamily).map { parts.id(of: $0) }
	}

	/// The first part of `body`'s structural key, what it builds and how, or `nil` for a body with no record.
	func structuralHeaderPart(of body: Int, isInSendableFamily: Bool) -> StructuralKeyParts.Part? {
		guard let record = bodies[body].record else { return nil }
		return .header(
			concreteType: record.concreteType.asSource,
			callee: record.target.callee,
			isExtension: record.isExtension,
			lineEnd: record.lineEnd,
			isInSendableFamily: isInSendableFamily,
			forwardedProperties: record.forwardedProperties.map(\.asSource),
			reads: reads[body],
		)
	}

	func structuralKey(of body: Int, isInSendableFamily: Bool, parts: inout StructuralKeyParts, keysVariantParameters: Bool = true, readsSkeleton: Bool = true) -> [Int] {
		if readsSkeleton, let skeleton = skeletonsByBody[body] {
			return [parts.id(of: .text("row|\(isInSendableFamily)|\(skeleton.structuralKey)"))]
		}
		guard let record = bodies[body].record, let header = structuralHeader(of: body, isInSendableFamily: isInSendableFamily, parts: &parts) else {
			// A function a place written as text declares is told apart by what its declaration spells and by its statements,
			// its call the last. It is a local of its place's statement, never a row.
			guard let function = bodies[body].callingFunction else { return [] }
			var key = [parts.id(of: .callingFunction(
				name: function.name,
				isSendable: isInSendableFamily,
				// The parameters its declaration spells: those its binding hands it too (`CallingFunction.passedParameters`), which
				// differ between bodies that write one member's `_received` function, as one below the root takes values of its
				// body the root's captures.
				parameters: (function.parameters + function.passedParameters).map(\.asSource),
				typesDeclaredEscaping: function.typesDeclaredEscaping.map(\.asSource).sorted(),
				returnType: function.returnType.asSource,
			))]
			appendStatementParts(ofBody: body, to: &key, parts: &parts)
			return key
		}
		// No place's own record begins its function with a statement (`BuiltPlaceRecord.leadingStatement`): each record that
		// does is the call of an alias written where its place is (`InPlaceCall`), whose shape keys it
		// (`inPlaceCallShape(_:)`).
		var key = [header]
		// A place that writes another's leading line, or leaves its own out, spells other text before it.
		if record.leadingLineBefore != nil || record.omitsTargetLeadingLine {
			key.append(parts.id(of: .text("leadingLine|\(record.leadingLine ?? "")")))
		}
		// A function that returns the property's type spells it, and erases in its body.
		if record.returnsPropertyType {
			key.append(parts.id(of: .text("returns|\(record.property.typeDescription.asSource)|\(record.isErased)")))
		}
		// A function that writes `return` before a lone value is another function's text.
		if record.functionAlwaysWritesReturn {
			key.append(parts.id(of: .text("writesReturn")))
		}
		for argument in record.arguments {
			key.append(parts.id(of: .argument(argumentLabel: argument.argumentLabel, label: argument.label, property: argument.property.asSource)))
		}
		for shape in record.constructionShape(shapes: &parts) {
			key.append(parts.id(of: .text(shape)))
		}
		// A place's own passed arguments are its function's parameters: only their names and types tell places apart, since
		// each call hands its own values, which the caller's key holds.
		for argument in record.passedArguments {
			key.append(parts.id(of: .parameter(name: argument.parameterName, type: argument.type.asSource)))
		}
		// A variant of the per-type plan takes a parameter per label its body's answers declare (`CycleVariantRecord.parameters`):
		// two variants of one declaration answered apart take other parameters, so they are no class of one, whose outcomes
		// one member decides (`computeOutcomes`). So does a place of the plan's root that takes a variant's parameters, where
		// it enters the cycle as today's tree's function the cycle closes on (`NodeRecords`' `entryParameters`), which is one
		// class with the variant of its type.
		if keysVariantParameters, variantBodies.contains(body) || !variants.isEmpty {
			for parameter in bodies[body].cycleParameters {
				key.append(parts.id(of: .variantParameter(parameter.asSource)))
			}
		}
		appendStatementParts(ofBody: body, to: &key, parts: &parts)
		return key
	}

	/// Appends the parts of `body`'s statements to `key`.
	func appendStatementParts(ofBody body: Int, to key: inout [Int], parts: inout StructuralKeyParts) {
		for (index, statement) in bodies[body].statements.enumerated() {
			key.append(parts.id(of: statementPart(statement, parts: &parts)))
			// A statement that reads its value apart inside `@Sendable` functions reads it as the functions around it are
			// decorated, which a second reading keys (`decoratedVariants`).
			if decoratedVariants != nil, case let .alias(record) = statement, record.textInsideSendableFunctions != nil {
				key.append(parts.id(of: .text("insideDecorated|\(bodies[body].isInsideDecoratedFunction)")))
			}
			let passedArguments = passedArguments(ofStatementAt: index, inBody: body)
			key.append(parts.id(of: .passedArgumentCount(passedArguments.count)))
			if case .closer = statement {
				for argument in passedArguments {
					key.append(parts.id(of: argument.closerPart(parts: &parts)))
				}
			} else {
				for argument in passedArguments {
					key.append(parts.id(of: argument.part(parts: &parts)))
				}
			}
		}
	}

	func statementPart(_ statement: Statement, parts: inout StructuralKeyParts) -> StructuralKeyParts.Part {
		switch statement {
		case let .built(child):
			guard let record = bodies[child].record else { return .text("") }
			return .call(property: record.property.asSource, isErased: callErases(record.isErased, theFunctionOf: child), isExtension: record.isExtension, rebindsRenameAs: nil, declaresOnlyItsFunction: record.declaresOnlyItsFunction, triedFirst: record.wrapperValueTriedFirst)
		case let .closer(record, target):
			return .call(property: record.property.asSource, isErased: callErases(record.isErased, theFunctionOf: target), isExtension: record.isExtension, rebindsRenameAs: record.rebindsRenameAs?.asSource, declaresOnlyItsFunction: false, triedFirst: record.wrapperValueTriedFirst == nil && record.knownFirst == nil && record.notHeldName == nil && record.heldNames.isEmpty && record.reentryParameters == nil && record.nilWhileHeld.isEmpty ? nil : ([record.wrapperValueTriedFirst, record.knownFirst, record.notHeldName].map { $0 ?? "" } + record.heldNames + [record.reentryArguments, record.reentryParameters ?? "", record.nilWhileHeld.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined()]).joined(separator: "|"))
		case let .function(record, function):
			return .functionStatement(
				property: record.property.asSource,
				functionName: bodies[function].callingFunction?.name ?? "",
				reads: record.listedReads.map { "\($0.label):\($0.property.asSource)" },
				binding: Self.spelledBinding(ofFunctionOf: record),
			)
		case let .inline(record):
			let arguments = record.arguments.map { "\($0.argumentLabel):\($0.label):\($0.property.asSource)" }.joined(separator: ",")
			return .text("inline|\(record.property.asSource)|\(record.concreteType.asSource)|\(record.target.callee)|\(record.isErased)|\(record.isExtension)|\(record.lineEnd)|\(arguments)|\(record.constructionShape(shapes: &parts).joined(separator: ";"))")
		case let .alias(record):
			// A read the call passes `nil` is another statement than one it passes a value: the path key writes each where its
			// place is, so two places whose reads differ only there are no class of one.
			let reads = record.listedReads.map { "\($0.label):\($0.property.asSource)\($0.source == .nil ? ":nil" : "")" }.joined(separator: ",")
			// Two renames of one text read their value apart where one reads it only if available: the type they read
			// differs, so the places are no class of one.
			guard let call = record.call else { return .text("alias|\(record.text)|\(record.textInsideSendableFunctions ?? "")|\(record.textReadingNonOptionalWrapper ?? "")|\(record.textReadingValue ?? "")|\(record.textReadingOptionalValue ?? "")|\(record.textReadingOptionalWrapper ?? "")|\(reads)|\(record.readsOnlyIfAvailable)") }
			return .text("alias|\(inPlaceCallShape(call))|\(reads)|\(record.readsOnlyIfAvailable)")
		}
	}

	/// What tells two calls written where their places are apart: everything the engine spells them from, never their text.
	func inPlaceCallShape(_ call: InPlaceCall) -> String {
		let record = call.record
		var shape = [
			// The property's form, which decides the wrapper the call is bound in (`bindingOfInPlaceCall(of:)`).
			"\(record.property.propertyType)",
			record.property.asSource,
			record.concreteType.asSource,
			record.target.callee,
			"\(record.isErased)",
			// Whether the function returns the property's type, which decides its return type and where it erases
			// (`spelledInPlace(_:inClass:at:)`).
			"\(record.returnsPropertyType)",
			"\(record.isExtension)",
			"\(record.isSendable)",
			record.functionName,
			record.lineEnd,
			record.typesDeclaredEscaping.map(\.asSource).sorted().joined(separator: ","),
			record.leadingStatement.map { "\($0)" } ?? "",
			// The values the call is forwarded, which its function takes as parameters.
			record.forwardedProperties.map(\.asSource).joined(separator: ","),
		]
		for (position, argument) in record.arguments.enumerated() {
			shape.append("argument|\(argument.argumentLabel)|\(argument.label)|\(argument.property.asSource)|\(record.argumentValues[position].map { "\($0)" } ?? "")")
		}
		// A rebinding of a member of a loop of builders spells nothing of its own here: every member of the class must spell
		// it alike, or none is laid out (`spelledRebinding(_:inClass:at:)`).
		shape.append("before|\(call.statementsBeforeLeadingStatement.map { $0.spelled() }.joined())")
		shape.append("after|\(call.statementsAfterLeadingStatement.map { $0.spelled() }.joined())")
		return shape.joined(separator: ";")
	}

	/// `classes` refined until alike places' bodies call alike places: a place's class joins the classes its body's calls
	/// reach, and a function a place written as text declares joins the classes of the declarations its reads resolve to,
	/// since each member is spelled at its own statement and reads what is visible there: two types that declare one loop
	/// each declare a `_received` function alike in name and shape, which reads its own type's declarations. Each pass
	/// refines the last, since a body's key starts with its class, so the count of classes grows with every pass that
	/// changes the partition and the passes end within one per body.
	func refine(_ classes: [Int]) -> [Int] {
		var previousCount = Set(classes.dropFirst()).count
		var next = refinementPass(of: classes)
		while next.count != previousCount {
			previousCount = next.count
			next = refinementPass(of: next.classes)
		}
		return next.classes
	}

	/// One pass of `refine`: each place's class is joined by the classes its body's calls reach, with the count of classes.
	func refinementPass(of previous: [Int]) -> (classes: [Int], count: Int) {
		var interned = [[Int]: Int]()
		var next = [Int](repeatedly: 0, count: bodies.count)
		for body in bodies.indices.dropFirst() {
			var key = [previous[body]]
			for statement in bodies[body].statements {
				switch statement {
				case let .built(child),
				     let .function(_, child):
					key.append(previous[child])
				case let .closer(_, target):
					key.append(previous[target])
				case .inline, .alias:
					key.append(0)
				}
			}
			// A read that resolves to a forwarded property or a cycle parameter is left to the outcomes, which refuse a class
			// whose members' reads resolve otherwise (`computeOutcomes`).
			for (position, label) in reads[body].enumerated() where bodies[body].callingFunction != nil {
				if case let .statement(declaringBody, index) = resolution(of: label, atPlace: body) {
					key.append(contentsOf: [position, previous[declaringBody], index])
				}
			}
			next[body] = interned[key] ?? {
				let id = interned.count + 1
				interned[key] = id
				return id
			}()
		}
		return (next, interned.count)
	}
}

/// The forms the members of one group of places read, each read's position by position, with whether a variant of the
/// per-type plan reads nothing there and whether a place that is no variant reads a declaration there, which the two
/// keep apart (`computeClasses`).
private struct FormGroup {
	init(forms: [String?], isVariant: Bool, variantReadsNothing: [Bool]) {
		self.forms = forms
		self.variantReadsNothing = variantReadsNothing
		placeReadsDeclaration = forms.map { !isVariant && $0 != nil }
	}

	func admits(forms otherForms: [String?], isVariant: Bool, variantReadsNothing otherVariantReadsNothing: [Bool]) -> Bool {
		for index in forms.indices {
			let form = forms[index]
			let otherForm = otherForms[index]
			guard form == nil || otherForm == nil || form == otherForm,
			      !(otherVariantReadsNothing[index] && placeReadsDeclaration[index]),
			      !(variantReadsNothing[index] && !isVariant && otherForm != nil)
			else { return false }
		}
		return true
	}

	mutating func add(forms otherForms: [String?], isVariant: Bool, variantReadsNothing otherVariantReadsNothing: [Bool]) {
		for index in forms.indices {
			forms[index] = forms[index] ?? otherForms[index]
			variantReadsNothing[index] = variantReadsNothing[index] || otherVariantReadsNothing[index]
			placeReadsDeclaration[index] = placeReadsDeclaration[index] || !isVariant && otherForms[index] != nil
		}
	}

	private var forms: [String?]
	private var variantReadsNothing: [Bool]
	private var placeReadsDeclaration: [Bool]
}
