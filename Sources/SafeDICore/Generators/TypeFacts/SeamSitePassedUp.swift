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
	/// - Parameter givenWalk: The seam's walk, not yet stepped (`SeamSiteWalk(view:foldedBuildsInLine:)`).
	/// - Parameter fulfillersHaveLevels: Whether a library that fills a place and is filled itself has a level of its own.
	static func callsPassingUpPlaces(of places: SeamAssembledPlaces, view: SeamFactsView, walk givenWalk: SeamSiteWalk, seamType: TypeDescription, fulfillersHaveLevels: Bool) -> [DependencyTreeGenerator.CallPassingUpPlaces]? {
		let world = view.world
		var walk = givenWalk
		struct MetCall {
			let call: DeclarationID
			let route: [SeamSiteWalkStep]
		}
		struct MetReentry {
			let call: DeclarationID
			let reusedFill: Int32
			let reenteredHole: SeamSignature.Hole?
			let route: [SeamSiteWalkStep]
		}
		var calls = [MetCall]()
		var reentries = [MetReentry]()
		while let event = walk.next() {
			switch event {
			case let .call(call):
				guard world.graph.nodes[Int(call)].scope.holeArguments.contains(where: \.passesUp) else { break }
				calls.append(MetCall(call: call, route: walk.route))
			case let .reenteringCall(call, reusedFill):
				reentries.append(MetReentry(call: call, reusedFill: reusedFill, reenteredHole: walk.reenteredHole, route: walk.route))
			case .place, .enter, .leave, .visitedBefore:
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
		// By list of declarations, what the last level with it declares: each call beneath one type leaves it by a level of its
		// own with the type's one list.
		var declaredByList = [Int: (variant: VariantID?, isRoot: Bool, declarations: [SeamSignature.Hole.UncarriedDeclaration])]()
		func declarations(boundByLevel level: Int, of variant: VariantID?, isRoot: Bool) -> [SeamSignature.Hole.UncarriedDeclaration] {
			let list = places.places.levels[level].declarationList
			if let declared = declaredByList[list], declared.variant == variant, declared.isRoot == isRoot {
				return declared.declarations
			} else {
				let levelDeclarations = places.places.declarationLists[list]
				let ordered = variant.map { inDeclarationOrder(levelDeclarations, of: $0) } ?? levelDeclarations
				// A public mock's root binds what its mocked type receives from its caller's argument, and a type beneath it
				// binds a receive again (`receivesBoundAgainDeclarations(atVariant:)`): neither is a declaration of the type's
				// own, which is all `declarationsBound(by:…)` lists.
				let levelType = variant.map(instantiable(of:))
				let receivedProperties = Set(levelType?.dependencies.filter(\.source.isReceived).map(\.property) ?? [])
				func isReceiveBoundAgain(_ declaration: SeamSignature.Places.Declaration) -> Bool {
					!declaration.isReboundByBuilderFunction && !declaration.isCycleParameter && !declaration.isForwarded
						&& declaration.field.declaringType == levelType?.concreteInstantiable
						&& receivedProperties.contains(declaration.field.property)
				}
				var declarations = [SeamSignature.Hole.UncarriedDeclaration]()
				for declaration in ordered where !(isRoot && (declaration.isSeamParameter || declaration.isBoundFromCallersArgument)) && !isReceiveBoundAgain(declaration) {
					declarations.append(SeamSignature.Hole.UncarriedDeclaration(
						property: declaration.field.property,
						declaringType: declaration.field.declaringType,
						declarationLocation: declaration.field.declarationLocation,
						parameterTakingType: declaration.field.parameterTakingType,
						builtAfter: nil,
						reason: .other,
					))
				}
				declaredByList[list] = (variant, isRoot, declarations)
				return declarations
			}
		}
		/// What a route's levels declare: `declarations`, root first, and how many of them the levels before each of its steps
		/// declare, then how many all do.
		struct DeclaredAlongRoute {
			var declarations = [SeamSignature.Hole.UncarriedDeclaration]()
			var countsBeforeSteps = [0]
		}
		/// One level of a route, as far as what it declares goes: its list of declarations, and the type that they are of.
		struct DeclaringLevel: Equatable {
			let list: Int
			let variant: VariantID?
		}
		// What the last route declares. The calls that one type makes come one after another, and each leaves the type by a level
		// with the type’s one list, so they share it.
		var declaredAlongLastRoute: (levels: [DeclaringLevel], startsAtRoot: Bool, declared: DeclaredAlongRoute)?
		/// What the levels `route`'s steps leave declare, root first, as `declarationsBound(by:…)` gives them, each with
		/// reason `.other`; the seam root's parameters left out. `nil` where a level was not assembled.
		func declaredAlong(_ route: ArraySlice<SeamSiteWalkStep>, startsAtRoot: Bool) -> DeclaredAlongRoute? {
			guard let levels = places.levels(of: Array(route)) else { return nil }
			var levelCounts = [Int]()
			// The variant of each level that is a type's own: a `.property` step's, and the first of a `.fill` step's two,
			// whose second is the fill's entry.
			var declaringLevels = [DeclaringLevel]()
			for step in route {
				let levelsOfStep = levels[declaringLevels.count...]
				switch step.kind {
				case .property:
					levelCounts.append(1)
				case .fill:
					levelCounts.append(2)
				case .filled:
					levelCounts.append(0)
				}
				for (position, level) in levelsOfStep.prefix(levelCounts[levelCounts.count - 1]).enumerated() {
					declaringLevels.append(DeclaringLevel(list: places.places.levels[level].declarationList, variant: position == 0 ? step.level.variant : nil))
				}
			}
			if let last = declaredAlongLastRoute, last.startsAtRoot == startsAtRoot, last.levels == declaringLevels {
				return last.declared
			} else {
				var declared = DeclaredAlongRoute()
				var position = 0
				for levelCount in levelCounts {
					for level in levels[position..<(position + levelCount)] {
						declared.declarations += declarations(boundByLevel: level, of: declaringLevels[position].variant, isRoot: startsAtRoot && position == 0)
						position += 1
					}
					declared.countsBeforeSteps.append(declared.declarations.count)
				}
				declaredAlongLastRoute = (declaringLevels, startsAtRoot, declared)
				return declared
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
		let orderedReentries = reentries.sorted { first, second in
			first.route.map { step -> Int in
				if case .fill = step.kind {
					fillRank(of: step.level)
				} else {
					Int(step.level.edge)
				}
			}.lexicographicallyPrecedes(second.route.map { step -> Int in
				if case .fill = step.kind {
					fillRank(of: step.level)
				} else {
					Int(step.level.edge)
				}
			})
		}
		var hiddenByFill = [Int32: DependencyTreeGenerator.FillReentryHidings]()
		for reentry in orderedReentries {
			// The fill of the reused fill's own call that holds the reentering call, which may be the reused fill or another
			// fill of that call: the tree hides from the reused fill what the path from the holding fill's root declares,
			// naming the holding fill's place (`hiddenByReenteringCalls(ofFills:)`).
			let reusedEdge = world.fills[Int(reentry.reusedFill)].edge
			guard let fillPosition = reentry.route.lastIndex(where: { step in
				guard case .fill = step.kind else { return false }
				let declaration = world.declaration(of: step.level.variant)
				let edgeOffset = Int32(world.graph.edgeOffset(of: Int(declaration)))
				return reusedEdge >= edgeOffset && reusedEdge < edgeOffset + Int32(world.edgeFacts(from: declaration).count)
			}), let pathHole = walk.filledHole(ofEdge: reentry.route[fillPosition].level) else { continue }
			var hidden = hiddenByFill.removeValue(forKey: reentry.reusedFill) ?? DependencyTreeGenerator.FillReentryHidings()
			for declaration in reentry.reenteredHole?.uncarriedDeclarations ?? [] {
				hidden.calledCopyDeclarations[declaration.property.label, default: []].append(declaration)
			}
			let callNode = world.graph.nodes[Int(reentry.call)]
			if let callProperty = callNode.property {
				let calledSeam = callNode.scope.instantiable.concreteInstantiable
				// The fill's root declares what is on every path, so a call that is the root itself has no scope above it.
				let callStep = reentry.route.count - 1
				if callStep > fillPosition + 1 {
					let callingType = instantiable(of: reentry.route[callStep - 1].callee).concreteInstantiable
					let pathRoute = reentry.route[(fillPosition + 2)...]
					guard let pathDeclarations = declaredAlong(pathRoute, startsAtRoot: false)?.declarations ?? typeDeclarations(along: pathRoute) else { return nil }
					var labelsOfThisPath = Set<String>()
					for declaration in pathDeclarations where labelsOfThisPath.insert(declaration.property.label).inserted {
						hidden.pathDeclarations[declaration.property.label, default: []].append(DependencyTreeGenerator.DeclarationOnPathToReenteringCall(declaration: declaration, isHandedOn: false, pathHole: pathHole, callingType: callingType, callProperty: callProperty, calledSeam: calledSeam))
					}
				}
				// A field bound from a parameter of the seam is the caller's own, which the call hands the seam opened again too.
				for field in pathHole.fields where !field.isSeamParameter {
					hidden.fieldsOfReenteringPlaces[field.property.label, default: []].append(SeamSignature.Hole.FieldOfReenteringPlace(field: field, reenteringPlace: SeamSignature.Hole.UncarriedDeclaration.PresentedPlace(pathHole), callProperty: callProperty, calledSeam: calledSeam))
				}
			}
			hiddenByFill[reentry.reusedFill] = hidden
		}

		// The calls in the order the tree's walk meets them: each scope's children in the order it lists them, a call
		// before what its fills build.
		let orderedCalls = calls.sorted { first, second in
			first.route.map(\.level.edge).lexicographicallyPrecedes(second.route.map(\.level.edge))
		}
		var reentryMemo = givenWalk.reentryMemo
		var passingUp = [DependencyTreeGenerator.CallPassingUpPlaces]()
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
			guard let declaredOnPath = declaredAlong(met.route[...], startsAtRoot: true) else { return nil }
			let pathDeclarations = declaredOnPath.declarations

			// The fills around the call, outermost first, each with what the scopes from its root down to the call declare
			// (`FillContext.declaring(by:)`): a scope's bindings, and a fill nested inside it the property it builds and the
			// fields of its hole it binds by value.
			var fillContexts = [DependencyTreeGenerator.FillContext]()
			var declaredBeneath = Set<String>()
			for step in met.route.reversed() {
				switch step.kind {
				case let .fill(fill, _):
					guard let filledHole = walk.filledHole(ofEdge: step.level) else { return nil }
					fillContexts.append(DependencyTreeGenerator.FillContext(hidden: hiddenByFill[fill] ?? DependencyTreeGenerator.FillReentryHidings(), fillHole: filledHole, declaredLabels: declaredBeneath, fill: fill))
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
			for scope in places.scopesClosedOn(along: met.route, endingAt: met.route.last?.callee ?? view.rootVariant, handingOnPlacesOf: .of(node.scope.holeArguments.compactMap { $0.passedUpHole.map(SeamLevelsOfSteps.DeclaredPlace.init) }), memo: &reentryMemo) {
				closedOnScopes.append(DependencyTreeGenerator.CallPassingUpPlaces.ClosedOnScope(
					declarationsBetween: scope.declarationsBetween,
					builtType: scope.builtType,
					declaringType: scope.declaringDeclaration >= 0 ? world.graph.nodes[Int(scope.declaringDeclaration)].scope.instantiable.concreteInstantiable : seamType,
					firstDeclarationInside: declaredOnPath.countsBeforeSteps[scope.frame],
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
					let nearestByLabel = Dictionary(pathDeclarations.map { ($0.property.label, $0) }, uniquingKeysWith: { _, nearer in nearer })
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
					GenerationWork.record(pathDeclarations.count + forwarded.count, by: .presentingPassedUpPlaces)
				}
			}

			passingUp.append(DependencyTreeGenerator.CallPassingUpPlaces(
				innerSeamType: node.scope.instantiable.concreteInstantiable,
				isPublicMockCall: node.scope.publicMockCall != nil,
				passedUpHoles: node.scope.holeArguments.compactMap(\.passedUpHole),
				calledBuilders: node.scope.calledBuilders,
				typesToCall: typesToCall,
				route: route,
				pathDeclarations: pathDeclarations,
				isInSendableFunction: met.route.last?.isInSendableFunction ?? false,
				fillContexts: fillContexts,
				closedOnScopes: closedOnScopes,
				handedOn: handedOn,
			))
		}
		return passingUp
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
