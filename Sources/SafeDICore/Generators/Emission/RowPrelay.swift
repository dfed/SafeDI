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

/// A row the module's pass lays out once (`TypeKeyBody.prelaidRows(of:outerDeclarations:namesInScope:rootPassedArgumentNames:)`):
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

	func childIndices(ofPlaceAt _: [Int], inBody body: Int) -> [Int] {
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

/// What the module's pass read of a row's body, which a world reads in place of the row's records: the records of the
/// body's statements and what the walk declares of them (`TypeKeyLayout.declareChildren`), the labels the body reads from
/// above and those some read requires, and the body's structural key outside any family, as the pass's ids spell it.
/// Each is the row's own, whatever world reads it.
struct RowSkeleton: Sendable {
	let children: [PlaceRecord]
	let positionsByLabel: [String: [Int]]
	let positionsByDeclaredFunction: [String: [Int]]
	let declaredFunctions: [String: TypeKeyLayout.DeclaredFunction]
	let reads: [String]
	let requiredReads: Set<String>
	let structuralKey: String
}

/// What the module's pass of rows hands each world: the text of each row's function by its mark, the skeleton of each
/// row it read, and the domain of each plan node it read.
struct PrelaidRows: Sendable {
	var texts: [RowTextKey: PrelaidFunctionText]
	var skeletons: [Int32: RowSkeleton]
	var domains: [PlanNode: TypeKeyLayout.Domain]
}

extension TypeKeyBody {
	/// The text of each row's function, laid out once for the module from `rows`, the rows every world calls at its
	/// frontier, keyed as a world's layout keys the row's text (`RowTextKey`), with the text of every row they reach, and
	/// what the pass read of each row. The root declares `outerDeclarations`, a statement per label some row captures.
	/// Throws where the rows are not laid out.
	static func prelaidRows(of rows: [RowPrelayInput], outerDeclarations: [Property], namesInScope: Set<String>, rootPassedArgumentNames: Set<String>) throws(TypeKeyRefusal) -> PrelaidRows {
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
		var skeletons = [Int32: RowSkeleton]()
		var parts = StructuralKeyParts()
		for body in layout.bodies.indices.dropFirst() {
			guard let record = layout.bodies[body].record, let row = record.row, skeletons[row] == nil else { continue }
			let children = TypeKeyLayout.statementCodes(of: record.children).compactMap(TypeKeyLayout.record(of:))
			let key = layout.structuralKey(of: body, isInSendableFamily: false, parts: &parts, keysVariantParameters: false)
			skeletons[row] = RowSkeleton(
				children: children,
				positionsByLabel: layout.bodies[body].positionsByLabel,
				positionsByDeclaredFunction: layout.bodies[body].positionsByDeclaredFunction,
				declaredFunctions: layout.declaredFunctionsByBody[body] ?? [:],
				reads: layout.reads[body],
				requiredReads: layout.requiredReads[body],
				structuralKey: key.map(String.init).joined(separator: ","),
			)
		}
		return PrelaidRows(texts: layout.rowTexts, skeletons: skeletons, domains: layout.domainsByNode)
	}

	/// `statementsSpellingRows(ofRootBody:outerDeclarations:namesInScope:rootPassedArgumentNames:rowsSpelledElsewhere:)`
	/// for a world that reads each row the module's pass read from `prelaid`, and spells none of them.
	static func statementsReadingPrelaidRows(
		ofRootBody rootBody: [GeneratedCode],
		outerDeclarations: [Property],
		namesInScope: Set<String>,
		rootPassedArgumentNames: Set<String>,
		prelaid: PrelaidRows,
	) -> Result<(statements: [GeneratedCode], references: [RowReference]), TypeKeyRefusal> {
		var layout = TypeKeyLayout()
		layout.declareOuter(outerDeclarations)
		layout.namesInScope = namesInScope.union(rootPassedArgumentNames)
		layout.rootPassedArgumentNames = rootPassedArgumentNames
		layout.prelaidRows = prelaid
		layout.domainsByNode = prelaid.domains
		layout.rowsSpelledElsewhere = Set(prelaid.skeletons.keys)
		return layOut(rootBody, in: &layout, laysOutEveryLoop: true).map { ($0, layout.rowReferences) }
	}
}

/// A mock world the module's pass of rows is checked against: its root's body read with rows, the same root's body built
/// whole, and the declarations before both.
struct PrelaidRowsWorld {
	let mockedType: String
	let rootBody: [GeneratedCode]
	let wholeRootBody: [GeneratedCode]
	let outerDeclarations: [Property]
}

extension TypeKeyBody {
	/// The module's pass of rows run over `worlds`, each world then read from what the pass read of its rows and compared
	/// with the world built whole: how many worlds that lay out are laid out again whole, since the pass, or the world
	/// reading it, refused them, and a line for each world whose text differs. What each row reads from above is taken
	/// from the first world's own layout that reaches the row, until the rows hold it themselves.
	static func prelaidRowsComparison(of worlds: [PrelaidRowsWorld]) -> (laidOutAgainWholeCount: Int, differences: [String]) {
		let rootPassedArgumentNames: Set = [ReservedName.mockOverridesParameterName]
		var inputs = [Int32: RowPrelayInput]()
		var order = [Int32]()
		var capturedTypes = [String: TypeDescription]()
		var namesInScope = Set<String>()
		var wholeTexts = [String?]()
		for world in worlds {
			let labels = Set(world.outerDeclarations.map(\.label))
			namesInScope.formUnion(labels)
			let layout = statementsSpellingRows(ofRootBody: world.rootBody, outerDeclarations: world.outerDeclarations, namesInScope: labels, rootPassedArgumentNames: rootPassedArgumentNames, rowsSpelledElsewhere: [])
			wholeTexts.append(statements(ofRootBody: world.wholeRootBody, outerDeclarations: world.outerDeclarations, namesInScope: labels, rootPassedArgumentNames: rootPassedArgumentNames, laysOutEveryLoop: true).map { GeneratedCode.lines($0).spelled() })
			guard let layout else { continue }
			// The frontier's rows, outermost first: a row's own reads are what its world's layout gave it.
			var pending = Array(world.rootBody.reversed())
			while let code = pending.popLast() {
				guard case let .built(built) = TypeKeyLayout.record(of: code) else { continue }
				guard let row = built.row else {
					pending.append(contentsOf: built.children.reversed())
					continue
				}
				guard inputs[row] == nil, let reads = layout.rowReads[row] else { continue }
				let captured = reads.filter { !$0.isPassed }.compactMap { read in read.type.map { (read.label, $0) } }
				guard captured.allSatisfy({ capturedTypes[$0.0] == nil || capturedTypes[$0.0] == $0.1 }) else { continue }
				for (label, type) in captured {
					capturedTypes[label] = type
				}
				inputs[row] = RowPrelayInput(record: built, isInSendableFamily: layout.rowTexts.keys.contains { $0.row == row && $0.isSendable }, reads: reads)
				order.append(row)
			}
		}
		// A label one row captures from the root and another takes as a parameter would resolve to the root's declaration in
		// both: such a row is left to each world to read itself.
		let passedLabels = Set(inputs.values.flatMap { $0.reads.filter(\.isPassed).map(\.label) })
		let rows = order.filter { row in inputs[row]?.reads.allSatisfy { $0.isPassed || $0.type == nil || !passedLabels.contains($0.label) } == true }.compactMap { inputs[$0] }
		let prelaid: PrelaidRows?
		do {
			prelaid = try prelaidRows(of: rows, outerDeclarations: capturedTypes.keys.sorted().compactMap { label in capturedTypes[label].map { Property(label: label, typeDescription: $0) } }, namesInScope: namesInScope, rootPassedArgumentNames: rootPassedArgumentNames)
		} catch {
			prelaid = nil
		}
		var laidOutAgainWholeCount = 0
		var differences = [String]()
		for (world, wholeText) in zip(worlds, wholeTexts) {
			guard let wholeText else { continue }
			let labels = Set(world.outerDeclarations.map(\.label))
			var text: String?
			if let prelaid, case let .success(laid) = statementsReadingPrelaidRows(ofRootBody: world.rootBody, outerDeclarations: world.outerDeclarations, namesInScope: labels, rootPassedArgumentNames: rootPassedArgumentNames, prelaid: prelaid) {
				text = NameSlots.replacingRowReferences(in: GeneratedCode.lines(laid.statements).spelled(), references: laid.references, texts: prelaid.texts)
			}
			if let text {
				if text != wholeText {
					differences.append("\(world.mockedType): the world reading the module’s prelaid rows lays out otherwise than the world built whole")
				}
			} else {
				laidOutAgainWholeCount += 1
			}
		}
		return (laidOutAgainWholeCount, differences)
	}
}
