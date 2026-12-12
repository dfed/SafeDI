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

/// Which generated function serves each variant of a world: the set of functions the per-caller table is solved over
/// (`TypeFactsCallerTable`). The set is fixed before the table, from the declarations and their wrappers alone, so which
/// functions exist never depends on what their callers pass; every difference between callers is a parameter the table
/// gives the function.
struct TypeFactsCallerFunctions: Sendable {
	/// One function per variant: today's split of a type's places by their keys, which the table takes as its input until
	/// a parameter carries each difference the keys split on.
	static func oneFunctionPerVariant(of world: some TypeFactsWorld) -> TypeFactsCallerFunctions {
		TypeFactsCallerFunctions(functionOfVariant: (0..<Int32(world.variantCount)).map(\.self), count: world.variantCount)
	}

	/// One function per built type and family: a type is generated once per world, and its `@Sendable` form a second time
	/// at most. Functions are numbered in the order of their first variant.
	static func oneFunctionPerTypeAndFamily(of world: some TypeFactsWorld) -> TypeFactsCallerFunctions {
		var functionByKey = [Int64: Int32]()
		var functionOfVariant = [Int32]()
		functionOfVariant.reserveCapacity(world.variantCount)
		for index in 0..<world.variantCount {
			let variant = VariantID(index)
			let key = Int64(world.builtType(of: world.declaration(of: variant)).raw) << 8 | Int64(world.family(of: variant).rawValue)
			if let function = functionByKey[key] {
				functionOfVariant.append(function)
			} else {
				let function = Int32(functionByKey.count)
				functionByKey[key] = function
				functionOfVariant.append(function)
			}
		}
		return TypeFactsCallerFunctions(functionOfVariant: functionOfVariant, count: functionByKey.count)
	}

	/// Per variant, the function that serves it.
	let functionOfVariant: [Int32]
	/// How many functions there are.
	let count: Int
}

/// What the calls of a generated function pass one of its reads from outside, over every call (`TypeFactsCallerTable`).
struct TypeFactsCallerAnswerKinds: OptionSet, Hashable, Sendable {
	let rawValue: UInt8

	/// No declaration answers the read at a call: nothing above binds it, a later child hides it, or the mock root's pin
	/// makes its value `nil` there.
	static let nilValue = TypeFactsCallerAnswerKinds(rawValue: 1 << 0)
	/// The mock root's own value, its override, at a call from the mock root's body that no declaration answers.
	static let mockRootValue = TypeFactsCallerAnswerKinds(rawValue: 1 << 1)
	/// A declaration of the caller's, bound at the call.
	static let declaration = TypeFactsCallerAnswerKinds(rawValue: 1 << 2)
	/// The caller's own parameter of the read, where the caller's function takes it.
	static let callersParameter = TypeFactsCallerAnswerKinds(rawValue: 1 << 3)
	/// The place a loop re-entry entered, which only the run decides: a member its parents' loops make again apart
	/// (`TypeFactsWorld.loopMembersSharedApart`), whose re-entry no static answer names.
	static let enteredPlace = TypeFactsCallerAnswerKinds(rawValue: 1 << 4)

	/// The kinds that are values a call hands, as against the caller's parameter.
	static let values: TypeFactsCallerAnswerKinds = [.nilValue, .mockRootValue, .declaration, .enteredPlace]
}

/// What one call of a generated function passes one of its reads (`TypeFactsCallerTable.answer(ofCall:of:at:in:)`).
struct TypeFactsCallerAnswer: Hashable, Sendable {
	/// The one kind of answer the call passes: `nilValue`, `mockRootValue`, `declaration` or `callersParameter`; empty where
	/// the call passes the caller's own one answer to its read at `callersPosition`, which every call of the caller passes
	/// alike.
	let kind: TypeFactsCallerAnswerKinds
	/// The declaration a `declaration` answer passes, -1 for any other.
	let declaration: DeclarationID
	/// For the caller's parameter or its own answer, the position of the caller's read the call passes on, -1 for any other.
	let callersPosition: Int32
}

/// One table per world of what each call of each generated function passes each read the function makes from outside,
/// solved once to a fixed point over a set of functions fixed before it (`TypeFactsCallerFunctions`).
///
/// Each cell, one per (function, read), holds the kinds of answer its calls pass and the one declaration they pass, or
/// that they pass several. Each call seeds its callee's cells: `nil`, the mock root's value or a declaration, from the
/// call's source and the mock root's pins. A source the caller passes through makes the callee's cell depend on the
/// caller's: it is offered the caller's kinds and declaration, and the caller's parameter where the caller's function
/// takes one. A cell takes a parameter where its calls pass more than one kind or declaration, the caller's parameter or a
/// place only the run decides; the parameter is optional where any call passes `nil`. Every edge joins one changed-cell
/// worklist, the calls' sources, the loop re-entries' (`TypeFactsWorld.madeAgainCalls(of:)`) and the calls that close a lazy
/// cycle on a function (`TypeFactsCycleFunctionParameters.closingEdges`), which hand the closer's cells to every variant of
/// the declaration they close on through one cell per (declaration, read), so that no edge pairs two declarations'
/// variants.
///
/// A cell's kinds and declaration only grow, and what a cell offers grows with them, so the fixed point is the least one
/// whatever order the worklist visits cells in. Each cell changes at most seven times (five kinds, then a declaration,
/// then several), so the work is linear in the cells and the sources of the calls; no key holds a path.
///
/// Nothing reads the table yet. It holds two bytes and four per cell, and a map from each (variant, read) to its cell, for
/// as long as its owner keeps it.
struct TypeFactsCallerTable: Sendable {
	/// Per (variant, read position), the cell of the variant's function for that read, -1 for a read whose channel carries
	/// no value.
	let cellOfRead: [Int32]
	/// Per variant, where its reads begin in `cellOfRead`, with one more entry for the end.
	let readOffsets: [Int32]
	/// Per cell, the function and the read it is of.
	let cellFunctions: [Int32]
	let cellReads: [ReadID]
	/// Per cell, the kinds of answer its calls pass.
	let kinds: [TypeFactsCallerAnswerKinds]
	/// Per cell, the declaration its calls pass, -1 for none and -2 for more than one.
	let declarations: [Int32]
	/// The functions the table is solved over.
	let functions: TypeFactsCallerFunctions
	/// The work the solve did: each read a cell is found for, each source offered and each dependent offered a changed cell.
	let work: Int

	/// The cell of `variant`'s function for its read at `position`, or `nil` for a read whose channel carries no value.
	func cell(of variant: VariantID, at position: Int) -> Int? {
		let cell = cellOfRead[Int(readOffsets[Int(variant)]) + position]
		return cell < 0 ? nil : Int(cell)
	}

	/// Whether the function of `cell` takes its read as a parameter: its calls pass more than one kind or declaration, or
	/// pass the caller's parameter or a place only the run decides.
	func takesParameter(_ cell: Int) -> Bool {
		Self.takesParameter(kinds: kinds[cell], declaration: declarations[cell])
	}

	/// Whether the parameter `cell`'s function takes is optional: a call passes `nil`.
	func takesOptionalParameter(_ cell: Int) -> Bool {
		takesParameter(cell) && kinds[cell].contains(.nilValue)
	}

	/// What `variant`'s call at `edgeIndex` passes its callee's read at `position`, once the table is solved: the answer its
	/// source gives, and for a source the caller passes through, the caller's parameter where the caller's function takes
	/// one and else the caller's own one answer.
	func answer(ofCall edgeIndex: Int, of variant: VariantID, at position: Int, in world: some TypeFactsWorld) -> TypeFactsCallerAnswer {
		let source = world.sources(ofCall: edgeIndex, of: variant)
		let pinned = world.sourceIsPinned(ofCall: edgeIndex, of: variant, at: position)
		switch source[source.startIndex + position].kind {
		case .none:
			return TypeFactsCallerAnswer(kind: variant == world.rootVariant(0) && rootTakesMockValues && !pinned ? .mockRootValue : .nilValue, declaration: -1, callersPosition: -1)
		case .bound:
			return TypeFactsCallerAnswer(kind: .declaration, declaration: source[source.startIndex + position].payload, callersPosition: -1)
		case .passedThrough:
			let callersPosition = source[source.startIndex + position].payload
			guard !pinned else { return TypeFactsCallerAnswer(kind: .nilValue, declaration: -1, callersPosition: -1) }
			let callerTakesParameter = cell(of: variant, at: Int(callersPosition)).map { takesParameter($0) } ?? false
			return TypeFactsCallerAnswer(kind: callerTakesParameter ? .callersParameter : [], declaration: -1, callersPosition: callersPosition)
		}
	}

	/// Whether the root's body takes values `mock()` is passed.
	let rootTakesMockValues: Bool

	static func takesParameter(kinds: TypeFactsCallerAnswerKinds, declaration: Int32) -> Bool {
		let values = kinds.intersection(.values)
		return kinds.contains(.callersParameter) || kinds.contains(.enteredPlace) || declaration == -2 || values.rawValue.nonzeroBitCount > 1
	}
}

extension TypeFactsGraph {
	/// The per-caller table of the world over `functions` (`TypeFactsCallerTable`), with the calls that close lazy cycles
	/// that `cycleFunctionParameters` lists, where the world has any.
	func callerTable(over functions: TypeFactsCallerFunctions, closingEdges: [TypeFactsCycleFunctionParameters.ClosingEdge]) -> TypeFactsCallerTable {
		var work = 0
		defer { GenerationWork.record(work, by: .solvingCallerTable) }

		// The label each declaration is built as, whose read of its own value is its own binding, which no caller passes.
		let ownLabels = graph.nodes.map(\.property?.label)
		work += ownLabels.count
		/// What a read of `declaration` is keyed by in the table: its label, or its channel for a read of no label; `nil` for
		/// a read that carries no value, or the declaration's read of its own value.
		func readKey(_ readID: ReadID, of declaration: DeclarationID) -> Int32? {
			let read = read(readID)
			guard read.channel.carriesValue, read.channel != .value || labelTexts[Int(read.label)] != ownLabels[Int(declaration)] else { return nil }
			return read.label >= 0 ? read.label : -1 - Int32(read.channel.rawValue)
		}

		// One cell per (function, label), in the order of the variants and their reads.
		var cellByKey = [Int64: Int32]()
		var cellOfRead = [Int32]()
		var readOffsets: [Int32] = [0]
		var cellFunctions = [Int32]()
		var cellReads = [ReadID]()
		for index in 0..<variantCount {
			let variant = VariantID(index)
			let function = functions.functionOfVariant[index]
			let declaration = declaration(of: variant)
			for readID in reads(of: declaration) {
				work += 1
				guard let readKey = readKey(readID, of: declaration) else {
					cellOfRead.append(-1)
					continue
				}
				let key = Int64(function) << 32 | Int64(UInt32(bitPattern: readKey))
				if let cell = cellByKey[key] {
					cellOfRead.append(cell)
				} else {
					let cell = Int32(cellFunctions.count)
					cellByKey[key] = cell
					cellFunctions.append(function)
					cellReads.append(readID)
					cellOfRead.append(cell)
				}
			}
			readOffsets.append(Int32(cellOfRead.count))
		}
		func cell(of variant: Int, at position: Int) -> Int32 {
			cellOfRead[Int(readOffsets[variant]) + position]
		}
		// One more cell per (declaration a lazy cycle closes on, read key): the closers' cells feed it, and it feeds every
		// variant of the declaration.
		let variantCellCount = cellFunctions.count

		var kinds = [TypeFactsCallerAnswerKinds](repeating: [], count: variantCellCount)
		var declarations = [Int32](repeating: -1, count: variantCellCount)
		var isQueued = [Bool](repeating: false, count: variantCellCount)
		var changed = [Int32]()
		// Each cell's dependents, as a list through `nextDependent` from `firstDependent`, -1 at its end.
		var firstDependent = [Int32](repeating: -1, count: variantCellCount)
		var dependentCells = [Int32]()
		var nextDependent = [Int32]()
		func addCell() -> Int32 {
			kinds.append([])
			declarations.append(-1)
			isQueued.append(false)
			firstDependent.append(-1)
			return Int32(kinds.count - 1)
		}
		func depend(_ dependent: Int32, on cell: Int32) {
			dependentCells.append(dependent)
			nextDependent.append(firstDependent[Int(cell)])
			firstDependent[Int(cell)] = Int32(dependentCells.count - 1)
		}
		func offer(_ offered: TypeFactsCallerAnswerKinds, declaration: Int32, to cell: Int32) {
			work += 1
			let index = Int(cell)
			let joinedDeclaration: Int32 = if declaration == -1 || declarations[index] == declaration {
				declarations[index]
			} else if declarations[index] == -1 {
				declaration
			} else {
				-2
			}
			guard !kinds[index].isSuperset(of: offered) || joinedDeclaration != declarations[index] else { return }
			kinds[index].formUnion(offered)
			declarations[index] = joinedDeclaration
			if !isQueued[index] {
				isQueued[index] = true
				changed.append(cell)
			}
		}

		let rootTakesMockValues = forMockGeneration
		let root = hasRoot ? Int(rootVariant(0)) : -1
		/// Seeds `callee`'s cells from a call's sources, made by `caller`; `isPinned` gives whether the source at a position
		/// is pinned.
		func seed(caller: Int, callee: Int, sources: ArraySlice<AnswerSource>, isPinned: (_ position: Int) -> Bool, entersPlace: Bool) {
			for (position, source) in sources.enumerated() {
				let calleeCell = cell(of: callee, at: position)
				guard calleeCell >= 0 else { continue }
				if entersPlace {
					offer(.enteredPlace, declaration: -1, to: calleeCell)
					continue
				}
				switch source.kind {
				case .none:
					offer(caller == root && rootTakesMockValues && !isPinned(position) ? .mockRootValue : .nilValue, declaration: -1, to: calleeCell)
				case .bound:
					offer(.declaration, declaration: source.payload, to: calleeCell)
				case .passedThrough:
					let callerCell = cell(of: caller, at: Int(source.payload))
					if isPinned(position) {
						// A pinned pass-through hands `nil` whatever the caller holds (`TypeFactsOutcomes.callAnswer(of:callerIsRoot:pin:)`).
						offer(.nilValue, declaration: -1, to: calleeCell)
					} else if callerCell >= 0 {
						work += 1
						depend(calleeCell, on: callerCell)
					}
				}
			}
		}
		if root >= 0 {
			// The root's own reads hold the mock root's value, or `nil` in production. A world built with declarations above
			// its root (a seam root's, `TypeFactsGraph.init(root:forMockGeneration:mockRootNames:rootDeclarations:)`) binds
			// some of them (`TypeFactsVariants.rootSources`); no world the table is solved for yet is built so, and the reader
			// that solves one seeds those reads with their declarations, with a test of its own.
			for position in 0..<Int(readOffsets[root + 1] - readOffsets[root]) {
				let rootCell = cell(of: root, at: position)
				guard rootCell >= 0 else { continue }
				offer(rootTakesMockValues ? .mockRootValue : .nilValue, declaration: -1, to: rootCell)
			}
		}
		let membersSharedApart = Set(loopMembersSharedApart)
		for caller in 0..<variantCount {
			let variant = VariantID(caller)
			for (edgeIndex, callee) in calls(of: variant).enumerated() {
				seed(caller: caller, callee: Int(callee), sources: sources(ofCall: edgeIndex, of: variant), isPinned: { sourceIsPinned(ofCall: edgeIndex, of: variant, at: $0) }, entersPlace: false)
			}
			// A loop re-entry is a call of the member's one function, handed what the parent binds at its edge.
			for (index, callee) in madeAgainCalls(of: variant).enumerated() {
				seed(caller: caller, callee: Int(callee), sources: sources(ofMadeAgainCall: index, of: variant), isPinned: { _ in false }, entersPlace: membersSharedApart.contains(declaration(of: callee)))
			}
		}
		// A call that closes a lazy cycle on a declaration calls the function of the place of that declaration above it, so
		// the closer's cells feed that declaration's: through one cell per (declaration, read), which every variant of the
		// declaration depends on, so the edges grow with the variants of each, never with their product.
		if !closingEdges.isEmpty {
			var variantsByDeclaration = [Int32: [Int32]]()
			for index in 0..<variantCount {
				work += 1
				variantsByDeclaration[declaration(of: VariantID(index)), default: []].append(Int32(index))
			}
			// The cells of each declaration closed on, by read key, made and fed to its variants when first met.
			var closedOnCellsByDeclaration = [DeclarationID: [Int32: Int32]]()
			for closingEdge in closingEdges {
				let closedOnCells: [Int32: Int32]
				if let existing = closedOnCellsByDeclaration[closingEdge.function] {
					closedOnCells = existing
				} else {
					var made = [Int32: Int32]()
					let closedOnReads = reads(of: closingEdge.function)
					for readID in closedOnReads {
						work += 1
						if let readKey = readKey(readID, of: closingEdge.function), made[readKey] == nil {
							made[readKey] = addCell()
						}
					}
					for variant in variantsByDeclaration[closingEdge.function, default: []] {
						for (position, readID) in closedOnReads.enumerated() {
							guard let readKey = readKey(readID, of: closingEdge.function), let closedOnCell = made[readKey] else { continue }
							work += 1
							depend(cell(of: Int(variant), at: position), on: closedOnCell)
						}
					}
					closedOnCellsByDeclaration[closingEdge.function] = made
					closedOnCells = made
				}
				for variant in variantsByDeclaration[closingEdge.closer, default: []] {
					for (position, readID) in reads(of: closingEdge.closer).enumerated() {
						guard let readKey = readKey(readID, of: closingEdge.closer), let closedOnCell = closedOnCells[readKey] else { continue }
						work += 1
						depend(closedOnCell, on: cell(of: Int(variant), at: position))
					}
				}
			}
		}

		while let cell = changed.popLast() {
			isQueued[Int(cell)] = false
			var offered = kinds[Int(cell)]
			if TypeFactsCallerTable.takesParameter(kinds: offered, declaration: declarations[Int(cell)]), Int(cell) < variantCellCount {
				offered.insert(.callersParameter)
			}
			let declaration = declarations[Int(cell)]
			var dependent = firstDependent[Int(cell)]
			while dependent >= 0 {
				offer(offered, declaration: declaration, to: dependentCells[Int(dependent)])
				dependent = nextDependent[Int(dependent)]
			}
		}

		return TypeFactsCallerTable(
			cellOfRead: cellOfRead,
			readOffsets: readOffsets,
			cellFunctions: cellFunctions,
			cellReads: cellReads,
			kinds: Array(kinds.prefix(variantCellCount)),
			declarations: Array(declarations.prefix(variantCellCount)),
			functions: functions,
			work: work,
			rootTakesMockValues: rootTakesMockValues,
		)
	}
}

extension TypeFactsReport {
	/// Which functions a test solves the per-caller table over (`TypeFactsCallerFunctions`).
	public enum CallerTableFunctions: Sendable {
		/// One per built type and family, the set the table is meant for.
		case oneFunctionPerTypeAndFamily
		/// One per variant, today's split.
		case oneFunctionPerVariant
	}

	/// The world's per-caller table, solved where a test asks (`TypeFactsGraph.callerTable(over:closingEdges:)`): a line per
	/// cell that some call reaches, in the order of the functions and then of their reads, spelling the function's type
	/// (and `@Sendable` for its `@Sendable` form), the read, the kinds of answer its calls pass, the declaration they pass, and
	/// whether the function takes the read as a parameter; and the work the solve did.
	public func callerTable(over functions: CallerTableFunctions = .oneFunctionPerTypeAndFamily) -> (lines: [String], work: Int) {
		let callerFunctions = switch functions {
		case .oneFunctionPerTypeAndFamily:
			TypeFactsCallerFunctions.oneFunctionPerTypeAndFamily(of: graph)
		case .oneFunctionPerVariant:
			TypeFactsCallerFunctions.oneFunctionPerVariant(of: graph)
		}
		let closingEdges = graph.cycleFacts.map { graph.cycleFunctionParameters(in: $0).closingEdges } ?? []
		let table = graph.callerTable(over: callerFunctions, closingEdges: closingEdges)
		var firstVariantOfFunction = [Int32](repeating: -1, count: callerFunctions.count)
		for (variant, function) in callerFunctions.functionOfVariant.enumerated() where firstVariantOfFunction[Int(function)] < 0 {
			firstVariantOfFunction[Int(function)] = Int32(variant)
		}
		func name(of declaration: Int32) -> String {
			nodes[Int(declaration)].declaration
		}
		/// A read as the table keys it: its label, or its channel for a read of no label.
		func name(ofRead readID: ReadID) -> String {
			let read = graph.read(readID)
			return read.label >= 0 ? graph.labelTexts[Int(read.label)] : read.channel.name
		}
		/// The kinds of answer `kinds` holds as the table spells them, with `declaration` for a declaration's.
		func names(of cellKinds: TypeFactsCallerAnswerKinds, declaration: Int32) -> String {
			var kinds = [String]()
			if cellKinds.contains(.nilValue) {
				kinds.append("nil")
			}
			if cellKinds.contains(.mockRootValue) {
				kinds.append("mock root")
			}
			if cellKinds.contains(.declaration) {
				kinds.append(declaration == -2 ? "declarations" : name(of: declaration))
			}
			if cellKinds.contains(.callersParameter) {
				kinds.append("caller’s parameter")
			}
			if cellKinds.contains(.enteredPlace) {
				kinds.append("entered place")
			}
			return kinds.joined(separator: ", ")
		}
		// What each call passes a read whose function takes it as a parameter, each answer once per cell, in call order.
		var callAnswersByCell = [Int: [String]]()
		for index in 0..<graph.variantCount {
			let caller = VariantID(index)
			let callerType = graph.graph.nodes[Int(graph.declaration(of: caller))].scope.instantiable.concreteInstantiable.asSource
			let callerReads = graph.reads(of: graph.declaration(of: caller))
			for (edgeIndex, callee) in graph.calls(of: caller).enumerated() {
				for position in 0..<graph.reads(of: graph.declaration(of: callee)).count {
					guard let cell = table.cell(of: callee, at: position), table.takesParameter(cell) else { continue }
					let answer = table.answer(ofCall: edgeIndex, of: caller, at: position, in: graph)
					let description = answer.kind.isEmpty
						? "caller’s own \(name(ofRead: callerReads[callerReads.startIndex + Int(answer.callersPosition)]))"
						: names(of: answer.kind, declaration: answer.declaration)
					let line = "  from \(callerType): \(description)"
					if !callAnswersByCell[cell, default: []].contains(line) {
						callAnswersByCell[cell, default: []].append(line)
					}
				}
			}
		}
		var lines = [(function: Int32, cell: Int, line: String)]()
		for cell in table.kinds.indices where !table.kinds[cell].isEmpty {
			let function = table.cellFunctions[cell]
			let variant = VariantID(firstVariantOfFunction[Int(function)])
			let kinds = [names(of: table.kinds[cell], declaration: table.declarations[cell])]
			let parameter = table.takesOptionalParameter(cell) ? "optional parameter" : table.takesParameter(cell) ? "parameter" : "no parameter"
			let family = graph.family(of: variant) == .sendable ? " @Sendable" : ""
			let type = graph.graph.nodes[Int(graph.declaration(of: variant))].scope.instantiable.concreteInstantiable.asSource
			lines.append((function, cell, (["\(type)\(family) \(name(ofRead: table.cellReads[cell])): [\(kinds.joined(separator: ", "))] \(parameter)"] + callAnswersByCell[cell, default: []]).joined(separator: "\n")))
		}
		return (lines.sorted { ($0.function, $0.cell) < ($1.function, $1.cell) }.map(\.line), table.work)
	}
}
