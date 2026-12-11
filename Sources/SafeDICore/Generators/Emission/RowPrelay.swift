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
	/// The row of the module's rows this input is, `MockWorldsRows.rows`' index.
	let row: Int32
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
	let declaredFunctions: [String: TypeKeyLayout.DeclaredFunction?]
	let reads: [String]
	let requiredReads: Set<String>
	let structuralKey: String
	/// The row's class in the pass (`PrelaidRows.classes`).
	let passClass: Int
}

/// What the module's pass of rows hands each world: the text of each row's function by its mark, the skeleton of each
/// row it read, and the domain of each plan node it read.
struct PrelaidRows: Sendable {
	var texts: [RowTextKey: PrelaidFunctionText]
	var skeletons: [Int32: RowSkeleton]
	var domains: [PlanNode: TypeKeyLayout.Domain]
	/// The pass's classes, by class, which a world reading a row as a leaf names beneath it.
	var classes: [PrelaidClass]
	/// The homes the module's mocked types declare, which a world calls in place of their rows' functions (`MockHomes`);
	/// `nil` where no test turns them on (`MockBuilderHomesObservation.writesHomes`).
	var homes: MockHomes?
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
		layout.spellsNamesAsSlots = true
		layout.hidesDeclarationsAboveLaterOnes = true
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
				passClass: layout.classByBody[body],
			)
		}
		return PrelaidRows(texts: layout.rowTexts, skeletons: skeletons, domains: layout.domainsByNode, classes: layout.prelaidClasses())
	}

	/// `statements(ofRootBody:outerDeclarations:namesInScope:rootPassedArgumentNames:laysOutEveryLoop:)` for a world some of
	/// whose places are built from rows (`BuiltPlaceRecord.row`), which reads each row the module's pass read from
	/// `prelaid` and spells none of them: each row's function is written as a reference, which
	/// `NameSlots.replacingRowReferences(in:references:texts:)` replaces with the pass's text.
	static func statementsReadingPrelaidRows(
		ofRootBody rootBody: [GeneratedCode],
		outerDeclarations: [Property],
		namesInScope: Set<String>,
		rootPassedArgumentNames: Set<String>,
		prelaid: PrelaidRows,
		rowsReadAsLeaves: Set<Int32>,
		readsRowAsCall: (@Sendable (Int32) -> Bool)? = nil,
	) -> Result<(statements: [GeneratedCode], references: [RowReference]), TypeKeyRefusal> {
		var layout = TypeKeyLayout()
		layout.declareOuter(outerDeclarations)
		layout.namesInScope = namesInScope.union(rootPassedArgumentNames)
		layout.rootPassedArgumentNames = rootPassedArgumentNames
		layout.prelaidRows = prelaid
		layout.spellsNamesAsSlots = true
		layout.hidesDeclarationsAboveLaterOnes = true
		layout.domainsByNode = prelaid.domains
		layout.rowsSpelledElsewhere = Set(prelaid.skeletons.keys)
		layout.rowsReadAsLeaves = rowsReadAsLeaves
		if let readsRowAsCall {
			layout.readsRowAsCall = readsRowAsCall
		}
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
	/// The module's pass of rows over `inputs`, the rows its clean worlds call at their frontiers, in the order the worlds
	/// first call them, each declared by what it reads from above: what each world reads in place of laying out its rows,
	/// `nil` where the pass lays out none. A row the pass refuses is left to each world that takes it to lay out itself,
	/// never the module's every row: where the pass of every row refuses, it is run again over the rows it lays out each
	/// alone. A row with no function is written in the body that places it, so it is no row of the pass.
	static func modulePassOfRows(_ inputs: [RowPrelayInput]) -> PrelaidRows? {
		// The pass declares each label its rows capture once, outside every row: a label two rows capture under different
		// types, as where one root builds a value lazily and another takes it as its mock's parameter, has no one type to
		// declare it with, so the rows that capture it are left to the worlds that read them.
		var capturedTypeSources = [String: Set<String>]()
		for row in inputs where row.record.hasFunction {
			for read in row.reads where !read.isPassed {
				capturedTypeSources[read.label, default: []].insert(read.type?.asSource ?? "")
			}
		}
		let rows = inputs.filter { row in
			row.record.hasFunction && row.reads.allSatisfy { read in read.isPassed || capturedTypeSources[read.label, default: []].count == 1 }
		}
		var capturedTypes = [String: TypeDescription]()
		for row in rows {
			for read in row.reads where !read.isPassed {
				capturedTypes[read.label] = read.type
			}
		}
		let outerDeclarations = capturedTypes.keys.sorted().compactMap { label in capturedTypes[label].map { Property(label: label, typeDescription: $0) } }
		let namesInScope = Set(outerDeclarations.map(\.label))
		func pass(of rows: [RowPrelayInput]) -> PrelaidRows? {
			do {
				return try prelaidRows(of: rows, outerDeclarations: outerDeclarations, namesInScope: namesInScope, rootPassedArgumentNames: [ReservedName.mockOverridesParameterName])
			} catch {
				return nil
			}
		}
		// A row's functions read from above only what the row's own reads name with a type: a label its worlds build with
		// `nil`, as beneath a scope still being built that declares it, is answered at the pass's root by the declaration
		// the pass makes for another row's read, a value none of the row's worlds hands it. Such a row is left to the worlds
		// that read it, and the pass runs once more without it; a pass that still has one lays out none.
		func rowsReadingApart(in prelaid: PrelaidRows, of rows: [RowPrelayInput]) -> Set<Int32> {
			// The labels of the root's declarations each class captures itself or through a class it calls, at any depth: for
			// each label, a walk back from the classes that capture it over the calls, so a loop of calls is walked once.
			var callersByClass = [[Int]](repeating: [], count: prelaid.classes.count)
			var capturingClassesByLabel = [String: [Int]]()
			for (passClass, prelaidClass) in prelaid.classes.enumerated() {
				for case let callee? in prelaidClass.calleeClasses {
					callersByClass[callee].append(passClass)
				}
				for label in prelaidClass.rootCapturedReadLabels {
					capturingClassesByLabel[label, default: []].append(passClass)
				}
			}
			var rootReadsByClass = [Set<String>](repeating: [], count: prelaid.classes.count)
			var work = 0
			for (label, capturingClasses) in capturingClassesByLabel {
				var reached = Set(capturingClasses)
				var pending = capturingClasses
				while let passClass = pending.popLast() {
					rootReadsByClass[passClass].insert(label)
					work += 1 + callersByClass[passClass].count
					for caller in callersByClass[passClass] where reached.insert(caller).inserted {
						pending.append(caller)
					}
				}
			}
			var readingApart = Set<Int32>()
			for row in rows {
				let typedReads = Set(row.reads.filter { $0.type != nil }.map(\.label))
				work += 1 + row.reads.count
				if let skeleton = prelaid.skeletons[row.row] {
					let readsFromAbove = rootReadsByClass[skeleton.passClass].union(prelaid.classes[skeleton.passClass].passedReadLabels)
					work += readsFromAbove.count
					if !readsFromAbove.isSubset(of: typedReads) {
						readingApart.insert(row.row)
					}
				}
			}
			GenerationWork.record(work, by: .findingRowsReadingRootApart)
			return readingApart
		}
		// A pass that refuses is run again over the rows that each lay out alone; one that reads a row apart is not, since
		// leaving that row to its worlds is what the second pass already did.
		func checkedPass(_ prelaid: PrelaidRows, of rows: [RowPrelayInput]) -> PrelaidRows? {
			let readingApart = rowsReadingApart(in: prelaid, of: rows)
			guard !readingApart.isEmpty else { return prelaid }
			let kept = rows.filter { !readingApart.contains($0.row) }
			return pass(of: kept).flatMap { rowsReadingApart(in: $0, of: kept).isEmpty ? $0 : nil }
		}
		if let prelaid = pass(of: rows) {
			return checkedPass(prelaid, of: rows)
		}
		let rowsLaidOutAlone = rows.filter { pass(of: [$0]) != nil }
		return pass(of: rowsLaidOutAlone).flatMap { checkedPass($0, of: rowsLaidOutAlone) }
	}

	/// The statements of a clean world's root, `leadingStatements` and then `rootBody` laid out reading each row
	/// `prelaid` holds, spelled with the pass's text of each row's function (`nil` where the world's layout refuses, which
	/// lays the world out whole), and whether the world read its rows as leaves: it reads each row as a leaf, which claims the names of the rows the
	/// row reaches without reading them, unless a row it reaches meets a class the world read itself, where it walks that
	/// row's skeleton instead, and the skeletons of the rows between.
	static func spelledWorldReadingPrelaidRows(ofRootBody rootBody: [GeneratedCode], leadingStatements: [GeneratedCode], outerDeclarations: [Property], prelaid: PrelaidRows) -> (text: String, readsRowsAsLeaves: Bool)? {
		laidWorldReadingPrelaidRows(ofRootBody: rootBody, leadingStatements: leadingStatements, outerDeclarations: outerDeclarations, prelaid: prelaid).flatMap { laid in
			NameSlots.replacingRowReferences(in: laid.text, references: laid.references, texts: prelaid.texts).map { ($0, laid.readsRowsAsLeaves) }
		}
	}

	/// The world `spelledWorldReadingPrelaidRows(ofRootBody:leadingStatements:outerDeclarations:prelaid:)` spells, before
	/// its row references are replaced: the text with a marker for each row's function (`NameSlots.rowReference(_:)`),
	/// the references, and whether the world read its rows as leaves.
	/// Where `readsRowAsCall` is given, the world reads each row it holds as a call (`TypeKeyLayout.readsRowAsCall`), and is
	/// `nil` where a read that walks no other row still refuses: its caller then reads the rows as rows
	/// (`TypeKeyBody.spelledStatementsReadingPrelaidRows(ofRootBody:leadingStatements:outerDeclarations:prelaid:mockAttributes:)`),
	/// as this read would without `readsRowAsCall`.
	static func laidWorldReadingPrelaidRows(ofRootBody rootBody: [GeneratedCode], leadingStatements: [GeneratedCode], outerDeclarations: [Property], prelaid: PrelaidRows, readsRowAsCall: (@Sendable (Int32) -> Bool)? = nil) -> (text: String, references: [RowReference], readsRowsAsLeaves: Bool)? {
		func read(rowsReadAsLeaves: Set<Int32>) -> Result<(statements: [GeneratedCode], references: [RowReference]), TypeKeyRefusal> {
			statementsReadingPrelaidRows(ofRootBody: rootBody, outerDeclarations: outerDeclarations, namesInScope: Set(outerDeclarations.map(\.label)), rootPassedArgumentNames: [ReservedName.mockOverridesParameterName], prelaid: prelaid, rowsReadAsLeaves: rowsReadAsLeaves, readsRowAsCall: readsRowAsCall)
		}
		// A row whose leaf meets a class the world reads is walked by its skeleton, with the rows between, and every other row
		// is still read as a leaf: each read that refuses walks more rows, so the reads end.
		var rowsReadAsLeaves = Set(prelaid.skeletons.keys)
		var readRows = read(rowsReadAsLeaves: rowsReadAsLeaves)
		// A read that calls rows and would walk none of the rows it reads as leaves would only walk rows it calls: it ends
		// here, and its caller reads the rows as rows.
		while case let .failure(.leafDescendantMeetsReadClass(rowsToWalk)) = readRows, readsRowAsCall == nil || !rowsReadAsLeaves.isDisjoint(with: rowsToWalk) {
			rowsReadAsLeaves = rowsReadAsLeaves.isDisjoint(with: rowsToWalk) ? [] : rowsReadAsLeaves.subtracting(rowsToWalk)
			readRows = read(rowsReadAsLeaves: rowsReadAsLeaves)
		}
		guard case let .success(laid) = readRows else { return nil }
		return (GeneratedCode.lines(leadingStatements + laid.statements).spelled(), laid.references, !rowsReadAsLeaves.isEmpty && !laid.references.isEmpty)
	}

	/// Each world read from `prelaid`, the module's pass of rows, compared with the world built whole: how many worlds
	/// that lay out are laid out again whole, since the pass left none of their rows or the world reading it refused, and
	/// how many of the others read their rows as leaves, and a line for each world whose text differs.
	static func prelaidRowsComparison(of worlds: [PrelaidRowsWorld], prelaid: PrelaidRows?) -> (laidOutAgainWholeCount: Int, readingRowsAsLeavesCount: Int, differences: [String]) {
		var laidOutAgainWholeCount = 0
		var readingRowsAsLeavesCount = 0
		var differences = [String]()
		for world in worlds {
			let labels = Set(world.outerDeclarations.map(\.label))
			guard let wholeText = statements(ofRootBody: world.wholeRootBody, outerDeclarations: world.outerDeclarations, namesInScope: labels, rootPassedArgumentNames: [ReservedName.mockOverridesParameterName], laysOutEveryLoop: true).map({ GeneratedCode.lines($0).spelled() }) else { continue }
			guard let (text, readsRowsAsLeaves) = prelaid.flatMap({ spelledWorldReadingPrelaidRows(ofRootBody: world.rootBody, leadingStatements: [], outerDeclarations: world.outerDeclarations, prelaid: $0) }) else {
				laidOutAgainWholeCount += 1
				continue
			}
			if readsRowsAsLeaves {
				readingRowsAsLeavesCount += 1
			}
			if text != wholeText {
				differences.append("\(world.mockedType): the world reading the module’s prelaid rows lays out otherwise than the world built whole")
			}
		}
		return (laidOutAgainWholeCount, readingRowsAsLeavesCount, differences)
	}
}
