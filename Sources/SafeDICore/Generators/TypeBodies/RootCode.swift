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

/// The code one root's initializer runs before it calls the root's own initializer: a function for each body the root
/// reaches by name (`RootReads.functions`), declared before the first of the root's items that reaches it, and the root's
/// items. A type constructed in place writes its construction where it is bound.
///
/// Every decision is made before it: `TypeBodies` says what a body binds and what answers each read, `RootReads` what this
/// root's calls hand over. The work grows with the text written.
struct RootCode {
	init(of reads: RootReads, in module: TypeBodies, writtenAs form: any TypeCodeForm) {
		self.form = form
		self.reads = reads
		self.module = module
		var allocator = GeneratedNameAllocator(reserving: [])
		functionNames = reads.functions.enumerated().map { index, function in
			index == 0 ? "" : function.sharedName ?? allocator.claim(ScopeGenerator.functionName(toBuildPropertyNamed: function.label))
		}
		makerNames = reads.functions.map { function in
			module.bodies[function.body].items.map { item in
				item.loop < 0 ? "" : allocator.claim("\(ReservedName.builderFunctionNamePrefix)make_\(item.property.label)".spelledAsJoinedIdentifier)
			}
		}
		rowNames = Self.rowNames(of: reads, in: module)
		areRootItemsReadByName = reads.functions.first.map { Self.areItemsReadByName(in: module.bodies[$0.body]) } ?? []
	}

	private let form: any TypeCodeForm
	private let reads: RootReads
	private let module: TypeBodies
	/// The name of each of the root's functions; the root's own is empty.
	private let functionNames: [String]
	/// The name of the function that makes each member of a loop of builders, by function and item.
	private let makerNames: [[String]]
	/// The name each row stands under in its function, by the row's index among the root's.
	private let rowNames: [String]
	/// Whether anything reads the constant that binds each of the root's items.
	private let areRootItemsReadByName: [Bool]

	/// Whether the type of `body`, one of its calls or an alias reads the constant of each item. A mock root binds members of
	/// a loop that only their mates read, which make each again. The work grows with what the body's calls hand over, which
	/// the root writes.
	private static func areItemsReadByName(in body: TypeBody) -> [Bool] {
		let dependencyCount = body.scope.instantiable.dependencies.count
		var areRead = body.items.map { $0.dependency < dependencyCount }
		for answer in body.calls.flatMap(\.answers) + body.reads.map(\.answer) {
			if case let .item(item) = answer {
				areRead[Int(item)] = true
			}
		}
		return areRead
	}

	/// Names each row for the label it is read by, or apart from it where the function's body binds that label itself, or
	/// reads it in two forms. The names are a function's parameters, so each function has names of its own, and a parameter
	/// takes the plain label wherever it can, in the parameters' order: `GeneratedNameAllocator` claims names for one scope
	/// before any is written and would hold a table of the body's own names, which the module has (`TypeBody.ownNames`), for
	/// every function of every root.
	private static func rowNames(of reads: RootReads, in module: TypeBodies) -> [String] {
		var names = [String](repeating: "", count: reads.rows.count)
		let namesOfRootValues = reads.functions.first.map { root in
			(module.bodies[root.body].items.map(\.property) + module.bodies[root.body].forwarded).map(module.bodies[root.body].name(of:))
		} ?? []
		for function in reads.functions {
			let body = module.bodies[function.body]
			var taken = Set<String>()
			for row in body.rows.indices {
				if let value = reads.rows[function.firstRow + row].capturedValue {
					names[function.firstRow + row] = namesOfRootValues[value]
					taken.insert(namesOfRootValues[value])
				}
			}
			for row in body.rowsInParameterOrder {
				let index = function.firstRow + Int(row)
				guard reads.rows[index].exists, reads.rows[index].capturedValue == nil else { continue }
				let label = module.spellings[Int(body.rows[Int(row)].spelling)].label
				var name = label
				var suffix = 1
				while body.ownNames.contains(name) || !taken.insert(name).inserted {
					name = "\(label)_above\(suffix == 1 ? "" : "\(suffix)")".spelledAsJoinedIdentifier
					suffix += 1
				}
				names[index] = name
			}
		}
		return names
	}

	// MARK: Statements

	/// The root's statements, each indented as a root's are.
	func statements() throws -> [GeneratedCode] {
		guard let root = reads.functions.first else { return [] }
		let body = module.bodies[root.body]
		let functionsByRootItem = functionsInOrderDeclared()
		var lines = [String]()
		for (spot, item) in body.items.enumerated() where item.loop < 0 || Int(item.loop) == spot {
			for function in functionsByRootItem[spot] {
				lines += try functionLines(function)
			}
			lines += try itemLines(at: spot, in: 0)
		}
		return lines.isEmpty ? [] : [.text(GeneratedCodeText.indentingNonEmptyLines(of: lines.joined(separator: "\n"), by: TypeKeyBody.rootStatementIndentation))]
	}

	/// The declaration of the function the module calls the root's body by outside every root, each of its lines unindented:
	/// it holds the functions that only it calls by name, as a root does.
	func sharedFunctionLines(named name: String, attributes: String) throws -> [String] {
		guard let function = reads.functions.first else { return [] }
		let (parameters, lines) = try functionParts(0, declaring: functionsInOrderDeclared())
		let header = "static func \(name)(\(parameters)) -> \(module.bodies[function.body].returnedType.asSource) {"
		return [attributes.isEmpty ? header : "\(attributes) \(header)"] + lines.map { GeneratedCodeText.indentingNonEmptyLines(of: $0, by: ScopeGenerator.standardIndent) } + ["}"]
	}

	/// The functions declared before each of the root's items: in the order a walk first reaches the loop of calls each is
	/// in, then its own, and last the one only that item calls.
	private func functionsInOrderDeclared() -> [[Int]] {
		var callCount = [Int](repeating: 0, count: reads.functions.count)
		var isCalledByItemItIsDeclaredBefore = [Bool](repeating: false, count: reads.functions.count)
		var firstOfLoop = [Int32: Int]()
		for (caller, function) in reads.functions.enumerated() where function.sharedName == nil {
			let loop = module.bodies[function.body].loopOfCalls
			firstOfLoop[loop] = firstOfLoop[loop] ?? caller
			for call in module.bodies[function.body].calls where !call.isInPlace {
				let called = reads.function(ofBody: call.body)
				callCount[called] += 1
				isCalledByItemItIsDeclaredBefore[called] = caller == 0 && Int(call.spot) == reads.functions[called].firstRootItem
			}
		}
		let positions = reads.functions.enumerated().map { index, function in
			(loop: firstOfLoop[module.bodies[function.body].loopOfCalls] ?? index, own: index)
		}
		var functionsByRootItem = [[Int]](repeating: [], count: reads.functions.first.map { module.bodies[$0.body].items.count } ?? 0)
		for function in reads.functions.indices.dropFirst().filter({ reads.functions[$0].sharedName == nil }).sorted(by: { positions[$0] < positions[$1] }) {
			functionsByRootItem[reads.functions[function].firstRootItem].append(function)
		}
		for item in functionsByRootItem.indices {
			if let last = functionsByRootItem[item].firstIndex(where: { callCount[$0] == 1 && isCalledByItemItIsDeclaredBefore[$0] }) {
				functionsByRootItem[item].append(functionsByRootItem[item].remove(at: last))
			}
		}
		return functionsByRootItem
	}

	/// The function that builds a type, each of its lines unindented.
	private func functionLines(_ index: Int) throws -> [String] {
		let body = module.bodies[reads.functions[index].body]
		let (parameters, lines) = try functionParts(index, declaring: [])
		return Self.function(named: functionNames[index], taking: parameters, isSendable: body.isSendable, returning: body.returnedType, writing: lines)
	}

	/// What a function takes and the lines within it, `functionsByItem` declared before each of its items.
	private func functionParts(_ index: Int, declaring functionsByItem: [[Int]]) throws -> (parameters: String, lines: [String]) {
		let function = reads.functions[index]
		let body = module.bodies[function.body]
		let rows = body.rowsInParameterOrder.compactMap { parameter(ofRow: Int($0), in: index) }
		// A name can be a typealias of a closure in one type's module and a struct in another's, so what a type's function
		// spells is what that type takes and hands on.
		let parameters = (body.forwarded + rows + form.parameters(ofBody: function.body)).initializerFunctionParametersSource(amongTypesDeclaredEscaping: body.scope.typesDeclaredEscaping)
		var lines = [String]()
		for (spot, item) in body.items.enumerated() where item.loop < 0 || Int(item.loop) == spot {
			for function in functionsByItem.isEmpty ? [] : functionsByItem[spot] {
				lines += try functionLines(function)
			}
			lines += try itemLines(at: spot, in: index)
		}
		lines += form.linesBeforeConstruction(ofBody: function.body)
		let construction = construction(of: function.body, inPlaceAt: nil, erasedTo: body.mockConstruction.isErasedToBuiltAs ? body.mockConstruction.builtAs : nil) { read in
			source(of: body.reads[Int(read)].answer, given: body.reads[Int(read)].form, in: index)
		}
		lines.append((lines.isEmpty ? construction : "return \(construction)") + Self.comment(onConstructionOf: body))
		return (parameters, lines)
	}

	/// What ends the line that constructs the type of `body`: why a type whose own initializer SafeDI generates is built
	/// inline, where it is.
	private static func comment(onConstructionOf body: TypeBody) -> String {
		body.scope.builtInlineSeamComment.map { " \($0)" } ?? ""
	}

	private static func function(named name: String, taking parameters: String, isSendable: Bool, returning type: TypeDescription, writing lines: [String]) -> [String] {
		["\(ScopeGenerator.localFunctionPrefix(isSendable: isSendable))func \(name)(\(parameters)) -> \(type.asSource) {"]
			+ lines.map { GeneratedCodeText.indentingNonEmptyLines(of: $0, by: ScopeGenerator.standardIndent) }
			+ ["}"]
	}

	/// What binds the item at `spot`, or the loop of builders it is the first member of: a function that makes each member,
	/// which any of them calls to have a mate made again, then the bindings.
	private func itemLines(at spot: Int, in function: Int) throws -> [String] {
		let body = module.bodies[reads.functions[function].body]
		guard body.items[spot].loop >= 0 else { return linesOfForm(before: spot, in: function) + [binding(at: spot, in: function)] }
		var members = [Int]()
		var member = spot
		while member >= 0 {
			GenerationWork.record(1, by: .writingLoopsOfRoot)
			members.append(member)
			member = Int(body.items[member].nextInLoop)
		}
		return members.flatMap { linesOfForm(before: $0, in: function) } + members.flatMap { member in
			Self.function(named: makerNames[function][member], taking: "", isSendable: body.isMadeInSendableFunction(member), returning: body.items[member].property.typeDescription, writing: [value(at: member, in: function)])
		} + members.filter { function > 0 || areRootItemsReadByName[$0] }.map { member in
			"let \(body.name(of: body.items[member].property)) = \(makerNames[function][member])()"
		}
	}

	/// What the form writes before the item at `spot`.
	private func linesOfForm(before spot: Int, in function: Int) -> [String] {
		let caller = reads.functions[function].body
		return switch module.bodies[caller].items[spot].kind {
		case let .built(_, call, _): form.lines(before: TypeCodeCall(caller: caller, call: call))
		case .alias, .unavailable: []
		}
	}

	private func binding(at spot: Int, in function: Int) -> String {
		let body = module.bodies[reads.functions[function].body]
		let declared = body.items[spot].property
		let property = Property(label: body.name(of: declared), typeDescription: declared.typeDescription)
		switch body.items[spot].kind {
		case .unavailable:
			return "let \(property.asSource) = \(value(at: spot, in: function))"
		case let .alias(fulfilling, read, isErased, reference):
			let source = source(of: body.reads[Int(read)].answer, given: body.reads[Int(read)].form, in: function)
			let code = source.exists
				? ScopeGenerator.aliasDeclaration(of: property, fulfilledBy: source.value, ofType: fulfilling.typeDescription, erasedToConcreteExistential: isErased, fulfillingValueMayBeOptional: source.form.contains(.mayBeNil))
				: "let \(property.asSource) = nil"
			return ScopeGenerator.referencingDeclaration(of: code, by: reference)
		case let .built(built, call, isErased):
			let instantiable = module.bodies[Int(built)].scope.instantiable
			let isExtension = instantiable.declarationType == .extensionType
			let rule: BindingDeclaration.AnnotationRule = if property.propertyType.isConstant {
				.constant(isErased: isErased, constructedTypeIsPropertyType: property.typeDescription == instantiable.concreteInstantiable, hasBuilderFunction: !body.calls[Int(call)].isInPlace, isExtension: isExtension)
			} else if property.propertyType.isAnyInstantiator {
				.instantiator(isExtension: isExtension, constructionSpellsPropertyType: property.typeDescription.asSource == property.typeDescription.unwrapped.spelledForConstruction)
			} else {
				.lazilyInstantiated
			}
			let comment = body.calls[Int(call)].isInPlace ? Self.comment(onConstructionOf: module.bodies[Int(built)]) : ""
			return "\(BindingDeclaration(property: property, rule: rule).spelled) = \(value(at: spot, in: function))\(comment)"
		}
	}

	// MARK: Values

	/// The value of the item at `spot`.
	private func value(at spot: Int, in function: Int) -> String {
		let body = module.bodies[reads.functions[function].body]
		let property = body.items[spot].property
		switch body.items[spot].kind {
		case .unavailable:
			return "nil"
		case let .alias(_, read, _, _):
			return source(of: body.reads[Int(read)].answer, given: body.reads[Int(read)].form, in: function).value
		case let .built(built, call, isErased):
			let place = TypeCodeCall(caller: reads.functions[function].body, call: call)
			let call = body.calls[Int(call)]
			guard !call.isInPlace else {
				let constructed = module.bodies[Int(built)]
				return construction(of: Int(built), inPlaceAt: place, erasedTo: isErased || constructed.mockConstruction.isErasedToBuiltAs ? property.typeDescription.unwrapped : nil) { read in
					guard case let .row(row) = constructed.reads[Int(read)].answer else { return Source() }
					return source(of: call.answers[Int(row)], given: call.forms[Int(row)], in: function)
				}
			}
			let called = reads.function(ofBody: built)
			let arguments = arguments(of: call, at: place, calling: called, in: function).map(\.spelled)
			if property.propertyType.isConstant {
				return Expression.call(function: functionNames[called], arguments: arguments.joined(separator: ", ")).erased(to: property.typeDescription.unwrapped, where: isErased).spelled
			} else if property.propertyType.isAnyInstantiator {
				let forwarded = TypeKeyLayout.spreadForwardedArguments(of: module.bodies[Int(built)].forwarded)
				return ScopeGenerator.instantiatorExpression(of: property, spelledForConstruction: property.typeDescription.unwrapped.spelledForConstruction, isErased: isErased, handing: functionNames[called], forwardedArguments: (forwarded + arguments).joined(separator: ", "), onOneLine: false)
			} else {
				return ScopeGenerator.lazilyInstantiatedInstantiation(of: property, callingFunctionNamed: functionNames[called], cycleArguments: arguments.joined(separator: ", "), erasedToConcreteExistential: isErased)
			}
		}
	}

	/// The construction of the type of the body `built`, each read of its construction function handed what `source` finds.
	private func construction(of built: Int, inPlaceAt call: TypeCodeCall?, erasedTo erasedType: TypeDescription?, reading source: (_ read: Int32) -> Source) -> String {
		let body = module.bodies[built]
		let instantiable = body.scope.instantiable
		let target: ConstructionTarget = if body.usesHandWrittenMock {
			.mock(instantiable.concreteInstantiable, name: instantiable.customMockName ?? InstantiableVisitor.mockMethodName)
		} else if instantiable.declarationType == .extensionType {
			.instantiate(instantiable.concreteInstantiable)
		} else {
			.initializer(instantiable.concreteInstantiable)
		}
		let arguments = body.arguments.map { argument in
			switch argument {
			case let .read(label, read):
				TypeConstruction.Argument(label: label, value: source(read).value)
			case let .bound(label, value):
				TypeConstruction.Argument(label: label, value: value)
			}
		}
		let construction = TypeConstruction(target: body.constructionFunction == nil ? .incorrectlyConfigured(target) : target, arguments: arguments, erasedType: erasedType)
		return form.spelled(construction, ofBody: built, inPlaceAt: call)
	}

	/// What `call`, made at `place`, of the function `called` hands each parameter that is a row of its body, then what the
	/// form adds.
	private func arguments(of call: TypeBody.Call, at place: TypeCodeCall, calling called: Int, in function: Int) -> [TypeConstruction.Argument] {
		let body = module.bodies[Int(call.body)]
		return body.rowsInParameterOrder.compactMap { row in
			let index = reads.index(ofRow: row, in: called)
			let taken = reads.rows[index]
			guard taken.exists, taken.capturedValue == nil else { return nil }
			let source = source(of: call.answers[Int(row)], given: call.forms[Int(row)], in: function)
			let value = taken.form.contains(.isLazy)
				? wrapped(source, of: module.spellings[Int(body.rows[Int(row)].spelling)].typeDescription, as: taken)
				: source.value
			return TypeConstruction.Argument(label: rowNames[index].spelledAsArgumentLabel, value: value)
		} + form.arguments(of: place)
	}

	/// The parameter the row is, or `nil` where no call has a value for it or the function captures the value.
	private func parameter(ofRow row: Int, in function: Int) -> Property? {
		let index = reads.functions[function].firstRow + row
		let taken = reads.rows[index]
		guard taken.exists, taken.capturedValue == nil else { return nil }
		let body = module.bodies[reads.functions[function].body]
		var type = module.spellings[Int(body.rows[row].spelling)].typeDescription
		if taken.form.contains(.isLazy) {
			type = Self.wrapper(of: type, as: taken)
		} else if taken.form.contains(.mayBeNil) {
			type = .optional(type)
		}
		return Property(label: rowNames[index], typeDescription: type)
	}

	private static func wrapper(of type: TypeDescription, as taken: RootReads.Row) -> TypeDescription {
		.simple(name: isSendable(taken) ? Dependency.sendableLazilyInstantiatedType : Dependency.lazilyInstantiatedType, generics: [taken.form.contains(.mayBeNil) ? .optional(type) : type])
	}

	/// Whether the wrapper a row takes is the `Sendable` one: a `@Sendable` function captures it and no call has a plain one, or
	/// every call has a `Sendable` one.
	private static func isSendable(_ taken: RootReads.Row) -> Bool {
		taken.isCapturedAsSendable || !taken.form.contains(.isNotSendableWrapper)
	}

	/// `source` as the lazy wrapper `taken` takes: the wrapper that holds it where that is of the same type.
	private func wrapped(_ source: Source, of type: TypeDescription, as taken: RootReads.Row) -> String {
		if source.exists, source.form.contains(.isLazy), source.form.contains(.isNotSendableWrapper) != Self.isSendable(taken), source.form.contains(.mayBeNil) == taken.form.contains(.mayBeNil) {
			source.expression
		} else {
			ScopeGenerator.wrapperClosure(of: Self.wrapper(of: type, as: taken).asSource, calling: source.value, onOneLine: true)
		}
	}

	/// What a read finds.
	private struct Source {
		var expression = "nil"
		var form = ReadForm()

		var exists: Bool {
			form.contains(.exists)
		}

		/// The value, read out of the wrapper that holds it.
		var value: String {
			form.contains(.isLazy) ? "\(expression).\(Dependency.lazilyInstantiatedInstancePropertyName)" : expression
		}
	}

	private func source(of answer: TypeBody.Answer, given form: ReadForm, in function: Int) -> Source {
		let body = module.bodies[reads.functions[function].body]
		return switch answer {
		case let .item(item):
			Source(expression: body.name(of: body.items[Int(item)].property), form: form)
		case let .made(item):
			Source(expression: "\(makerNames[function][Int(item)])()", form: form)
		case let .forwarded(position):
			Source(expression: body.name(of: body.forwarded[Int(position)]), form: form)
		case let .row(row):
			if reads.rows[reads.index(ofRow: row, in: function)].exists {
				Source(expression: rowNames[reads.index(ofRow: row, in: function)], form: reads.form(of: answer, given: form, in: function))
			} else {
				Source()
			}
		case .nothing:
			Source()
		}
	}
}
