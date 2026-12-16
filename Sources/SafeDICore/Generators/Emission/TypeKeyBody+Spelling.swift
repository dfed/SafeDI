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
import Foundation

extension TypeKeyLayout {
	// MARK: Decorators and names

	/// Whether each variant's function is decorated `@Sendable`, where the layout reads its views again so that a place
	/// inside a decorated function and one outside every such function are no view of one (`Body.isInsideDecoratedFunction`),
	/// or `nil` where it need not: a class that reads a value apart inside `@Sendable` functions
	/// (`AliasPlaceRecord.textInsideSendableFunctions`) is decorated, and a class decorated only for its calls is called from
	/// outside every decorated function, so that one class would read the value of a place outside them as inside them.
	/// Each class's context is read once, from its placement's.
	func variantsDecoratedWhereViewsReadApart() -> [Bool]? {
		guard !variants.isEmpty, isDecorated.count == membersByClass.count else { return nil }
		let readsApartWhereDecorated = membersByClass.indices.contains { owner in
			isDecorated[owner] && membersByClass[owner].contains { member in
				bodies[member].statements.contains { statement in
					guard case let .alias(record) = statement else { return false }
					return record.textInsideSendableFunctions != nil
				}
			}
		}
		guard readsApartWhereDecorated else { return nil }
		// Whether a class's statements are written inside a decorated function: its own, or one its placement is inside.
		var isInsideDecorated = [Bool?](repeating: nil, count: membersByClass.count)
		isInsideDecorated[0] = false
		func insideDecorated(_ owner: Int) -> Bool {
			var chain = [Int]()
			var current = owner
			while isInsideDecorated[current] == nil, !isDecorated[current] {
				chain.append(current)
				current = placementOwner[current]
			}
			let answer = isDecorated[current] || isInsideDecorated[current] == true
			for member in chain + [current] {
				isInsideDecorated[member] = answer
			}
			return answer
		}
		let calledFromOutside = membersByClass.indices.contains { owner in
			owner != 0 && isDecorated[owner]
				&& !membersByClass[owner].contains { bodies[$0].record?.isSendable == true || bodies[$0].callingFunction?.isSendable == true }
				&& callSitesByClass[owner].contains { !insideDecorated($0.owner) }
		}
		guard calledFromOutside else { return nil }
		return variants.indices.map { index in
			variantBodiesByIndex[index].map { isDecorated[classByBody[$0]] } ?? false
		}
	}

	mutating func computeDecoratorsAndNames() {
		let classCount = membersByClass.count
		// A call that hands a `Sendable` wrapper the function it closes on makes that function `@Sendable` too, as the tree's
		// closer does (`ScopeGenerator.buildsInSendableFunction`): the wrapper takes only a `@Sendable` function. Read at the
		// class's call sites, which the fixed point below reads too; each call site is read at most once.
		var callSitesRead = 0
		isDecorated = membersByClass.indices.map { owner in
			owner != 0 && (
				membersByClass[owner].contains { bodies[$0].record?.isSendable == true || bodies[$0].callingFunction?.isSendable == true }
					|| callSitesByClass[owner].contains { site in
						callSitesRead += 1
						guard case let .closer(record, _) = statements(ofClass: site.owner)[site.index] else { return false }
						return record.property.propertyType.isSendable
					}
			)
		}
		GenerationWork.record(callSitesRead, by: .findingSendableCloserCallSites)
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
		// where the layout nests a loop's functions as the path key does, or declares them in the body that declares the
		// `_received` functions they call (`computePlacement()`), so only that placement walks a call's site up to the body
		// declaring its callee. The classes beneath a leaf are declared in the root's body and
		// claimed right after the leaf, where a walk into the leaf would number them. Each name is spelled as its slot,
		// which the root's text replaces once it is spelled (`NameSlots`).
		// A function a place written as text declares keeps its name, which the text's binding hands its wrapper. Its body
		// named it apart only from that body's names, so a function declared in the root's body beside every other
		// (`isHoistedCallingFunctionClass`) whose name another class's function has too, such as a `@Sendable` member's
		// `_received` function and its twin's, is named apart there: each class after the first to have the name. One declared
		// at its statement in a body beneath hides the root's of its name there, as the tree's hid the one around it.
		var callingFunctionNames = [String?](repeatedly: nil, count: membersByClass.count)
		for owner in membersByClass.indices {
			if let function = callingFunction(ofClass: owner) {
				namesEveryBodyAvoids.insert(function.name)
				callingFunctionNames[owner] = function.name
			}
		}
		var hoistedNames = Set<String>()
		for owner in membersByClass.indices where isHoistedCallingFunctionClass(owner) {
			if let name = callingFunctionNames[owner] {
				if hoistedNames.contains(name) {
					var allocator = GeneratedNameAllocator(reserving: namesEveryBodyAvoids)
					let nameApart = allocator.claim(name)
					namesEveryBodyAvoids.insert(nameApart)
					callingFunctionNames[owner] = nameApart
				}
				hoistedNames.insert(name)
			}
		}
		var claimedFunctionNames = [String?](repeatedly: nil, count: membersByClass.count)
		var classesByDeclaringBody = [Int: [Int]]()
		classesByDeclaringBody[0] = []
		for owner in membersByClass.indices.dropFirst() {
			if let name = callingFunctionNames[owner] {
				claimedFunctionNames[owner] = name
			} else {
				classesByDeclaringBody[placementOwner[owner], default: []].append(owner)
			}
		}
		var namesHiddenInBody = [Int: Set<String>]()
		for body in classesByDeclaringBody.keys.sorted(by: { (placementDepth[$0], $0) < (placementDepth[$1], $1) }) {
			var bodyAllocator = GeneratedNameAllocator(reserving: namesEveryBodyAvoids.union(namesHiddenInBody[body] ?? []))
			for owner in body == 0 ? Array(membersByClass.indices) : classesByDeclaringBody[body] ?? [] {
				if owner != 0, placementOwner[owner] == body, let representative = representative(of: owner) {
					let baseName = ScopeGenerator.functionName(toBuildPropertyNamed: representative.property.label)
					let name: String
					if functionNamesCallsReferTo.contains(baseName) {
						// A function of the same name a call beneath may refer to keeps it: this function is named apart by the type
						// it builds, then with underscores, as `ScopeGenerator.identifierSafeNames` names siblings apart.
						let typeDescription = representative.property.typeDescription
						let namedApart = ScopeGenerator.identifierSafeNames(
							for: [(label: baseName, suffixTypes: [typeDescription.asInstantiatedType.simplified, typeDescription.asInstantiatedType, typeDescription])],
							reservedNames: namesEveryBodyAvoids.union(namesHiddenInBody[body] ?? []),
						)
						name = bodyAllocator.claim(namedApart.first ?? baseName)
					} else {
						name = bodyAllocator.claim(baseName)
					}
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
		for name in claimedFunctionNames {
			functionNames.append(name.map { slot(naming: $0) } ?? "")
			functionNameSlots.append(name == nil ? -1 : slotNames.count - 1)
		}
	}

	/// The slot of `name`, a class's function's, which the root's text replaces with `name` once it is spelled.
	private mutating func slot(naming name: String) -> String {
		slotNames.append(name)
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
		     .alias,
		     .function:
			nil
		}
	}

	/// The text of `owner`'s function, `code`, with each slot numbered within the text and said of the function's own body
	/// (`FunctionSlotRole`), so that the text is the same in every layout of the same body, whatever names its world
	/// claims; `nil` where the text names what its body does not say of itself.
	func prelaidText(ofClass owner: Int, _ code: GeneratedCode) -> PrelaidFunctionText? {
		// Each name the text spells is its function's own or that of a function its statements call, said of the first
		// statement that calls it (`spelledCall(of:binding:rebindingRenameAs:isErased:isExtension:inClass:at:)`); the own
		// name wins where a statement calls the function itself.
		var roleBySlot = [Int: FunctionSlotRole]()
		for (index, statement) in statements(ofClass: owner).enumerated().reversed() {
			if let callee = calleeClass(of: statement) {
				roleBySlot[functionNameSlots[callee]] = .calleeName(statement: index)
			}
		}
		roleBySlot[functionNameSlots[owner]] = .ownName
		// Each occurrence of a name is a slot of its own, so a name the text spells twice has two slots of one role.
		var roles = [FunctionSlotRole?]()
		let text = NameSlots.replacingSlots(in: code.spelled()) { slot in
			roles.append(roleBySlot[slot])
			return NameSlots.slot(roles.count - 1)
		}
		let knownRoles = roles.compactMap(\.self)
		guard knownRoles.count == roles.count else { return nil }
		return PrelaidFunctionText(text: text, roles: knownRoles)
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
			}
		}
		return .text(NameSlots.replacingSlots(in: text.text) { NameSlots.slot(slots[$0]) })
	}

	// MARK: Spelling

	mutating func spelledRootStatements(indentation: String = TypeKeyBody.rootStatementIndentation) -> [GeneratedCode]? {
		var functionCode = [GeneratedCode](repeatedly: .empty, count: membersByClass.count)
		let classesByDepth = membersByClass.indices.dropFirst().sorted { placementDepth[$0] > placementDepth[$1] }
		// A class whose body declares a function of another class holds that function's text, which is no row's own.
		var declaresFunctionInside = Set<Int>()
		for site in hoistedFunctions.keys {
			declaresFunctionInside.insert(site.owner)
		}
		for site in attachedFunction.keys {
			declaresFunctionInside.insert(site.owner)
		}
		// A function a place written as text declares is a local of its place's statement, spelled in the text of the class
		// that holds the statement, and is no row of its own.
		for owner in membersByClass.indices.dropFirst() where statements(ofClass: owner).contains(where: {
			if case .function = $0 {
				true
			} else {
				false
			}
		}) {
			declaresFunctionInside.insert(owner)
		}
		for owner in classesByDepth {
			if let function = callingFunction(ofClass: owner) {
				guard let code = spelledCallingFunction(function, ofClass: owner, functionCode: functionCode) else { return nil }
				functionCode[owner] = code
				continue
			}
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
		// The closure reads the bodies alone: one that reads `self` copies the layout.
		let layoutBodies = bodies
		guard var representative = representative(of: owner),
		      var body = spelledStatements(ofClass: owner, indentation: ScopeGenerator.standardIndent, functionCode: functionCode),
		      let argumentValues = spelledArgumentValues(representative.arguments, replacedAt: representative.argumentValues, inClass: owner, before: statements(ofClass: owner).count, sourceAtMember: { member, position in layoutBodies[member].record?.arguments[position].source })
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
		// A constant whose call reads a promoted value first (`BuiltPlaceRecord.wrapperValueTriedFirst`) leaves that alternative,
		// its first, to the call: the function is called only where the value is absent.
		if representative.property.propertyType.isConstant, representative.wrapperValueTriedFirst != nil {
			representative.alternatives.removeFirst()
		}
		if !representative.alternatives.isEmpty || representative.constructionValue != nil {
			let end = statements(ofClass: owner).count
			let recordArguments = representative.arguments
			let replacedArgumentValues = representative.argumentValues
			let argumentValuesAsRead: (Set<Int>) -> [String]? = { positions in
				self.spelledArgumentValues(recordArguments, replacedAt: replacedArgumentValues.filter { !positions.contains($0.key) }, inClass: owner, before: end, sourceAtMember: { member, position in self.bodies[member].record?.arguments[position].source })
			}
			// A builder that answers with nothing the body builds is tried before the body builds the place's children
			// (`ConstructionAlternative.answersBeforeBody`).
			if !body.isEmpty {
				guard let early = spelledEarlyReturns(of: representative, argumentValues: argumentValues, argumentValuesAsRead: argumentValuesAsRead, erasingKeptCallTo: functionReturnType, inClass: owner, before: end) else { return nil }
				body = early.statements.map { GeneratedCode.indented(.text($0), by: ScopeGenerator.standardIndent) } + body
				representative = early.record
			}
			guard let construction = spelledConstruction(of: representative, call: value.spelled, argumentValues: argumentValues, argumentValuesAsRead: argumentValuesAsRead, erasingKeptCallTo: functionReturnType, inClass: owner, before: end) else { return nil }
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
		).spelled(after: representative.leadingLine.map { "\($0)\n" } ?? "")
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
			)
		}
		return RowReference(
			key: key,
			ownName: name(ofSlot: functionNameSlots[owner]),
			calleeNames: statements(ofClass: owner).map { statement in calleeClass(of: statement).flatMap { name(ofSlot: functionNameSlots[$0]) } },
		)
	}

	/// The statements of `owner`'s body, each with the functions declared before it, each indented by `indentation`.
	func spelledStatements(ofClass owner: Int, upTo end: Int? = nil, indentation: String, functionCode: [GeneratedCode]) -> [GeneratedCode]? {
		var code = [GeneratedCode]()
		for (index, statement) in statements(ofClass: owner).prefix(end ?? .max).enumerated() where owner != 0 || index >= outerDeclarationCount {
			let site = CallSite(owner: owner, index: index)
			for function in hoistedFunctionCode(at: site, functionCode: functionCode) {
				code.append(.indented(function, by: indentation))
			}
			// A place that binds nothing declares a function another statement's call declares too, where that call is.
			if case let .function(record, _) = statement, record.bindsNothing {
				continue
			}
			if let function = attachedFunction[site] {
				code.append(.indented(functionCode[function], by: indentation))
			}
			if case let .function(_, function) = statement, !isHoistedCallingFunctionClass(classByBody[function]) {
				// The function is spelled at each statement that declares it, before the text's binding of its wrapper.
				code.append(.indented(functionCode[classByBody[function]], by: indentation))
			}
			guard let text = spelledStatement(statement, inClass: owner, at: index) else { return nil }
			// A place that declares only its function binds nothing.
			if case let .built(child) = statement, bodies[child].record?.declaresOnlyItsFunction == true {
				continue
			}
			code.append(.indented(.text(text), by: indentation))
		}
		return code
	}

	func spelledStatement(_ statement: Statement, inClass owner: Int, at index: Int) -> String? {
		switch statement {
		case let .inline(record):
			// The closure captures the bodies alone: capturing the layout would copy all of it at each statement.
			let layoutBodies = bodies
			guard let argumentValues = spelledArgumentValues(record.arguments, replacedAt: record.argumentValues, inClass: owner, before: index, sourceAtMember: { member, position in
				guard case let .inline(memberRecord) = layoutBodies[member].statements[index] else { return nil }
				return memberRecord.arguments[position].source
			}) else { return nil }
			let call = Self.spelledInlineCall(of: record, arguments: Self.labeled(argumentValues, of: record.arguments))
			// A closure called with an argument as the place reads it belongs to a place built in a function, which binds
			// that argument; one of a place built in line is not spelled, so its body is not laid out.
			guard let value = spelledConstruction(of: record, call: call, argumentValues: argumentValues, argumentValuesAsRead: { _ in nil }, erasingKeptCallTo: record.property.typeDescription.unwrapped, inClass: owner, before: index) else { return nil }
			return Self.spelledInlineBinding(of: record, to: value)
		case let .built(child):
			guard let record = bodies[child].record else { return nil }
			// A place that declares only its function binds nothing: a later statement hands its wrapper the function.
			guard !record.declaresOnlyItsFunction else { return "" }
			guard !record.returnsInsteadOfBindingItsWrapper else {
				return spelledReturnInsteadOfWrapper(calling: classByBody[child], record: record, inClass: owner, at: index)
			}
			return spelledCall(of: classByBody[child], binding: record.property, triedFirst: record.wrapperValueTriedFirst, isErased: callErases(record.isErased, theFunctionOf: child), isExtension: record.isExtension, inClass: owner, at: index)
		case let .closer(record, target):
			if !record.heldNames.isEmpty || record.knownFirst != nil || record.reentryParameters != nil || record.wrapperValueTriedFirst?.hasSuffix("_reenter") == true {
				guard let plain = spelledCall(of: classByBody[target], binding: record.property, rebindingRenameAs: nil, triedFirst: nil, isErased: callErases(record.isErased, theFunctionOf: target), isExtension: record.isExtension, inClass: owner, at: index), let equals = plain.range(of: " = ") else { return nil }
				let built = String(plain[equals.upperBound...])
				if let reentryParameters = record.reentryParameters {
					return "let \(record.boundProperty.asSource) = { \(reentryParameters) in \(built) }"
				}
				guard record.heldNames.isEmpty else {
					let conditions = (record.notHeldName.map { ["\($0) == nil"] } ?? []) + record.heldNames.map { "let \($0)" }
					return "let \(record.boundProperty.asSource) = if \(conditions.joined(separator: ", ")) { \(built) } else { nil }"
				}
				guard let reentryArguments = zzSpelledHanded(record.reentryArguments, inClass: owner, before: index) else { return nil }
				let first = record.wrapperValueTriedFirst.map { "if let \($0) { \($0)\(reentryArguments)\(record.property.propertyType.isConstant ? ".instantiate()" : "") } else " } ?? ""
				let known = record.knownFirst.map { "if let \($0) { \($0) } else " } ?? ""
				return "\(plain[..<equals.upperBound])\(first)\(known){ \(built) }"
			}
			return spelledCall(of: classByBody[target], binding: record.property, rebindingRenameAs: record.rebindsRenameAs, triedFirst: record.wrapperValueTriedFirst, isErased: callErases(record.isErased, theFunctionOf: target), isExtension: record.isExtension, inClass: owner, at: index)
		case let .alias(record):
			if record.text.contains("⟦") {
				return zzSpelledHanded(record.text, inClass: owner, before: index)
			}
			// ZZ throwaway: a run's struct handed the lazy wrapper of a value it holds does not compile: the new shape refuses it
			// (cause pmb-values-given-lazy-wrapper).
			if !ZZFlags.isOff, record.text.contains("_Values("), record.listedReads.contains(where: { read in
				guard case .binding = read.source, let declared = type(of: typeLookUp(read.label, inClass: owner, before: index), label: read.label), let instance = declared.unwrapped.lazilyInstantiatedInstanceType else { return false }
				return read.property.typeDescription.unwrapped == instance.unwrapped && [",", ")"].contains { record.text.contains("\(read.label): \(read.label)\($0)") }
			}), bodies.contains(where: { body in
				body.statements.contains { statement in
					guard case let .closer(call, _) = statement else { return false }
					return call.rebindsRenameAs?.label.hasSuffix("_reenter") == true
				}
			}) {
				return nil
			}
			if let textInsideSendableFunctions = record.textInsideSendableFunctions, isDecorated[owner] {
				return textInsideSendableFunctions
			}
			// A rename that reads a wrapper's instance through an optional parameter reads it from the wrapper itself where the
			// class's look-up finds the label declared non-optional.
			if let textReadingNonOptionalWrapper = record.textReadingNonOptionalWrapper, let fulfillingProperty = record.fulfillingProperty,
			   let type = type(of: typeLookUp(fulfillingProperty.label, inClass: owner, before: index), label: fulfillingProperty.label), !type.isOptional
			{
				return textReadingNonOptionalWrapper
			}
			// A rename only if available whose fulfilling label the class's look-up finds no declaration of, or only one that
			// provides no form the rename reads, is bound to `nil`.
			if let textBoundToNil = record.textBoundToNil, let fulfillingProperty = record.fulfillingProperty {
				let declaration = typeLookUp(fulfillingProperty.label, inClass: owner, before: index, readByStatementsOwnInitializer: true)
				if Self.givesRenameNoValue(declaration == .none ? nil : type(of: declaration, label: fulfillingProperty.label), renaming: fulfillingProperty) {
					return textBoundToNil
				}
			}
			// A rename that reads a lazy wrapper's instance, where the class's look-up finds the label declared as a value, or
			// the wrapper declared optional, reads the label as it is declared: a cycle member's function whose calls hold the
			// label in two forms takes it so (`parameterType(combining:)`), as 2.4.6 reads it there.
			if record.textReadingValue != nil || record.textReadingOptionalWrapper != nil, let fulfillingProperty = record.fulfillingProperty,
			   case let declaration = typeLookUp(fulfillingProperty.label, inClass: owner, before: index, readByStatementsOwnInitializer: true),
			   declaration != .none, let declaredType = type(of: declaration, label: fulfillingProperty.label)
			{
				if declaredType.unwrapped.lazilyInstantiatedInstanceType == nil, let textReadingValue = record.textReadingValue, !declaredType.isOptional || record.property.typeDescription.isOptional {
					return declaredType.isOptional ? record.textReadingOptionalValue ?? textReadingValue : textReadingValue
				} else if declaredType.isOptional, declaredType.unwrapped.lazilyInstantiatedInstanceType != nil, let textReadingOptionalWrapper = record.textReadingOptionalWrapper, record.property.typeDescription.isOptional {
					return textReadingOptionalWrapper
				}
			}
			// A rename that reads a lazy wrapper's instance through its function's optional parameter, where the class's look-up
			// finds the wrapper declared non-optional instead, reads its instance directly.
			if let textReadingDeclaredWrapper = record.textReadingDeclaredWrapper, let fulfillingProperty = record.fulfillingProperty,
			   case let declaration = typeLookUp(fulfillingProperty.label, inClass: owner, before: index, readByStatementsOwnInitializer: true),
			   declaration != .none, let declaredType = type(of: declaration, label: fulfillingProperty.label),
			   !declaredType.isOptional, declaredType.lazilyInstantiatedInstanceType != nil
			{
				return textReadingDeclaredWrapper
			}
			guard let call = record.call else { return record.text }
			return spelledInPlace(call, inClass: owner, at: index)
		case let .function(record, functionBody):
			// `spelledStatements` writes the function before its binding, which hands it the values its binding arguments
			// read here.
			let functionClass = classByBody[functionBody]
			guard let function = record.function,
			      let readsHanded = spelledArguments(forReadsTakenFromCallersBy: functionClass, inClass: owner, at: index)
			else { return nil }
			guard !function.bindingArguments.isEmpty || !readsHanded.isEmpty else { return Self.spelledBinding(ofFunctionOf: record, named: functionNames[functionClass]) }
			var arguments = Self.spreadForwardedArguments(of: function.parameters) + readsHanded
			for argument in function.bindingArguments {
				guard let value = spelledValuePath(argument.value, inClass: owner, before: index) else { return nil }
				arguments.append("\(argument.parameterName.spelledAsArgumentLabel): \(value)")
			}
			return ScopeGenerator.instantiatorDeclaration(of: record.property, isExtension: function.returnedCall.isExtension, isErased: function.bindingIsErased, handing: functionNames[functionClass], forwardedArguments: arguments.joined(separator: ", "))
		}
	}

	/// The call that constructs `record`'s property, a constant built in line, handed `arguments`, erased where the place is.
	static func spelledInlineCall(of record: BuiltPlaceRecord, arguments: String) -> String {
		Expression.construction(record.target, arguments: arguments).erased(to: record.property.typeDescription.unwrapped, where: record.isErased).spelled
	}

	/// The statement that binds `record`'s property, a constant built in line, to `value`, after the place's leading line.
	static func spelledInlineBinding(of record: BuiltPlaceRecord, to value: String) -> String {
		let declaration = BindingDeclaration(
			property: record.property,
			rule: .constant(
				isErased: record.isErased,
				constructedTypeIsPropertyType: record.concreteType.asSource == record.property.typeDescription.asSource,
				hasBuilderFunction: false,
				isExtension: record.isExtension,
			),
		)
		let leadingLine = record.leadingLine.map { "\($0)\n" } ?? ""
		return "\(leadingLine)\(declaration.spelled) = \(value)\(record.lineEnd)"
	}

	/// The binding of the wrapper of a place written as text around the function it declares (`AliasPlaceRecord.function`),
	/// handed what the wrapper forwards: the function's own name, or `name`, the one the layout names its class by.
	static func spelledBinding(ofFunctionOf record: AliasPlaceRecord, named name: String? = nil) -> String {
		guard let function = record.function else { return record.text }
		return ScopeGenerator.instantiatorDeclaration(of: record.property, isExtension: function.returnedCall.isExtension, isErased: function.bindingIsErased, handing: name ?? function.name, forwardedArguments: spreadForwardedArguments(of: function.parameters).joined(separator: ", "))
	}

	/// Whether a call of `body`'s function erases what it returns into a binding that `isErased`: a function that returns
	/// the property's type has erased it already, whichever place calls it, the place it builds or one that closes a
	/// cycle on it. So has a `_received` function whose binding erases nothing (`NodeRecords.receivedFunctionPlace`).
	func callErases(_ isErased: Bool, theFunctionOf body: Int) -> Bool {
		isErased && !(bodies[body].record?.returnsPropertyType ?? false) && bodies[body].callingFunction?.bindingIsErased != false
	}

	/// The function of `owner`'s class if it is the class of a function a place written as text declares.
	func callingFunction(ofClass owner: Int) -> CallingFunction? {
		owner == 0 ? nil : bodies[membersByClass[owner][0]].callingFunction
	}

	/// The function a place written as text declares, spelled from its class: its statements, then the call its last
	/// statement makes of another function, which the function returns.
	func spelledCallingFunction(_ function: CallingFunction, ofClass owner: Int, functionCode: [GeneratedCode]) -> GeneratedCode? {
		let statements = statements(ofClass: owner)
		guard case let .closer(returnedCall, target) = statements.last,
		      let body = spelledStatements(ofClass: owner, upTo: statements.count - 1, indentation: ScopeGenerator.standardIndent, functionCode: functionCode),
		      let arguments = spelledArguments(toCallOf: classByBody[target], inClass: owner, at: statements.count - 1)
		else { return nil }
		let forwardedArguments = returnedCall.forwardedProperties.map { CallArgument(label: $0.label, source: .binding(label: $0.label)).spelled }
		return BuilderNode(
			name: functionNames[owner],
			isSendable: isDecorated[owner],
			parameters: function.parameters + parametersTakenFromCallers(byCallingFunctionOf: owner) + function.passedParameters,
			typesDeclaredEscaping: function.typesDeclaredEscaping,
			returnType: function.returnType,
			body: BuilderBody(statements: body),
			value: .call(function: functionNames[classByBody[target]], arguments: (forwardedArguments + arguments).joined(separator: ", ")),
			lineEnd: "",
		).spelled()
	}

	/// The text of a call written where its place is, at `index` of `owner`'s body: its builder function, then the binding
	/// of its result. Each argument is read as the declaration visible there, which the function captures, but a value the
	/// call is forwarded, which the function takes as a parameter.
	func spelledInPlace(_ call: InPlaceCall, inClass owner: Int, at index: Int) -> String? {
		let record = call.record
		// A call that makes a member of a loop of builders again rebinds it first, and its construction reads the rebinding.
		// A root function the statements hold that the root declares at its top, such as a fill's shared body two calls call,
		// is left out where the call is spelled, as the walk leaves it out (`MockLowering.Walk.declareFillBodies`).
		var statements = [GeneratedCode]()
		var reboundTypes = [String: TypeDescription]()
		for code in call.statementsBeforeLeadingStatement {
			if case let .closer(closer)? = code.placeRecord {
				// A rebinding of the call's own builder calls the function it begins, which its name resolves to inside it, as Swift
				// resolves it, wherever the call is written: a fill that builds the call again declares no place of that
				// function's name around it (`NodeRecords.filledSeamCallRecord`).
				let rebindsOwnFunction = closer.closedOnFunctionName == record.functionName && closer.rebindsLoopMember && closer.cycleArguments.isEmpty && closer.passedArguments.isEmpty
				guard let rebinding = rebindsOwnFunction ? Self.spelledRebinding(closer, callingInPlace: call) : spelledRebinding(closer, inClass: owner, at: index) else { return nil }
				statements.append(.indented(.text(rebinding), by: ScopeGenerator.standardIndent))
				reboundTypes[closer.boundProperty.label] = closer.boundProperty.typeDescription
			} else {
				// A struct a member call at the top of the function binds is the nearest declaration of its name there.
				if case let .alias(binding)? = code.placeRecord {
					reboundTypes[binding.property.label] = binding.property.typeDescription
				}
				// A root function the statement holds that the root declares at its top, such as a fill's shared body two calls
				// call, is left out where the call is spelled, as the walk leaves it out (`MockLowering.Walk.declareFillBodies`).
				let declaredHere = rootFunctionNames.isEmpty ? [] : rootFunctionNames.intersection(RootFunctionHoisting.names(in: [code]))
				statements.append(declaredHere.isEmpty ? code : GeneratedCode.omittingRootFunctions(code, named: declaredHere))
			}
		}
		// The closure captures the bodies alone: capturing the layout would copy all of it at each call.
		let layoutBodies = bodies
		let sourceAtMember: (Int, Int) -> ArgumentSource? = { member, position in
			guard case let .alias(memberRecord) = layoutBodies[member].statements[index], let memberCall = memberRecord.call else { return nil }
			return memberCall.record.arguments[position].source
		}
		guard let argumentValues = spelledArgumentValues(record.arguments, replacedAt: record.argumentValues, inClass: owner, before: index, forwardedProperties: record.forwardedProperties, reboundTypes: reboundTypes, sourceAtMember: sourceAtMember) else { return nil }
		if let leadingStatement = record.leadingStatement {
			statements.append(.text("\(ScopeGenerator.standardIndent)\(leadingStatement.spelled)"))
		}
		// The root functions the statements after the call's guard hold, its fills' and dispatchers', are left out where the
		// root declares them at its top, and written here where it keeps them where their call is (`RootFunctionHoisting`), as
		// the tree writes them.
		for code in call.statementsAfterLeadingStatement {
			let declaredHere = rootFunctionNames.isEmpty ? [] : rootFunctionNames.intersection(RootFunctionHoisting.names(in: [code]))
			statements.append(declaredHere.isEmpty ? code : GeneratedCode.omittingRootFunctions(code, named: declaredHere))
		}
		// A function that returns the property's type erases an erased place's value itself, so its binding does not
		// (`bindingOfInPlaceCall(of:)`), as a built place's function does (`spelledFunction(ofClass:functionCode:)`).
		let returnType = record.returnsPropertyType ? record.property.typeDescription.asInstantiatedTypeSpelledAsDeclared : record.concreteType
		var value = Expression.construction(record.target, arguments: Self.labeled(argumentValues, of: record.arguments))
		if record.returnsPropertyType {
			value = value.erased(to: returnType, where: record.isErased)
		}
		if !record.alternatives.isEmpty {
			// A closure the call tries first is called with the call's arguments, but those the alternative makes of the
			// others, and those it reads as the call's place reads them, such as a builder a call of another module's mock
			// fills where the mock's caller may pass its own (`ConstructionAlternative.positionsCalledWithArgumentAsRead`).
			let argumentValuesAsRead: (Set<Int>) -> [String]? = { positions in
				self.spelledArgumentValues(record.arguments, replacedAt: record.argumentValues.filter { !positions.contains($0.key) }, inClass: owner, before: index, forwardedProperties: record.forwardedProperties, reboundTypes: reboundTypes, sourceAtMember: sourceAtMember)
			}
			guard let construction = spelledConstruction(of: record, call: value.spelled, argumentValues: argumentValues, argumentValuesAsRead: argumentValuesAsRead, erasingKeptCallTo: record.returnsPropertyType ? returnType : nil, inClass: owner, before: index) else { return nil }
			value = .spelledConstruction(construction)
		}
		let function = SafeDICore.Statement.function(BuilderNode(
			name: record.functionName,
			isSendable: record.isSendable,
			parameters: record.forwardedProperties,
			typesDeclaredEscaping: record.typesDeclaredEscaping,
			returnType: returnType,
			body: BuilderBody(statements: statements),
			value: value,
			lineEnd: record.lineEnd,
		)).spelled
		return GeneratedCode.sequence([function, Self.bindingOfInPlaceCall(of: record), .text("\n")]).spelled()
	}

	/// The rebinding `closer` makes of a member of a loop of builders inside the function of a call written where its place
	/// is, at `index` of `owner`'s body: a wrapper of the function its name resolves to from there, as Swift resolves it,
	/// spelled alike from every member of the class. `nil` where a member resolves it to no place's function, or members
	/// spell it apart.
	func spelledRebinding(_ closer: ClosingPlaceRecord, inClass owner: Int, at index: Int) -> String? {
		guard closer.rebindsLoopMember, closer.cycleArguments.isEmpty, closer.passedArguments.isEmpty else { return nil }
		var spelled: String?
		for member in owner == 0 ? [0] : membersByClass[owner] {
			// A rebinding resolves to the function a sibling's place declares, built or called where its place is: the
			// loop's members are siblings of one body (`NodeRecords+Loops.swift`).
			let resolved = resolvedFunction(named: closer.closedOnFunctionName, from: member)
			let memberSpelling: String?
			if case let .inPlaceCall(sibling) = resolved {
				memberSpelling = Self.spelledRebinding(closer, callingInPlace: sibling)
			} else if case let .callingFunction(declaringBody, statementIndex, _) = resolved {
				// A call of a seam in a loop of builders whose parent wraps a mate through a `_received` function rebinds the mate
				// around that function, as the tree does.
				guard case let .function(_, target) = bodies[declaringBody].statements[statementIndex] else { return nil }
				memberSpelling = spelledCall(of: classByBody[target], binding: closer.property, rebindingRenameAs: closer.rebindsRenameAs, isErased: callErases(closer.isErased, theFunctionOf: target), isExtension: closer.isExtension, inClass: owner, at: index)
			} else {
				guard case let .statement(declaringBody, statementIndex, _) = resolved, case let .built(target) = bodies[declaringBody].statements[statementIndex] else { return nil }
				memberSpelling = spelledCall(of: classByBody[target], binding: closer.property, rebindingRenameAs: closer.rebindsRenameAs, isErased: callErases(closer.isErased, theFunctionOf: target), isExtension: closer.isExtension, inClass: owner, at: index)
			}
			guard let memberSpelling, spelled == nil || spelled == memberSpelling else { return nil }
			spelled = memberSpelling
		}
		return spelled
	}

	/// The rebinding `closer` makes of a member of a loop of builders around the function of `call`, a call written where its
	/// place is, which the call names as its record does: the wrapper hands it what the wrapper forwards, and erases its
	/// value unless the function returns the property's type (`bindingOfInPlaceCall(of:)`). `nil` for a member that is no
	/// builder.
	static func spelledRebinding(_ closer: ClosingPlaceRecord, callingInPlace call: InPlaceCall) -> String? {
		guard closer.property.propertyType.isAnyInstantiator else { return nil }
		let record = call.record
		return ScopeGenerator.instantiatorDeclaration(
			of: closer.property,
			isExtension: closer.isExtension,
			isErased: closer.isErased && !record.returnsPropertyType,
			handing: record.functionName,
			forwardedArguments: spreadForwardedArguments(of: record.forwardedProperties).joined(separator: ", "),
			declaringRename: closer.rebindsRenameAs,
		)
	}

	/// The binding of `record`'s property, a call written where its place is, to its builder function's result: by the rule
	/// a built place of the property's form binds it with, a wrapper of the function where the property is one.
	private static func bindingOfInPlaceCall(of record: BuiltPlaceRecord) -> GeneratedCode {
		guard !record.returnsInsteadOfBindingItsWrapper else { return .text(returnOfInPlaceCall(of: record)) }
		return switch record.property.propertyType {
		case .instantiator,
		     .erasedInstantiator,
		     .sendableInstantiator,
		     .sendableErasedInstantiator:
			// The wrapper hands the function the values it is forwarded, as a built place's call does (`spelledCall`).
			.text(ScopeGenerator.instantiatorDeclaration(of: record.property, isExtension: record.isExtension, isErased: record.isErased && !record.returnsPropertyType, handing: record.functionName, forwardedArguments: spreadForwardedArguments(of: record.forwardedProperties).joined(separator: ", ")))
		case .lazilyInstantiated,
		     .sendableLazilyInstantiated:
			.text("\(BindingDeclaration(property: record.property, rule: .lazilyInstantiated).spelled) = \(ScopeGenerator.lazilyInstantiatedInstantiation(of: record.property, callingFunctionNamed: record.functionName, cycleArguments: "", erasedToConcreteExistential: record.isErased && !record.returnsPropertyType))")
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
				Expression.call(function: record.functionName, arguments: "").erased(to: record.property.typeDescription.unwrapped, where: record.isErased && !record.returnsPropertyType),
				lineEnd: "",
			).spelled
		}
	}

	/// The return of a fill's node built as a call where its place is, whose fill returns what the node's wrapper would wrap
	/// (`BuiltPlaceRecord.returnsInsteadOfBindingItsWrapper`), as a built place's return spells it
	/// (`spelledReturnInsteadOfWrapper(calling:record:inClass:at:)`): a closure that hands the call's function what the
	/// instantiator forwards, or the value a lazy wrapper's function builds. A function that returns the property's type
	/// erased the value already.
	private static func returnOfInPlaceCall(of record: BuiltPlaceRecord) -> String {
		returnInsteadOfWrapper(of: record.property, calling: record.functionName, forwarding: record.forwardedProperties, isErased: record.isErased && !record.returnsPropertyType)
	}

	/// The binding of `property` to a call of `callee`'s function, made before the statement at `index` of `owner`'s body;
	/// where `rename` is set, of that rename of `property`, a member of a loop of builders, to the wrapper `property` makes.
	func spelledCall(of callee: Int, binding property: Property, rebindingRenameAs rename: Property? = nil, triedFirst: String? = nil, isErased placeIsErased: Bool, isExtension: Bool, inClass owner: Int, at index: Int) -> String? {
		if let function = callingFunction(ofClass: callee) {
			// A member of a loop of builders made again in a `_received` function hands its wrapper its own `_received`
			// function, which takes what the wrapper forwards, what it reads from its callers
			// (`labelsTakenFromCallers(byCallingFunctionOf:)`), and in a mock what the call hands it beside them
			// (`CallingFunction.bindingArguments`), and returns the member's concrete type.
			guard var arguments = spelledArguments(forReadsTakenFromCallersBy: callee, inClass: owner, at: index) else { return nil }
			for argument in passedArguments(ofStatementAt: index, inBody: owner == 0 ? 0 : membersByClass[owner][0]) {
				guard let value = spelledValuePath(argument.value, inClass: owner, before: index) else { return nil }
				arguments.append("\(argument.parameterName.spelledAsArgumentLabel): \(value)")
			}
			return spelledCall(of: callee, binding: property, rebindingRenameAs: rename, triedFirst: triedFirst, isErased: placeIsErased, isExtension: isExtension, handing: arguments, forwarding: function.parameters, onOneLine: false)
		}
		guard let representative = representative(of: callee),
		      let arguments = spelledArguments(toCallOf: callee, inClass: owner, at: index)
		else { return nil }
		// A function that returns a type of its own erased the value already (`spelledRootStatements`).
		let isErased = placeIsErased && representative.functionReturnType == nil
		let forwardedProperties = representative.forwardedProperties
		return spelledCall(of: callee, binding: property, rebindingRenameAs: rename, triedFirst: triedFirst, isErased: isErased, isExtension: isExtension, handing: arguments, forwarding: forwardedProperties, onOneLine: representative.wrapsCallOnOneLine)
	}

	/// The name each cycle parameter's label the call that builds `place` passes is read by, where the place's record names
	/// one apart from the label (`PlaceRead.label`): a name the mock root binds a form of the label apart by, which the
	/// nearest declaration of the label, built for another form or another type, is not.
	func namesRead(byCallOf place: Int, atEdge edge: (parent: Int, position: Int)) -> [String: String] {
		guard let record = bodies[place].record else { return [:] }
		var namesRead = [String: String]()
		for argument in record.callCycleArguments where argument.label != argument.argumentLabel && nameSeen(by: argument, atEdge: edge) != argument.argumentLabel {
			namesRead[argument.argumentLabel] = argument.label
		}
		return namesRead
	}

	/// The name a call of `place` made where the place stands reads `argument` by: its name apart, unless a body between the
	/// call and the mock root's declares the argument's label in a form the argument reads, which hides the name apart
	/// there, as the walk's names beneath that body do. A place of a mock with no cycle that two bodies hold passes each
	/// body's own (`NodeRecords.cycleArguments(of:holding:at:inBodyOf:)`).
	func nameSeen(by argument: PlaceRead, atEdge edge: (parent: Int, position: Int)) -> String {
		var body = edge.parent
		let form = Property(label: argument.argumentLabel, typeDescription: argument.property.typeDescription)
		while body != 0 {
			// A function of several places takes the label as a parameter where its calls see it under different names,
			// and its body reads that parameter (corpus seed 938: `M1`'s one function, called beneath a type that builds
			// `x0` and beneath one that sees the mock root's, reads its own `x0`).
			if classByBody.indices.contains(body), classByBody[body] != 0, outcomes.indices.contains(classByBody[body]), parameterTypes.indices.contains(classByBody[body]), outcomes[classByBody[body]][argument.argumentLabel] == .passed, parameterTypes[classByBody[body]][argument.argumentLabel] == argument.property.typeDescription {
				return argument.argumentLabel
			}
			if let position = bodies[body].positionsByLabel[argument.argumentLabel]?.last,
			   let property = property(of: bodies[body].statements[position], label: argument.argumentLabel),
			   ScopeGenerator.provides(property, aFormReadBy: form)
			{
				return argument.argumentLabel
			}
			body = bodies[body].parent
		}
		return argument.label
	}

	/// The name each cycle parameter's label the closing statement at `site` passes is read by, where its argument names one
	/// apart from the label: a name the mock root binds a form of the label apart by, as `namesRead(byCallOf:)` reads for a
	/// call that builds its place.
	func namesRead(byCloserAt site: CallSite) -> [String: String] {
		var namesRead = [String: String]()
		for (label, argument) in cycleArgumentsByCloser[site] ?? [:] where argument.label != label && nameSeen(by: argument, atEdge: (parent: site.owner, position: site.index)) != label {
			namesRead[label] = argument.label
		}
		return namesRead
	}

	/// The name the call at `index` of `owner`'s body reads `label` by (`namesRead(byCallOf:)`), or the label itself.
	func nameRead(_ label: String, byCallInClass owner: Int, at index: Int) -> String {
		namesRead(byStatementAt: index, inClass: owner)[label] ?? label
	}

	/// The names the call at `index` of `owner`'s body reads its labels by: a call that builds its place
	/// (`namesRead(byCallOf:)`) or a closer (`namesRead(byCloserAt:)`).
	func namesRead(byStatementAt index: Int, inClass owner: Int) -> [String: String] {
		switch statements(ofClass: owner)[index] {
		case let .built(place):
			namesRead(byCallOf: place, atEdge: (parent: owner == 0 ? 0 : membersByClass[owner][0], position: index))
		case .closer:
			namesRead(byCloserAt: CallSite(owner: owner == 0 ? 0 : membersByClass[owner][0], index: index))
		case .inline, .alias, .function:
			[:]
		}
	}

	/// The labels a `_received` function of class `owner` reads from its callers beside what its binding hands it
	/// (`CallingFunction.passedParameters`): a value the function it calls takes from its own callers that no mate the
	/// function makes again holds, such as a declaration each family of a loop of builders binds of its own. The function
	/// takes each as a parameter, and its binding and each rebinding that makes its member again hand it the declaration
	/// they see.
	func labelsTakenFromCallers(byCallingFunctionOf owner: Int) -> [String] {
		guard let function = callingFunction(ofClass: owner) else { return [] }
		let passedParameterLabels = Set(function.passedParameters.map(\.label))
		return reads[membersByClass[owner][0]].filter { outcomes[owner][$0] == .passed && !passedParameterLabels.contains($0) }
	}

	/// The parameters of `labelsTakenFromCallers(byCallingFunctionOf:)`, in the types their calls give them.
	func parametersTakenFromCallers(byCallingFunctionOf owner: Int) -> [Property] {
		labelsTakenFromCallers(byCallingFunctionOf: owner).compactMap { label in
			parameterTypes[owner][label].map { Property(label: label, typeDescription: $0) }
		}
	}

	/// What a binding or a rebinding of class `callee`'s `_received` function, made at `index` of `owner`'s body, hands it
	/// for each label it takes from its callers (`labelsTakenFromCallers(byCallingFunctionOf:)`): the declaration visible
	/// there.
	func spelledArguments(forReadsTakenFromCallersBy callee: Int, inClass owner: Int, at index: Int) -> [String]? {
		var arguments = [String]()
		let passedNil = labelsPassedNilByCall[[owner == 0 ? 0 : membersByClass[owner][0], index]] ?? []
		for label in labelsTakenFromCallers(byCallingFunctionOf: callee) {
			guard let parameterType = parameterTypes[callee][label],
			      let value = passedNil.contains(label) ? "nil" : spelledArgument(label, passing: typeLookUp(label, inClass: owner, before: index), to: parameterType)
			else { return nil }
			arguments.append("\(label.spelledAsArgumentLabel): \(value)")
		}
		return arguments
	}

	/// The arguments a call of `callee`'s function made at `index` of `owner`'s body hands it, after what it passes for
	/// each read the function takes as a parameter. A call that passes a name the mock root binds the label's form apart by
	/// (`namesRead(byCallOf:)`) spells that name, which the nearest declaration of the label is not.
	func spelledArguments(toCallOf callee: Int, inClass owner: Int, at index: Int) -> [String]? {
		var arguments = [String]()
		// A loop, not `filter`: the closure `filter` takes captures the layout, which is copied for each call.
		var passedNil = Set<String>()
		for label in labelsPassedNilByCall[[owner == 0 ? 0 : membersByClass[owner][0], index]] ?? [] where everyMemberPassesNil(label, inClass: owner, at: index) {
			passedNil.insert(label)
		}
		let namesRead = namesRead(byStatementAt: index, inClass: owner)
		let handedTypes: [String: TypeDescription] = if case let .closer(record, _) = bodies[owner == 0 ? 0 : membersByClass[owner][0]].statements[index] {
			record.reentryLabels
		} else {
			[:]
		}
		let heldNames: [String] = if case let .closer(record, _) = bodies[owner == 0 ? 0 : membersByClass[owner][0]].statements[index] {
			record.heldNames
		} else {
			[]
		}
		for label in reads[membersByClass[callee][0]] where outcomes[callee][label] == .passed {
			let name = namesRead[label] ?? label
			if ZZFlags.debug, parameterTypes[callee][label] == nil || (!passedNil.contains(label) && spelledArgument(name, passing: typeLookUp(name, inClass: owner, before: index), to: parameterTypes[callee][label]!) == nil) {
				FileHandle.standardError.write("ZZS callee=\(callee) owner=\(owner)@\(index) label=\(label) name=\(name) type=\(String(describing: parameterTypes[callee][label])) lookUp=\(typeLookUp(name, inClass: owner, before: index))\n".data(using: .utf8)!)
			}
			if heldNames.contains(label) {
				arguments.append("\(label.spelledAsArgumentLabel): \(label)")
				continue
			}
			guard let parameterType = parameterTypes[callee][label],
			      let value = passedNil.contains(label) ? "nil" : spelledArgument(name, passing: typeLookUp(name, inClass: owner, before: index), to: parameterType, declaredAs: handedTypes[label])
			else { return nil }
			if value != "nil", case let .closer(record, _) = bodies[owner == 0 ? 0 : membersByClass[owner][0]].statements[index], let unless = record.nilWhileHeld[label] {
				arguments.append("\(label.spelledAsArgumentLabel): (\(unless) ? \(value) : nil)")
				continue
			}
			arguments.append("\(label.spelledAsArgumentLabel): \(value)")
		}
		// The members of `owner` hand their calls passed arguments of one shape (`structuralKey`), so its first member's
		// spell every member's.
		for argument in passedArguments(ofStatementAt: index, inBody: owner == 0 ? 0 : membersByClass[owner][0]) {
			guard let value = spelledValuePath(argument.value, inClass: owner, before: index) else { return nil }
			arguments.append("\(argument.parameterName.spelledAsArgumentLabel): \(value)")
		}
		return arguments
	}

	/// The return of a place that returns what its wrapper would wrap (`BuiltPlaceRecord.returnsInsteadOfBindingItsWrapper`),
	/// at `index` of `owner`'s body, which calls `callee`'s function as the tree does: the value a lazy wrapper's function
	/// builds, or a closure that hands the function what the instantiator forwards, named `forwarded` and spread by label
	/// where it is several values, then what the call passes for each read the function takes as a parameter, as a call
	/// that binds the wrapper hands it (`spelledArguments(toCallOf:inClass:at:)`): a function a lazy cycle inside the fill
	/// closes on takes its cycle parameters, which the return passes from the declarations the fill sees.
	private func spelledReturnInsteadOfWrapper(calling callee: Int, record: BuiltPlaceRecord, inClass owner: Int, at index: Int) -> String? {
		guard let representative = representative(of: callee),
		      let arguments = spelledArguments(toCallOf: callee, inClass: owner, at: index)
		else { return nil }
		// The labels of what the call hands the function, each read by a name of its label, which the closure's parameter is
		// named apart from.
		let labelsHanded = Set(reads[membersByClass[callee][0]].filter { outcomes[callee][$0] == .passed })
			.union(passedArguments(ofStatementAt: index, inBody: owner == 0 ? 0 : membersByClass[owner][0]).map(\.parameterName))
		return Self.returnInsteadOfWrapper(of: record.property, calling: functionNames[callee], forwarding: representative.forwardedProperties, handing: arguments, namesRead: labelsHanded, isErased: record.isErased && representative.functionReturnType == nil)
	}

	/// A fill's return of what `property`'s wrapper would wrap, built by a call of `functionName`, which takes
	/// `forwardedProperties` and then `arguments`, each spelled with its label: a closure that hands the function what the
	/// instantiator forwards, or the value a lazy wrapper's function builds, erased where `isErased`.
	private static func returnInsteadOfWrapper(of property: Property, calling functionName: String, forwarding forwardedProperties: [Property], handing handedArguments: [String] = [], namesRead: Set<String> = [], isErased: Bool) -> String {
		switch property.propertyType {
		case .instantiator,
		     .erasedInstantiator,
		     .sendableInstantiator,
		     .sendableErasedInstantiator:
			let isOnly = forwardedProperties.count == 1
			// The closure's parameter is named apart from each name the arguments it hands read, such as a cycle parameter
			// labeled as the value forwarded, which the closure would otherwise hide.
			var spreadName = "forwarded"
			while namesRead.contains(spreadName) {
				spreadName += "_"
			}
			let forwardedArguments = forwardedProperties.map {
				CallArgument(label: $0.label, source: .forwardedSpread(label: $0.label, isOnly: isOnly, spreadName: spreadName)).spelled
			}
			let builtValue = Expression.call(function: functionName, arguments: (forwardedArguments + handedArguments).joined(separator: ", "))
				.erased(to: property.typeDescription.unwrapped.asInstantiatedType, where: isErased)
				.spelled
			return "return { \(forwardedArguments.isEmpty ? "_" : spreadName) in \(builtValue) }"
		case .lazilyInstantiated,
		     .sendableLazilyInstantiated,
		     // No constant's place returns instead of binding (`NodeRecords` flags only a wrapper's fill), and one would return
		     // its function's value as a lazy wrapper's does.
		     .constant:
			return "return \(Expression.call(function: functionName, arguments: handedArguments.joined(separator: ", ")).erased(to: property.typeDescription.asInstantiatedType, where: isErased).spelled)"
		}
	}

	/// The binding of `property`, or of its rename `rename` where set, to a call of `callee`'s function that hands it
	/// `arguments` after what it is forwarded, `forwardedProperties`.
	private func spelledCall(of callee: Int, binding property: Property, rebindingRenameAs rename: Property?, triedFirst: String? = nil, isErased: Bool, isExtension: Bool, handing arguments: [String], forwarding forwardedProperties: [Property], onOneLine: Bool) -> String {
		Self.spelledCall(ofFunctionNamed: functionNames[callee], binding: property, rebindingRenameAs: rename, triedFirst: triedFirst, isErased: isErased, isExtension: isExtension, handing: arguments, forwarding: forwardedProperties, onOneLine: onOneLine)
	}

	/// The binding of `property` to a call of the function named `functionName`, by the rule
	/// `spelledCall(of:binding:rebindingRenameAs:triedFirst:isErased:isExtension:handing:forwarding:onOneLine:)` spells a
	/// call of a function the layout names.
	static func spelledCall(ofFunctionNamed functionName: String, binding property: Property, rebindingRenameAs rename: Property?, triedFirst: String?, isErased: Bool, isExtension: Bool, handing arguments: [String], forwarding forwardedProperties: [Property], onOneLine: Bool) -> String {
		switch property.propertyType {
		case .instantiator,
		     .erasedInstantiator,
		     .sendableInstantiator,
		     .sendableErasedInstantiator:
			let forwardedArguments = Self.spreadForwardedArguments(of: forwardedProperties)
			return ScopeGenerator.instantiatorDeclaration(
				of: property,
				isExtension: isExtension,
				isErased: isErased,
				handing: functionName,
				forwardedArguments: (forwardedArguments + arguments).joined(separator: ", "),
				onOneLine: onOneLine,
				declaringRename: rename,
				triedFirst: triedFirst,
			)
		case .lazilyInstantiated,
		     .sendableLazilyInstantiated:
			// `rename` is always `nil` here: the tree makes a rename closer only for a loop of builders, whose members are
			// instantiators (`ScopeGenerator.loopRebindingDeclaration(ofRenameOf:)` builds `instantiatorDeclaration`). A lazy
			// member that closed a loop would be a refusal, never a dropped rename.
			let instantiation = ScopeGenerator.lazilyInstantiatedInstantiation(of: property, callingFunctionNamed: functionName, cycleArguments: arguments.joined(separator: ", "), erasedToConcreteExistential: isErased, onOneLine: onOneLine)
			return "\(BindingDeclaration(property: property, rule: .lazilyInstantiated).spelled) = \(triedFirst.map { ScopeGenerator.passing($0, orBuilding: instantiation) } ?? instantiation)"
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
			let call = Expression.call(function: functionName, arguments: arguments.joined(separator: ", ")).erased(to: property.typeDescription.unwrapped, where: isErased).spelled
			// ZZ throwaway: a constant tries a re-entry's wrapper first by instantiating it.
			if let triedFirst, triedFirst.hasSuffix("_reenter") {
				return "\(declaration.spelled) = if let \(triedFirst) { \(triedFirst).instantiate() } else { \(call) }"
			}
			return "\(declaration.spelled) = \(triedFirst.map { ScopeGenerator.passing($0, orBuilding: call) } ?? call)"
		}
	}

	/// The arguments a wrapper's closure hands a builder function of `forwardedProperties`, spread from what it is forwarded.
	private static func spreadForwardedArguments(of forwardedProperties: [Property]) -> [String] {
		let isOnly = forwardedProperties.count == 1
		return forwardedProperties.map {
			CallArgument(label: $0.label, source: .forwardedSpread(label: $0.label, isOnly: isOnly, spreadName: "$0")).spelled
		}
	}

	/// ZZ throwaway: the text with each `⟦name⇢type⟧` spelled as the read of `name` in that type.
	func zzSpelledHanded(_ text: String, inClass owner: Int, before index: Int) -> String? {
		var parts = text.components(separatedBy: "⟦")
		for position in parts.indices.dropFirst() {
			let halves = parts[position].components(separatedBy: "⟧")
			let marker = halves[0].components(separatedBy: "⇢")
			let name = marker[0]
			let declared = type(of: typeLookUp(name, inClass: owner, before: index), label: name)
			let spelled: String
			if let declared, let instance = declared.unwrapped.lazilyInstantiatedInstanceType {
				guard !declared.isOptional || marker[1].hasSuffix("?") else { return nil }
				spelled = instance.unwrapped.asSource == marker[1].replacingOccurrences(of: "?", with: "") ? "\(name)\(declared.isOptional ? "?" : "").instance" : name
			} else {
				spelled = name
			}
			parts[position] = spelled + halves[1]
		}
		return parts.joined()
	}

	/// What a call passes a parameter `label` of type `parameterType` where it passes `declaration`
	/// (its nearest declaration of the label, `typeLookUp(_:inClass:before:)`): the declaration, `nil`, or a wrapper made of a value where
	/// the parameter takes a wrapper.
	func spelledArgument(_ label: String, passing declaration: TypeDeclaration, to parameterType: TypeDescription, declaredAs handedType: TypeDescription? = nil) -> String? {
		guard let declaredType = handedType ?? type(of: declaration, label: label) else {
			return parameterType.isOptional ? "nil" : nil
		}
		if declaredType == parameterType || (parameterType.isOptional && parameterType.unwrapped == declaredType) {
			return label
		} else {
			// The call is one of the function's call sites, whose declarations' types `computeParameterTypes` combined into
			// `parameterType` (`parameterType(combining:)`), so a declaration that is not the parameter's type, or its
			// unwrapped type, is the instance of the lazy wrapper the parameter takes, or, for a cycle parameter a text place
			// reads (typed as the path key types it), a wrapper whose instance, optional or not, the parameter takes, or
			// a wrapper of the instance where the parameter takes a wrapper of its optional, as a seam's deferred parameter
			// beside a cycle parameter the path key types as a wrapper of an optional.
			guard parameterType.unwrapped.lazilyInstantiatedInstanceType == declaredType, !declaredType.isOptional else {
				guard !declaredType.isOptional, let instanceType = declaredType.lazilyInstantiatedInstanceType else {
					// An optional instance, as an only-if-available declaration holds, handed the optional wrapper a cycle function
					// takes for an only-if-available read is mapped into the wrapper, so that the function reads its instance
					// where it is first read. An optional wrapper handed a function that takes the optional instance, as one a
					// `@Sendable` call captures does, is read through the optional.
					if declaredType.isOptional, parameterType.isOptional, let instanceType = declaredType.unwrapped.lazilyInstantiatedInstanceType, instanceType == parameterType.unwrapped {
						return "\(label)?.\(Dependency.lazilyInstantiatedInstancePropertyName)"
					} else {
						return declaredType.isOptional && parameterType.isOptional && parameterType.unwrapped.lazilyInstantiatedInstanceType == declaredType.unwrapped
							? ArgumentSource.optionalWrapper(of: .binding(label: label), wrapperType: parameterType.unwrapped).spelled
							: nil
					}
				}
				let instance = "\(label).\(Dependency.lazilyInstantiatedInstancePropertyName)"
				if instanceType == parameterType || instanceType == parameterType.unwrapped {
					return instance
				} else {
					// The wrapper made here reads the instance where it is first read, as the path key's does.
					guard let parameterInstanceType = parameterType.unwrapped.lazilyInstantiatedInstanceType,
					      parameterInstanceType.isOptional,
					      parameterInstanceType.unwrapped == instanceType
					else { return nil }
					return "\(parameterType.unwrapped.asSource) { \(instance) }"
				}
			}
			return "\(parameterType.unwrapped.asSource) { \(label) }"
		}
	}

	/// The arguments of a construction made before the statement at `index` of `owner`'s body, each read as the receiver
	/// declares it.
	/// `forwardedProperties` are the parameters of the function the values are spelled in, which a read of one of them
	/// reads by name.
	func spelledArgumentValues(_ reads: [PlaceRead], replacedAt replacements: [Int: ValuePath], inClass owner: Int, before index: Int, forwardedProperties: [Property] = [], reboundTypes: [String: TypeDescription] = [String: TypeDescription](), sourceAtMember: (Int, Int) -> ArgumentSource?) -> [String]? {
		var values = [String]()
		let members = owner == 0 ? [0] : membersByClass[owner]
		// The construction a function only the mock root's body calls returns reads as that body does: its reads of a label
		// the root's body sees under the name the mock binds apart (`PlaceRead.rootBodyLabel`) read that name, which the
		// function captures. A construction made before the function's own reads what the function's body sees.
		let readsAsRootBody = owner == 0 || index == statements(ofClass: owner).count && members.allSatisfy { bodies[$0].parent == 0 }
		for (position, read) in reads.enumerated() {
			let readsRootName = readsAsRootBody && read.rootBodyLabel != nil
			let read = readsAsRootBody ? read.readInRootBody : read
			let value: String
			if forwardedProperties.contains(read.property) {
				// The read is of the forwarded property itself, which the parameter declares. A read of another form of its
				// label, such as its instance or its optional, is spelled from its declaration as any other read is.
				value = read.label
			} else if let path = replacements[position] {
				guard let spelled = spelledValuePath(path, inClass: owner, before: index) else { return nil }
				value = spelled
			} else if !readsRootName, members.allSatisfy({ sourceAtMember($0, position) == .nil }) {
				value = "nil"
			} else if let reboundType = reboundTypes[read.label] {
				// The read is of a member of a loop of builders the call's function made again, its nearest declaration.
				guard let spelled = Self.spelledRead(read, declaredAs: reboundType) else { return nil }
				value = spelled
			} else {
				let declaration = typeLookUp(read.label, inClass: owner, before: index)
				if let declaredType = type(of: declaration, label: read.label) {
					if let spelled = Self.spelledRead(read, declaredAs: declaredType) {
						value = spelled
					} else if declaredType.isOptional, let instanceType = declaredType.unwrapped.lazilyInstantiatedInstanceType, read.property.typeDescription == instanceType {
						// A production root's or a seam's own layout has no value to pass a required read from an optional wrapper:
						// it refuses the root rather than pass the wrapper, which does not compile. A deliberate gap beside a mock's
						// layout, whose fill passes the wrapper as below, as 2.4.5 passes it. The other gap of a mock's layout is
						// how it types a rename of its own class's parameter (`computeParameterTypes`).
						guard !readsInstancesThroughTakenWrappers else { return nil }
						// A required read of an optional lazy wrapper's instance is a fill's read of a value the called public mock
						// receives only in an optional wrapper, which the plugin rejects where the build compiles the generated mocks
						// (`publicMockHandsOptionalWrapperOfRequiredValue`). A build that leaves the mock condition inactive compiles
						// no mock and passes the wrapper as 2.4.5 passes it.
						value = read.label
					} else {
						// In a production root's layout, a receive only if available whose label's nearest declaration is neither its
						// type, its optional nor a lazy wrapper, such as a builder of its type, is passed `nil`, as 2.4.6 passes it. A
						// required receive never meets such a declaration, which the plugin's validation rejects. A mock's layout
						// (`hidesDeclarationsAboveLaterOnes`) names such a label apart by type, so the label's declaration there is not
						// what the receive reads; and a layout whose root is passed arguments (`rootPassedArgumentNames`), as every
						// mock's is, a home's included, reads the label from them, as 2.4.5 reads it. Where a mock's nearest declaration
						// of the label is one of the mock's own parameters (`outerDeclarationCount`) holding another type, such as a
						// public mock's call reading a label the mocked type receives as a lazy wrapper of another type, nothing names
						// the label apart: the receive is passed `nil`, as 2.4.5 passes it.
						let isProductionLayout = !hidesDeclarationsAboveLaterOnes && rootPassedArgumentNames.isEmpty && declaredType.unwrapped.lazilyInstantiatedInstanceType == nil
						guard isProductionLayout || declaresOwnParameter(declaration, holdingAnotherTypeThan: read.property.typeDescription, declaredAs: declaredType),
						      read.property.typeDescription.isOptional,
						      !read.property.formsReadByOnlyIfAvailableReceive.contains(Property(label: read.label, typeDescription: declaredType))
						else { return nil }
						value = "nil"
					}
				} else if read.property.typeDescription.isOptional {
					value = "nil"
				} else {
					// A required read nothing declares is a hand-written mock's argument passed the value of its own name, in
					// a build that compiles no generated mock, which the walk passes as that name
					// (`NodeRecords.argumentsPassedTheirOwnName(of:given:)`).
					value = read.label
				}
			}
			values.append(value)
		}
		return values
	}

	/// Whether `declaration` is one of a mock's own parameters, the root's outer declarations, typed `declaredType`, whose
	/// type, optional or lazy wrapper's instance is another type than `receivedType` reads.
	func declaresOwnParameter(_ declaration: TypeDeclaration, holdingAnotherTypeThan receivedType: TypeDescription, declaredAs declaredType: TypeDescription) -> Bool {
		guard hidesDeclarationsAboveLaterOnes, case let .statement(owner: 0, index: index) = declaration, index < outerDeclarationCount else { return false }
		let heldType = declaredType.unwrapped.lazilyInstantiatedInstanceType ?? declaredType
		return heldType.unwrapped != receivedType.unwrapped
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
		} else if declaredType.isOptional, let instanceType = declaredType.unwrapped.lazilyInstantiatedInstanceType, instanceType.isOptional, receivedType == instanceType {
			// A seam's deferred optional parameter's memo that a function takes from its calls, `nil` where a call sees none
			// (`OnlyIfAvailableAnswers.RenameBinding.bound`'s `readsWrapperFromOptionalParameter`): its optional instance,
			// through the optional memo.
			return "\(read.label)?.\(Dependency.lazilyInstantiatedInstancePropertyName) ?? nil"
		} else {
			guard let instanceType = declaredType.lazilyInstantiatedInstanceType, declaredType.isOptional, receivedType.isOptional, receivedType == instanceType else { return nil }
			return "\(read.label)?.\(Dependency.lazilyInstantiatedInstancePropertyName)"
		}
	}
}
