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
	init(of reads: RootReads, in module: TypeBodies) {
		self.reads = reads
		self.module = module
		var allocator = GeneratedNameAllocator(reserving: [])
		functionNames = reads.functions.enumerated().map { index, function in
			index == 0 ? "" : allocator.claim(ScopeGenerator.functionName(toBuildPropertyNamed: function.label))
		}
		makerNames = reads.functions.map { function in
			module.bodies[function.body].items.map { item in
				item.loop < 0 ? "" : allocator.claim("\(ReservedName.builderFunctionNamePrefix)make_\(item.property.label)".spelledAsJoinedIdentifier)
			}
		}
		rowNames = Self.rowNames(of: reads, in: module)
		heldNames = reads.mayCaptureNonSendableWrapper ? Self.heldNames(of: reads, in: module, claimingWith: &allocator) : [:]
	}

	private let reads: RootReads
	private let module: TypeBodies
	/// The name of each of the root's functions; the root's own is empty.
	private let functionNames: [String]
	/// The name of the function that makes each member of a loop of builders, by function and item.
	private let makerNames: [[String]]
	/// The name each row stands under in its function, by the row's index among the root's.
	private let rowNames: [String]
	/// The name a function holds the value of the lazy wrapper of each name under (`holds(for:calling:in:holding:)`), apart from the
	/// names of the functions; empty for a root no `@Sendable` function of which captures a plain wrapper.
	private let heldNames: [String: String]

	/// Names each row for the label it is read by, or apart from it where the function's body binds that label itself, or
	/// reads it in two forms. The names are a function's parameters, so each function has names of its own, and a parameter
	/// takes the plain label wherever it can, in the parameters' order: `GeneratedNameAllocator` claims names for one scope
	/// before any is written and would hold a table of the body's own names, which the module has (`TypeBody.ownNames`), for
	/// every function of every root.
	private static func rowNames(of reads: RootReads, in module: TypeBodies) -> [String] {
		var names = [String](repeating: "", count: reads.rows.count)
		let rootItems = reads.functions.first.map { module.bodies[$0.body].items } ?? []
		for function in reads.functions {
			let body = module.bodies[function.body]
			var taken = Set<String>()
			for row in body.rows.indices {
				if let item = reads.rows[function.firstRow + row].capturedItem {
					names[function.firstRow + row] = rootItems[item].property.label
					taken.insert(rootItems[item].property.label)
				}
			}
			for row in body.rowsInParameterOrder {
				let index = function.firstRow + Int(row)
				guard reads.rows[index].exists, reads.rows[index].capturedItem == nil else { continue }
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

	/// Names what holds the value of each wrapper that is not `Sendable` and that a function of the root's binds or is
	/// forwarded, by the wrapper's name, so one name serves every function that holds a wrapper of that name.
	private static func heldNames(of reads: RootReads, in module: TypeBodies, claimingWith allocator: inout GeneratedNameAllocator) -> [String: String] {
		var heldNames = [String: String]()
		for function in reads.functions {
			let body = module.bodies[function.body]
			for property in body.items.map(\.property) + body.forwarded where property.propertyType.isNonSendableWrapper && heldNames[property.label] == nil {
				heldNames[property.label] = allocator.claim("\(ReservedName.builderFunctionNamePrefix)held_\(property.label)".spelledAsJoinedIdentifier)
			}
		}
		return heldNames
	}

	// MARK: Statements

	/// The root's statements, each indented as a root's are.
	func statements() throws -> [GeneratedCode] {
		guard let root = reads.functions.first else { return [] }
		let body = module.bodies[root.body]
		let functionsByRootItem = functionsInOrderDeclared()
		var lines = [String]()
		var held = Set<String>()
		for (spot, item) in body.items.enumerated() where item.loop < 0 || Int(item.loop) == spot {
			for function in functionsByRootItem[spot] {
				lines += try functionLines(function)
			}
			lines += try itemLines(at: spot, in: 0, holding: &held)
		}
		return lines.isEmpty ? [] : [.text(GeneratedCodeText.indentingNonEmptyLines(of: lines.joined(separator: "\n"), by: TypeKeyBody.rootStatementIndentation))]
	}

	/// The functions declared before each of the root's items: in the order a walk first reaches the loop of calls each is
	/// in, then its own, and last the one only that item calls.
	private func functionsInOrderDeclared() -> [[Int]] {
		var callCount = [Int](repeating: 0, count: reads.functions.count)
		var isCalledByItemItIsDeclaredBefore = [Bool](repeating: false, count: reads.functions.count)
		var firstOfLoop = [Int32: Int]()
		for (caller, function) in reads.functions.enumerated() {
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
		for function in reads.functions.indices.dropFirst().sorted(by: { positions[$0] < positions[$1] }) {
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
		let function = reads.functions[index]
		let body = module.bodies[function.body]
		let rows = body.rowsInParameterOrder.compactMap { parameter(ofRow: Int($0), in: index) }
		// A name can be a typealias of a closure in one type's module and a struct in another's, so what a type's function
		// spells is what that type takes and hands on.
		let parameters = (body.forwarded + rows).initializerFunctionParametersSource(amongTypesDeclaredEscaping: body.scope.typesDeclaredEscaping)
		var lines = [String]()
		var held = Set<String>()
		for (spot, item) in body.items.enumerated() where item.loop < 0 || Int(item.loop) == spot {
			lines += try itemLines(at: spot, in: index, holding: &held)
		}
		let construction = construction(of: function.body) { read in
			source(of: body.reads[Int(read)].answer, given: body.reads[Int(read)].form, in: index)
		}
		lines.append((lines.isEmpty ? construction : "return \(construction)") + Self.comment(onConstructionOf: body))
		return Self.function(named: functionNames[index], taking: parameters, isSendable: body.isSendable, returning: body.scope.instantiable.concreteInstantiable, writing: lines)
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
	/// which any of them calls to have a mate made again, then the bindings. Before them stands what holds the lazy values they
	/// capture that `held` does not name yet.
	private func itemLines(at spot: Int, in function: Int, holding held: inout Set<String>) throws -> [String] {
		let body = module.bodies[reads.functions[function].body]
		guard body.items[spot].loop >= 0 else {
			let statements = holds(before: spot, in: function, holding: &held)
			return statements + [binding(at: spot, in: function, held: held)]
		}
		var members = [Int]()
		var member = spot
		while member >= 0 {
			GenerationWork.record(1, by: .writingLoopsOfRoot)
			members.append(member)
			member = Int(body.items[member].nextInLoop)
		}
		let statements = members.flatMap { holds(before: $0, in: function, holding: &held) }
		return statements + members.flatMap { member in
			Self.function(named: makerNames[function][member], taking: "", isSendable: body.isMadeInSendableFunction(member), returning: body.items[member].property.typeDescription, writing: [value(at: member, in: function, held: held)])
		} + members.map { member in
			"let \(body.items[member].property.label) = \(makerNames[function][member])()"
		}
	}

	/// What stands before the item at `spot`, or before its loop, to hold the values its call captures or hands on held: a call
	/// a closure makes later, and which captures nothing in a `@Sendable` function, holds them inside the closure
	/// (`value(at:in:held:)`).
	private func holds(before spot: Int, in function: Int, holding held: inout Set<String>) -> [String] {
		let body = module.bodies[reads.functions[function].body]
		guard case let .built(built, callIndex, _) = body.items[spot].kind else { return [] }
		let call = body.calls[Int(callIndex)]
		guard !call.isInPlace, call.isInSendableFunction || body.items[spot].property.propertyType.isConstant else { return [] }
		return holds(for: call, calling: reads.function(ofBody: built), in: function, holding: &held)
	}

	/// What holds the value of each plain lazy wrapper that `call` of the function `called` captures in a `@Sendable` function,
	/// or hands to a parameter that takes the value held, for those `held` does not name yet.
	///
	/// Swift refuses to capture the wrapper where it checks captures strictly (Swift 6.2: "capture of 'amber' with
	/// non-Sendable type 'LazilyInstantiated<Amber>' in a '@Sendable' closure"), so the value is made there when the
	/// statement runs, and is captured itself. Elsewhere a closure that reads the wrapper is captured, and the value stays lazy.
	/// That closure is captured in the wrapper’s place because Swift 6.2 warns of the wrapper there too, being of a module in the
	/// Swift 6 language mode ("capture of 'amber' with non-Sendable type 'LazilyInstantiated<Amber>' in a '@Sendable' closure;
	/// this is an error in the Swift 6 language mode"), which stops a build that treats warnings as errors.
	/// `hasFeature(StrictConcurrency)` is true in the Swift 6 language mode and with complete checking in Swift 5, where
	/// `swift(>=6)` is false.
	private func holds(for call: TypeBody.Call, calling called: Int, in function: Int, holding held: inout Set<String>) -> [String] {
		let body = module.bodies[Int(call.body)]
		var values = [String]()
		var wrappers = [String]()
		for row in body.rowsInParameterOrder {
			let source = source(of: call.answers[Int(row)], given: call.forms[Int(row)], in: function)
			guard let name = heldName(of: source, handedTo: reads.rows[reads.index(ofRow: row, in: called)], by: call), held.insert(name).inserted else { continue }
			let declaration = "let \(name): @Sendable () -> \(module.spellings[Int(body.rows[Int(row)].spelling)].typeDescription.asSource)"
			values.append("\(declaration) = { [value = \(source.value)] in value }")
			wrappers.append("\(declaration) = { [read = { \(source.value) }] in read() }")
		}
		return values.isEmpty ? [] : ["#if hasFeature(StrictConcurrency)"] + values + ["#else"] + wrappers + ["#endif"]
	}

	/// The name the value of `source` is held under where `call` captures it in a `@Sendable` function or hands it to a row
	/// that takes it held: that of a plain lazy wrapper, or `nil` for anything else.
	private func heldName(of source: Source, handedTo taken: RootReads.Row, by call: TypeBody.Call) -> String? {
		guard !source.isHeld, taken.exists, taken.capturedItem == nil, call.isInSendableFunction || taken.isHeld, source.form.isSuperset(of: [.isLazy, .isNotSendableWrapper]) else { return nil }
		return heldNames[source.expression]
	}

	private func binding(at spot: Int, in function: Int, held: Set<String>) -> String {
		let body = module.bodies[reads.functions[function].body]
		let property = body.items[spot].property
		switch body.items[spot].kind {
		case .unavailable:
			return "let \(property.asSource) = \(value(at: spot, in: function, held: held))"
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
			return "\(BindingDeclaration(property: property, rule: rule).spelled) = \(value(at: spot, in: function, held: held))\(comment)"
		}
	}

	// MARK: Values

	/// The value of the item at `spot`, where `held` names the values held already.
	private func value(at spot: Int, in function: Int, held: Set<String>) -> String {
		let body = module.bodies[reads.functions[function].body]
		let property = body.items[spot].property
		switch body.items[spot].kind {
		case .unavailable:
			return "nil"
		case let .alias(_, read, _, _):
			return source(of: body.reads[Int(read)].answer, given: body.reads[Int(read)].form, in: function).value
		case let .built(built, call, isErased):
			let call = body.calls[Int(call)]
			guard !call.isInPlace else {
				let constructed = module.bodies[Int(built)]
				let construction = construction(of: Int(built)) { read in
					guard case let .row(row) = constructed.reads[Int(read)].answer else { return Source() }
					return source(of: call.answers[Int(row)], given: call.forms[Int(row)], in: function)
				}
				return Expression.spelledConstruction(construction).erased(to: property.typeDescription.unwrapped, where: isErased).spelled
			}
			let called = reads.function(ofBody: built)
			let arguments = arguments(of: call, calling: called, in: function)
			var held = held
			let statements = property.propertyType.isConstant ? [] : holds(for: call, calling: called, in: function, holding: &held)
			if property.propertyType.isConstant {
				return Expression.call(function: functionNames[called], arguments: arguments.joined(separator: ", ")).erased(to: property.typeDescription.unwrapped, where: isErased).spelled
			} else if property.propertyType.isAnyInstantiator {
				let forwarded = TypeKeyLayout.spreadForwardedArguments(of: module.bodies[Int(built)].forwarded)
				return ScopeGenerator.instantiatorExpression(of: property, spelledForConstruction: property.typeDescription.unwrapped.spelledForConstruction, isErased: isErased, handing: functionNames[called], forwardedArguments: (forwarded + arguments).joined(separator: ", "), onOneLine: false, after: statements)
			} else {
				return ScopeGenerator.lazilyInstantiatedInstantiation(of: property, callingFunctionNamed: functionNames[called], cycleArguments: arguments.joined(separator: ", "), erasedToConcreteExistential: isErased, after: statements)
			}
		}
	}

	/// The construction of the type of the body `built`, each read of its initializer handed what `source` finds.
	private func construction(of built: Int, reading source: (_ read: Int32) -> Source) -> String {
		let body = module.bodies[built]
		let instantiable = body.scope.instantiable
		let target: ConstructionTarget = instantiable.declarationType == .extensionType ? .instantiate(instantiable.concreteInstantiable) : .initializer(instantiable.concreteInstantiable)
		guard instantiable.initializer != nil else { return Expression.construction(.incorrectlyConfigured(target), arguments: "").spelled }
		let arguments = body.arguments.map { argument in
			switch argument {
			case let .read(label, read):
				"\(label): \(source(read).value)"
			case let .spelled(spelled):
				spelled
			}
		}
		return Expression.construction(target, arguments: arguments.joined(separator: ", ")).spelled
	}

	/// What `call` of the function `called` hands each parameter that is a row of its body.
	private func arguments(of call: TypeBody.Call, calling called: Int, in function: Int) -> [String] {
		let body = module.bodies[Int(call.body)]
		return body.rowsInParameterOrder.compactMap { row in
			let index = reads.index(ofRow: row, in: called)
			let taken = reads.rows[index]
			guard taken.exists, taken.capturedItem == nil else { return nil }
			var source = source(of: call.answers[Int(row)], given: call.forms[Int(row)], in: function)
			if let held = heldName(of: source, handedTo: taken, by: call) {
				source = Source(expression: held, form: source.form, isHeld: true)
			}
			let value = if taken.isHeld {
				source.isHeld ? source.expression : "{ \(source.value) }"
			} else if taken.form.contains(.isLazy) {
				wrapped(source, of: module.spellings[Int(body.rows[Int(row)].spelling)].typeDescription, as: taken)
			} else {
				source.value
			}
			return "\(rowNames[index].spelledAsArgumentLabel): \(value)"
		}
	}

	/// The parameter the row is, or `nil` where no call has a value for it or the function captures the value.
	private func parameter(ofRow row: Int, in function: Int) -> Property? {
		let index = reads.functions[function].firstRow + row
		let taken = reads.rows[index]
		guard taken.exists, taken.capturedItem == nil else { return nil }
		let body = module.bodies[reads.functions[function].body]
		var type = module.spellings[Int(body.rows[row].spelling)].typeDescription
		if taken.isHeld {
			type = .attributed(.closure(arguments: [], isAsync: false, doesThrow: false, returnType: taken.form.contains(.mayBeNil) ? .optional(type) : type), specifiers: [], attributes: ["Sendable"])
		} else if taken.form.contains(.isLazy) {
			type = Self.wrapper(of: type, as: taken)
		} else if taken.form.contains(.mayBeNil) {
			type = .optional(type)
		}
		return Property(label: rowNames[index], typeDescription: type)
	}

	private static func wrapper(of type: TypeDescription, as taken: RootReads.Row) -> TypeDescription {
		.simple(name: isSendable(taken) ? Dependency.sendableLazilyInstantiatedType : Dependency.lazilyInstantiatedType, generics: [taken.form.contains(.mayBeNil) ? .optional(type) : type])
	}

	/// Whether the wrapper a row that is not held takes is the `Sendable` one: a `@Sendable` function captures it, or every call has one.
	private static func isSendable(_ taken: RootReads.Row) -> Bool {
		taken.isCaptured || !taken.form.contains(.isNotSendableWrapper)
	}

	/// `source` as the lazy wrapper `taken` takes: the wrapper that holds it where that is of the same type.
	private func wrapped(_ source: Source, of type: TypeDescription, as taken: RootReads.Row) -> String {
		if source.exists, !source.isHeld, source.form.contains(.isLazy), source.form.contains(.isNotSendableWrapper) != Self.isSendable(taken), source.form.contains(.mayBeNil) == taken.form.contains(.mayBeNil) {
			source.expression
		} else {
			ScopeGenerator.wrapperClosure(of: Self.wrapper(of: type, as: taken).asSource, calling: source.value, onOneLine: true)
		}
	}

	/// What a read finds.
	private struct Source {
		var expression = "nil"
		var form = ReadForm()
		/// Whether the expression names what holds the value of a plain lazy wrapper (`holds(for:calling:in:holding:)`), which is
		/// called for it.
		var isHeld = false

		var exists: Bool {
			form.contains(.exists)
		}

		/// The value, read out of the wrapper that holds it.
		var value: String {
			if isHeld {
				"\(expression)()"
			} else if form.contains(.isLazy) {
				"\(expression).\(Dependency.lazilyInstantiatedInstancePropertyName)"
			} else {
				expression
			}
		}
	}

	private func source(of answer: TypeBody.Answer, given form: ReadForm, in function: Int) -> Source {
		let body = module.bodies[reads.functions[function].body]
		return switch answer {
		case let .item(item):
			Source(expression: body.items[Int(item)].property.label, form: form)
		case let .made(item):
			Source(expression: "\(makerNames[function][Int(item)])()", form: form)
		case let .forwarded(position):
			Source(expression: body.forwarded[Int(position)].label, form: form)
		case let .row(row):
			source(ofRow: reads.index(ofRow: row, in: function), form: reads.form(of: answer, given: form, in: function))
		case .nothing, .notBoundYet:
			Source()
		}
	}

	private func source(ofRow row: Int, form: ReadForm) -> Source {
		let taken = reads.rows[row]
		guard taken.exists else { return Source() }
		// A function that captures a wrapper of the root's captures the wrapper itself, and holds it for those that take it held.
		return Source(expression: rowNames[row], form: form, isHeld: taken.isHeld && taken.capturedItem == nil)
	}
}
