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

// A public mock's builder parameters read from its mock root's world and records, never from its tree: the world fact whose
// absence keeps a public mock's tree wherever it holds a hole, a call of another module's public mock, or a fill
// (`MockRootTreeChecks.callsThatNeedTree`, through `TreeHoldings.publicMockTreeOnly`, `fillOrPlace` and
// `callThatNeedsTree`). Today `shapedBuilders(of:generator:holesAndPlaces:…)` shapes them from the holes the tree's walk gives
// (`holes(of:generator:…)`), in `buildMockRootTree`.
//
// Three pieces, each written by its own pull request against these types:
// - holes: the public mock's own hole sites, read by the reader a seam's own sites are read by
//   (`DependencyTreeGenerator.ownHolesFromFacts`), generalized to take a public mock's root level. No second reader.
// - calls: each call of another module's public mock (and of a seam) in the tree, with what it presents up, in the shape fact 2
//   gives a call in a seam's tree (`SeamPlaceRow.Call.publicMockCall(Presentation)`, not on this line yet). Once fact 2 lands,
//   `PublicMockCallPresentation` becomes that `Presentation` and `PublicMockFillRow` that `SeamFillRow`.
// - fills: each fill a call passes, and what its tree holds, in the shape of fact 2's fill row.
//
// The interface comes first, so that the pieces can be written against it at once. A piece not written yet declines with
// `.unread`, which makes the reader decline the root (`PublicMockBuildersOutcome.declined`), so its plan keeps today's tree
// path. Nothing calls the reader yet, so no output moves; each piece's pull request gives it its caller, or deletes what it
// leaves unread.

/// One piece of a public mock's builder parameters, in the order the reader lists what declines.
enum PublicMockBuilderPiece: String, CaseIterable, Hashable, Sendable {
	/// The public mock's own hole sites (`ScopeRecord.PropertyToGenerate.hole`), anywhere in its tree, a fill's tree included.
	case holes
	/// The calls of other modules' public mocks and of seams in its tree (`ConstructionScope.publicMockCall`, `seamCall`).
	case calls
	/// The fills those calls pass (`ConstructionScope.HoleArgument.fill`).
	case fills
}

/// Which pieces a public mock's tree holds, read from the records of its mock root's world in one scan of their scopes
/// (`ConstructionScope.scopesOfWorld`, the world's order): a piece the tree does not hold reads as empty without being asked.
///
/// Memory: five flags.
struct PublicMockBuilderHoldings: Equatable, Sendable {
	/// A hole's site anywhere in the tree, the root's own included.
	var holdsOwnSite = false
	/// A call of another module's public mock.
	var holdsPublicMockCall = false
	/// A call of a seam.
	var holdsSeamCall = false
	/// A call that passes a builder up (`ConstructionScope.HoleArgument.passUp`).
	var holdsPassUp = false
	/// A call that fills a builder (`ConstructionScope.HoleArgument.fill`).
	var holdsFill = false

	init(of root: ConstructionScope) {
		for scope in root.scopesOfWorld {
			for propertyToGenerate in scope.propertiesToGenerate {
				switch propertyToGenerate {
				case .hole:
					holdsOwnSite = true
				case .instantiated, .aliased:
					break
				}
			}
			holdsPublicMockCall = holdsPublicMockCall || scope.publicMockCall != nil
			holdsSeamCall = holdsSeamCall || scope.seamCall != nil
			for argument in scope.holeArguments {
				switch argument {
				case .fill:
					holdsFill = true
				case .passUp:
					holdsPassUp = true
				}
			}
		}
	}

	/// The pieces the tree holds, in `PublicMockBuilderPiece`'s order.
	var pieces: [PublicMockBuilderPiece] {
		var pieces = [PublicMockBuilderPiece]()
		if holdsOwnSite {
			pieces.append(.holes)
		}
		if holdsPublicMockCall || holdsSeamCall {
			pieces.append(.calls)
		}
		if holdsFill {
			pieces.append(.fills)
		}
		return pieces
	}
}

/// What a call presents up of the called public mock's or seam's places: the shape of fact 2's
/// `SeamPlaceRow.Presentation`, field for field, so that a call's presentation is one shape in a seam's tree and in a public
/// mock's. Every list is in the order the call passes its builders (`ConstructionScope.holeArguments`).
struct PublicMockCallPresentation: Sendable {
	/// The called mock's holes the call passes up rather than fills: each a place of the caller's tree, reached through the
	/// call along `routeThroughCall`, for which the caller's `mock()` takes a builder.
	let passedUp: [PassedUpPlace]
	/// The fills an enclosing call built that this call passes again by name, each with the called mock's hole it is passed
	/// for (`SeamSignature.Hole.reenteringPlaceFields`).
	let reenteredFills: [ReenteredFill]
	/// What the call adds to a hole of the caller's own whose place it presents back
	/// (`SeamSignature.Hole.reenteringCallDeclarations`).
	let additionsToOwnSites: [SeamSignature.Hole.ReenteringCallDeclaration]

	struct PassedUpPlace: Sendable {
		let hole: SeamSignature.Hole
		let routeThroughCall: [SeamSignature.Hole.DeclaredProperty]
	}

	struct ReenteredFill: Sendable {
		let fill: PublicMockFillRowKey
		let hole: SeamSignature.Hole
	}
}

/// A call in a public mock's tree, read from its record: the builders the called mock takes, as its stored plan or its
/// signature gives them (`ConstructionScope.calledBuilders`), and what the call presents up.
struct PublicMockCallRow: Sendable {
	/// The calling record's site path from the mock root, which orders the rows: the world's order.
	let sitePath: [Property]
	let calledBuilders: CalledBuilders?
	let presentation: PublicMockCallPresentation
}

/// A fill of a call: the calling record, and the called mock's hole the fill is for. The shape of fact 2's `SeamFillRowKey`.
struct PublicMockFillRowKey: Hashable, Sendable {
	let callingRecord: ObjectIdentifier
	let site: SeamSignature.Hole.Site
}

/// What one fill of a call holds: the shape of fact 2's `SeamFillRow`. A fill's own places are own sites, which the holes
/// piece reads (the site walk enters fills); what a call inside the fill names of its enclosing call is `inside`.
struct PublicMockFillRow: Sendable {
	let key: PublicMockFillRowKey
	let hole: SeamSignature.Hole
	/// What the fill binds from its site's struct.
	let boundFromScopeStruct: [Property]
	let inside: Inside

	enum Inside: Sendable {
		/// The fill's tree holds no call.
		case noCall
		/// The calls inside the fill: the enclosing fills and dispatchers they name, the builder structs they read, and the
		/// case payload labels they read.
		case calls(namedFills: [PublicMockFillRowKey], namedDispatchers: [PublicMockFillRowKey], builderStructsRead: [TypeDescription], payloadLabelsRead: [String])
	}
}

/// What one piece reads: its value, or why it declines.
enum PublicMockBuilderReading<Value, Reason> {
	case read(Value)
	case declined(Reason)
}

/// Why the holes piece declines a root.
enum PublicMockHolesDecline: Hashable, Sendable {
	/// Not written yet.
	case unread
	/// The root level's receives bound again are read from the tree
	/// (`DependencyTreeGenerator.receivesBoundAgainOfAnyBuild(inTreeRootedAt:rootFields:namesApartAtRoot:)`), which
	/// `SeamPlacesPublicMockRoot.receivesBoundAgainByType` takes.
	case rootLevelReadFromTree
	/// The facts hold no contents for a site, or no declaration of its owner (`ownHolesFromFacts` returns `nil`).
	case siteNotInFacts
	/// A site beside a cycle the tree closes or a builder it receives, which the seam's reader leaves to the tree too
	/// (fact 2, part E).
	case siteBesideCycle
	/// The builders are not shaped from the facts' nodes yet (`shapedBuilders` over `SeamFactsNode`, named apart from the
	/// plan's other parameters), the last step of this piece.
	case shapingNotWritten
}

/// Why the calls piece declines a root.
enum PublicMockCallsDecline: Hashable, Sendable {
	/// Not written yet.
	case unread
	/// A call that passes a builder up, whose presentation (`PublicMockCallPresentation.passedUp`) is not read yet.
	case passesUp
	/// A call of a seam in the tree.
	case seamCall
	/// A call of another module's public mock whose module's mock condition is another
	/// (`PublicMockCall.mockConditionsAgree`), which `TreeHoldings.callThatNeedsTree` keeps every mock root's tree for.
	case mockConditionsDisagree
	/// A call whose leaf receives a value only if available, likewise.
	case receivesOnlyIfAvailable
}

/// Why the fills piece declines a root.
enum PublicMockFillsDecline: Hashable, Sendable {
	/// Not written yet.
	case unread
	/// A fill whose tree holds a place.
	case fillHoldsPlace
	/// A fill whose tree holds a call.
	case fillHoldsCall
	/// A fill inside another fill.
	case fillInsideFill
}

/// Why the reader declines a root, by piece.
enum PublicMockBuilderDecline: Hashable, Sendable {
	case holes(PublicMockHolesDecline)
	case calls(PublicMockCallsDecline)
	case fills(PublicMockFillsDecline)
}

/// A public mock's builder parameters, read from facts: what `MockRootParameters.mockBuilders` holds where the tree's build
/// shapes them.
struct PublicMockBuilderParameters {
	let holes: DependencyTreeGenerator.HolesAndPlaces
	let calls: [PublicMockCallRow]
	let fills: [PublicMockFillRow]
	/// The builders `mock()` takes, shaped from the facts' nodes (`SeamFactsNode`) by `shapedBuilders`, named apart from the
	/// plan's other parameters.
	let builders: DependencyTreeGenerator.ShapedBuilders
}

/// What the reader made of a public mock root.
enum PublicMockBuildersOutcome {
	/// The tree holds no hole, call or fill: `mock()` takes no builder, and the world path names the plan
	/// (`DependencyTreeGenerator.publicMockOfWorld`).
	case noBuilders
	case read(PublicMockBuilderParameters)
	/// One reason per piece that declines, in `PublicMockBuilderPiece`'s order; never empty. The root keeps its tree.
	case declined([PublicMockBuilderDecline])
}

extension DependencyTreeGenerator {
	/// The builder parameters of `instantiable`'s public mock, whose mock root is `promoted`, read from its world and records:
	/// the holes, calls and fills its tree holds, shaped into the builders `mock()` takes. Declines with a reason per piece
	/// that its facts do not give yet, so the caller keeps today's tree path for that root.
	/// - Parameters:
	///   - rootLevel: The mock's root level, made from its world's names (`publicMockRootLevel(of:parameters:…)` with the
	///     world's root edges and built instantiables).
	///   - otherParameters: The labels of the plan's parameters that are not builders, each with the access of the narrowest
	///     tier that takes it, which the builders are named apart from.
	static func publicMockBuilders(
		of instantiable: Instantiable,
		promoted: PromotedMockRoot,
		rootLevel: PublicMockRootLevel,
		otherParameters _: [(label: String, access: AccessLevel)],
		context: PublicMockContext,
		instantiables: [TypeDescription: Instantiable],
	) -> PublicMockBuildersOutcome {
		let pieces = PublicMockBuilderHoldings(of: promoted.worldRoot).pieces
		guard !pieces.isEmpty else { return .noBuilders }
		let holes = pieces.contains(.holes) ? publicMockHoles(of: instantiable, promoted: promoted, rootLevel: rootLevel, context: context, instantiables: instantiables) : .read(HolesAndPlaces())
		let calls = pieces.contains(.calls) ? publicMockCalls(in: promoted) : .read([])
		let fills = pieces.contains(.fills) ? publicMockFills(in: promoted) : .read([])
		var declines = [PublicMockBuilderDecline]()
		if case let .declined(reason) = holes {
			declines.append(.holes(reason))
		}
		if case let .declined(reason) = calls {
			declines.append(.calls(reason))
		}
		if case let .declined(reason) = fills {
			declines.append(.fills(reason))
		}
		guard declines.isEmpty else {
			return .declined(declines)
		}
		// Once all three pieces read, the holes piece's pull request shapes the builders over the facts' nodes
		// (`SeamFactsNode`), named apart from `otherParameters`, as `buildMockRootTree` shapes them over the tree's.
		return .declined([.holes(.shapingNotWritten)])
	}

	/// The holes piece: the public mock's own sites read from its world's facts by the reader a seam's own sites are read by
	/// (`ownHolesFromFacts`, with a public mock's root level in place of a seam's parameters), never a second reader.
	static func publicMockHoles(
		of _: Instantiable,
		promoted _: PromotedMockRoot,
		rootLevel _: PublicMockRootLevel,
		context _: PublicMockContext,
		instantiables _: [TypeDescription: Instantiable],
	) -> PublicMockBuilderReading<HolesAndPlaces, PublicMockHolesDecline> {
		.declined(.unread)
	}

	/// The calls piece: each call in the public mock's tree, in the world's order, with what it presents up.
	static func publicMockCalls(in _: PromotedMockRoot) -> PublicMockBuilderReading<[PublicMockCallRow], PublicMockCallsDecline> {
		.declined(.unread)
	}

	/// The fills piece: each fill a call in the public mock's tree passes, in the world's order, with what its tree holds.
	static func publicMockFills(in _: PromotedMockRoot) -> PublicMockBuilderReading<[PublicMockFillRow], PublicMockFillsDecline> {
		.declined(.unread)
	}
}
