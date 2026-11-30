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

/// What a public mock's root names that the records of its world read, where an internal mock's root names nothing of
/// the kind (`MockRootNames.publicMock`).
///
/// A public mock's body differs from an internal mock's where its nodes read it: a configured node is built by its type's
/// construction function (`Type.__safeDI_init(…, safeDIBuilder:)`, `MockLowering.PublicConstructionRecord`), handed the
/// builder of its module-level configuration (`__safeDI_<Module>_<Type>_MockConfiguration`), which is the type its
/// function takes its overrides as; and a child the root promotes reads first the value `mock()`'s caller passes for it
/// (`if let x { x } else …`). Every function is handed its overrides as an argument, as an internal mock's records hand
/// them, where the walk's tree captures each node's path from `safeDIOverrides`: numbered difference 48.
struct PublicMockRootNames: Sendable {
	/// The name of each configured type's module-level configuration, by concrete type
	/// (`PublicMockContext.configurationTypeNameByType`).
	let configurationTypeNameByType: [TypeDescription: String]
	/// The children the root promotes, which read the value `mock()` takes for them first (`publicMockPromotedProperties(of:among:)`).
	let promotedProperties: Set<Property>
	/// The parameter `mock()` takes for a promoted child where it is not the child's binding name
	/// (`PublicMockPlan.promotedParameterNames`).
	let promotedParameterNames: [Property: String]

	/// The module-level configuration of `type`, a configured type, as a node's function takes it.
	func configurationType(of type: TypeDescription) -> TypeDescription? {
		configurationTypeNameByType[type].map { .simple(name: $0) }
	}
}

extension NodeRecords {
	/// Why the records of `world`, a public mock root's, leave its body to the walk, or `nil` where they lay out every
	/// node: a node is built by its type's initializer or by a hand-written mock that returns its type, as a constant or
	/// an `Instantiator`, or is a rename, and is neither erased, on a cycle or a loop of builders, an actor or sent to
	/// one, a place, a call nor a property nothing fulfills (a default-valued parameter is read from the node's
	/// configuration, as its construction function takes it); a child the root promotes is a constant built by its
	/// initializer and overridden by a closure, in place and by no other parent, since its record reads the value
	/// `mock()` takes wherever it is built; and `mock()` makes no lazy wrapper of a value it takes. Each form the records
	/// do not yet lay out keeps the walk's body.
	static func publicMockRootRefusal(in world: some NodeRecordSources) -> NodeRecordRefusal? {
		guard let publicMock = world.mockRootNames.publicMock, world.mockRootNames.wrapperBindingNames.isEmpty else {
			return world.mockRootNames.publicMock == nil ? nil : .publicMockForm
		}
		let rootChildren = Set(world.edges(from: world.rootDeclaration))
		for declaration in DeclarationID(0)..<DeclarationID(world.declarationCount) where declaration != world.rootDeclaration {
			let kind = world.kind(of: declaration)
			let scope = world.scope(of: declaration)
			let isPromoted = rootChildren.contains(declaration) && world.property(of: declaration).map(publicMock.promotedProperties.contains) == true
			let isLaidOut = switch kind {
			case .alias:
				true
			case .constant, .instantiator:
				isBuiltAsItsTypeOrByInitializer(declaration, in: world)
					&& !world.isErased(declaration)
					&& !world.isOnCycle(declaration)
					&& !isMockLoopMember(declaration, in: world)
					&& !scope.isUnavailableDependency
					&& scope.instantiable.declarationType != .actorType
					&& !world.isSentToActor(declaration)
					&& (!isPromoted || (kind == .constant && world.construction(of: declaration) == .initializer && !isOverriddenByConfiguration(declaration, in: world) && world.parents(of: declaration).allSatisfy { $0.parent == world.rootDeclaration }))
			case .sendableInstantiator, .erasedInstantiator, .sendableErasedInstantiator, .lazy, .sendableLazy, .hole:
				false
			}
			guard isLaidOut else { return .publicMockForm }
		}
		return nil
	}

	/// Whether `declaration` is built by its type's initializer, or by a hand-written mock that returns the concrete type,
	/// which its construction function returns as it is; a mock that returns another type is converted at each node.
	private static func isBuiltAsItsTypeOrByInitializer(_ declaration: DeclarationID, in world: some NodeRecordSources) -> Bool {
		switch world.construction(of: declaration) {
		case .initializer:
			return true
		case .handWrittenMock:
			let instantiable = world.scope(of: declaration).instantiable
			return ScopeGenerator.MockConstruction(instantiable: instantiable, useMockInitializer: true, builderTypesDeclaredEscaping: []).constructionReturnType == instantiable.concreteInstantiable
		case .seamCall, .publicMockCall, .constructionFunction, .fill:
			return false
		}
	}

	/// `record`, the record of a configured node of a public mock's world, built by its type's construction function
	/// (`MockLowering.PublicConstructionRecord`), `__safeDI_mock` where `usesMockInitializer` says the node is built with
	/// its hand-written mock, else `__safeDI_init`: the function takes the construction's arguments by their inner labels,
	/// then the builder `builderRead` reads, and itself calls the builder where it is set, so the node tries no closure first.
	static func publicMockConstruction(of record: BuiltPlaceRecord, instantiable: Instantiable, usesMockInitializer: Bool, builderRead: ValuePath) -> BuiltPlaceRecord {
		var record = record
		let construction = ScopeGenerator.MockConstruction(instantiable: instantiable, useMockInitializer: usesMockInitializer, builderTypesDeclaredEscaping: [])
		record.target = .mock(record.concreteType, name: usesMockInitializer ? ReservedName.publicMockFunctionName : MockLowering.PublicConstructionRecord.initializerFunctionName)
		record.arguments = zip(record.arguments, construction.callSiteArguments).map { read, argument in
			PlaceRead(argumentLabel: argument.innerLabel, label: read.label, property: read.property, source: read.source, staysOutsideSendableFunctions: read.staysOutsideSendableFunctions)
		}
		let builderName = ReservedName.configurationBuilderPropertyName
		record.argumentValues[record.arguments.count] = .member(builderName, of: builderRead)
		record.arguments.append(PlaceRead(argumentLabel: builderName, label: builderName, property: Property(label: builderName, typeDescription: .simple(name: builderName)), source: .binding(label: builderName)))
		record.alternatives = []
		return record
	}

	/// The alternative a child a public mock's root promotes tries before every other: the value `mock()` takes for it,
	/// under `name`, of `type`'s optional form.
	static func publicMockPromotedAlternative(named name: String, of type: TypeDescription) -> ConstructionAlternative {
		ConstructionAlternative(
			closure: .read(PlaceRead(argumentLabel: name, label: name, property: Property(label: name, typeDescription: .optional(type)), source: .binding(label: name))),
			bindingName: name,
			requiresAbsent: [],
			use: .boundValue,
			resultWrapper: nil,
		)
	}
}
