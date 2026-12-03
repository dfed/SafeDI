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
// `SeamPlaceRow.Call.publicMockCall`, and E (C3) the own sites' fold. A part not written yet reads as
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
				Child(property: property, kind: .site(Site(erasedToConcreteExistential: erasedToConcreteExistential, opensSendableFunction: property.propertyType.isSendable)))
			case let .aliased(property, _, _, _, _):
				Child(property: property, kind: .alias)
			}
		}
		call = if scope.seamCall != nil {
			.unread(.seamCall)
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
		/// Whether the hole is held in a `Sendable` wrapper, which opens its builder's function.
		let opensSendableFunction: Bool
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
		/// The called seam's holes the call passes up rather than fills: each becomes a place of the caller's tree, reached
		/// through the call along `routeThroughCall`.
		let passedUp: [PassedUpPlace]
		/// The fills an enclosing call built that this call passes again by name, each with the called seam's hole it is
		/// passed for (`SeamSignature.Hole.reenteringPlaceFields`).
		let reenteredFills: [ReenteredFill]
		/// What the call adds to a hole of the caller's own whose place it presents back
		/// (`SeamSignature.Hole.reenteringCallDeclarations`).
		let additionsToOwnSites: [SeamSignature.Hole.ReenteringCallDeclaration]
	}

	struct PassedUpPlace: Sendable {
		let hole: SeamSignature.Hole
		let routeThroughCall: [SeamSignature.Hole.DeclaredProperty]
	}

	struct ReenteredFill: Sendable {
		let fill: SeamFillRowKey
		let hole: SeamSignature.Hole
	}

	/// The part of fact 2 that writes what a row leaves unread.
	enum Unread: Sendable {
		/// Part A, place tree.
		case seamCall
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
	/// What the fill binds from its site's struct (`TypeFactsReceives.boundFromScopeStruct(atEdge:)`).
	let boundFromScopeStruct: [Property]
	/// What a call inside the fill asks of the calls around it; `.unread` until part C writes it.
	let inside: Inside

	enum Inside: Sendable {
		/// The fill's tree makes no call.
		case noCall
		/// The keys of the enclosing fills and dispatchers its calls name, the builder structs they read, and the payload
		/// labels they read, each list in the order the fill's tree reaches them.
		case calls(namedFills: [SeamFillRowKey], namedDispatchers: [SeamFillRowKey], builderStructsRead: [TypeDescription], payloadLabelsRead: [String])
		/// Part C, fills, has not written it: the fold declines the seam.
		case unread
	}
}

/// What the path from a seam's root to a record binds, which the fold hands down and no row holds: the declaration of each
/// label in scope, the fills and the types from the root, and the call a fill sits under.
struct SeamPlacesAbove: Sendable {
	/// The nearest declaration of each label, as the path binds it.
	var declarationByLabel = [String: SeamSignature.Hole.DeclaredProperty]()
	/// The properties from the seam's root to the record.
	var sitePath = [Property]()
	/// The types the path builds, root first.
	var typesToOwner = [SeamSignature.Hole.PathType]()
	/// The fills the path passes through, outermost first, with the call each sits under.
	var enclosingFills = [SeamFillRowKey]()
}

/// Each record's place row and each call's fill rows, made the first time a fold reaches the record, by the record's
/// identity, as `TypeFactsRecordFacts.ByRecord` keeps facts: a row reads the record alone, so every seam's fold reads the
/// same row.
struct SeamPlaceRows {
	init() {}

	mutating func row(of scope: ConstructionScope) -> SeamPlaceRow {
		let key = ObjectIdentifier(scope.identity)
		if let entry = rowByRecord[key] {
			return entry.row
		}
		let row = SeamPlaceRow(of: scope)
		rowByRecord[key] = (scope.identity, row)
		return row
	}

	/// The fill rows of the call `scope`'s record makes, in the order the call passes its fills; empty for a record that
	/// makes no call or passes no fill. Parts B and C write them; until then each reads as `SeamFillRow.Inside.unread`.
	mutating func fillRows(of scope: ConstructionScope) -> [SeamFillRow] {
		let key = ObjectIdentifier(scope.identity)
		if let entry = fillRowsByRecord[key] {
			return entry.rows
		}
		var rows = [SeamFillRow]()
		for argument in scope.holeArguments {
			switch argument {
			case let .fill(hole, _, _):
				rows.append(SeamFillRow(key: SeamFillRowKey(callingRecord: key, site: hole.site), hole: hole, boundFromScopeStruct: [], inside: .unread))
			case .passUp:
				continue
			}
		}
		fillRowsByRecord[key] = (scope.identity, rows)
		return rows
	}

	/// Each entry keeps its record alive, so no other record takes its address while the store lives.
	private var rowByRecord = [ObjectIdentifier: (record: ScopeRecord, row: SeamPlaceRow)]()
	private var fillRowsByRecord = [ObjectIdentifier: (record: ScopeRecord, rows: [SeamFillRow])]()
}

/// A seam's holes and places, folded over the place rows from its root, down each path with what the path binds
/// (`SeamPlacesAbove`). Part E moves the own sites' path (`DependencyTreeGenerator.ownHolesFromFacts`) onto it; until then,
/// and wherever a row on the walk is unread, it declines, and the seam keeps today's path.
enum SeamPlacesFold {
	/// `nil`: the rows do not give this seam's holes yet.
	static func holesAndPlaces(of _: Instantiable, root _: ConstructionScope, rows _: inout SeamPlaceRows) -> DependencyTreeGenerator.HolesAndPlaces? {
		nil
	}
}
