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

/// What a clean world's walk takes in place of a record at each variant of its frontier
/// (`NodeRecords.init(cleanWorld:frontierCalls:rows:rowOfVariant:outerDeclarations:)`): the record of the row the world
/// takes of the shared variant the variant's call lands on, whose overrides handed by its placing body the walk resolves
/// as it resolves every record's (`ValuePath.handedToChildrenByPlacingBody`). The row's record holds the rows it calls
/// (`MockWorldsRows.Row.callees`) as its children, each placed as the walk places a child, so that the world's body is the
/// body of the world built whole and lays out alike. That copy is world sized per world, a step toward laying out each row
/// once per module, which removes it. It holds the module's rows by reference, the rows the world reaches with their
/// children placed, and a row ID per variant of the world's top graph, for as long as the walk that reads it.
struct FrontierRowRecords: Sendable {
	/// The row each variant of the top graph takes, `nil` for a variant of the world's own.
	let rowByVariant: [Int32?]
	let rows: MockWorldsRows

	/// The rows `rowByVariant` names, each with the rows it calls placed in its record as the walk places a child, read
	/// with `mockRootNames`, the root's names.
	init(rowByVariant: [Int32?], rows: MockWorldsRows, mockRootNames: MockRootNames) {
		self.rowByVariant = rowByVariant
		self.rows = rows
		let world = MockWorldsRowWorld(graph: rows.shared.graph, names: LoggedMockRootNames(names: mockRootNames, log: MockRootNamesLog()))
		var expanded = [Int32: PlaceRecord]()
		// Callees first, so that each row's children are its callees' records as placed, each made once.
		var pending = rowByVariant.compactMap(\.self).map { (row: $0, calleesPlaced: false) }
		while let (rowID, calleesPlaced) = pending.popLast() {
			guard expanded[rowID] == nil else { continue }
			let row = rows.rows[Int(rowID)]
			guard case let .success(record) = row.content else { continue }
			guard calleesPlaced else {
				pending.append((rowID, true))
				pending += row.callees.map { (row: $0, calleesPlaced: false) }
				continue
			}
			guard case var .built(built) = record else {
				expanded[rowID] = record
				continue
			}
			let overrides = NodeRecords.mockOverridesOfChildren(of: world.declaration(of: row.sharedVariant), in: world, slots: nil)
			// Each callee placed as the walk places a child (`makePlace`): a built record resolved with the overrides its
			// placing body hands it, after the place that binds its override to a local where it is built in a `@Sendable`
			// function, and a rename or a place written as text as written, or no place where `mock()` binds it before its
			// nodes. No callee is a member of a loop of builders, whose binding its level holds: the table shares no
			// declaration that may take part in one (`MockWorldsTable.loopDeclarations(of:nodesByComponent:)`).
			// A row whose callee holds no record is not placed either, nor is any row that calls it: its record would build
			// the row without that child, passing `nil` where the child's value is required. Only a world built whole reaches
			// such a row (`MockWorldsSharing.reasonWorldIsBuiltWhole(ofWorld:)`), so it is never a clean world's frontier; the
			// module's pass of rows takes the frontier rows of every world that has names, and so leaves it out.
			let calleeRecords = row.callees.compactMap { expanded[$0] }
			guard calleeRecords.count == row.callees.count else { continue }
			var children = [GeneratedCode]()
			for (callee, child) in zip(row.callees, calleeRecords) {
				let calleeDeclaration = world.declaration(of: rows.rows[Int(callee)].sharedVariant)
				let binding = NodeRecords.mockOverridesBindingPlace(of: calleeDeclaration, record: child, in: world, slots: nil, hasConfigurationByDeclaration: nil)
				// No row holds a closer: the table shares no declaration on or reaching a cycle.
				let place: GeneratedCode = if case let .alias(aliasRecord) = child {
					NodeRecords.isBoundBeforeMockNodes(calleeDeclaration, in: world) ? .sequence([]) : .place(PlacePlan(code: .text(aliasRecord.text), record: child))
				} else {
					.place(PlacePlan(code: .empty, record: child.resolvingBuiltRecordsHandedToChildren(to: overrides)))
				}
				let boundPlace: GeneratedCode = binding.map { .sequence([.place(PlacePlan(code: .empty, record: .built($0.resolvingHandedToChildrenByPlacingBody(to: overrides)))), place]) } ?? place
				children.append(.indented(boundPlace, by: ScopeGenerator.standardIndent))
			}
			built.children = children
			// Whether `mock()` binds a rename before its nodes is a fact of the world's names, which the row's identity does
			// not hold yet, so a row that calls one is spelled by each world that takes it.
			let callsRename = row.callees.contains { callee in
				guard case .alias = expanded[callee] else { return false }
				return true
			}
			built.row = callsRename ? nil : rowID
			expanded[rowID] = .built(built)
		}
		expandedRecords = expanded
	}

	/// The record and the types spelled `@escaping` of the row `variant` takes, its children the rows it calls as the walk
	/// places them, or `nil` for a variant of the world's own.
	func record(of variant: VariantID) -> (record: PlaceRecord, escaping: Set<TypeDescription>)? {
		guard let rowID = rowByVariant[Int(variant)], let record = expandedRecords[rowID] else { return nil }
		return (record, rows.rows[Int(rowID)].escaping)
	}

	/// Each row `rowByVariant` names or a row it reaches calls, by row, with its children placed.
	private let expandedRecords: [Int32: PlaceRecord]
}

extension NodeRecords {
	/// The records of a clean mock world (`MockWorldSharingReport.World`): the records of `topGraph`, the world's top graph
	/// read with its root's complete names, made by the walk every world's records are made by, where each variant of its
	/// frontier takes the record of the row the world takes of the shared variant its call lands on
	/// (`FrontierRowRecords`) rather than making one. The whole-world passes run over the top graph, whose frontier
	/// declarations are leaves holding the rows of the shared subtree beneath them (`TypeFactsGraph.FrontierRows`).
	///
	/// - Parameters:
	///   - topGraph: The world's top graph (`MockWorldsSharedGraph.World.topGraph`), its `mockRootNames` the root's.
	///   - frontierCalls: The world's calls into the shared graph.
	///   - rows: The module's rows.
	///   - rowOfVariant: The row the world takes of each shared variant (`MockWorldsRows.rowOfVariantByWorld`).
	///   - outerDeclarations: What the mock root's body is declared inside, as its lowering hands its world built whole.
	init(cleanWorld topGraph: TypeFactsGraph, frontierCalls: [MockWorldsSharedGraph.FrontierCall], rows: MockWorldsRows, rowOfVariant: MockWorldsRows.WorldRows, outerDeclarations: [Property]) throws {
		var rowByVariant = [Int32?](repeating: nil, count: topGraph.variantCount)
		for call in frontierCalls {
			rowByVariant[Int(call.frontierVariant)] = rowOfVariant.row(of: call.sharedVariant)
		}
		try self.init(world: topGraph, seamTree: nil, seamHoles: nil, outerDeclarations: outerDeclarations, declaredTypeNames: nil, frontierRows: FrontierRowRecords(rowByVariant: rowByVariant, rows: rows, mockRootNames: topGraph.mockRootNames))
	}
}

extension PlaceRecord {
	/// The record with the overrides its placing body hands its children resolved to `overrides`
	/// (`BuiltPlaceRecord.resolvingHandedToChildrenByPlacingBody(to:)`), where it is built; a rename or a closer holds none.
	func resolvingBuiltRecordsHandedToChildren(to overrides: ValuePath) -> PlaceRecord {
		switch self {
		case let .built(built):
			.built(built.resolvingHandedToChildrenByPlacingBody(to: overrides))
		case .alias, .closer:
			self
		}
	}
}
