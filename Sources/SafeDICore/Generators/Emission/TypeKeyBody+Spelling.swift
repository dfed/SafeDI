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
	// MARK: Decorators and names

	mutating func computeDecoratorsAndNames() {
		let classCount = membersByClass.count
		isDecorated = membersByClass.indices.map { owner in
			owner != 0 && membersByClass[owner].contains { bodies[$0].record?.isSendable == true }
		}
		// A function a `@Sendable` function declared beneath it calls is captured by that function, so it is `@Sendable` too.
		var changed = true
		while changed {
			changed = false
			for owner in 1..<max(classCount, 1) where !isDecorated[owner] {
				let decorated = callSitesByClass[owner].contains { site in
					var current = site.owner
					while current != 0, current != placementOwner[owner] {
						if isDecorated[current] {
							return true
						}
						current = placementOwner[current]
					}
					return false
				}
				if decorated {
					isDecorated[owner] = true
					changed = true
				}
			}
		}
		decorateLeafDescendants()
		// A function's parameters are declarations of its body, where a function or a local of a parameter's name would be
		// hidden by it, or hide it: every name the layout claims is apart from every parameter a call hands.
		var namesEveryBodyAvoids = namesInScope
		for owner in membersByClass.indices {
			namesEveryBodyAvoids.formUnion(representative(of: owner)?.passedArguments.map(\.parameterName) ?? [])
		}
		namesEveryBodyAvoids.formUnion(leafDescendantReservedNames())
		// Each function is named by the body that declares it, as the tree names each body's functions: apart from the
		// functions that body declares, and from each function declared further out that a call in or beneath the body
		// refers to, which a function of its name there would hide. So two functions of one label declared in two bodies,
		// such as a node's two variants built in their parents' bodies, keep their label's name, whichever the walk meets
		// first. Bodies are named outermost first, so a function declared further out is named before the bodies beneath
		// it reserve its name; a body's functions claim in class order. Every function is declared in the root's body but
		// where the layout nests a loop's functions as the path key does (`computePlacement()`), so only that nesting walks
		// a call's site up to the body declaring its callee. The classes beneath a leaf are declared in the root's body and
		// claimed right after the leaf, where a walk into the leaf would number them. Each name is spelled as its slot,
		// which the root's text replaces once it is spelled (`NameSlots`).
		var claimedFunctionNames = [String?](repeating: nil, count: membersByClass.count)
		var classesByDeclaringBody: [Int: [Int]] = [0: []]
		for owner in membersByClass.indices.dropFirst() {
			classesByDeclaringBody[placementOwner[owner], default: []].append(owner)
		}
		var namesHiddenInBody = [Int: Set<String>]()
		for body in classesByDeclaringBody.keys.sorted(by: { (placementDepth[$0], $0) < (placementDepth[$1], $1) }) {
			var bodyAllocator = GeneratedNameAllocator(reserving: namesEveryBodyAvoids.union(namesHiddenInBody[body] ?? []))
			for owner in body == 0 ? Array(membersByClass.indices) : classesByDeclaringBody[body] ?? [] {
				if owner != 0, placementOwner[owner] == body, let representative = representative(of: owner) {
					let name = bodyAllocator.claim(ScopeGenerator.functionName(toBuildPropertyNamed: representative.property.label))
					claimedFunctionNames[owner] = name
					for site in callSitesByClass[owner] {
						var current = site.owner
						while current != body, current != 0 {
							namesHiddenInBody[current, default: []].insert(name)
							current = placementOwner[current]
						}
					}
				}
				guard body == 0 else { continue }
				for descendant in leafDescendantsFollowing(owner) {
					leafDescendants[descendant].functionName = bodyAllocator.claim(prelaidRows?.classes[leafDescendants[descendant].passClass].functionBaseName ?? "")
				}
			}
		}
		functionNames = []
		functionNameSlots = []
		for (owner, name) in claimedFunctionNames.enumerated() {
			functionNames.append(name.map { slot(naming: $0, role: .functionName(ofClass: owner)) } ?? "")
			functionNameSlots.append(name == nil ? -1 : slotNames.count - 1)
		}
		var allocator = GeneratedNameAllocator(reserving: namesEveryBodyAvoids.union(claimedFunctionNames.compactMap(\.self)).union(leafDescendants.map(\.functionName)))
		// Each call names its locals after the function it calls and the parameter, apart from every other call's.
		for owner in membersByClass.indices {
			for (index, statement) in statements(ofClass: owner).enumerated() {
				guard let callee = calleeClass(of: statement) else { continue }
				for argument in passedArguments(ofStatementAt: index, inBody: owner == 0 ? 0 : membersByClass[owner][0]) where argument.bindsBeforeCall {
					let site = CallSite(owner: owner, index: index)
					boundArgumentNames[site, default: [:]][argument.parameterName] = slot(naming: allocator.claim("\(claimedFunctionNames[callee] ?? "")__\(argument.parameterName)".spelledAsJoinedIdentifier), role: .boundLocal(site, parameter: argument.parameterName))
					boundArgumentSlots[site, default: [:]][argument.parameterName] = slotNames.count - 1
				}
			}
		}
	}

	/// The slot of `name`, which the root's text replaces with `name` once it is spelled, and which names what `role` says.
	private mutating func slot(naming name: String, role: SlotRole) -> String {
		slotNames.append(name)
		slotRoles.append(role)
		guard spellsNamesAsSlots else { return name }
		return NameSlots.slot(slotNames.count - 1)
	}

	/// The class whose function `statement` calls, or `nil` for a statement that calls none.
	func calleeClass(of statement: Statement) -> Int? {
		switch statement {
		case let .built(child):
			classByBody[child]
		case let .closer(_, target):
			classByBody[target]
		case .inline,
		     .alias:
			nil
		}
	}

	/// The text of `owner`'s function, `code`, with each slot numbered within the text and said of the function's own body
	/// (`FunctionSlotRole`), so that the text is the same in every layout of the same body, whatever names its world
	/// claims; `nil` where the text names what its body does not say of itself.
	func prelaidText(ofClass owner: Int, _ code: GeneratedCode) -> PrelaidFunctionText? {
		var calleeStatements = [Int: Int]()
		for (index, statement) in statements(ofClass: owner).enumerated().reversed() {
			if let callee = calleeClass(of: statement) {
				calleeStatements[callee] = index
			}
		}
		var localSlots = [Int: Int]()
		var roles = [FunctionSlotRole]()
		var namesOutsideBody = false
		let text = NameSlots.replacingSlots(in: code.spelled()) { slot in
			if let local = localSlots[slot] {
				return NameSlots.slot(local)
			}
			let role: FunctionSlotRole
			switch slotRoles[slot] {
			case let .functionName(ofClass: named) where named == owner:
				role = .ownName
			case let .functionName(ofClass: named):
				guard let statement = calleeStatements[named] else {
					namesOutsideBody = true
					return ""
				}
				role = .calleeName(statement: statement)
			case let .boundLocal(site, parameter):
				guard site.owner == owner else {
					namesOutsideBody = true
					return ""
				}
				role = .boundLocal(statement: site.index, parameter: parameter)
			}
			localSlots[slot] = roles.count
			roles.append(role)
			return NameSlots.slot(roles.count - 1)
		}
		guard !namesOutsideBody else { return nil }
		return PrelaidFunctionText(text: text, roles: roles)
	}

	/// `text`, a function's text laid out for a body `owner`'s function has, with each of its slots the slot of the name
	/// this layout claims for what the slot's role names.
	func replayingNames(of text: PrelaidFunctionText, inClass owner: Int) -> GeneratedCode {
		let ownStatements = statements(ofClass: owner)
		let slots = text.roles.map { role in
			switch role {
			case .ownName:
				functionNameSlots[owner]
			case let .calleeName(statement):
				calleeClass(of: ownStatements[statement]).map { functionNameSlots[$0] } ?? -1
			case let .boundLocal(statement, parameter):
				boundArgumentSlots[CallSite(owner: owner, index: statement)]?[parameter] ?? -1
			}
		}
		return .text(NameSlots.replacingSlots(in: text.text) { NameSlots.slot(slots[$0]) })
	}

	// MARK: Spelling

	mutating func spelledRootStatements(indentation: String = TypeKeyBody.rootStatementIndentation) -> [GeneratedCode]? {
		var functionCode = [GeneratedCode](repeating: .empty, count: membersByClass.count)
		let classesByDepth = membersByClass.indices.dropFirst().sorted { placementDepth[$0] > placementDepth[$1] }
		// A class whose body declares a function of another class holds that function's text, which is no row's own.
		var declaresFunctionInside = Set<Int>()
		for site in hoistedFunctions.keys {
			declaresFunctionInside.insert(site.owner)
		}
		for site in attachedFunction.keys {
			declaresFunctionInside.insert(site.owner)
		}
		for owner in classesByDepth {
			let row = !spellsNamesAsSlots || declaresFunctionInside.contains(owner) ? nil : representative(of: owner)?.row
			let key = row.map { RowTextKey(row: $0, isSendable: isDecorated[owner], parameters: parameterSignature(ofClass: owner)) }
			if let key, rowsSpelledElsewhere.contains(key.row) {
				// Another layout spells the row's function; this one names what its slots name (`RowReference`).
				functionCode[owner] = .text(NameSlots.rowReference(rowReferences.count))
				rowReferences.append(rowReference(ofClass: owner, key: key))
			} else {
				guard let code = spelledFunction(ofClass: owner, functionCode: functionCode) else { return nil }
				functionCode[owner] = code
				if let key, let prelaid = prelaidText(ofClass: owner, code) {
					// The class's members build one text, so each member's row takes it, never only the representative's: which
					// member is first follows the module's row order, and a world names the row it reaches.
					let text = prelaid.withoutEmptyLines
					for member in membersByClass[owner] {
						guard let memberRow = bodies[member].record?.row else { continue }
						rowTexts[RowTextKey(row: memberRow, isSendable: key.isSendable, parameters: key.parameters)] = text
					}
					functionCode[owner] = replayingNames(of: prelaid, inClass: owner)
				}
			}
		}
		// The module's pass of rows keeps only its functions' text: its root's calls are no world's.
		guard !isModulePass else { return [] }
		leafDescendantFunctionCode = []
		for descendant in leafDescendants.indices {
			guard let reference = leafDescendantReference(descendant) else { return nil }
			leafDescendantFunctionCode.append(.text(NameSlots.rowReference(rowReferences.count)))
			rowReferences.append(reference)
		}
		guard spellsNamesAsSlots else { return spelledStatements(ofClass: 0, indentation: indentation, functionCode: functionCode) }
		return spelledStatements(ofClass: 0, indentation: indentation, functionCode: functionCode).map { statements in
			statements.map { .text(NameSlots.replacingSlots(in: $0.spelled(), with: slotNames)) }
		}
	}

	/// The function of `owner`, a class with a representative, spelled with its names as slots, or `nil` where it is not
	/// spelled.
	private func spelledFunction(ofClass owner: Int, functionCode: [GeneratedCode]) -> GeneratedCode? {
		guard let representative = representative(of: owner),
		      let body = spelledStatements(ofClass: owner, indentation: ScopeGenerator.standardIndent, functionCode: functionCode),
		      let argumentValues = spelledArgumentValues(representative.arguments, replacedAt: representative.argumentValues, inClass: owner, before: statements(ofClass: owner).count, sourceAtMember: { member, position in bodies[member].record?.arguments[position].source })
		else { return nil }
		let arguments = Self.labeled(argumentValues, of: representative.arguments)
		var parameters = representative.forwardedProperties
		var typesDeclaredEscaping = representative.typesDeclaredEscaping
		for label in reads[membersByClass[owner][0]] where outcomes[owner][label] == .passed {
			guard let parameterType = parameterTypes[owner][label] else { return nil }
			parameters.append(Property(label: label, typeDescription: parameterType))
			if parameterType.isClosure {
				typesDeclaredEscaping.insert(parameterType)
			}
		}
		for argument in representative.passedArguments {
			parameters.append(Property(label: argument.parameterName, typeDescription: argument.type))
			if argument.type.isClosure {
				typesDeclaredEscaping.insert(argument.type)
			}
		}
		// A function that returns a type of its own erases an erased place's value itself, so its calls do not
		// (`callErases`, `spelledCall`).
		let functionReturnType = representative.functionReturnType ?? (representative.returnsPropertyType ? representative.property.typeDescription.asInstantiatedTypeSpelledAsDeclared : nil)
		var value = Expression.construction(representative.target, arguments: arguments)
		if let functionReturnType {
			value = value.erased(to: functionReturnType, where: representative.isErased)
		}
		if !representative.alternatives.isEmpty || representative.constructionValue != nil {
			let end = statements(ofClass: owner).count
			let argumentValuesAsRead: (Set<Int>) -> [String]? = { positions in
				self.spelledArgumentValues(representative.arguments, replacedAt: representative.argumentValues.filter { !positions.contains($0.key) }, inClass: owner, before: end, sourceAtMember: { member, position in self.bodies[member].record?.arguments[position].source })
			}
			guard let construction = spelledConstruction(of: representative, call: value.spelled, argumentValues: argumentValues, argumentValuesAsRead: argumentValuesAsRead, inClass: owner, before: end) else { return nil }
			value = .spelledConstruction(construction)
		}
		var builderBody = BuilderBody(statements: body)
		builderBody.alwaysWritesReturn = representative.functionAlwaysWritesReturn
		return BuilderNode(
			name: functionNames[owner],
			isSendable: isDecorated[owner],
			parameters: parameters,
			typesDeclaredEscaping: typesDeclaredEscaping,
			returnType: functionReturnType ?? representative.concreteType,
			body: builderBody,
			value: value,
			lineEnd: representative.lineEnd,
		).spelled(after: representative.target.leadingLine.map { "\($0)\n" } ?? "")
	}

	/// What a row's function text depends on beyond its row and its mark, in `owner`'s layout: the labels it takes and
	/// their types, then each statement's callee's, so that two layouts that agree on it spell the row's function alike.
	func parameterSignature(ofClass owner: Int) -> [String] {
		func passed(_ owner: Int) -> String {
			reads[membersByClass[owner][0]].filter { outcomes[owner][$0] == .passed }.map { "\($0): \(parameterTypes[owner][$0]?.asSource ?? "")" }.joined(separator: ", ")
		}
		// A label the function does not take is spelled as the root's declaration it captures, or `nil`.
		let unpassed = reads[membersByClass[owner][0]].compactMap { label -> String? in
			switch outcomes[owner][label] {
			case .passed?: nil
			case .captured?: "\(label)="
			case .none?, nil: "\(label)~"
			}
		}.joined(separator: ", ")
		// What a leaf's callees take is the pass's, which names them alike.
		if let skeleton = leafSkeleton(ofClass: owner), let parameters = prelaidRows?.classes[skeleton.passClass].parameters {
			return [passed(owner), unpassed] + parameters.dropFirst(2)
		}
		return [passed(owner), unpassed] + statements(ofClass: owner).map { statement in calleeClass(of: statement).map(passed) ?? "" }
	}

	/// The names `owner`'s function's text can hold, by their roles (`FunctionSlotRole`), where its text is `key`'s.
	private func rowReference(ofClass owner: Int, key: RowTextKey) -> RowReference {
		func name(ofSlot slot: Int) -> String? {
			slot < 0 ? nil : slotNames[slot]
		}
		if let skeleton = leafSkeleton(ofClass: owner) {
			return RowReference(
				key: key,
				ownName: name(ofSlot: functionNameSlots[owner]),
				calleeNames: (prelaidRows?.classes[skeleton.passClass].calleeClasses ?? []).map { $0.flatMap { leafDescendantByPassClass[$0] }.map { leafDescendants[$0].functionName } },
				boundLocals: [:],
			)
		}
		var boundLocals = [Int: [String: String]]()
		let ownStatements = statements(ofClass: owner)
		for index in ownStatements.indices {
			if let slots = boundArgumentSlots[CallSite(owner: owner, index: index)] {
				boundLocals[index] = slots.mapValues { slotNames[$0] }
			}
		}
		return RowReference(
			key: key,
			ownName: name(ofSlot: functionNameSlots[owner]),
			calleeNames: ownStatements.map { statement in calleeClass(of: statement).flatMap { name(ofSlot: functionNameSlots[$0]) } },
			boundLocals: boundLocals,
		)
	}

	/// The statements of `owner`'s body, each with the functions declared before it, each indented by `indentation`.
	func spelledStatements(ofClass owner: Int, indentation: String, functionCode: [GeneratedCode]) -> [GeneratedCode]? {
		var code = [GeneratedCode]()
		for (index, statement) in statements(ofClass: owner).enumerated() where owner != 0 || index >= outerDeclarationCount {
			let site = CallSite(owner: owner, index: index)
			for function in hoistedFunctionCode(at: site, functionCode: functionCode) {
				code.append(.indented(function, by: indentation))
			}
			if let function = attachedFunction[site] {
				code.append(.indented(functionCode[function], by: indentation))
			}
			// A place that declares only its function binds nothing.
			if case let .built(child) = statement, bodies[child].record?.declaresOnlyItsFunction == true {
				continue
			}
			guard let text = spelledStatement(statement, inClass: owner, at: index) else { return nil }
			code.append(.indented(.text(text), by: indentation))
		}
		return code
	}

	func spelledStatement(_ statement: Statement, inClass owner: Int, at index: Int) -> String? {
		switch statement {
		case let .inline(record):
			guard let argumentValues = spelledArgumentValues(record.arguments, replacedAt: record.argumentValues, inClass: owner, before: index, sourceAtMember: { member, position in
				guard case let .inline(memberRecord) = bodies[member].statements[index] else { return nil }
				return memberRecord.arguments[position].source
			}) else { return nil }
			let arguments = Self.labeled(argumentValues, of: record.arguments)
			let declaration = BindingDeclaration(
				property: record.property,
				rule: .constant(
					isErased: record.isErased,
					constructedTypeIsPropertyType: record.concreteType.asSource == record.property.typeDescription.asSource,
					hasBuilderFunction: false,
					isExtension: record.isExtension,
				),
			)
			let call = Expression.construction(record.target, arguments: arguments).erased(to: record.property.typeDescription.unwrapped, where: record.isErased).spelled
			// A closure called with an argument as the place reads it belongs to a place built in a function, which binds
			// that argument; one of a place built in line is not spelled, so its body is not laid out.
			guard let value = spelledConstruction(of: record, call: call, argumentValues: argumentValues, argumentValuesAsRead: { _ in nil }, inClass: owner, before: index) else { return nil }
			let leadingLine = record.target.leadingLine.map { "\($0)\n" } ?? ""
			return "\(leadingLine)\(declaration.spelled) = \(value)\(record.lineEnd)"
		case let .built(child):
			guard let record = bodies[child].record else { return nil }
			guard !record.returnsInsteadOfBindingItsWrapper else {
				return spelledReturnInsteadOfWrapper(calling: classByBody[child], record: record, inClass: owner, at: index)
			}
			return spelledCall(of: classByBody[child], binding: record.property, isErased: callErases(record.isErased, theFunctionOf: child), isExtension: record.isExtension, inClass: owner, at: index)
		case let .closer(record, target):
			return spelledCall(of: classByBody[target], binding: record.property, rebindingRenameAs: record.rebindsRenameAs, isErased: callErases(record.isErased, theFunctionOf: target), isExtension: record.isExtension, inClass: owner, at: index)
		case let .alias(record):
			guard let call = record.call else { return record.text }
			return spelledInPlace(call, inClass: owner, at: index)
		}
	}

	/// Whether a call of `body`'s function erases what it returns into a binding that `isErased`: a function that returns
	/// the property's type has erased it already, whichever place calls it, the place it builds or one that closes a
	/// cycle on it.
	func callErases(_ isErased: Bool, theFunctionOf body: Int) -> Bool {
		isErased && !(bodies[body].record?.returnsPropertyType ?? false)
	}

	/// The text of a call written where its place is, at `index` of `owner`'s body: its builder function, then the binding
	/// of its result. Each argument is read as the declaration visible there, which the function captures, but a value the
	/// call is forwarded, which the function takes as a parameter.
	func spelledInPlace(_ call: InPlaceCall, inClass owner: Int, at index: Int) -> String? {
		let record = call.record
		guard let argumentValues = spelledArgumentValues(record.arguments, replacedAt: record.argumentValues, inClass: owner, before: index, forwardedProperties: record.forwardedProperties, sourceAtMember: { member, position in
			guard case let .alias(memberRecord) = bodies[member].statements[index], let memberCall = memberRecord.call else { return nil }
			return memberCall.record.arguments[position].source
		}) else { return nil }
		var statements = call.statementsBeforeLeadingStatement
		if let leadingStatement = record.leadingStatement {
			statements.append(.text("\(ScopeGenerator.standardIndent)\(leadingStatement.spelled)"))
		}
		statements += call.statementsAfterLeadingStatement
		var value = Expression.construction(record.target, arguments: Self.labeled(argumentValues, of: record.arguments))
		if !record.alternatives.isEmpty {
			// A closure the call tries first is called with the call's arguments, but those the alternative makes of the
			// others. No call written where its place is holds a closure called with an argument as read.
			guard let construction = spelledConstruction(of: record, call: value.spelled, argumentValues: argumentValues, argumentValuesAsRead: { _ in nil }, inClass: owner, before: index) else { return nil }
			value = .spelledConstruction(construction)
		}
		let function = SafeDICore.Statement.function(BuilderNode(
			name: record.functionName,
			isSendable: record.isSendable,
			parameters: record.forwardedProperties,
			typesDeclaredEscaping: record.typesDeclaredEscaping,
			returnType: record.concreteType,
			body: BuilderBody(statements: statements),
			value: value,
			lineEnd: record.lineEnd,
		)).spelled
		return GeneratedCode.sequence([function, Self.bindingOfInPlaceCall(of: record), .text("\n")]).spelled()
	}

	/// The binding of `record`'s property, a call written where its place is, to its builder function's result: by the rule
	/// a built place of the property's form binds it with, a wrapper of the function where the property is one.
	private static func bindingOfInPlaceCall(of record: BuiltPlaceRecord) -> GeneratedCode {
		switch record.property.propertyType {
		case .instantiator,
		     .erasedInstantiator,
		     .sendableInstantiator,
		     .sendableErasedInstantiator:
			// The wrapper hands the function the values it is forwarded, as a built place's call does (`spelledCall`).
			.text(ScopeGenerator.instantiatorDeclaration(of: record.property, isExtension: record.isExtension, isErased: record.isErased, handing: record.functionName, forwardedArguments: spreadForwardedArguments(of: record.forwardedProperties).joined(separator: ", ")))
		case .lazilyInstantiated,
		     .sendableLazilyInstantiated:
			.text("\(BindingDeclaration(property: record.property, rule: .lazilyInstantiated).spelled) = \(ScopeGenerator.lazilyInstantiatedInstantiation(of: record.property, callingFunctionNamed: record.functionName, cycleArguments: "", erasedToConcreteExistential: record.isErased))")
		case .constant:
			SafeDICore.Statement.binding(
				BindingDeclaration(
					property: record.property,
					rule: .constant(
						isErased: record.isErased,
						constructedTypeIsPropertyType: record.concreteType.asSource == record.property.typeDescription.asSource,
						hasBuilderFunction: true,
						isExtension: record.isExtension,
					),
				),
				Expression.call(function: record.functionName, arguments: "").erased(to: record.property.typeDescription.unwrapped, where: record.isErased),
				lineEnd: "",
			).spelled
		}
	}

	/// The binding of `property` to a call of `callee`'s function, made before the statement at `index` of `owner`'s body;
	/// where `rename` is set, of that rename of `property`, a member of a loop of builders, to the wrapper `property` makes.
	func spelledCall(of callee: Int, binding property: Property, rebindingRenameAs rename: Property? = nil, isErased placeIsErased: Bool, isExtension: Bool, inClass owner: Int, at index: Int) -> String? {
		guard let representative = representative(of: callee) else { return nil }
		// A function that returns a type of its own erased the value already (`spelledRootStatements`).
		let isErased = placeIsErased && representative.functionReturnType == nil
		var arguments = [String]()
		for label in reads[membersByClass[callee][0]] where outcomes[callee][label] == .passed {
			guard let parameterType = parameterTypes[callee][label],
			      let value = spelledArgument(label, passing: passedDeclaration(label, toParameterOf: callee, inClass: owner, before: index), to: parameterType)
			else { return nil }
			arguments.append("\(label.spelledAsArgumentLabel): \(value)")
		}
		// The members of `owner` hand their calls passed arguments of one shape (`structuralKey`), so its first member's
		// spell every member's.
		var bindings = ""
		for argument in passedArguments(ofStatementAt: index, inBody: owner == 0 ? 0 : membersByClass[owner][0]) {
			guard let value = spelledValuePath(argument.value, inClass: owner, before: index) else { return nil }
			if let local = boundArgumentNames[CallSite(owner: owner, index: index)]?[argument.parameterName] {
				bindings += "let \(local): \(argument.type.asSource) = \(value)\n"
				arguments.append("\(argument.parameterName.spelledAsArgumentLabel): \(local)")
			} else {
				arguments.append("\(argument.parameterName.spelledAsArgumentLabel): \(value)")
			}
		}
		return bindings + spelledCall(of: callee, binding: property, rebindingRenameAs: rename, isErased: isErased, isExtension: isExtension, handing: arguments, representative: representative)
	}

	/// The return of a place that returns what its wrapper would wrap (`BuiltPlaceRecord.returnsInsteadOfBindingItsWrapper`),
	/// at `index` of `owner`'s body, which calls `callee`'s function as the tree does: the value a lazy wrapper's function
	/// builds, or a closure that hands the function what the instantiator forwards, named `forwarded` and spread by label
	/// where it is several values. `nil` where the call would hand the function anything else, which no record spells yet.
	private func spelledReturnInsteadOfWrapper(calling callee: Int, record: BuiltPlaceRecord, inClass owner: Int, at index: Int) -> String? {
		guard let representative = representative(of: callee),
		      record.cycleParameters.isEmpty,
		      !reads[membersByClass[callee][0]].contains(where: { outcomes[callee][$0] == .passed }),
		      passedArguments(ofStatementAt: index, inBody: owner == 0 ? 0 : membersByClass[owner][0]).isEmpty
		else { return nil }
		let isErased = record.isErased && representative.functionReturnType == nil
		switch record.property.propertyType {
		case .instantiator,
		     .erasedInstantiator,
		     .sendableInstantiator,
		     .sendableErasedInstantiator:
			let isOnly = representative.forwardedProperties.count == 1
			let arguments = representative.forwardedProperties.map {
				CallArgument(label: $0.label, source: .forwardedSpread(label: $0.label, isOnly: isOnly, spreadName: "forwarded")).spelled
			}
			let builtValue = Expression.call(function: functionNames[callee], arguments: arguments.joined(separator: ", "))
				.erased(to: record.property.typeDescription.unwrapped.asInstantiatedType, where: isErased)
				.spelled
			return "return { \(arguments.isEmpty ? "_" : "forwarded") in \(builtValue) }"
		case .lazilyInstantiated,
		     .sendableLazilyInstantiated:
			return "return \(Expression.call(function: functionNames[callee], arguments: "").erased(to: record.property.typeDescription.asInstantiatedType, where: isErased).spelled)"
		case .constant:
			return nil
		}
	}

	/// The binding of `property`, or of its rename `rename` where set, to a call of `callee`'s function that hands it
	/// `arguments`.
	private func spelledCall(of callee: Int, binding property: Property, rebindingRenameAs rename: Property?, isErased: Bool, isExtension: Bool, handing arguments: [String], representative: BuiltPlaceRecord) -> String {
		let functionName = functionNames[callee]
		switch property.propertyType {
		case .instantiator,
		     .erasedInstantiator,
		     .sendableInstantiator,
		     .sendableErasedInstantiator:
			let forwardedArguments = Self.spreadForwardedArguments(of: representative.forwardedProperties)
			return ScopeGenerator.instantiatorDeclaration(
				of: property,
				isExtension: isExtension,
				isErased: isErased,
				handing: functionName,
				forwardedArguments: (forwardedArguments + arguments).joined(separator: ", "),
				onOneLine: representative.wrapsCallOnOneLine,
				declaringRename: rename,
			)
		case .lazilyInstantiated,
		     .sendableLazilyInstantiated:
			// `rename` is always `nil` here: the tree makes a rename closer only for a loop of builders, whose members are
			// instantiators (`ScopeGenerator.loopRebindingDeclaration(ofRenameOf:)` builds `instantiatorDeclaration`). A lazy
			// member that closed a loop would be a refusal, never a dropped rename.
			return "\(BindingDeclaration(property: property, rule: .lazilyInstantiated).spelled) = \(ScopeGenerator.lazilyInstantiatedInstantiation(of: property, callingFunctionNamed: functionName, cycleArguments: arguments.joined(separator: ", "), erasedToConcreteExistential: isErased, onOneLine: representative.wrapsCallOnOneLine))"
		case .constant:
			// `rename` is always `nil` here, as for a lazy wrapper above: only a loop of builders makes a rename closer.
			// A binding to a builder function's call is annotated unless its value is erased, whatever type the function
			// returns (`BindingDeclaration.AnnotationRule.constant`), so no type is compared here.
			let declaration = BindingDeclaration(
				property: property,
				rule: .constant(
					isErased: isErased,
					constructedTypeIsPropertyType: false,
					hasBuilderFunction: true,
					isExtension: isExtension,
				),
			)
			return "\(declaration.spelled) = \(Expression.call(function: functionName, arguments: arguments.joined(separator: ", ")).erased(to: property.typeDescription.unwrapped, where: isErased).spelled)"
		}
	}

	/// The arguments a wrapper's closure hands a builder function of `forwardedProperties`, spread from what it is forwarded.
	private static func spreadForwardedArguments(of forwardedProperties: [Property]) -> [String] {
		let isOnly = forwardedProperties.count == 1
		return forwardedProperties.map {
			CallArgument(label: $0.label, source: .forwardedSpread(label: $0.label, isOnly: isOnly, spreadName: "$0")).spelled
		}
	}

	/// What a call passes a parameter `label` of type `parameterType` where it passes `declaration`
	/// (`passedDeclaration(_:toParameterOf:inClass:before:)`): the declaration, `nil`, or a wrapper made of a value where
	/// the parameter takes a wrapper.
	func spelledArgument(_ label: String, passing declaration: TypeDeclaration, to parameterType: TypeDescription) -> String? {
		guard let declaredType = type(of: declaration, label: label) else {
			return parameterType.isOptional ? "nil" : nil
		}
		if declaredType == parameterType || (parameterType.isOptional && parameterType.unwrapped == declaredType) {
			return label
		} else {
			// The call is one of the function's call sites, whose declarations' types `computeParameterTypes` combined into
			// `parameterType` (`parameterType(combining:)`), so a declaration that is not the parameter's type, or its
			// unwrapped type, is the instance of the lazy wrapper the parameter takes.
			guard parameterType.unwrapped.lazilyInstantiatedInstanceType == declaredType, !declaredType.isOptional else { return nil }
			return "\(parameterType.unwrapped.asSource) { \(label) }"
		}
	}

	/// The arguments of a construction made before the statement at `index` of `owner`'s body, each read as the receiver
	/// declares it.
	/// `forwardedProperties` are the parameters of the function the values are spelled in, which a read of one of them
	/// reads by name.
	func spelledArgumentValues(_ reads: [PlaceRead], replacedAt replacements: [Int: ValuePath], inClass owner: Int, before index: Int, forwardedProperties: [Property] = [], sourceAtMember: (Int, Int) -> ArgumentSource?) -> [String]? {
		var values = [String]()
		let members = owner == 0 ? [0] : membersByClass[owner]
		for (position, read) in reads.enumerated() {
			let value: String
			if forwardedProperties.contains(read.property) {
				// The read is of the forwarded property itself, which the parameter declares. A read of another form of its
				// label, such as its instance or its optional, is spelled from its declaration as any other read is.
				value = read.label
			} else if let path = replacements[position] {
				guard let spelled = spelledValuePath(path, inClass: owner, before: index) else { return nil }
				value = spelled
			} else if members.allSatisfy({ sourceAtMember($0, position) == .nil }) {
				value = "nil"
			} else {
				let declaration = typeLookUp(read.label, inClass: owner, before: index)
				if let declaredType = type(of: declaration, label: read.label) {
					// A rename bound as an optional lazy wrapper offers no instance, so a read of the instance is passed `nil`.
					if !bindsOptionalLazyWrapperRename(declaration, whoseInstanceIsReadBy: read), let spelled = Self.spelledRead(read, declaredAs: declaredType) {
						value = spelled
					} else {
						// A read only if available that the declaration found cannot serve (another type, or an instantiator of
						// the read's type) is passed `nil`, as the tree passes a receive whose nearest declaration provides no
						// form it reads (`NearestDeclarations.resolvingBinding(of:)`). A required read of an optional meets no such
						// declaration: the graph is the hidden-receive error before anything is laid out
						// (`SafeDIToolNodeRecordsOptionalParameterTests`' `generate_throwsHiddenError_…` cells).
						guard read.property.typeDescription.isOptional else { return nil }
						value = "nil"
					}
				} else {
					value = "nil"
				}
			}
			values.append(value)
		}
		return values
	}

	/// `values`, each after the argument label of its read, as a call's argument list.
	static func labeled(_ values: [String], of reads: [PlaceRead]) -> String {
		zip(reads, values).map { "\($0.argumentLabel.spelledAsArgumentLabel): \($1)" }.joined(separator: ", ")
	}

	/// How `read` reads a declaration of its label typed `declaredType`: the declaration itself, or its lazy wrapper's
	/// instance; `nil` where it reads it in neither way.
	static func spelledRead(_ read: PlaceRead, declaredAs declaredType: TypeDescription) -> String? {
		let receivedType = read.property.typeDescription
		if receivedType == declaredType || (receivedType.isOptional && receivedType.unwrapped == declaredType) {
			return read.label
		} else if let instanceType = declaredType.lazilyInstantiatedInstanceType, !declaredType.isOptional, receivedType.unwrapped == instanceType || receivedType == instanceType {
			return "\(read.label).\(Dependency.lazilyInstantiatedInstancePropertyName)"
		} else {
			guard let instanceType = declaredType.lazilyInstantiatedInstanceType, declaredType.isOptional, receivedType.isOptional, receivedType == instanceType else { return nil }
			return "\(read.label)?.\(Dependency.lazilyInstantiatedInstancePropertyName)"
		}
	}
}
