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

/// The rows of the mock worlds' shared graph (`MockWorldsRows`), each with the rows it calls placed in its record as a
/// clean world's walk places a child, expanded once per module: each row is expanded the first time a world reaches it,
/// worlds in the order of `MockWorldsSharing.worlds`, with that world's names, its callees first, and its children are the
/// table's records of its callees, held by reference, each resolved with the overrides the row's body hands it.
///
/// A row's expansion reads the world's names only through the questions it logs (`namesRead`), and a world takes a row
/// only where it answers every question the row's own making logged alike (`MockWorldsRows`), so every world that takes
/// a row expands it as the table holds it wherever the questions its expansion asked are among those: the sharing report
/// checks that each world answers them alike (`MockWorldsSharing.report(…)`). Made by the mock worlds'
/// pre-pass (`MockWorldsSharing`), it holds a record per row the worlds reach, module sized, for as long as the pre-pass
/// is kept: the module's pass of rows reads it (`MockWorldsSharing.prelaidRowInputs()`), and so does each clean world's
/// walk (`FrontierRowRecords`).
struct MockWorldsExpandedRows: Sendable {
	/// One row's record with its children placed.
	struct Row: Sendable {
		/// The row's record, its children its callees' records placed as the walk places a child.
		let record: PlaceRecord
		/// The questions the row's own expansion asked of the expanding world's names, beside its callees', with the
		/// answers it read.
		let namesRead: [(question: MockRootNamesQuestion, answer: String)]
		/// Whether the row's expansion or a callee's beneath it read the world's names, or the row calls a rename, whose
		/// place `mock()`'s binding of it decides (`NodeRecords.isBoundBeforeMockNodes(_:in:)`): its record is then the
		/// expanding world's to make.
		let readsWorldsNamesBeneath: Bool
	}

	/// Each row a world reaches, by row ID.
	let rowsByID: [Int32: Row]

	/// - Parameters:
	///   - rows: The module's rows.
	///   - namesByWorld: Each world's names, in the order of the rows' worlds; `nil` for a world whose root its world does
	///     not name, which reaches no row here.
	///   - frontierCallsByWorld: Each world's calls into the shared graph, in the same order.
	init(rows: MockWorldsRows, namesByWorld: [MockRootNames?], frontierCallsByWorld: [[MockWorldsSharedGraph.FrontierCall]]) {
		var expanded = [Int32: Row]()
		for (index, (names, frontierCalls)) in zip(namesByWorld, frontierCallsByWorld).enumerated() {
			guard let names else { continue }
			let rowOfVariant = rows.rowOfVariantByWorld[index]
			Self.expand(frontierCalls.compactMap { rowOfVariant.row(of: $0.sharedVariant) }, rows: rows, mockRootNames: names, reusing: nil, into: &expanded, countingWorkAs: .expandingPrelayRows)
		}
		rowsByID = expanded
	}

	/// Expands into `expanded` each of `rowIDs` and each row it calls, callees first, read with `mockRootNames`, but a row
	/// `expanded` holds already, and a row `module` holds whose expansion reads no world's names, which `expanded` takes as
	/// `module` holds it.
	static func expand(_ rowIDs: [Int32], rows: MockWorldsRows, mockRootNames: MockRootNames, reusing module: MockWorldsExpandedRows?, into expanded: inout [Int32: Row], countingWorkAs step: GenerationWork.Step) {
		// Callees first, so that each row's children are its callees' records as placed, each made once.
		var pending = rowIDs.map { (row: $0, calleesPlaced: false) }
		while let (rowID, calleesPlaced) = pending.popLast() {
			guard expanded[rowID] == nil else { continue }
			if let moduleRow = module?.rowsByID[rowID], !moduleRow.readsWorldsNamesBeneath {
				expanded[rowID] = moduleRow
				continue
			}
			let row = rows.rows[Int(rowID)]
			guard case let .success(record) = row.content else { continue }
			guard calleesPlaced else {
				pending.append((rowID, true))
				pending += row.callees.map { (row: $0, calleesPlaced: false) }
				continue
			}
			GenerationWork.record(1, by: step)
			guard case var .built(built) = record else {
				expanded[rowID] = Row(record: record, namesRead: [], readsWorldsNamesBeneath: false)
				continue
			}
			let log = MockRootNamesLog()
			let world = MockWorldsRowWorld(graph: rows.shared.graph, names: LoggedMockRootNames(names: mockRootNames, log: log), publicMockCallParts: rows.shared.graph.publicMockCallParts)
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
			let calleeRows = row.callees.compactMap { expanded[$0] }
			guard calleeRows.count == row.callees.count else { continue }
			var children = [GeneratedCode]()
			var calleeReadsWorldsNames = false
			for (callee, child) in zip(row.callees, calleeRows) {
				calleeReadsWorldsNames = calleeReadsWorldsNames || child.readsWorldsNamesBeneath
				let calleeDeclaration = world.declaration(of: rows.rows[Int(callee)].sharedVariant)
				let binding = NodeRecords.mockOverridesBindingPlace(of: calleeDeclaration, record: child.record, in: world, slots: nil, hasConfigurationByDeclaration: nil)
				// No row holds a closer: the table shares no declaration on or reaching a cycle.
				let place: GeneratedCode = if case let .alias(aliasRecord) = child.record {
					NodeRecords.isBoundBeforeMockNodes(calleeDeclaration, in: world) ? .sequence([]) : .place(PlacePlan(code: .text(aliasRecord.text), record: child.record))
				} else {
					.place(PlacePlan(code: .empty, record: child.record.resolvingBuiltRecordsHandedToChildren(to: overrides)))
				}
				let boundPlace: GeneratedCode = binding.map { .sequence([.place(PlacePlan(code: .empty, record: .built($0.resolvingHandedToChildrenByPlacingBody(to: overrides)))), place]) } ?? place
				children.append(.indented(boundPlace, by: ScopeGenerator.standardIndent))
			}
			// The places the record binds before its children, a value `mock()` takes as a `@Sendable` autoclosure read from
			// its local (`NodeRecords.mockPlaceBuilderBindings(of:in:)`), stay before them: the row's record was made with a
			// placeholder per callee after them.
			built.children = built.children.dropLast(row.callees.count) + children
			// Whether `mock()` binds a rename before its nodes is a fact of the world's names, which the row's identity does
			// not hold yet, so a row that calls one is spelled by each world that takes it.
			let callsRename = row.callees.contains { callee in
				guard case .alias = expanded[callee]?.record else { return false }
				return true
			}
			built.row = callsRename ? nil : rowID
			var namesRead = [(question: MockRootNamesQuestion, answer: String)]()
			for case let (.names(question), answer) in log.entries {
				namesRead.append((question, answer))
			}
			expanded[rowID] = Row(record: .built(built), namesRead: namesRead, readsWorldsNamesBeneath: !log.entries.isEmpty || callsRename || calleeReadsWorldsNames)
		}
	}
}
