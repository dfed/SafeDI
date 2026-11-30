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
	/// The place graph's test read, deleted when places come from facts: a seam's places as today's per-site walk gives
	/// them, beside the place graph built for the same seam, which the differential oracle of the tests compares
	/// (`SeamPlacesOracle`). Nothing generated reads it.
	/// It rides on the levels a test observes (`SeamPlaceLevels.placesObservation`), so a test sets no task-local value of its
	/// own for it.
	public struct Observation: Sendable {
		/// The place graph of a seam or public mock a call in the tree presents places of.
		public struct CalledPlaces: Sendable {
			public init(seamType: TypeDescription, isPublicMock: Bool, called: Called, placesOfSeamsBeneath: @escaping @Sendable (CalledCase) -> Called?) {
				self.seamType = seamType
				self.isPublicMock = isPublicMock
				self.called = called
				self.placesOfSeamsBeneath = placesOfSeamsBeneath
			}

			public let seamType: TypeDescription
			public let isPublicMock: Bool
			/// The called seam's graph and places, as the call takes them.
			public let called: Called
			public var places: SeamSignature.Places {
				called.places
			}

			/// What the called seam's own passed-up cases refer into.
			public let placesOfSeamsBeneath: @Sendable (CalledCase) -> Called?
		}

		/// What `reference` refers into: the called seam of a direct call, or one a called seam's own passed-up case refers
		/// into, or `nil` where the run holds none.
		public func called(of reference: CalledCase) -> Called? {
			if let direct = calledPlaces.first(where: { $0.seamType == reference.seamType && $0.isPublicMock == reference.isPublicMock }) {
				direct.called
			} else {
				calledPlaces.lazy.compactMap { $0.placesOfSeamsBeneath(reference) }.first
			}
		}

		/// The graph `reference` refers into (`called(of:)`), which a query takes.
		public func calledPlaces(of reference: CalledCase) -> SeamSignature.Places? {
			called(of: reference)?.places
		}

		public init(seamType: TypeDescription, places: SeamSignature.Places, siteHoles: [SeamSignature.Hole], caseIndexBySite: [Int], routeBySite: [Route], laterRoutesOfPassedUpCases: [(caseIndex: Int, route: Route)] = [], calledPlaces: [CalledPlaces] = [], walkedOnce: WalkedOnce? = nil) {
			self.calledPlaces = calledPlaces
			self.seamType = seamType
			self.places = places
			self.siteHoles = siteHoles
			self.caseIndexBySite = caseIndexBySite
			self.routeBySite = routeBySite
			self.laterRoutesOfPassedUpCases = laterRoutesOfPassedUpCases
			self.walkedOnce = walkedOnce
		}

		/// The place graph one walk of the seam's tree built (`DependencyTreeGenerator.placesWalkingTreeOnce`), which must equal
		/// `places`, with what that walk gave each of `siteHoles`, in the same order: its case and its route, for a place a call
		/// passes up the first call's, and the paths of the sites of the seam's own tree it visited.
		public struct WalkedOnce: Sendable {
			public init(places: SeamSignature.Places, sitePaths: [[Property]], caseIndexBySite: [Int], routeBySite: [Route]) {
				self.places = places
				self.sitePaths = sitePaths
				self.caseIndexBySite = caseIndexBySite
				self.routeBySite = routeBySite
			}

			public let places: SeamSignature.Places
			/// The sites of the seam's own tree the walk visited, in the order it visited them.
			public let sitePaths: [[Property]]
			public let caseIndexBySite: [Int]
			public let routeBySite: [Route]
		}

		/// The place graph one walk of the seam's tree built, beside the one the per-site walk built.
		public let walkedOnce: WalkedOnce?

		/// The walk of the seam's tree from its facts (`SeamSiteWalk`) beside the tree's: the site paths of the seam's own
		/// holes in the order each walk reaches them, which must be equal. Set only where the seam has facts.
		public struct SiteWalk: Sendable {
			public let treeSitePaths: [[Property]]
			/// The holes of the seam's own sites as the tree's walk of each site's path makes them, in the order the tree reaches
			/// the sites: what the seam's own holes held before the facts' walk gave their contents.
			public let treeOwnHoles: [SeamSignature.Hole]
			public let factsSitePaths: [[Property]]
			/// Beside each of `factsSitePaths`, its route in `factsPlaces`, `nil` where a level was not assembled.
			public let factsRoutes: [Route?]
			/// Beside each of `factsSitePaths`, whether the hole is held in a `Sendable` wrapper, which opens its function.
			public let factsSitesOpenSendableFunction: [Bool]
			/// Beside each of `factsSitePaths`, its own case in `factsPlaces`, `nil` where none was assembled.
			public let factsCaseIndices: [Int?]
			/// Beside each of `factsSitePaths`, the labels each level of its route takes as cycle parameters at its place
			/// (`SeamAssembledPlaces.cycleParameterLabelsAtPosition(of:to:)`), for `RouteAnswers`; `nil` where no variant's
			/// function takes a cycle parameter.
			public let factsCycleParameterLabelsAtPosition: [[[String]]?]
			/// Beside each of `factsSitePaths`, what its hole holds read off `factsPlaces` along its route: `nil` where the
			/// route or the case was not assembled.
			public let factsHoleContents: [HoleContents?]

			/// What of a hole of the seam's own tree the graph from facts gives along the site's route.
			public struct HoleContents: Sendable {
				public let declaredPathToOwner: [SeamSignature.Hole.DeclaredProperty]
				public let typesToOwner: [SeamSignature.Hole.PathType]
				public let stack: [SeamSignature.Places.StackEntry]
				public let fields: [SeamSignature.Hole.Field]
				public let uncarriedDeclarations: [SeamSignature.Hole.UncarriedDeclaration]
				public let declarationsHiddenByFields: [SeamSignature.Hole.DeclarationHiddenByField]
				public let calledCopyDeclarations: [SeamSignature.Hole.UncarriedDeclaration]
				public let cycleReentryDeclarations: [SeamSignature.Hole.CycleReentryDeclaration]
			}

			/// The graph the seam's facts assemble, without the walk's presentation additions.
			public let factsPlaces: SeamSignature.Places
		}

		public internal(set) var siteWalk: SiteWalk?

		/// What the calls of the seam's tree that pass places up present (`DependencyTreeGenerator.presentations(of:…)`),
		/// from the calls the tree's walk meets and from those the facts walk meets (`SeamSiteWalk.callsPassingUpPlaces`),
		/// which must be equal. Set only where the seam has facts.
		public struct PassedUpWalk: Sendable {
			/// One side's presentation, every value as the signature's code reads it.
			public struct Presentation: Codable, Sendable {
				public struct PassedUpPlace: Codable, Sendable {
					public let innerSeamType: TypeDescription
					public let typesToCall: [SeamSignature.Hole.PathType]
					public let route: [SeamSignature.Hole.DeclaredProperty]
					public let hole: SeamSignature.Hole
					public let declaringSeamLabel: String
				}

				/// What the calls that present one of the seam's own sites add to its builder.
				public struct SiteAddition: Codable, Sendable {
					public let sitePath: [Property]
					public let declarations: [SeamSignature.Hole.UncarriedDeclaration]
					/// The first declaration of each label on the paths to the calls, by label in order.
					public let declarationsBoundOnPathsToCalls: [SeamSignature.Hole.UncarriedDeclaration]
					public let reenteringCallDeclarations: [SeamSignature.Hole.ReenteringCallDeclaration]
					public let reenteringPlaceFields: [SeamSignature.Hole.ReenteringPlaceField]
					public let cycleReentryDeclarations: [SeamSignature.Hole.CycleReentryDeclaration]
					public let isSendable: Bool
				}

				/// A place one call presents.
				public struct CallPlace: Codable, Sendable {
					public let hole: SeamSignature.Hole
					public let innerCaseIndex: Int
					public let calledCopyDeclarations: [SeamSignature.Hole.UncarriedDeclaration]
					public let reenteringCallDeclarations: [SeamSignature.Hole.ReenteringCallDeclaration]
					public let reenteringPlaceFields: [SeamSignature.Hole.ReenteringPlaceField]
				}

				/// A place a call presents, with the steps to the call, as the place graph reads it.
				public struct PresentedPlace: Codable, Sendable {
					public let place: CallPlace
					public let callRoute: [String]
					public let calledCase: CalledCase
					public let isInSendableFunction: Bool
				}

				public let passedUpPlaces: [PassedUpPlace]
				/// By the seam's own sites, in the order the tree reaches them.
				public let siteAdditions: [SiteAddition]
				/// The places each call presents, the calls in the order the tree's walk meets them.
				public let placesByCall: [[CallPlace]]
				public let presentedPlaces: [PresentedPlace]
			}

			public let tree: Presentation
			/// `nil` where the facts could not walk a route to a call.
			public let facts: Presentation?
		}

		public internal(set) var passedUpWalk: PassedUpWalk?

		/// The seam, or the public mock, whose places these are.
		public let seamType: TypeDescription
		/// The place graph built for the seam.
		public let places: SeamSignature.Places
		/// Today's holes, one per site, as the signature holds them once every per-site list is final.
		public let siteHoles: [SeamSignature.Hole]
		/// For each of `siteHoles`, the index in `places.cases` of its case, or `-1` for a place a call passes up, which no case
		/// holds yet.
		public let caseIndexBySite: [Int]
		/// For each of `siteHoles`, the levels the walk that built the graph took to the site's owner, root first; empty for a
		/// place a call passes up.
		public let routeBySite: [Route]
		/// For a place several calls present, the case and route of each call after the first, whose route `routeBySite` holds.
		public let laterRoutesOfPassedUpCases: [(caseIndex: Int, route: Route)]
		/// The graphs of the seams and public mocks whose places a call in the tree presents, one per such call.
		public let calledPlaces: [CalledPlaces]
	}
}
