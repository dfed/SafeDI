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
		let root = places.drafts.world.rootVariant(0)
		var stack: [(generator: ScopeGenerator, cursor: (level: SeamPlacesLevelID, variant: VariantID)?, isInSendableFamily: Bool)] = [(tree, (SeamPlacesLevelID(variant: root, edge: SeamPlacesLevelID.seamRootTop), root), false)]
		while let (generator, cursor, isInSendableFamily) = stack.popLast() {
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
					carriedCursorMismatches += carried == SeamPlacesCursor(level: cursor.level, variant: cursor.variant) ? 0 : 1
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
				// The child of a fill's root is the hole's property again, at the fill's own level.
				let childCursor = if let step = SeamPlacesRouteStep.step(to: child, from: generator) {
					places.level(of: step, from: cursor.variant).map { (level: $0.level, variant: $0.callee) }
				} else {
					cursor
				}
				stack.append((child, childCursor, childIsInSendableFamily))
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
	}
}
