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

extension SeamSignature.Places {
	/// What a site's hole holds along one route to its owner level, read off the place graph alone: its fields, the labels
	/// whose nearest declaration no field of the place carries, and the declarations a fill's field hides. The per-site
	/// hole contents from facts (`SeamSiteWalk`) and the places oracle of the tests both read it, so the two never differ.
	/// One pass up the route per site: linear in the route's levels and their declarations.
	public struct RouteAnswers: Sendable {
		public let route: Route
		/// The labels the route's levels declare.
		public private(set) var labels = Set<String>()
		public private(set) var fields = [SeamSignature.Hole.Field]()
		/// The answers of the labels whose nearest declaration is no field of the place, in binding order.
		public private(set) var uncarried = [Answer]()
		/// The labels of `uncarried` that a `@Sendable` function on the route keeps from the place.
		public private(set) var labelsBoundOutsideSendableFunction = Set<String>()
		public private(set) var hiddenByFields = [SeamSignature.Hole.DeclarationHiddenByField]()
		/// The labels whose nearest declaration is a fill's field bound from a parameter of the filled seam.
		public private(set) var labelsOfFillFieldsHiding = Set<String>()
		/// The nearest declaration of each label, by its position on the route and its index among its level's declarations.
		public private(set) var nearest = [String: (position: Int, declaration: Int)]()
		/// The positions on the route whose level opens a `@Sendable` function, in route order.
		public private(set) var openingPositions = [Int]()
		/// By the level of what a fill builds, the fill's entry level, for each fill whose function a closing call opens on this
		/// route alone.
		public private(set) var entryLevelByLevelOfFillOpened = [Int: Int]()

		/// - Parameter cycleParameterLabelsAtPosition: Where a variant's levels list the cycle parameters its function takes at
		///   any of its places, the labels the function takes at each position's place, in the order it takes them: a cycle
		///   parameter the place does not take is no declaration of the route. `nil` where each level's list is its place's.
		/// - Parameter fillEntriesOpenedByClosingCalls: The positions of the fills' entry levels whose fill builds its type in a
		///   `@Sendable` function on this route alone, which the level itself doesn't say, each with the labels that
		///   the calls of its loop hand that function, which the builders of its places are handed on.
		/// - Parameter labelsHandedToLevelsOpenedByClosingCalls: The positions of the levels whose function only a closing call
		///   makes `@Sendable`, each with the labels that the calls of its loop hand that function. It takes them as parameters
		///   on every route, so a value of such a label that is bound above it is no value outside it.
		public init(route: Route, siteOpensSendableFunction: Bool, places: SeamSignature.Places, cycleParameterLabelsAtPosition: [[String]]? = nil, fillEntriesOpenedByClosingCalls: [Int: Set<String>] = [:], labelsHandedToLevelsOpenedByClosingCalls: [Int: Set<String>] = [:]) {
			self.route = route
			// The order the labels are bound in: a label bound again moves to its later place.
			var labelsInBindingOrder = [String]()
			for (position, level) in route.levels.enumerated() {
				let declarations = places.declarationsBeforeAnyNextProperty(ofLevel: level)
				var indices = Array(declarations.indices)
				if let labelsTaken = cycleParameterLabelsAtPosition?[position], let firstParameter = indices.first(where: { declarations[$0].isCycleParameter }) {
					// The parameters the place takes stand where the level lists its first, in the order the place takes them.
					let taken = labelsTaken.compactMap { label in declarations.firstIndex { $0.isCycleParameter && $0.field.property.label == label } }
					indices = indices.filter { !declarations[$0].isCycleParameter || $0 == firstParameter }.flatMap { $0 == firstParameter ? taken : [$0] }
				}
				for index in indices {
					let declaration = declarations[index]
					let label = declaration.field.property.label
					if nearest.updateValue((position, index), forKey: label) != nil {
						labelsInBindingOrder.removeAll { $0 == label }
					}
					labelsInBindingOrder.append(label)
				}
			}
			labels = Set(labelsInBindingOrder)
			// The innermost `@Sendable` function the route opens below each position: a level's own declarations are inside the
			// function it opens.
			openingPositions = route.levels.indices.filter { places.levels[route.levels[$0]].opensSendableFunction != nil || fillEntriesOpenedByClosingCalls[$0] != nil }
			// A closing call opens a fill's function inside the fill's closure, which binds the fill's fields: the function of the
			// level of what the fill builds, next on the route. The bound keeps a route that ends at the entry from trapping; no
			// route of a test does.
			func functionLevel(ofOpeningAt position: Int) -> Int {
				route.levels[fillEntriesOpenedByClosingCalls[position] != nil && position + 1 < route.levels.count ? position + 1 : position]
			}
			for position in openingPositions where fillEntriesOpenedByClosingCalls[position] != nil {
				entryLevelByLevelOfFillOpened[functionLevel(ofOpeningAt: position)] = route.levels[position]
			}
			// The last opening is the innermost function around a place, whichever the label, but for one that takes the label.
			let openingsThatTakeLabels = openingPositions.reversed().prefix { labelsHandedToLevelsOpenedByClosingCalls[$0] != nil }.count
			if openingsThatTakeLabels > 0 {
				GenerationWork.record(openingsThatTakeLabels * labelsInBindingOrder.count, by: .findingValuesOfLaterRounds)
			}
			for label in labelsInBindingOrder {
				guard let (position, index) = nearest[label] else { continue }
				let level = route.levels[position]
				guard places.isBoundBeforeNextProperty(level: level, declaration: index) else {
					uncarried.append(.uncarried(level: level, declaration: index))
					continue
				}
				let declaration = places.declaration(level: level, declaration: index)
				let isBoundOutsideFillsFunction = fillEntriesOpenedByClosingCalls[position].map { !$0.contains(label) } ?? false
				let innermostFunction: Int? = if siteOpensSendableFunction {
					Answer.siteFunction
				} else if let opening = openingPositions.last(where: { labelsHandedToLevelsOpenedByClosingCalls[$0]?.contains(label) != true }),
				          opening > position || opening == position && isBoundOutsideFillsFunction
				{
					functionLevel(ofOpeningAt: opening)
				} else {
					nil
				}
				guard let innermostFunction else {
					fields.append(declaration.field)
					if let hiding = declaration.fillFieldHiding {
						labelsOfFillFieldsHiding.insert(label)
						if let hidden = Self.declaration(before: index, at: position, ofLabel: label, along: route, places: places),
						   hidden.field.property != declaration.field.property
						{
							let calledSeam = if case let .boundByPassingUpSeam(_, _, place) = hidden.reason {
								place.seamType
							} else {
								hiding.calledSeam
							}
							hiddenByFields.append(SeamSignature.Hole.DeclarationHiddenByField(
								property: hidden.field.property,
								declaringType: hidden.field.declaringType,
								declarationLocation: hidden.field.declarationLocation,
								calledSeam: calledSeam,
								receivingSeam: hiding.receivingSeam,
							))
						}
					}
					continue
				}
				// A parameter of the seam is the caller's own, which a fill reads from its own scope.
				guard !declaration.isSeamParameter else { continue }
				uncarried.append(.boundOutsideSendableFunction(level: level, declaration: index, functionLevel: innermostFunction))
				labelsBoundOutsideSendableFunction.insert(label)
			}
		}

		/// The declaration of `label` the route binds last before the declaration at `index` of the level at `position`.
		private static func declaration(before index: Int, at position: Int, ofLabel label: String, along route: Route, places: SeamSignature.Places) -> Declaration? {
			for (candidatePosition, level) in route.levels.enumerated().prefix(position + 1).reversed() {
				let declarations = places.declarationsBeforeAnyNextProperty(ofLevel: level)
				let end = candidatePosition == position ? index : declarations.count
				if let earlier = declarations[..<end].lastIndex(where: { $0.field.property.label == label }) {
					return places.declaration(level: level, declaration: earlier)
				}
			}
			return nil
		}
	}
}
