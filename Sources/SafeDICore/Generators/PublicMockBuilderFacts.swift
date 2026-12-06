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

// A public mock's builder parameters read from its mock root's world and records, never from its tree: the world fact whose
// absence keeps a public mock's tree wherever it holds a hole, a call of another module's public mock, or a fill
// (`MockRootTreeChecks.callsThatNeedTree`, through `TreeHoldings.fillOrPlace` and
// `callThatNeedsTree`). Where the tree is built, `shapedBuilders(of:generator:holesAndPlaces:…)` shapes them from the holes the
// tree's walk gives (`holes(of:generator:…)`), in `buildMockRootTree`.
//
// Three pieces, each written by its own pull request against these types:
// - holes: the public mock's own hole sites, read by the reader a seam's own sites are read by
//   (`DependencyTreeGenerator.ownHolesFromFacts`), with the public mock's root level in place of a seam's parameters, and
//   shaped over the facts' nodes (`publicMockBuilders(of:unbuilt:mockDefaults:publicMockContext:recordFacts:)`).
//   This reader gives the builders of the plan another module computes of the public mock
//   (`DependencyTreeGenerator.publicMockPlan(ofOwnType:mockScopes:publicMockContext:foreignPublicMockPlans:recordFacts:)`).
// - calls: each call of another module's public mock (and of a seam) in the tree, with what it presents up, in the shape fact 2
//   gives a call in a seam's tree (`SeamPlaceRow.Call.publicMockCall(Presentation)`, not on this line yet). Once fact 2 lands,
//   `PublicMockCallPresentation` becomes that `Presentation` and `PublicMockFillRow` that `SeamFillRow`.
// - fills: each fill a call passes, and what its tree holds, in the shape of fact 2's fill row.
//
// The interface comes first, so that the pieces can be written against it at once. A piece not written yet declines with
// `.unread`, which keeps the root's plan on its tree, counted by piece (`PublicMockPlanTreeReason.declined`).

/// One piece of a public mock's builder parameters, in the order the reader lists what declines.
enum PublicMockBuilderPiece: String, CaseIterable, Hashable, Sendable {
	/// The public mock's own hole sites (`ScopeRecord.PropertyToGenerate.hole`), anywhere in its tree, a fill's tree included.
	case holes
	/// The calls of other modules' public mocks and of seams in its tree (`ConstructionScope.publicMockCall`, `seamCall`).
	case calls
	/// The fills those calls pass (`ConstructionScope.HoleArgument.fill`).
	case fills
}

/// Which pieces a public mock's tree holds, read from the scopes of its mock root's world built whole in one scan of its
/// declarations, in the world's order: a piece the tree does not hold reads as empty without being asked.
///
/// Memory: five flags.
struct PublicMockBuilderHoldings: Equatable, Sendable {
	/// A hole's site anywhere in the tree, the root's own included.
	var holdsOwnSite = false
	/// A call of another module's public mock.
	var holdsPublicMockCall = false
	/// A call of a seam.
	var holdsSeamCall = false
	/// A call that passes a builder up (`ConstructionScope.HoleArgument.passUp`).
	var holdsPassUp = false
	/// A call that fills a builder (`ConstructionScope.HoleArgument.fill`).
	var holdsFill = false

	init(ofWorld world: TypeFactsGraph) {
		for declaration in 0..<Int32(world.declarationCount) {
			let scope = world.scope(of: declaration)
			for propertyToGenerate in scope.propertiesToGenerate {
				switch propertyToGenerate {
				case .hole:
					holdsOwnSite = true
				case .instantiated, .aliased:
					break
				}
			}
			holdsPublicMockCall = holdsPublicMockCall || scope.publicMockCall != nil
			holdsSeamCall = holdsSeamCall || scope.seamCall != nil
			for argument in scope.holeArguments {
				switch argument {
				case .fill:
					holdsFill = true
				case .passUp:
					holdsPassUp = true
				}
			}
		}
	}
}

/// What a call presents up of the called public mock's or seam's places: the shape of fact 2's
/// `SeamPlaceRow.Presentation`, field for field, so that a call's presentation is one shape in a seam's tree and in a public
/// mock's. Every list is in the order the call passes its builders (`ConstructionScope.holeArguments`).
struct PublicMockCallPresentation: Sendable {
	/// The called mock's holes the call passes up rather than fills: each a place of the caller's tree, reached through the
	/// call along `routeThroughCall`, for which the caller's `mock()` takes a builder.
	let passedUp: [PassedUpPlace]
	/// The fills an enclosing call built that this call passes again by name, each with the called mock's hole it is passed
	/// for (`SeamSignature.Hole.reenteringPlaceFields`).
	let reenteredFills: [ReenteredFill]
	/// What the call adds to a hole of the caller's own whose place it presents back
	/// (`SeamSignature.Hole.reenteringCallDeclarations`).
	let additionsToOwnSites: [SeamSignature.Hole.ReenteringCallDeclaration]

	struct PassedUpPlace: Sendable {
		let hole: SeamSignature.Hole
		let routeThroughCall: [SeamSignature.Hole.DeclaredProperty]
	}

	struct ReenteredFill: Sendable {
		let fill: PublicMockFillRowKey
		let hole: SeamSignature.Hole
	}
}

/// A call in a public mock's tree, read from its record: the builders the called mock takes, as its stored plan or its
/// signature gives them (`ConstructionScope.calledBuilders`), and what the call presents up.
struct PublicMockCallRow: Sendable {
	/// The calling record's site path from the mock root, which orders the rows: the world's order.
	let sitePath: [Property]
	let calledBuilders: CalledBuilders?
	let presentation: PublicMockCallPresentation
}

/// A fill of a call: the calling record, and the called mock's hole the fill is for. The shape of fact 2's `SeamFillRowKey`.
struct PublicMockFillRowKey: Hashable, Sendable {
	let callingRecord: ObjectIdentifier
	let site: SeamSignature.Hole.Site
}

/// What one fill of a call holds: the shape of fact 2's `SeamFillRow`. A fill's own places are own sites, which the holes
/// piece reads (the site walk enters fills); what a call inside the fill names of its enclosing call is `inside`.
struct PublicMockFillRow: Sendable {
	let key: PublicMockFillRowKey
	let hole: SeamSignature.Hole
	/// What the fill binds from its site's struct.
	let boundFromScopeStruct: [Property]
	let inside: Inside

	enum Inside: Sendable {
		/// The fill's tree holds no call.
		case noCall
		/// The calls inside the fill: the enclosing fills and dispatchers they name, the builder structs they read, and the
		/// case payload labels they read.
		case calls(namedFills: [PublicMockFillRowKey], namedDispatchers: [PublicMockFillRowKey], builderStructsRead: [TypeDescription], payloadLabelsRead: [String])
	}
}

/// What one piece reads: its value, or why it declines.
enum PublicMockBuilderReading<Value, Reason> {
	case read(Value)
	case declined(Reason)
}

/// Why the holes piece declines a root.
enum PublicMockHolesDecline: String, Hashable, Sendable {
	/// Another piece the tree holds declines, so the root keeps its tree, which shapes every builder: the holes piece is not
	/// asked.
	case besideDeclinedPiece
	/// The facts hold no contents for a site, or no declaration of its owner (`ownHolesFromFacts` returns `nil`).
	case siteNotInFacts
	/// A site the mock binds apart from its label, an error the tree reports with a note at the receive of the label
	/// (`ScopeGenerator.publicMockFindings(of:context:mockDefaults:)`).
	case siteBoundApart
}

/// Why the calls piece declines a root.
enum PublicMockCallsDecline: String, Hashable, Sendable {
	/// Not written yet.
	case unread
	/// A call that passes a builder up, whose presentation (`PublicMockCallPresentation.passedUp`) is not read yet.
	case passesUp
}

/// Why the fills piece declines a root.
enum PublicMockFillsDecline: String, Hashable, Sendable {
	/// A fill whose tree holds a cycle, whose places the cycle's functions build: the fills of a cycle are not read yet.
	case fillHoldsCycle
	/// A fill whose tree holds a call, whose fills, and what it presents up, are read with the calls inside the fill
	/// (`PublicMockFillRow.Inside.calls`), not yet. A fill inside another fill is passed by such a call.
	case fillHoldsCall
}

/// Why the reader declines a root, by piece: the piece, then its reason (`holes: unread`), which the count of tree
/// fallbacks reads (`PublicMockPlanTreeReason.declined`).
enum PublicMockBuilderDecline: Hashable, Sendable, CustomStringConvertible {
	case holes(PublicMockHolesDecline)
	case calls(PublicMockCallsDecline)
	case fills(PublicMockFillsDecline)

	var description: String {
		switch self {
		case let .holes(reason):
			"\(PublicMockBuilderPiece.holes.rawValue): \(reason.rawValue)"
		case let .calls(reason):
			"\(PublicMockBuilderPiece.calls.rawValue): \(reason.rawValue)"
		case let .fills(reason):
			"\(PublicMockBuilderPiece.fills.rawValue): \(reason.rawValue)"
		}
	}
}

/// A public mock's builder parameters, read from facts: what `MockRootParameters.mockBuilders` holds where the tree's build
/// shapes them.
struct PublicMockBuilderParameters {
	let holes: DependencyTreeGenerator.HolesAndPlaces
	let calls: [PublicMockCallRow]
	let fills: [PublicMockFillRow]
	/// The builders `mock()` takes, shaped from the facts' nodes (`SeamFactsNode`) by `shapedBuilders`, named apart from the
	/// plan's other parameters.
	let builders: DependencyTreeGenerator.ShapedBuilders
}

extension DependencyTreeGenerator {
	/// Why the facts do not read the builder parameters of the public mock whose mock root is `promoted`, before its root is
	/// named: one reason per piece its tree holds (`holdings`, read from its world) that declines, in piece order (`PublicMockBuilderPiece`), each piece asked
	/// only where the tree holds it (`PublicMockBuilderHoldings`). The holes piece reads the root's names, so it is asked once
	/// the root is named (`publicMockBuilders(of:unbuilt:mockDefaults:publicMockContext:recordFacts:)`), and only
	/// where no other piece declines: beside one that does, it declines too (`besideDeclinedPiece`), since the root keeps
	/// its tree, which shapes every builder. Empty where the root is named from its world.
	static func publicMockBuilderDeclines(of promoted: PromotedMockRoot, world: TypeFactsGraph, holdings: PublicMockBuilderHoldings) -> [PublicMockBuilderDecline] {
		var declines = [PublicMockBuilderDecline]()
		if holdings.holdsPublicMockCall || holdings.holdsSeamCall, case let .declined(reason) = publicMockCalls(in: world) {
			declines.append(.calls(reason))
		}
		if holdings.holdsFill, case let .declined(reason) = publicMockFills(in: world) {
			declines.append(.fills(reason))
		}
		if holdings.holdsOwnSite, !declines.isEmpty {
			declines.insert(.holes(.besideDeclinedPiece), at: 0)
		}
		return declines
	}

	/// The builders `mock()` takes for the public mock of `instantiable`, whose mock root is named from its world
	/// as `unbuilt`, read from its world's facts: the holes of its own sites by the reader a seam's own sites are read by
	/// (`ownHolesFromFacts`), with the mock's root level (`publicMockRootLevel`) in place of a seam's parameters, shaped over
	/// the facts' nodes (`SeamFactsNode`) by `shapedBuilders`, as `buildMockRootTree` shapes them over the tree: first with
	/// no other parameter, then named apart from the parameters of the plan those builders give. Throws where the places of
	/// one builder forward other values, as the tree's build does. Declines a root whose facts do not give a site, or that binds
	/// a site apart from its label, which the tree reports.
	func publicMockBuilders(
		of instantiable: Instantiable,
		unbuilt: UnbuiltMockRoot,
		mockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault],
		publicMockContext: PublicMockContext,
		recordFacts: inout TypeFactsRecordFacts.ByRecord,
	) throws -> PublicMockBuilderReading<ShapedBuilders, PublicMockHolesDecline> {
		let world = unbuilt.worldBuiltWhole(recordFacts: &recordFacts)
		let rootLevelParameters = ScopeGenerator.mockRootParameters(instantiable: instantiable, mockDefaults: mockDefaults, treeNames: unbuilt.treeNames.names, inputs: unbuilt.inputs)
		let rootHoleSiteProperties = unbuilt.treeNames.names.rootHoleSiteProperties
		let namesBoundApart = ScopeGenerator.mockRootTopLevelNames(of: rootLevelParameters, parameterNames: ScopeGenerator.mockRootParameterNames(of: rootLevelParameters)).namesAliasesAreBoundApartFrom
		guard !rootHoleSiteProperties.contains(where: { namesBoundApart.contains($0.label) }) else { return .declined(.siteBoundApart) }
		let rootLevel = Self.publicMockRootLevel(
			of: instantiable,
			parameters: rootLevelParameters,
			holeSiteProperties: Set(rootHoleSiteProperties),
			rootChildProperties: unbuilt.childrenInBuildOrder + rootHoleSiteProperties,
			builtInstantiables: MockTreeNamesFromWorld.builtInstantiables(ofWorld: world),
			context: publicMockContext,
		)
		let factsView = SeamFactsView(ofSeamWorld: world)
		// Made once, for the root's node and its own sites' holes: a copy shares its tables.
		let siteWalk = SeamSiteWalk(view: factsView)
		let factsRoot = SeamFactsNode.root(of: factsView, walk: siteWalk)
		let rootFields = rootLevel.parameters.map(\.property)
		let assembledPlaces = SeamPlacesDrafts(world: factsView.world).assembledPlaces(
			parameters: rootLevel.parameters,
			access: SeamPlacesFieldAccess(
				proof: publicMockContext.proof,
				seam: instantiable,
				instantiables: typeDescriptionToFulfillingInstantiableMap,
				publicMockRoot: SeamPlacesPublicMockRoot(
					receiversByField: rootLevel.receiversByField,
					labelsNoRootChildDeclares: rootLevel.namesApart.labels.union(rootFields.map(\.label)),
					receivesBoundAgainByType: Self.receivesBoundAgainOfAnyBuild(inTreeRootedAt: factsRoot, rootFields: rootFields, namesApartAtRoot: rootLevel.namesApart),
				),
			),
		)
		let builderFunctionNames = world.builderFunctionNamesOfRoot
		// The facts read the places its calls pass up where a call passes one (`holdsCallPassingUpPlaces(_:)`), so every
		// reason they give is a site or a passed-up place they do not read.
		let readHoles = Result { () throws(PlacesNotReadFromFacts) in try Self.ownHolesFromFacts(of: instantiable, assembledPlaces: assembledPlaces, factsView: factsView, siteWalk: siteWalk, parameters: rootLevel.parameters, builderFunctionNames: builderFunctionNames.includingHoleSites, callsSeam: Self.holdsCallPassingUpPlaces(world), proof: publicMockContext.proof, instantiables: typeDescriptionToFulfillingInstantiableMap) }
		guard case let .success(holes) = readHoles else { return .declined(.siteNotInFacts) }
		let rootLevelLabels = Set(rootFields.map(\.label))
		func shapedBuilders(namedApartFrom otherParameters: [(label: String, access: AccessLevel)]) -> ShapedBuilders {
			var builders = Self.shapedBuilders(
				of: instantiable,
				generator: factsRoot,
				holesAndPlaces: holes,
				parameters: rootLevel.parameters,
				// The root level's fields are parameters of `mock()` already named apart by `parameters`.
				otherParameters: otherParameters.filter { !rootLevelLabels.contains($0.label) },
				treeFunctionNames: builderFunctionNames.excludingHoleSites,
				proof: publicMockContext.proof,
				instantiables: typeDescriptionToFulfillingInstantiableMap,
				ownScopeEnums: [:],
				scopeTypeNames: .publicMock,
				bindsReceivesAgain: true,
				namesApartAtRoot: rootLevel.namesApart,
			)
			builders.places = holes.places
			builders.caseIndexBySite = holes.caseIndexBySite
			return builders
		}
		let builders = shapedBuilders(namedApartFrom: [])
		// The builders follow every other parameter, and each tier's are named apart from the parameters it takes, as the
		// tree's build names them (`buildMockRootTree`).
		let otherParameters = Self.publicMockOfWorld(of: instantiable, unbuilt: unbuilt, builders: builders, mockDefaults: mockDefaults, publicMockContext: publicMockContext, recordFacts: &recordFacts)
			.ownPlan.plan.parameters.filter { $0.builder == nil }.map { (label: $0.name, access: $0.access) }
		let buildersNamedApart = shapedBuilders(namedApartFrom: otherParameters)
		try throwIfPublicMockBuildersPlacesForwardOtherValues(of: instantiable, places: holes.holes, builders: buildersNamedApart)
		return buildersNamedApart.builders.map(SeamSignature.CallShape.Builder.init) == builders.builders.map(SeamSignature.CallShape.Builder.init) ? .read(builders) : .read(buildersNamedApart)
	}

	/// Whether a call of another module's public mock in `world` passes a place up, whose builder the public mock takes
	/// among its own places' (`SeamSiteWalk.callsPassingUpPlaces`).
	private static func holdsCallPassingUpPlaces(_ world: TypeFactsGraph) -> Bool {
		(0..<Int32(world.declarationCount)).contains { world.construction(of: $0) == .publicMockCall && world.scope(of: $0).holeArguments.contains(where: \.passesUp) }
	}

	/// The calls piece: each call of another module's public mock in the public mock's tree, `world`, its mock root's world
	/// built whole, in the world's order, with what it presents up. A mock world calls a seam through its mock, so every call
	/// in it is a public mock's (`ScopeRecord.seamCall` is set only where a seam world or a production root's scopes are made,
	/// `createSeamScopeMapping`). A call that passes no builder up presents nothing: no place passed up, and so nothing added
	/// to an own site, which only a place a call passes up is presented with, whatever cycle the call is beneath
	/// (`presentations(of:seamType:seamModule:ownSitePaths:)`); and no fill entered again, which only a call that fills a
	/// builder inside a fill can do, and the fills piece declines every fill that holds a call (`fillHoldsCall`). Its row is
	/// its record's: a record built at several sites is one call, whose first route from the root (`firstRoute(to:)`) gives
	/// its site path. Declines at the first call in the world's order that passes a builder up. A call under another mock
	/// condition, or that passes a value its leaf receives only if available inside a `Sendable` wrapper, keeps the root's
	/// tree before the piece is asked (`MockRootTreeChecks.callThatNeedsTree`).
	///
	/// Work: one visit of each declaration, and of the first route to each call, in one world.
	static func publicMockCalls(in world: TypeFactsGraph) -> PublicMockBuilderReading<[PublicMockCallRow], PublicMockCallsDecline> {
		var rows = [PublicMockCallRow]()
		for declaration in 0..<Int32(world.declarationCount) {
			let scope = world.scope(of: declaration)
			guard scope.publicMockCall != nil else { continue }
			guard !scope.holeArguments.contains(where: \.passesUp) else { return .declined(.passesUp) }
			rows.append(PublicMockCallRow(
				sitePath: world.firstRoute(to: declaration).dropFirst().compactMap { world.graph.nodes[Int($0)].property },
				calledBuilders: scope.calledBuilders,
				presentation: PublicMockCallPresentation(passedUp: [], reenteredFills: [], additionsToOwnSites: []),
			))
		}
		return .read(rows)
	}

	/// The fills piece: each fill a call in the public mock's tree passes, in the world's order, with what its tree holds,
	/// read from the root's world built whole. A fill's own places are own sites of the public mock, which the holes piece
	/// reads (the site walk enters fills), so a fill that holds places reads as one that holds none. Declines where a fill's
	/// tree holds a call (`fillHoldsCall`) or a cycle (`fillHoldsCycle`), the first the world's order meets.
	static func publicMockFills(in world: TypeFactsGraph) -> PublicMockBuilderReading<[PublicMockFillRow], PublicMockFillsDecline> {
		var rows = [PublicMockFillRow]()
		var visited = 0
		defer { GenerationWork.record(visited, by: .promotingMockRoot) }
		for call in 0..<Int32(world.declarationCount) {
			let edges = world.edges(from: call)
			let fillIndices = world.fillIndices(ofEdgesIn: edges.indices)
			guard !fillIndices.isEmpty else { continue }
			let scope = world.scope(of: call)
			for fillIndex in fillIndices {
				let worldFill = world.fill(fillIndex)
				// Neither subscript can trap: the world makes a fill of each `.fill` among the call's `holeArguments`, recording
				// its index there as `holeIndex`, and `fillIndices(ofEdgesIn:)` returns only fills whose edge is among `edges`.
				let hole = scope.hole(ofArgumentAt: Int(worldFill.holeIndex))
				// The fill's tree, each declaration once: the declarations it builds along edges that are no fills.
				var declarationsToVisit = [edges[Int(worldFill.edge)]]
				var met: Set<DeclarationID> = [edges[Int(worldFill.edge)]]
				while let declaration = declarationsToVisit.popLast() {
					visited += 1
					guard !world.isOnCycle(declaration) else { return .declined(.fillHoldsCycle) }
					switch world.construction(of: declaration) {
					case .seamCall, .publicMockCall:
						return .declined(.fillHoldsCall)
					case .initializer, .handWrittenMock, .constructionFunction, .fill:
						break
					}
					// A declaration that is no call passes no fill, so these edges are the fill's tree.
					for target in world.edges(from: declaration) where met.insert(target).inserted {
						declarationsToVisit.append(target)
					}
				}
				rows.append(PublicMockFillRow(
					key: PublicMockFillRowKey(callingRecord: ObjectIdentifier(scope.identity), site: hole.site),
					hole: hole,
					boundFromScopeStruct: world.receives.boundFromScopeStruct(atEdge: Int(worldFill.edge)).map { world.propertyTable[Int($0)] },
					inside: .noCall,
				))
			}
		}
		return .read(rows)
	}
}
