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

// A seam's place graph assembled from its facts drafts, one level per drafted level and entry, never per route: step 1
// of the assembler, the levels outside fills and their declaration lists. Test only, until the assembled graph replaces
// the walk's under a test switch.

/// The levels outside fills of a seam's place graph, assembled from its drafts, with their declaration lists.
struct SeamPlacesLevelAssembly {
	/// The levels, in the order the drafts reach them: the levels on routes to places, then the levels only on routes to
	/// calls that close cycles.
	let levels: [SeamSignature.Places.Level]
	let declarationLists: [[SeamSignature.Places.Declaration]]
	/// For each level, the drafted level it was assembled from.
	let draftedLevels: [SeamPlacesLevelID]
	/// The level each drafted level is built in line as.
	let inLineLevelByDraft: [SeamPlacesLevelID: Int]
	/// For each drafted level whose next edge is a fill, the fill's entry level for the hole that edge fills.
	let entryLevelByCall: [SeamPlacesLevelID: Int]
	/// The cycle parameters each variant's and each place's function takes (`SeamPlacesCycleParameters.solved`).
	let variantCycleParameters: TypeFactsVariantCycleParameters?
}

extension SeamPlacesDrafts {
	/// The levels outside fills and their declaration lists, from the drafted levels. A drafted level becomes a level for
	/// each way its next edge is entered: built in line, and closing a cycle on an entry above, where some route to it does
	/// each. Levels alike in everything but their parents are one level with every parent. A level's parents are the levels
	/// whose next edge builds its scope in line, since a call that closes a cycle enters no body.
	/// - Parameter solvesCycleFunctionParameters: Whether the functions lazy cycles close on take their parameters; where
	///   not, no level lists them. The draft report solves them only where the places from facts replace the walk's: the
	///   fold keys a place by its path through a cycle, which a tangle of cycles makes many, until the per-variant fold of
	///   the facts core replaces it.
	/// - Parameter declaresRootForwardedProperties: Whether the root's level declares what its type forwards, as a mock root's
	///   scope binds it, rather than reading it from the seam's `parameters`.
	func assembledLevels(parameters: [SeamSignature.Parameter], access: SeamPlacesFieldAccess? = nil, solvesCycleFunctionParameters: Bool, declaresRootForwardedProperties: Bool = false) -> SeamPlacesLevelAssembly {
		assembledLevels(parameters: parameters, access: access, cycleParameters: SeamPlacesCycleParameters(world: world, solvesCycleFunctionParameters: solvesCycleFunctionParameters), declaresRootForwardedProperties: declaresRootForwardedProperties)
	}

	/// The same, with the cycle parameters of the drafts' world the caller solved.
	func assembledLevels(parameters: [SeamSignature.Parameter], access: SeamPlacesFieldAccess?, cycleParameters: SeamPlacesCycleParameters, listing labelsReceivedOnlyIfAvailable: Set<String>? = nil, declaresRootForwardedProperties: Bool = false) -> SeamPlacesLevelAssembly {
		let drafter = SeamPlacesDeclarationDrafter(drafts: self, parameters: parameters, access: access, cycleParameters: cycleParameters.solved)
		let rootVariant = drafter.rootVariant
		let valuesTaken = SeamPlacesValuesTaken(world: world, tree: tree, listing: labelsReceivedOnlyIfAvailable)
		let closesOn = Dictionary(closedOnEntries().map { ($0.level, $0.entry) }, uniquingKeysWith: { first, _ in first })
		let draftByLevel = Dictionary((levels + closingLevels).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

		func node(of variant: VariantID) -> TypeFactsDeclaration {
			world.graph.nodes[Int(world.declaration(of: variant))]
		}
		func target(of level: SeamPlacesLevelID) -> DeclarationID {
			let targets = world.edges(from: world.declaration(of: level.variant))
			return targets[targets.startIndex + Int(level.edge)]
		}
		// The `@Sendable` function a level's scope is built in, which the edge of its first parent that builds it in line opens,
		// or its own builder function, where a cycle closes on it from inside a `@Sendable` function. Only a fill's edge opens
		// another `@Sendable` function (`TypeFactsGraph.edgeColumns`), and the variant a fill's edge enters is the fill's, whose
		// entry level is built in the fill's function instead (`fillEntriesByVariant`): no level asks of such an edge.
		func opensSendableFunction(into draft: SeamPlacesLevelDraft) -> SeamSignature.Places.SendableFunctionOpened? {
			guard let parent = draft.parents.first(where: buildsInLine), let parentDraft = draftByLevel[parent], let property = node(of: draft.id.variant).property else { return nil }
			let builtNode = Int(target(of: parent))
			let builtType = world.typeTable[Int(world.builtTypes[builtNode])]
			switch parentDraft.opens {
			case .none, .instantiatorBuilder, .otherSendableFunction:
				guard tree.isMadeSendableByClosingCall(draft.id.variant, in: world) else { return nil }
				return .init(property: property, function: world.canPassForwardedValues(toTypeOfNode: builtNode) ? DependencyTreeGenerator.sendableFunction(openedBy: property, building: builtType) : .other)
			case .sendableInstantiatorBuilder:
				return .init(property: property, function: world.canPassForwardedValues(toTypeOfNode: builtNode) ? .instantiator(builtType: builtType) : .other)
			case .sendableLazyWrapper:
				return .init(property: property, function: world.canPassForwardedValues(toTypeOfNode: builtNode, otherThanAtNode: Int(world.declaration(of: draft.id.variant))) ? .sendableLazyWrapper(builtType: builtType) : .other)
			}
		}
		// The declarations a variant's scope binds: the seam's root, its parameters, then its children; any other scope, its
		// bindings, with the members of loops its function makes again, the parameters of the function a lazy cycle closes on
		// and what a function that a closing call makes `@Sendable` takes from above after the properties its type forwards.
		func declarations(of variant: VariantID, isInFill: Bool) -> [SeamSignature.Places.Declaration] {
			let parameterDeclarations = variant == rootVariant ? parameters.map(drafter.parameterDeclaration(of:)) : []
			let labelsNoRootChildDeclares = variant == rootVariant ? drafter.publicMockRoot?.labelsNoRootChildDeclares ?? [] : []
			let bindings = world.worldBindings(of: Int(world.declaration(of: variant))).filter { variant != rootVariant || (declaresRootForwardedProperties || !$0.isForwarded) && !labelsNoRootChildDeclares.contains(world.propertyTable[Int($0.property)].label) }
			let forwardedCount = bindings.prefix { $0.isForwarded }.count
			let siblings = SeamPlacesDeclarationDrafter.Siblings(of: variant, in: tree, of: world)
			let bindingDeclarations = bindings.map { drafter.declaration(of: $0, atVariant: variant, siblings: siblings) }
			let boundByFunction = cycleParameters.reboundDeclarations(atVariant: variant, drafter: drafter) + cycleParameters.declarations(atVariant: variant, drafter: drafter)
			let valuesFromAbove = valuesTaken.declarations(atVariant: variant, labelsBound: Set(boundByFunction.map(\.field.property.label)), drafter: drafter)
			return parameterDeclarations + Array(bindingDeclarations.prefix(forwardedCount)) + boundByFunction + valuesFromAbove + (isInFill ? [] : drafter.receivesBoundAgainDeclarations(atVariant: variant)) + Array(bindingDeclarations.dropFirst(forwardedCount))
		}
		// What a parent declares on the way to a level: the level's property, declared by the parent's type.
		func declaredSegment(of draft: SeamPlacesLevelDraft, from parent: SeamPlacesLevelID) -> [SeamSignature.Hole.DeclaredProperty] {
			guard let property = node(of: draft.id.variant).property else { return [] }
			let parentInstantiable = node(of: parent.variant).scope.instantiable
			return [SeamSignature.Hole.DeclaredProperty(
				property: property,
				declaringType: parentInstantiable.concreteInstantiable,
				declarationLocation: parentInstantiable.dependencies.first { $0.property == property }?.declarationLocation,
			)]
		}

		/// The lists of the levels, each once, with what tells apart lists that declare the same.
		struct Lists {
			/// The index of the list of `declarations` in a scope that builds `builtType`, in `opensSendableFunction`, reached on
			/// `pathSegment`.
			///
			/// A list can hold hundreds of declarations, so it is hashed once, by what tells the lists of one library apart, and
			/// compared with the lists of that hash alone. The types are part of it: the fills of many places can hold the same
			/// labels, each declared by another type. The function is not, so a list built in a `@Sendable` function and in a plain
			/// one is told apart by the comparison.
			mutating func index(of declarations: [SeamSignature.Places.Declaration], builtType: TypeDescription?, opensSendableFunction: SeamSignature.Places.SendableFunctionOpened?, pathSegment: [Property]) -> Int {
				var hasher = Hasher()
				hasher.combine(builtType)
				for declaration in declarations {
					hasher.combine(declaration.field.property)
					hasher.combine(declaration.field.declaringType)
					hasher.combine(declaration.isBoundBeforeNextProperty)
					hasher.combine(declaration.builtAfter?.label)
					hasher.combine(declaration.reason)
				}
				hasher.combine(pathSegment)
				let hash = hasher.finalize()
				let scope = Scope(builtType: builtType, opensSendableFunction: opensSendableFunction, pathSegment: pathSegment)
				let known = indicesByHash[hash, default: []].first { index in
					GenerationWork.record(1 + declarations.count, by: .comparingListsOfLibraryLevels)
					return scopes[index] == scope && self.declarations[index] == declarations
				}
				if let known {
					return known
				} else {
					indicesByHash[hash, default: []].append(self.declarations.count)
					self.declarations.append(declarations)
					scopes.append(scope)
					return self.declarations.count - 1
				}
			}

			private(set) var declarations = [[SeamSignature.Places.Declaration]]()

			private struct Scope: Equatable {
				let builtType: TypeDescription?
				let opensSendableFunction: SeamSignature.Places.SendableFunctionOpened?
				let pathSegment: [Property]
			}

			private var scopes = [Scope]()
			private var indicesByHash = [Int: [Int]]()
		}

		/// What decides a level's list besides its variant, whose built type and declarations are its own.
		struct VariantListKey: Hashable {
			let variant: VariantID
			let opensSendableFunction: SeamSignature.Places.SendableFunctionOpened?
			let pathSegment: [Property]
		}
		struct LevelKey: Hashable {
			let declarationList: Int
			let key: SeamSignature.Places.LevelKey
			let nextPosition: Int32
			let nextLoop: Int32
			let closesOn: SeamSignature.Places.StackEntry?
		}
		struct AssembledLevel {
			let draft: SeamPlacesLevelDraft
			let key: SeamSignature.Places.LevelKey
			let declarationList: Int
			let opensSendableFunction: SeamSignature.Places.SendableFunctionOpened?
			var fillBaseStack = [SeamSignature.Places.StackEntry]()
			var fillOwnerType: TypeDescription?
			let pathSegment: [Property]
			let pathTypes: [SeamSignature.Hole.PathType]
			let closesOn: SeamSignature.Places.StackEntry?
			/// Whether the level builds no child next: a fill's entry level.
			var hasNoNextPosition = false
			var parents = [Int]()
			var declaredSegmentByParent = [[SeamSignature.Hole.DeclaredProperty]]()
		}
		var lists = Lists()
		var listIndexByVariantListKey = TableByKey<VariantListKey, Int>()
		var assembled = [AssembledLevel]()
		var levelIndexByKey = TableByKey<LevelKey, Int>()
		// The level each drafted level is built in line as, which its children's levels are enclosed by.
		var inLineLevelByDraft = [SeamPlacesLevelID: Int]()
		var levelsByDraft = [SeamPlacesLevelID: [Int]]()
		// Whether each variant is built in a fill's tree: a fill, or a scope a variant in a fill's tree builds in line. The
		// drafts list a level after the levels that build it in line, but for those a cycle closes on.
		var isInFill = Set<VariantID>()
		var isInFillChanged = true
		while isInFillChanged {
			isInFillChanged = false
			for draft in levels + closingLevels where !isInFill.contains(draft.id.variant) && (node(of: draft.id.variant).key.isFill || draft.parents.contains { buildsInLine($0) && isInFill.contains($0.variant) }) {
				isInFill.insert(draft.id.variant)
				isInFillChanged = true
			}
		}
		// The holes each fill variant fills, each with the level of the call whose edge passes it, in draft order: one fill
		// can fill several holes of one call, a seam's own and one it passes up.
		struct FillEntry {
			let call: SeamPlacesLevelID
			let fill: SeamPlacesFillDraft
			let hole: SeamSignature.Hole
		}
		var fillEntriesByVariant = [VariantID: [FillEntry]]()
		// The calls whose fill of a hole is a fill variant another call reached first, each with that first call: both
		// calls enter the fill at one level.
		var firstEntryOfFillByCall = [(call: SeamPlacesLevelID, firstEntry: FillEntry)]()
		for draft in levels + closingLevels {
			guard let fill = draft.fill, let calledBuilders = node(of: draft.id.variant).scope.calledBuilders, Int(fill.holeIndex) < calledBuilders.holes.count else { continue }
			let calls = world.calls(of: draft.id.variant)
			let callee = calls[calls.startIndex + Int(draft.id.edge)]
			if let first = (fillEntriesByVariant[callee] ?? []).first(where: { $0.fill.holeIndex == fill.holeIndex && $0.fill.calledType == fill.calledType }) {
				firstEntryOfFillByCall.append((draft.id, first))
				continue
			}
			let hole = calledBuilders.holes[Int(fill.holeIndex)]
			fillEntriesByVariant[callee, default: []].append(FillEntry(
				call: draft.id,
				fill: fill,
				hole: hole,
			))
		}
		// A fill's entry level, beneath the call level whose edge passes it: the declarations on the paths of the places it
		// stands for that their structs do not carry, each label once, then the fields it binds from the struct, which are
		// those no such declaration's label hides, and of a deferred parameter only where the place is passed up.
		// A fill of a case nested by type stands for every place of the case the call fills, the first such fill of the call:
		// it binds the fields every route to the case hands (`CalledBuilders.caseFields(of:labelsSomeInnerRouteLacksBySite:)`), and
		// the declarations any of the places leaves uncarried. Every other fill stands for its hole alone. The first declaration
		// of each label counts, so the ways to a place are read with what each tells anew (`SeamSignature.Hole.waysToldAnew`):
		// the declarations a further way repeats would be listed once for every way.
		var caseHolesByKeyByCall = [VariantID: [String: [SeamSignature.Hole]]]()
		func standsFor(_ entry: FillEntry) -> (waysToldAnew: [SeamSignature.Hole], fields: [SeamSignature.Hole.Field], isForWholeCase: Bool) {
			let hole = entry.hole
			guard hole.enumPlace != nil else { return ([hole], hole.fields, false) }
			let scope = node(of: entry.call.variant).scope
			let caseHolesByKey = caseHolesByKeyByCall[entry.call.variant] ?? {
				var caseHolesByKey = [String: [SeamSignature.Hole]]()
				for case let .fill(fillHole, _, _) in scope.holeArguments where fillHole.enumPlace != nil {
					caseHolesByKey[ScopeGenerator.fillCaseKey(of: fillHole), default: []].append(fillHole)
				}
				caseHolesByKeyByCall[entry.call.variant] = caseHolesByKey
				return caseHolesByKey
			}()
			guard let places = caseHolesByKey[ScopeGenerator.fillCaseKey(of: hole)], places.first?.site == hole.site else { return ([hole], hole.fields, false) }
			// A value the called type only hands on on one way can be one that a type beneath it makes on another. The entry
			// declares the value made, whichever way the called type declares first, so a fill that can’t be handed it is
			// reported (`SeamSiteWalk.callsPassingUpPlaces(…)`).
			let caseFields = CalledBuilders.caseFields(of: places, labelsSomeInnerRouteLacksBySite: [:])
			return (places.flatMap(\.waysToldAnew).map(\.hole), caseFields.fields.map { caseFields.fieldsMadeBeneathByLabel[$0.property.label] ?? $0 }, true)
		}
		var fieldsBoundAboveLevelsByCall = [VariantID: [SeamSignature.ScopeEnum.Key: [SeamSignature.Hole.Field]]]()
		func fieldsBoundAbovePlace(of entry: FillEntry) -> [SeamSignature.Hole.Field] {
			guard let level = entry.hole.enumPlace?.levelKey, let calledBuilders = node(of: entry.call.variant).scope.calledBuilders else { return [] }
			let fieldsBoundAboveLevels = fieldsBoundAboveLevelsByCall[entry.call.variant] ?? calledBuilders.fieldsBoundAboveLevels()
			fieldsBoundAboveLevelsByCall[entry.call.variant] = fieldsBoundAboveLevels
			return fieldsBoundAboveLevels[level, default: []]
		}
		func entryDeclarations(of entry: FillEntry) -> [SeamSignature.Places.Declaration] {
			let hole = entry.hole
			let calledType = world.typeTable[Int(entry.fill.calledType)]
			let (waysToldAnew, fields, isForWholeCase) = standsFor(entry)
			GenerationWork.record(waysToldAnew.reduce(0) { $0 + $1.uncarriedDeclarations.count }, by: .listingLabelsOutOfReach)
			var declarations = [SeamSignature.Places.Declaration]()
			// Kept for the module's run, a list for every place a call fills, so it is given the room one way needs and no more.
			declarations.reserveCapacity((waysToldAnew.first?.uncarriedDeclarations.count ?? 0) + fields.count)
			var labels = Set<String>()
			for uncarried in waysToldAnew.flatMap(\.uncarriedDeclarations) where labels.insert(uncarried.property.label).inserted {
				declarations.append(SeamSignature.Places.Declaration(
					field: SeamSignature.Hole.Field(property: uncarried.property, access: access?.seamTypeAccess ?? .internal, declaringType: uncarried.declaringType, declarationLocation: uncarried.declarationLocation, parameterTakingType: uncarried.parameterTakingType),
					isBoundBeforeNextProperty: false,
					builtAfter: uncarried.builtAfter,
					reason: uncarried.reason,
					isForwarded: false,
					cycleParameterOrigin: nil,
					alias: nil,
					isBoundFromCallersArgument: false,
					isCycleParameter: false,
					isReboundByBuilderFunction: false,
					isFieldOfSeamParameter: false,
					fillFieldHiding: nil,
					buildability: nil,
				))
			}
			// Of one way alone, no field is a declaration that way lacks.
			let uncarriedOnSomeRoute: Set<String> = waysToldAnew.count == 1 ? [] : Set(waysToldAnew.flatMap { way in
				let fieldLabels = Set(way.fields.map(\.property.label))
				return way.uncarriedDeclarations.map(\.property.label).filter { !fieldLabels.contains($0) }
			})
			let readsDeferredFieldsFromStruct = hole.innerSeamType != nil && world.constructions[Int(world.declaration(of: entry.call.variant))] != .publicMockCall
			// A way that hands on the caller’s own value, which is there only if available, leaves every way with no more than that, if
			// more than one type binds the label above the place. The levels of a value that one type alone binds are each opened in the
			// round that reads them, or the called library type tells of it (`SeamValuesLeftOutOfLevels`).
			// The levels above the place are the same for each fill of a case, so the one that stands for all of them tells what they
			// hold. Told for each fill, it was work for each way times the labels of all.
			let levelFields = isForWholeCase ? fieldsBoundAbovePlace(of: entry) : []
			var labelsBound = Set<String>()
			let labelsBoundByFurtherTypes = Set(GenerationWork.taking(levelFields, by: .listingLabelsOutOfReach).map(\.property.label).filter { !labelsBound.insert($0).inserted })
			let fieldsHeldOptionallyByLabel = readsDeferredFieldsFromStruct && waysToldAnew.count > 1 ? Dictionary(waysToldAnew.flatMap(\.fields).filter { field in field.isDeferredParameter && field.property.typeDescription.isOptional && labelsBoundByFurtherTypes.contains(field.property.label) }.map { ($0.property.label, $0) }, uniquingKeysWith: { first, _ in first }) : [:]
			for field in fields.map({ $0.property.typeDescription.isOptional ? $0 : fieldsHeldOptionallyByLabel[$0.property.label] ?? $0 }) where (!field.isDeferredParameter || readsDeferredFieldsFromStruct) && !uncarriedOnSomeRoute.contains(field.property.label) {
				let fieldAccess = access?.access(of: field.property, declaredBy: field.declaringType)
				declarations.append(SeamSignature.Places.Declaration(
					field: SeamSignature.Hole.Field(
						property: field.property,
						access: fieldAccess?.level ?? .internal,
						accessCause: fieldAccess?.cause,
						declaringType: field.declaringType,
						declarationLocation: field.declarationLocation,
						isReceivedOnlyIfAvailable: field.isReceivedOnlyIfAvailable,
						parameterTakingType: field.parameterTakingType,
						seamParameterOrigin: field.isBoundByPublicMockRoot ? nil : field.seamParameterOrigin,
					),
					isBoundBeforeNextProperty: true,
					builtAfter: nil,
					reason: .other,
					isForwarded: false,
					cycleParameterOrigin: nil,
					alias: nil,
					isBoundFromCallersArgument: false,
					isCycleParameter: false,
					isReboundByBuilderFunction: false,
					isFieldOfSeamParameter: field.isSeamParameter,
					fillFieldHiding: field.isSeamParameter ? .init(calledSeam: calledType, receivingSeam: hole.scopeSeamType) : nil,
					buildability: nil,
				))
				labels.insert(field.property.label)
			}
			// A value that a level above the place binds and that no way tells of reaches what fills the place through the levels alone,
			// and nothing that a further module builds beneath it.
			if !levelFields.isEmpty {
				// A field of a deferred parameter that the entry doesn’t bind says nothing of a value that a level holds.
				labels.formUnion(waysToldAnew.flatMap(\.fields).filter { !$0.isDeferredParameter || readsDeferredFieldsFromStruct }.map(\.property.label))
				labels.formUnion(waysToldAnew.flatMap(\.cycleReentryDeclarations).map(\.property.label))
				labels.formUnion(hole.reenteringCallDeclarationsBeneathFill.map(\.property.label) + hole.reenteringPlaceFieldsBeneathFill.map(\.carried.field.property.label))
				for field in GenerationWork.taking(levelFields, by: .listingLabelsOutOfReach) where field.property != hole.property && labels.insert(field.property.label).inserted {
					declarations.append(SeamSignature.Places.Declaration(
						field: SeamSignature.Hole.Field(property: field.property, access: access?.seamTypeAccess ?? .internal, declaringType: field.declaringType, declarationLocation: field.declarationLocation, parameterTakingType: field.parameterTakingType),
						isBoundBeforeNextProperty: false,
						builtAfter: nil,
						reason: .handedByLevelsAlone(seam: calledType, place: .init(hole)),
						isForwarded: false,
						cycleParameterOrigin: nil,
						alias: nil,
						isBoundFromCallersArgument: false,
						isCycleParameter: false,
						isReboundByBuilderFunction: false,
						isFieldOfSeamParameter: false,
						fillFieldHiding: nil,
						buildability: nil,
					))
				}
			}
			return declarations
		}
		// Each fill's entry level: no type of its own, its next property the hole's, built beneath the filled seam's path, in a
		// `@Sendable` function of its own where the fill builds its tree in one (`TypeFactsFill.buildsInSendableFunction`).
		var entryLevelsByFillVariant = [VariantID: [Int]]()
		var entryLevelByCall = [SeamPlacesLevelID: Int]()
		for (variant, entry) in fillEntriesByVariant.sorted(by: { $0.key < $1.key }).flatMap({ variant, entries in entries.map { (variant, $0) } }) {
			guard let callDraft = draftByLevel[entry.call] else { continue }
			let hole = entry.hole
			// The fill's function is `@Sendable` where the seam takes the hole `@Sendable`, and where the fill of a call is reached
			// in its `@Sendable` family too (`TypeFactsFill.buildsInSendableFunction`), as the walk opens it (`fields(of:)`).
			let opened: SeamSignature.Places.SendableFunctionOpened? = Self.edgeFillsInSendableFunction(entry.call, in: world) ? .init(property: hole.property, function: .other) : nil
			let pathSegment = hole.pathBeforePropertyInItsFill
			let list = lists.index(of: entryDeclarations(of: entry), builtType: nil, opensSendableFunction: opened, pathSegment: pathSegment)
			let key = SeamSignature.Places.LevelKey(builtType: nil, nextProperty: hole.property, isSeamRoot: false, isInFill: true, filledType: world.typeTable[Int(entry.fill.calledType)])
			let levelKey = LevelKey(declarationList: list, key: key, nextPosition: -1, nextLoop: -1, closesOn: nil)
			if let known = levelIndexByKey[levelKey] {
				entryLevelsByFillVariant[variant, default: []].append(known)
				entryLevelByCall[entry.call] = known
				continue
			}
			entryLevelByCall[entry.call] = assembled.count
			levelIndexByKey.setValue(assembled.count, for: levelKey)
			entryLevelsByFillVariant[variant, default: []].append(assembled.count)
			assembled.append(AssembledLevel(
				draft: callDraft,
				key: key,
				declarationList: list,
				opensSendableFunction: opened,
				fillBaseStack: zip(hole.fillPropertyStack, hole.fillConcreteTypeStack).map { SeamSignature.Places.StackEntry(property: $0, concreteType: $1) },
				fillOwnerType: hole.ownerType,
				pathSegment: pathSegment,
				pathTypes: hole.typesToOwner,
				closesOn: nil,
				hasNoNextPosition: true,
			))
		}
		for (call, firstEntry) in firstEntryOfFillByCall {
			entryLevelByCall[call] = entryLevelByCall[firstEntry.call]
		}
		for draft in levels + closingLevels {
			let variantNode = node(of: draft.id.variant)
			let instantiable = variantNode.scope.instantiable
			let builtType = instantiable.concreteInstantiable
			let fillEntry = fillEntriesByVariant[draft.id.variant]?.first
			let opened = fillEntry == nil ? opensSendableFunction(into: draft) : nil
			let pathSegment = draft.id.variant == rootVariant ? [] : fillEntry.map { [$0.hole.property] } ?? variantNode.property.map { [$0] } ?? []
			// The list of a variant's levels, drafted and found once for each function opened into them and path segment, not again
			// for each level: a variant's scope is the scope of each of its levels, one per edge, so drafting its bindings for each
			// level grew with the cube of a scope's children.
			let variantListKey = VariantListKey(variant: draft.id.variant, opensSendableFunction: opened, pathSegment: pathSegment)
			let listIndex: Int
			if let known = listIndexByVariantListKey[variantListKey] {
				listIndex = known
			} else {
				listIndex = lists.index(of: declarations(of: draft.id.variant, isInFill: isInFill.contains(draft.id.variant)), builtType: builtType, opensSendableFunction: opened, pathSegment: pathSegment)
				listIndexByVariantListKey.setValue(listIndex, for: variantListKey)
			}
			let next = world.graph.nodes[Int(target(of: draft.id))]
			let key = SeamSignature.Places.LevelKey(builtType: builtType, nextProperty: next.key.isFill ? nil : next.property, isSeamRoot: draft.id.variant == rootVariant, isInFill: isInFill.contains(draft.id.variant), filledType: nil)
			var entries = [SeamSignature.Places.StackEntry?]()
			if buildsInLine(draft.id) || !closesCycle(draft.id) {
				entries.append(nil)
			}
			if closesCycle(draft.id), let entry = closesOn[draft.id] {
				entries.append(entry)
			}
			for entry in entries {
				let levelKey = LevelKey(declarationList: listIndex, key: key, nextPosition: draft.nextPosition, nextLoop: draft.nextLoop, closesOn: entry)
				let index: Int
				if let known = levelIndexByKey[levelKey] {
					index = known
				} else {
					index = assembled.count
					levelIndexByKey.setValue(index, for: levelKey)
					assembled.append(AssembledLevel(
						draft: draft,
						key: key,
						declarationList: listIndex,
						opensSendableFunction: opened,
						pathSegment: pathSegment,
						pathTypes: draft.id.variant == rootVariant ? [] : [SeamSignature.Hole.PathType(type: builtType, moduleName: instantiable.moduleName)],
						closesOn: entry,
					))
				}
				levelsByDraft[draft.id, default: []].append(index)
				if entry == nil {
					inLineLevelByDraft[draft.id] = index
				}
			}
		}
		// A fill's entry level is enclosed by its call's level, and declares on the way what the filled seam's path does; the
		// fulfiller's levels are enclosed by the entry level, which declares the hole's property on the way.
		for (variant, entries) in fillEntriesByVariant.sorted(by: { $0.key < $1.key }) {
			for (entry, entryLevel) in zip(entries, entryLevelsByFillVariant[variant] ?? []) {
				guard let callLevel = inLineLevelByDraft[entry.call], !assembled[entryLevel].parents.contains(callLevel) else { continue }
				assembled[entryLevel].parents.append(callLevel)
				assembled[entryLevel].declaredSegmentByParent.append(entry.hole.declaredPathBeforePropertyInItsFill)
			}
		}
		for (call, firstEntry) in firstEntryOfFillByCall {
			guard let entryLevel = entryLevelByCall[call], let callLevel = inLineLevelByDraft[call], !assembled[entryLevel].parents.contains(callLevel) else { continue }
			assembled[entryLevel].parents.append(callLevel)
			assembled[entryLevel].declaredSegmentByParent.append(firstEntry.hole.declaredPathBeforePropertyInItsFill)
		}
		// Each level's parents, in the order the drafts reach them, once each.
		for draft in levels + closingLevels {
			if let entries = fillEntriesByVariant[draft.id.variant], let entryLevels = entryLevelsByFillVariant[draft.id.variant] {
				for index in levelsByDraft[draft.id] ?? [] {
					for (entry, entryLevel) in zip(entries, entryLevels) where !assembled[index].parents.contains(entryLevel) {
						assembled[index].parents.append(entryLevel)
						assembled[index].declaredSegmentByParent.append([SeamSignature.Hole.DeclaredProperty(property: entry.hole.property, declaringType: entry.hole.ownerType, declarationLocation: entry.hole.declarationLocation)])
					}
				}
			} else {
				for index in levelsByDraft[draft.id] ?? [] {
					// A level a cycle splits keeps, for each way it is entered, the parents whose routes enter it so.
					let isInLine = inLineLevelByDraft[draft.id] == index
					for parent in draft.parents {
						guard let entriesThroughParent = entries(of: draft.id, through: parent), isInLine ? entriesThroughParent.buildsInLine || !entriesThroughParent.closesCycle : entriesThroughParent.closesCycle, let parentIndex = inLineLevelByDraft[parent], !assembled[index].parents.contains(parentIndex) else { continue }
						assembled[index].parents.append(parentIndex)
						assembled[index].declaredSegmentByParent.append(declaredSegment(of: draft, from: parent))
					}
				}
			}
		}
		return SeamPlacesLevelAssembly(
			levels: assembled.map { level in
				SeamSignature.Places.Level(
					key: level.key,
					declarationList: level.declarationList,
					nextPosition: level.hasNoNextPosition || level.draft.nextPosition < 0 ? nil : Int(level.draft.nextPosition),
					nextLoop: level.hasNoNextPosition || level.draft.nextLoop < 0 ? nil : Int(level.draft.nextLoop),
					opensSendableFunction: level.opensSendableFunction,
					fillBaseStack: level.fillBaseStack,
					fillOwnerType: level.fillOwnerType,
					pathSegment: level.pathSegment,
					pathTypes: level.pathTypes,
					parents: level.parents,
					declaredSegmentByParent: level.declaredSegmentByParent,
					closesOn: level.closesOn,
				)
			},
			declarationLists: lists.declarations,
			draftedLevels: assembled.map(\.draft.id),
			inLineLevelByDraft: inLineLevelByDraft,
			entryLevelByCall: entryLevelByCall,
			variantCycleParameters: cycleParameters.solved,
		)
	}
}
