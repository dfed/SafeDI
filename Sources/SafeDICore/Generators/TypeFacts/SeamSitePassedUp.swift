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

// The calls of a seam's tree that pass places up, read off the seam's facts world and its place graph alone, as
// `SeamBuilderParameters.callsPassingUpPlaces(inTreeRootedAt:…)` reads them off the tree: one pass of the site walk
// (`SeamSiteWalk`), its calls in the order the tree's walk meets them, each with what the path to it binds, the fills
// around it and what the calls inside those fills hide from them, and the scopes on the path a cycle closes on.

extension SeamSiteWalk {
	/// Asked only of a seam whose tree holds a call that passes a place up: where none does, the walk's calls that enter a
	/// fill again aren't worth meeting.
	/// - Parameter givenWalk: The seam's walk, not yet stepped (`SeamSiteWalk(view:foldedBuildsInLine:)`).
	/// - Parameter fulfillersHaveLevels: Whether a library that fills a place and is filled itself has a level of its own.
	static func callsPassingUpPlaces(of places: SeamAssembledPlaces, view: SeamFactsView, walk givenWalk: SeamSiteWalk, seamType: TypeDescription, instantiables: [TypeDescription: Instantiable], fulfillersHaveLevels: Bool) -> [DependencyTreeGenerator.CallPassingUpPlaces]? {
		let world = view.world
		var walk = givenWalk
		struct MetCall {
			let call: DeclarationID
			let route: [SeamSiteWalkStep]
		}
		/// A call that enters fills of calls above it again, with each of those fills and the hole it passes the fill for.
		struct MetReentry {
			let call: DeclarationID
			let route: [SeamSiteWalkStep]
			var reused: [(fill: Int32, hole: SeamSignature.Hole?)]
			/// Whether the route leads through a scope that the walk visited before, on another way.
			var leadsThroughScopeVisitedBefore = false
		}
		/// The first way found from a scope to a call that enters a fill again: the step to the scope beneath, or `nil` where the
		/// scope is the call's own.
		struct WayToReentry {
			let beneath: (step: SeamSiteWalkStep, visit: Int)?
			let reentry: Int
		}
		var calls = [MetCall]()
		var reentries = [MetReentry]()
		// By visit of a scope, the first way to a call that enters each fill around the scope again.
		var waysToReentries = [Int: [Int32: WayToReentry]]()
		var visitsOnRoute = [walk.visit]
		/// Whether `fill` is one of the call that `step` leaves.
		func isFill(_ fill: Int32, ofCallLeftBy step: SeamSiteWalkStep) -> Bool {
			let declaration = world.declaration(of: step.level.variant)
			let edgeOffset = Int32(world.graph.edgeOffset(of: Int(declaration)))
			return (edgeOffset..<edgeOffset + Int32(world.edgeFacts(from: declaration).count)).contains(world.fills[Int(fill)].edge)
		}
		// The walk hands the fills one call enters again one after another, then leaves the call.
		var isAtLastReentry = false
		while let event = walk.next() {
			switch event {
			case let .call(call):
				guard world.graph.nodes[Int(call)].scope.holeArguments.contains(where: \.passesUp) else { break }
				calls.append(MetCall(call: call, route: walk.route))
			case let .reenteringCall(call, reusedFill):
				if isAtLastReentry {
					reentries[reentries.count - 1].reused.append((reusedFill, walk.reenteredHole))
				} else {
					reentries.append(MetReentry(call: call, route: walk.route, reused: [(reusedFill, walk.reenteredHole)]))
				}
				if waysToReentries[walk.visit]?[reusedFill] == nil {
					waysToReentries[walk.visit, default: [:]][reusedFill] = WayToReentry(beneath: nil, reentry: reentries.count - 1)
				}
				isAtLastReentry = true
			case .enter:
				visitsOnRoute.append(walk.visit)
			case .leave:
				isAtLastReentry = false
				visitsOnRoute.removeLast()
				guard let step = walk.route.last, let above = visitsOnRoute.last, let ways = waysToReentries[walk.visit] else { break }
				for (fill, way) in ways where waysToReentries[above]?[fill] == nil && !(step.isFill && isFill(fill, ofCallLeftBy: step)) {
					waysToReentries[above, default: [:]][fill] = WayToReentry(beneath: (step, walk.visit), reentry: way.reentry)
				}
			case let .visitedBefore(step, firstVisit):
				// What this way declares is hidden from the fills that a call beneath the scope enters again, too.
				for (fill, way) in (waysToReentries[firstVisit] ?? [:]).sorted(by: { $0.key < $1.key }) {
					guard walk.route.contains(where: { $0.isFill && isFill(fill, ofCallLeftBy: $0) }) else { continue }
					var route = walk.route + [step]
					var next = way.beneath
					while let beneath = next {
						route.append(beneath.step)
						next = waysToReentries[beneath.visit]?[fill]?.beneath
					}
					let reentry = reentries[way.reentry]
					reentries.append(MetReentry(call: reentry.call, route: route, reused: reentry.reused.filter { $0.fill == fill }, leadsThroughScopeVisitedBefore: true))
					if let visit = visitsOnRoute.last, waysToReentries[visit]?[fill] == nil {
						waysToReentries[visit, default: [:]][fill] = WayToReentry(beneath: (step, firstVisit), reentry: way.reentry)
					}
				}
			case .place:
				break
			}
		}
		guard !calls.isEmpty else { return [] }

		/// The target node of the edge `level` names.
		func target(of level: SeamPlacesLevelID) -> TypeFactsDeclaration {
			let edges = world.edges(from: world.declaration(of: level.variant))
			return world.graph.nodes[Int(edges[edges.startIndex + Int(level.edge)])]
		}
		func instantiable(of variant: VariantID) -> Instantiable {
			world.graph.nodes[Int(world.declaration(of: variant))].scope.instantiable
		}
		/// `declarations`, a level's, in the order `declarationsBound(by:…)` lists those of the type of `variant`.
		func inDeclarationOrder(_ declarations: [SeamSignature.Places.Declaration], of variant: VariantID) -> [SeamSignature.Places.Declaration] {
			// It lists a type's dependencies in declaration order, a level in the order its type builds them.
			var dependencyIndex = [Property: Int]()
			for (index, dependency) in instantiable(of: variant).dependencies.enumerated() where dependencyIndex[dependency.property] == nil {
				dependencyIndex[dependency.property] = index
			}
			// The parameters of the builder function a lazy cycle closes on follow the type's own declarations, in their order.
			return declarations.enumerated().sorted { first, second in
				let firstKey = (first.element.isCycleParameter ? 1 : 0, first.element.isCycleParameter ? 0 : dependencyIndex[first.element.field.property, default: Int.max], first.offset)
				let secondKey = (second.element.isCycleParameter ? 1 : 0, second.element.isCycleParameter ? 0 : dependencyIndex[second.element.field.property, default: Int.max], second.offset)
				return firstKey < secondKey
			}.map(\.element)
		}
		// By list of declarations, what the levels with it declare, once for each type they are of, or, of a fill's entry, for
		// each type whose place it fills: each call beneath one type leaves it by a level of its own with the type's one list.
		// The type builds the same declarations wherever the tree builds it, so the calls beneath it share them.
		var declaredByList = [Int: [(type: TypeDescription?, typeFilled: TypeDescription?, fieldsOfPlace: [Property: TypeDescription], isRoot: Bool, level: DependencyTreeGenerator.CallPassingUpPlaces.LevelOnPath)]]()
		var numberOfLevels = 0
		func declarations(boundByLevel level: Int, of variant: VariantID?, filling callFilled: VariantID?, whosePlaceCarries fieldsOfPlace: [Property: TypeDescription], isRoot: Bool) -> DependencyTreeGenerator.CallPassingUpPlaces.LevelOnPath {
			let list = places.places.levels[level].declarationList
			let type = variant.map { instantiable(of: $0).concreteInstantiable }
			let typeFilled = callFilled.map { instantiable(of: $0).concreteInstantiable }
			if let declared = declaredByList[list]?.first(where: { $0.type == type && $0.typeFilled == typeFilled && $0.isRoot == isRoot && $0.fieldsOfPlace == fieldsOfPlace }) {
				return declared.level
			} else {
				let levelDeclarations = places.places.declarationLists[list]
				let ordered = variant.map { inDeclarationOrder(levelDeclarations, of: $0) } ?? levelDeclarations
				// A public mock's root binds what its mocked type receives from its caller's argument, and a type beneath it
				// binds a receive again (`receivesBoundAgainDeclarations(atVariant:)`): neither is a declaration of the type's
				// own, which is all `declarationsBound(by:…)` lists. Nor is what a library type hands the
				// fill of its place of what it receives itself, or of what a type in its tree receives from above it: the value
				// comes from above its call. A value the type is forwarded is its call’s own. The type has one declaration of a label,
				// so the label alone tells it, also where a mock that is called receives a value as an optional and its place holds it as the
				// type declares it.
				let levelType = (variant ?? callFilled).map(instantiable(of:))
				let receivedLabels = Set(levelType?.dependencies.filter(\.source.isReceived).map(\.property.label) ?? [])
				let forwardedLabels = Set(levelType?.dependencies.filter(\.isForwarded).map(\.property.label) ?? [])
				func isReceiveBoundAgain(_ declaration: SeamSignature.Places.Declaration) -> Bool {
					!declaration.isReboundByBuilderFunction && !declaration.isCycleParameter && !declaration.isForwarded
						&& (declaration.isFieldOfSeamParameter
							? !forwardedLabels.contains(declaration.field.property.label)
							: declaration.field.declaringType == levelType?.concreteInstantiable && receivedLabels.contains(declaration.field.property.label))
				}
				var declarations = [SeamSignature.Hole.UncarriedDeclaration]()
				var kinds = [DependencyTreeGenerator.CallPassingUpPlaces.DeclarationOnPath]()
				for declaration in ordered where !(isRoot && (declaration.isSeamParameter || declaration.isBoundFromCallersArgument)) && !isReceiveBoundAgain(declaration) {
					declarations.append(SeamSignature.Hole.UncarriedDeclaration(
						property: declaration.field.property,
						declaringType: declaration.field.declaringType,
						declarationLocation: declaration.field.declarationLocation,
						parameterTakingType: declaration.field.parameterTakingType,
						builtAfter: nil,
						reason: .other,
					))
					let isForwardedToLevelType = declaration.field.declaringType == levelType?.concreteInstantiable && forwardedLabels.contains(declaration.field.property.label)
					kinds.append(.init(
						child: declaration.child,
						isReceivedByLibraryType: declaration.isFieldOfSeamParameter && !declaration.isForwarded && !isForwardedToLevelType,
						isCarriedByPlace: fieldsOfPlace[declaration.field.property] == declaration.field.declaringType,
					))
				}
				GenerationWork.record(declarations.count, by: .listingDeclarationsOnTheWayToCalls)
				let level = DependencyTreeGenerator.CallPassingUpPlaces.LevelOnPath(declarations: declarations, kinds: kinds, number: numberOfLevels)
				numberOfLevels += 1
				declaredByList[list, default: []].append((type, typeFilled, fieldsOfPlace, isRoot, level))
				return level
			}
		}
		// Every call beneath a fill asks for what the fill's place carries.
		var fieldsCarriedByEdge = [SeamPlacesLevelID: [Property: TypeDescription]]()
		/// The fields that the place filled at `level` carries on every way to it, each with the type that declares it.
		func fieldsCarried(byPlaceFilledAt level: SeamPlacesLevelID) -> [Property: TypeDescription] {
			if let fields = fieldsCarriedByEdge[level] {
				return fields
			} else {
				var fields = [Property: TypeDescription]()
				// A place that builders of both kinds lead to can carry a value beneath one kind alone.
				if let hole = walk.filledHole(ofEdge: level), hole.waysFromOtherRoot.isEmpty {
					let labels = hole.labelsCarriedOnEveryWay
					GenerationWork.record(hole.fields.count, by: .listingDeclarationsOnTheWayToCalls)
					for field in hole.fields where labels.contains(field.property.label) {
						fields[field.property] = field.declaringType
					}
				}
				fieldsCarriedByEdge[level] = fields
				return fields
			}
		}
		/// What the levels `route`'s steps leave declare, by level, root first, as `declarationsBound(by:…)` gives them, each
		/// with reason `.other`; the seam root's parameters left out. `nil` where a level was not assembled.
		func declarations(boundAlong route: ArraySlice<SeamSiteWalkStep>, startsAtRoot: Bool) -> [DependencyTreeGenerator.CallPassingUpPlaces.LevelOnPath]? {
			guard let levels = places.levels(of: Array(route)) else { return nil }
			// The variant of each level that is a type's own: a `.property` step's, and the first of a `.fill` step's two,
			// whose second is the fill's entry.
			var variantByLevelPosition = [Int: VariantID]()
			// The call whose place each fill's entry fills.
			var callFilledByLevelPosition = [Int: VariantID]()
			var fieldsOfPlaceByLevelPosition = [Int: [Property: TypeDescription]]()
			var levelPosition = 0
			for step in route {
				switch step.kind {
				case .property:
					variantByLevelPosition[levelPosition] = step.level.variant
					levelPosition += 1
				case .fill:
					variantByLevelPosition[levelPosition] = step.level.variant
					callFilledByLevelPosition[levelPosition + 1] = step.level.variant
					fieldsOfPlaceByLevelPosition[levelPosition + 1] = fieldsCarried(byPlaceFilledAt: step.level)
					levelPosition += 2
				case .filled:
					break
				}
			}
			return levels.enumerated().map { position, level in
				var levelOnPath = declarations(boundByLevel: level, of: variantByLevelPosition[position], filling: callFilledByLevelPosition[position], whosePlaceCarries: fieldsOfPlaceByLevelPosition[position, default: [:]], isRoot: startsAtRoot && position == 0)
				levelOnPath.level = places.places.levels[level]
				levelOnPath.levelIndex = level
				return levelOnPath
			}
		}

		/// Leaves in `pathDeclarations`, by level, root first, the nearest declaration of each label. A fill in the tree of a mock
		/// that is called reads that one, and a type further out that hands its own on would hide that the nearest isn't handed.
		func keepOnlyNearest(of pathDeclarations: inout [DependencyTreeGenerator.CallPassingUpPlaces.LevelOnPath]) {
			var labelsDeclaredNearer = Set<String>()
			for level in pathDeclarations.indices.reversed() {
				pathDeclarations[level].level = nil
				pathDeclarations[level].levelIndex = nil
				let declarations = pathDeclarations[level].declarations
				GenerationWork.record(declarations.count, by: .presentingPassedUpPlaces)
				let nearest = declarations.filter { !labelsDeclaredNearer.contains($0.property.label) }
				// Of a list that keeps all it holds, other calls read the same.
				if nearest.count < declarations.count {
					pathDeclarations[level] = DependencyTreeGenerator.CallPassingUpPlaces.LevelOnPath(declarations: nearest)
				}
				labelsDeclaredNearer.formUnion(nearest.lazy.map(\.property.label))
			}
		}

		/// What the types `route`'s steps leave declare themselves, root first, as `declarationsBound(by:…)` gives them, each
		/// with reason `.other`: for a path inside a fill whose levels lead to no place, which the graph does not assemble.
		/// A `.fill` step leaves the seam call's leaf, then the fill, which declares the declarations its place's path does
		/// not carry and the fields it binds from the place's struct; a `.filled` step declares nothing, since the step after
		/// it leaves the fulfiller. `nil` where the walk knows no hole of a fill.
		func typeDeclarations(along route: ArraySlice<SeamSiteWalkStep>) -> [SeamSignature.Hole.UncarriedDeclaration]? {
			var declarations = [SeamSignature.Hole.UncarriedDeclaration]()
			for step in route {
				switch step.kind {
				case .property, .fill:
					let built = instantiable(of: step.level.variant)
					for dependency in built.dependencies {
						switch dependency.source {
						case .instantiated, .aliased, .forwarded:
							declarations.append(SeamSignature.Hole.UncarriedDeclaration(
								property: dependency.property,
								declaringType: built.concreteInstantiable,
								declarationLocation: dependency.declarationLocation,
								builtAfter: nil,
								reason: .other,
							))
						case .received:
							continue
						}
					}
					guard case .fill = step.kind else { continue }
					guard let filledHole = walk.filledHole(ofEdge: step.level) else { return nil }
					// A fill binds every field from its struct but one bound from a deferred parameter, which it reads from the
					// caller's scope, unless the place is passed up from a seam the filled seam calls
					// (`ScopeGenerator.structBindings(ofFillOf:…)`).
					let readsDeferredFieldsFromStruct = filledHole.innerSeamType != nil
					let declaredByFill = filledHole.uncarriedDeclarations.map { ($0.property, $0.declaringType, $0.declarationLocation, $0.parameterTakingType) }
						+ filledHole.fields.filter { readsDeferredFieldsFromStruct || !$0.isDeferredParameter }.map { ($0.property, $0.declaringType, $0.declarationLocation, $0.parameterTakingType) }
					for declaration in declaredByFill {
						declarations.append(SeamSignature.Hole.UncarriedDeclaration(
							property: declaration.0,
							declaringType: declaration.1,
							declarationLocation: declaration.2,
							parameterTakingType: declaration.3,
							builtAfter: nil,
							reason: .other,
						))
					}
				case .filled:
					continue
				}
			}
			return declarations
		}

		// Each call's fills, the edges of its declaration that are fills, in the order the tree's walk of the fills' trees
		// visits them (`withFillsSortedByDeclarationLocations`): by their places' declarations, never by their labels.
		var fillRankByLevel = [SeamPlacesLevelID: Int]()
		func fillRank(of level: SeamPlacesLevelID) -> Int {
			if let rank = fillRankByLevel[level] {
				return rank
			}
			let declaration = world.declaration(of: level.variant)
			let fillEdges = world.edgeFacts(from: declaration).enumerated().compactMap { index, edge in
				edge.isFill ? SeamPlacesLevelID(variant: level.variant, edge: Int32(index)) : nil
			}
			let locations = fillEdges.map { walk.filledHole(ofEdge: $0)?.declarationLocations ?? [] }
			let sorted = fillEdges.indices.sorted { first, second in
				for (firstLocation, secondLocation) in zip(locations[first], locations[second]) where firstLocation != secondLocation {
					return Dependency.DeclarationLocation.precedesInSourceOrder(firstLocation, secondLocation)
				}
				return locations[first].count == locations[second].count ? first < second : locations[first].count < locations[second].count
			}
			// A fill takes the edge of the fill at its sorted position, among the fill edges only, as the tree swaps fills
			// among the positions fills hold.
			for (position, sortedIndex) in sorted.enumerated() {
				fillRankByLevel[fillEdges[sortedIndex]] = Int(fillEdges[position].edge)
			}
			return fillRankByLevel[level] ?? Int(level.edge)
		}

		// What the calls inside each fill that pass that fill on hide from it, by the world's fill, in the order the tree's
		// walk of the fills' trees meets the calls (`hiddenByReenteringCalls(ofFills:)`).
		let orderedReentries = reentries.map { reentry in
			(reentry: reentry, order: reentry.route.map { step -> Int in
				if case .fill = step.kind {
					fillRank(of: step.level)
				} else {
					Int(step.level.edge)
				}
			})
		}.sorted { $0.order.lexicographicallyPrecedes($1.order) }.map(\.reentry)
		// By call and place, what the types on the way to the place are forwarded.
		var forwardedByPlace = [ForwardedToPlace: [SeamSignature.Hole.UncarriedDeclaration]]()
		/// What the types from the one that `call` builds to `hole`, a place of that call, are forwarded, but for what
		/// `hole` tells of itself: a type leaves out what it’s forwarded where a `@Sendable` function stands before its place.
		/// Without `call`, what the types beneath the one that the call builds are.
		func valuesForwarded(leadingTo hole: SeamSignature.Hole, ofCallOf call: DeclarationID?) -> [SeamSignature.Hole.UncarriedDeclaration] {
			let key = ForwardedToPlace(call: call, hole: hole.identity)
			if let known = forwardedByPlace[key] {
				return known
			} else {
				let typesToPlace = [call.map { world.graph.nodes[Int($0)].scope.instantiable }].compactMap(\.self) + hole.typesToOwner.compactMap { instantiables[$0.type] }
				GenerationWork.record(typesToPlace.count, by: .gatheringHiddenValuesOfFills)
				var forwarded = typesToPlace.flatMap { Self.forwardedDeclarations(of: $0, countedBy: .gatheringHiddenValuesOfFills) }
				if !forwarded.isEmpty {
					let labelsTold = Set(hole.fields.filter { !$0.isSeamParameter }.map(\.property.label) + hole.uncarriedDeclarations.map(\.property.label))
					forwarded.removeAll { labelsTold.contains($0.property.label) }
				}
				forwardedByPlace[key] = forwarded
				return forwarded
			}
		}
		/// What a call that enters fills again hides from each of them: what the path to it from the root of the fill that holds
		/// it declares, the first of each label, and that fill's place.
		struct PathToReenteringCall {
			let hole: SeamSignature.Hole
			let callProperty: Property
			let calledSeam: TypeDescription
			/// The type whose scope makes the call. The fill's root declares what is on every path, so a call that is the root itself
			/// has no scope above it, and this is `nil`.
			let callingType: TypeDescription?
			let declarations: [SeamSignature.Hole.UncarriedDeclaration]
			/// What the types on the way to each place that a fill of the path fills are forwarded (`valuesForwarded(leadingTo:ofCallOf:)`).
			let forwardedToPlaces: [SeamSignature.Hole.UncarriedDeclaration]
			/// Whether the call is, or stands inside, a `@Sendable` function that the fill opens.
			let isBehindSendableFunction: Bool
		}
		// In a library type whose N fills each build it again, the N³ or more routes to such calls lead through N paths: each
		// path is read once, and hidden from each fill once, where a copy for each route grew with the routes times the fills.
		var paths = [PathToReenteringCall]()
		var pathByKey = [[Int]: Int]()
		/// The path in `reentry`'s route from the root of the fill at `fillPosition`, which fills `hole`, to its call, the one
		/// `callProperty` builds, by its position in `paths`, or `nil` where the facts do not give the path.
		func path(of reentry: MetReentry, under callProperty: Property, fromFillAt fillPosition: Int, filling hole: SeamSignature.Hole) -> Int? {
			let callStep = reentry.route.count - 1
			let hasScopeAbove = callStep > fillPosition + 1
			let pathRoute = hasScopeAbove ? reentry.route[(fillPosition + 2)...] : []
			let levels = places.levels(of: Array(pathRoute))
			// The types on the path and the lists of their levels tell what it declares, and where a level was not assembled, the
			// steps do.
			var key = [Int(reentry.call), Int(bitPattern: hole.identity), hasScopeAbove ? Int(world.declaration(of: reentry.route[callStep - 1].callee)) : -1, pathRoute.count]
			let isBehindSendableFunction = reentry.route[(fillPosition + 1)...].contains(where: \.opensSendableFunction)
			key.append(isBehindSendableFunction ? 1 : 0)
			if let levels {
				key += pathRoute.map { Int(world.declaration(of: $0.level.variant)) }
				key += levels.map { places.places.levels[$0].declarationList }
			} else {
				key += pathRoute.flatMap { [Int($0.level.variant), Int($0.level.edge)] }
				key.append(-1)
			}
			var forwardedToPlaces = [SeamSignature.Hole.UncarriedDeclaration]()
			for step in reentry.route[fillPosition...] {
				guard case .fill = step.kind, let filledHole = walk.filledHole(ofEdge: step.level) else { continue }
				let forwarded = valuesForwarded(leadingTo: filledHole, ofCallOf: nil)
				if !forwarded.isEmpty {
					key.append(Int(bitPattern: filledHole.identity))
					forwardedToPlaces += forwarded
				}
			}
			if let known = pathByKey[key] {
				return known
			} else {
				var declarationsOnPath = [SeamSignature.Hole.UncarriedDeclaration]()
				if hasScopeAbove {
					guard let bound = declarations(boundAlong: pathRoute, startsAtRoot: false) ?? typeDeclarations(along: pathRoute).map({ [.init(declarations: $0)] }) else { return nil }
					var labels = Set<String>()
					declarationsOnPath = bound.flatMap(\.declarations).filter { labels.insert($0.property.label).inserted }
				}
				pathByKey[key] = paths.count
				paths.append(PathToReenteringCall(
					hole: hole,
					callProperty: callProperty,
					calledSeam: world.graph.nodes[Int(reentry.call)].scope.instantiable.concreteInstantiable,
					callingType: hasScopeAbove ? instantiable(of: reentry.route[callStep - 1].callee).concreteInstantiable : nil,
					declarations: declarationsOnPath,
					forwardedToPlaces: forwardedToPlaces,
					isBehindSendableFunction: isBehindSendableFunction,
				))
				return paths.count - 1
			}
		}
		/// Where what is hidden from a fill is read from: the holes that calls pass the fill for, and the paths to those calls, by
		/// their position in `paths`, each once in the order the calls are met.
		struct SourcesOfHidden {
			private(set) var holes = [(hole: SeamSignature.Hole, forwarded: [SeamSignature.Hole.UncarriedDeclaration])]()
			private(set) var paths = [Int]()
			/// The paths to calls that pass the fill for a place of another library type than the one it fills.
			private(set) var pathsToOtherPlaces = [Int]()
			private var holesAdded = Set<ObjectIdentifier>()
			private var pathsAdded = Set<Int>()
			private var pathsToOtherPlacesAdded = Set<Int>()

			/// Adds `hole`, a place that a call passes the fill for, with what the types on the way to it are forwarded.
			mutating func add(_ hole: SeamSignature.Hole, forwarded: @autoclosure () -> [SeamSignature.Hole.UncarriedDeclaration]) {
				if holesAdded.insert(hole.identity).inserted {
					holes.append((hole, forwarded()))
				}
			}

			mutating func add(pathAt path: Int) {
				if pathsAdded.insert(path).inserted {
					paths.append(path)
				}
			}

			mutating func add(pathToOtherPlaceAt path: Int) {
				if pathsToOtherPlacesAdded.insert(path).inserted {
					pathsToOtherPlaces.append(path)
				}
			}
		}
		var sourcesByFill = [Int32: SourcesOfHidden]()
		for reentry in orderedReentries {
			let callProperty = world.graph.nodes[Int(reentry.call)].property
			var pathByFillPosition = [Int: Int]()
			for (reusedFill, reenteredHole) in reentry.reused {
				// The fill of the reused fill's own call that holds the reentering call, which may be the reused fill or another
				// fill of that call: the tree hides from the reused fill what the path from the holding fill's root declares,
				// naming the holding fill's place (`hiddenByReenteringCalls(ofFills:)`).
				let reusedEdge = world.fills[Int(reusedFill)].edge
				guard let fillPosition = reentry.route.lastIndex(where: { step in
					guard case .fill = step.kind else { return false }
					let declaration = world.declaration(of: step.level.variant)
					let edgeOffset = Int32(world.graph.edgeOffset(of: Int(declaration)))
					return reusedEdge >= edgeOffset && reusedEdge < edgeOffset + Int32(world.edgeFacts(from: declaration).count)
				}), let pathHole = walk.filledHole(ofEdge: reentry.route[fillPosition].level) else { continue }
				// Behind plain builders alone, the levels on each way hand its values on.
				guard !reentry.leadsThroughScopeVisitedBefore || reentry.route[(fillPosition + 1)...].contains(where: \.opensSendableFunction) else { continue }
				if let reenteredHole {
					sourcesByFill[reusedFill, default: SourcesOfHidden()].add(reenteredHole, forwarded: valuesForwarded(leadingTo: reenteredHole, ofCallOf: reentry.call))
				}
				guard let callProperty else { continue }
				guard let path = pathByFillPosition[fillPosition] ?? path(of: reentry, under: callProperty, fromFillAt: fillPosition, filling: pathHole) else { return nil }
				pathByFillPosition[fillPosition] = path
				if let reenteredHole, let filledHole = walk.place(ofFill: reusedFill), filledHole.scopeSeamType != reenteredHole.scopeSeamType {
					sourcesByFill[reusedFill, default: SourcesOfHidden()].add(pathToOtherPlaceAt: path)
				} else {
					sourcesByFill[reusedFill, default: SourcesOfHidden()].add(pathAt: path)
				}
			}
		}
		// Fills with the same sources share what is hidden from them: one fill inside each of the others, and of what the paths
		// declare, every fill of a call.
		var hiddenFromFills = [DependencyTreeGenerator.FillReentryHidings()]
		var hiddenBySources = [[Int]: Int]()
		var hiddenOnPathsByPaths = [[Int]: DependencyTreeGenerator.FillReentryHidings]()
		var hiddenByFill = [Int32: Int]()
		/// The position in `hiddenFromFills` of what is hidden from `fill`: the first, which holds nothing, where no call enters it
		/// again.
		func hiddenPosition(ofFill fill: Int32) -> Int {
			if let known = hiddenByFill[fill] {
				return known
			} else {
				let position: Int
				if let sources = sourcesByFill[fill] {
					let pathsKey = sources.paths + [-1] + sources.pathsToOtherPlaces
					let key = pathsKey + [-1] + sources.holes.map { Int(bitPattern: $0.hole.identity) }
					if let known = hiddenBySources[key] {
						position = known
					} else {
						position = hiddenFromFills.count
						hiddenBySources[key] = position
						var hidden = hiddenOnPathsByPaths[pathsKey] ?? hiddenOnPaths(sources.paths.map { (paths[$0], true) } + sources.pathsToOtherPlaces.map { (paths[$0], false) })
						hiddenOnPathsByPaths[pathsKey] = hidden
						for (hole, forwarded) in sources.holes {
							GenerationWork.record(hole.uncarriedDeclarations.count + hole.fields.count, by: .gatheringHiddenValuesOfFills)
							for declaration in hole.uncarriedDeclarations {
								hidden.calledCopyDeclarations[declaration.property.label, default: []].append(declaration)
							}
							// A field bound from a parameter of the seam is the caller's own.
							for field in hole.fields where !field.isSeamParameter {
								hidden.fieldsOfReenteringCalls[field.property.label, default: []].append(SeamSignature.Hole.UncarriedDeclaration(
									property: field.property,
									declaringType: field.declaringType,
									declarationLocation: field.declarationLocation,
									parameterTakingType: field.parameterTakingType,
									builtAfter: nil,
									reason: .other,
								))
							}
							for declaration in forwarded {
								hidden.fieldsOfReenteringCalls[declaration.property.label, default: []].append(declaration)
							}
						}
						hiddenFromFills.append(hidden)
					}
				} else {
					position = 0
				}
				hiddenByFill[fill] = position
				return position
			}
		}
		/// What the calls at the ends of `paths` hide from the fills they enter again, but for what the holes they pass them for
		/// leave uncarried. Each path comes with whether its call passes them for the place they fill.
		func hiddenOnPaths(_ paths: [(path: PathToReenteringCall, leadsToOwnPlace: Bool)]) -> DependencyTreeGenerator.FillReentryHidings {
			var hidden = DependencyTreeGenerator.FillReentryHidings()
			GenerationWork.record(paths.reduce(0) { $0 + $1.path.declarations.count + $1.path.forwardedToPlaces.count + $1.path.hole.fields.count }, by: .gatheringHiddenValuesOfFills)
			for (path, leadsToOwnPlace) in paths {
				if !leadsToOwnPlace {
					for declaration in path.declarations {
						hidden.declarationsOnPathsToOtherPlaces[declaration.property.label, default: []].append(declaration)
					}
				} else if let callingType = path.callingType {
					let call = DependencyTreeGenerator.DeclarationOnPathToReenteringCall.Call(pathHole: path.hole, callingType: callingType, callProperty: path.callProperty, calledSeam: path.calledSeam, isMadeByFill: false)
					for declaration in path.declarations {
						hidden.pathDeclarations[declaration.property.label, default: []].append(DependencyTreeGenerator.DeclarationOnPathToReenteringCall(declaration: .init(declaration), isHandedOn: false, isReceived: false, call: call, canBeDeclaredBeforeCall: false))
					}
				}
				for declaration in path.forwardedToPlaces {
					hidden.fieldsOfReenteringCalls[declaration.property.label, default: []].append(declaration)
				}
				hidden.add(declarationsOutsideReenteringPlace: path.hole.uncarriedDeclarations)
				// A field bound from a parameter of the seam is the caller's own, which the call hands the seam opened again too.
				for field in path.hole.fields where !field.isSeamParameter {
					hidden.labelsOfReenteringPlacesNotHandedOn.insert(field.property.label)
					hidden.fieldsOfReenteringPlaces[field.property.label, default: []].append(SeamSignature.Hole.FieldOfReenteringPlace(field: field, reenteringPlace: SeamSignature.Hole.UncarriedDeclaration.PresentedPlace(path.hole), callProperty: path.callProperty, calledSeam: path.calledSeam, isBehindSendableFunction: path.isBehindSendableFunction))
					if path.isBehindSendableFunction {
						hidden.labelsOfFieldsBehindSendableFunctions.insert(field.property.label)
					}
				}
			}
			return hidden
		}

		// The calls in the order the tree's walk meets them: each scope's children in the order it lists them, a call
		// before what its fills build.
		let orderedCalls = calls.sorted { first, second in
			first.route.map(\.level.edge).lexicographicallyPrecedes(second.route.map(\.level.edge))
		}
		// What a call beneath a place left `nil` passes up is never built, so no declaration on the way to it is one that a caller’s
		// fill could miss.
		var casesLeftNil = [TypeDescription: Set<String>]()
		for place in world.placesLeftNil {
			casesLeftNil[place.calledType, default: []].insert(place.fillCaseKey)
		}
		func isLeftNil(_ step: SeamSiteWalkStep) -> Bool {
			guard case .fill = step.kind, let hole = walk.filledHole(ofEdge: step.level) else { return false }
			return casesLeftNil[instantiable(of: step.level.variant).concreteInstantiable]?.contains(hole.fillCaseKey) == true
		}
		var reentryMemo = givenWalk.reentryMemo
		var passingUp = [DependencyTreeGenerator.CallPassingUpPlaces]()
		var labelsCarriedByFills = SeamSiteWalk.LabelsCarriedByFills()
		for met in orderedCalls {
			let node = world.graph.nodes[Int(met.call)]
			var typesToCall = [SeamSignature.Hole.PathType]()
			var route = [SeamSignature.Hole.DeclaredProperty]()
			for step in met.route {
				switch step.kind {
				case .property:
					let built = instantiable(of: step.callee)
					typesToCall.append(SeamSignature.Hole.PathType(type: built.concreteInstantiable, moduleName: built.moduleName))
					guard let property = target(of: step.level).property else { return nil }
					let declaring = instantiable(of: step.level.variant)
					route.append(SeamSignature.Hole.DeclaredProperty(
						property: property,
						declaringType: declaring.concreteInstantiable,
						declarationLocation: declaring.dependencies.first { $0.property == property }?.declarationLocation,
					))
				case .fill:
					guard let filledHole = walk.filledHole(ofEdge: step.level),
					      places.fillKeyByEdge[Int32(world.graph.edgeOffset(of: Int(world.declaration(of: step.level.variant)))) + step.level.edge] != nil
					else { return nil }
					typesToCall += filledHole.typesToOwner
					route += filledHole.declaredPathBeforePropertyInItsFill
				case .filled:
					guard let filledHole = walk.filledHole(ofEdge: step.level) else { return nil }
					let built = instantiable(of: step.callee)
					typesToCall.append(SeamSignature.Hole.PathType(type: built.concreteInstantiable, moduleName: built.moduleName))
					route.append(SeamSignature.Hole.DeclaredProperty(property: filledHole.property, declaringType: filledHole.ownerType, declarationLocation: filledHole.declarationLocation))
				}
			}
			guard var pathDeclarations = declarations(boundAlong: met.route[...], startsAtRoot: true) else { return nil }
			let isPublicMockCall = node.scope.publicMockCall != nil
			if isPublicMockCall {
				keepOnlyNearest(of: &pathDeclarations)
			}

			// The fills around the call, outermost first, each with what the scopes from its root down to the call declare
			// (`FillContext.declaring(by:)`): a scope's bindings, and a fill nested inside it the property it builds and the
			// fields of its hole it binds by value.
			var fillContexts = [DependencyTreeGenerator.FillContext]()
			var declaredBeneath = Set<String>()
			for step in met.route.reversed() {
				switch step.kind {
				case let .fill(fill, _):
					guard let filledHole = walk.filledHole(ofEdge: step.level) else { return nil }
					let hidden = hiddenPosition(ofFill: fill)
					fillContexts.append(DependencyTreeGenerator.FillContext(hidden: hiddenFromFills[hidden], fillHole: filledHole, declaredLabels: declaredBeneath, labelsCarried: labelsCarriedByFills.labels(ofFillsBuildingTheSameAs: fill, filling: filledHole, on: walk), hiddenPosition: hidden))
					for property in ScopeGenerator.propertiesBeingBuilt(byFillOf: filledHole) {
						declaredBeneath.insert(property.label)
					}
					for field in filledHole.fields where !field.isDeferredParameter {
						declaredBeneath.insert(field.property.label)
					}
				case .property, .filled:
					for binding in world.worldBindings(of: Int(world.declaration(of: step.callee))) {
						declaredBeneath.insert(world.labelTexts[Int(binding.label)])
					}
				}
			}
			fillContexts.reverse()

			// The scopes on the path that a cycle closes on, each with the path's declarations bound above its function.
			var closedOnScopes = [DependencyTreeGenerator.CallPassingUpPlaces.ClosedOnScope]()
			// How many levels the steps before each step leave, then how many all do (`declarations(boundAlong:startsAtRoot:)`).
			var levelCountsBeforeSteps = [0]
			for step in met.route {
				let levelCount = switch step.kind {
				case .property: 1
				case .fill: 2
				case .filled: 0
				}
				levelCountsBeforeSteps.append(levelCountsBeforeSteps[levelCountsBeforeSteps.count - 1] + levelCount)
			}
			for scope in places.scopesClosedOn(along: met.route, endingAt: met.route.last?.callee ?? view.rootVariant, handingOn: node.scope.holeArguments.compactMap { $0.passedUpHole.map(SeamLevelsOfSteps.DeclaredPlace.init) }, memo: &reentryMemo) {
				closedOnScopes.append(DependencyTreeGenerator.CallPassingUpPlaces.ClosedOnScope(
					declarationsBetween: scope.declarationsBetween,
					builtType: scope.builtType,
					declaringType: scope.declaringDeclaration >= 0 ? world.graph.nodes[Int(scope.declaringDeclaration)].scope.instantiable.concreteInstantiable : seamType,
					firstLevelInside: levelCountsBeforeSteps[scope.frame],
					handedThroughFill: scope.handedThroughFill,
					leavingNil: scope.leavingNil,
				))
			}

			// What a library that fills a place on the path, and is filled itself, is forwarded: the case of its level that leads
			// on (`SeamDeclarationGraph.FulfillingCall`) carries it, unless a `@Sendable` function follows. Of each label only the
			// nearest declaration on the path, which the type built inline reads.
			var handedOn = [DependencyTreeGenerator.CallPassingUpPlaces.HandedOn]()
			if fulfillersHaveLevels {
				var forwarded = [DependencyTreeGenerator.CallPassingUpPlaces.HandedOn]()
				var stepAfter: SeamSiteWalkStep?
				for step in met.route.reversed() {
					if step.kind == .filled, case .fill = stepAfter?.kind {
						let library = instantiable(of: step.callee)
						for dependency in library.dependencies where dependency.source == .forwarded {
							forwarded.append(DependencyTreeGenerator.CallPassingUpPlaces.HandedOn(dependency: dependency, library: library))
						}
					}
					guard !step.opensSendableFunction else { break }
					stepAfter = step
				}
				if !forwarded.isEmpty {
					let nearestByLabel = Dictionary(pathDeclarations.lazy.flatMap(\.declarations).map { ($0.property.label, $0) }, uniquingKeysWith: { _, nearer in nearer })
					var labelsHandedOn = Set<String>()
					for value in forwarded {
						let property = value.dependency.property
						guard let nearest = nearestByLabel[property.label],
						      nearest.property == property,
						      nearest.declaringType == value.library.concreteInstantiable,
						      labelsHandedOn.insert(property.label).inserted
						else { continue }
						handedOn.append(value)
					}
					GenerationWork.record(pathDeclarations.reduce(0) { $0 + $1.declarations.count } + forwarded.count, by: .presentingPassedUpPlaces)
				}
			}

			// What a library type binds around its place is handed on, by the level that the caller’s own code makes of it for the
			// fill, up to the next `@Sendable` function. A level hands on each of its type’s values, those that the type declares
			// after the place too.
			var areLevelsHandedOn = [Bool]()
			// A fill whose function is `@Sendable` gets no such level, but takes what its place carries, and hands that on.
			var areFieldsOfPlacesHandedOn = [Bool]()
			var isBeforeFurtherSendableFunction = false
			if isPublicMockCall {
				GenerationWork.record(met.route.count, by: .presentingPassedUpPlaces)
			}
			var isBeforeSendableFunction = false
			for step in met.route.reversed() {
				switch step.kind {
				case .property:
					// Each type on the way to a mock's call hands the next one what it declares, but not the called mock.
					areLevelsHandedOn.append(isPublicMockCall && !areLevelsHandedOn.isEmpty && !isBeforeSendableFunction)
					areFieldsOfPlacesHandedOn.append(false)
				case .fill:
					areLevelsHandedOn += [!isBeforeSendableFunction, !isBeforeSendableFunction]
					areFieldsOfPlacesHandedOn += [!isPublicMockCall && !isBeforeFurtherSendableFunction, false]
				case .filled:
					// The function of a place that is itself a `Sendable` builder is called later, with no value of the place’s.
					isBeforeFurtherSendableFunction = isBeforeSendableFunction || walk.filledHole(ofEdge: step.level)?.property.propertyType.isSendable != false
				}
				isBeforeSendableFunction = isBeforeSendableFunction || step.opensSendableFunction
			}
			areLevelsHandedOn.reverse()
			areFieldsOfPlacesHandedOn.reverse()

			let forwardedToCall = forwardedDeclarations(of: node.scope.instantiable, countedBy: .listingDeclarationsOnTheWayToCalls)

			passingUp.append(DependencyTreeGenerator.CallPassingUpPlaces(
				innerSeamType: node.scope.instantiable.concreteInstantiable,
				isPublicMockCall: isPublicMockCall,
				passedUpHoles: node.scope.holeArguments.compactMap(\.passedUpHole),
				calledBuilders: node.scope.calledBuilders,
				typesToCall: typesToCall,
				route: route,
				pathDeclarations: pathDeclarations,
				areLevelsHandedOn: areLevelsHandedOn,
				areFieldsOfPlacesHandedOn: areFieldsOfPlacesHandedOn,
				forwardedToCall: forwardedToCall,
				isBeneathPlaceLeftNil: !casesLeftNil.isEmpty && met.route.contains(where: isLeftNil),
				isInSendableFunction: met.route.last?.isInSendableFunction ?? false,
				fillContexts: fillContexts,
				closedOnScopes: closedOnScopes,
				handedOn: handedOn,
			))
		}
		return passingUp
	}

	/// A place of a call, or of any call that takes it.
	private struct ForwardedToPlace: Hashable {
		let call: DeclarationID?
		let hole: ObjectIdentifier
	}

	/// What a call of `calledType` forwards it.
	private static func forwardedDeclarations(of calledType: Instantiable, countedBy step: GenerationWork.Step) -> [SeamSignature.Hole.UncarriedDeclaration] {
		let forwarded = calledType.dependencies.filter(\.isForwarded).map { dependency in
			SeamSignature.Hole.UncarriedDeclaration(
				property: dependency.property,
				declaringType: calledType.concreteInstantiable,
				declarationLocation: dependency.declarationLocation,
				builtAfter: nil,
				reason: .other,
			)
		}
		GenerationWork.record(forwarded.count, by: step)
		return forwarded
	}
}

extension ConstructionScope.HoleArgument {
	/// Whether the call passes the place up rather than filling it.
	var passesUp: Bool {
		passedUpHole != nil
	}

	/// The place the call passes up, `nil` for one it fills.
	var passedUpHole: SeamSignature.Hole? {
		switch self {
		case let .passUp(hole):
			hole
		case .fill:
			nil
		}
	}
}
