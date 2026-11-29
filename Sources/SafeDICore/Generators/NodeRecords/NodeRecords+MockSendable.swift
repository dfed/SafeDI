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

/// A mock root's node built in a `@Sendable` function of its own: a `SendableInstantiator`, erased or not, or a
/// `SendableLazilyInstantiated`. The function cannot capture the overrides, which are not `Sendable`, nor be handed them,
/// so its override is read into a local bound just before the function, which the function captures, as the walk writes
/// it (`ScopeGenerator.SendableOverrideExtractor`): the node's whole configuration, `<function>__overrides`, whose
/// fields its children read, or, for a node with no configuration, its override closure, `<function>__safeDIBuilder`.
/// A configuration of a type built in a `@Sendable` function takes the `Sendable` form, as does each configuration
/// beneath it, so the local can cross into the function.
///
/// A wrapper an actor is sent that is not `@Sendable` (an `Instantiator`, erased or not, or a `LazilyInstantiated` the
/// actor builds) reads its override so too (`isWrapperSentToActor(_:in:)`): its closure is sent with it, so it captures
/// the local, and hands it to the wrapper's function.
///
/// A node on a cycle reads no local: its function takes the places the mock's cycles enter, and is handed its
/// configuration with them (`NodeRecords+MockCycle.swift`). The closure that calls it is `@Sendable` too, so a body that
/// takes no places, whose own overrides that closure could not capture, binds the configuration it hands to the same
/// local before the node's place (`mockEnteredConfigurationLocal(of:labeled:handedBy:in:slots:)`).
///
/// The node's record is `mockConstruction`'s, marked `@Sendable` as the production kind's is
/// (`NodeRecords+Sendable.swift`); the local is a place of its parent's body, built in place before the node's
/// (`mockOverridesBindingPlace(of:record:in:slots:hasConfigurationByDeclaration:)`).
extension NodeRecords {
	/// The refusals of stage 1 a mock root's node built in a `@Sendable` function of its own discharges: `sendable`.
	static func mockSendableDischarges(of declaration: DeclarationID, in world: some NodeRecordSources) -> Set<NodeRecordRefusal> {
		isBuiltInSendableFunction(declaration, in: world) ? [.sendable] : []
	}

	/// The shapes of a node built in a `@Sendable` function this kind does not make yet, refused as `sendable`: a node
	/// beneath a child of it that has another parent or is on a cycle, or a child or node beneath one that reads its
	/// override into a local of its own (a node built in a `@Sendable` function, or a wrapper an actor is sent), whose
	/// function would be handed the local's field across the `@Sendable` function; and a node off every cycle whose
	/// parents' bodies would name its local apart differently. A child wrapper that builds nothing
	/// captures the local (`readsOverridesCapturedBySendableFunction(_:in:slots:)`), unless it has another parent, when
	/// each parent hands it its configuration (`isSharedChildOfSendableFunction(_:in:)`), in a world with no cycle
	/// (`checkMockCycles(in:slots:)`). A node with more than one parent is built by one function the root's body declares,
	/// which each parent's body hands the local it binds the node's override to, as `mockSendableOverrideSlot(of:labeled:typed:in:)`
	/// hands any node the root does not build alone.
	///
	/// A node on a cycle reads no local of its own: its function is handed its configuration with the places entered
	/// (`NodeRecords+MockCycle.swift`), which each parent's call hands it and which `mock()` declares in their `Sendable`
	/// form (`mockConfigurationTypeNamesHandedWithPlacesThatMustBeSendable(in:slots:)`). So it may have several parents,
	/// and each child is handed its override of that configuration, in each body that builds it
	/// (`mockPlace(_:record:of:builtBy:in:slots:)`), so only the local's name is refused of such a node: a body that takes
	/// no places binds the configuration it hands the node to that local
	/// (`mockEnteredConfigurationLocal(of:labeled:handedBy:in:slots:)`). A child on a cycle of a node on none is handed
	/// the places too, where the node's function hands it a field of the node's local.
	static func mockSendableRefusals(of declaration: DeclarationID, in world: some NodeRecordSources) -> [NodeRecordRefusal] {
		guard isBuiltInSendableFunction(declaration, in: world), let label = world.property(of: declaration)?.label else { return [] }
		// Each body that builds the node binds its local, named apart in that body as the walk names it. A node on a cycle
		// is handed its configuration, which each body names for itself (`mockEnteredConfigurationLocal(of:labeled:handedBy:in:slots:)`);
		// any other is read under its first parent's name, so every parent's body must name it alike.
		guard world.isOnCycle(declaration) || mockOverridesLocalNamesAgree(of: declaration, labeled: label, in: world) else { return [.sendable] }
		guard !world.isOnCycle(declaration) else { return [] }
		for child in world.edges(from: declaration) where !world.isOnCycle(child) {
			guard !isBuiltInSendableFunction(child, in: world), !isWrapperSentToActor(child, in: world) else { return [.sendable] }
			// A child that builds children reads its own field of the local, and hands each node it builds that node's field
			// of its own, at every depth (`mockOverridesOfChildren(of:in:slots:)`): each node beneath the child has one
			// parent, so each is visited once, and none reads a local of its own.
			var beneathChild = Array(world.edges(from: child))
			while let descendant = beneathChild.popLast() {
				guard !world.isOnCycle(descendant),
				      world.hasExactlyOneParent(descendant),
				      !isBuiltInSendableFunction(descendant, in: world),
				      !isWrapperSentToActor(descendant, in: world)
				else { return [.sendable] }
				beneathChild.append(contentsOf: world.edges(from: descendant))
			}
		}
		return []
	}

	/// The shape of a wrapper an actor is sent (`isWrapperSentToActor(_:in:)`) that is not made yet, refused as
	/// `mockActor`: a local whose name a node's label or function takes, which the walk names apart.
	static func mockActorWrapperRefusals(of declaration: DeclarationID, in world: some NodeRecordSources) -> [NodeRecordRefusal] {
		guard isWrapperSentToActor(declaration, in: world),
		      let label = world.property(of: declaration)?.label,
		      overridesLocalNameIsTaken(ofNodeLabeled: label, isConfigured: isConfigured(declaration, in: world), in: world)
		else { return [] }
		return [.mockActor]
	}

	/// Whether a node's label or function takes the name of the local the override of the node labeled `label` is read
	/// into: its configuration's where `isConfigured`, and otherwise its override closure's
	/// (`mockOverridesLocal(of:labeled:typed:isConfigured:builtBy:in:)`).
	private static func overridesLocalNameIsTaken(ofNodeLabeled label: String, isConfigured: Bool, in world: some NodeRecordSources) -> Bool {
		overridesLocalNameIsTaken(mockOverridesLocalName(ofNodeLabeled: label, isConfigured: isConfigured), in: world)
	}

	/// Whether a node's label or function takes `localName`.
	private static func overridesLocalNameIsTaken(_ localName: String, in world: some NodeRecordSources) -> Bool {
		// Every node but the root is built as a property.
		let labels = (1..<Int32(world.declarationCount)).compactMap { world.property(of: $0)?.label }
		return labels.contains { $0 == localName || ScopeGenerator.functionName(toBuildPropertyNamed: $0) == localName }
	}

	/// Whether every body that builds `declaration`, the node labeled `label`, names the local its override is read into
	/// alike (`mockOverridesLocalName(of:labeled:isConfigured:builtBy:in:)`), in the node's own form and in a
	/// configuration's, which a body that hands it the places entered binds (`mockEnteredConfigurationLocal(of:labeled:handedBy:in:slots:)`).
	private static func mockOverridesLocalNamesAgree(of declaration: DeclarationID, labeled label: String, in world: some NodeRecordSources) -> Bool {
		Set([isConfigured(declaration, in: world), true]).allSatisfy { isConfigured in
			let base = mockOverridesLocalName(ofNodeLabeled: label, isConfigured: isConfigured)
			return !overridesLocalNameIsTaken(base, in: world)
				|| Set(world.parents(of: declaration).map { mockOverridesLocalName(apartFrom: base, inBodyOf: $0.parent, in: world) }).count == 1
		}
	}

	/// Where `declaration`, a mock root's node built in a `@Sendable` function as the property labeled `label`, reads its
	/// override, a value of `type`: the local its parent's body binds it to before the function, which a function the
	/// root's body declares captures, as the walk writes it. Every other function is declared in the root's body too, away
	/// from the local, so it is handed the local's value as `mockOverrideSlot(of:labeled:typed:in:hasFunction:handsOverridesToChildren:isSendable:)`
	/// hands any function its overrides: the value is a configuration of the `Sendable` form, or a `@Sendable` closure,
	/// so it may cross into the function.
	static func mockSendableOverrideSlot(
		of declaration: DeclarationID,
		labeled label: String,
		typed type: TypeDescription,
		in world: some NodeRecordSources,
	) -> (value: ValuePath, passedArguments: [PassedArgument]) {
		let local = ValuePath.read(mockOverridesLocal(of: declaration, labeled: label, typed: type, isConfigured: isConfigured(declaration, in: world), in: world))
		if capturesOverridesLocal(declaration, in: world) {
			return (local, [])
		} else {
			return (
				.passedArgument(ReservedName.mockOverridesParameterName),
				[PassedArgument(parameterName: ReservedName.mockOverridesParameterName, type: type, value: local, staysOutsideSendableFunctions: false)],
			)
		}
	}

	/// Whether a mock root's node captures the local its override is read into: a node built in a `@Sendable` function
	/// where the root's body builds it, and so declares both. A wrapper an actor is sent (`isWrapperSentToActor(_:in:)`)
	/// is built in a function the root's body declares once, before the local, so it is handed the local.
	static func capturesOverridesLocal(_ declaration: DeclarationID, in world: some NodeRecordSources) -> Bool {
		!isWrapperSentToActor(declaration, in: world) && world.isBuiltByRootAlone(declaration)
	}

	/// Whether a node of a mock root's world is a child of a node built in a `@Sendable` function that captures the local
	/// its override is read into (`capturesOverridesLocal(_:in:)`) and takes no places `slots` enter: its own function,
	/// declared in the root's body and called inside the `@Sendable` one, captures that local too, and is handed nothing.
	/// The node's first parent is the world's to answer (`NodeRecordSources.firstParentCapturesOverridesLocal(_:)`): a row
	/// of the mock worlds' shared graph answers it for the world it is made for.
	static func readsOverridesCapturedBySendableFunction(_ declaration: DeclarationID, in world: some NodeRecordSources, slots: MockEnteredSlots?) -> Bool {
		// Only a world with a cycle has slots, and the mock worlds share nothing a cycle reaches.
		guard !(slots.map { slots in world.parents(of: declaration).first.map { takesMockEnteredPlaces($0.parent, in: slots) } ?? false } ?? false), !isSharedChildOfSendableFunction(declaration, in: world) else { return false }
		return world.firstParentCapturesOverridesLocal(declaration) || readsOverridesOfChildCapturingLocal(declaration, in: world)
	}

	/// Whether a node of a mock root's world is the one child of a node that has one parent and is a child of a
	/// `@Sendable` function that captures the local (`NodeRecordSources.firstParentCapturesOverridesLocal(_:)`), or of a
	/// node beneath one so, at any depth: its function, declared in the root's body and called inside the child's, captures
	/// the local too, and reads its field of its parent's field (`mockOverridesOfChildren(of:in:slots:)`).
	private static func readsOverridesOfChildCapturingLocal(_ declaration: DeclarationID, in world: some NodeRecordSources) -> Bool {
		guard world.hasExactlyOneParent(declaration), let parent = world.parents(of: declaration).first?.parent, parent != world.rootDeclaration else { return false }
		return world.hasExactlyOneParent(parent) && (world.firstParentCapturesOverridesLocal(parent) || readsOverridesOfChildCapturingLocal(parent, in: world))
	}

	/// Whether a mock root's node on no cycle is a child of a node on no cycle built in a `@Sendable` function, and has
	/// another parent. (A node on a cycle built in a `@Sendable` function hands its children their configurations with
	/// the places entered, `NodeRecords+MockCycle.swift`.) One function per family builds it (`TypeKeyLayout`), and each parent's call hands it its configuration,
	/// of the `Sendable` form since the node's type is configured inside a `@Sendable` function, so no family's function
	/// captures a parent's local: the `@Sendable` one is called inside the `@Sendable` function and the plain one
	/// elsewhere, where the walk nests a copy of the function in each parent's that reads its parent's overrides
	/// (approved mock difference 41).
	static func isSharedChildOfSendableFunction(_ declaration: DeclarationID, in world: some NodeRecordSources) -> Bool {
		!world.isOnCycle(declaration) && !world.hasExactlyOneParent(declaration) && world.parents(of: declaration).contains { !world.isOnCycle($0.parent) && isBuiltInSendableFunction($0.parent, in: world) }
	}

	/// Where the children of `parent`, a node of a mock root's world, read their overrides: the configuration a function
	/// that takes the places `slots` enter was handed with them (`mockEnteredConfiguration`), which reads no local; the
	/// local a node built in a `@Sendable` function captures; and otherwise the overrides `parent`'s body was handed, which the root's body
	/// reads of `mock()`'s own.
	static func mockOverridesOfChildren(of parent: DeclarationID, in world: some NodeRecordSources, slots: MockEnteredSlots?) -> ValuePath {
		if let slots, takesMockEnteredPlaces(parent, in: slots) {
			mockEnteredConfiguration
		} else if parent != world.rootDeclaration, isBuiltInSendableFunction(parent, in: world), capturesOverridesLocal(parent, in: world), let property = world.property(of: parent) {
			.read(mockOverridesLocal(
				of: parent,
				labeled: property.label,
				typed: mockConfigurationType(of: world.scope(of: parent).instantiable),
				isConfigured: true,
				in: world,
			))
		} else if parent != world.rootDeclaration, world.hasExactlyOneParent(parent), world.firstParentCapturesOverridesLocal(parent) || readsOverridesOfChildCapturingLocal(parent, in: world), let property = world.property(of: parent), let parentsParent = world.parents(of: parent).first?.parent {
			// A child of a `@Sendable` function that captures its local, or a node beneath one, hands its children its own
			// field of its parent's, as the walk's copy nested in the `@Sendable` function reads it.
			.member(property.label, of: mockOverridesOfChildren(of: parentsParent, in: world, slots: slots))
		} else {
			.passedArgument(ReservedName.mockOverridesParameterName)
		}
	}

	/// The local `declaration`, a node of a mock root's world built as the property labeled `label` in a `@Sendable`
	/// function of its own, reads its override into, a value of `type`: its configuration where `isConfigured`, and
	/// otherwise its override closure. The body of `parent` binds it, or of the node's first parent where `parent` is
	/// `nil` (every parent's body names it alike, or the node is refused: `mockSendableRefusals(of:in:)`).
	static func mockOverridesLocal(of declaration: DeclarationID, labeled label: String, typed type: TypeDescription, isConfigured: Bool, builtBy parent: DeclarationID? = nil, in world: some NodeRecordSources) -> PlaceRead {
		let name = mockOverridesLocalName(of: declaration, labeled: label, isConfigured: isConfigured, builtBy: parent, in: world)
		return PlaceRead(argumentLabel: name, label: name, property: Property(label: name, typeDescription: type), source: .binding(label: name))
	}

	/// The name of the local `mockOverridesLocal(of:labeled:typed:isConfigured:builtBy:in:)` reads: the walk's, the node's
	/// function's name and its form, with `_` appended while the body that binds it takes the name. The walk's extractor
	/// claims it from the names of the body's level, which hold the function of each node the body builds and of each
	/// node those build (`MockLowering.Walk.enterLevel(of:boundAs:renamedFunctionNames:)`). The body's names are read only
	/// where a label or function anywhere in the world takes the name, which nearly none does.
	private static func mockOverridesLocalName(of declaration: DeclarationID, labeled label: String, isConfigured: Bool, builtBy parent: DeclarationID?, in world: some NodeRecordSources) -> String {
		let base = mockOverridesLocalName(ofNodeLabeled: label, isConfigured: isConfigured)
		guard overridesLocalNameIsTaken(base, in: world), let parent = parent ?? world.parents(of: declaration).first?.parent else { return base }
		return mockOverridesLocalName(apartFrom: base, inBodyOf: parent, in: world)
	}

	/// `base`, with `_` appended while the function of a node `parent`'s body builds, or of a node one of those builds,
	/// takes it.
	private static func mockOverridesLocalName(apartFrom base: String, inBodyOf parent: DeclarationID, in world: some NodeRecordSources) -> String {
		var functionNames = Set<String>()
		for child in world.edges(from: parent) {
			for node in [child] + world.edges(from: child) {
				if let label = world.property(of: node)?.label {
					functionNames.insert(ScopeGenerator.functionName(toBuildPropertyNamed: label))
				}
			}
		}
		var name = base
		while functionNames.contains(name) {
			name = "\(name)_".spelledAsJoinedIdentifier
		}
		return name
	}

	/// The place that binds `record`'s override before its `@Sendable` function, where `record` is the record of a mock
	/// root's node built in one (`mockOverrideSlot(of:labeled:typed:in:hasFunction:handsOverridesToChildren:isSendable:)`),
	/// and `nil` for any other record: the field of its parent's overrides under its label, built in place.
	static func mockOverridesBindingPlace(of declaration: DeclarationID, record: PlaceRecord, in world: some NodeRecordSources, slots: MockEnteredSlots?, hasConfigurationByDeclaration: [Bool]?) -> BuiltPlaceRecord? {
		// A function that takes the places entered is handed its configuration with them, which a body that takes none binds
		// to the local itself (`mockEnteredConfigurationLocal(of:labeled:handedBy:in:slots:)`).
		guard world.isMockWorld, case let .built(built) = record, built.isSendable || isWrapperSentToActor(declaration, in: world), hasConfigurationByDeclaration?[Int(declaration)] ?? true, !(slots.map { takesMockEnteredPlaces(declaration, in: $0) } ?? false) else { return nil }
		let instantiable = world.scope(of: declaration).instantiable
		let isConfigured = isConfigured(declaration, in: world)
		let usesHandWrittenMock = world.construction(of: declaration) == .handWrittenMock && instantiable.mockInitializer != nil
		let type = mockOverrideType(of: built, usesHandWrittenMock: usesHandWrittenMock, isConfigured: isConfigured, isSendable: built.isSendable, instantiable: instantiable)
		let local = mockOverridesLocal(of: declaration, labeled: built.property.label, typed: type, isConfigured: isConfigured, in: world)
		return mockOverridesBinding(of: local, to: mockConfigurationField(named: built.property.label))
	}

	/// The place that binds `local`, a local a mock's `@Sendable` function reads its override of, to `value`, built in
	/// place in the body that reads `value`.
	static func mockOverridesBinding(of local: PlaceRead, to value: ValuePath) -> BuiltPlaceRecord {
		let type = local.property.typeDescription
		var binding = BuiltPlaceRecord(
			property: local.property,
			isErased: false,
			concreteType: type,
			isExtension: false,
			target: .initializer(type),
			arguments: [],
			forwardedProperties: [],
			cycleParameters: [],
			callCycleArguments: [],
			functionName: local.label,
			isSendable: false,
			typesDeclaredEscaping: [],
			lineEnd: "",
			hasFunction: false,
			children: [],
			node: PlanNode(),
		)
		binding.constructionValue = ConstructionValue(value: value, resultWrapper: nil)
		return binding
	}

	/// Whether a node of a mock root's world has a configuration, as its record's override type says
	/// (`mockConstructionRecord(of:variant:in:unavailableProperties:lazilyInstantiatedInstanceProperties:receivesBoundAgain:wrapperArgumentNames:typesDeclaredEscaping:children:)`):
	/// whether it builds a child with an override of its own (`buildsMockChildWithOverride(_:in:)`), or passes its
	/// construction a field of its configuration (`mockConfigurationFieldArguments(of:in:)`). A node whose children are
	/// all renames has none, so the local its override is bound to is named as a closure's.
	static func isConfigured(_ declaration: DeclarationID, in world: some NodeRecordSources) -> Bool {
		buildsMockChildWithOverride(declaration, in: world) || !mockConfigurationFieldArguments(of: declaration, in: world).isEmpty
	}

	/// The type of the configuration of a node of `instantiable`'s type.
	static func mockConfigurationType(of instantiable: Instantiable) -> TypeDescription {
		.nested(name: ScopeGenerator.mockConfigurationStructName, parentType: instantiable.concreteInstantiable, generics: [])
	}

	private static func mockOverridesLocalName(ofNodeLabeled label: String, isConfigured: Bool) -> String {
		"\(ScopeGenerator.functionName(toBuildPropertyNamed: label))__\(isConfigured ? "overrides" : ReservedName.configurationBuilderPropertyName)".spelledAsJoinedIdentifier
	}

	/// Whether a node of a mock root's world is built in a `@Sendable` function of its own.
	static func isBuiltInSendableFunction(_ declaration: DeclarationID, in world: some NodeRecordSources) -> Bool {
		switch world.kind(of: declaration) {
		case .sendableInstantiator, .sendableErasedInstantiator, .sendableLazy:
			true
		case .constant, .instantiator, .erasedInstantiator, .lazy, .alias, .hole:
			false
		}
	}

	/// Whether a node of a mock root's world is a wrapper an actor's initializer is sent: an `Instantiator`, erased or
	/// not, or a `LazilyInstantiated`, built by an actor the mock builds with its initializer. The wrapper's closure would
	/// capture the overrides the actor's function was handed, which are not `Sendable`, so its override is read into a
	/// local before it, as a `@Sendable` function's is, and as the walk writes it (`isInsideActorArgument` in
	/// `MockLowering+Walk.swift`).
	static func isWrapperSentToActor(_ declaration: DeclarationID, in world: some NodeRecordSources) -> Bool {
		switch world.kind(of: declaration) {
		case .instantiator, .erasedInstantiator, .lazy:
			world.isSentToActor(declaration)
		case .constant, .sendableInstantiator, .sendableErasedInstantiator, .sendableLazy, .alias, .hole:
			false
		}
	}

	/// Whether a node of a mock root's world, or its root, is an actor the mock builds with its initializer, which is
	/// sent each of its arguments.
	static func isActorBuiltWithInitializer(_ declaration: DeclarationID, in world: some NodeRecordSources) -> Bool {
		let instantiable = world.scope(of: declaration).instantiable
		return instantiable.declarationType == .actorType && !(world.construction(of: declaration) == .handWrittenMock && instantiable.mockInitializer != nil)
	}
}
