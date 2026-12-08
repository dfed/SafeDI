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

extension NodeRecords {
	/// Every kind `builtByInitializer` does not make that `declaration` is of, in the order they are checked: the refusals
	/// another kind's claim may discharge.
	static func refusalsOfBuiltByInitializer(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> [NodeRecordRefusal] {
		var refusals = [NodeRecordRefusal]()
		// Every other construction is a call of another module's code, a hand-written mock or a fill, which another kind
		// makes or node records refuse.
		if world.construction(of: declaration) != .initializer {
			refusals.append(.construction)
		}
		switch world.kind(of: declaration) {
		case .constant, .instantiator:
			if world.isErased(declaration) {
				refusals.append(.erased)
			}
		case .sendableInstantiator, .sendableErasedInstantiator, .sendableLazy:
			refusals.append(.sendable)
		case .erasedInstantiator:
			refusals.append(.erased)
		case .lazy:
			refusals.append(.lazy)
		case .hole:
			// A hole's scope is the one that declares it, whose own node is checked for what it holds.
			return [.renameOrHole]
		case .alias:
			refusals.append(.renameOrHole)
		}
		if world.isOnCycle(declaration) {
			refusals.append(.cycle)
		}
		let scope = world.scope(of: declaration)
		if scope.isUnavailableDependency || scope.builtInlineSeamComment != nil {
			refusals.append(.unavailableOrInlineSeam)
		}
		if !scope.holeArguments.isEmpty {
			refusals.append(.fill)
		}
		if !scope.instantiatedDependenciesNotGenerated.isEmpty {
			refusals.append(.uncoveredDependency)
		}
		for propertyToGenerate in scope.propertiesToGenerate {
			switch propertyToGenerate {
			case .instantiated:
				break
			case .hole:
				// A hole is a node of its own, whose kind is checked there.
				break
			case .aliased:
				refusals.append(.renameOrHole)
			}
		}
		// A mock root's own receive only if available is no node's: `mock()` binds its override before the nodes, which the
		// root's lowering judges (`ScopeGenerator.nodeRecordsMockStatements(of:world:levelNames:bindsOnlyNodesBesideNames:sitesOfBindingsBeforeNodes:rootBindings:sendableConfigurationTypeNames:outerDeclarations:handWrittenMockDefaultParameters:reportsRefusal:cleanWorld:prelaidRows:ownHome:declaresEnteredPlacesInModule:mockRootHoles:)`).
		let receivesOnlyIfAvailableOfANode = declaration != world.rootDeclaration || !world.isMockWorld
		for dependency in scope.instantiable.dependencies where receivesOnlyIfAvailableOfANode && dependency.source == .received(onlyIfAvailable: true) {
			refusals.append(.onlyIfAvailable)
		}
		// An unavailable dependency's node has no initializer either, and builds nothing (`unavailableDependencyClaim(of:in:)`);
		// a type the macro rejects for having none is built with the comment that says so (`ConstructionTarget.incorrectlyConfigured`).
		if declaration != world.rootDeclaration, scope.instantiable.initializer == nil, scope.isUnavailableDependency {
			refusals.append(.noInitializer)
		}
		return refusals
	}

	/// The record of `declaration`'s place, a node its type's initializer builds, as a constant or in any of SafeDI's
	/// wrappers, whose body builds `children`, whose tree declares `typesDeclaredEscaping` `@escaping`, whose construction
	/// is passed `nil` for `unavailableProperties`, and whose line constructing the type ends with `lineEnd`. Whether the
	/// place is erased, is `@Sendable` and always declares its builder function, it reads of the node.
	/// - Parameter lazilyInstantiatedInstanceProperties: The by-value properties the node's type receives as the instance
	///   of a lazily instantiated property declared above it, as the variant's key says (`lazilyInstantiatedInstanceProperties(of:variant:in:)`).
	/// - Parameter construction: Another function of the type that builds the node, with what calls it, for a kind that
	///   builds a node otherwise than with its type's initializer; `nil` for the initializer.
	/// - Parameter typeFunctionReturns: What the node's function returns, where it has one and a kind's construction can
	///   return another type than the concrete one; `nil` for the concrete type.
	/// - Parameter boundProperty: The property the node is bound as, where a kind binds it otherwise than as the world's
	///   property; `nil` for the world's.
	/// - Parameter argumentsOfOtherValues: The construction's arguments no dependency fulfills whose values a kind sets
	///   (`BuiltPlaceRecord.argumentValues`), each with its position among the arguments the call passes.
	/// - Parameter argumentsPassedDependencyOfTheirLabel: The construction's arguments a dependency's label names without
	///   fulfilling it, which a mock passes that dependency (`NodeRecords.argumentsPassedDependencyOfTheirLabel(of:given:)`),
	///   each with the dependency and its position among the arguments the call passes.
	/// - Parameter argumentNamesApart: The name each dependency of the node's type is read by, by its property, where a mock
	///   binds the value under another name than its label and passes it by that name: a dependency the type instantiates
	///   that its scope does not build, whose parameter of `mock()` is named apart, or a receive of a lazy wrapper `mock()`
	///   makes of an instance it takes.
	/// - Parameter instanceArgumentNames: The lazy wrapper whose instance each receive by value of the node's type reads, by
	///   its property, where a mock binds the wrapper under a name apart and the label to another value
	///   (`MockNamesReadApart.instanceArgumentNames`).
	/// - Parameter alwaysDeclaresFunction: Whether a kind builds the node in a function of its own whatever its body holds.
	static func builtByInitializerRecord(
		of declaration: DeclarationID,
		variant _: VariantID,
		in world: some NodeRecordVariantFacts,
		unavailableProperties: Set<Property> = [],
		lazilyInstantiatedInstanceProperties: Set<Property>,
		construction: (function: Initializer, target: ConstructionTarget)? = nil,
		typeFunctionReturns: TypeDescription? = nil,
		boundProperty: Property? = nil,
		argumentsOfOtherValues: [(position: Int, argument: Initializer.Argument)] = [],
		argumentsPassedDependencyOfTheirLabel: [(position: Int, argument: Initializer.Argument, dependency: Dependency)] = [],
		argumentNamesApart: [Property: String] = [:],
		instanceArgumentNames: [Property: String] = [:],
		alwaysDeclaresFunction: Bool = false,
		typesDeclaredEscaping: Set<TypeDescription>,
		children: [GeneratedCode],
		lineEnd: String = "",
	) throws(NodeRecordRefusal) -> BuiltPlaceRecord {
		let instantiable = world.scope(of: declaration).instantiable
		// Every node but the root is built as a property.
		guard let property = boundProperty ?? world.property(of: declaration) else { throw NodeRecordRefusal.noInitializer }
		// A type with no initializer, which the macro rejects, is called with the comment that says so in place of its
		// arguments, as the tree calls it, and reads nothing.
		let initializer = construction?.function ?? instantiable.initializer
		// Never throws: a type's initializer is one that fulfills its dependencies (`InstantiableVisitor`'s
		// `canonicalConstructionInitializer`, through `Initializer.isValid(forFulfilling:)`, which makes the same binding).
		// The records refuse what they cannot make, so the `Initializer.GenerationError` it would throw is `recordsThrew`, as before.
		let arguments = try Result { () throws(Initializer.GenerationError) in
			// A hand-written mock's argument no dependency is passed to is among `argumentsOfOtherValues`, passed the value of
			// its own name (`NodeRecords.argumentsPassedTheirOwnName(of:given:)`).
			try initializer?.createInitializerArguments(given: instantiable.dependencies, unavailableProperties: unavailableProperties, lazilyInstantiatedInstanceProperties: lazilyInstantiatedInstanceProperties, leavingOutArgumentsFulfilledByNone: construction != nil) ?? []
		}.mapError { _ in NodeRecordRefusal.recordsThrew }.get()
		let isExtension = instantiable.declarationType.isExtension
		let initializerTarget: ConstructionTarget = isExtension ? .instantiate(instantiable.concreteInstantiable) : .initializer(instantiable.concreteInstantiable)
		// An instantiator or a lazy wrapper is made of its builder function, which is `@Sendable` for a `Sendable` wrapper.
		let (isWrapper, isSendable) = switch world.kind(of: declaration) {
		case .instantiator, .erasedInstantiator, .lazy:
			(true, false)
		case .sendableInstantiator, .sendableErasedInstantiator, .sendableLazy:
			(true, true)
		case .constant, .alias, .hole:
			(false, false)
		}
		func read(of argument: CallArgument, passing dependency: Dependency) -> PlaceRead {
			if let name = instanceArgumentNames[dependency.property] {
				// The instance of the wrapper `mock()` binds under its name apart.
				PlaceRead(argumentLabel: argument.label, label: name, property: dependency.property, source: .lazyInstance(label: name, throughOptional: false))
			} else if let name = argumentNamesApart[dependency.property] {
				// The value `mock()` binds under its name apart.
				PlaceRead(argumentLabel: argument.label, label: name, property: Property(label: name, typeDescription: dependency.property.typeDescription), source: .binding(label: name))
			} else {
				PlaceRead(argumentLabel: argument.label, label: dependency.property.label, property: dependency.property, source: argument.source)
			}
		}
		var reads = arguments.map { read(of: $0.argument, passing: $0.dependency) }
		// A kind sets the value of each of these, so the read only holds the argument's place and label in the call; an
		// argument a dependency's label names without fulfilling it reads that dependency, as one it fulfills does. Both
		// are inserted in the order of their positions, which count every argument the call passes.
		var insertions = argumentsOfOtherValues.map { position, argument in
			(position: position, read: PlaceRead(argumentLabel: argument.label, label: argument.innerLabel, property: argument.asProperty, source: .binding(label: argument.innerLabel)))
		}
		for (position, argument, dependency) in argumentsPassedDependencyOfTheirLabel {
			let callArgument = Initializer.argument(argument, passing: dependency, unavailableProperties: unavailableProperties, lazilyInstantiatedInstanceProperties: lazilyInstantiatedInstanceProperties)
			insertions.append((position: position, read: read(of: callArgument, passing: dependency)))
		}
		for (position, read) in insertions.sorted(by: { $0.position < $1.position }) {
			reads.insert(read, at: min(position, reads.count))
		}
		// A wrapper always declares its builder function; a constant only where its body has a statement, where a kind says
		// so (`alwaysDeclaresFunction`).
		let hasFunction = isWrapper || alwaysDeclaresFunction || !children.isEmpty
		return BuiltPlaceRecord(
			property: property,
			isErased: world.isErased(declaration),
			// A function returns the record's type, and a node built in place is annotated where its property's differs.
			concreteType: hasFunction ? typeFunctionReturns ?? instantiable.concreteInstantiable : instantiable.concreteInstantiable,
			isExtension: isExtension,
			target: construction?.target ?? (initializer == nil ? .incorrectlyConfigured(initializerTarget) : initializerTarget),
			arguments: reads,
			forwardedProperties: instantiable.dependencies.filter { $0.source == .forwarded }.map(\.property).sorted(),
			cycleParameters: [],
			callCycleArguments: [],
			functionName: ScopeGenerator.functionName(toBuildPropertyNamed: property.label),
			isSendable: isSendable,
			typesDeclaredEscaping: typesDeclaredEscaping,
			lineEnd: lineEnd,
			hasFunction: hasFunction,
			children: children,
			node: PlanNode(),
		)
	}
}
