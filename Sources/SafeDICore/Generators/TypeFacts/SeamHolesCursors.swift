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

/// What each reader of a seam's `SeamHoles` answered in one built tree, grouped by the place graph's cursor: the level of
/// the edge a generator is built at (`SeamPlacesLevelID`), stepped down from the seam's root one edge at a time
/// (`SeamAssembledPlaces.level(of:from:)`), with the `Sendable` family beside it. A reader whose answers are one per
/// cursor can be answered from the graph without the generator's path; one with a cursor answered two ways cannot yet.
/// The place graph's test read, deleted when every reader is answered by cursor: computed only while the tests observe
/// a seam's places (`SeamPlaceLevels.observer`).
public struct SeamHolesCursorReport: Sendable, Equatable {
	/// One reader's answers.
	public struct Reader: Sendable, Equatable {
		/// The reader, as `SeamHoles` names it.
		public let name: String
		/// The cursors at which the tree reads it.
		public let cursors: Int
		/// The cursors at which two generators of the tree got different answers.
		public let cursorsAnsweredTwoWays: Int
		/// The cursors at which two generators of one family got different answers.
		public let cursorsAnsweredTwoWaysInOneFamily: Int
	}

	/// Each reader's answers, in name order.
	public let readers: [Reader]
	/// The generators the walk visited: one per path of the tree.
	public let visits: Int
	/// The generators the cursor could not reach: a step that leaves the drafts' edges, or a fill named by a key two fills
	/// of one call share, and everything beneath it.
	public let cursorMisses: Int
	/// The sites whose generator carries the cursor its construction stepped to (`ScopeGenerator.sitePlacesCursor`).
	public let carriedCursors: Int
	/// The sites whose carried cursor is not the one this walk steps to: each is a defect of the cursor's construction.
	public let carriedCursorMismatches: Int
	/// Where the stored signature's places are the facts', so that a case's index in this pass's places is its index in
	/// the stored signature: the sites whose own case is a stored case holding the site's hole, found by the cursor's owner
	/// declaration and hole edge and the family the cursor carries, or the place's own `Sendable` wrapper (the facts'
	/// family, `SeamPlacesCaseAssembly.PlacesInTreeFold`), with no spelling compared.
	public let holesFoundByStoredCaseIndex: Int
	/// The sites with a carried cursor whose own case at the cursor is no stored case with a hole.
	public let holesNotFoundByStoredCaseIndex: Int
	/// The sites found by stored case index some hole of whose case emits otherwise than the hole the site's path gives,
	/// so that no hole of the case can stand for them all.
	public let holesFoundByStoredCaseIndexEmittingOtherwise: Int
	/// The sites whose family, as `holes(of:)` places them, is not the one their carried cursor gives
	/// (`SeamPlacesCursor.isInSendableFunction`), which construction knows before the scopes beneath are built.
	public let holesWhoseFamilyIsNotKnownFromAbove: Int

	/// The answers of the tree rooted at `tree`, the tree a pass of the seam built, by the cursor `places`' drafts step.
	init(tree: ScopeGenerator, places: SeamAssembledPlaces) {
		struct Key: Hashable {
			let reader: String
			let level: SeamPlacesLevelID
			let isInSendableFamily: Bool
		}
		var answersByKey = [Key: Set<String>]()
		var visits = 0
		var cursorMisses = 0
		var carriedCursors = 0
		var carriedCursorMismatches = 0
		var holesWhoseFamilyIsNotKnownFromAbove = 0
		var holesFoundByStoredCaseIndex = 0
		var holesNotFoundByStoredCaseIndex = 0
		var holesFoundByStoredCaseIndexEmittingOtherwise = 0
		var storedHolesOfCase = [Int: [SeamSignature.Hole]]()
		// The holes of each case of the stored signature the tree was built from.
		let storedSignature: SeamSignature? = if case let .root(_, seamRoot) = tree.scopeData {
			seamRoot?.signature
		} else {
			nil
		}
		for (hole, caseIndex) in zip(storedSignature?.holes ?? [], storedSignature?.caseIndexByHole ?? []) {
			storedHolesOfCase[caseIndex, default: []].append(hole)
		}
		func emitted(_ hole: SeamSignature.Hole?) -> String {
			String(reflecting: hole.map { [$0.builderLabel, $0.internalName, String(reflecting: $0.wrapperFunctionName), String(reflecting: $0.isSendable), String(reflecting: $0.enumPlace.map { [$0.enumTypeName, $0.caseName, String(reflecting: $0.memberValuesTypeName), String(reflecting: $0.values)] })] })
		}
		let root = places.drafts.world.rootVariant(0)
		var stack: [(generator: ScopeGenerator, cursor: (level: SeamPlacesLevelID, variant: VariantID)?, isInSendableFamily: Bool, isBuiltInSendableFunction: Bool)] = [(tree, (SeamPlacesLevelID(variant: root, edge: SeamPlacesLevelID.seamRootTop), root), false, false)]
		while let (generator, cursor, isInSendableFamily, isBuiltInSendableFunction) = stack.popLast() {
			visits += 1
			guard let cursor else {
				cursorMisses += 1
				continue
			}
			func record(_ reader: String, _ answer: String) {
				answersByKey[Key(reader: reader, level: cursor.level, isInSendableFamily: isInSendableFamily), default: []].insert(answer)
			}
			switch generator.scopeData {
			case let .hole(_, _, site):
				if let carried = generator.sitePlacesCursor {
					carriedCursors += 1
					carriedCursorMismatches += carried.level == cursor.level && carried.variant == cursor.variant ? 0 : 1
					// The family the facts give the site (`SeamPlacesCaseAssembly.PlacesInTreeFold`): the one its cursor carries,
					// or the place's own `Sendable` wrapper.
					let isInSendableFamilyByFacts = carried.isInSendableFunction || generator.property?.propertyType.isSendable == true
					let declaration = places.drafts.world.declaration(of: carried.level.variant)
					holesWhoseFamilyIsNotKnownFromAbove += (isBuiltInSendableFunction || generator.property?.propertyType.isSendable == true) == isInSendableFamilyByFacts ? 0 : 1
					if let ownCase = places.ownCaseByKey[SeamPlacesCaseAssembly.OwnKey(declaration: declaration, edge: carried.level.edge, isSendable: isInSendableFamilyByFacts)], let holes = storedHolesOfCase[ownCase] {
						holesFoundByStoredCaseIndex += 1
						holesFoundByStoredCaseIndexEmittingOtherwise += holes.allSatisfy { emitted($0) == emitted(site) } ? 0 : 1
					} else {
						holesNotFoundByStoredCaseIndex += 1
					}
				}
				record("site.builderLabel", String(reflecting: site?.builderLabel))
				record("site.internalName", String(reflecting: site?.internalName))
				record("site.fields", String(reflecting: site?.fields))
				record("site.uncarriedDeclarations", String(reflecting: site?.uncarriedDeclarations.map(\.property)))
				record("site.enumPlace", String(reflecting: site?.enumPlace.map { [$0.enumTypeName, $0.caseName, String(reflecting: $0.memberValuesTypeName), String(reflecting: $0.values)] }))
				record("routeMembers.last", String(reflecting: generator.siteRouteMembers.last))
				record("carrierSite", String(reflecting: generator.siteCarrierUse))
			case .root, .property:
				record("valuesBindings", String(reflecting: generator.valuesBindings))
				record("memberCallsInsideFunction", String(reflecting: generator.memberCallsInsideFunction))
			case .alias, .fill:
				break
			}
			for child in generator.children.reversed() {
				let childIsInSendableFamily = isInSendableFamily || child.buildsInSendableFunction || (child.property?.propertyType.isSendable ?? false)
				// As `holes(of:)` places a site: beneath a scope whose builder function is `@Sendable`, or a `@Sendable` fill.
				let fillIsSendable = child.fillKey != nil && generator.buildsInSendableFunction(ofFill: child)
				let childIsBuiltInSendableFunction = isBuiltInSendableFunction || child.buildsInSendableFunction || fillIsSendable
				// The child of a fill's root is the hole's property again, at the fill's own level.
				let childCursor = if let step = SeamPlacesRouteStep.step(to: child, from: generator) {
					places.level(of: step, from: cursor.variant).map { (level: $0.level, variant: $0.callee) }
				} else {
					cursor
				}
				stack.append((child, childCursor, childIsInSendableFamily, childIsBuiltInSendableFunction))
			}
		}
		var readers = [String: (cursors: Set<SeamPlacesLevelID>, twoWays: Set<SeamPlacesLevelID>, twoWaysInOneFamily: Int, answers: [SeamPlacesLevelID: Set<String>])]()
		for (key, answers) in answersByKey {
			readers[key.reader, default: ([], [], 0, [:])].cursors.insert(key.level)
			readers[key.reader]?.answers[key.level, default: []].formUnion(answers)
			if answers.count > 1 {
				readers[key.reader]?.twoWaysInOneFamily += 1
			}
		}
		self.readers = readers.keys.sorted().compactMap { name in
			readers[name].map { reader in
				Reader(
					name: name,
					cursors: reader.cursors.count,
					cursorsAnsweredTwoWays: reader.answers.values.count { $0.count > 1 },
					cursorsAnsweredTwoWaysInOneFamily: reader.twoWaysInOneFamily,
				)
			}
		}
		self.visits = visits
		self.cursorMisses = cursorMisses
		self.carriedCursors = carriedCursors
		self.carriedCursorMismatches = carriedCursorMismatches
		self.holesWhoseFamilyIsNotKnownFromAbove = holesWhoseFamilyIsNotKnownFromAbove
		self.holesFoundByStoredCaseIndex = holesFoundByStoredCaseIndex
		self.holesNotFoundByStoredCaseIndex = holesNotFoundByStoredCaseIndex
		self.holesFoundByStoredCaseIndexEmittingOtherwise = holesFoundByStoredCaseIndexEmittingOtherwise
	}
}
