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
// (`TreeHoldings.fillOrPlace`).
//
// The public mock's own hole sites are read by the reader a seam's own sites are read by
// (`DependencyTreeGenerator.ownHolesFromFacts`), with the public mock's root level in place of a seam's parameters, and shaped
// over the facts' nodes (`publicMockBuilders(of:names:childrenInBuildOrder:tree:in:mockDefaults:publicMockContext:planParameters:)`). This reader gives the
// builders of the plan another module computes of the public mock
// (`DependencyTreeGenerator.ownPublicMockPlans(ofTypes:)`). A
// call of another module's public mock or of a seam adds the places it passes up beside the public mock's own sites
// (`holdsCallPassingUpPlaces(_:of:)`); a call that passes none adds nothing. A fill a call passes adds nothing either: its own
// places are own sites of the public mock, which the site walk enters, and a call inside it is read as any other call.

/// Why the holes piece declines a root.
enum PublicMockHolesDecline: String, Hashable, Sendable {
	/// The facts hold no contents for a site, or no declaration of its owner (`ownHolesFromFacts` returns `nil`).
	case siteNotInFacts
}

extension DependencyTreeGenerator {
	/// Throws where the mock of `instantiable`, whose tree is `tree` of `world`, binds a site of its own apart from its label
	/// (`labelsBoundApart`): it cannot hand the builders `mock()` is passed the site's value under it. The module reports
	/// it at the mocked type's first dependency of such a label, with a note at the first receive of the label in the
	/// mock's tree (`PublicMockFinding.holeSiteBoundApart(_:receive:of:)`), or alone where no type receives it and the
	/// label is a name SafeDI generates for another value (`PublicMockFinding.holeSiteBoundApartFromGeneratedName(_:of:)`).
	private static func requireNoHoleSiteBoundApart(of instantiable: Instantiable, labelsBoundApart: Set<String>, tree: TypeFactsTree, of world: TypeFactsGraph) throws {
		guard let holeDependency = instantiable.dependencies.first(where: { labelsBoundApart.contains($0.property.label) }) else { return }
		let finding = if let receive = MockTreeNamesFromWorld.firstReceive(ofLabelOf: holeDependency.property, inTree: tree, of: world) {
			PublicMockFinding.holeSiteBoundApart(holeDependency, receive: receive, of: instantiable)
		} else {
			PublicMockFinding.holeSiteBoundApartFromGeneratedName(holeDependency, of: instantiable)
		}
		throw DependencyTreeGeneratorError.publicMockCannotBeGenerated([finding])
	}

	/// The builders `mock()` takes for the public mock of `instantiable`, whose tree is `tree` of `places`, read from the
	/// tree's facts: the holes of its own sites by the reader a seam's own sites are read by (`ownHolesFromFacts`), with the
	/// mock's root level (`publicMockRootLevel`) in place of a seam's parameters, shaped over the facts' nodes
	/// (`SeamFactsNode`) by `shapedBuilders`, as `buildMockRootTree` shapes them over the tree: first with no other
	/// parameter, then, where a parameter of the plan those builders give has a builder's label
	/// (`ShapedBuilders.keepNames(besideParametersLabeled:)`), again, named apart from those parameters. Throws where the
	/// places of one builder forward other values, as the tree's build does, or where the mock binds a site apart from its
	/// label (`requireNoHoleSiteBoundApart(of:labelsBoundApart:tree:of:)`). Refuses a root whose facts do not give a site, which
	/// the place tree shaped before it was deleted (`PublicMockHolesDecline.siteNotInFacts`).
	/// - Parameters:
	///   - names: The names and receives of the mock's tree.
	///   - childrenInBuildOrder: What the mocked type builds itself, but for the places it holds.
	///   - planParameters: The parameters of the plan the builders give.
	func publicMockBuilders(
		of instantiable: Instantiable,
		names: MockParameterFacts.RootNames,
		childrenInBuildOrder: [Property],
		tree: TypeFactsTree,
		in places: PublicMockPlacesWorld,
		mockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault],
		publicMockContext: PublicMockContext,
		planParameters: (ShapedBuilders) -> [PublicMockParameter],
	) throws -> ShapedBuilders {
		let world = places.world
		let treeNames = names.treeNames.names
		let rootLevelParameters = ScopeGenerator.mockRootParameters(instantiable: instantiable, mockDefaults: mockDefaults, treeNames: treeNames, inputs: names.inputs)
		let rootHoleSiteProperties = treeNames.rootHoleSiteProperties
		let namesBoundApart = ScopeGenerator.mockRootTopLevelNames(of: rootLevelParameters, parameterNames: ScopeGenerator.mockRootParameterNames(of: rootLevelParameters)).namesAliasesAreBoundApartFrom
		try Self.requireNoHoleSiteBoundApart(of: instantiable, labelsBoundApart: Set(rootHoleSiteProperties.map(\.label).filter(namesBoundApart.contains)), tree: tree, of: world)
		let rootLevel = Self.publicMockRootLevel(
			of: instantiable,
			parameters: rootLevelParameters,
			holeSiteProperties: Set(rootHoleSiteProperties),
			rootChildProperties: childrenInBuildOrder + rootHoleSiteProperties,
			builtInstantiables: MockTreeNamesFromWorld.builtInstantiables(ofTree: tree, of: world),
			context: publicMockContext,
		)
		let factsView = SeamFactsView(world: world, tree: tree)
		let cycleParameters = places.cycleParameters
		let rootFields = rootLevel.parameters.map(\.property)
		// Few mocks bind a receive again, and following every way to each type to find out which ones took most of the time of a
		// mock over a loop.
		let receivesBoundAgainByType: [TypeDescription: [Property]]
		if Self.mayBindReceivesAgain(in: tree, of: world, mockedType: instantiable, rootFields: rootFields, namesApartAtRoot: rootLevel.namesApart, cycleParameters: cycleParameters) {
			var siteWalk = SeamSiteWalk(view: factsView)
			receivesBoundAgainByType = Self.receivesBoundAgainOfAnyBuild(
				inTreeRootedAt: SeamFactsNode.root(of: factsView, walk: &siteWalk, cycleParameters: cycleParameters),
				rootFields: rootFields,
				namesApartAtRoot: rootLevel.namesApart,
			)
		} else {
			receivesBoundAgainByType = [:]
		}
		let assembledPlaces = SeamPlacesDrafts(world: world, tree: tree).assembledPlaces(
			parameters: rootLevel.parameters,
			access: SeamPlacesFieldAccess(
				proof: publicMockContext.proof,
				seam: instantiable,
				instantiables: typeDescriptionToFulfillingInstantiableMap,
				publicMockRoot: SeamPlacesPublicMockRoot(
					receiversByField: rootLevel.receiversByField,
					labelsNoRootChildDeclares: rootLevel.namesApart.labels.union(rootFields.map(\.label)),
					receivesBoundAgainByType: receivesBoundAgainByType,
				),
			),
			cycleParameters: cycleParameters,
		)
		// Made once for the holes of the mock's own places and its builders, as a library's walk is.
		var placesWalk = SeamSiteWalk(view: factsView, foldedBuildsInLine: assembledPlaces.drafts.buildsInLine, enteringScopesAgainOnlyWhereALabelDiffersIn: assembledPlaces)
		let placesRoot = SeamFactsNode.root(of: factsView, walk: &placesWalk, cycleParameters: cycleParameters)
		let builderFunctionNames = world.builderFunctionNames(of: tree)
		// The facts read the places its calls pass up where a call passes one (`holdsCallPassingUpPlaces(_:of:)`), so every
		// reason they give is a site or a passed-up place they do not read.
		func readHoles() throws -> [SeamSignature.Hole] {
			var holes = try Self.ownHolesFromFacts(
				of: instantiable,
				assembledPlaces: assembledPlaces,
				factsView: factsView,
				siteWalk: &placesWalk,
				parameters: rootLevel.parameters,
				builderFunctionNames: builderFunctionNames.includingHoleSites,
				passesPlacesUp: Self.holdsCallPassingUpPlaces(tree, of: world),
				holesReadBefore: [],
				fulfillersHaveLevels: false,
				proof: publicMockContext.proof,
				instantiables: typeDescriptionToFulfillingInstantiableMap,
				refusal: { _ in .mockPublicMockHolesDeclined(.siteNotInFacts) },
				holesOnceShaped: { _, _ in nil },
			)
			SeamCycleReentryMemo.leaveOutLabelsRefusedInSomeRound(ofPlaces: &holes)
			return holes
		}
		let rootDeclaration = world.declaration(of: factsView.rootVariant)
		let holdsLoopThroughFill = placesWalk.reentryMemo.holdLoopThroughFill(from: rootDeclaration, in: world)
		if holdsLoopThroughFill {
			placesWalk.sitesRead = .keepsFirstReading
		}
		var holes = try readHoles()
		let rootLevelLabels = Set(rootFields.map(\.label))
		func shapedBuilders(namedApartFrom otherParameters: [(label: String, access: AccessLevel)]) -> ShapedBuilders {
			Self.shapedBuilders(
				of: instantiable,
				generator: placesRoot,
				holes: holes,
				parameters: rootLevel.parameters,
				// The root level's fields are parameters of `mock()` already named apart by `parameters`.
				otherParameters: otherParameters.filter { !rootLevelLabels.contains($0.label) },
				treeFunctionNames: builderFunctionNames.excludingHoleSites,
				proof: publicMockContext.proof,
				instantiables: typeDescriptionToFulfillingInstantiableMap,
				declaredTypeNames: declaredTypeNames,
				ownScopeEnums: [:],
				scopeTypeNames: .publicMock,
				bindsReceivesAgain: true,
				namesApartAtRoot: rootLevel.namesApart,
			)
		}
		var builders = shapedBuilders(namedApartFrom: [])
		// A loop through what fills another public mock's place builds a place's owner again and hands on the caller's builder,
		// which gets nothing of what the way round binds. As for a library, the levels that say so are known only from the
		// builders, so the places are read once more, and only where there is such a loop. A place built only if available is
		// left `nil` in every later round, as in SafeDI 2.4.6, so what a round binds is lost at a required one alone.
		if holdsLoopThroughFill, holes.contains(where: { !$0.builtType.isOptional }) {
			placesWalk.reentryMemo.levelsOfSteps = SeamLevelsOfSteps(scopeEnums: builders.scopeEnums, of: instantiable.concreteInstantiable, in: world)
			var holesTold = try readHoles()
			placesWalk.reentryMemo.leaveOutLabelsHandedInEachRound(ofPlaces: &holesTold, of: instantiable.concreteInstantiable, scopeEnums: builders.scopeEnums, root: rootDeclaration, in: world)
			placesWalk.reentryMemo.tellValuesLeftOutOfLevels(to: &holesTold, of: instantiable.concreteInstantiable, scopeEnums: builders.scopeEnums, root: rootDeclaration, in: world)
			holes = zip(holes, holesTold).map { hole, told in
				hole.builtType.isOptional ? hole : told
			}
			builders = shapedBuilders(namedApartFrom: [])
		}
		// The builders follow every other parameter, and each tier's are named apart from the parameters it takes, as the
		// tree's build names them (`buildMockRootTree`).
		let otherParameters = planParameters(builders).filter { $0.builder == nil }.map { (label: $0.name, access: $0.access) }
		let buildersNamedApart = builders.keepNames(besideParametersLabeled: otherParameters.map(\.label)) ? builders : shapedBuilders(namedApartFrom: otherParameters)
		try throwIfPublicMockBuildersPlacesForwardOtherValues(of: instantiable, places: holes, builders: buildersNamedApart)
		return buildersNamedApart.builders.map(SeamSignature.CallShape.Builder.init) == builders.builders.map(SeamSignature.CallShape.Builder.init) ? builders : buildersNamedApart
	}

	/// Whether a call of another module's public mock in `tree` passes a place up, whose builder the public mock takes
	/// among its own places' (`SeamSiteWalk.callsPassingUpPlaces`): also a call that fills another public mock's place, which is
	/// a fill by its construction.
	private static func holdsCallPassingUpPlaces(_ tree: TypeFactsTree, of world: TypeFactsGraph) -> Bool {
		tree.declarations.contains { world.scope(of: $0).publicMockCall != nil && world.scope(of: $0).holeArguments.contains(where: \.passesUp) }
	}
}
