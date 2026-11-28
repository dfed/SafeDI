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

/// A row the module's pass lays out once (`TypeKeyBody.prelaidRowTexts(of:outerDeclarations:namesInScope:rootPassedArgumentNames:)`):
/// its record, its children placed, whether it is built in the `@Sendable` family, and what it reads from above, each
/// label either captured from the root's statement of its name or taken as a parameter.
struct RowPrelayInput: Sendable {
	let record: BuiltPlaceRecord
	let isInSendableFamily: Bool
	let reads: [RowRead]
}

/// The per-type plan the module's pass lays out: the root's body calls each row once, and each row is a variant whose
/// function takes every label it reads from above, captured where the call passes the root's statement of the label and
/// a parameter where it passes nothing.
struct RowPrelayPlan: TypeKeyVariantPlan {
	let rows: [RowPrelayInput]

	var bodyCount: Int {
		rows.count + 1
	}

	var rootStatements: [GeneratedCode] {
		rows.map { .indented(.place(PlacePlan(code: .empty, record: .built($0.record))), by: TypeKeyBody.rootStatementIndentation) }
	}

	func record(ofBody body: Int) -> BuiltPlaceRecord? {
		rows[body - 1].record
	}

	func childIndices(ofPlaceAt path: [Int], inBody body: Int) -> [Int] {
		body == 0 ? Array(rows.indices) : Array(TypeKeyLayout.statementCodes(of: rows[body - 1].record.children).indices)
	}

	func calls(of body: Int) -> [VariantCall] {
		guard body == 0 else { return [] }
		return rows.enumerated().map { index, row in
			var call = VariantCall(path: [index], property: row.record.property, calledBody: index + 1, arguments: row.reads.compactMap { read in
				read.type.map { read.isPassed ? .none : .declared(Property(label: read.label, typeDescription: $0), isBeingBuilt: false) }
			})
			call.passedArguments = row.record.passedArguments
			return call
		}
	}

	func labels(of body: Int) -> [String] {
		rows[body - 1].reads.filter { $0.type != nil }.map(\.label)
	}

	func answers(of body: Int) -> [Answer] {
		rows[body - 1].reads.compactMap { read in read.type.map { .declared(Property(label: read.label, typeDescription: $0), isBeingBuilt: false) } }
	}

	func isInSendableFamily(_ body: Int) -> Bool {
		body > 0 && rows[body - 1].isInSendableFamily
	}
}

extension TypeKeyBody {
	/// The text of each row's function, laid out once for the module from `rows`, the rows every world calls at its
	/// frontier, keyed as a world's layout keys the row's text (`RowTextKey`), with the text of every row they reach. The
	/// root declares `outerDeclarations`, a statement per label some row captures. Throws where the rows are not laid out.
	static func prelaidRowTexts(of rows: [RowPrelayInput], outerDeclarations: [Property], namesInScope: Set<String>, rootPassedArgumentNames: Set<String>) throws(TypeKeyRefusal) -> [RowTextKey: PrelaidFunctionText] {
		let plan = RowPrelayPlan(rows: rows)
		let rootStatements = try resolvingCalls(in: plan.rootStatements, ofBody: 0, plan: plan)
		var layout = TypeKeyLayout()
		layout.declareOuter(outerDeclarations)
		layout.namesInScope = namesInScope.union(rootPassedArgumentNames)
		layout.rootPassedArgumentNames = rootPassedArgumentNames
		layout.isModulePass = true
		layout.variants = rows.indices.map { index in
			CycleVariantRecord(record: rows[index].record, isInSendableFamily: plan.isInSendableFamily(index + 1), labels: plan.labels(of: index + 1), answers: plan.answers(of: index + 1))
		}
		_ = try layOut(rootStatements, in: &layout, laysOutEveryLoop: true).get()
		return layout.rowTexts
	}
}
