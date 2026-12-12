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

/// A member of a mock root's entered places: a property of the mock's tree a path can close on, which a step to it
/// returns to the place entered there (the slot form of a mock's cycle).
struct MockEnteredSlot: Hashable, Sendable {
	/// The member of the entered places: the property's label, or a reserved name where an earlier slot already has
	/// that label.
	let name: String
	/// The `T` of `T.SafeDIMockConfiguration`: the concrete type the property builds.
	let configurationType: TypeDescription
	/// The member that holds the nearest place of `configurationType`, set where that type is reached under several
	/// slots: one name per type.
	let nearestOfTypeSlotName: String?
}

extension NodeRecords {
	/// Every property of the mock root's tree a path can close on, a twin once, in declaration order along the tree.
	///
	/// A path closes on a declaration on a cycle: an edge enters it from its own component. Its slot is keyed as cycle
	/// validation keys a cycle (`TypeFactsWorld.cycle(of:)`), so a value and a `LazilyInstantiated` of one label share
	/// one slot, whichever of the two is on the cycle, and a plain and a `@Sendable` builder of one label have two. The
	/// root is built under no property, so no step returns to it.
	static func mockEnteredSlots(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordCycleFacts & NodeRecordLoopFacts) -> [MockEnteredSlot] {
		MockEnteredSlots(world: world).slots
	}

	/// The slot of `declaration`'s function, or nil where no path closes on it, from the slots made once for its world.
	static func mockEnteredSlot(of declaration: DeclarationID, in slots: MockEnteredSlots) -> MockEnteredSlot? {
		let index = slots.slotIndexByDeclaration[Int(declaration)]
		return index < 0 ? nil : slots.slots[Int(index)]
	}

	/// The nearest name of the configuration `declaration` builds, where it is off every cycle and a slot of that
	/// configuration can be reached beneath it, so that its function enters only that place; nil otherwise.
	static func mockNearestOfTypeEntered(by declaration: DeclarationID, in slots: MockEnteredSlots) -> String? {
		slots.nearestEnteredByDeclaration[Int(declaration)]
	}

	/// Whether `declaration`'s function takes and hands on `__safeDI_entered`: it is on a cycle, enters a place, or lies
	/// between a declaration off every cycle that enters one and a slot beneath it. The root never does.
	static func takesMockEnteredPlaces(_ declaration: DeclarationID, in slots: MockEnteredSlots) -> Bool {
		mockEnteredPlacesForm(of: declaration, in: slots) == .takesAndHandsOn
	}

	/// The form of `declaration`'s function as to the entered places (`takesMockEnteredPlaces(_:in:)`), a member of the
	/// shape a record is written in beside its variant's key. The facts cannot key a variant by it: whether a declaration
	/// lies above a slot is known only once its world's cycles are, so a caller that shares records between worlds reads
	/// it here and shares no variant whose declarations differ in it.
	/// The form of the places `declaration`'s function is handed, where it takes them (`takesMockEnteredPlaces(_:in:)`):
	/// the `Sendable` twin where its group's are (`MockEnteredSlots.isHandedSendablePlacesBesidePlainByDeclaration`), and
	/// otherwise the one form `mock()` declares, whose names the plain and `Sendable` forms share.
	static func mockEnteredPlacesDeclarationForm(handedTo declaration: DeclarationID, in slots: MockEnteredSlots) -> MockEnteredPlacesDeclarationForm {
		slots.isHandedSendablePlacesBesidePlainByDeclaration.isEmpty || !slots.isHandedSendablePlacesBesidePlainByDeclaration[Int(declaration)] ? .plain : .sendableBesidePlain
	}

	/// Whether `parent`'s function hands `declaration`'s the places it was handed: where both take the places in one form.
	/// A function outside every `@Sendable` function that builds one inside takes the plain places where its group is
	/// apart from the `Sendable` one's (`MockEnteredSlots.isHandedSendablePlacesBesidePlainByDeclaration`), and hands the
	/// `@Sendable` function `mock()`'s `Sendable` places with none entered, as a function that takes no places does.
	static func handsMockEnteredPlaces(from parent: DeclarationID, to declaration: DeclarationID, in slots: MockEnteredSlots) -> Bool {
		takesMockEnteredPlaces(parent, in: slots) && mockEnteredPlacesDeclarationForm(handedTo: parent, in: slots) == mockEnteredPlacesDeclarationForm(handedTo: declaration, in: slots)
	}

	static func mockEnteredPlacesForm(of declaration: DeclarationID, in slots: MockEnteredSlots) -> MockEnteredPlacesForm {
		slots.takesEnteredPlacesByDeclaration[Int(declaration)] ? .takesAndHandsOn : .takesNoPlaces
	}
}

/// A mock root's entered slots, the slot of each declaration, the nearest place of its type each declaration off every
/// cycle enters, and which declarations hand the entered places on, made once per world: a writer holds it and reads
/// each declaration's from it (`NodeRecords.mockEnteredSlot(of:in:)`).
///
/// A new place on a cycle takes the configuration of the nearest place of its type on the path, which a declaration
/// off every cycle can be (2.4.0's `AncestorOverridePath.own`), so such a declaration enters that place where a slot
/// of its type can be reached beneath it. "Its type" is its configuration: the concrete type, built the same way
/// (the walk takes no nearest place built with a hand-written mock for one built with its initializer, or the other
/// way round).
///
/// Cost: two passes over the declarations, one walk up from the slots, one walk down from the declarations off every
/// cycle that enter a place, one walk down from the declarations that take the places, one walk down from the root
/// through no fill, one walk down from the edges the configurations leave out, one down from the root along the edges
/// they keep, and one up from the declarations
/// that read a field of their configuration, each following an edge once (`walkStepCount`). No walk is made per configuration, which would cost the configurations
/// times the declarations. Memory: a few entries per declaration and one per slot, for as long as a caller holds it.
struct MockEnteredSlots: Sendable {
	init(world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordCycleFacts & NodeRecordLoopFacts) {
		let declarations = 0..<Int32(world.declarationCount)
		// The root is built as no property, so no step returns to it: it has no slot, even where its type is on a cycle.
		let declarationsBuiltAsProperties = declarations.lazy.compactMap { declaration in world.property(of: declaration).map { (declaration, $0) } }
		func configurationBuilt(by declaration: DeclarationID) -> MockEnteredConfiguration {
			MockEnteredConfiguration(type: world.scope(of: declaration).instantiable.concreteInstantiable, isBuiltWithHandWrittenMock: world.construction(of: declaration) == .handWrittenMock)
		}
		// Every world numbers and names its own slots, from its own declarations alone, so that no other mock root of the
		// module, nor its name, changes a mock's text.
		readsFieldBeforeNearest = Self.buildsTypeOnCycleAsTwoTypes(world: world, declarationsBuiltAsProperties: declarationsBuiltAsProperties)
		let (slots, slotIndexByDeclaration, nearestName, slotsSharingWalkKey) = Self.worldSlots(of: world, declarationsBuiltAsProperties: declarationsBuiltAsProperties, keyedByWalkKey: readsFieldBeforeNearest, configurationBuilt: configurationBuilt(by:))
		slotsSharingWalkKeyBySlot = slotsSharingWalkKey
		var walkStepCount = 0
		var isAboveASlot = [Bool](repeating: false, count: world.declarationCount)
		var pendingUp = declarations.filter { slotIndexByDeclaration[Int($0)] >= 0 }
		while let declaration = pendingUp.popLast() {
			walkStepCount += 1
			for parent in world.parents(of: declaration) where !isAboveASlot[Int(parent.parent)] {
				isAboveASlot[Int(parent.parent)] = true
				pendingUp.append(parent.parent)
			}
		}
		// Each declaration off every cycle whose configuration has a nearest name, and beneath which a slot can be
		// reached, enters the nearest place of its type. Every declaration of a type builds that type's properties, so
		// in every world the tests and the fuzzer draw the slot beneath it is one of its configuration; a place entered
		// above no slot of its configuration would be read by no call. One walk from every slot answers for every
		// configuration, where a walk from each configuration's slots visits the declarations once per configuration.
		var nearestEnteredByDeclaration = [String?](repeating: nil, count: world.declarationCount)
		for (declaration, _) in declarationsBuiltAsProperties where isAboveASlot[Int(declaration)] && slotIndexByDeclaration[Int(declaration)] < 0 {
			nearestEnteredByDeclaration[Int(declaration)] = nearestName(configurationBuilt(by: declaration))
		}
		// A declaration hands the places on where it is on a cycle or enters a place, or lies between a declaration off
		// every cycle that enters one and a slot beneath it.
		var isBeneathAnEntry = [Bool](repeating: false, count: world.declarationCount)
		var pendingDown = declarations.filter { !world.isOnCycle($0) && (slotIndexByDeclaration[Int($0)] >= 0 || nearestEnteredByDeclaration[Int($0)] != nil) }
		while let declaration = pendingDown.popLast() {
			walkStepCount += 1
			for child in world.edges(from: declaration) where !isBeneathAnEntry[Int(child)] {
				isBeneathAnEntry[Int(child)] = true
				pendingDown.append(child)
			}
		}
		// A declaration built along an edge the configurations leave out, or beneath one, is handed a new configuration
		// where its place is entered so, and it matters where a construction there, its own or one beneath it, reads a
		// field of its configuration: each declaration between the two hands on whether its place was. So is a fill that
		// takes the places: no override reaches a fill's tree, which builds each construction with its own defaults, every
		// lap of a loop inside it too, as 2.4.5 builds it. So is a declaration a fill, or a declaration built only beneath a
		// fill, builds, at any depth of the fill's tree: the fill hands its children a new configuration, and a function
		// between it and the declaration that takes no places hands it `mock()`'s own places with none entered
		// (`NodeRecords.mockArgumentsHanded(to:labeled:by:in:slots:)`), and the declaration may enter the nearest place of
		// its type above a builder beneath it: entered kept, every instance that builder makes reads the one configuration
		// made there, sharing its defaults, where 2.4.5 evaluates them again each time.
		var isReachedThroughNoFill = [Bool](repeating: false, count: world.declarationCount)
		isReachedThroughNoFill[Int(world.rootDeclaration)] = true
		var pendingThroughNoFill = [world.rootDeclaration]
		while let declaration = pendingThroughNoFill.popLast() {
			walkStepCount += 1
			for child in world.edges(from: declaration) where world.construction(of: declaration) != .fill && !isReachedThroughNoFill[Int(child)] {
				isReachedThroughNoFill[Int(child)] = true
				pendingThroughNoFill.append(child)
			}
		}
		let isBuiltOnlyBeneathFill = isReachedThroughNoFill.map { !$0 }
		isBuiltOnlyBeneathFillByDeclaration = isBuiltOnlyBeneathFill
		var isBuiltBeneathEdgeLeftOut = [Bool](repeating: false, count: world.declarationCount)
		var pendingLeftOut = declarations.filter { declaration in
			let entersAPlace = world.isOnCycle(declaration) || slotIndexByDeclaration[Int(declaration)] >= 0 || nearestEnteredByDeclaration[Int(declaration)] != nil
			return entersAPlace && (world.construction(of: declaration) == .fill || world.parents(of: declaration).contains { world.construction(of: $0.parent) == .fill || isBuiltOnlyBeneathFill[Int($0.parent)] })
				|| world.parents(of: declaration).contains { NodeRecords.mockConfigurationLeavesOut(declaration, builtBy: $0.parent, in: world) }
		}
		while let declaration = pendingLeftOut.popLast() {
			walkStepCount += 1
			guard !isBuiltBeneathEdgeLeftOut[Int(declaration)] else { continue }
			isBuiltBeneathEdgeLeftOut[Int(declaration)] = true
			pendingLeftOut.append(contentsOf: world.edges(from: declaration))
		}
		// A declaration is configured where some path from the root reaches it along no edge the configurations leave
		// out. One reached only beneath such an edge can still read a configuration: the nearest place of its type on the
		// path, which a configured declaration of its configuration enters. It has none where no declaration built as a
		// property is configured with its configuration: the walk then builds it with no override, which leaves each of
		// its construction's default-valued parameters to its default.
		let isReachedAlongKeptEdges = Self.isReachedAlongKeptEdgesByDeclaration(in: world, walkStepCount: &walkStepCount)
		var configuredConfigurations = Set<MockEnteredConfiguration>()
		for (declaration, _) in declarationsBuiltAsProperties where isReachedAlongKeptEdges[Int(declaration)] {
			configuredConfigurations.insert(configurationBuilt(by: declaration))
		}
		let hasConfiguration = declarations.map { declaration in
			isReachedAlongKeptEdges[Int(declaration)] || configuredConfigurations.contains(configurationBuilt(by: declaration))
		}
		hasConfigurationByDeclaration = hasConfiguration
		// A declaration that enters a slot of its own, built beneath a child of an edge the configurations leave out, of the
		// type of that edge's parent, reads where its place is entered so the nearest place of its type above: the walk
		// builds it from the configuration of the member that left the child out, as a loop's member made again through
		// another form beneath that child reads the configuration the loop was entered with. Only a world whose calls read
		// their own field first (`readsFieldBeforeNearest`) needs it: elsewhere a call finds its slot entered on the path.
		var readsNearestOfTypeBeneathEdgeLeftOut = [Bool](repeating: false, count: world.declarationCount)
		for declaration in declarations where readsFieldBeforeNearest {
			for parent in world.parents(of: declaration) where NodeRecords.mockConfigurationLeavesOut(declaration, builtBy: parent.parent, in: world) {
				let parentType = world.scope(of: parent.parent).instantiable.concreteInstantiable
				var isVisited = [Bool](repeating: false, count: world.declarationCount)
				// Along an edge the configurations keep: one they leave out enters its child left out already.
				var pendingBeneath = world.edges(from: declaration).map { (child: $0, builtBy: declaration) }
				while let (beneath, builder) = pendingBeneath.popLast() {
					walkStepCount += 1
					guard !isVisited[Int(beneath)], !NodeRecords.mockConfigurationLeavesOut(beneath, builtBy: builder, in: world) else { continue }
					isVisited[Int(beneath)] = true
					if slotIndexByDeclaration[Int(beneath)] >= 0, world.scope(of: beneath).instantiable.concreteInstantiable == parentType {
						readsNearestOfTypeBeneathEdgeLeftOut[Int(beneath)] = true
					}
					pendingBeneath.append(contentsOf: world.edges(from: beneath).map { (child: $0, builtBy: beneath) })
				}
			}
		}
		// Only a declaration with a configuration reads a field of it.
		var mayBeEnteredLeftOut = [Bool](repeating: false, count: world.declarationCount)
		var pendingFieldReaders = declarations.filter { isBuiltBeneathEdgeLeftOut[Int($0)] && hasConfiguration[Int($0)] && (readsNearestOfTypeBeneathEdgeLeftOut[Int($0)] || !NodeRecords.mockConfigurationFieldArguments(of: $0, in: world).isEmpty) }
		// The declarations of one slot share the function a call that closes a cycle on the slot calls: a call that builds
		// one declaration along an edge the configurations leave out calls the function another declaration of the slot
		// places, which must then build its construction as the walk does there, with its own defaults, rather than read
		// a configuration made afresh, which would evaluate every default it and the configurations it holds hold. So where
		// one declaration of a slot may be entered left out, every declaration of the slot may.
		var declarationsBySlot = [[DeclarationID]](repeating: [], count: slots.count)
		if !pendingFieldReaders.isEmpty {
			for declaration in declarations where slotIndexByDeclaration[Int(declaration)] >= 0 {
				declarationsBySlot[Int(slotIndexByDeclaration[Int(declaration)])].append(declaration)
			}
		}
		while let declaration = pendingFieldReaders.popLast() {
			walkStepCount += 1
			guard !mayBeEnteredLeftOut[Int(declaration)] else { continue }
			mayBeEnteredLeftOut[Int(declaration)] = true
			pendingFieldReaders.append(contentsOf: world.parents(of: declaration).map(\.parent).filter { isBuiltBeneathEdgeLeftOut[Int($0)] })
			// Each slot's declarations are handed on once, so the walk stays linear in the declarations.
			let slot = Int(slotIndexByDeclaration[Int(declaration)])
			if slot >= 0, !declarationsBySlot[slot].isEmpty {
				pendingFieldReaders.append(contentsOf: declarationsBySlot[slot].filter { hasConfiguration[Int($0)] })
				declarationsBySlot[slot] = []
			}
		}
		// A function inside a `@Sendable` one is called there (`isInsideSendableFunction`): a `Sendable` wrapper's node, and
		// every node beneath it. Empty where the world builds no such wrapper.
		let sendableFunctions = declarations.filter { NodeRecords.isBuiltInSendableFunction($0, in: world) }
		var isInsideSendableFunction = [Bool](repeating: false, count: sendableFunctions.isEmpty ? 0 : world.declarationCount)
		var pendingInside = sendableFunctions
		while let declaration = pendingInside.popLast() {
			walkStepCount += 1
			guard !isInsideSendableFunction[Int(declaration)] else { continue }
			isInsideSendableFunction[Int(declaration)] = true
			pendingInside.append(contentsOf: world.edges(from: declaration))
		}
		// A declaration whose subtree is on no cycle, holds no slot and enters no nearest place (a quiet subtree), built both
		// inside a `@Sendable` function and outside every one, takes no places, nor does anything it builds: it would take
		// them only to read whether its place was entered left out, and its one function, handed the places of the
		// `@Sendable` group and of the plain one, would join the two, so every configuration of the plain group would have
		// to be `Sendable` (`handedSendablePlacesBesidePlain(in:takesEnteredPlaces:isInsideSendableFunction:walkStepCount:)`).
		// Where its place may be entered left out, it takes whether it was as a plain `Bool` instead, beside its
		// configuration (`readsLeftOutAsParameterByDeclaration`), and builds with its initializer's defaults where it was, as
		// 2.4.6 builds it. Whether a subtree is quiet is found once per declaration, each edge followed once.
		var readsLeftOutAsParameter = [Bool](repeating: false, count: world.declarationCount)
		// A public mock's node reads the local its configuration is read into before a `@Sendable` function
		// (`publicMockSendableBindingPlaces(of:record:in:slots:)`), which the flag is not laid out beside: it takes the places.
		if !isInsideSendableFunction.isEmpty, world.mockRootNames.publicMock == nil {
			var isQuiet = [Bool?](repeating: nil, count: world.declarationCount)
			func isQuietSubtree(_ top: DeclarationID) -> Bool {
				var pending = [(declaration: top, isExpanded: false)]
				while let item = pending.popLast() {
					let (declaration, isExpanded) = (item.declaration, item.isExpanded)
					guard isQuiet[Int(declaration)] == nil else { continue }
					let isQuietItself = !world.isOnCycle(declaration) && slotIndexByDeclaration[Int(declaration)] < 0 && nearestEnteredByDeclaration[Int(declaration)] == nil
					let children = world.edges(from: declaration)
					if isExpanded || !isQuietItself {
						walkStepCount += 1 + children.count
						isQuiet[Int(declaration)] = isQuietItself && children.allSatisfy { isQuiet[Int($0)] == true }
					} else {
						pending.append((declaration, true))
						pending.append(contentsOf: children.map { ($0, false) })
					}
				}
				return isQuiet[Int(top)] == true
			}
			var leftOutNever = [DeclarationID]()
			for declaration in declarations where isInsideSendableFunction[Int(declaration)] && mayBeEnteredLeftOut[Int(declaration)] && !world.isSentToActor(declaration) && !world.parents(of: declaration).contains(where: { NodeRecords.isActorBuiltWithInitializer($0.parent, in: world) }) && world.parents(of: declaration).contains(where: { !isInsideSendableFunction[Int($0.parent)] }) && isQuietSubtree(declaration) {
				walkStepCount += 1
				leftOutNever.append(declaration)
			}
			var isCleared = [Bool](repeating: false, count: world.declarationCount)
			while let declaration = leftOutNever.popLast() {
				walkStepCount += 1
				guard !isCleared[Int(declaration)] else { continue }
				isCleared[Int(declaration)] = true
				readsLeftOutAsParameter[Int(declaration)] = mayBeEnteredLeftOut[Int(declaration)]
				mayBeEnteredLeftOut[Int(declaration)] = false
				leftOutNever.append(contentsOf: world.edges(from: declaration))
			}
		}
		let nearestEntered = nearestEnteredByDeclaration
		var takes = declarations.map { declaration in
			declaration != world.rootDeclaration && (world.isOnCycle(declaration)
				|| slotIndexByDeclaration[Int(declaration)] >= 0
				|| nearestEntered[Int(declaration)] != nil
				|| isBeneathAnEntry[Int(declaration)] && isAboveASlot[Int(declaration)]
				|| mayBeEnteredLeftOut[Int(declaration)])
		}
		// A member of a loop of builders makes members again inside its function (`NodeRecords.loopRebindings`), so one
		// built in a body that takes the places and making again a member that takes them hands them on, as a call of that
		// member from its level does: the member's place then is the one entered above, as the walk's rebinding closes on
		// the enclosing builder. Each pass can add a member that makes another such member again.
		let loopsOfBuilders = world.loopsOfBuilders
		var pendingMembers = loopsOfBuilders.map { loops in declarations.filter { !loops.madeAgainByAnyVariant(from: $0).isEmpty } } ?? []
		var changed = !pendingMembers.isEmpty
		while changed {
			changed = false
			pendingMembers = pendingMembers.filter { member in
				walkStepCount += 1
				guard !takes[Int(member)],
				      world.parents(of: member).contains(where: { takes[Int($0.parent)] }),
				      loopsOfBuilders?.madeAgainByAnyVariant(from: member).contains(where: { takes[Int($0)] }) == true
				else { return !takes[Int(member)] }
				takes[Int(member)] = true
				changed = true
				return false
			}
		}
		takesEnteredPlacesByDeclaration = takes
		// A member of a loop of builders that takes the places all the same reads whether its place was entered left out of
		// them, as every function that takes them does.
		for declaration in declarations where takes[Int(declaration)] && readsLeftOutAsParameter[Int(declaration)] {
			walkStepCount += 1
			readsLeftOutAsParameter[Int(declaration)] = false
			mayBeEnteredLeftOut[Int(declaration)] = true
		}
		mayBeEnteredLeftOutByDeclaration = mayBeEnteredLeftOut
		readsLeftOutAsParameterByDeclaration = readsLeftOutAsParameter
		let takesEnteredPlaces = takesEnteredPlacesByDeclaration
		// A function inside a `@Sendable` one, a `Sendable` wrapper's node or a node beneath it, is called there, so a
		// function that takes the places inside one is handed `Sendable` places: so is every function its group hands them
		// to. A function beneath the wrapper's node that takes them, though the node and its children take none, is called
		// by a function the wrapper's captures, which captures `mock()`'s places.
		let takesPlacesInsideSendableFunction = isInsideSendableFunction.indices.contains { isInsideSendableFunction[$0] && takesEnteredPlaces[$0] }
		handsPlacesToSendableFunction = takesPlacesInsideSendableFunction
		placesMustBeSendable = takesPlacesInsideSendableFunction || declarations.contains { declaration in
			takesEnteredPlaces[Int(declaration)] && world.parents(of: declaration).contains { NodeRecords.isActorBuiltWithInitializer($0.parent, in: world) }
		}
		isHandedSendablePlacesBesidePlainByDeclaration = Self.handedSendablePlacesBesidePlain(in: world, takesEnteredPlaces: takesEnteredPlaces, isInsideSendableFunction: takesPlacesInsideSendableFunction ? isInsideSendableFunction : [], walkStepCount: &walkStepCount)
		var isBuiltBeneathEnteredPlaces = [Bool](repeating: false, count: world.declarationCount)
		let isHandedSendablePlaces = isHandedSendablePlacesBesidePlainByDeclaration
		var pendingBeneath = declarations.filter { takesEnteredPlaces[Int($0)] && (isHandedSendablePlaces.isEmpty || isHandedSendablePlaces[Int($0)]) }
		while let declaration = pendingBeneath.popLast() {
			walkStepCount += 1
			for child in world.edges(from: declaration) where !takesEnteredPlaces[Int(child)] && !isBuiltBeneathEnteredPlaces[Int(child)] {
				isBuiltBeneathEnteredPlaces[Int(child)] = true
				pendingBeneath.append(child)
			}
		}
		isBuiltBeneathEnteredPlacesByDeclaration = isBuiltBeneathEnteredPlaces
		self.slots = slots
		self.slotIndexByDeclaration = slotIndexByDeclaration
		self.nearestEnteredByDeclaration = nearestEnteredByDeclaration
		self.walkStepCount = walkStepCount
	}

	/// In declaration order of each slot's first declaration.
	let slots: [MockEnteredSlot]
	/// By declaration: its slot's position in `slots`, -1 where no path closes on it.
	let slotIndexByDeclaration: [Int32]
	/// By declaration: the nearest name of its configuration where it is off every cycle and enters that place alone.
	let nearestEnteredByDeclaration: [String?]
	/// By declaration: whether its function takes and hands on the entered places.
	let takesEnteredPlacesByDeclaration: [Bool]
	/// The declarations the seven walks that made this took from their work lists, summed: at most seven times the
	/// world's declarations and edges, which a test holds it to.
	let walkStepCount: Int
	/// By declaration: whether its place may be entered along an edge the configurations leave out, or beneath one, and
	/// a construction there, its own or one beneath it, reads a field of its configuration. The walk leaves each such
	/// construction to its initializer's own default, evaluated again each time, so a call of the declaration's function
	/// from a place entered so hands a new configuration (`NodeRecords.mockArgumentsHanded(to:labeled:by:in:slots:)`).
	/// Such a declaration takes the places, which carry whether its place was.
	let mayBeEnteredLeftOutByDeclaration: [Bool]
	/// By declaration: whether its place may be entered left out, as `mayBeEnteredLeftOutByDeclaration` says, in a quiet
	/// subtree built both inside a `@Sendable` function and outside every one, which takes no places: its function takes
	/// whether its place was entered so as a plain argument (`ReservedName.mockIsLeftOutParameterName`), beside its
	/// configuration, and builds with its initializer's defaults where it was, as a function that takes the places does.
	/// A node of the subtree built in place reads its parent's value.
	let readsLeftOutAsParameterByDeclaration: [Bool]
	/// Whether each declaration has a configuration: a path from the root reaches it along no edge the configurations
	/// leave out, or another declaration of its configuration is so reached, whose place it may read as the nearest of its
	/// type. The walk builds one with none with no override, as its construction's defaults leave it, which its record
	/// reads none of.
	let hasConfigurationByDeclaration: [Bool]
	/// By declaration: whether every path from the root reaches it through a fill, whose tree no override reaches. A call
	/// from such a declaration that takes no places enters its child's place left out where it may be, as a fill's does
	/// (`NodeRecords.mockArgumentsHanded(to:labeled:by:in:slots:)`).
	let isBuiltOnlyBeneathFillByDeclaration: [Bool]
	/// Whether some function inside a `@Sendable` one takes the entered places: that function itself, or a function it,
	/// or a function beneath it, builds. The closure
	/// that calls a function that takes them captures the places it hands, and a `@Sendable` function that takes none
	/// captures `mock()`'s own, so `mock()` declares them in their `Sendable` form
	/// (`NodeRecords.mockConfigurationTypeNamesHandedWithPlacesThatMustBeSendable(in:slots:)`).
	let handsPlacesToSendableFunction: Bool
	/// Whether `mock()` declares the places in their `Sendable` form: a `@Sendable` function is handed them
	/// (`handsPlacesToSendableFunction`), or an actor built with its initializer is sent a value a function that takes
	/// them builds, which the places' region must not share with the overrides
	/// (`NodeRecords.mockConfigurationTypeNamesHandedWithPlacesThatMustBeSendable(in:slots:)`).
	let placesMustBeSendable: Bool
	/// By declaration: whether its function is handed the `Sendable` twin of the places
	/// (`MockEnteredPlacesDeclarationForm.sendableBesidePlain`). Empty where `mock()` declares one form of the places: every
	/// function handed them is handed that one. Otherwise the functions that take the places fall into groups, two being
	/// in one group where one builds the other, so each group's functions hand one another its places, and `mock()`
	/// hands each group's first functions its value with none entered; a group in which an actor built with its
	/// initializer is sent a value a function builds, or a function is built inside a `@Sendable` one, takes the
	/// `Sendable` twin, and the others plain places, so that a cycle beneath no actor and outside every `@Sendable`
	/// function keeps the plain configurations it is built of (`handedSendablePlacesBesidePlain(in:takesEnteredPlaces:isInsideSendableFunction:walkStepCount:)`).
	let isHandedSendablePlacesBesidePlainByDeclaration: [Bool]
	/// By declaration: whether its function takes no places and is built by one handed the `Sendable` places, or beneath
	/// one. Its override is a field of a configuration handed with the places, or of one beneath it
	/// (`NodeRecords.mockOverridesStayOutsideSendableFunctions(of:in:)`).
	let isBuiltBeneathEnteredPlacesByDeclaration: [Bool]
	/// Whether every call of a function a path can close on reads its own field before the nearest of its type, as in a
	/// world whose cycles build one concrete type as two types (`buildsTypeOnCycleAsTwoTypes(world:declarationsBuiltAsProperties:)`).
	let readsFieldBeforeNearest: Bool
	/// By slot, in a world whose calls read their own field first (`readsFieldBeforeNearest`): the other slots, in order,
	/// whose declarations the walk keys as the slot's (`MockLowering.cycleNodeKey(of:builtAs:)`), the property type and the
	/// concrete type, under another label. A node of the slot built beneath a place of one of them repeats a node around
	/// it, which 2.4's walk builds reading the nearest configuration of its type, not its own field, even along an edge the
	/// configurations keep. Empty for every slot in every other world, where a call reads the nearest of its type wherever
	/// its configuration is built under several slots.
	let slotsSharingWalkKeyBySlot: [[Int]]
	/// By declaration that takes the places in a public mock's world: the routes to a hole whose structs its function, or
	/// the `@Sendable` function it hands them on to, reads where more than one parent outside every function that takes
	/// the places enters it (`NodeRecords.settleMockRoutes(of:leavingOut:in:slots:seamHoles:heldInstanceProperties:)`); empty in
	/// every other world.
	var routeParametersByDeclaration = [DeclarationID: [MockRouteParameter]]()
	/// The structs of holes' routes that nothing reads once the functions are handed their routes' closures
	/// (`MockRouteStructsLeftUnread`): no body binds them.
	var namesLeftUnreadByRoutes = Set<String>()

	/// Whether `declaration`'s function is handed the places in a form a `@Sendable` function may capture: where a
	/// `@Sendable` function is handed the places and `declaration`'s group is handed the `Sendable` ones.
	func handsSendablePlaces(to declaration: DeclarationID) -> Bool {
		handsPlacesToSendableFunction && (isHandedSendablePlacesBesidePlainByDeclaration.isEmpty || isHandedSendablePlacesBesidePlainByDeclaration[Int(declaration)])
	}

	/// Whether some function on no cycle enters the nearest place of its type alone, whether some function only hands
	/// the places on, and whether some place may be entered left out: what `mock()` declares only where a call uses it
	/// (`MockEnteredSlot.mockEnteredPlacesDeclaration(form:entersNearest:passes:leavesOut:slotCount:)`).
	var use: MockEnteredPlacesUse {
		MockEnteredPlacesUse(
			entersNearest: nearestEnteredByDeclaration.contains { $0 != nil },
			passes: takesEnteredPlacesByDeclaration.indices.contains { takesEnteredPlacesByDeclaration[$0] && slotIndexByDeclaration[$0] < 0 && nearestEnteredByDeclaration[$0] == nil },
			leavesOut: mayBeEnteredLeftOutByDeclaration.contains(true),
			readsFieldBeforeNearest: readsFieldBeforeNearest,
			sharesWalkKeys: slotsSharingWalkKeyBySlot.contains { !$0.isEmpty },
			slotCount: slots.count,
		)
	}

	/// The slots a call of `declaration`'s function hands as those the walk keys as its own (`slotsSharingWalkKeyBySlot`),
	/// nil where there are none.
	func slotsSharingWalkKey(with declaration: DeclarationID) -> [Int]? {
		let sharing = slotsSharingWalkKeyBySlot[Int(slotIndexByDeclaration[Int(declaration)])]
		return sharing.isEmpty ? nil : sharing
	}

	/// By declaration, whether its function is handed the `Sendable` twin of the places, where some group of the functions
	/// that take the places must be handed `Sendable` places and another group need not; empty where every group must, or
	/// none (`isHandedSendablePlacesBesidePlainByDeclaration`). A group must where it builds a value an actor built with its
	/// initializer is sent, or where one of its functions is built inside a `@Sendable` function (`isInsideSendableFunction`,
	/// empty where no `@Sendable` function is handed the places): that function captures the places it hands on, or
	/// `mock()`'s own where its group's first function is handed them with none entered. A group built inside none keeps
	/// the plain places and the plain configurations it is built of, as a cycle beneath no actor does.
	///
	/// Cost: one walk over the declarations that take the places, following each edge between two of them once each way,
	/// and one pass over the groups' declarations (`walkStepCount`).
	private static func handedSendablePlacesBesidePlain(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordCycleFacts, takesEnteredPlaces: [Bool], isInsideSendableFunction: [Bool], walkStepCount: inout Int) -> [Bool] {
		var groupByDeclaration = [Int32](repeating: -1, count: world.declarationCount)
		var groupMustBeSendable = [Bool]()
		let splitsAtSendableFunctions = splitsGroupsAtSendableFunctions(in: world, takesEnteredPlaces: takesEnteredPlaces, isInsideSendableFunction: isInsideSendableFunction, walkStepCount: &walkStepCount)
		// The function inside, where an edge crosses into a `@Sendable` function: one on a cycle opens the `@Sendable` cycle,
		// and a `Sendable` wrapper's own node off every cycle is called by its parent's closure alone.
		func opensSendableGroup(_ inside: DeclarationID) -> Bool {
			world.isOnCycle(inside) || NodeRecords.isBuiltInSendableFunction(inside, in: world)
		}
		for start in 0..<Int32(world.declarationCount) where takesEnteredPlaces[Int(start)] && groupByDeclaration[Int(start)] < 0 {
			let group = Int32(groupMustBeSendable.count)
			var mustBeSendable = false
			groupByDeclaration[Int(start)] = group
			var pending = [start]
			while let declaration = pending.popLast() {
				walkStepCount += 1
				let parents = world.parents(of: declaration).map(\.parent)
				if !isInsideSendableFunction.isEmpty, isInsideSendableFunction[Int(declaration)] {
					mustBeSendable = true
				}
				if parents.contains(where: { NodeRecords.isActorBuiltWithInitializer($0, in: world) }) {
					mustBeSendable = true
				}
				// An edge from a function outside every `@Sendable` function to one inside on a cycle opens the
				// `@Sendable` cycle, which then begins a group of its own. A node inside that is on no cycle and is built
				// outside too keeps the groups joined: its one function is handed the places of each.
				for neighbor in parents + world.edges(from: declaration) where takesEnteredPlaces[Int(neighbor)] && groupByDeclaration[Int(neighbor)] < 0 && !(splitsAtSendableFunctions && isInsideSendableFunction[Int(neighbor)] != isInsideSendableFunction[Int(declaration)] && opensSendableGroup(isInsideSendableFunction[Int(neighbor)] ? neighbor : declaration)) {
					groupByDeclaration[Int(neighbor)] = group
					pending.append(neighbor)
				}
			}
			groupMustBeSendable.append(mustBeSendable)
		}
		guard groupMustBeSendable.contains(true), groupMustBeSendable.contains(false) else { return [] }
		return groupByDeclaration.map { $0 >= 0 && groupMustBeSendable[Int($0)] }
	}

	/// Whether the groups of the functions that take the places part where a function outside every `@Sendable`
	/// function builds one inside (`handedSendablePlacesBesidePlain(in:takesEnteredPlaces:isInsideSendableFunction:walkStepCount:)`).
	/// The `@Sendable` function's group is then handed `mock()`'s `Sendable` places with none entered, so the plain
	/// function's configuration need not be `Sendable`, as the walk's plain function reads the `Sendable` function's
	/// overrides into a local before it. No function inside reaches a place entered outside: a function a `@Sendable` one
	/// calls is `@Sendable` too, so no path inside closes on one outside, and the groups part only where no declaration
	/// inside builds a concrete type that a function outside that takes the places, and builds it above, builds too,
	/// which it would look up as the nearest of its type: the places a call hands hold only the functions above it. A
	/// type built inside and outside where no function outside that builds it is above one inside, as a cycle entered
	/// both inside a `@Sendable` function and beside it, parts them. Otherwise the groups stay joined, and every
	/// configuration handed in them is `Sendable`.
	///
	/// Cost: one walk down from the functions outside that build a type built inside too, following each edge once
	/// (`walkStepCount`).
	private static func splitsGroupsAtSendableFunctions(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts, takesEnteredPlaces: [Bool], isInsideSendableFunction: [Bool], walkStepCount: inout Int) -> Bool {
		guard !isInsideSendableFunction.isEmpty else { return false }
		let declarations = 0..<Int32(world.declarationCount)
		let concreteTypesInside = Set(declarations.filter { isInsideSendableFunction[Int($0)] }.map { world.scope(of: $0).instantiable.concreteInstantiable })
		// The functions outside that take the places and build a type built inside too, and every declaration beneath one.
		let sharedOutside = declarations.filter { takesEnteredPlaces[Int($0)] && !isInsideSendableFunction[Int($0)] && concreteTypesInside.contains(world.scope(of: $0).instantiable.concreteInstantiable) }
		let sharedConcreteTypes = Set(sharedOutside.map { world.scope(of: $0).instantiable.concreteInstantiable })
		var isBeneathSharedOutside = [Bool](repeating: false, count: world.declarationCount)
		var pending = Array(sharedOutside)
		while let declaration = pending.popLast() {
			walkStepCount += 1
			for child in world.edges(from: declaration) where !isBeneathSharedOutside[Int(child)] {
				isBeneathSharedOutside[Int(child)] = true
				pending.append(child)
			}
		}
		return !declarations.contains { isInsideSendableFunction[Int($0)] && isBeneathSharedOutside[Int($0)] && sharedConcreteTypes.contains(world.scope(of: $0).instantiable.concreteInstantiable) }
	}

	/// Whether a cycle of the world builds one concrete type as two types, such as a type and a protocol it fulfills. The
	/// walk closes a cycle on a node around it that builds the same property type and concrete type
	/// (`MockLowering.cycleNodeKey(of:builtAs:)`), and reads its own field at any other node, the nearest override of its
	/// concrete type only where its field is left out; `entering`'s nearest of type answers a slot built under one key as
	/// several, so such a world calls `ReservedName.mockEnteringFieldFirstFunctionName`, whose slots each answer one key
	/// (the world's records refuse it otherwise: `NodeRecordRefusal.cycleMemberBuiltTwoWays`).
	static func buildsTypeOnCycleAsTwoTypes(world: some NodeRecordVariantFacts & NodeRecordCycleFacts, declarationsBuiltAsProperties: some Sequence<(DeclarationID, Property)>) -> Bool {
		var instantiatedTypeByConcreteType = [TypeDescription: TypeDescription]()
		for (declaration, property) in declarationsBuiltAsProperties where world.isOnCycle(declaration) {
			let concreteType = world.scope(of: declaration).instantiable.concreteInstantiable
			let instantiatedType = property.typeDescription.asInstantiatedType
			guard instantiatedTypeByConcreteType[concreteType, default: instantiatedType] == instantiatedType else { return true }
			instantiatedTypeByConcreteType[concreteType] = instantiatedType
		}
		return false
	}

	/// The slots of a world, numbered and named over the world alone: a slot per identity a path of the world can close on, in declaration order, its name its property's label unless an
	/// earlier slot took it, and a nearest-of-type member per configuration the world builds under two identities.
	/// Where `keyedByWalkKey`, also the other slots each slot's walk key is shared by (`slotsSharingWalkKeyBySlot`).
	private static func worldSlots(of world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordCycleFacts, declarationsBuiltAsProperties: some Sequence<(DeclarationID, Property)>, keyedByWalkKey: Bool, configurationBuilt: (DeclarationID) -> MockEnteredConfiguration) -> (slots: [MockEnteredSlot], slotIndexByDeclaration: [Int32], nearestName: (MockEnteredConfiguration) -> String?, slotsSharingWalkKeyBySlot: [[Int]]) {
		// The identities a path can close on: of each declaration on a cycle that is built as a property.
		var closableIdentities = Set<CycleID>()
		for (declaration, _) in declarationsBuiltAsProperties where world.isOnCycle(declaration) {
			closableIdentities.insert(world.cycle(of: declaration))
		}
		// A slot answers for a cycle as cycle validation keys it, the property and the concrete type, also in a world whose
		// calls read their own field first (`readsFieldBeforeNearest`): a call returns to the place of its slot, as 2.4's walk
		// calls the function of the node around it of the same property. A node that only repeats a node's walk key
		// (`MockLowering.cycleNodeKey(of:builtAs:)`), such as a `@Sendable` builder beneath a plain one of the type, or the
		// type beneath a protocol it fulfills, is built where it is, beneath the places entered above it, and reads the
		// nearest configuration of its type, as the walk builds such a node in a function of its own: its call is handed
		// the other slots of its walk key, a place of which entered above makes it such a node.
		var slotIndexByIdentity = [CycleID: Int32]()
		var slotsByWalkKey = [String: [Int]]()
		var walkKeyBySlot = [String]()
		var slotIndexByDeclaration = [Int32](repeating: -1, count: world.declarationCount)
		var labelsAndConfigurations = [(label: String, configuration: MockEnteredConfiguration)]()
		// The identities that build each configuration, a twin once: where a slot's configuration is built under another,
		// a new place of the slot reads the nearest of them.
		// Counted by cycle in every world: the walk reads the nearest place of a type built again off its own cycle, also
		// where the declarations it is built by close on one walk key.
		var identitiesByConfiguration = [MockEnteredConfiguration: Set<CycleID>]()
		for (declaration, _) in declarationsBuiltAsProperties {
			identitiesByConfiguration[configurationBuilt(declaration), default: []].insert(world.cycle(of: declaration))
		}
		for (declaration, property) in declarationsBuiltAsProperties where closableIdentities.contains(world.cycle(of: declaration)) {
			let identity = world.cycle(of: declaration)
			if let index = slotIndexByIdentity[identity] {
				slotIndexByDeclaration[Int(declaration)] = index
			} else {
				let index = Int32(labelsAndConfigurations.count)
				slotIndexByIdentity[identity] = index
				slotIndexByDeclaration[Int(declaration)] = index
				labelsAndConfigurations.append((property.label, configurationBuilt(declaration)))
				if keyedByWalkKey {
					let walkKey = MockLowering.cycleNodeKey(of: property, builtAs: world.scope(of: declaration).instantiable)
					slotsByWalkKey[walkKey, default: []].append(Int(index))
					walkKeyBySlot.append(walkKey)
				}
			}
		}
		let slotsSharingWalkKeyBySlot = keyedByWalkKey
			? walkKeyBySlot.enumerated().map { slot, walkKey in slotsByWalkKey[walkKey, default: []].filter { $0 != slot } }
			: [[Int]](repeating: [], count: labelsAndConfigurations.count)
		// A label taken by an earlier slot, and a configuration's nearest place, are named by a slot's position, so that
		// no name follows another type's spelling.
		var labelsTaken = Set<String>()
		var nearestNameByConfiguration = [MockEnteredConfiguration: String]()
		let slots = labelsAndConfigurations.enumerated().map { index, labelAndConfiguration in
			let name = labelsTaken.insert(labelAndConfiguration.label).inserted ? labelAndConfiguration.label : "\(ReservedName.builderFunctionNamePrefix)slot\(index)"
			let configuration = labelAndConfiguration.configuration
			let nearestOfTypeSlotName: String? = if identitiesByConfiguration[configuration, default: []].count > 1 {
				nearestNameByConfiguration[configuration, default: "\(ReservedName.builderFunctionNamePrefix)nearest\(index)"]
			} else {
				nil
			}
			nearestNameByConfiguration[configuration] = nearestOfTypeSlotName
			return MockEnteredSlot(name: name, configurationType: configuration.type, nearestOfTypeSlotName: nearestOfTypeSlotName)
		}
		let nearestNames = nearestNameByConfiguration
		return (slots, slotIndexByDeclaration, { nearestNames[$0] }, slotsSharingWalkKeyBySlot)
	}

	/// By declaration: whether a path from the root reaches it along no edge the configurations leave out
	/// (`NodeRecords.mockConfigurationLeavesOut(_:builtBy:in:)`), each following an edge once, counted in `walkStepCount`. In
	/// a world with no cycle, it is whether the declaration has a configuration: one reached only beneath such an edge has
	/// no place of its type to read one from, and the walk builds it with no override.
	static func isReachedAlongKeptEdgesByDeclaration(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordCycleFacts, walkStepCount: inout Int) -> [Bool] {
		var isReachedAlongKeptEdges = [Bool](repeating: false, count: world.declarationCount)
		isReachedAlongKeptEdges[Int(world.rootDeclaration)] = true
		var pendingConfigured = [world.rootDeclaration]
		while let declaration = pendingConfigured.popLast() {
			walkStepCount += 1
			for child in world.edges(from: declaration) where !isReachedAlongKeptEdges[Int(child)] && !NodeRecords.mockConfigurationLeavesOut(child, builtBy: declaration, in: world) {
				isReachedAlongKeptEdges[Int(child)] = true
				pendingConfigured.append(child)
			}
		}
		return isReachedAlongKeptEdges
	}
}

/// Whether a function of a mock's tree takes the places its cycles entered above it, in the one `__safeDI_entered`
/// argument, and hands them on (`NodeRecords.mockEnteredPlacesForm(of:in:)`).
enum MockEnteredPlacesForm: Hashable, Sendable {
	/// The function takes no entered places: it reads its configuration where its parent holds it.
	case takesNoPlaces
	/// The function takes its configuration with the places entered above it, and hands them on.
	case takesAndHandsOn
}

/// Which of the functions a mock root declares for the places its cycles enter its calls use, beside the one that looks
/// a slot up.
struct MockEnteredPlacesUse: Hashable, Sendable {
	/// Whether some call enters the nearest place of its function's type alone.
	let entersNearest: Bool
	/// Whether some call only hands the places on.
	let passes: Bool
	/// Whether some call enters a place left out, or from one entered so.
	let leavesOut: Bool
	/// Whether the calls read their own field before the nearest of their type (`MockEnteredSlots.readsFieldBeforeNearest`).
	let readsFieldBeforeNearest: Bool
	/// Whether some call hands the other slots of its walk key (`MockEnteredSlots.slotsSharingWalkKeyBySlot`).
	let sharesWalkKeys: Bool
	/// How many slots the calls enter: a call names its slot by its position among them.
	let slotCount: Int
}

/// A configuration a new place of a mock's cycle may read (`MockEnteredSlots`): a concrete type, built the one way.
struct MockEnteredConfiguration: Hashable, Sendable {
	let type: TypeDescription
	let isBuiltWithHandWrittenMock: Bool
}

/// A struct of a hole's route that the one `@Sendable` function of a node that takes a public mock's places makes a member
/// call on, where each parent outside every function that takes the places reaches the node by a route of its own: the
/// function takes a closure that makes the call on the struct of the route it was entered by, and each parent hands its
/// own, so no parent's place reads the struct another parent's place binds. A function that hands the places on to the
/// node takes the closure too, and hands on the one it was handed.
struct MockRouteParameter: Hashable, Sendable {
	/// The parameter's name: the member call's binding, which the function binds of the closure, and a suffix.
	let name: String
	/// The member call's binding, which the function binds of the closure.
	let boundName: String
	/// The closure's type: a `@Sendable` closure that returns what the member call binds.
	let type: TypeDescription
	/// The node whose function binds the member call of the closure.
	let readBy: DeclarationID
	/// What each parent that enters the node's route hands the function it calls: a closure that makes the member call on
	/// the struct of its own route.
	let valueByEntry: [MockRouteEntry: ValuePath]
	/// The structs the closures of `valueByEntry` read, each in the body of the parent that hands it.
	let namesRead: Set<String>
}

/// The nodes whose `@Sendable` functions may be handed closures of their routes to a hole
/// (`NodeRecords.mockRouteNodes(in:slots:seamHoles:heldInstanceProperties:)`), each with the closures found for it with the
/// structs left unread so far (`NodeRecords.settleMockRoutes(of:leavingOut:in:slots:seamHoles:heldInstanceProperties:)`).
/// A round settles again only the nodes whose member calls bind a struct whose being left unread changed, since a node's
/// closures read nothing else of the structs left unread. Holds, for the one world it is made for, each node's member
/// calls, climb and closures until the closures are handed (`MockEnteredSlots.routeParametersByDeclaration`).
struct MockRouteNodes {
	/// A node that takes the places a public mock's cycles enter.
	struct Node {
		let declaration: DeclarationID
		/// The member calls at the top of the node's function, before any struct is left unread.
		let bindings: [SeamHoles.ValuesBinding]
		/// The climb from the node, found the first time its member calls read a struct of its routes.
		var climb: Climb?
		/// The closures the node's function reads, with the structs left unread when the node was last settled.
		var parameters = [MockRouteParameter]()
		/// The functions handed `parameters`: the node's own and those of its cycle that hand them on to it.
		var functionsHandedParameters = [DeclarationID]()
		/// Whether the node's routes read a struct a member call taking values makes (`MockRoutes.routesAMemberCallTakingValues`).
		var routesAMemberCallTakingValues = false
	}

	/// The functions that hand the places on to a node, the node's first, and each parent outside them that enters one of
	/// them, with its route's path and the bindings of structs made on the route; no entries where the node is entered other
	/// than through these functions, or by one route alone.
	struct Climb {
		let handingOn: [DeclarationID]
		let entries: [(entry: MockRouteEntry, routePath: [Property], definitions: [String: SeamHoles.ValuesBinding])]
	}

	init(nodes: [Node]) {
		self.nodes = nodes
		var nodeIndicesByBindingName = [String: [Int]]()
		for (index, node) in nodes.enumerated() {
			for binding in node.bindings {
				nodeIndicesByBindingName[binding.bindingName, default: []].append(index)
			}
		}
		self.nodeIndicesByBindingName = nodeIndicesByBindingName
	}

	/// The closures each function takes, each node's in declaration order, and whether a route reads a struct no closure
	/// carries yet.
	var routes: MockRoutes {
		var routes = MockRoutes()
		routes.routesAMemberCallTakingValues = nodes.contains(where: \.routesAMemberCallTakingValues)
		for node in nodes {
			for function in node.functionsHandedParameters {
				routes.parametersByDeclaration[function, default: []] += node.parameters
			}
		}
		return routes
	}

	/// Settles each node whose member calls bind a name in `changedNames`, or every node where it is `nil`, with the structs
	/// `namesLeftUnread` left out, and returns how what the closures stand for and read changed.
	mutating func settle(
		namesChanged changedNames: Set<String>?,
		leavingOut namesLeftUnread: Set<String>,
		in world: some NodeRecordSources & NodeRecordMockLoopFacts,
		slots: MockEnteredSlots,
		seamHoles: SeamHoles,
		heldInstanceProperties: HeldInstanceProperties,
	) -> MockRouteStructsLeftUnread.Changes {
		var touched = Set<Int>()
		for name in changedNames ?? Set(nodeIndicesByBindingName.keys) {
			touched.formUnion(nodeIndicesByBindingName[name, default: []])
		}
		var changes = MockRouteStructsLeftUnread.Changes()
		// Each node's closures are settled apart from every other's, and the changes are summed, so the order is no matter.
		for index in touched {
			let property = world.property(of: nodes[index].declaration)
			changes.add(nodes[index].parameters, of: property, change: -1)
			NodeRecords.settleMockRoutes(of: &nodes[index], leavingOut: namesLeftUnread, in: world, slots: slots, seamHoles: seamHoles, heldInstanceProperties: heldInstanceProperties)
			changes.add(nodes[index].parameters, of: property, change: 1)
		}
		return changes
	}

	private var nodes: [Node]
	/// The nodes whose member calls bind each name.
	private let nodeIndicesByBindingName: [String: [Int]]
}

/// The structs of holes' routes that nothing reads once closures a function is handed (`MockRouteParameter`) stand for
/// some of the tree's bindings (`SeamHoles.RouteStructReads`): a binding of a struct a closure the function of its key's
/// last property is handed makes reads nothing. A name a site, a route's last member, a closure or a binding still read
/// reads is read; a name is unread where something read it and every binding that reads it is one a closure stands for
/// or is of a name unread. Each update looks again only at the names beneath what changed: the structs the bindings whose
/// closures came or went read, and the names closures began or stopped reading, with every name the bindings of those
/// names read, down. The names unread above them, which nothing beneath changes, stay as they were.
struct MockRouteStructsLeftUnread {
	/// How what the closures of the nodes settled stand for and read changed, as counts of closures.
	struct Changes {
		/// For each property and binding name, how many more closures the property's functions are handed stand for it.
		var boundByClosures = [Property: [String: Int]]()
		/// For each name, how many more closures read it.
		var readByClosures = [String: Int]()

		mutating func add(_ parameters: [MockRouteParameter], of property: Property?, change: Int) {
			for parameter in parameters {
				if let property {
					boundByClosures[property, default: [:]][parameter.boundName, default: 0] += change
				}
				for name in parameter.namesRead {
					readByClosures[name, default: 0] += change
				}
			}
		}
	}

	init(_ reads: SeamHoles.RouteStructReads) {
		self.reads = reads
		isReplaced = [Bool](repeating: false, count: reads.bindings.count)
	}

	/// The names nothing reads.
	private(set) var names = Set<String>()

	/// Applies `changes` and returns the names whose being unread changed.
	mutating func update(with changes: Changes) -> Set<String> {
		// The names beneath a change: those the bindings a closure began or stopped standing for read, and those a closure
		// began or stopped reading.
		var changedNames = [String]()
		for (property, changeByName) in changes.boundByClosures {
			for (name, change) in changeByName where change != 0 {
				let before = closureCounts[property, default: [:]][name, default: 0]
				closureCounts[property, default: [:]][name] = before + change
				if (before > 0) != (before + change > 0) {
					for index in reads.indicesByPropertyAndName[property]?[name] ?? [] {
						isReplaced[index] = before + change > 0
						changedNames += reads.bindings[index].reads
					}
				}
			}
		}
		for (name, change) in changes.readByClosures where change != 0 {
			let before = readingClosureCounts[name, default: 0]
			readingClosureCounts[name] = before + change
			if (before > 0) != (before + change > 0) {
				changedNames.append(name)
			}
		}
		var region = Set<String>()
		while let name = changedNames.popLast() {
			guard region.insert(name).inserted else { continue }
			GenerationWork.record(1, by: .routingHoleBuildersThroughCycleFunctions)
			for index in reads.indicesByName[name, default: []] {
				changedNames += reads.bindings[index].reads
			}
		}
		// Every name of the region is found again, each when every binding that reads it is known to read nothing: looked at
		// once to start and again whenever a binding that reads it is found unread.
		let unreadBefore = names.intersection(region)
		names.subtract(region)
		var pending = Array(region)
		while let name = pending.popLast() {
			GenerationWork.record(1, by: .routingHoleBuildersThroughCycleFunctions)
			guard !names.contains(name), !reads.namesReadBySites.contains(name), readingClosureCounts[name, default: 0] == 0, let readers = reads.readersByName[name], readers.allSatisfy({ isReplaced[$0] || names.contains(reads.bindings[$0].name) }) else { continue }
			names.insert(name)
			for index in reads.indicesByName[name, default: []] where !isReplaced[index] {
				pending += reads.bindings[index].reads
			}
		}
		return unreadBefore.symmetricDifference(names.intersection(region))
	}

	private let reads: SeamHoles.RouteStructReads
	/// Whether a closure stands for each binding of `reads`.
	private var isReplaced: [Bool]
	/// How many closures stand for each property's bindings of each name.
	private var closureCounts = [Property: [String: Int]]()
	/// How many closures read each name.
	private var readingClosureCounts = [String: Int]()
}

/// The closures of holes' routes a public mock's `@Sendable` cycle functions are handed (`MockRouteNodes.routes`).
struct MockRoutes: Sendable {
	/// The closures each function takes, keyed by its declaration.
	var parametersByDeclaration = [DeclarationID: [MockRouteParameter]]()
	/// Whether a function entered by more than one route reads a struct of each route's own that a member call taking
	/// values makes, which no closure carries yet: the world is refused (`NodeRecordRefusal.notLaidOut`).
	var routesAMemberCallTakingValues = false
}

/// A call that enters the route of a `MockRouteParameter`: the parent and the function it calls, one of those that take
/// the closure. A parent may enter two of them, each by a route of its own.
struct MockRouteEntry: Hashable, Sendable {
	let parent: DeclarationID
	let entered: DeclarationID
}
