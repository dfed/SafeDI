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

/// A mock root `generateMockCode` builds no generator tree for: an internal mock no call in whose tree needs it
/// (`MockRootTreeChecks.callsThatNeedTree`), whose world answers its tree's names (`MockTreeNamesFromWorld`), and that no check of its tree needs
/// (`MockRootTreeChecks`), laid out from node records where a test turns them on
/// (`NodeRecordsObservation.laysOutMockRoots`). Everything its lowering reads comes from its world and the signature the
/// world's names lower (`ScopeGenerator.lowerUnbuiltMockRoot(_:of:names:context:cleanWorld:prelaidRows:)`). Where its records refuse it, its tree is
/// built after all, from its promotion (`DependencyTreeGenerator.PromotedMockRoot`), and lowered as every other root's.
/// It holds the root's world, whose frozen table shares its storage with the other mock roots' tables, until the root is
/// lowered. A root the mock worlds' pre-pass can decide clean before it is named is named from its world's top graph
/// (`MockWorldsTopGraphNaming`), and holds no world built whole: its lowering builds one only where its clean records
/// refuse it (`worldBuiltWhole(reading:)`).
struct UnbuiltMockRoot: Sendable {
	/// The root of the mock root's world, with the receives only if available its promotion passes `nil`.
	let worldRoot: MockWorldRoot
	/// The graph the root was named from, which its complete names read the root's level of; `nil` for a root made
	/// before its names (`beforeNames(_:worldRoot:rows:declaration:flatParameterMockDefaults:foreignPublicMockTypesBuiltInline:)`),
	/// made from the rows graph, which its world's top graph names once its world is laid out (`MockWorldsSharing.NamingLater`).
	private(set) var namedFrom: NamingGraph?
	/// The names of the root's tree and the inputs of its parameters, both read from its world.
	private(set) var treeNames: ScopeGenerator.TreeNames
	private(set) var inputs: MockRootParameterInputs
	/// The children the root's level builds, in build order, read off the world (`MockTreeNamesFromWorld.rootInputs(ofWorld:spelledAs:at:declaring:)`).
	let childrenInBuildOrder: [Property]
	/// The loop of builders each of `childrenInBuildOrder` is a member of, in their order, -1 for none.
	let loopsOfChildren: [Int32]
	/// The position of each of `childrenInBuildOrder` among them in a tree without places (`TypeFactsEdge.inlinePosition`).
	let inlinePositionsOfChildren: [Int32]
	/// The parameters of `mock()` other than its overrides, lowered from the world's names and inputs.
	private(set) var signature: MockLowering.RootSignature
	/// The nodes of the root's level, in build order, read off the world.
	let rootLevelNodes: [MockLowering.LevelNode]
	/// The members of the root's loops of builders the root's level binds no wrapper of: read only inside their loop, and
	/// not by the mocked type's construction.
	let loopMembersBoundNowhere: Set<Property>
	/// The types the root's world builds that another module generates a public mock for, each built inline, since a root
	/// whose tree holds a call keeps it (`MockRootTreeChecks.holdsCall`). The module's check of hand-written mocks named like
	/// such a mock reads them, as it reads the types the trees of the other roots reach (`generateMockCode`).
	let foreignPublicMockTypesBuiltInline: Set<TypeDescription>
	/// The declaration of the root's type in the rows graph the root was made from before its names
	/// (`beforeNames(_:worldRoot:rows:declaration:flatParameterMockDefaults:foreignPublicMockTypesBuiltInline:)`), whose
	/// own imports are those of the root's file where its world takes no rows and it is one call of its own type's home
	/// (`MockWorldsSharing.imports(ofCleanMockedType:calledHomeRows:homes:rowsDeclaration:rowsVisited:)`); `nil` for a
	/// root named from a graph.
	let rowsDeclaration: DeclarationID?
	/// The calls of other modules' public mocks in the root's tree whose tiers omit a parameter, in the tree's order, read
	/// from its world where its records say it holds one (`MockRootTreeChecks.holdsCallOmittingParameter`), else empty: a
	/// public mock left unbuilt takes the parameters they omit that nothing else in its tree receives on no tier
	/// (`ScopeGenerator.noTierParameters(ofCalls:leftOut:)`), as its tree would.
	var omittingPublicMockCalls = [PublicMockCall]()
	/// The modules of the types that receive each label in a public mock's tree, where the root is named from the facts of
	/// the module's mock roots (`MockParameterFacts`); `nil` for any other, whose world lists them.
	var receiverModulesByLabel: [String: Set<String?>]?

	/// Whether the root was named from its world's top graph and has since released it (`releasingTopGraph()`): its
	/// `namedFrom` is then `nil`, and its names are the pre-pass's (`MockWorldsSharing.names(ofMockedType:)`).
	private(set) var releasedTopGraph = false

	/// The graph a root left unbuilt is named from.
	enum NamingGraph: Sendable {
		/// Its world built whole, which its node records are made from too where its world is not clean.
		case worldBuiltWhole(TypeFactsGraph)
		/// Its world's top graph (`MockWorldsSharedGraph.World.topGraph`), which holds the root's level as the world built
		/// whole does, each frontier answering for its shared subtree.
		case topGraph(TypeFactsGraph)

	}

	/// This root, a public mock's, with `builders` in its inputs: the builders its facts shape for its own hole sites
	/// (`DependencyTreeGenerator.publicMockBuilders(of:names:childrenInBuildOrder:tree:in:mockDefaults:publicMockContext:namesMemberBindings:planParameters:)`), which its
	/// signature is lowered again with, so that `mock()` takes them and its records bind each site from its builder, as the
	/// tree's build carries the builders it shapes (`buildMockRootTree`).
	func takingBuilders(_ builders: DependencyTreeGenerator.ShapedBuilders, of instantiable: Instantiable, flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault]) -> UnbuiltMockRoot {
		var root = self
		root.inputs.mockBuilders = builders
		root.signature = ScopeGenerator.lowerRootSignature(of: instantiable, flatParameterMockDefaults: flatParameterMockDefaults, tree: treeNames, inputs: root.inputs)
		return root
	}

	/// The world of the mock root whose world's root is `worldRoot`, built whole: the one place a mock root left unbuilt
	/// builds it, for its names where its world is not decided clean, for its lowering where its clean records refuse it,
	/// and for the oracles that compare a clean root with its world built whole.
	/// Its records' facts are read from, and made into, `recordFacts`: the driver's store for the module's mock graphs, or
	/// one that reads it frozen (`TypeFactsRecordFacts.ByRecord`).
	/// A world whose places of one hole type are read apart by the public mock built inline above them is built again with
	/// `inlinePlaceBuilderReads` (`TypeFactsInlinePlaceBuilderReads`).
	static func worldBuiltWhole(of worldRoot: ConstructionScope, inlinePlaceBuilderReads: TypeFactsInlinePlaceBuilderReads? = nil, recordFacts: inout TypeFactsRecordFacts.ByRecord) -> TypeFactsGraph {
		TypeFactsGraph(root: worldRoot, forMockGeneration: true, inlinePlaceBuilderReads: inlinePlaceBuilderReads, recordFacts: &recordFacts)
	}

	/// Why a mock root keeps its generator tree, for the observation that counts the roots left unbuilt.
	enum Refusal: String, Sendable {
		/// A check of the tree the root's scopes say can find something there (`MockRootTreeChecks.needingTree`).
		case treeCheck
		/// The world does not answer the tree's names, or its signature (`MockTreeNamesFromWorld`).
		case treeNames
		/// An erased instantiator whose first generic argument is not the forwarded properties of the type it builds, an
		/// error the tree's build reports (`ErasedInstantiatorForwardedPropertiesMismatchError`).
		case erasedInstantiator
		/// A public mock whose facts do not read the builders of its own hole sites
		/// (`DependencyTreeGenerator.publicMockBuilders(of:names:childrenInBuildOrder:tree:in:mockDefaults:publicMockContext:namesMemberBindings:planParameters:)`), which its
		/// tree's build shapes.
		case publicMockHoles
	}

}

extension UnbuiltMockRoot {

	/// The imports the mock of `instantiable` takes outside its tree (`ScopeGenerator.fulfillersOfMockOutsideTree(mockDefaults:)`),
	/// its parameters classified from its world's names.
	func fulfillersOfMockOutsideTree(of instantiable: Instantiable, mockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault]) -> Set<FulfillerImports.Fulfiller> {
		ScopeGenerator.fulfillersOfMockOutsideTree(of: instantiable, mockDefaults: mockDefaults) { mockDefaults in
			ScopeGenerator.mockRootParameters(instantiable: instantiable, mockDefaults: mockDefaults, treeNames: treeNames.names, inputs: inputs)
		}
	}
}

extension MockLowering {
	/// The names the level of the mock root of `instantiable`, whose `mock()` takes `signature`, binds, and what the root's
	/// body is declared inside (`outerDeclarations(of:)` around the receives the level binds again), read from the nodes of
	/// the level alone (`rootLevelNodes(ofWorld:)`), in the order the root builds them. A world's top graph holds its root's
	/// level as the world built whole does (`TypeFactsGraph(topOf:forMockGeneration:frontierRows:)` cuts only beneath a
	/// shared row, and the root is no row), so the mock worlds' pre-pass reads a world's outer declarations from it
	/// (`MockWorldsSharing.outerDeclarations(ofMockedType:)`) by the rule a root left unbuilt is named by.
	static func rootLevelDeclarations(of instantiable: Instantiable, signature: RootSignature, rootLevelNodes: [LevelNode]) -> (names: RootLevelNames, outerDeclarations: [Property]) {
		let levelNames = rootLevelNames(of: rootLevelNodes, besideNamesTaken: RootLevelNamesTaken(of: signature), renamesAbove: rootRenamesAbove(of: instantiable, signature: signature))
		let receivesBoundAgain = rootBindings(of: levelNames, instantiable: instantiable, signature: signature, nodeProperties: nodeProperties(of: rootLevelNodes), bodyIndent: "").receivesBoundAgain
		return (levelNames, outerDeclarations(around: receivesBoundAgain, outerDeclarations(of: instantiable, signature: signature)))
	}

	/// What `mock()` binds of its `@Sendable` autoclosure parameters before its nodes, in the order the walk binds them
	/// (`lowerMockRootWithTree(of:context:worldRoot:)`): each parameter read into its local
	/// (`RootSignature.autoclosureLocals`), then the value of each the mocked type instantiates, bound from its local, or, for
	/// a place of a seam's own mock, from its builder, in the order the type declares them. Each with the declaration it makes, which node records read.
	static func rootAutoclosureBindings(of instantiable: Instantiable, signature: RootSignature) -> [(line: String, declaration: Property)] {
		let bindings = signature.uncoveredAutoclosureBindings
		// The mocked type's own places of a seam's own mock are bound from their builders there too, as the walk binds them
		// (`ScopeGenerator.SendableAutoclosureParameter.binding`).
		let placeBuilderBindings = signature.builderDeclarationsAndPlaceBindings.placeBuilderBindings
		let rootPlaces = Set(signature.passedUpBuilders.flatMap { $0.places.map(\.property) })
		return signature.autoclosureLocals + mockedTypeUncoveredProperties(of: instantiable, signature: signature).compactMap { property in
			((rootPlaces.contains(property) ? placeBuilderBindings[property] : nil) ?? bindings[property]).map { (line: $0.text, declaration: $0.property) }
		}
	}

	/// What the body of the mock of a root left unbuilt is declared inside, around the mocked type's own receives bound
	/// again: the parameters of `mock()`, the names it binds its place builders under and the builders a call passes up
	/// (`RootSignature.builderDeclarationsAndPlaceBindings`), the local each `@Sendable` autoclosure parameter is read into
	/// and the value of each the mocked type instantiates (`rootAutoclosureBindings(of:signature:)`), each override of what its tree
	/// receives only if available that something fulfills, then each override of a dependency nothing fulfills, and after
	/// the receives bound again, the wrappers it makes of the instances it takes.
	static func outerDeclarations(of instantiable: Instantiable, signature: RootSignature) -> (beforeReceivesBoundAgain: [Property], afterReceivesBoundAgain: [Property]) {
		let overridesBoundBeforeNodes = signature.onlyIfAvailableOverrides.filter { signature.unavailableDependencyOverrideNames[$0.receivedProperty] == nil }
		let unavailableDependencyOverrides = signature.onlyIfAvailableOverrides.filter { signature.unavailableDependencyOverrideNames[$0.receivedProperty] != nil }
		var before = signature.parameters.map(\.declaration)
		before += signature.builderDeclarationsAndPlaceBindings.declarations
		before += passedUpBuilderReceivesBoundAgain(of: instantiable, signature: signature).map(\.declaration)
		before += rootAutoclosureBindings(of: instantiable, signature: signature).map(\.declaration)
		before += overridesBoundBeforeNodes.map { Property(label: $0.name, typeDescription: $0.typeDescription) }
		before += unavailableDependencyOverrides.map { Property(label: signature.unavailableDependencyOverrideNames[$0.receivedProperty] ?? $0.name, typeDescription: $0.typeDescription) }
		return (before, signature.lazilyInstantiatedBindings.map { Property(label: $0.name, typeDescription: $0.boundType) })
	}

	/// What the body of a mock root's records is declared inside: `declarations`, around `receivesBoundAgain`, the mocked
	/// type's own receives bound again (`RootBindings.receivesBoundAgain`). The root's names
	/// (`UnbuiltMockRoot.completeNames(of:cycleEdges:sendableConfigurationTypeNames:)`) and its lowering read it alike.
	static func outerDeclarations(around receivesBoundAgain: [Property], _ declarations: (beforeReceivesBoundAgain: [Property], afterReceivesBoundAgain: [Property])) -> [Property] {
		var outerDeclarations = declarations.beforeReceivesBoundAgain
		outerDeclarations += receivesBoundAgain
		outerDeclarations += declarations.afterReceivesBoundAgain
		return outerDeclarations
	}

	/// The mocked type's receives only if available its construction is passed `nil`, as the walk of its tree reads them
	/// off its root's generator (`Scope`'s `unavailableOptionalProperties`): each a required receive of its label pins
	/// wherever the type is built, which production passes `nil` though the root binds a form of it (nothing is above the
	/// mocked type to pin it from above), and each that neither the type's own created properties nor the root's level bind
	/// a form of: the parameters of `mock()`, the bindings of its overrides, the wrappers it makes of the instances it takes,
	/// and the level's nodes.
	static func rootUnavailableProperties(of instantiable: Instantiable, signature: RootSignature, nodeProperties: Set<Property>, receivesPassedNil: MockReceivesPassedNil) -> Set<Property> {
		let declaredProperties = nodeProperties
			.union(signature.properties)
			.union(signature.onlyIfAvailableOverrides.map(\.receivedProperty))
			// The wrappers `mock()` makes of the instances it takes, under the labels they wrap.
			.union(signature.lazilyInstantiatedBindingNamesByLabelAndType.flatMap { label, names in names.keys.map { Property(label: label, typeDescription: $0) } })
			.union(instantiable.dependencies.filter { !$0.source.isReceived }.map(\.property))
		let boundForms = Set(declaredProperties.flatMap { CycleParameter.forms(providedBy: $0) })
		let concreteType = instantiable.concreteInstantiable
		return Set(instantiable.dependencies.compactMap { dependency -> Property? in
			guard dependency.source == .received(onlyIfAvailable: true),
			      receivesPassedNil.pinnedWhereverBuilt[dependency.property.label]?[concreteType]?.contains(dependency.property) == true
			      || !boundForms.contains(dependency.property)
			else { return nil }
			return dependency.property
		})
	}
}

extension ScopeGenerator {
	/// The mock of `instantiable`, whose tree `root` leaves unbuilt, laid out from the node records of its world, or `nil`
	/// where they refuse it, and its tree must be built: what the walk of its tree writes
	/// (`lowerMockRootWithTree(of:context:worldRoot:)`) where node records lay it out, every input read from its world and
	/// its signature, and `names`, the root's complete names (`UnbuiltMockRoot.completeNames(of:cycleEdges:sendableConfigurationTypeNames:)`). A refusal is
	/// reported to no test, since the walk of the tree built after asks node records again. Where `cleanWorld` is given,
	/// the pre-pass decided the root's world clean (`MockWorldsSharing.cleanWorld(ofMockedType:)`): its records are those of
	/// its top graph with its rows, and no world is built whole; `nil` then says those records refuse it, and the driver
	/// lowers it again from its world built whole. A root laid out from its clean world holds no configuration record yet:
	/// it comes with its walk of its configured nodes (`MockLowering.RootSurface.cleanConfigurationWalk`), whose records the
	/// module makes once every root is lowered.
	///
	/// A root made before its names, whose world takes no rows, is lowered with `names` `nil`, only as one call of its own
	/// type's home: its signature takes nothing beside its overrides (`UnbuiltMockRoot.beforeNames(_:worldRoot:rows:declaration:flatParameterMockDefaults:foreignPublicMockTypesBuiltInline:)`),
	/// so the names its level binds are read from that signature and the level's nodes alone
	/// (`MockLowering.rootLevelDeclarations(of:signature:rootLevelNodes:)`), and no record of its world is made; `nil`
	/// where that call does not lay it out, and the root is named.
	static func lowerUnbuiltMockRoot(_ root: UnbuiltMockRoot, of instantiable: Instantiable, context: MockContext) throws -> MockLowering.Result {
		// A type with no dependencies and no default-valued parameter is one call of its construction (`lowerMockRoot(context:worldRoot:promotion:)`),
		// but for a public mock, whose tiers and guard its plan writes.
		if instantiable.generateMock != .public, instantiable.dependencies.isEmpty, (instantiable.mockInitializer ?? instantiable.initializer)?.arguments.contains(where: \.hasDefaultValue) == false {
			return MockLowering.Result(code: mockWithoutTree(of: instantiable, context: context))
		}
		if instantiable.generateMock == .public, let publicMockContext = context.publicMockContext, let lowered = publicMockWithoutTree(ifBuildingNothingButTypeOf: instantiable, publicMockContext: publicMockContext, context: context) {
			return lowered
		}
		let signature = root.signature.bindingOverridesAsTypeBodiesReadThem(of: instantiable)
		let bodyIndent = "\(standardIndent)\(standardIndent)"
		// `mock()` binds what it takes before its nodes as the walk does, with no builder a call passes up: each override of
		// what its tree receives only if available that something fulfills, then the wrappers it makes of the instances it
		// takes and the mocked type's own receives bound again under their labels, which the one rule the walk reads gives
		// (`MockLowering.rootBindings(of:instantiable:signature:nodeProperties:bodyIndent:)`) from the names the world's
		// level binds.
		let overridesBoundBeforeNodes = signature.onlyIfAvailableOverrides.filter { signature.unavailableDependencyOverrideNames[$0.receivedProperty] == nil }
		let unavailableDependencyOverrides = signature.onlyIfAvailableOverrides.filter { signature.unavailableDependencyOverrideNames[$0.receivedProperty] != nil }
		let nodeProperties = MockLowering.nodeProperties(of: root.rootLevelNodes)
		let unavailableProperties = MockLowering.rootUnavailableProperties(of: instantiable, signature: signature, nodeProperties: nodeProperties, receivesPassedNil: root.worldRoot.receivesPassedNil)
			.union(signature.propertiesWithoutOverride(amongUnavailable: root.rootLevelNodes))
		// A public mock's plan, from the names its level binds its children under, as the walk of a tree plans it
		// (`lowerMockRootWithTree(of:context:worldRoot:)`), and the names its records read of it. Its root is named from its
		// world built whole (`UnbuiltMockRoot.leavingTreeUnbuilt`), so no clean world lays it out.
		let publicMockRoot: (plan: PublicMockPlan, context: PublicMockContext, names: PublicMockRootNames)? = if let publicMockContext = context.publicMockContext {
			publicMockRoot(of: instantiable, root: root, publicMockContext: publicMockContext, context: context)
		} else {
			nil
		}
		// A root of a clean world whose type has a home it may call, and whose `mock()` binds from its signature exactly what
		// the home captures, is one call of that home (`MockHomes.oneCall(of:signature:overridesBoundBeforeNodes:rootNodeProperties:)`): the
		// home's body is the type's row's, built from the same declarations as the root's body, so the call builds what that
		// body would, in the same order, from the same overrides' members and the same values. A home whose row's function
		// takes more than its configuration and what it captures is no such call: its row was laid out where a type above
		// passes it those values, which the root binds itself, so the call would hand the home nothing for them.
		let builders = (signature.filledCallBuilderDeclarations + signature.placeOnlyBuilderDeclarations).sorted { $0.label < $1.label }
		// What the call reads of the world: a root with no names reads `ownHomeCallWorld`, with no top graph; a named root
		// reads its clean world.
		let levelNames = MockLowering.rootLevelDeclarations(of: instantiable, signature: signature, rootLevelNodes: root.rootLevelNodes).names
		let rootBindings = { (levelNames: MockLowering.RootLevelNames) in
			MockLowering.rootBindings(of: levelNames, instantiable: instantiable, signature: signature, nodeProperties: nodeProperties, bodyIndent: bodyIndent)
		}
		guard let laidOut = try MockLowering.typeBodyStatements(of: instantiable, from: context.typeBodies, bindings: rootBindings(levelNames), publicMock: publicMockRoot?.names, builders: publicMockRoot?.plan.filledCallBuildersByFamily ?? signature.inlinePlaceBuildersByFamily) else { fatalError("REHEARSAL: root unknown to the bodies") }
		return loweredUnbuiltMockRoot(of: instantiable, root: root, signature: signature, layout: laidOut.statements, publicMockRoot: publicMockRoot, overridesBoundBeforeNodes: overridesBoundBeforeNodes, unavailableDependencyOverrides: unavailableDependencyOverrides, unavailableProperties: unavailableProperties, builders: builders, bodyIndent: bodyIndent, fulfillersOfWorldBuiltWhole: laidOut.fulfillers, context: context)
	}

	/// The lowering of `root`, a root of `instantiable` its records laid out as `layout`: `mock()`'s bindings before its
	/// nodes, then a public mock's tiers or an internal mock's body. Kept out of `lowerUnbuiltMockRoot`'s frame
	/// (`@inline(never)`), which its ceiling in `Scripts/async-frame-ceilings.txt` holds: it runs after the layout returns,
	/// so its frame is never on the stack beneath the layout's.
	@inline(never)
	private static func loweredUnbuiltMockRoot(of instantiable: Instantiable, root: UnbuiltMockRoot, signature: MockLowering.RootSignature, layout: MockLowering.RootStatements, publicMockRoot: (plan: PublicMockPlan, context: PublicMockContext, names: PublicMockRootNames)?, overridesBoundBeforeNodes: [OnlyIfAvailableOverride], unavailableDependencyOverrides: [OnlyIfAvailableOverride], unavailableProperties: Set<Property>, builders: [(label: String, declaration: String)], bodyIndent: String, fulfillersOfWorldBuiltWhole: Set<FulfillerImports.Fulfiller>?, context: MockContext) -> MockLowering.Result {
		// `mock()` first binds each builder it takes apart from its label, in label order, then binds the mocked
		// type's own receive of one again under its label, as the walk does. Each adapter of a builder to a call that passes it
		// up in a form that takes a value is bound after the builders, which it calls. Each `@Sendable`
		// autoclosure parameter is then read into its local, and the value of each the mocked type instantiates bound from it,
		// as the walk binds them before the overrides. A public mock takes each override as a `T? = nil` parameter of `mock()`
		// under its name, which declares it, as the walk reads it
		// (`MockLowering.rootBindings(of:instantiable:signature:nodeProperties:bodyIndent:)`): only an internal mock binds it,
		// but for one a forwarded value stands in for, which a public mock binds again under the parameter's own name.
		// A builder only for the places its calls fill, or for places inside their fills, is bound apart so too, as the walk
		// binds it before the root's nodes.
		let passedUpBuilderLabels = Set(signature.passedUpBuilders.map(\.label))
		let builderNamesApart = signature.passedUpBuilders.map { (label: $0.label, internalName: $0.internalName) }
			+ signature.seamMockBuilders.filter { !passedUpBuilderLabels.contains($0.label) }.map { (label: $0.label, internalName: $0.internalName) }
		var bindingLines = builderNamesApart
			.filter { $0.internalName != $0.label }
			.enumerated()
			.sorted { ($0.element.label, $0.offset) < ($1.element.label, $1.offset) }
			.map { "\(bodyIndent)let \($0.element.internalName) = \($0.element.label)" }
		bindingLines += MockLowering.passedUpBuilderAdapterLines(of: signature, bodyIndent: bodyIndent)
		bindingLines += MockLowering.passedUpBuilderReceivesBoundAgain(of: instantiable, signature: signature, bodyIndent: bodyIndent).map(\.line)
		bindingLines += MockLowering.rootAutoclosureBindings(of: instantiable, signature: signature).map { "\(bodyIndent)\($0.line)" }
		let overridesSource = publicMockRoot == nil ? "\(ReservedName.mockOverridesParameterName)." : ""
		bindingLines += root.inputs.overridesRead(among: overridesBoundBeforeNodes).filter { publicMockRoot == nil || $0.forwardedParameterName != nil }.map { override in
			"\(bodyIndent)let \(override.name): \(override.typeDescription.asSource) = \(overridesSource)\(override.name)\(override.forwardedParameterName.map { " ?? \($0)" } ?? "")"
		}
		bindingLines += unavailableDependencyOverrides.map { override in
			"\(bodyIndent)let \(signature.unavailableDependencyOverrideNames[override.receivedProperty] ?? override.name): \(override.typeDescription.asSource) = \(ReservedName.mockOverridesParameterName).\(override.name)"
		}
		bindingLines += signature.lazilyInstantiatedBindingLines(indent: bodyIndent)
		bindingLines += layout.bindings.receiverBindingLines
		var homeClaims = layout.homeClaims
		homeClaims?.prefix = MockHomeClaims.itemCount(of: bindingLines)
		if !layout.statements.isEmpty {
			bindingLines.append(layout.statements)
		}
		// The mocked type is passed the instance of each lazy wrapper at the root's level it reads by value, and of each wrapper
		// a public mock takes in place of what it receives by value, as the walk passes the instances its root's generators
		// declare (`rootInstancesReadByValue(of:among:)`).
		let instancesReadByValue = MockLowering.rootInstancesReadByValue(of: instantiable, among: Set(root.rootLevelNodes.compactMap { node -> Property? in
			switch node {
			case let .property(property, _): property.asLazilyInstantiatedInstanceProperty
			case let .alias(property): property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding
			case .other: nil
			}
		}).union(signature.instancesReadThroughWrapperParameters))
		if let publicMockRoot {
			// A public mock's tiers, overrides and guard, as the walk of a tree writes them (`MockLowering+PublicMocks.swift`).
			let lowered = publicMock(of: instantiable, plan: publicMockRoot.plan, publicMockContext: publicMockRoot.context, signature: signature, surface: layout.surface, bindingLines: bindingLines, rootRenames: layout.bindings.renames, unavailableProperties: unavailableProperties, instancesReadByValue: instancesReadByValue, context: context)
			return MockLowering.Result(code: lowered.code, configurations: lowered.configurations, calledHomeRows: layout.calledHomeRows, homeClaims: homeClaims, moduleEnteredPlacesUse: layout.moduleEnteredPlacesUse, fulfillersOfWorldBuiltWhole: fulfillersOfWorldBuiltWhole)
		}
		return MockLowering.Result(
				code: mockWithTree(of: instantiable, signature: signature, surface: layout.surface, bindingLines: bindingLines, builders: builders, rootRenames: layout.bindings.renames, unavailableProperties: unavailableProperties, instancesReadByValue: instancesReadByValue, context: context, returnsFromBindingLines: layout.callsOwnHome),
				configurations: layout.surface.configurations,
				calledHomeRows: layout.calledHomeRows,
				homeClaims: homeClaims,
				moduleEnteredPlacesUse: layout.moduleEnteredPlacesUse,
				fulfillersOfWorldBuiltWhole: fulfillersOfWorldBuiltWhole,
				laidOutStatements: layout.statements,
			)
	}

	/// The nodes of the level of `root` that the public mock of `instantiable` takes parameters for
	/// (`publicMockPromotedProperties(of:amongRootLevelProperties:)`), in generation order, each with the name its level
	/// binds it under.
	static func publicMockPromotedNodes(of instantiable: Instantiable, root: UnbuiltMockRoot) -> [(property: Property, name: String)] {
		let builtProperties: [Property?] = root.rootLevelNodes.map { node in
			guard case let .property(property, isUnavailableDependency: false) = node else { return nil }
			return property
		}
		let promotedProperties = Set(publicMockPromotedProperties(of: instantiable, amongRootLevelProperties: builtProperties.compactMap(\.self)))
		let bindingNames = MockLowering.levelBindingNames(of: root.rootLevelNodes, besideParametersKeepingTheirLabels: MockLowering.RootLevelNamesTaken(of: root.signature).parametersKeepingTheirLabels)
		return zip(builtProperties, bindingNames).compactMap { property, bindingName in
			guard let property, let bindingName, promotedProperties.contains(property) else { return nil }
			return (property: property, name: bindingName)
		}
	}

	/// The plan of the public mock of `instantiable`, a root left unbuilt as `root`, and the names its records read of it
	/// (`PublicMockRootNames`), or `nil` for a root that is no public mock. Its world holds no call but one that fills every
	/// builder it takes (`MockTreeNamesFromWorld`), whose families the plan takes optional builders of, named as a tree's
	/// plan names them (`publicMockFilledFamilies(ofWorldNames:)`); it takes the builders its facts shape for its own hole sites,
	/// which its inputs hold (`UnbuiltMockRoot.takingBuilders(_:of:flatParameterMockDefaults:)`); its children are its
	/// level's nodes, bound under the names its level binds them by, as the walk binds a tree's children.
	private static func publicMockRoot(of instantiable: Instantiable, root: UnbuiltMockRoot, publicMockContext: PublicMockContext, context: MockContext) -> (plan: PublicMockPlan, context: PublicMockContext, names: PublicMockRootNames)? {
		guard instantiable.generateMock == .public else { return nil }
		let signature = root.signature
		let promotedNodes = publicMockPromotedNodes(of: instantiable, root: root)
		var plan = publicMockPlan(
			of: instantiable,
			signature: signature,
			promotedNodes: promotedNodes,
			builders: root.inputs.mockBuilders,
			receiverModulesByLabel: root.receiverModulesByLabel ?? { fatalError("REHEARSAL: public mock without receiver modules") }(),
			filledFamilies: publicMockFilledFamilies(ofWorldNames: root.treeNames.names),
			hasOverrides: root.rootLevelNodes.contains { node in
				if case .property(_, isUnavailableDependency: false) = node {
					true
				} else {
					false
				}
			},
			context: context,
			publicMockContext: publicMockContext,
		)
		plan.noTierParameters = ScopeGenerator.noTierParameters(
			ofCalls: root.omittingPublicMockCalls,
			leftOut: ScopeGenerator.receivedOnlyByPublicMockCallsLeftOut(
				receivedOnlyByPublicMockCalls: root.inputs.receivedOnlyByPublicMockCalls,
				passedByPublicMockCalls: root.inputs.passedByPublicMockCalls,
				labelsReadInsideSendableFunctions: root.inputs.passedByPublicMockCallLabelsReadInsideSendableFunctions,
			),
		)
		return (
			plan,
			publicMockContext,
			PublicMockRootNames(configurationTypeNameByType: publicMockContext.configurationTypeNameByType, promotedProperties: Set(promotedNodes.map(\.property)), promotedParameterNames: plan.promotedParameterNames, instancesReadThroughWrapperParameters: signature.instancesReadThroughWrapperParameters),
		)
	}
}


