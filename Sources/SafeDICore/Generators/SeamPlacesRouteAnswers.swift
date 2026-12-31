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
		public private(set) var fields = [SeamSignature.Hole.Field]()
		/// The answers of the labels whose nearest declaration is no field of the place, in binding order.
		public private(set) var uncarried = [Answer]()
		/// The labels of `uncarried` that a `@Sendable` function on the route keeps from the place.
		public private(set) var labelsBoundOutsideSendableFunction = Set<String>()
		/// Where the route binds each label that a `@Sendable` function keeps from the place but whose value the seam’s caller has
		/// itself, since the seam hands its own parameter on to the library type whose place this is on the way to. A loop that
		/// comes back through that type can hand it another value (`labelsReboundByLoops`).
		public private(set) var positionsHandedOnByCalls = [String: Int]()
		public private(set) var hiddenByFields = [SeamSignature.Hole.DeclarationHiddenByField]()
		/// The labels whose nearest declaration is a fill's field bound from a parameter of the filled seam.
		public private(set) var labelsOfFillFieldsHiding = Set<String>()
		/// The positions on the route whose level opens a `@Sendable` function, in route order.
		public private(set) var openingPositions = [Int]()
		/// The entry level of the fill whose function, opened by a closing call on this route alone, is the innermost of
		/// `openingPositions`. `nil` where a level itself opens the innermost one.
		public private(set) var levelOfLastFillOpened: Int?

		/// - Parameter cycleParameterLabelsAtPosition: Where a variant's levels list the cycle parameters its function takes at
		///   any of its places, the labels the function takes at each position's place, in the order it takes them: a cycle
		///   parameter the place does not take is no declaration of the route, but where a closing call makes the function
		///   `@Sendable` (`Level.isMadeSendableByClosingCall`). `nil` where each level's list is its place's.
		/// - Parameter positionsOfLaterRounds: The positions whose level the route builds above already.
		/// - Parameter fillEntriesOpenedByClosingCalls: The positions of the fills' entry levels whose fill builds its type in a
		///   `@Sendable` function on this route alone, which the level itself doesn't say, each with the labels that
		///   the calls of its loop hand that function, which the builders of its places are handed on.
		/// - Parameter labels: The numbers of the labels of `places`, kept from one route to the next.
		/// - Parameter labelsReboundByLoops: Those of `positionsHandedOnByCalls` for which a loop through the place of a library type on
		///   the route binds another value: a later round’s place reads that one, so the seam’s caller has not what every round reads.
		init(route: Route, siteOpensSendableFunction: Bool, places: SeamSignature.Places, labels: inout LabelNumbers, cycleParameterLabelsAtPosition: [[String]]? = nil, positionsOfLaterRounds: Set<Int> = [], fillEntriesOpenedByClosingCalls: [Int: Set<String>] = [:], labelsReboundByLoops: Set<String> = []) {
			self.route = route
			// The innermost `@Sendable` function the route opens below each position: a level's own declarations are inside the
			// function it opens.
			openingPositions = route.levels.indices.filter { places.levels[route.levels[$0]].opensSendableFunction != nil || fillEntriesOpenedByClosingCalls[$0] != nil }
			// Only the last one can be the innermost function around a place, so every label asks for the same one.
			let lastOpening = openingPositions.last
			binds.reserveCapacity(route.levels.reduce(0) { $0 + places.declarationLists[places.levels[$1].declarationList].count })
			for (position, level) in route.levels.enumerated() {
				let declarations = places.declarationsBeforeAnyNextProperty(ofLevel: level)
				let numbers = labels.numbers(ofList: places.levels[level].declarationList, in: places)
				var indices = Array(declarations.indices)
				if let labelsTaken = cycleParameterLabelsAtPosition?[position], !places.levels[level].isMadeSendableByClosingCall, let firstParameter = indices.first(where: { declarations[$0].isCycleParameter }) {
					// The parameters the place takes stand where the level lists its first, in the order the place takes them.
					let taken = labelsTaken.compactMap { label in declarations.firstIndex { $0.isCycleParameter && $0.field.property.label == label } }
					indices = indices.filter { !declarations[$0].isCycleParameter || $0 == firstParameter }.flatMap { $0 == firstParameter ? taken : [$0] }
				}
				for index in indices {
					if case let .handedByLevelsAlone(_, place) = declarations[index].reason, !declarations[index].isToldByCalledType, !siteOpensSendableFunction, lastOpening.map({ $0 < position || $0 == position && !place.property.propertyType.isSendable }) != false {
						// The place’s builder is made in the round that opens it, and what fills it reads the levels of that round. Where the
						// called library opens the last `@Sendable` function on its way to a plain place, that round’s levels are opened inside it.
						// Where the called library says itself that its place lacks the value, no level holds it for what fills that place.
						continue
					}
					let label = numbers[index]
					// A label bound again moves to its later place, without a look at the labels between.
					labels.lastBindByNumber[label] = binds.count
					binds.append(Bind(label: label, position: position, declaration: index, isOfLaterRound: declarations[index].isCycleParameter && positionsOfLaterRounds.contains(position)))
				}
			}
			let lastOpeningIsOfFill = lastOpening.map { fillEntriesOpenedByClosingCalls[$0] != nil } ?? false
			levelOfLastFillOpened = lastOpeningIsOfFill ? lastOpening.map { route.levels[$0] } : nil
			// A closing call opens a fill's function inside the fill's closure, which binds the fill's fields: the function of the
			// level of what the fill builds, next on the route. The bound keeps a route that ends at the entry from trapping; no
			// route of a test does.
			let functionLevelOfLastOpening = lastOpening.map { route.levels[lastOpeningIsOfFill && $0 + 1 < route.levels.count ? $0 + 1 : $0] }
			for (place, bind) in binds.enumerated() where labels.lastBindByNumber[bind.label] == place {
				let (position, index) = (bind.position, bind.declaration)
				let level = route.levels[position]
				guard places.isBoundBeforeNextProperty(level: level, declaration: index) else {
					uncarried.append(.uncarried(level: level, declaration: index))
					continue
				}
				// Read where it stands, as most labels need no more of it than whether the seam's caller hands it over.
				let list = places.levels[level].declarationList
				let isBoundOutsideFillsFunction = fillEntriesOpenedByClosingCalls[position].map { !$0.contains(places.declarationLists[list][index].field.property.label) } ?? false
				let innermostFunction: Int? = if siteOpensSendableFunction {
					Answer.siteFunction
				} else if let lastOpening, lastOpening > position || lastOpening == position && isBoundOutsideFillsFunction {
					functionLevelOfLastOpening
				} else {
					nil
				}
				guard let innermostFunction else {
					// No next property changes the field, nor what it hides.
					let field = places.declarationLists[list][index].field
					fields.append(field)
					if let hiding = places.declarationLists[list][index].fillFieldHiding {
						let label = field.property.label
						labelsOfFillFieldsHiding.insert(label)
						if let hidden = Self.declaration(before: index, at: position, ofLabel: label, along: route, places: places),
						   hidden.field.property != field.property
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
				// A parameter of the seam is the caller's own, which a fill reads from its own scope. So is a value that a library
				// type the seam calls only received, where the seam hands that call its own parameter.
				guard !places.declarationLists[list][index].isSeamParameter else { continue }
				let label = places.declarationLists[list][index].field.property.label
				guard labelsReboundByLoops.contains(label) || !Self.isSeamParameterHandedOn(places.declarationLists[list][index], at: index, position: position, along: route, places: places) else {
					positionsHandedOnByCalls[label] = position
					continue
				}
				uncarried.append(.boundOutsideSendableFunction(level: level, declaration: index, functionLevel: innermostFunction))
				labelsBoundOutsideSendableFunction.insert(label)
			}
		}

		/// A declaration that a level of the route binds.
		fileprivate struct Bind: Equatable {
			/// The label's number.
			let label: Int
			let position: Int
			/// The declaration's index among its level's.
			let declaration: Int
			/// Whether it is a cycle parameter of a later round's function.
			let isOfLaterRound: Bool
		}

		/// Each declaration in the order the levels bind them, a label once for each time one does.
		fileprivate private(set) var binds = [Bind]()

		/// The labels that the levels of a graph of places declare, each by a number, so that no route looks a label up by its
		/// spelling. A list of declarations is numbered when the first route reads it.
		struct LabelNumbers {
			/// Where a route binds each label last, by the label's number. A route reads only what it wrote itself.
			fileprivate var lastBindByNumber = [Int]()

			fileprivate mutating func numbers(ofList list: Int, in places: SeamSignature.Places) -> [Int] {
				if let known = numbersByList[list] {
					return known
				} else {
					let numbers = places.declarationLists[list].map { declaration in
						let label = declaration.field.property.label
						if let known = numberByLabel[label] {
							return known
						} else {
							let number = numberByLabel.count
							numberByLabel[label] = number
							lastBindByNumber.append(0)
							return number
						}
					}
					numbersByList[list] = numbers
					return numbers
				}
			}

			private var numberByLabel = [String: Int]()
			private var numbersByList = [Int: [Int]]()
		}

		/// Whether `declaration`, at `index` of the level at `position`, is the field of a library type’s place that holds what the
		/// type received, and the nearest declaration above the call that handed it on is the seam’s own parameter in the same form.
		/// Each step goes to a declaration farther up the route.
		private static func isSeamParameterHandedOn(_ declaration: Declaration, at index: Int, position: Int, along route: Route, places: SeamSignature.Places) -> Bool {
			guard declaration.isFieldOfSeamParameter,
			      let handedOn = Self.declaration(before: index, at: position, ofLabel: declaration.field.property.label, along: route, places: places),
			      handedOn.field.property == declaration.field.property
			else { return false }
			return handedOn.isSeamParameter && !handedOn.isForwarded
		}

		/// The declaration of `label` the route binds last before the declaration at `index` of the level at `position`; `nil`
		/// where it binds none. Asked about a value that a library type takes, some level binds it: the outermost level lists
		/// each value that nothing on the way declares, and a value that the call leaves out is no field of the place.
		private static func declaration(before index: Int, at position: Int, ofLabel label: String, along route: Route, places: SeamSignature.Places) -> Declaration? {
			var nearest: Declaration?
			for (candidatePosition, level) in route.levels.enumerated().prefix(position + 1).reversed() {
				let declarations = places.declarationsBeforeAnyNextProperty(ofLevel: level)
				let end = candidatePosition == position ? index : declarations.count
				guard let earlier = declarations[..<end].lastIndex(where: { $0.field.property.label == label }) else { continue }
				nearest = places.declaration(level: level, declaration: earlier)
				break
			}
			return nearest
		}
	}

	/// What the loops of a tree ask of a route to a place (`SeamAssembledPlaces.cycleReentries(of:to:answers:memo:)`): the part
	/// of its answers that outlives the walk.
	struct BoundOnRoute {
		/// Holds the lists of `other`, another place's that the same route leads to, where `answers` hold equal ones.
		init(_ answers: RouteAnswers, sharing other: BoundOnRoute?) {
			route = answers.route
			binds = other.flatMap { $0.binds == answers.binds ? $0.binds : nil } ?? answers.binds
			labelsBoundOutsideSendableFunction = other.flatMap { other in
				other.labelsBoundOutsideSendableFunction == answers.labelsBoundOutsideSendableFunction ? other.labelsBoundOutsideSendableFunction : nil
			} ?? answers.labelsBoundOutsideSendableFunction
		}

		/// The position on the route of the nearest declaration of each label that is no cycle parameter of a later round's
		/// function. The call that builds the later round hands such a parameter what is bound above it.
		func positionsBoundAt(in places: SeamSignature.Places) -> [String: Int] {
			Dictionary(binds.lazy.filter { !$0.isOfLaterRound }.map { bind in
				(places.declarationsBeforeAnyNextProperty(ofLevel: route.levels[bind.position])[bind.declaration].field.property.label, bind.position)
			}, uniquingKeysWith: { _, last in last })
		}

		let route: Route
		/// The labels that a `@Sendable` function on the route keeps from the place.
		let labelsBoundOutsideSendableFunction: Set<String>
		private let binds: [RouteAnswers.Bind]
	}
}
