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

extension ScopeGenerator {
	/// Whether `world`, a mock root's, reads a configuration of the `Sendable` form beneath an actor's argument, which keeps
	/// the walk's statements (`nodeRecordsMockStatements(of:world:levelNames:bindsOnlyNodesBesideNames:sitesOfBindingsBeforeNodes:rootBindings:sendableConfigurationTypeNames:outerDeclarations:handWrittenMockDefaultParameters:reportsRefusal:cleanWorld:prelaidRows:ownHome:declaresEnteredPlacesInModule:mockRootHoles:)`):
	/// a public mock's records read each field into a local as the walk does. Where `cleanWorld` is given, the scan is the
	/// pre-pass's.
	private static func readsSendableFieldBeneathActor(_ world: TypeFactsGraph, cleanWorld: MockWorldsSharing.CleanWorld?, sendableConfigurationTypeNames: Set<String>) -> Bool {
		world.mockRootNames.publicMock == nil && (cleanWorld?.readsSendableFieldBeneathActor ?? TypeFactsActorFold.readsSendableFieldBeneathActor(inWorldBuiltWhole: world, sendableConfigurationTypeNames: sendableConfigurationTypeNames))
	}

	/// The statements that build the nodes of `instantiable`'s mock, laid out from the node records of its world, the
	/// root `worldRoot` builds, or `nil` where the mock's walk writes them: node records refuse the world, as they refuse
	/// every mock root's where no test turns `NodeRecordsObservation.laysOutMockRoots` on (the mock root's facts are
	/// owed there), the mock binds a value that is no node of it (`bindsOnlyNodesBesideNames` is false, or a name the
	/// mocked type is passed is none a binding gives, by `rootBindings` of the names the world's level binds), or the engine cannot lay the
	/// records out. A node whose configuration's type is among `sendableConfigurationTypeNames` calls each field that is
	/// no function, which that form stores as a closure. Each node reads its override from the overrides its body's function was
	/// handed (`NodeRecords.mockConfigurationField(named:)`), which the root's body reads of `mock()`'s own parameter. The
	/// root is reported to the test that observes node records (`NodeRecordsObservation.observer`), which alone hands a
	/// mock root its world. The world answers its records `rootNames`, the names the root's level binds its nodes apart
	/// under.
	/// A node's receive only if available reads `outerDeclarations`, the parameters of `mock()` and the overrides it binds
	/// before its nodes, with the mocked type's own receives `rootBindings` binds again between them, where no node nearer
	/// it declares the label, as the walk passes them. What `rootBindings` gives is returned with the statements: the
	/// mocked type's construction reads its names.
	///
	/// The function awaits nothing and is kept out of the frame of the mock's walk, which every root's lowering holds.
	/// Anything the records throw refuses the world (`NodeRecords.refusingWhatRecordsThrow(_:)`), whose walk reports it.
	@inline(never)
	static func nodeRecordsMockStatements(of instantiable: Instantiable, worldRoot: ConstructionScope, worldBuiltWhole: TypeFactsGraph?, mockRootHoles: SeamHoles?, bindsOnlyNodesBesideNames: Bool, sitesOfBindingsBeforeNodes: () -> [NodeRecordRefusalSite], rootBindings: (MockLowering.RootLevelNames) -> MockLowering.RootBindings, sendableConfigurationTypeNames: Set<String>, rootNames: MockRootNames, outerDeclarations: (beforeReceivesBoundAgain: [Property], afterReceivesBoundAgain: [Property]), levelNamesTaken: MockLowering.RootLevelNamesTaken, renamesAbove: [String: [TypeDescription: String]], handWrittenMockDefaultParameters: [TypeDescription: [ScopeGenerator.DefaultParameter]], publicMockCallParts: MockWorldsCallParts, declaresEnteredPlacesInModule: Bool) -> (statements: String, surface: MockLowering.RootSurface, bindings: MockLowering.RootBindings, calledHomeRows: [Int32], homeClaims: MockHomeClaims?, callsOwnHome: Bool, moduleEnteredPlacesUse: MockEnteredPlacesUse?)? {
		// The world the pre-pass named the root from, where it built it whole, holds what one built now would: a world's
		// build reads no names.
		var world: TypeFactsGraph
		if let worldBuiltWhole {
			world = worldBuiltWhole
			world.mockRootNames = rootNames
		} else {
			world = TypeFactsGraph(root: worldRoot, forMockGeneration: true, mockRootNames: rootNames)
			GenerationWork.record(world.declarationCount, by: .buildingMockRootWorld)
		}
		world.publicMockCallParts = publicMockCallParts
		// The names the root binds apart are the world's: what `mock()`'s signature names apart, with each node of the root's
		// level the level names apart, which the world's edges from the root say.
		let levelNames = NodeRecords.mockRootLevelNames(in: world, besideNamesTaken: levelNamesTaken, renamesAbove: renamesAbove)
		world.mockRootNames.namesApart = levelNames.namesApart
		LevelFunctionRecordsObservation.observe(root: instantiable.concreteInstantiable.asSource, world: world, mockRootHoles: mockRootHoles)
		return nodeRecordsMockStatements(of: instantiable, world: world, levelNames: levelNames, bindsOnlyNodesBesideNames: bindsOnlyNodesBesideNames, sitesOfBindingsBeforeNodes: sitesOfBindingsBeforeNodes, rootBindings: rootBindings, sendableConfigurationTypeNames: sendableConfigurationTypeNames, outerDeclarations: outerDeclarations, handWrittenMockDefaultParameters: handWrittenMockDefaultParameters, reportsRefusal: true, cleanWorld: nil, declaresEnteredPlacesInModule: declaresEnteredPlacesInModule, mockRootHoles: mockRootHoles)
	}

	/// The same, laid out from `world`, the mock root's world, whose `mockRootNames` are complete, and `levelNames`, the
	/// names the root's level binds, from which its names apart came: a root left unbuilt names both before it is lowered
	/// (`UnbuiltMockRoot.completeNames(of:cycleEdges:sendableConfigurationTypeNames:)`). A refusal is reported only where `reportsRefusal` holds: such a
	/// root's tree is built after a refusal, and its walk asks the records again (`lowerUnbuiltMockRoot(_:of:names:context:cleanWorld:prelaidRows:)`).
	///
	/// Where `cleanWorld` is given, the pre-pass decided the root's world clean (`MockWorldsSharing.cleanWorld(ofMockedType:)`):
	/// the records are those of its top graph with its rows (`NodeRecords.init(cleanWorld:frontierCalls:rows:rowOfVariant:expandedRows:outerDeclarations:)`),
	/// `world` is then that top graph with the root's names, no world is built whole, and nothing is reported, since a
	/// refusal there builds the world whole after, whose lowering reports; the actor scan is the pre-pass's
	/// (`CleanWorld.readsSendableFieldBeneathActor`).
	@inline(never)
	static func nodeRecordsMockStatements(of instantiable: Instantiable, world: TypeFactsGraph, levelNames: MockLowering.RootLevelNames, bindsOnlyNodesBesideNames: Bool, sitesOfBindingsBeforeNodes: () -> [NodeRecordRefusalSite], rootBindings: (MockLowering.RootLevelNames) -> MockLowering.RootBindings, sendableConfigurationTypeNames: Set<String>, outerDeclarations declarationsAroundReceivesBoundAgain: (beforeReceivesBoundAgain: [Property], afterReceivesBoundAgain: [Property]), handWrittenMockDefaultParameters: [TypeDescription: [ScopeGenerator.DefaultParameter]], reportsRefusal: Bool, cleanWorld: MockWorldsSharing.CleanWorld?, prelaidRows: PrelaidRows? = nil, ownHome: MockHomes.OneCall? = nil, declaresEnteredPlacesInModule: Bool = false, mockRootHoles: SeamHoles? = nil) -> (statements: String, surface: MockLowering.RootSurface, bindings: MockLowering.RootBindings, calledHomeRows: [Int32], homeClaims: MockHomeClaims?, callsOwnHome: Bool, moduleEnteredPlacesUse: MockEnteredPlacesUse?)? {
		var world = world
		world.mockRootNames.sendableConfigurationTypeNames = sendableConfigurationTypeNames
		// What the root binds beside its nodes and passes the mocked type follows from those names, and its receives bound
		// again are declarations the nodes' reads resolve to.
		let bindings = rootBindings(levelNames)
		let bindsOnlyNodes = MockLowering.bindsOnlyNodes(besideNames: bindsOnlyNodesBesideNames, bindings: bindings)
		// A clean world's records are declared inside what its top graph's level gives, never what its world built whole does.
		let outerDeclarations = cleanWorld?.outerDeclarations ?? MockLowering.outerDeclarations(around: bindings.receivesBoundAgain, declarationsAroundReceivesBoundAgain)
		world.mockRootNames.outerDeclarations = outerDeclarations
		// Every refusal is listed only where the report is made: a clean world, whose refusal is not reported, is no world to
		// list a whole world's refusals in.
		func report(refusal: NodeRecordRefusal?, everyRefusal: () -> [NodeRecordRefusal], isLaidOut: Bool, recordCount: Int) {
			guard cleanWorld == nil, let observer = NodeRecordsObservation.observer, isLaidOut || reportsRefusal else { return }
			var report = NodeRecordsReport(
				root: instantiable.concreteInstantiable.asSource,
				refusal: refusal?.rawValue,
				everyRefusal: everyRefusal().map(\.rawValue),
				isLaidOutFromNodeRecords: isLaidOut,
				differences: [],
				recordCount: recordCount,
				treePlaceCount: 0,
				treeForcers: [],
			)
			report.isMockRoot = true
			observer(report)
		}
		// A root whose own type's home builds what its body would, and which binds nothing before its nodes but what its
		// signature binds, is one call of that home, handed each value the home captures and a configuration of its
		// overrides' members (`MockLowering.ownHomeCallStatements(ownHome:bindings:bindsOnlyNodes:homeWorld:)`).
		if let ownHome, let cleanWorld, let laidOut = MockLowering.ownHomeCallStatements(ownHome: ownHome, bindings: bindings, bindsOnlyNodes: bindsOnlyNodes, homeWorld: cleanWorld.ownHomeCallWorld) {
			return laidOut
		}
		// A public mock's root keeps the walk's body wherever its world holds a form the records do not lay out yet.
		if let refusal = NodeRecords.publicMockRootRefusal(in: world) {
			report(refusal: refusal, everyRefusal: { [refusal] }, isLaidOut: false, recordCount: 0)
			return nil
		}
		let nodeRecords: NodeRecords
		// The world whose records are laid out: the clean world's top graph, read with the root's names, or the world.
		let laidOutWorld = world
		// No kind claims an erased instantiator in a mock root's world, so its first generic argument is the mock's tree's to
		// check.
		switch NodeRecords.refusingWhatRecordsThrow({
			if let cleanWorld {
				try NodeRecords(cleanWorld: laidOutWorld, frontierCalls: cleanWorld.frontierCalls, rows: cleanWorld.rows, rowOfVariant: cleanWorld.rowOfVariant, expandedRows: cleanWorld.expandedRows, outerDeclarations: outerDeclarations)
			} else {
				// A public mock's places are written as a seam's tree writes its sites, from the builders its tree is built
				// with (`seamHolePlace(of:in:seamHoles:rootLazilyInstantiatedInstanceProperties:)`).
				try NodeRecords(world: world, seamHoles: mockRootHoles, outerDeclarations: outerDeclarations, declaredTypeNames: nil)
			}
		}) {
		case let .success(made):
			nodeRecords = made
			if cleanWorld == nil {
				MockWorldsRowsObservation.recordsWorldBuiltWhole?(instantiable.concreteInstantiable, MockWorldBuiltWhole(mockedType: instantiable.concreteInstantiable.asSource, world: world, records: made, outerDeclarations: outerDeclarations))
			}
		case let .failure(refusal):
			report(refusal: refusal, everyRefusal: { refusal == .recordsThrew ? [.recordsThrew] : NodeRecords.refusals(in: world, outerDeclarations: outerDeclarations, declaredTypeNames: nil) }, isLaidOut: false, recordCount: 0)
			return nil
		}
		// A read of a value the mock binds beside its nodes would resolve to no declaration of the records' body.
		guard bindsOnlyNodes else {
			if cleanWorld == nil, reportsRefusal {
				// Every site the root meets: what `mock()` binds before its nodes, a name apart no record binds, and the
				// `Sendable` configuration beneath an actor's argument the next guard would refuse.
				NodeRecordRefusalSiteObservation.observe(root: instantiable.concreteInstantiable.asSource, sites: {
					let terms: [(holds: Bool, site: NodeRecordRefusalSite)] = [
						(!bindings.namesAreBindings, .rootNameApartNoRecordBinds),
						(readsSendableFieldBeneathActor(world, cleanWorld: cleanWorld, sendableConfigurationTypeNames: sendableConfigurationTypeNames), .sendableConfigurationBeneathActorArgument),
					]
					return sitesOfBindingsBeforeNodes() + terms.compactMap { $0.holds ? $0.site : nil }
				}())
			}
			report(refusal: .mockRootBindsOtherThanNodes, everyRefusal: { [.mockRootBindsOtherThanNodes] }, isLaidOut: false, recordCount: 0)
			return nil
		}
		// Beneath an actor's argument, the walk reads a configuration of the `Sendable` form whole into a local before the
		// function that builds its node (`MockLowering.Walk.isInsideActorArgument`), where the records read the overrides
		// the function was handed. The values are the same, but the text is not, so such a root keeps the walk's statements.
		// A public mock's records read each field into a local as the walk does (`NodeRecords+PublicMockActor.swift`).
		guard !readsSendableFieldBeneathActor(world, cleanWorld: cleanWorld, sendableConfigurationTypeNames: sendableConfigurationTypeNames) else {
			if cleanWorld == nil, reportsRefusal {
				NodeRecordRefusalSiteObservation.observe(root: instantiable.concreteInstantiable.asSource, sites: [.sendableConfigurationBeneathActorArgument])
			}
			report(refusal: .mockDefaultValuedParameter, everyRefusal: { [.mockDefaultValuedParameter] }, isLaidOut: false, recordCount: 0)
			return nil
		}
		// Where the world's cycles enter places, `mock()` declares what holds them and binds a value with none entered
		// before its nodes, which its body and every function that takes no places hand a function that takes them
		// (`NodeRecords+MockCycle.swift`).
		// Where an actor is sent a value a function handed the places builds, the places take their `Sendable` form, so that
		// the value is built of nothing that cannot be sent. That form holds only configurations of the `Sendable` form,
		// which every type built beneath an actor takes: a function handed the places whose type is built beneath none, as
		// one on another cycle of the mock's is, keeps the walk's statements.
		let placesThatMustBeSendable = nodeRecords.mockConfigurationTypeNamesHandedWithPlacesThatMustBeSendable
		let refusalOfPlaces = placesThatMustBeSendable?.refusal(whereConfigurationsOfSendableFormAre: sendableConfigurationTypeNames)
		guard refusalOfPlaces == nil else {
			report(refusal: refusalOfPlaces, everyRefusal: { [refusalOfPlaces].compactMap(\.self) }, isLaidOut: false, recordCount: 0)
			return nil
		}
		// Where the module declares the plain form of the places' types once for every root (`declaresEnteredPlacesInModule`),
		// `mock()` binds only the plain form's value with none entered; the `Sendable` form, named apart from the plain one,
		// stays `mock()`'s own.
		let placesForms = placesThatMustBeSendable?.placesDeclarationForms ?? [.plain]
		let moduleEnteredPlacesUse = declaresEnteredPlacesInModule && placesForms.contains(.plain) ? nodeRecords.mockEnteredPlacesUse : nil
		let enteredPlacesDeclarations: [String] = nodeRecords.mockEnteredPlacesUse.map { use in
			placesForms.flatMap { form -> [String] in
				let declaration = MockEnteredSlot.mockEnteredPlacesDeclaration(form: form, entersNearest: use.entersNearest, passes: use.passes, leavesOut: use.leavesOut, slotCount: use.slotCount)
				return form == .plain && moduleEnteredPlacesUse != nil ? Array(declaration.suffix(1)) : declaration
			}
		} ?? []
		let enteredPlaces: [GeneratedCode] = (enteredPlacesDeclarations + nodeRecords.mockLoopSendableStructDeclarations)
			.map { .text("\(TypeKeyBody.rootStatementIndentation)\($0)") }
		// What the records say the mock declares of its nodes: its overrides' fields and its configurations.
		let surface = if let cleanWorld {
			nodeRecords.mockRootSurface(inCleanWorld: laidOutWorld, cleanWorld, handWrittenMockDefaultParameters: handWrittenMockDefaultParameters)
		} else {
			nodeRecords.mockRootSurface(in: world, handWrittenMockDefaultParameters: handWrittenMockDefaultParameters)
		}
		// A clean world reads each row the module's pass laid out (`TypeKeyBody.modulePassOfRows(_:)`), and lays its
		// records out whole where that read refuses.
		let layout = surface.flatMap { surface in
			// A world with variants of a cycle reads no prelaid rows, which lay out no variant.
			((nodeRecords.cycleVariants.isEmpty ? prelaidRows : nil).flatMap { prelaid in TypeKeyBody.spelledStatementsReadingPrelaidRows(ofRootBody: nodeRecords.rootBody, leadingStatements: enteredPlaces, outerDeclarations: outerDeclarations, prelaid: prelaid, mockAttributes: instantiable.mockAttributes) }
				?? TypeKeyBody.statements(ofRootBody: nodeRecords.rootBody, outerDeclarations: outerDeclarations, namesInScope: Set(outerDeclarations.map(\.label)), rootPassedArgumentNames: [ReservedName.mockOverridesParameterName], laysOutEveryLoop: true, hidesDeclarationsAboveLaterOnes: true, variants: nodeRecords.cycleVariants).map { (text: GeneratedCode.lines(enteredPlaces + $0).spelled(), calledHomeRows: [], homeClaims: nil) })
				.map { (statements: $0.text, surface: surface, bindings: bindings, calledHomeRows: $0.calledHomeRows, homeClaims: $0.homeClaims, callsOwnHome: false, moduleEnteredPlacesUse: moduleEnteredPlacesUse) }
		}
		report(refusal: layout == nil ? .notLaidOut : nil, everyRefusal: { [] }, isLaidOut: layout != nil, recordCount: nodeRecords.recordCount)
		// A root whose own type's home also captures values its level binds as nodes keeps the statements that bind them,
		// where they are its body's first, and calls the home after them; its overrides stay the laid out root's, which hold
		// the members those statements read beside the home's.
		// Its root has a clean world: `ownHome` is found only where the world the home is called in is, which for a named root
		// is its clean world's (`MockLowering+UnbuiltTree`'s `homeWorld`). A root whose layout, receives bound again or home
		// surface keep it from the call is laid out as any other root.
		guard let ownHome, !ownHome.promotedCaptures.isEmpty, let layout, bindings.receiverBindingLines.isEmpty, let homeSurface = cleanWorld?.configurations.ownHomeSurface(ofRow: ownHome.home.row) else { return layout }
		let homeCall = MockHomes.ownHomeCall(of: ownHome, after: layout.statements, fields: homeSurface.overridesFields, indent: TypeKeyBody.rootStatementIndentation)
		MockOneCallObservation.observed(callsOwnHome: homeCall != nil, root: instantiable.concreteInstantiable)
		guard let homeCall else { return layout }
		return (statements: homeCall, surface: layout.surface, bindings: bindings, calledHomeRows: layout.calledHomeRows + [ownHome.home.row], homeClaims: !MockHomeClaimsObservation.recordsClaims ? nil : MockHomeClaims(order: [], calls: [], homes: [:], callsOwnHome: true), callsOwnHome: true, moduleEnteredPlacesUse: nil)
	}
}

extension MockLowering {
	/// What a mock root's records lay out (`ScopeGenerator.nodeRecordsMockStatements`): its statements, its surface, what it
	/// binds beside its nodes, the rows of the homes it calls, its home claims, whether it calls its own type's home, and its
	/// use of the module's entered places.
	typealias RootStatements = (statements: String, surface: RootSurface, bindings: RootBindings, calledHomeRows: [Int32], homeClaims: MockHomeClaims?, callsOwnHome: Bool, moduleEnteredPlacesUse: MockEnteredPlacesUse?)

	/// The statements of a root that is one call of its own type's home, `ownHome`, or `nil` where it is none: it binds
	/// nothing before its nodes but what its signature binds (`bindings`, `bindsOnlyNodes`), the home captures no node of its
	/// level, no type beneath an actor's argument in its world reads a field of a `Sendable` configuration, and the home's row
	/// has a surface in `homeWorld`'s records. Its overrides and the walk of its configured nodes are the home's row's
	/// (`MockWorldsConfigurationRecords.ownHomeSurface(ofRow:)`), so no records of its world are made and no top graph is
	/// read. The row enters no cycle, since the rows share nothing a cycle reaches, so the root declares no entered places
	/// and hands none.
	static func ownHomeCallStatements(ownHome: MockHomes.OneCall, bindings: RootBindings, bindsOnlyNodes: Bool, homeWorld: MockWorldsSharing.OwnHomeCallWorld) -> RootStatements? {
		guard ownHome.promotedCaptures.isEmpty, bindsOnlyNodes, !homeWorld.readsSendableFieldBeneathActor, bindings.receiverBindingLines.isEmpty, let surface = homeWorld.configurations.ownHomeSurface(ofRow: ownHome.home.row) else { return nil }
		// A test that observes the homes a `mock()` calls is told it calls its own, whose body a review writes out as the
		// `mock()`'s.
		let homeClaims = !MockHomeClaimsObservation.recordsClaims ? nil : MockHomeClaims(order: [], calls: [], homes: [:], callsOwnHome: true)
		return (statements: MockHomes.ownHomeCall(of: ownHome, fields: surface.overridesFields, indent: TypeKeyBody.rootStatementIndentation), surface: surface, bindings: bindings, calledHomeRows: [ownHome.home.row], homeClaims: homeClaims, callsOwnHome: true, moduleEnteredPlacesUse: nil)
	}
}
