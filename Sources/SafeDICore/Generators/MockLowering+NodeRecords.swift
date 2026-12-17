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

extension ScopeGenerator {
	/// The statements that build the nodes of `instantiable`'s mock, laid out from the node records of `world`, the mock
	/// root's world, whose `mockRootNames` are complete, and `levelNames`, the
	/// names the root's level binds, from which its names apart came: a root left unbuilt names both before it is lowered
	/// (`UnbuiltMockRoot.completeNames(of:cycleEdges:sendableConfigurationTypeNames:)`). A refusal is reported to an observer only where
	/// the root is laid out: such a root's tree is built after a refusal, and its walk asks the records again
	/// (`lowerUnbuiltMockRoot(_:of:names:context:cleanWorld:prelaidRows:)`).
	///
	/// Where `cleanWorld` is given, the pre-pass decided the root's world clean (`MockWorldsSharing.cleanWorld(ofMockedType:)`):
	/// the records are those of its top graph with its rows (`NodeRecords.init(cleanWorld:frontierCalls:rows:rowOfVariant:expandedRows:outerDeclarations:)`),
	/// `world` is then that top graph with the root's names, no world is built whole, and nothing is reported, since a
	/// refusal there builds the world whole after, whose lowering reports.
	///
	/// `refused` is handed the refusal where the records refuse the root, which a root built after its records refused
	/// carries (`UnbuiltMockRootLowering.refusal`).
	@inline(never)
	static func nodeRecordsMockStatements(of instantiable: Instantiable, world: TypeFactsGraph, levelNames: MockLowering.RootLevelNames, rootBindings: (MockLowering.RootLevelNames) -> MockLowering.RootBindings, sendableConfigurationTypeNames: Set<String>, outerDeclarations declarationsAroundReceivesBoundAgain: (beforeReceivesBoundAgain: [Property], afterReceivesBoundAgain: [Property]), handWrittenMockDefaultParameters: [TypeDescription: [ScopeGenerator.DefaultParameter]], cleanWorld: MockWorldsSharing.CleanWorld?, prelaidRows: PrelaidRows? = nil, ownHome: MockHomes.OneCall? = nil, declaresEnteredPlacesInModule: Bool = false, mockRootHoles: SeamHoles? = nil, refused: (NodeRecordRefusal) -> Void = { _ in }) throws -> (statements: String, surface: MockLowering.RootSurface, bindings: MockLowering.RootBindings, calledHomeRows: [Int32], homeClaims: MockHomeClaims?, callsOwnHome: Bool, moduleEnteredPlacesUse: MockEnteredPlacesUse?)? {
		// A public mock's loops of types built two ways are written with re-entries, or where they can't be, or the records or
		// their layout refuse the mock so, without.
		guard world.mockRootNames.loopReentries != nil, mockRootHoles != nil, let laidOut = try ZZSeams.$root.withValue("!\(instantiable.concreteInstantiable.asSource)", operation: {
			ZZtext("TRY")
			let laidOut = try laidOutMockStatements(of: instantiable, world: world, levelNames: levelNames, rootBindings: rootBindings, sendableConfigurationTypeNames: sendableConfigurationTypeNames, outerDeclarations: declarationsAroundReceivesBoundAgain, handWrittenMockDefaultParameters: handWrittenMockDefaultParameters, cleanWorld: cleanWorld, prelaidRows: prelaidRows, ownHome: ownHome, declaresEnteredPlacesInModule: declaresEnteredPlacesInModule, mockRootHoles: mockRootHoles, reportsRefusal: false, refused: refused)
			ZZtext("END \(laidOut != nil)")
			return laidOut
		}) else {
			if world.mockRootNames.loopReentries != nil, mockRootHoles != nil, ZZenvironment["ZZ"] != nil {
				FileHandle.standardError.write(Data("ZZ fallback \(instantiable.concreteInstantiable.asSource)\n".utf8))
			}
			if world.mockRootNames.loopReentries != nil, mockRootHoles != nil, let laidOut = try ZZSeams.$isOff.withValue(true, operation: { try laidOutMockStatements(of: instantiable, world: world, levelNames: levelNames, rootBindings: rootBindings, sendableConfigurationTypeNames: sendableConfigurationTypeNames, outerDeclarations: declarationsAroundReceivesBoundAgain, handWrittenMockDefaultParameters: handWrittenMockDefaultParameters, cleanWorld: cleanWorld, prelaidRows: prelaidRows, ownHome: ownHome, declaresEnteredPlacesInModule: declaresEnteredPlacesInModule, mockRootHoles: mockRootHoles, reportsRefusal: false, refused: refused) }) {
				ZZtext("fallback with re-entries")
				return laidOut
			}
			var worldWithoutReentries = world
			worldWithoutReentries.mockRootNames.loopReentries = nil
			return try laidOutMockStatements(of: instantiable, world: worldWithoutReentries, levelNames: levelNames, rootBindings: rootBindings, sendableConfigurationTypeNames: sendableConfigurationTypeNames, outerDeclarations: declarationsAroundReceivesBoundAgain, handWrittenMockDefaultParameters: handWrittenMockDefaultParameters, cleanWorld: cleanWorld, prelaidRows: prelaidRows, ownHome: ownHome, declaresEnteredPlacesInModule: declaresEnteredPlacesInModule, mockRootHoles: mockRootHoles, reportsRefusal: true, refused: refused)
		}
		return laidOut
	}

	/// `nodeRecordsMockStatements` by the names `world` has, reporting why the records refuse the root only where
	/// `reportsRefusal`.
	private static func laidOutMockStatements(of instantiable: Instantiable, world: TypeFactsGraph, levelNames: MockLowering.RootLevelNames, rootBindings: (MockLowering.RootLevelNames) -> MockLowering.RootBindings, sendableConfigurationTypeNames: Set<String>, outerDeclarations declarationsAroundReceivesBoundAgain: (beforeReceivesBoundAgain: [Property], afterReceivesBoundAgain: [Property]), handWrittenMockDefaultParameters: [TypeDescription: [ScopeGenerator.DefaultParameter]], cleanWorld: MockWorldsSharing.CleanWorld?, prelaidRows: PrelaidRows?, ownHome: MockHomes.OneCall?, declaresEnteredPlacesInModule: Bool, mockRootHoles: SeamHoles?, reportsRefusal: Bool, refused: (NodeRecordRefusal) -> Void) throws -> (statements: String, surface: MockLowering.RootSurface, bindings: MockLowering.RootBindings, calledHomeRows: [Int32], homeClaims: MockHomeClaims?, callsOwnHome: Bool, moduleEnteredPlacesUse: MockEnteredPlacesUse?)? {
		var world = world
		world.mockRootNames.sendableConfigurationTypeNames = sendableConfigurationTypeNames
		// What the root binds beside its nodes and passes the mocked type follows from those names, and its receives bound
		// again are declarations the nodes' reads resolve to.
		var bindings = rootBindings(levelNames)
		// A child of the root's level named apart that another parent builds too is bound under its label where the root's
		// scope leaves the label free (`NodeRecords.rootPlaceBindsLabelBesideNameApart(_:in:)`), so the mocked type is passed
		// it under its label.
		let boundUnderLabel = world.edges(from: world.rootDeclaration).filter { NodeRecords.rootPlaceBindsLabelBesideNameApart($0, in: world) }.compactMap(world.property(of:))
		if !boundUnderLabel.isEmpty {
			var renames = bindings.renames
			for property in boundUnderLabel {
				renames[property.label]?[property.typeDescription] = nil
			}
			bindings = MockLowering.RootBindings(renames: renames, receiverBindingLines: bindings.receiverBindingLines, receivesBoundAgain: bindings.receivesBoundAgain)
		}
		// A clean world's records are declared inside what its top graph's level gives, never what its world built whole does.
		let outerDeclarations = cleanWorld?.outerDeclarations ?? MockLowering.outerDeclarations(around: bindings.receivesBoundAgain, declarationsAroundReceivesBoundAgain)
		world.mockRootNames.outerDeclarations = outerDeclarations
		// Every refusal is listed only where the report is made: a clean world, whose refusal is not reported, is no world to
		// list a whole world's refusals in.
		func report(refusal: NodeRecordRefusal?, everyRefusal: () -> [NodeRecordRefusal], isLaidOut: Bool, recordCount: Int) {
			if let refusal, ZZenvironment["ZZ"] != nil {
				FileHandle.standardError.write(Data("ZZ refusal \(instantiable.concreteInstantiable.asSource) \(refusal.rawValue) reentries=\(world.mockRootNames.loopReentries != nil)\n".utf8))
			}
			guard refusal == nil || reportsRefusal else { return }
			if let refusal {
				refused(refusal)
			}
			guard cleanWorld == nil, let observer = NodeRecordsObservation.observer, isLaidOut else { return }
			var report = NodeRecordsReport(
				root: instantiable.concreteInstantiable.asSource,
				refusal: refusal?.rawValue,
				everyRefusal: everyRefusal().map(\.rawValue),
				isLaidOutFromNodeRecords: isLaidOut,
				differences: [],
				recordCount: recordCount,
				treeForcers: [],
			)
			report.isMockRoot = true
			observer(report)
		}
		// A root whose own type's home builds what its body would, and which binds nothing before its nodes but what its
		// signature binds, is one call of that home, handed each value the home captures and a configuration of its
		// overrides' members (`MockLowering.ownHomeCallStatements(ownHome:bindings:homeWorld:)`).
		if let ownHome, let cleanWorld, let laidOut = MockLowering.ownHomeCallStatements(ownHome: ownHome, bindings: bindings, homeWorld: cleanWorld.ownHomeCallWorld) {
			return laidOut
		}
		let nodeRecords: NodeRecords
		// The world whose records are laid out: the clean world's top graph, read with the root's names, or the world.
		let laidOutWorld = world
		// No kind claims an erased instantiator in a mock root's world, so its first generic argument is the mock's tree's to
		// check.
		switch try NodeRecords.refusingWhatRecordsThrow({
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
			report(refusal: refusal, everyRefusal: { [refusal] }, isLaidOut: false, recordCount: 0)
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
		// A public mock's configurations are its module-level ones (`publicConfigurationDeclarations`), which, as an internal
		// mock's, are `Sendable` where `@Sendable`-typed: every member of one is a `@Sendable` closure, a configuration of a
		// type nested in it, which the module's names are closed over, or a call of another module's public mock held as a
		// `@Sendable` closure.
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
				let declaration = MockEnteredSlot.mockEnteredPlacesDeclaration(form: form, entersNearest: use.entersNearest, passes: use.passes, leavesOut: use.leavesOut, readsFieldBeforeNearest: use.readsFieldBeforeNearest, sharesWalkKeys: use.sharesWalkKeys, slotCount: use.slotCount)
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
				?? TypeKeyBody.statements(ofRootBody: nodeRecords.rootBody, outerDeclarations: outerDeclarations, namesInScope: Set(outerDeclarations.map(\.label)), rootPassedArgumentNames: [ReservedName.mockOverridesParameterName], laysOutEveryLoop: true, hidesDeclarationsAboveLaterOnes: true, nestsLoopMembersWhereReadsResolveOtherwise: true, variants: nodeRecords.cycleVariants).map { (text: GeneratedCode.lines(enteredPlaces + $0).spelled(), calledHomeRows: [], homeClaims: nil) })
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
	/// nothing before its nodes but what its signature binds (`bindings`), the home captures no node of its
	/// level, no type beneath an actor's argument in its world reads a field of a `Sendable` configuration, and the home's row
	/// has a surface in `homeWorld`'s records. Its overrides and the walk of its configured nodes are the home's row's
	/// (`MockWorldsConfigurationRecords.ownHomeSurface(ofRow:)`), so no records of its world are made and no top graph is
	/// read. The row enters no cycle, since the rows share nothing a cycle reaches, so the root declares no entered places
	/// and hands none.
	static func ownHomeCallStatements(ownHome: MockHomes.OneCall, bindings: RootBindings, homeWorld: MockWorldsSharing.OwnHomeCallWorld) -> RootStatements? {
		guard ownHome.promotedCaptures.isEmpty, !homeWorld.readsSendableFieldBeneathActor, bindings.receiverBindingLines.isEmpty, let surface = homeWorld.configurations.ownHomeSurface(ofRow: ownHome.home.row) else { return nil }
		// A test that observes the homes a `mock()` calls is told it calls its own, whose body a review writes out as the
		// `mock()`'s.
		let homeClaims = !MockHomeClaimsObservation.recordsClaims ? nil : MockHomeClaims(order: [], calls: [], homes: [:], callsOwnHome: true)
		return (statements: MockHomes.ownHomeCall(of: ownHome, fields: surface.overridesFields, indent: TypeKeyBody.rootStatementIndentation), surface: surface, bindings: bindings, calledHomeRows: [ownHome.home.row], homeClaims: homeClaims, callsOwnHome: true, moduleEnteredPlacesUse: nil)
	}
}
