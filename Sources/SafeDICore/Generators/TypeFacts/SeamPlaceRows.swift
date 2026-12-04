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

// A seam's places and fills as rows per record (fact 2 of the tree's deletion: lanes/c3/fact2-split-1203.md). A row reads
// only its record's facts and, through the fold, its children's rows: never the seam whose signature reads it, never a
// tree. So one row serves every seam, and every path, that builds the record. What a path binds from above, and the
// levels of the call a fill sits under, are the fold's parameters (`SeamPlacesAbove`), not row content.
//
// The type and its reading interface come first, so that the parts can write rows against it at once: A (place tree)
// fills `SeamPlaceRow.Call.seamCall`, B (iggd67) and C (fills) fill `SeamFillRow`, D (Entry) fills
// `SeamPlaceRow.Call.publicMockCall`, and E (C3) the own sites' fold, which also adds what a call presents back to the
// caller's own sites, a fact of the path. A part not written yet reads as
// `SeamPlaceRow.Unread`, which makes the fold decline the seam (`SeamPlacesFold.holesAndPlaces`), so its seam keeps
// today's path until the part is written.

/// What one record holds of a seam's places, read from the record alone: its children in the order it lists them, each a
/// hole site of its own, an alias, or a child built in line whose own row continues the fold, and the call the record
/// makes, if any, with what that call presents up.
struct SeamPlaceRow: Sendable {
	/// The row of `scope`'s record. Made once per record by the store (`SeamPlaceRows`).
	init(of scope: ConstructionScope) {
		children = scope.propertiesToGenerate.map { propertyToGenerate in
			switch propertyToGenerate {
			case let .instantiated(property, _, _, _):
				Child(property: property, kind: .builtInLine)
			case let .hole(property, erasedToConcreteExistential):
				Child(property: property, kind: .site(Site(erasedToConcreteExistential: erasedToConcreteExistential, isHeldInSendableWrapper: property.propertyType.isSendable)))
			case let .aliased(property, _, _, _, _):
				Child(property: property, kind: .alias)
			}
		}
		call = if scope.seamCall != nil {
			.seamCall(Presentation(of: scope))
		} else if scope.publicMockCall != nil {
			.unread(.publicMockCall)
		} else {
			.none
		}
	}

	/// The record's children, in the order the record lists them (`ConstructionScope.propertiesToGenerate`).
	let children: [Child]
	/// The call the record makes, `.none` for a record that calls neither a seam nor a public mock.
	let call: Call

	/// One child of the record.
	struct Child: Sendable {
		/// The property the record lists the child under.
		let property: Property
		let kind: Kind
	}

	enum Kind: Sendable {
		/// A hole of the record's own: a place a seam's builder fills, whose owner is the record's type.
		case site(Site)
		/// An alias, which holds no place.
		case alias
		/// A child built in line: its record's row continues the fold, under what this record binds.
		case builtInLine
	}

	/// What a hole site of the record holds that no path decides.
	struct Site: Sendable {
		let erasedToConcreteExistential: Bool
		/// Whether the hole's own property is a `Sendable` wrapper, which opens a `@Sendable` function for its builder. Whether
		/// an enclosing function the path passes through is `@Sendable` (a `Sendable` wrapper above, a cycle's function) is
		/// the path's, so the fold reads it from `SeamPlacesAbove.sendableFunctionDepths`, never from the row.
		let isHeldInSendableWrapper: Bool
	}

	/// The call a record makes, and what it presents of the called seam's or public mock's places.
	enum Call: Sendable {
		/// A record that calls nothing.
		case none
		/// A seam call (part A): the places of the called seam it passes up, the fills of an enclosing call it passes again,
		/// and what it adds to the caller's own sites' holes. Its fills are read as fill rows (`SeamPlaceRows.fillRows(of:)`).
		case seamCall(Presentation)
		/// A call of another module's public mock (part D), likewise.
		case publicMockCall(Presentation)
		/// A call whose part is not written yet: the fold declines every seam whose tree reaches it.
		case unread(Unread)
	}

	/// What a call presents up of the called seam's or public mock's places. Every list is in the order the call passes its
	/// builders (`ConstructionScope.holeArguments`), never in an order a set or dictionary gives.
	struct Presentation: Sendable {
		/// What `scope`'s record presents of the seam it calls, read from its hole arguments alone
		/// (`ConstructionScope.holeArguments`).
		init(of scope: ConstructionScope) {
			var passedUp = [PassedUpPlace]()
			var filledRecords = [FilledRecord]()
			for argument in scope.holeArguments {
				switch argument {
				case let .fill(hole, fillScope, _):
					filledRecords.append(FilledRecord(hole: hole, record: ObjectIdentifier(fillScope.identity)))
				case let .passUp(hole):
					passedUp.append(PassedUpPlace(hole: hole, routeThroughCall: hole.passedUpRoute))
				}
			}
			self.passedUp = passedUp
			self.filledRecords = filledRecords
		}

		/// The called seam's holes the call passes up rather than fills: each becomes a place of the caller's tree, reached
		/// through the call along `routeThroughCall`.
		let passedUp: [PassedUpPlace]
		/// The fills the call passes, each with the called seam's hole it is passed for and the record that builds it. A fill
		/// an enclosing call took the same record for is that call's fill passed again by name
		/// (`SeamSignature.Hole.reenteringPlaceFields`), which only the path tells: the fold reads it from
		/// `SeamPlacesAbove`, and keys it by the enclosing call's fill row.
		let filledRecords: [FilledRecord]
	}

	struct PassedUpPlace: Sendable {
		let hole: SeamSignature.Hole
		/// The route from the call to the hole inside the called seam (`SeamSignature.Hole.passedUpRoute`). The fold puts
		/// the path to the call in front of it.
		let routeThroughCall: [SeamSignature.Hole.DeclaredProperty]
	}

	struct FilledRecord: Sendable {
		let hole: SeamSignature.Hole
		/// The record that builds the fill (`ConstructionScope.identity`).
		let record: ObjectIdentifier
	}

	/// The part of fact 2 that writes what a row leaves unread. A seam whose fold reaches an unread row keeps today's path
	/// (`SeamPlacesFold.Outcome.declined`), a fallback: 2.4.7 does not tag while any case of this type is still written.
	enum Unread: Sendable {
		/// Part D, Entry.
		case publicMockCall
	}
}

/// A fill of a call: the calling record, and the called seam's hole the fill is for. One row serves every path that reaches
/// the call.
struct SeamFillRowKey: Hashable, Sendable {
	let callingRecord: ObjectIdentifier
	let site: SeamSignature.Hole.Site
}

/// What one fill of a call asks of the code around it (parts B and C), read from the calling record and the fill's own
/// tree: the enclosing fills and dispatchers a call inside it names, the builder structs it reads, and the labels of the
/// case payload it reads. The levels of the enclosing call themselves are the fold's parameter (`SeamPlacesAbove`), so one
/// fill under two enclosing calls is one row.
struct SeamFillRow: Sendable {
	let key: SeamFillRowKey
	let hole: SeamSignature.Hole
	/// What the calling record decides of what the fill binds from its site's struct, shared by the call's fill rows. The
	/// rest is what the fill's target reads from above it, which only a world holds, so the fold asks it once per call
	/// with the targets' reads (`FillStructBindingInputs.structBindings(ofFills:receivedByFillTarget:)`, each fill by its
	/// row's index), as the signature folds do (`TypeFactsReceives.boundFromScopeStruct(atEdge:)`).
	let structBindingInputs: FillStructBindingInputs
	/// What a call inside the fill asks of the calls around it; `.unread` until part C writes it.
	let inside: Inside

	enum Inside: Sendable {
		/// The fill's tree makes no call.
		case noCall
		/// The keys of the enclosing fills and dispatchers its calls name, the builder structs they read, and the payload
		/// labels they read, each list in the order the fill's tree reaches them.
		case calls(namedFills: [SeamFillRowKey], namedDispatchers: [SeamFillRowKey], builderStructsRead: [TypeDescription], payloadLabelsRead: [String])
		/// Part C, fills, has not written it: the fold declines the seam (`SeamPlacesFold.Outcome.declined`).
		case unread
	}
}

/// What the path from a seam's root to a record binds, which the fold hands down and no row holds: the declarations in
/// scope, the site path, the types from the root, the fills the path passes through, and where it enters a `@Sendable`
/// function. The fold holds one, `inout`, and pushes on entering a record and pops on leaving it, so a path costs its own
/// length and nothing is copied per child. Reading a label's nearest declaration scans back from the top.
struct SeamPlacesAbove: Sendable {
	/// Every declaration the path binds, outermost first; the nearest of a label is the last with that label.
	private(set) var declarations = [(label: String, declaration: SeamSignature.Hole.DeclaredProperty)]()
	/// The properties from the seam's root to the record.
	private(set) var sitePath = [Property]()
	/// The types the path builds, root first.
	private(set) var typesToOwner = [SeamSignature.Hole.PathType]()
	/// The fills the path passes through, outermost first.
	private(set) var enclosingFills = [SeamFillRowKey]()
	/// The positions in `sitePath` where the path enters a `@Sendable` function: a `Sendable` wrapper, or a cycle's
	/// function that is `@Sendable`.
	private(set) var sendableFunctionDepths = [Int]()

	/// How many of each list one record's entry pushed, which its exit pops.
	private var frames = [Frame]()

	private struct Frame: Sendable {
		let declarations: Int
		let sitePath: Int
		let typesToOwner: Int
		let enclosingFills: Int
		let sendableFunctionDepths: Int
	}

	/// The nearest declaration of `label` on the path, `nil` where the path binds none.
	func nearestDeclaration(of label: String) -> SeamSignature.Hole.DeclaredProperty? {
		declarations.last { $0.label == label }?.declaration
	}

	/// Enters a record: pushes what it binds for its subtree, the step to it, the fill it is the tree of, if any, and
	/// whether it opens a `@Sendable` function.
	mutating func enter(
		declaring declared: [(label: String, declaration: SeamSignature.Hole.DeclaredProperty)],
		along property: Property?,
		building pathType: SeamSignature.Hole.PathType?,
		insideFill fill: SeamFillRowKey?,
		opensSendableFunction: Bool,
	) {
		frames.append(Frame(declarations: declarations.count, sitePath: sitePath.count, typesToOwner: typesToOwner.count, enclosingFills: enclosingFills.count, sendableFunctionDepths: sendableFunctionDepths.count))
		declarations.append(contentsOf: declared)
		if let property {
			sitePath.append(property)
		}
		if let pathType {
			typesToOwner.append(pathType)
		}
		if let fill {
			enclosingFills.append(fill)
		}
		if opensSendableFunction {
			sendableFunctionDepths.append(sitePath.count)
		}
	}

	/// Leaves the record entered last, popping what its entry pushed.
	mutating func leave() {
		guard let frame = frames.popLast() else { return }
		declarations.removeLast(declarations.count - frame.declarations)
		sitePath.removeLast(sitePath.count - frame.sitePath)
		typesToOwner.removeLast(typesToOwner.count - frame.typesToOwner)
		enclosingFills.removeLast(enclosingFills.count - frame.enclosingFills)
		sendableFunctionDepths.removeLast(sendableFunctionDepths.count - frame.sendableFunctionDepths)
	}
}

/// Each record's place row and the fill rows of the call it makes, by the record's identity, in one entry per record. A
/// row reads its record alone, so the rows are built in one pass over the records of the module's seams before any seam's
/// pass starts (`init(of:)`), and every seam's fold, in whatever task it runs, reads the same store, which never changes.
struct SeamPlaceRows: Sendable {
	/// The rows of every record `roots` reach (`ConstructionScope.scopesOfWorld`), each record once.
	init(of roots: [ConstructionScope]) {
		var entries = [ObjectIdentifier: Entry]()
		for root in roots {
			for scope in root.scopesOfWorld where entries[ObjectIdentifier(scope.identity)] == nil {
				entries[ObjectIdentifier(scope.identity)] = Entry(record: scope.identity, row: SeamPlaceRow(of: scope), fillRows: Self.fillRows(of: scope))
			}
		}
		self.entries = entries
	}

	/// The row of `scope`'s record, `nil` where no root the store was built from reaches it.
	func row(of scope: ConstructionScope) -> SeamPlaceRow? {
		entries[ObjectIdentifier(scope.identity)]?.row
	}

	/// The fill rows of the call `scope`'s record makes, in the order the call passes its fills; empty for a record that
	/// makes no call or passes no fill, `nil` where no root the store was built from reaches it.
	func fillRows(of scope: ConstructionScope) -> [SeamFillRow]? {
		entries[ObjectIdentifier(scope.identity)]?.fillRows
	}

	/// One record's rows. It keeps the record alive, so no other record takes its address while the store lives.
	private struct Entry: Sendable {
		let record: ScopeRecord
		let row: SeamPlaceRow
		let fillRows: [SeamFillRow]
	}

	private let entries: [ObjectIdentifier: Entry]

	/// Part C writes what a call inside each asks; until then it reads as `SeamFillRow.Inside.unread`. The call's
	/// dispatchers are made only for a record that passes a fill.
	private static func fillRows(of scope: ConstructionScope) -> [SeamFillRow] {
		var rows = [SeamFillRow]()
		var structBindingInputs: FillStructBindingInputs?
		for argument in scope.holeArguments {
			switch argument {
			case let .fill(hole, _, _):
				let inputs = structBindingInputs ?? FillStructBindingInputs(of: scope, dispatchers: TypeFactsFillSendability.callDispatchers(of: scope))
				structBindingInputs = inputs
				rows.append(SeamFillRow(key: SeamFillRowKey(callingRecord: ObjectIdentifier(scope.identity), site: hole.site), hole: hole, structBindingInputs: inputs, inside: .unread))
			case .passUp:
				continue
			}
		}
		return rows
	}
}

/// A seam's holes and places, folded over the place rows from its root, down each path with what the path binds
/// (`SeamPlacesAbove`, held `inout`). Part E moves the own sites' path (`DependencyTreeGenerator.ownHolesFromFacts`) onto
/// it.
enum SeamPlacesFold {
	/// What the fold made of a seam. Never `nil`: a seam the rows do not give says which part leaves it unread, so every
	/// fallback to today's path is counted by its reason.
	enum Outcome {
		case folded(DependencyTreeGenerator.HolesAndPlaces)
		/// A row on the seam's walk is unread: the seam keeps today's path. 2.4.7 does not tag while any seam declines.
		case declined(SeamPlaceRow.Unread)
		/// Part E has not moved the own sites' path onto the fold yet.
		case notFoldedYet
	}

	static func holesAndPlaces(of _: Instantiable, root _: ConstructionScope, rows _: SeamPlaceRows) -> Outcome {
		.notFoldedYet
	}
}
