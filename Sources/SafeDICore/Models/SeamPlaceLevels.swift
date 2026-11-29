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

/// The levels of the places of one computation of a seam's holes: for each place the seam's tree builds, what each scope
/// on the path from the seam's root to the place binds before the next property on the path, beside the fields the
/// place's scope struct carries today.
///
/// A level is a fact of the type that binds it, the same on every path the type is built on, which is what lets a scope
/// enum nest one level per type. Generated code does not read them yet: they are computed beside the path's fields and
/// handed to `observer`, which the tests and the graph fuzzer set to check that the levels of each place, nearest first,
/// hold the place's fields, and that every build of a type gives the same levels.
public struct SeamPlaceLevels: Sendable, Equatable {
	/// The seam whose holes were computed.
	public let seamType: TypeDescription
	/// Each place the seam's tree builds, in the order the generated code builds them.
	public let places: [Place]
	/// The place graph's test read, deleted when places come from facts: the seam's place graph beside its per-site holes,
	/// for the differential oracle (`SeamSignature.Places.Observation`). Left out of `==`, which compares the levels alone.
	public var placesObservation: SeamSignature.Places.Observation?
	/// The place graph's test read, deleted when places come from facts: each route the seam's enums nested by type
	/// compute, beside the same route rebuilt from its steps by edge (`SeamRouteStepObservation`). Left out of `==`.
	public var routeSteps = [SeamRouteStepObservation]()
	/// The place graph's test read, deleted when places come from facts: whether these are a public mock's places rather than
	/// a seam's, which a type with both computes apart. Left out of `==`.
	public var isPublicMock = false
	/// The place graph's test read, kept while a place a case names can also be named from its own site: each own place of a
	/// case of `placesObservation`'s places named from its case beside the same place named from its site
	/// (`SeamCaseNamesComparison`). Left out of `==`.
	public var caseNamesComparisons = [SeamCaseNamesComparison]()
	/// The place graph's test read, kept while a place case of the scope enums lists its sites beside its cases: each own
	/// place case beside the sites its cases hold (`SeamPlaceCaseSitesComparison`). Left out of `==`.
	public var placeCaseSiteComparisons = [SeamPlaceCaseSitesComparison]()
	/// The place graph's test read, deleted when every reader of a seam's holes is answered by cursor: what each reader
	/// answered in the tree this computation read, grouped by the place graph's cursor (`SeamHolesCursorReport`); `nil` for
	/// a public mock's places and for a seam with no place graph. Left out of `==`.
	public var cursorReport: SeamHolesCursorReport? {
		get { cursorReportStorage.first }
		set { cursorReportStorage = newValue.map { [$0] } ?? [] }
	}

	/// `cursorReport`, held on the heap: a run copies the levels into each observer, and a report held inline crashed
	/// copying them into a test's `AsyncStream` on Linux (Swift 6.2.4: signal 11, a bad pointer dereference in `swift_retain`).
	var cursorReportStorage = [SeamHolesCursorReport]()
	/// The place graph's test read, kept while a builder's access, its type and each place's builder can also be found from
	/// the places' sites: the builders found from the cases beside the same builders found from the sites
	/// (`SeamBuildersFromCasesComparison`). Left out of `==`.
	public var buildersFromCasesComparison: SeamBuildersFromCasesComparison?
	/// The places the signature stores, the facts drafts' where a test turns the switch on, and the case of each of its holes
	/// in builder order (`SeamSignature.caseIndexByHole`), which the tests check a reader of the stored form can map every
	/// case to its hole from. Held on the heap, as `cursorReport` is.
	public var storedPlaces: StoredPlaces? {
		get {
			storedPlacesStorage.first
		}
		set {
			storedPlacesStorage = newValue.map { [$0] } ?? []
		}
	}

	var storedPlacesStorage = [StoredPlaces]()

	/// The places and calls the seam's builders are shaped from, from the tree beside from its facts, where the seam's facts
	/// graph is built (`DependencyTreeGenerator.placesAndCallsSpelled(fromFactsOf:)`).
	public var placesAndCallsFromFacts: SeamPlacesAndCallsComparison?
	/// The builders the seam's tree shapes beside those its facts shape, where the seam's facts graph is built. Held on the
	/// heap, as `storedPlaces` is.
	public var composedFromFacts: SeamComposedBuildersComparison? {
		get {
			composedFromFactsStorage.first
		}
		set {
			composedFromFactsStorage = newValue.map { [$0] } ?? []
		}
	}

	var composedFromFactsStorage = [SeamComposedBuildersComparison]()

	/// A signature's places and the case of each of its holes (`SeamSignature.places`, `SeamSignature.caseIndexByHole`).
	public struct StoredPlaces: Sendable {
		public let places: SeamSignature.Places
		public let caseIndexByHole: [Int]
	}

	public static func == (lhs: SeamPlaceLevels, rhs: SeamPlaceLevels) -> Bool {
		lhs.seamType == rhs.seamType && lhs.places == rhs.places
	}

	/// One place of a hole, with its levels and the fields of its scope struct.
	public struct Place: Sendable, Equatable {
		/// The properties from the seam's root to the hole's property.
		public let sitePath: [Property]
		/// The levels of the scopes on the path, nearest first: the hole's owner's, then each enclosing scope's, then the
		/// seam's root's.
		public let levels: [Level]
		/// The fields of the place's path as its levels decide them, in their order, a `@Sendable` function on the path aside.
		public let fields: [Property]
		/// The declarations on the path the scope struct carries no field of, which hide the farther declarations of their
		/// labels, in the order they are bound.
		public let uncarriedProperties: [Property]
		/// For the tests' checks only: the fields the hole carries today, a `@Sendable` function on the path included.
		public var carriedFields: [Property] = []
		/// For the tests' checks only: the declarations the hole carries no field of today, a `@Sendable` function on the path included.
		public var carriedUncarriedProperties: [Property] = []
		/// For the tests' checks only: whether the place is held in a `Sendable` wrapper, built in a `@Sendable` function of its own.
		public var siteOpensSendableFunction = false
		/// For the tests' checks only: the declarations a cycle that re-enters a scope on the path passes it, which the hole carries today
		/// (`SeamSignature.Hole.cycleReentryDeclarations`).
		public var carriedCycleReentryProperties: [Property] = []
		/// For the tests' checks only: the declarations a fill's field of a seam parameter hides, which the hole carries today
		/// (`SeamSignature.Hole.declarationsHiddenByFields`).
		public var carriedHiddenByFieldProperties: [Property] = []
		/// For the tests' checks only: the stack the hole's owner was built with, innermost first (`SeamSignature.Hole.fillPropertyStack`).
		public var carriedStack: [Property] = []
		/// For the tests' checks only: the concrete type of each entry of `carriedStack`.
		public var carriedStackConcreteTypes: [TypeDescription] = []
	}

	/// What one scope on a place's path declares, in the order it binds the declarations, each marked by whether it is
	/// bound before the next property on the path.
	public struct Level: Sendable, Hashable {
		/// The type the scope builds, or `nil` for a fill of a seam the tree calls, which binds the fields of the filled
		/// seam's struct and is followed by the scope of the property it fills.
		public let builtType: TypeDescription?
		/// The next property on the path from this scope: the next scope's, or the hole's. `nil` where the next scope is a
		/// fill.
		public let nextProperty: Property?
		/// Whether the scope is a fill or in a fill's tree, which is built with the stack of the seam whose hole it fills.
		public let isInFill: Bool
		/// The declarations, in the order the scope binds them: for the seam's root, its parameters, then its children; for
		/// any other type, its forwarded properties, then its children; for a fill, the declarations the filled seam's
		/// struct does not carry, then the fields it binds.
		public let declarations: [Declaration]
		/// For the tests' checks only: whether the scope's builder function, or the fill, is `@Sendable`, enclosing what the level binds.
		public var opensSendableFunction = false
		/// For the tests' checks only: where a cycle-closing scope in its tree calls the scope's builder function, the declarations a scope
		/// between the two binds, first per label (`declarationsBetween(closedOnScope:closedOnDeclaration:)`), which a place
		/// beneath reads again where its nearest declaration of the label is outside the function.
		public var reentryDeclarations: [Property] = []
		/// For the tests' checks only: for a fill, the stack of the filled seam's path its tree is built beneath, innermost first.
		public var fillBaseStack: [Property] = []
		/// For the tests' checks only: the concrete type of each entry of `fillBaseStack`.
		public var fillBaseConcreteTypes: [TypeDescription] = []

		/// The values the level holds: the declarations bound before the next property.
		public var fields: [Property] {
			declarations.filter(\.isBoundBeforeNextProperty).map(\.property)
		}

		/// The values the level holds that its type binds: `fields` but the parameters of the scope's builder function and the
		/// instantiators it wraps again. A lazy cycle that closes on that function makes the parameters (`CycleParameter`), and
		/// a loop of builders the function's scope is a member of makes the wrappers (`ScopeGenerator.reboundProperties`),
		/// which another build of the type, in another function, need not take or make, so they are a fact of the function,
		/// not of the type. A level nested by type carries both of any build of the type.
		public var fieldsOfType: [Property] {
			declarations.filter { $0.isBoundBeforeNextProperty && !$0.isCycleParameter && !$0.isReboundByBuilderFunction }.map(\.property)
		}

		/// A declaration of a level.
		public struct Declaration: Sendable, Hashable {
			public let property: Property
			/// Whether the scope binds it before the next property on the path. A declaration bound later, the next property
			/// among them, holds no value there, but hides the farther declarations of its label.
			public let isBoundBeforeNextProperty: Bool
			/// Whether it is a parameter of the scope's builder function that a lazy cycle closes on (`CycleParameter`).
			public var isCycleParameter = false
			/// Whether the scope's builder function wraps it again as a member of a loop of builders
			/// (`ScopeGenerator.reboundProperties`).
			public var isReboundByBuilderFunction = false
			/// For the tests' checks only: whether it is a parameter of the seam, which a fill reads from its caller's scope.
			public var isSeamParameter = false
			/// For the tests' checks only: for a fill's field, whether it is bound from a parameter of the filled seam.
			public var isFieldOfSeamParameter = false
		}
	}

	/// Called with the levels of every computation of a seam's holes, when set: by the tests and the graph fuzzer, never by
	/// the tool.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (SeamPlaceLevels) -> Void>?
}

/// One place of a case of a seam's or a public mock's places, named from its case (`SeamSignature.Places.CaseNames`) beside
/// the same place named from its own site, as a place of no case is: what the tests compare while both can be computed.
public struct SeamCaseNamesComparison: Sendable {
	public let sitePath: [Property]
	public let namedByCase: SeamSignature.Hole
	public let namedBySite: SeamSignature.Hole
}

/// One own place case of a seam's or a public mock's scope enums (`SeamSignature.ScopeEnum.Case.Kind.place`): the sites it
/// lists beside the sites its cases hold, which the tests compare while it lists both.
public struct SeamPlaceCaseSitesComparison: Sendable {
	public let enumTypeName: String
	public let caseName: String
	public let cases: [Int]
	public let listedSites: [SeamSignature.Hole.Site]
	public let sitesOfCases: Set<SeamSignature.Hole.Site>
}

/// A seam's or a public mock's builders, each found from the cases of its places (`SeamSignature.Places.cases`) beside the
/// same builder found from its places' sites, and the builder of each case: what the tests compare while both can be
/// computed.
public struct SeamBuildersFromCasesComparison: Sendable {
	/// The labels of the builders, in builder order.
	public let builderLabels: [String]
	/// The index in `builderLabels` of the first builder whose enums reach each case of the places, or `-1` for a case none
	/// reaches (`ShapedBuilders.builderByCase`).
	public let builderByCase: [Int]
	/// The place graph whose cases `builderByCase` follows: the one the builders read, which is not the observed walk's
	/// (`SeamPlaceLevels.placesObservation`) where a test assembles the places from the seam's facts.
	public let placesOfCases: SeamSignature.Places
	public let builders: [Builder]
	/// Each place, in the order the builders reach them.
	public let places: [Place]

	/// What a builder is: its access, what proves it, the inner seam that narrows it, and the type a person writes.
	public struct Answer: Sendable {
		public let tierAccess: AccessLevel
		public let accessCause: TypeAccessProof.Cause?
		public let narrowingInnerSeam: TypeDescription?
		public let readableParameterType: TypeDescription
	}

	/// One builder, found from the cases it reaches and from the sites it reaches.
	public struct Builder: Sendable {
		public let label: String
		public let byCase: Answer
		public let bySite: Answer
	}

	/// One place, with the label of its case's builder and of the first builder whose walk of the enums meets its site.
	public struct Place: Sendable {
		public let sitePath: [Property]
		public let builderLabelByCase: String
		public let builderLabelBySite: String
	}
}

/// The places and calls a seam's builders are shaped from, each spelled with its kind, site path and steps: from the seam's
/// tree, and from its facts walk (`SeamSiteWalk`), which the tests compare while the signature is written from the tree.
public struct SeamPlacesAndCallsComparison: Sendable {
	public let tree: [String]
	public let facts: [String]
}

/// The builders a seam's tree shapes beside those its facts shape (`SeamFactsNode`), part by part, which the tests compare
/// byte for byte: the composed gate of the signature shaped without the tree.
public struct SeamComposedBuildersComparison: Sendable {
	/// What shaping gives of the signature, each in the order the signature holds it.
	public struct Parts: Sendable {
		init(of shaped: DependencyTreeGenerator.ShapedBuilders) {
			holes = shaped.holes
			builders = shaped.builders
			scopeEnums = shaped.scopeEnums
			builderByCase = shaped.builderByCase
			callRoutes = shaped.callRoutes
			routeMembers = shaped.holes.map { shaped.routeMembersBySite[$0.site] }
		}

		public let holes: [SeamSignature.Hole]
		public let builders: [SeamSignature.Builder]
		public let scopeEnums: [SeamSignature.ScopeEnum]
		public let builderByCase: [Int]
		public let callRoutes: [SeamSignature.CallRoute]
		/// The member each step of each hole's route calls, in `holes`' order.
		public let routeMembers: [[SeamSignature.Hole.RouteStep.Member?]?]
	}

	public let tree: Parts
	public let facts: Parts
}
