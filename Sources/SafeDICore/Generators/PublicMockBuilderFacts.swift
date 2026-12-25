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
// The public mock's own hole sites are read by the reader a seam's own sites are read by
// (`DependencyTreeGenerator.ownHolesFromFacts`), with the public mock's root level in place of a seam's parameters, and shaped
// over the facts' nodes (`publicMockBuilders(of:unbuilt:mockDefaults:publicMockContext:recordFacts:)`). This reader gives the
// builders of the plan another module computes of the public mock
// (`DependencyTreeGenerator.publicMockPlan(ofOwnType:mockScopes:publicMockContext:foreignPublicMockPlans:recordFacts:)`). A
// call of another module's public mock or of a seam adds the places it passes up beside the public mock's own sites
// (`holdsCallPassingUpPlaces(_:)`); a call that passes none adds nothing. A fill a call passes adds nothing either: its own
// places are own sites of the public mock, which the site walk enters, and a call inside it is read as any other call.

/// Why the holes piece declines a root.
enum PublicMockHolesDecline: String, Hashable, Sendable {
	/// The facts hold no contents for a site, or no declaration of its owner (`ownHolesFromFacts` returns `nil`).
	case siteNotInFacts
}

extension DependencyTreeGenerator {
	/// Throws where the mock of `instantiable`, whose root's world is `world`, binds a site of its own apart from its label
	/// (`labelsBoundApart`): it cannot hand the builders `mock()` is passed the site's value under it. The module reports
	/// it at the mocked type's first dependency of such a label, with a note at the first receive of the label in the
	/// mock's tree (`PublicMockFinding.holeSiteBoundApart(_:receive:of:)`), or alone where no type receives it and the
	/// label is a name SafeDI generates for another value (`PublicMockFinding.holeSiteBoundApartFromGeneratedName(_:of:)`).
	private static func requireNoHoleSiteBoundApart(of instantiable: Instantiable, labelsBoundApart: Set<String>, in world: TypeFactsGraph) throws {
		guard let holeDependency = instantiable.dependencies.first(where: { labelsBoundApart.contains($0.property.label) }) else { return }
		let finding = if let receive = MockTreeNamesFromWorld.firstReceive(ofLabelOf: holeDependency.property, inWorld: world) {
			PublicMockFinding.holeSiteBoundApart(holeDependency, receive: receive, of: instantiable)
		} else {
			PublicMockFinding.holeSiteBoundApartFromGeneratedName(holeDependency, of: instantiable)
		}
		throw DependencyTreeGeneratorError.publicMockCannotBeGenerated([finding])
	}

	/// The builders `mock()` takes for the public mock of `instantiable`, whose mock root is named from its world
	/// as `unbuilt`, read from its world's facts: the holes of its own sites by the reader a seam's own sites are read by
	/// (`ownHolesFromFacts`), with the mock's root level (`publicMockRootLevel`) in place of a seam's parameters, shaped over
	/// the facts' nodes (`SeamFactsNode`) by `shapedBuilders`, as `buildMockRootTree` shapes them over the tree: first with
	/// no other parameter, then, where a parameter of the plan those builders give has a builder's label
	/// (`ShapedBuilders.keepNames(besideParametersLabeled:)`), again, named apart from those parameters. Throws where the places of
	/// one builder forward other values, as the tree's build does, or where the mock binds a site apart from its label
	/// (`requireNoHoleSiteBoundApart(of:labelsBoundApart:in:)`). Refuses a root whose facts do not give a site, which the
	/// place tree shaped before it was deleted (`PublicMockHolesDecline.siteNotInFacts`).
	func publicMockBuilders(
		of instantiable: Instantiable,
		unbuilt: UnbuiltMockRoot,
		mockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault],
		publicMockContext: PublicMockContext,
		recordFacts: inout TypeFactsRecordFacts.ByRecord,
	) throws -> ShapedBuilders {
		let world = unbuilt.worldBuiltWhole(recordFacts: &recordFacts)
		let builders = try publicMockBuilders(of: instantiable, unbuilt: unbuilt, world: world, mockDefaults: mockDefaults, publicMockContext: publicMockContext, recordFacts: &recordFacts)
		// A loop that comes back to a type above a caller's fill builds the type again there, so the type's first round stays
		// outside the `@Sendable` function the fill calls, and reads the plain builder of a place both rounds read.
		let worldMarkedBeneathFillsAlone = world.markingClosingCallsBeneathFillsAlone()
		guard worldMarkedBeneathFillsAlone.variantIsMadeSendableByClosingCall != world.variantIsMadeSendableByClosingCall else { return builders }
		let buildersOfFirstRoundsToo = try publicMockBuilders(of: instantiable, unbuilt: unbuilt, world: worldMarkedBeneathFillsAlone, mockDefaults: mockDefaults, publicMockContext: publicMockContext, recordFacts: &recordFacts)
		let keys = Set(builders.builders.map(\.enumKey))
		let keysOfFirstRoundsToo = Set(buildersOfFirstRoundsToo.builders.map(\.enumKey))
		// Where the later rounds don't read the place, the plain builder stands in for the `@Sendable` one.
		let plainKeysAdded = Set(keysOfFirstRoundsToo.subtracting(keys).filter { !$0.isSendable }.map(\.holeType))
		return !plainKeysAdded.isEmpty && keys.subtracting(keysOfFirstRoundsToo).allSatisfy { $0.isSendable && plainKeysAdded.contains($0.holeType) } ? buildersOfFirstRoundsToo : builders
	}

	/// The builders `mock()` takes, from `world`, whose marks say which functions are `@Sendable`.
	private func publicMockBuilders(
		of instantiable: Instantiable,
		unbuilt: UnbuiltMockRoot,
		world: TypeFactsGraph,
		mockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault],
		publicMockContext: PublicMockContext,
		recordFacts: inout TypeFactsRecordFacts.ByRecord,
	) throws -> ShapedBuilders {
		let rootLevelParameters = ScopeGenerator.mockRootParameters(instantiable: instantiable, mockDefaults: mockDefaults, treeNames: unbuilt.treeNames.names, inputs: unbuilt.inputs)
		let rootHoleSiteProperties = unbuilt.treeNames.names.rootHoleSiteProperties
		let namesBoundApart = ScopeGenerator.mockRootTopLevelNames(of: rootLevelParameters, parameterNames: ScopeGenerator.mockRootParameterNames(of: rootLevelParameters)).namesAliasesAreBoundApartFrom
		try Self.requireNoHoleSiteBoundApart(of: instantiable, labelsBoundApart: Set(rootHoleSiteProperties.map(\.label).filter(namesBoundApart.contains)), in: world)
		let rootLevel = Self.publicMockRootLevel(
			of: instantiable,
			parameters: rootLevelParameters,
			holeSiteProperties: Set(rootHoleSiteProperties),
			rootChildProperties: unbuilt.childrenInBuildOrder + rootHoleSiteProperties,
			builtInstantiables: MockTreeNamesFromWorld.builtInstantiables(ofWorld: world),
			context: publicMockContext,
		)
		let factsView = SeamFactsView(world: world, tree: world.tree(ofRoot: 0))
		// Made once, for the root's node and its own sites' holes: a copy shares its tables.
		let siteWalk = SeamSiteWalk(view: factsView)
		// Solved once, for the root's node and the places its sites are read in.
		let cycleParameters = SeamPlacesCycleParameters(world: world, solvesCycleFunctionParameters: true)
		let factsRoot = SeamFactsNode.root(of: factsView, walk: siteWalk, cycleParameters: cycleParameters)
		let rootFields = rootLevel.parameters.map(\.property)
		let assembledPlaces = SeamPlacesDrafts(world: factsView.world, tree: factsView.tree).assembledPlaces(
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
			cycleParameters: cycleParameters,
		)
		let builderFunctionNames = world.builderFunctionNames(of: factsView.tree)
		// The facts read the places its calls pass up where a call passes one (`holdsCallPassingUpPlaces(_:)`), so every
		// reason they give is a site or a passed-up place they do not read.
		let readHoles = Result { () throws(PlacesNotReadFromFacts) in try Self.ownHolesFromFacts(of: instantiable, assembledPlaces: assembledPlaces, factsView: factsView, siteWalk: siteWalk, parameters: rootLevel.parameters, builderFunctionNames: builderFunctionNames.includingHoleSites, callsSeam: Self.holdsCallPassingUpPlaces(world), fulfillersHaveLevels: false, proof: publicMockContext.proof, instantiables: typeDescriptionToFulfillingInstantiableMap) }
		guard case let .success(holes) = readHoles else { throw DependencyTreeGeneratorError.notLaidOut(.mockPublicMockHolesDeclined(.siteNotInFacts), root: instantiable) }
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
		let buildersNamedApart = builders.keepNames(besideParametersLabeled: otherParameters.map(\.label)) ? builders : shapedBuilders(namedApartFrom: otherParameters)
		try throwIfPublicMockBuildersPlacesForwardOtherValues(of: instantiable, places: holes.holes, builders: buildersNamedApart)
		return buildersNamedApart.builders.map(SeamSignature.CallShape.Builder.init) == builders.builders.map(SeamSignature.CallShape.Builder.init) ? builders : buildersNamedApart
	}

	/// Whether a call of another module's public mock in `world` passes a place up, whose builder the public mock takes
	/// among its own places' (`SeamSiteWalk.callsPassingUpPlaces`).
	private static func holdsCallPassingUpPlaces(_ world: TypeFactsGraph) -> Bool {
		(0..<Int32(world.declarationCount)).contains { world.construction(of: $0) == .publicMockCall && world.scope(of: $0).holeArguments.contains(where: \.passesUp) }
	}
}
