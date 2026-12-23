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

/// The bodies of a module's types, each made once for the module and read by every root that reaches its type (`TypeBody`):
/// what each binds, what it reads from above, and what answers each read, settled for all of them together.
///
/// Made in the driver's serial phase from the module's declarations (`TypeFactsModuleDeclarations`), and dropped once the
/// roots' code is laid out from it.
struct TypeBodies: Sendable {
	/// - Parameter boundByRoots: What each root of the declarations binds before its items, in their order; empty where none
	///   binds anything.
	/// - Throws: What an initializer's arguments throw.
	init(of declarations: TypeFactsModuleDeclarations, boundByRoots: [TypeBody.RootBindings], declaredTypeNames: DeclaredTypeNames) throws {
		var pending = [(body: Int, declaration: Int)]()
		for (position, root) in declarations.roots.enumerated() {
			let boundByRoot = boundByRoots.indices.contains(position) ? boundByRoots[position] : TypeBody.RootBindings()
			roots.append(index(of: root, in: declarations, isSendable: false, isRoot: true, boundByRoot: boundByRoot, pending: &pending))
		}
		// The first root's bodies come first.
		pending.reverse()
		while let next = pending.popLast() {
			try bind(next.body, as: next.declaration, in: declarations, declaredTypeNames: declaredTypeNames, pending: &pending)
		}
		settleReads()
		if declarations.forMockGeneration {
			hideValuesOfOtherForms()
		}
		orderRows()
		for index in bodies.indices {
			listUsesOfRows(ofBody: index)
		}
		markLoopMembersMadeInSendableFunctions()
		markCaptures()
	}

	/// The body of each root of the declarations, in their order.
	private(set) var roots = [Int]()
	private(set) var bodies = [TypeBody]()
	/// Each value some body reads, by its index.
	private(set) var values = [TypeBody.ReadValue]()
	/// Each way some read spells the property of a value, its type unwrapped: `any Service` and `Service` are one value.
	private(set) var spellings = [Property]()

	private struct Key: Hashable {
		let record: ObjectIdentifier
		let isSendable: Bool
		/// A root another root builds has a body of its own as the root it is, which constructs nothing.
		let isRoot: Bool
		/// A mock builds a type with its hand-written mock method where the method's type fits the property.
		let usesHandWrittenMock: Bool
		/// A mock's function of a type without a configuration returns the type its property asks for.
		let builtAs: TypeDescription?
		let isErasedToBuiltAs: Bool
	}

	private var indexByKey = [Key: Int32]()
	private struct Spelling: Hashable {
		let value: Int32
		let type: String
	}

	private var indexByValue = [TypeBody.ReadValue: Int32]()
	private var indexBySpelling = [Spelling: Int32]()

	/// Where a body binds a label: its items, in build order, then what it is forwarded.
	private enum Binding {
		case item(Int32)
		case forwarded(Int32)
	}

	/// What a body being added holds until its reads are settled.
	private struct Unsettled {
		var bindingsByLabel = [String: [Binding]]()
		/// The reads of what the type instantiates and nothing in the module builds, by label. A mock takes these values.
		var readsOfTakenValues = [String: Int]()
		var rowByValue = [Int32: Int32]()
		var callers = [(body: Int, call: Int)]()
	}

	private mutating func index(of declaration: Int, in declarations: TypeFactsModuleDeclarations, isSendable: Bool, isRoot: Bool, boundByRoot: TypeBody.RootBindings = TypeBody.RootBindings(), pending: inout [(body: Int, declaration: Int)]) -> Int {
		let scope = declarations.graph.nodes[declaration].scope
		let mockConstruction = declarations.forMockGeneration && !isRoot ? Self.mockConstruction(of: declaration, in: declarations) : TypeBody.MockConstruction()
		let key = Key(record: ObjectIdentifier(scope.identity), isSendable: isSendable, isRoot: isRoot, usesHandWrittenMock: mockConstruction.usesHandWrittenMock, builtAs: mockConstruction.builtAs, isErasedToBuiltAs: mockConstruction.isErasedToBuiltAs)
		if let index = indexByKey[key] {
			return Int(index)
		} else {
			let index = bodies.count
			indexByKey[key] = Int32(index)
			// The body holds the scope, so no other record takes the address its key names.
			bodies.append(TypeBody(scope: scope, isSendable: isSendable, isRoot: isRoot, mockConstruction: mockConstruction, boundByRoot: boundByRoot))
			pending.append((index, declaration))
			return index
		}
	}

	/// How a mock builds `declaration`, no root. A type is configured where it builds another type or its construction takes
	/// a field of its configuration (`NodeRecords.isOverriddenByConfiguration(_:in:)`).
	private static func mockConstruction(of declaration: Int, in declarations: TypeFactsModuleDeclarations) -> TypeBody.MockConstruction {
		let node = declarations.graph.nodes[declaration]
		let construction = TypeFactsGraph.construction(of: node, forMockGeneration: true)
		var mockConstruction = TypeBody.MockConstruction()
		mockConstruction.usesHandWrittenMock = construction == .handWrittenMock
		mockConstruction.fieldArguments = NodeRecords.mockConfigurationFieldArguments(of: node.scope.instantiable, builtBy: construction)
		mockConstruction.hasConfiguration = !mockConstruction.fieldArguments.isEmpty || declarations.graph.edges(from: declaration).contains { child in
			let child = declarations.graph.nodes[Int(child)]
			return child.key.leaf == .none && !child.scope.isUnavailableDependency
		}
		if !mockConstruction.hasConfiguration, let type = node.property?.typeDescription.asInstantiatedTypeSpelledAsDeclared, type != node.scope.instantiable.concreteInstantiable {
			mockConstruction.builtAs = type
			mockConstruction.isErasedToBuiltAs = node.key.erasedToConcreteExistential
		}
		return mockConstruction
	}

	/// A read of `property`, made at `spot` for the type's dependency at the position `dependency`.
	private mutating func read(_ property: Property, onlyIfAvailable: Bool, isUnprovided: Bool = false, isInSendableFunction: Bool = false, at spot: Int, for dependency: Int32) -> TypeBody.Read {
		let unwrapped = property.asUnwrappedProperty
		let value = TypeBody.ReadValue(property: unwrapped, acceptsOptional: onlyIfAvailable || property.typeDescription.isOptional, isUnprovidedInSendableFunction: isUnprovided && isInSendableFunction)
		let valueIndex = indexByValue[value] ?? Int32(values.count)
		if Int(valueIndex) == values.count {
			indexByValue[value] = valueIndex
			values.append(value)
		}
		let spelling = Spelling(value: valueIndex, type: unwrapped.typeDescription.asSource)
		let spellingIndex = indexBySpelling[spelling] ?? Int32(spellings.count)
		if Int(spellingIndex) == spellings.count {
			indexBySpelling[spelling] = spellingIndex
			spellings.append(unwrapped)
		}
		return TypeBody.Read(spot: Int32(spot), value: valueIndex, spelling: spellingIndex, isRequired: !onlyIfAvailable, isUnprovided: isUnprovided, dependency: dependency)
	}

	// MARK: What a body binds, reads and calls

	private mutating func bind(_ index: Int, as declaration: Int, in declarations: TypeFactsModuleDeclarations, declaredTypeNames: DeclaredTypeNames, pending: inout [(body: Int, declaration: Int)]) throws {
		var body = bodies[index]
		let instantiable = body.scope.instantiable
		var references = [Property: String]()
		for case let .aliased(property, _, _, _, reference) in body.scope.propertiesToGenerate {
			references[property] = reference
		}
		var dependencyByLabel = [String: Int32]()
		for (position, dependency) in instantiable.dependencies.enumerated() {
			dependencyByLabel[dependency.property.label] = Int32(position)
		}
		// A mock root may bind the label of its own dependency a second time, as another type, for the types beneath it.
		let propertiesOfChildren = declarations.forMockGeneration && body.isRoot
			? Set(declarations.children(of: declaration).compactMap { declarations.graph.nodes[$0.declaration].property })
			: []
		var bound = Set<Property>()
		var firstMemberByLoop = [Int32: Int32]()
		for child in declarations.children(of: declaration) {
			let node = declarations.graph.nodes[child.declaration]
			if node.key.leaf == .none {
				body.fulfillers.formUnion(TypeFactsImports.fulfillers(of: node, buildingMock: declarations.forMockGeneration))
			}
			guard let property = node.property, bound.insert(property).inserted else { continue }
			// A mock root builds what types beneath it receive too, which is no dependency of its own type.
			let bindsForOthers = declarations.forMockGeneration && body.isRoot
			var labeled = dependencyByLabel[property.label]
			if bindsForOthers, let position = labeled, instantiable.dependencies[Int(position)].property != property, propertiesOfChildren.contains(instantiable.dependencies[Int(position)].property) {
				labeled = nil
			}
			guard let dependency = labeled ?? (bindsForOthers ? Int32(instantiable.dependencies.count) : nil) else { continue }
			let spot = Int32(body.items.count)
			var loop = child.loop
			if loop >= 0 {
				loop = firstMemberByLoop[loop] ?? spot
				firstMemberByLoop[child.loop] = loop
			}
			switch node.key.leaf {
			case .alias, .hole:
				// Only a library type's own tree holds an open place, which renames nothing, and no module with a library type
				// is built here.
				guard let fulfilling = node.alias?.fulfillingProperty, let reference = references[property] else { continue }
				body.items.append(TypeBody.Item(property: property, kind: .alias(of: fulfilling, read: Int32(body.reads.count), isErased: node.key.erasedToConcreteExistential, reference: reference), dependency: dependency, loop: loop))
				body.reads.append(read(fulfilling, onlyIfAvailable: node.isOnlyIfAvailableAlias, at: Int(spot), for: dependency))
			case .none where node.scope.isUnavailableDependency && declarations.forMockGeneration && body.isRoot:
				// The root itself binds it, from its overrides.
				continue
			case .none where node.scope.isUnavailableDependency && declarations.forMockGeneration:
				// The root's overrides may hold what nothing builds.
				body.declaresUnprovidedValue = true
				body.items.append(TypeBody.Item(property: property, kind: .alias(of: property, read: Int32(body.reads.count), isErased: false, reference: nil), dependency: dependency, loop: -1))
				body.reads.append(read(property, onlyIfAvailable: true, isUnprovided: true, isInSendableFunction: body.isSendable, at: Int(spot), for: dependency))
			case .none where node.scope.isUnavailableDependency:
				body.items.append(TypeBody.Item(property: property, kind: .unavailable, dependency: dependency, loop: -1))
			case .none:
				let called = self.index(of: child.declaration, in: declarations, isSendable: body.isSendable || property.propertyType.isSendable, isRoot: false, pending: &pending)
				body.items.append(TypeBody.Item(property: property, kind: .built(body: Int32(called), call: Int32(body.calls.count), isErased: node.key.erasedToConcreteExistential && bodies[called].mockConstruction.builtAs == nil), dependency: dependency, loop: loop))
				body.calls.append(TypeBody.Call(spot: spot, body: Int32(called)))
				body.erasedInstantiatorMismatch = body.erasedInstantiatorMismatch ?? ErasedInstantiatorForwardedPropertiesMismatchError(
					property: property,
					declarationLocation: instantiable.dependencies.first(where: { $0.property == property })?.declarationLocation,
					parent: instantiable.concreteInstantiable,
					builtInstantiable: node.scope.instantiable,
					declaringModuleNames: [],
					declaredTypeNames: declaredTypeNames,
				)
			}
		}
		var lastMemberByLoop = [Int32: Int]()
		for (spot, item) in body.items.enumerated() where item.loop >= 0 {
			if let last = lastMemberByLoop.updateValue(spot, forKey: item.loop) {
				body.items[last].nextInLoop = Int32(spot)
			}
		}
		if !body.isRoot, let initializer = body.constructionFunction {
			let arguments: [(argument: CallArgument, dependency: Dependency?)] = if declarations.forMockGeneration {
				initializer.createMockArguments(given: instantiable.dependencies)
			} else {
				try initializer.createInitializerArguments(given: instantiable.dependencies).map { (argument: $0.argument, dependency: $0.dependency) }
			}
			for (argument, dependency) in arguments {
				guard let dependency else {
					body.arguments.append(.bound(label: argument.label.spelledAsArgumentLabel, value: argument.source.spelled))
					continue
				}
				// What a mock's types instantiate and nothing in the module can build, the mock takes.
				let onlyIfAvailable: Bool? = switch dependency.source {
				case let .received(onlyIfAvailable):
					onlyIfAvailable
				case .instantiated:
					declarations.forMockGeneration && !bound.contains(dependency.property) ? false : nil
				case .aliased, .forwarded:
					nil
				}
				guard let onlyIfAvailable, let position = dependencyByLabel[dependency.property.label] else {
					body.arguments.append(.bound(label: argument.label.spelledAsArgumentLabel, value: argument.source.spelled))
					continue
				}
				body.arguments.append(.read(label: argument.label.spelledAsArgumentLabel, read: Int32(body.reads.count)))
				body.reads.append(read(dependency.property, onlyIfAvailable: onlyIfAvailable, at: body.items.count, for: position))
			}
		}
		GenerationWork.record(1 + body.items.count + body.reads.count, by: .bindingTypeBodies)
		bodies[index] = body
	}

	// MARK: What a body reads from above

	/// Answers each read and each row, and finds each body's rows: what it reads itself or
	/// hands a body it calls, and binds nowhere. A row is added once, turns required and unprovided once each and
	/// takes a more explicit spelling as often as its value has one, and each time asks every call of its body once.
	private mutating func settleReads() {
		var unsettled = [Unsettled](repeating: Unsettled(), count: bodies.count)
		var changedRows = [(body: Int, row: Int32)]()
		for index in bodies.indices {
			for (item, bound) in bodies[index].items.enumerated() {
				unsettled[index].bindingsByLabel[bound.property.label, default: []].append(.item(Int32(item)))
			}
			for (position, property) in bodies[index].forwarded.enumerated() {
				unsettled[index].bindingsByLabel[property.label, default: []].append(.forwarded(Int32(position)))
			}
			bodies[index].ownNames = Set((bodies[index].items.map(\.property) + bodies[index].forwarded).map(bodies[index].name(of:)))
			let dependencies = bodies[index].scope.instantiable.dependencies
			for (position, read) in bodies[index].reads.enumerated() where !bodies[index].isRoot && read.isRequired && dependencies[Int(read.dependency)].isInstantiated {
				unsettled[index].readsOfTakenValues[dependencies[Int(read.dependency)].property.label] = position
			}
			for (call, called) in bodies[index].calls.enumerated() {
				let isConstant = bodies[index].items[Int(called.spot)].property.propertyType.isConstant
				bodies[index].calls[call].isInPlace = isConstant && bodies[Int(called.body)].constructsConstantsInPlace
				unsettled[Int(called.body)].callers.append((index, call))
			}
		}
		var lookUps = 0
		func row(of value: Int32, isRequired: Bool, isUnprovided: Bool, spelledAs spelling: Int32, in index: Int) -> Int32 {
			guard let row = unsettled[index].rowByValue[value] else {
				let row = Int32(bodies[index].rows.count)
				unsettled[index].rowByValue[value] = row
				bodies[index].rows.append(TypeBody.Row(value: value, spelling: spelling, isRequired: isRequired, isUnprovided: isUnprovided))
				changedRows.append((index, row))
				return row
			}
			var changes = false
			if isRequired, !bodies[index].rows[Int(row)].isRequired {
				bodies[index].rows[Int(row)].isRequired = true
				changes = true
			}
			if isUnprovided, !bodies[index].rows[Int(row)].isUnprovided {
				bodies[index].rows[Int(row)].isUnprovided = true
				changes = true
			}
			let held = bodies[index].rows[Int(row)].spelling
			if held != spelling, spellings[Int(spelling)].typeDescription.isMoreExplicitSpelling(than: spellings[Int(held)].typeDescription) {
				bodies[index].rows[Int(row)].spelling = spelling
				changes = true
			}
			if changes {
				changedRows.append((index, row))
			}
			return row
		}
		func answer(_ value: Int32, at spot: Int32, isRequired: Bool, isUnprovided: Bool, spelledAs spelling: Int32, in index: Int) -> (TypeBody.Answer, ReadForm) {
			lookUps += 1
			let (answer, form) = lookUp(values[Int(value)], at: spot, in: bodies[index], bindings: unsettled[index].bindingsByLabel)
			if let answer {
				return (answer, form)
			} else if let taken = unsettled[index].readsOfTakenValues[values[Int(value)].property.label].map({ bodies[index].reads[$0] }), taken.value != value, let form = Self.form(of: values[Int(value)], givenBy: values[Int(taken.value)].property) {
				// The type declares the value, which hides every declaration further out, though a mock makes it above.
				return (.row(row(of: taken.value, isRequired: true, isUnprovided: false, spelledAs: taken.spelling, in: index)), form)
			} else {
				return (.row(row(of: value, isRequired: isRequired, isUnprovided: isUnprovided, spelledAs: spelling, in: index)), [])
			}
		}
		func hand(row: Int32, ofBody body: Int, atCall call: Int, of index: Int) {
			let called = bodies[body].rows[Int(row)]
			let (answer, form) = answer(called.value, at: bodies[index].calls[call].spot, isRequired: called.isRequired, isUnprovided: called.isUnprovided, spelledAs: called.spelling, in: index)
			while bodies[index].calls[call].answers.count <= Int(row) {
				bodies[index].calls[call].answers.append(.nothing)
				bodies[index].calls[call].forms.append([])
			}
			bodies[index].calls[call].answers[Int(row)] = answer
			bodies[index].calls[call].forms[Int(row)] = form
		}
		for index in bodies.indices {
			for read in bodies[index].reads.indices {
				let made = bodies[index].reads[read]
				let (answer, form) = answer(made.value, at: made.spot, isRequired: made.isRequired, isUnprovided: made.isUnprovided, spelledAs: made.spelling, in: index)
				bodies[index].reads[read].answer = answer
				bodies[index].reads[read].form = form
			}
		}
		while let (body, row) = changedRows.popLast() {
			for (caller, call) in unsettled[body].callers {
				hand(row: row, ofBody: body, atCall: call, of: caller)
			}
		}
		GenerationWork.record(lookUps, by: .answeringReadsFromAbove)
	}

	/// Hands a type `nil` for what it, or a type beneath it, reads only if available, where the app that builds it could not
	/// give the value: the nearest declaration above gives a label in one form only, while a mock root holds every form its
	/// types ask for. A type that needs the label from above in another form decides that form for all it builds, whatever
	/// the mock's caller passes. Where only a type beneath the reader needs the other form, the reader still gets an
	/// override that the mock offers for reads that are made only if available. A type that instantiates the value itself,
	/// where nothing in the module provides it, reads no declaration above, so none decides its form.
	///
	/// The work grows with the dependencies and rows of the bodies and what each call hands.
	private mutating func hideValuesOfOtherForms() {
		var steps = 0
		func isHidden(_ value: TypeBody.ReadValue, by needed: [String: [TypeBody.ReadValue]]) -> Bool {
			needed[value.property.label, default: []].contains { Self.form(of: value, givenBy: $0.property) == nil && Self.form(of: $0, givenBy: value.property) == nil }
		}
		/// The rows of each body that a caller may leave without a value, each with whether what the body needs hides it.
		let optionalRowsByBody = bodies.map { body in
			let needed = [String: [TypeBody.ReadValue]](grouping: body.rows.filter(\.isRequired).map { values[Int($0.value)] }, by: \.property.label)
			steps += body.rows.count
			return body.rows.indices.filter { !body.rows[$0].isRequired && !body.rows[$0].isUnprovided }.map { row in
				(row: row, isHidden: isHidden(values[Int(body.rows[row].value)], by: needed))
			}
		}
		for index in bodies.indices {
			let body = bodies[index]
			let dependencies = body.scope.instantiable.dependencies
			let neededByType = [String: [TypeBody.ReadValue]](grouping: dependencies.compactMap { dependency in
				switch dependency.source {
				case .received(onlyIfAvailable: false):
					dependency.property
				case let .aliased(fulfillingProperty, _, onlyIfAvailable: false):
					fulfillingProperty
				case .received(onlyIfAvailable: true), .aliased(_, _, onlyIfAvailable: true), .instantiated, .forwarded:
					nil
				}
			}.map { TypeBody.ReadValue(property: $0.asUnwrappedProperty, acceptsOptional: $0.typeDescription.isOptional) }, by: \.property.label)
			steps += dependencies.count
			for (call, called) in body.calls.enumerated() {
				// What a mock root builds for types beneath its own stands above its type, and is no dependency it instantiates.
				let position = Int(body.items[Int(called.spot)].dependency)
				let isInstantiatedByType = dependencies.indices.contains(position) && dependencies[position].isInstantiated
				for (row, isHiddenByCalledBody) in optionalRowsByBody[Int(called.body)] {
					let isWithoutValue = if isInstantiatedByType, isHidden(values[Int(bodies[Int(called.body)].rows[row].value)], by: neededByType) {
						true
					} else if isHiddenByCalledBody {
						switch called.answers[row] {
						case .item, .made:
							body.isRoot
						case let .forwarded(position):
							body.isRoot && !body.overridesOfOnlyIfAvailable.contains(body.forwarded[Int(position)])
						case let .row(above):
							// What another type beneath the caller needs is no override.
							body.rows[Int(above)].isRequired
						case .nothing:
							false
						}
					} else {
						false
					}
					if isWithoutValue {
						bodies[index].calls[call].answers[row] = .nothing
						bodies[index].calls[call].forms[row] = []
					}
				}
				steps += optionalRowsByBody[Int(called.body)].count
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
	}

	/// What `value`, read at `spot` of `body`, finds there: `nil` where the body binds nothing that gives the value.
	private func lookUp(_ value: TypeBody.ReadValue, at spot: Int32, in body: TypeBody, bindings: [String: [Binding]]) -> (TypeBody.Answer?, ReadForm) {
		// Only the root decides whether it is `nil`, so no plain function between answers it.
		guard !value.isUnprovidedInSendableFunction || body.isSendable || body.isRoot else { return (nil, []) }
		for binding in nearestFirst(bindings[value.property.label] ?? [], giving: value, at: spot, in: body) {
			switch binding {
			case let .item(index):
				let item = body.items[Int(index)]
				// A rename that keeps its label reads the declaration above it, never itself.
				if index == spot, case .alias = item.kind {
					continue
				}
				// What nothing in the module builds, a mock's root holds for each type that instantiates it only if available,
				// so a type that binds it later hides nothing from what it builds before.
				if index > spot, case .alias(_, _, _, reference: nil) = item.kind {
					continue
				}
				guard let form = Self.form(of: value, givenBy: item.property) else { continue }
				if spot < body.items.count, item.loop >= 0, body.items[Int(spot)].loop == item.loop {
					return (.made(index), form)
				} else if index < spot {
					return (.item(index), form)
				} else {
					// The nearest declaration hides every one further out, also while it is still to be bound.
					return (.nothing, [])
				}
			case let .forwarded(position):
				guard let form = Self.form(of: value, givenBy: body.forwarded[Int(position)]) else { continue }
				return (.forwarded(position), form)
			}
		}
		return (nil, [])
	}

	/// The bindings of one label in the order a read of `value` tries them. An app's type binds a label once. A mock root may
	/// bind it in several forms, for the types beneath it that ask for each. What the root's type declares itself comes
	/// first, as in an app. Then a read by value takes the binding of the value itself, and only without one the instance of
	/// a lazy wrapper, a `Sendable` one first where a `@Sendable` function reads it. Every such wrapper stands before the read.
	private func nearestFirst(_ bindings: [Binding], giving value: TypeBody.ReadValue, at spot: Int32, in body: TypeBody) -> [Binding] {
		guard body.isRoot, bindings.count > 1 else { return bindings }
		// A read by the root's own construction stands after its last item.
		let isReadInSendableFunction = if body.items.indices.contains(Int(spot)), case let .built(built, _, _) = body.items[Int(spot)].kind {
			bodies[Int(built)].isSendable
		} else {
			false
		}
		func rank(_ binding: Binding) -> Int {
			let property: Property
			let isDeclaredByType: Bool
			switch binding {
			case let .item(item):
				property = body.items[Int(item)].property
				// What a mock root builds for types beneath its own may share a label with a dependency of its type.
				let dependency = Int(body.items[Int(item)].dependency)
				let declared = body.scope.instantiable.dependencies
				isDeclaredByType = declared.indices.contains(dependency) && declared[dependency].property.asUnwrappedProperty == property.asUnwrappedProperty
			case let .forwarded(position):
				property = body.forwarded[Int(position)]
				isDeclaredByType = body.valuesDeclaredByType.contains(property)
			}
			guard let form = Self.form(of: value, givenBy: property) else { return 4 }
			guard !isDeclaredByType else { return 0 }
			guard form.contains(.isLazy) else { return 1 }
			return property.propertyType.isSendable == isReadInSendableFunction ? 2 : 3
		}
		return (0...4).flatMap { sought in bindings.filter { rank($0) == sought } }
	}

	/// The form `declared` gives `value` in, or `nil` where it does not give it.
	static func form(of value: TypeBody.ReadValue, givenBy declared: Property) -> ReadForm? {
		let type = declared.typeDescription
		if type == value.property.typeDescription {
			return declared.propertyType.isSendable ? [.exists] : [.exists, .isNotSendableWrapper]
		} else if value.acceptsOptional, type.isOptional, declared.asUnwrappedProperty.typeDescription == value.property.typeDescription {
			return [.exists, .mayBeNil, .isNotSendableWrapper]
		} else {
			// A wrapper that may be `nil`, or whose instance may be, is received only as the wrapper.
			guard type.lazilyInstantiatedInstanceType == value.property.typeDescription else { return nil }
			return declared.propertyType.isSendable ? [.exists, .isLazy] : [.exists, .isLazy, .isDeclaredLazy, .isNotSendableWrapper]
		}
	}

	/// Lists, for each row of the body, the calls that hand it on, in build order, and the reads it answers.
	private mutating func listUsesOfRows(ofBody index: Int) {
		let body = bodies[index]
		var usesByRow = [[TypeBody.RowUse]](repeating: [], count: body.rows.count)
		for (call, called) in body.calls.enumerated() {
			for row in bodies[Int(called.body)].rowsInParameterOrder {
				if case let .row(above) = called.answers[Int(row)] {
					usesByRow[Int(above)].append(TypeBody.RowUse(call: Int32(call), row: row))
				}
			}
		}
		var uses = [TypeBody.RowUse]()
		var starts = [Int32(0)]
		for rowUses in usesByRow {
			uses += rowUses
			starts.append(Int32(uses.count))
		}
		bodies[index].rowUses = uses
		bodies[index].rowUseStarts = starts
		var readsByRow = [[Int32]](repeating: [], count: body.rows.count)
		for (read, made) in body.reads.enumerated() {
			if case let .row(row) = made.answer {
				readsByRow[Int(row)].append(Int32(read))
			}
		}
		bodies[index].rowReads = readsByRow.flatMap(\.self)
		bodies[index].rowReadStarts = readsByRow.reduce(into: [Int32(0)]) { starts, reads in
			starts.append(starts[starts.count - 1] + Int32(reads.count))
		}
	}

	/// Whether the type of `body` builds itself again, directly or through others. A loop with a `Sendable` builder calls back
	/// only `@Sendable` functions, so the type’s `@Sendable` body is in it and its plain one is not.
	func isInLoop(typeOf body: TypeBody) -> Bool {
		body.isInLoopOfCalls || indexByKey[Key(record: ObjectIdentifier(body.scope.identity), isSendable: true, isRoot: false, usesHandWrittenMock: body.usesHandWrittenMock, builtAs: body.mockConstruction.builtAs, isErasedToBuiltAs: body.mockConstruction.isErasedToBuiltAs)].map { bodies[Int($0)].isInLoopOfCalls } ?? false
	}

	/// Orders the rows of each body as its function takes them, by one rule for every function: what the type itself
	/// receives, in the order it declares it, then what each type it builds takes, in that type's order, then what only a
	/// call that stays in the body's own loop of calls reads (`orderRows(ofLoop:)`). Only declarations decide it: the order
	/// a type declares its properties in. No label does, and neither does where a type stands in the source, the root that
	/// reaches the types first, or the place it enters a loop at.
	///
	/// The work grows with the reads and calls of the bodies and what each call hands, and sorts them.
	private mutating func orderRows() {
		let loops = ScopeGenerator.stronglyConnectedComponents(of: bodies.map { Set($0.calls.map { Int($0.body) }) })
		var membersByLoop = [[Int]](repeating: [], count: loops.count)
		for (index, loop) in loops.enumerated() {
			membersByLoop[loop].append(index)
			bodies[index].loopOfCalls = Int32(membersByLoop[loop][0])
		}
		// A loop's number is lower than that of every other that calls into it.
		var steps = 0
		for members in membersByLoop where !members.isEmpty {
			let isLoop = members.count > 1 || bodies[members[0]].calls.contains { Int($0.body) == members[0] }
			for index in members {
				bodies[index].isInLoopOfCalls = isLoop
			}
			steps += orderRows(ofLoop: members)
		}
		GenerationWork.record(steps, by: .orderingRowsOfTypeBodies)
	}

	/// Orders the rows of bodies that call one another, or of the one body that is in no loop, and returns the work done.
	///
	/// A member takes what the members it calls read after what it reads outside the loop itself, by how many calls away the
	/// nearest reader is: first what a member it calls directly reads outside the loop, then what is one call further, and so
	/// on. Of rows equally far, the one an earlier declared call hands on comes first, and what one call hands on keeps the
	/// order the called function takes it in. No type has two bodies in a loop: what a `@Sendable` body calls is `@Sendable`
	/// too, so no call leads back to the plain one.
	///
	/// Each step goes one call up from the rows the last one ordered, so each row a call of the loop hands on is met once.
	private mutating func orderRows(ofLoop members: [Int]) -> Int {
		var steps = 0
		var memberByBody = [Int: Int]()
		for (member, index) in members.enumerated() {
			memberByBody[index] = member
			bodies[index].rowsInParameterOrder = rowsReadOutsideItsLoop(by: index, steps: &steps)
		}
		guard members.contains(where: { bodies[$0].rowsInParameterOrder.count < bodies[$0].rows.count }) else { return steps }
		// The calls of the loop that call each member: the calling member, the call, and its place as its type declares it.
		var callersByMember = [[(member: Int, call: Int, place: Int)]](repeating: [], count: members.count)
		for (member, index) in members.enumerated() {
			for (place, call) in callsAsDeclared(of: index).enumerated() {
				if let called = memberByBody[Int(bodies[index].calls[call].body)] {
					callersByMember[called].append((member, call, place))
				}
			}
		}
		// How many rows of each member are ordered, and which of its rows are.
		var orderedCounts = [Int](repeating: 0, count: members.count)
		var isOrdered = members.map { index in
			var isOrdered = [Bool](repeating: false, count: bodies[index].rows.count)
			for row in bodies[index].rowsInParameterOrder {
				isOrdered[Int(row)] = true
			}
			return isOrdered
		}
		var changed = Array(members.indices)
		while !changed.isEmpty {
			var handedOn = [Int: [(row: Int32, place: Int, position: Int)]]()
			for called in changed {
				let rows = bodies[members[called]].rowsInParameterOrder
				for caller in callersByMember[called] {
					let answers = bodies[members[caller.member]].calls[caller.call].answers
					for position in orderedCounts[called]..<rows.count {
						steps += 1
						if case let .row(row) = answers[Int(rows[position])], !isOrdered[caller.member][Int(row)] {
							handedOn[caller.member, default: []].append((row, caller.place, position))
						}
					}
				}
				orderedCounts[called] = rows.count
			}
			changed = handedOn.keys.sorted()
			for member in changed {
				for handed in handedOn[member, default: []].sorted(by: { ($0.place, $0.position) < ($1.place, $1.position) }) where !isOrdered[member][Int(handed.row)] {
					isOrdered[member][Int(handed.row)] = true
					bodies[members[member]].rowsInParameterOrder.append(handed.row)
				}
			}
		}
		return steps
	}

	/// The calls of the body `index`, in the order its type declares what they build.
	private func callsAsDeclared(of index: Int) -> [Int] {
		let body = bodies[index]
		return body.calls.indices.sorted { body.items[Int(body.calls[$0].spot)].dependency < body.items[Int(body.calls[$1].spot)].dependency }
	}

	/// The rows the body `index` reads itself, in the order its type declares the reads, then those its calls out of its
	/// loop take, in the order its type declares what they build and each in the order of the type it builds.
	private func rowsReadOutsideItsLoop(by index: Int, steps: inout Int) -> [Int32] {
		let body = bodies[index]
		var isListed = [Bool](repeating: false, count: body.rows.count)
		var rows = [Int32]()
		func list(_ answer: TypeBody.Answer) {
			steps += 1
			if case let .row(row) = answer, !isListed[Int(row)] {
				isListed[Int(row)] = true
				rows.append(row)
			}
		}
		for read in body.reads.sorted(by: { $0.dependency < $1.dependency }) {
			list(read.answer)
		}
		for call in callsAsDeclared(of: index) {
			let called = bodies[Int(body.calls[call].body)]
			steps += 1
			guard called.loopOfCalls != body.loopOfCalls else { continue }
			for row in called.rowsInParameterOrder {
				list(body.calls[call].answers[Int(row)])
			}
		}
		return rows
	}

	// MARK: What `@Sendable` functions capture

	/// Finds the members of each loop of builders that a `@Sendable` function makes: each `Sendable` builder, and each mate
	/// one of them makes again.
	private mutating func markLoopMembersMadeInSendableFunctions() {
		for index in bodies.indices {
			let body = bodies[index]
			var toVisit = body.items.indices.filter { body.items[$0].loop >= 0 && body.items[$0].property.propertyType.isSendable }
			if !toVisit.isEmpty {
				var matesByItem = [[Int]](repeating: [], count: body.items.count)
				for read in body.reads where read.spot < body.items.count {
					if case let .made(mate) = read.answer {
						matesByItem[Int(read.spot)].append(Int(mate))
					}
				}
				for call in body.calls {
					for case let .made(mate) in call.answers {
						matesByItem[Int(call.spot)].append(Int(mate))
					}
				}
				bodies[index].isMadeInSendableFunction = [Bool](repeating: false, count: body.items.count)
				while let member = toVisit.popLast() {
					guard !bodies[index].isMadeInSendableFunction[member] else { continue }
					bodies[index].isMadeInSendableFunction[member] = true
					toVisit += matesByItem[member]
				}
			}
			for (call, called) in body.calls.enumerated() {
				bodies[index].calls[call].isInSendableFunction = body.items[Int(called.spot)].property.propertyType.isSendable || bodies[index].isMadeInSendableFunction(Int(called.spot))
			}
		}
	}

	/// Marks each row a `@Sendable` function captures the value of: one a call inside such a function hands on, and one
	/// whose value a body beneath captures.
	private mutating func markCaptures() {
		var callers = [[(body: Int, call: Int)]](repeating: [], count: bodies.count)
		var toVisit = [(body: Int, row: Int)]()
		func mark(_ answer: TypeBody.Answer, in index: Int) {
			guard case let .row(row) = answer, !bodies[index].rows[Int(row)].isCaptured else { return }
			bodies[index].rows[Int(row)].isCaptured = true
			toVisit.append((index, Int(row)))
		}
		for index in bodies.indices {
			for (call, called) in bodies[index].calls.enumerated() {
				callers[Int(called.body)].append((index, call))
				if called.isInSendableFunction {
					called.answers.forEach { mark($0, in: index) }
				}
			}
			for read in bodies[index].reads where bodies[index].isMadeInSendableFunction(Int(read.spot)) {
				mark(read.answer, in: index)
			}
		}
		while let (body, row) = toVisit.popLast() {
			for (caller, call) in callers[body] {
				mark(bodies[caller].calls[call].answers[row], in: caller)
			}
		}
	}
}

extension TypeBody {
	func isMadeInSendableFunction(_ item: Int) -> Bool {
		isMadeInSendableFunction.indices.contains(item) && isMadeInSendableFunction[item]
	}
}
