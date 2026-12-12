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
	/// at most. The root's variant is a function of its own: the root's body is no generated function, so a builder of the
	/// root's type beneath it never shares the body's reads. Functions are numbered in the order of their first variant.
	static func oneFunctionPerTypeAndFamily(of world: some TypeFactsWorld) -> TypeFactsCallerFunctions {
		var functionByKey = [Int64: Int32]()
		var functionOfVariant = [Int32]()
		functionOfVariant.reserveCapacity(world.variantCount)
		let root = world.rootCount > 0 ? Int(world.rootVariant(0)) : -1
		for index in 0..<world.variantCount {
			let variant = VariantID(index)
			// The family takes eight bits, which its few cases fit; the root's key is -1, which no type's is.
			let key = index == root ? -1 : Int64(world.builtType(of: world.declaration(of: variant)).raw) << 8 | Int64(world.family(of: variant).rawValue)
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

/// What one call of a generated function passes one of its reads: a call of the caller's body
/// (`TypeFactsCallerTable.answer(ofCall:of:at:in:)`), a loop re-entry (`answer(ofMadeAgainCall:of:at:in:)`) or a call that
/// closes a lazy cycle (`answer(ofClosingCallBy:at:)`).
struct TypeFactsCallerAnswer: Hashable, Sendable {
	/// The one kind of answer the call passes: `nilValue`, `mockRootValue`, `declaration`, `callersParameter` or
	/// `enteredPlace`; empty where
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
/// Each cell, one per (function, label, form), holds the kinds of answer its calls pass and the one declaration they pass, or
/// that they pass several. Each call seeds its callee's cells: `nil`, the mock root's value or a declaration, from the
/// call's source and the mock root's pins. A source the caller passes through makes the callee's cell depend on the
/// caller's: it is offered the caller's kinds and declaration, which are the values the caller's parameter carries where
/// it takes one. A cell takes a parameter where its calls pass more than one kind or declaration, or a place only the run
/// decides; the parameter is optional where any call passes `nil`. Every edge joins one changed-cell
/// worklist, the calls' sources, the loop re-entries' (`TypeFactsWorld.madeAgainCalls(of:)`) and the calls that close a lazy
/// cycle on a function (`TypeFactsCycleFunctionParameters.closingEdges`), which hand the closer's cells to every variant of
/// the declaration they close on through one cell per (declaration, read), so that no edge pairs two declarations'
/// variants.
///
/// A read's form is the forms its declaration's subtree receives the label in under the read's channel, each unwrapped, so
/// that `T` and `T?` are one form: a required receive's for a read of the value, a receive only if available's for the
/// optional channels (`TypeFactsCallerTable.forms`). Two reads of one label in different forms are two cells, which a
/// call may answer apart.
///
/// A cell's kinds and declaration only grow, and what a cell offers grows with them, so the fixed point is the least one
/// whatever order the worklist visits cells in. Each cell changes at most six times (four kinds, then a declaration,
/// then several), so the work is linear in the cells and the sources of the calls; no key holds a path.
///
/// Nothing reads the table yet. It holds two bytes and four per cell, and a map from each (variant, read) to its cell, for
/// as long as its owner keeps it.
struct TypeFactsCallerTable: Sendable {
	/// Per (variant, read position), the cell of the variant's function for that read, -1 for a read whose channel carries
	/// no value.
	let cellOfRead: [Int32]
	/// Per (variant, read position), the declaration that answers the read inside the variant's own function, -1 for any
	/// other read: the variant's own declaration for its read of its own label, which its parent binds to it, and the member
	/// it makes again for a read of the label it rebinds the member as (`TypeFactsWorld.madeAgain(of:)`). No call answers
	/// such a read, so it has no cell.
	let localDeclarationOfRead: [Int32]
	/// Per variant, where its reads begin in `cellOfRead`, with one more entry for the end.
	let readOffsets: [Int32]
	/// Per cell, the function and the read it is of.
	let cellFunctions: [Int32]
	let cellReads: [ReadID]
	/// Per cell, its key within its function: the label (or the channel of a read of no label) and the form.
	let cellKeys: [TypeFactsCallerReadKey]
	/// Per form ID, the forms it stands for, unwrapped and sorted; a read of a channel that carries no form has form -1.
	let forms: [[Property]]
	/// The declarations a loop re-entry of which enters a place only the run decides (`TypeFactsWorld.loopMembersSharedApart`).
	let membersSharedApart: Set<DeclarationID>
	/// Per closed-on declaration, its cell for each key, which the closers' cells feed and every variant's cells depend on.
	let closedOnCells: [DeclarationID: [TypeFactsCallerReadKey: Int32]]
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

	/// The forms of `cell`'s read, unwrapped: the type of the value each call passes it.
	func forms(ofCell cell: Int) -> [Property] {
		let form = cellKeys[cell].form
		return form < 0 ? [] : forms[Int(form)]
	}

	/// What `variant`'s call at `edgeIndex` passes its callee's read at `position`, once the table is solved: the answer its
	/// source gives, and for a source the caller passes through, the caller's parameter where the caller's function takes
	/// one and else the caller's own one answer.
	func answer(ofCall edgeIndex: Int, of variant: VariantID, at position: Int, in world: some TypeFactsWorld) -> TypeFactsCallerAnswer {
		let source = world.sources(ofCall: edgeIndex, of: variant)
		let callees = world.calls(of: variant)
		let callee = callees[callees.startIndex + edgeIndex]
		let reads = world.reads(of: world.declaration(of: callee))
		return answer(
			passing: source[source.startIndex + position],
			ofLabel: world.read(reads[reads.startIndex + position]).label,
			keyed: cell(of: callee, at: position).map { cellKeys[$0] },
			from: variant,
			isPinned: world.sourceIsPinned(ofCall: edgeIndex, of: variant, at: position),
			callerIsRoot: variant == world.rootVariant(0),
		)
	}

	/// What `variant`'s loop re-entry at `index` (`TypeFactsWorld.madeAgainCalls(of:)`) passes its callee's read at
	/// `position`: the place it enters where the callee is a member its parents' loops make again apart, and else what its
	/// source gives, as a call's does.
	func answer(ofMadeAgainCall index: Int, of variant: VariantID, at position: Int, in world: some TypeFactsWorld) -> TypeFactsCallerAnswer {
		let callees = world.madeAgainCalls(of: variant)
		guard !membersSharedApart.contains(world.declaration(of: callees[callees.startIndex + index])) else {
			return TypeFactsCallerAnswer(kind: .enteredPlace, declaration: -1, callersPosition: -1)
		}
		let source = world.sources(ofMadeAgainCall: index, of: variant)
		let callee = callees[callees.startIndex + index]
		let reads = world.reads(of: world.declaration(of: callee))
		return answer(passing: source[source.startIndex + position], ofLabel: world.read(reads[reads.startIndex + position]).label, keyed: cell(of: callee, at: position).map { cellKeys[$0] }, from: variant, isPinned: false, callerIsRoot: variant == world.rootVariant(0))
	}

	/// What a call by `closer` that closes a lazy cycle (`TypeFactsCycleFunctionParameters.closingEdges`) passes the read of
	/// the closed-on function its read at `position` is keyed alike to: the closer's parameter where its function takes
	/// one, and else its own one answer.
	func answer(ofClosingCallBy closer: VariantID, at position: Int) -> TypeFactsCallerAnswer {
		let callerTakesParameter = cell(of: closer, at: position).map { takesParameter($0) } ?? false
		return TypeFactsCallerAnswer(kind: callerTakesParameter ? .callersParameter : [], declaration: -1, callersPosition: Int32(position))
	}

	/// The answer a call by `caller` passes from `source` to the callee's read of `label`, keyed `readKey`, `nil` for a read
	/// with no cell, the one function every kind of call answers through. A source the caller passes through from a read
	/// its own function answers (`localDeclarationOfRead`) is that declaration.
	private func answer(passing source: AnswerSource, ofLabel label: Int32, keyed readKey: TypeFactsCallerReadKey?, from caller: VariantID, isPinned: Bool, callerIsRoot: Bool) -> TypeFactsCallerAnswer {
		switch source.kind {
		case .none:
			return TypeFactsCallerAnswer(kind: callerIsRoot && rootTakesMockValues && !isPinned && labelsMockTakes.contains(label) ? .mockRootValue : .nilValue, declaration: -1, callersPosition: -1)
		case .bound:
			return TypeFactsCallerAnswer(kind: .declaration, declaration: Self.declaration(binding: readKey, as: source.payload, rootChildren: rootChildByReadKey), callersPosition: -1)
		case .passedThrough:
			guard !isPinned else { return TypeFactsCallerAnswer(kind: .nilValue, declaration: -1, callersPosition: -1) }
			guard let callerCell = cell(of: caller, at: Int(source.payload)) else {
				return TypeFactsCallerAnswer(kind: .declaration, declaration: localDeclarationOfRead[Int(readOffsets[Int(caller)]) + Int(source.payload)], callersPosition: -1)
			}
			return TypeFactsCallerAnswer(kind: takesParameter(callerCell) ? .callersParameter : [], declaration: -1, callersPosition: source.payload)
		}
	}

	/// Whether the root's body takes values `mock()` is passed.
	let rootTakesMockValues: Bool
	/// The labels the root reads from above, which `mock()` takes: a call from the root's body that no declaration
	/// answers passes the mock root's value of such a label, and `nil` for any other.
	let labelsMockTakes: Set<Int32>
	/// The child the root (declaration 0) builds as each read's label in a form the read takes, by the read's key: a mock
	/// root binds every label its tree reads at its own edges, naming itself, where the value of a label it builds is that
	/// child's.
	let rootChildByReadKey: [TypeFactsCallerReadKey: DeclarationID]

	/// The declaration whose value a binding by `declaration` of the read keyed `readKey` is: the root's child built as
	/// the read's label in its form where the root binds it, and else `declaration`.
	static func declaration(binding readKey: TypeFactsCallerReadKey?, as declaration: DeclarationID, rootChildren: [TypeFactsCallerReadKey: DeclarationID]) -> DeclarationID {
		guard declaration == 0, let readKey else { return declaration }
		return rootChildren[readKey] ?? declaration
	}

	static func takesParameter(kinds: TypeFactsCallerAnswerKinds, declaration: Int32) -> Bool {
		let values = kinds.intersection(.values)
		return kinds.contains(.enteredPlace) || declaration == -2 || values.rawValue.nonzeroBitCount > 1
	}
}

/// What a read is keyed by within its function's cells (`TypeFactsCallerTable`): its label, or `-1 - channel` for a read
/// of no label, and its form, -1 for a channel that carries none.
struct TypeFactsCallerReadKey: Hashable, Sendable {
	let label: Int32
	let form: Int32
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
		// Each form once, by its unwrapped forms in sorted order.
		var forms = [[Property]]()
		var formIDs = [[Property]: Int32]()
		/// Per declaration met, the form of each label its subtree receives: what its required receives take, and what its
		/// receives only if available take.
		var formsByDeclaration = [DeclarationID: [Int32: (required: Int32, onlyIfAvailable: Int32)]]()
		func formID(of properties: Set<Property>) -> Int32 {
			let sorted = properties.sorted()
			if let id = formIDs[sorted] {
				return id
			}
			let id = Int32(forms.count)
			formIDs[sorted] = id
			forms.append(sorted)
			return id
		}
		func labelForms(of declaration: DeclarationID) -> [Int32: (required: Int32, onlyIfAvailable: Int32)] {
			if let labelForms = formsByDeclaration[declaration] {
				return labelForms
			}
			var required = [Int32: Set<Property>]()
			var onlyIfAvailable = [Int32: Set<Property>]()
			var requiredColumns = Set<Int32>()
			for column in receives.required.columns(inRow: Int(declaration)) {
				work += 1
				requiredColumns.insert(Int32(column))
				required[Int32(propertyFacts.labels[Int(column)]), default: []].insert(propertyTable[Int(column)].asUnwrappedProperty)
			}
			for column in receives.received.columns(inRow: Int(declaration)) where !requiredColumns.contains(Int32(column)) {
				work += 1
				onlyIfAvailable[Int32(propertyFacts.labels[Int(column)]), default: []].insert(propertyTable[Int(column)].asUnwrappedProperty)
			}
			var labelForms = [Int32: (required: Int32, onlyIfAvailable: Int32)]()
			for label in Set(required.keys).union(onlyIfAvailable.keys).sorted() {
				labelForms[label] = (required[label].map(formID(of:)) ?? -1, onlyIfAvailable[label].map(formID(of:)) ?? -1)
			}
			formsByDeclaration[declaration] = labelForms
			return labelForms
		}
		/// What a read of `declaration` is keyed by in the table: its label, or its channel for a read of no label, and its
		/// form; `nil` for a read that carries no value, or the declaration's read of its own value.
		func readKey(_ readID: ReadID, of declaration: DeclarationID) -> TypeFactsCallerReadKey? {
			let read = read(readID)
			guard read.channel.carriesValue, read.channel != .value || labelTexts[Int(read.label)] != ownLabels[Int(declaration)] else { return nil }
			guard read.label >= 0 else { return TypeFactsCallerReadKey(label: -1 - Int32(read.channel.rawValue), form: -1) }
			let form: Int32 = switch read.channel {
			case .value:
				labelForms(of: declaration)[read.label]?.required ?? -1
			case .optional, .optionalValue:
				labelForms(of: declaration)[read.label]?.onlyIfAvailable ?? -1
			case .alias, .madeAgain, .mock, .carrier, .fill, .family, .override, .inlinePlaceBuilder:
				-1
			}
			return TypeFactsCallerReadKey(label: read.label, form: form)
		}

		// One cell per (function, label, form), in the order of the variants and their reads.
		struct CellKey: Hashable {
			let function: Int32
			let read: TypeFactsCallerReadKey
		}
		var cellByKey = [CellKey: Int32]()
		var cellOfRead = [Int32]()
		var localDeclarationOfRead = [Int32]()
		var readOffsets: [Int32] = [0]
		var cellFunctions = [Int32]()
		var cellReads = [ReadID]()
		var cellKeys = [TypeFactsCallerReadKey]()
		for index in 0..<variantCount {
			let variant = VariantID(index)
			let function = functions.functionOfVariant[index]
			let declaration = declaration(of: variant)
			let madeAgainMembers = madeAgain(of: variant)
			let madeAgainLabels = madeAgainLabels(of: variant)
			for readID in reads(of: declaration) {
				work += 1
				let label = read(readID).label
				work += madeAgainLabels.count
				// A read of a label the variant rebinds a member it makes again as is answered by that member in its own body.
				if let index = madeAgainLabels.firstIndex(of: label), read(readID).channel.carriesValue {
					cellOfRead.append(-1)
					localDeclarationOfRead.append(madeAgainMembers[madeAgainMembers.startIndex + (index - madeAgainLabels.startIndex)])
					continue
				}
				guard let readKey = readKey(readID, of: declaration) else {
					cellOfRead.append(-1)
					// The variant's read of its own value is its own binding; every other read without a key carries no value.
					localDeclarationOfRead.append(read(readID).channel.carriesValue ? declaration : -1)
					continue
				}
				localDeclarationOfRead.append(-1)
				let key = CellKey(function: function, read: readKey)
				if let cell = cellByKey[key] {
					cellOfRead.append(cell)
				} else {
					let cell = Int32(cellFunctions.count)
					cellByKey[key] = cell
					cellFunctions.append(function)
					cellReads.append(readID)
					cellKeys.append(readKey)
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
			// A call that passes a cell its own answer, as a function calling itself does, changes nothing.
			guard dependent != cell else { return }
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
		// The children the root builds as each label, in the order of its edges, whose value a binding of the label by the
		// root is.
		var rootChildrenByLabelText = [String: [(declaration: DeclarationID, property: Property)]]()
		for child in hasRoot ? edges(from: 0) : [] {
			work += 1
			if let property = graph.nodes[Int(child)].property {
				rootChildrenByLabelText[property.label, default: []].append((child, property))
			}
		}
		// By the read's key, filled as the root's bindings are met, so the answers read it without the label's text: the one
		// child built as the label, or the one of the children built as it, which a mock root names apart by type, that
		// provides a form the read takes (`CycleParameter.forms(providedBy:)`). Where no one child does, the answer stays
		// the root's binding.
		var rootChildByReadKey = [TypeFactsCallerReadKey: DeclarationID]()
		var readKeysMatched = Set<TypeFactsCallerReadKey>()
		func matchRootChild(of readKey: TypeFactsCallerReadKey) {
			guard readKeysMatched.insert(readKey).inserted, let children = rootChildrenByLabelText[labelTexts[Int(readKey.label)]] else { return }
			// A read of a channel that carries no form (an alias's) takes the child built as its label where only one is.
			let readForms = readKey.form < 0 ? [] : forms[Int(readKey.form)]
			let providing = readForms.isEmpty ? children : children.filter { child in
				work += 1
				let provided = CycleParameter.forms(providedBy: child.property)
				return readForms.contains(where: provided.contains)
			}
			if providing.count == 1 {
				rootChildByReadKey[readKey] = providing[0].declaration
			}
		}
		let root = hasRoot ? Int(rootVariant(0)) : -1
		var labelsMockTakes = Set<Int32>()
		for readID in root >= 0 ? reads(of: declaration(of: VariantID(root))) : [] where read(readID).label >= 0 {
			work += 1
			labelsMockTakes.insert(read(readID).label)
		}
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
					let calleeReads = reads(of: declaration(of: VariantID(callee)))
					let label = read(calleeReads[calleeReads.startIndex + position]).label
					offer(caller == root && rootTakesMockValues && !isPinned(position) && labelsMockTakes.contains(label) ? .mockRootValue : .nilValue, declaration: -1, to: calleeCell)
				case .bound:
					let readKey = cellKeys[Int(calleeCell)]
					if source.payload == 0, readKey.label >= 0 {
						matchRootChild(of: readKey)
					}
					offer(.declaration, declaration: TypeFactsCallerTable.declaration(binding: readKey, as: source.payload, rootChildren: rootChildByReadKey), to: calleeCell)
				case .passedThrough:
					let callerCell = cell(of: caller, at: Int(source.payload))
					if isPinned(position) {
						// A pinned pass-through hands `nil` whatever the caller holds (`TypeFactsOutcomes.callAnswer(of:callerIsRoot:pin:)`).
						offer(.nilValue, declaration: -1, to: calleeCell)
					} else if callerCell >= 0 {
						work += 1
						depend(calleeCell, on: callerCell)
					} else {
						// A read the caller's own function answers (`TypeFactsCallerTable.localDeclarationOfRead`).
						offer(.declaration, declaration: localDeclarationOfRead[Int(readOffsets[caller]) + Int(source.payload)], to: calleeCell)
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
		// The cells of each declaration closed on, by read key, made and fed to its variants when first met.
		var closedOnCellsByDeclaration = [DeclarationID: [TypeFactsCallerReadKey: Int32]]()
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
			for closingEdge in closingEdges {
				let closedOnCells: [TypeFactsCallerReadKey: Int32]
				if let existing = closedOnCellsByDeclaration[closingEdge.function] {
					closedOnCells = existing
				} else {
					var made = [TypeFactsCallerReadKey: Int32]()
					let closedOnReads = reads(of: closingEdge.function)
					for readID in closedOnReads {
						work += 1
						if let readKey = readKey(readID, of: closingEdge.function), made[readKey] == nil {
							made[readKey] = addCell()
						}
					}
					for variant in variantsByDeclaration[closingEdge.function, default: []] {
						for (position, readID) in closedOnReads.enumerated() {
							let variantCell = cell(of: Int(variant), at: position)
							guard variantCell >= 0, let readKey = readKey(readID, of: closingEdge.function), let closedOnCell = made[readKey] else { continue }
							work += 1
							depend(variantCell, on: closedOnCell)
						}
					}
					closedOnCellsByDeclaration[closingEdge.function] = made
					closedOnCells = made
				}
				for variant in variantsByDeclaration[closingEdge.closer, default: []] {
					for (position, readID) in reads(of: closingEdge.closer).enumerated() {
						guard let readKey = readKey(readID, of: closingEdge.closer), let closedOnCell = closedOnCells[readKey] else { continue }
						work += 1
						// A read the closer's own function answers is answered in the closed-on function's body too, which is
						// the same function built again: the closing call passes it nothing.
						let variantCell = cell(of: Int(variant), at: position)
						if variantCell >= 0 {
							depend(closedOnCell, on: variantCell)
						}
					}
				}
			}
		}

		while let cell = changed.popLast() {
			isQueued[Int(cell)] = false
			// A cell hands its dependents the values it holds, which its parameter carries where it takes one: a caller's
			// parameter adds no value of its own, so a loop of calls that hand one declaration around takes no parameter.
			let offered = kinds[Int(cell)]
			let declaration = declarations[Int(cell)]
			var dependent = firstDependent[Int(cell)]
			while dependent >= 0 {
				offer(offered, declaration: declaration, to: dependentCells[Int(dependent)])
				dependent = nextDependent[Int(dependent)]
			}
		}

		return TypeFactsCallerTable(
			cellOfRead: cellOfRead,
			localDeclarationOfRead: localDeclarationOfRead,
			readOffsets: readOffsets,
			cellFunctions: cellFunctions,
			cellReads: cellReads,
			cellKeys: cellKeys,
			forms: forms,
			membersSharedApart: membersSharedApart,
			closedOnCells: closedOnCellsByDeclaration,
			kinds: Array(kinds.prefix(variantCellCount)),
			declarations: Array(declarations.prefix(variantCellCount)),
			functions: functions,
			work: work,
			rootTakesMockValues: rootTakesMockValues,
			labelsMockTakes: labelsMockTakes,
			rootChildByReadKey: rootChildByReadKey,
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
	/// (and `@Sendable` for its `@Sendable` form), the read and its form, the kinds of answer its calls pass, the declaration they pass, and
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
		/// A cell's read as the table keys it, with its form where it has one.
		func name(ofCell cell: Int) -> String {
			let forms = table.forms(ofCell: cell).map(\.typeDescription.asSource)
			return forms.isEmpty ? name(ofRead: table.cellReads[cell]) : "\(name(ofRead: table.cellReads[cell])) \(forms.joined(separator: " | "))"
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
		// What each call passes a read whose function takes it as a parameter, each answer once per cell, in call order: the
		// calls of each caller's body, then its loop re-entries, then the calls that close a lazy cycle.
		var callAnswersByCell = [Int: [String]]()
		func add(_ answer: TypeFactsCallerAnswer, by caller: VariantID, as call: String, to cell: Int) {
			let callerType = graph.graph.nodes[Int(graph.declaration(of: caller))].scope.instantiable.concreteInstantiable.asSource
			let description = answer.kind.isEmpty
				? "caller’s own \(name(ofCell: Int(table.cell(of: caller, at: Int(answer.callersPosition)) ?? cell)))"
				: names(of: answer.kind, declaration: answer.declaration)
			let line = "  \(call) \(callerType): \(description)"
			if !callAnswersByCell[cell, default: []].contains(line) {
				callAnswersByCell[cell, default: []].append(line)
			}
		}
		for index in 0..<graph.variantCount {
			let caller = VariantID(index)
			for (edgeIndex, callee) in graph.calls(of: caller).enumerated() {
				for position in 0..<graph.reads(of: graph.declaration(of: callee)).count {
					guard let cell = table.cell(of: callee, at: position), table.takesParameter(cell) else { continue }
					add(table.answer(ofCall: edgeIndex, of: caller, at: position, in: graph), by: caller, as: "from", to: cell)
				}
			}
			for (index, callee) in graph.madeAgainCalls(of: caller).enumerated() {
				for position in 0..<graph.reads(of: graph.declaration(of: callee)).count {
					guard let cell = table.cell(of: callee, at: position), table.takesParameter(cell) else { continue }
					add(table.answer(ofMadeAgainCall: index, of: caller, at: position, in: graph), by: caller, as: "re-entering from", to: cell)
				}
			}
		}
		for closingEdge in closingEdges {
			guard let closedOnCells = table.closedOnCells[closingEdge.function] else { continue }
			for index in 0..<graph.variantCount where graph.declaration(of: VariantID(index)) == closingEdge.closer {
				let closer = VariantID(index)
				for position in 0..<graph.reads(of: closingEdge.closer).count {
					guard let closerCell = table.cell(of: closer, at: position), closedOnCells[table.cellKeys[closerCell]] != nil else { continue }
					// Each variant of the closed-on declaration reads the closed-on cell's answers.
					for calleeIndex in 0..<graph.variantCount where graph.declaration(of: VariantID(calleeIndex)) == closingEdge.function {
						for calleePosition in 0..<graph.reads(of: closingEdge.function).count {
							guard let cell = table.cell(of: VariantID(calleeIndex), at: calleePosition), table.cellKeys[cell] == table.cellKeys[closerCell], table.takesParameter(cell) else { continue }
							add(table.answer(ofClosingCallBy: closer, at: position), by: closer, as: "closing from", to: cell)
						}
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
			lines.append((function, cell, (["\(type)\(family) \(name(ofCell: cell)): [\(kinds.joined(separator: ", "))] \(parameter)"] + callAnswersByCell[cell, default: []]).joined(separator: "\n")))
		}
		return (lines.sorted { ($0.function, $0.cell) < ($1.function, $1.cell) }.map(\.line), table.work)
	}
}
