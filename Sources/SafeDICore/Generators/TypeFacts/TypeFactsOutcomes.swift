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

/// What each variant of a world uses for each of its reads from above: `nil`, a statement of the root's body that its
/// function captures, that statement read into a local before a `@Sendable` function that could not capture it, or a
/// parameter. It is the type key's `computeOutcomes` taken over the call edges between
/// variants instead of over the places of a tree, so that it costs one join per source of a call edge, however many
/// paths reach a variant.
///
/// Each cell, one per (variant, read), climbs a lattice once: unknown, then `nil` or one statement, then a parameter. A
/// call edge offers each read of its callee a candidate: `nil`; the statement the caller binds at the edge, which a
/// function can capture only when the caller's body is the root's; or the caller's own outcome for the read, passed
/// through. Two candidates that differ give a parameter, so two parents that each bind `id` share a variant whose
/// function takes `id`, and `nil` against a value is an `Optional` parameter (rule 1). The root's own reads are offered
/// by a call of the root from itself, so a seam's parameter is a statement of the root's body. The result does not
/// depend on the order the worklist visits cells, since a join is commutative.
///
/// Everything here is a 32-bit ID or a flag in a flat array: no file of the fold names a model of the source.
struct TypeFactsOutcomes: Sendable {
	init(_ input: Input) {
		let variantCount = input.readOffsets.count - 1
		let readOffsets = input.readOffsets
		let callOffsets = input.callOffsets
		let sourceOffsets = input.sourceOffsets
		let callees = input.callees

		// Which variants’ bodies are the root’s: the root’s, and the body of a variant every call of which builds it in the
		// body of a caller whose body is the root’s. A graph with no root, the mock worlds’ shared graph, has none: its
		// bodies are called from outside it.
		var bodyIsRoot = [Bool](repeating: !input.rootVariants.isEmpty, count: variantCount)
		var isRootVariant = [Bool](repeating: false, count: variantCount)
		for root in input.rootVariants {
			isRootVariant[Int(root)] = true
		}
		var outsideRoot = [Int32]()
		for call in callees.indices where !input.buildsInCallersBody[call] && !isRootVariant[Int(callees[call])] && bodyIsRoot[Int(callees[call])] {
			bodyIsRoot[Int(callees[call])] = false
			outsideRoot.append(callees[call])
		}
		while let caller = outsideRoot.popLast() {
			for callee in callees[Int(callOffsets[Int(caller)])..<Int(callOffsets[Int(caller) + 1])]
				where !isRootVariant[Int(callee)] && bodyIsRoot[Int(callee)]
			{
				bodyIsRoot[Int(callee)] = false
				outsideRoot.append(callee)
			}
		}

		/// Each call with its caller, callee, edge and the run of its sources: first each root’s call of itself with its
		/// own sources, which are never still being built, at no edge.
		let rootSourcesAreBeingBuilt = [Bool](repeating: false, count: input.rootSources.count)
		/// Each call with its caller, callee, edge, the run of its sources and where that run begins among every call's
		/// sources, -1 for the root's call of itself, whose sources no pin reaches.
		func forEachCall(_ body: (_ caller: Int, _ callee: Int, _ edge: Int32, _ sources: ArraySlice<AnswerSource>, _ isBeingBuilt: ArraySlice<Bool>, _ firstSource: Int) -> Void) {
			var firstSource = 0
			for root in input.rootVariants.map(Int.init) {
				let run = firstSource..<firstSource + Int(readOffsets[root + 1] - readOffsets[root])
				body(root, root, -1, input.rootSources[run], rootSourcesAreBeingBuilt[run], -1)
				firstSource = run.upperBound
			}
			for caller in 0..<variantCount {
				for call in Int(callOffsets[caller])..<Int(callOffsets[caller + 1]) {
					let run = Int(sourceOffsets[call])..<Int(sourceOffsets[call + 1])
					body(caller, Int(callees[call]), input.callEdges[call], input.sources[run], input.sourceIsBeingBuilt[run], run.lowerBound)
				}
			}
		}
		/// The pin of the source at `index` among every call's sources (`Input.sourcePins`); a call's caller asks it only of
		/// a call's own sources, never of the root's call of itself, which no pin reaches.
		func pin(_ index: Int) -> Input.SourcePin {
			input.sourcePins.isEmpty ? .unpinnable : input.sourcePins[index]
		}

		var cells = Cells(rules: input.cellRules, readOffsets: readOffsets, families: input.families)

		// The callee cells that each caller cell feeds through a source that passes it through, as runs per caller cell.
		var dependentOffsets = [Int32](repeating: 0, count: cells.count + 1)
		forEachCall { caller, _, _, sources, _, _ in
			for source in sources where source.kind == .passedThrough {
				dependentOffsets[Int(readOffsets[caller] + source.payload) + 1] += 1
			}
		}
		for cell in 0..<cells.count {
			dependentOffsets[cell + 1] += dependentOffsets[cell]
		}
		var dependents = [Int32](repeating: 0, count: Int(dependentOffsets[cells.count]))
		var dependentEdges = dependents
		var dependentIsPinned = [Bool](repeating: false, count: dependents.count)
		var nextDependent = dependentOffsets
		forEachCall { caller, callee, edge, sources, isBeingBuilt, firstSource in
			for (read, (source, isBeingBuilt)) in zip(sources, isBeingBuilt).enumerated() {
				let cell = Int(readOffsets[callee]) + read
				switch source.kind {
				case .none:
					cells.join(.none, into: cell, through: edge)
				case .bound:
					cells.join(bodyIsRoot[caller] && !isBeingBuilt ? .statement(source.payload) : .parameter, into: cell, through: edge)
				case .passedThrough:
					let callerCell = Int(readOffsets[caller] + source.payload)
					dependents[Int(nextDependent[callerCell])] = Int32(cell)
					dependentEdges[Int(nextDependent[callerCell])] = edge
					dependentIsPinned[Int(nextDependent[callerCell])] = firstSource >= 0 && pin(firstSource + read) == .pinned
					nextDependent[callerCell] += 1
				}
			}
		}

		while let cell = cells.nextChanged() {
			let outcome = cells.outcomes[cell]
			for index in Int(dependentOffsets[cell])..<Int(dependentOffsets[cell + 1]) {
				cells.join(outcome, into: Int(dependents[index]), through: dependentEdges[index])
			}
		}

		// What each call hands each read only if available of a mock root's world, a fold of its own beside the outcomes
		// (`TypeFactsCallAnswer`): the mock root offers such a read its own value, which no source binds (the mock's override,
		// which the outcomes answer none), at each call from the root but a pinned one, which offers `nil`; any other
		// call that finds no declaration offers `nil`, a later child hiding the label included; a bound source offers its
		// declaration; a source passed through hands on its caller's set, the mock root's value made `nil` where the source is
		// pinned. The root's own reads hold what its body binds: the mock root's value, or its declaration. A cell whose set
		// holds more than one answer takes one optional parameter, which each call passes as its own answer spells it. No
		// pinned source is handed a caller's set that holds both the mock root's value and a declaration: the caller's type
		// requires the label in a form the callee's read cannot read, so a declaration above it in a form the read can read
		// hides that required receive, which the hidden-chain error rejects.
		var callAnswers = [TypeFactsCallAnswers](repeating: [], count: input.cellReadsOnlyIfAvailable.isEmpty ? 0 : cells.count)
		if !callAnswers.isEmpty {
			var changed = [Int32]()
			var isQueued = [Bool](repeating: false, count: cells.count)
			func offer(_ offered: TypeFactsCallAnswers, to cell: Int) {
				guard !callAnswers[cell].isSuperset(of: offered) else { return }
				callAnswers[cell].formUnion(offered)
				if !isQueued[cell] {
					isQueued[cell] = true
					changed.append(Int32(cell))
				}
			}
			for root in input.rootVariants.map(Int.init) {
				for cell in Int(readOffsets[root])..<Int(readOffsets[root + 1]) where input.cellReadsOnlyIfAvailable[cell] {
					offer(input.rootTakesMockValues ? .mockRootValue : .nilValue, to: cell)
				}
			}
			forEachCall { caller, callee, _, sources, _, firstSource in
				let calleeIsFill = !input.variantIsFill.isEmpty && input.variantIsFill[callee]
				for (read, source) in sources.enumerated() {
					let cell = Int(readOffsets[callee]) + read
					guard input.cellReadsOnlyIfAvailable[cell] else { continue }
					// A field of the fill in another form than the read's answers it `nil` at every route, which holds that field.
					if calleeIsFill, source.kind != .none || source.answer == -1 {
						offer(.fillSite, to: cell)
					}
					let callerIsRoot = input.rootTakesMockValues && isRootVariant[caller]
					switch Self.callAnswer(of: source, callerIsRoot: callerIsRoot, pin: firstSource >= 0 ? pin(firstSource + read) : .unpinnable) {
					case .nilValue:
						offer(.nilValue, to: cell)
					case .mockRootValue:
						offer(.mockRootValue, to: cell)
					case .declaration:
						offer(.declaration, to: cell)
					case .callersOwn:
						break
					}
				}
			}
			while let cell = changed.popLast().map(Int.init) {
				isQueued[cell] = false
				for index in Int(dependentOffsets[cell])..<Int(dependentOffsets[cell + 1]) {
					offer(dependentIsPinned[index] ? callAnswers[cell].pinned : callAnswers[cell], to: Int(dependents[index]))
				}
			}
		}

		self.readOffsets = readOffsets
		forms = cells.outcomes.map(\.form)
		declarations = cells.outcomes.map(\.declaration)
		boundBefore = cells.outcomes.map(\.boundBefore)
		self.callAnswers = callAnswers
		cellReadsOnlyIfAvailable = input.cellReadsOnlyIfAvailable
		hasRoot = !input.rootVariants.isEmpty
		rootTakesMockValues = input.rootTakesMockValues
		let keepsSourcePins = input.sourcePins.contains { $0 != .unpinnable }
		sourcePins = keepsSourcePins ? input.sourcePins : []
		pinnedCallOffsets = keepsSourcePins ? callOffsets : []
		pinnedSourceOffsets = keepsSourcePins ? sourceOffsets : []
		joins = cells.joins
	}

	/// The columns of a world’s variants that the fold reads.
	struct Input: Sendable {
		/// The columns of `variants`. `cellRule` gives the rule of each read of a variant, given the variant and the read’s
		/// position in its reads; `isBeingBuilt` whether an answer a call binds is still being built where its callee
		/// reads it; and `buildsInCallersBody` whether a variant’s call at an edge, given by its index among the variant’s
		/// calls, builds the callee in line in the caller’s own body, with no function of its own and none opened around it,
		/// which must be false wherever the layout gives the callee a function; and `edgeOffset` the offset of a
		/// declaration’s first edge among every declaration’s (`OrderedGraph.edgeOffset(of:)`).
		init(
			variants: TypeFactsVariants,
			cellRule: (_ variant: Int, _ position: Int) -> CellRule,
			isBeingBuilt: (_ answer: Int32) -> Bool,
			buildsInCallersBody: (_ variant: Int, _ edgeIndex: Int) -> Bool,
			edgeOffset: (_ declaration: Int) -> Int,
			hasRoot: Bool = true,
			rootTakesMockValues: Bool = true,
			sourcePin: ((_ variant: Int, _ edgeIndex: Int, _ position: Int) -> SourcePin)? = nil,
			readsOnlyIfAvailable: ((_ variant: Int, _ position: Int) -> Bool)? = nil,
			isFill: ((_ variant: Int) -> Bool)? = nil,
		) {
			rootVariants = hasRoot ? variants.seedVariants : []
			self.rootTakesMockValues = rootTakesMockValues
			cellReadsOnlyIfAvailable = []
			variantIsFill = []
			readOffsets = [0]
			cellRules = []
			families = []
			callOffsets = [0]
			callees = []
			callEdges = []
			self.buildsInCallersBody = []
			sourceOffsets = [0]
			sources = []
			sourceIsBeingBuilt = []
			sourcePins = []
			for variant in 0..<variants.count {
				for position in 0..<variants.keys(of: variant).count {
					cellRules.append(cellRule(variant, position))
					if let readsOnlyIfAvailable {
						cellReadsOnlyIfAvailable.append(readsOnlyIfAvailable(variant, position))
					}
				}
				readOffsets.append(Int32(cellRules.count))
				families.append(variants.family(of: variant))
				if let isFill {
					variantIsFill.append(isFill(variant))
				}
				let firstEdge = edgeOffset(Int(variants.node(of: variant)))
				for (edgeIndex, callee) in variants.callees(of: variant).enumerated() {
					callees.append(callee)
					callEdges.append(Int32(firstEdge + edgeIndex))
					self.buildsInCallersBody.append(buildsInCallersBody(variant, edgeIndex))
					for (position, source) in variants.sources(ofCall: variants.callOffset(of: variant) + edgeIndex).enumerated() {
						sources.append(source)
						sourceIsBeingBuilt.append(source.kind == .bound && isBeingBuilt(source.answer))
						if let sourcePin {
							sourcePins.append(sourcePin(variant, edgeIndex, position))
						}
					}
					sourceOffsets.append(Int32(sources.count))
				}
				callOffsets.append(Int32(callees.count))
			}
			rootSources = variants.rootSources
		}

		init(
			readOffsets: [Int32],
			cellRules: [CellRule],
			families: [VariantFamily],
			callOffsets: [Int32],
			callees: [Int32],
			callEdges: [Int32],
			buildsInCallersBody: [Bool],
			sourceOffsets: [Int32],
			sources: [AnswerSource],
			sourceIsBeingBuilt: [Bool],
			rootSources: [AnswerSource],
		) {
			rootVariants = [0]
			self.readOffsets = readOffsets
			self.cellRules = cellRules
			self.families = families
			self.callOffsets = callOffsets
			self.callees = callees
			self.callEdges = callEdges
			self.buildsInCallersBody = buildsInCallersBody
			self.sourceOffsets = sourceOffsets
			self.sources = sources
			self.sourceIsBeingBuilt = sourceIsBeingBuilt
			sourcePins = []
			cellReadsOnlyIfAvailable = []
			variantIsFill = []
			self.rootSources = rootSources
		}

		/// How a read’s outcome is decided.
		enum CellRule: UInt8, Sendable {
			/// The read carries a value, which a function captures when every call passes one statement of the root’s body.
			case value
			/// The read carries a value that is not `Sendable`, such as a mock’s configuration: a `@Sendable` function can
			/// neither capture it nor be passed it, so the statement is read into a local before the function.
			case valueOutsideSendableFunctions
			/// The read keys the variant (its channel does not carry a value), so every call answers it alike.
			case keysVariant

			/// The rule of a read of `channel`.
			init(channel: ReadChannel) {
				self = if !channel.carriesValue {
					.keysVariant
				} else if channel == .override {
					.valueOutsideSendableFunctions
				} else {
					.value
				}
			}
		}

		/// Per variant, where its reads begin in `cellRules`, with one more entry for the end.
		var readOffsets: [Int32]
		/// Per (variant, read), how its outcome is decided.
		var cellRules: [CellRule]
		/// Per variant, whether it is built inside a `@Sendable` function.
		var families: [VariantFamily]
		/// Per variant, where its call edges begin in `callees`, with one more entry for the end.
		var callOffsets: [Int32]
		/// Per call edge, the variant it calls.
		var callees: [Int32]
		/// Per call edge, the offset of its edge among every declaration’s edges (`OrderedGraph.edgeOffset(of:)` plus the
		/// edge’s index).
		var callEdges: [Int32]
		/// Per call edge, whether it builds its callee in line in the caller’s own body.
		var buildsInCallersBody: [Bool]
		/// Per call edge, where its sources begin in `sources`, with one more entry for the end. A call edge has one
		/// source per read of its callee, in the callee’s read order.
		var sourceOffsets: [Int32]
		var sources: [AnswerSource]
		/// Per source, whether it binds an answer still being built where the callee reads it, which no function can
		/// capture, so it is passed as an argument (rule 2).
		var sourceIsBeingBuilt: [Bool]
		/// Per source, what the mock root's pins make of it (`TypeFactsMockRootPins`); empty where nothing is pinnable. Only a
		/// mock root's world built from its root has pins.
		var sourcePins: [SourcePin]
		/// Per (variant, read), whether the read is one only if available whose answer each call hands apart
		/// (`TypeFactsCallAnswer`); empty where the world answers no call, as for any world but a mock root's built from its
		/// root.
		var cellReadsOnlyIfAvailable: [Bool]
		/// Per variant, whether it is a seam's fill (`TypeFactsConstruction.fill`), whose site, not its world's call, knows
		/// what each route to it holds; empty for a mock root's world, which asks it of no call, and where the world answers no
		/// call.
		var variantIsFill: [Bool]

		/// What the mock root's pins make of a source.
		enum SourcePin: UInt8, Sendable {
			/// The source's read is not one only if available of a label some required receive of the world can pin.
			case unpinnable
			/// The source's read can be pinned, but no required receive of the caller's type pins it at this call.
			case pinnable
			/// A required receive of the caller's type pins every receive only if available of the read's label beneath the
			/// callee, so the tree passes `nil` where the mock root's value is the nearest declaration.
			case pinned
		}

		/// Per read of each root, the first root's first, what the world binds for it: a seam root’s parameter, or none.
		var rootSources: [AnswerSource]
		/// The roots' variants, in order: none for the mock worlds' shared graph, whose variants start from seeds. Only a
		/// graph of one root takes mock values (`rootTakesMockValues`).
		var rootVariants: [Int32]
		/// Whether the root's body takes values `mock()` is passed: a mock root's, whose call hands a read none of its
		/// declarations answers the mock root's value (`TypeFactsCallAnswers.mockRootValue`). A production root takes none,
		/// so its call hands such a read `nil`.
		var rootTakesMockValues = true
		// No seed's outcomes: a world folded whole is built from its root or, as the shared graph's rows are, from no
		// seed; the seeds of the mock worlds' shared graph join their outcomes round by round (`Rounds.add`).
	}

	/// What a variant’s body uses for the value of one read: its form, the statement of the root’s body it reads where it
	/// reads one, and where that statement is read before a `@Sendable` function.
	struct Outcome: Hashable, Sendable {
		let form: TypeFactsOutcome
		/// The declaration of the statement a `captured` or `readBeforeSendableFunction` outcome reads, or -1 for any
		/// other form.
		let declaration: Int32
		/// For a `readBeforeSendableFunction` outcome, the offset of the edge that opens the outermost `@Sendable`
		/// function around the variant, before which the statement is read into a local; -1 for any other form. Two calls
		/// that open the function at different edges read two locals, which no one function captures.
		let boundBefore: Int32

		static let none = Outcome(form: .none, declaration: -1, boundBefore: -1)
		static let parameter = Outcome(form: .parameter, declaration: -1, boundBefore: -1)
		static let keysVariant = Outcome(form: .keysVariant, declaration: -1, boundBefore: -1)

		/// A statement of the root’s body, captured until a cell’s rule says how its variant reads it.
		static func statement(_ declaration: Int32) -> Outcome {
			Outcome(form: .captured, declaration: declaration, boundBefore: -1)
		}
	}

	/// The form of each read of `variant`’s outcome, in its read order (`TypeFactsWorld.outcomes(of:)`).
	func forms(of variant: Int32) -> ArraySlice<TypeFactsOutcome> {
		forms[Int(readOffsets[Int(variant)])..<Int(readOffsets[Int(variant) + 1])]
	}

	/// The declaration each read of `variant` reads, in its read order: the statement a `captured` or
	/// `readBeforeSendableFunction` outcome reads, -1 for any other.
	func declarations(of variant: Int32) -> ArraySlice<Int32> {
		declarations[Int(readOffsets[Int(variant)])..<Int(readOffsets[Int(variant) + 1])]
	}

	/// The edge each read of `variant` is bound before, in its read order (`TypeFactsWorld.boundBefore(of:)`).
	func boundBefore(of variant: Int32) -> ArraySlice<Int32> {
		boundBefore[Int(readOffsets[Int(variant)])..<Int(readOffsets[Int(variant) + 1])]
	}

	/// What the calls into `variant` hand its read at `position`, over every call (`TypeFactsCallAnswer`): empty for a read
	/// that is not only if available, or of a world that answers no call.
	func callAnswers(of variant: Int32, at position: Int) -> TypeFactsCallAnswers {
		callAnswers.isEmpty ? [] : callAnswers[Int(readOffsets[Int(variant)]) + position].subtracting(.fillSite)
	}

	/// Whether every call of `variant` is known to answer its read only if available at `position` `nil`: not where a fill
	/// hands the read on, whose site holds what each route to the fill holds (`TypeFactsCallAnswers.fillSite`).
	func everyCallAnswersNil(_ variant: Int32, at position: Int) -> Bool {
		!callAnswers.isEmpty && callAnswers[Int(readOffsets[Int(variant)]) + position] == .nilValue
	}

	/// What `variant`'s call at `edgeIndex`, whose source for the callee's read at `position` is `source`, hands that read
	/// (`TypeFactsCallAnswer`); `nilValue` where the read is not only if available, or the world answers no call, as the
	/// outcomes answer none.
	func callAnswer(ofCall edgeIndex: Int, of variant: Int32, calling callee: Int32, at position: Int, source: AnswerSource) -> TypeFactsCallAnswer {
		let cell = Int(readOffsets[Int(callee)]) + position
		guard !cellReadsOnlyIfAvailable.isEmpty, cellReadsOnlyIfAvailable[cell] else {
			return source.kind == .bound ? .declaration(source.payload) : .nilValue
		}
		return Self.callAnswer(of: source, callerIsRoot: hasRoot && rootTakesMockValues && variant == 0, pin: sourcePin(ofCall: edgeIndex, of: variant, at: position))
	}

	/// What a call hands a read only if available from `source`, made by the root's body where `callerIsRoot`, with the mock
	/// root's pin of the source applied: the one rule the fold and `callAnswer(ofCall:of:calling:at:source:)` share.
	private static func callAnswer(of source: AnswerSource, callerIsRoot: Bool, pin: Input.SourcePin) -> TypeFactsCallAnswer {
		switch source.kind {
		case .none:
			callerIsRoot && pin != .pinned ? .mockRootValue : .nilValue
		case .bound:
			.declaration(source.payload)
		case .passedThrough:
			// A pinned pass-through hands `nil` whatever the caller holds: the mock root's value is `nil` beneath the pin, and a
			// caller holding a declaration's value there is the hidden-chain error (above).
			pin == .pinned ? .nilValue : .callersOwn(position: source.payload)
		}
	}

	/// Whether the source of `variant`'s call at `edgeIndex` for the callee's read at `position` is pinned: where the
	/// caller's answer is the mock root's binding, the callee is passed `nil` there.
	func sourceIsPinned(ofCall edgeIndex: Int, of variant: Int32, at position: Int) -> Bool {
		sourcePin(ofCall: edgeIndex, of: variant, at: position) == .pinned
	}

	/// What the mock root's pins make of the source of `variant`'s call at `edgeIndex` for the callee's read at
	/// `position` (`Input.sourcePins`): `unpinnable` where no source of the world can be pinned.
	func sourcePin(ofCall edgeIndex: Int, of variant: Int32, at position: Int) -> Input.SourcePin {
		guard !sourcePins.isEmpty else { return .unpinnable }
		let call = Int(pinnedCallOffsets[Int(variant)]) + edgeIndex
		return sourcePins[Int(pinnedSourceOffsets[call]) + position]
	}

	/// How many joins the fold made: one per constant source and at most two per passed-through source, which the tests
	/// hold to a constant times the sources of the world’s call edges.
	let joins: Int

	private let readOffsets: [Int32]
	private let forms: [TypeFactsOutcome]
	private let declarations: [Int32]
	private let boundBefore: [Int32]
	/// Per cell, what the calls into it hand it (`callAnswers(of:at:)`), and whether its read is one only if available;
	/// both empty for a world that answers no call. One byte each per cell of a mock root's world, held as long as the world.
	private let callAnswers: [TypeFactsCallAnswers]
	private let cellReadsOnlyIfAvailable: [Bool]
	/// Whether variant 0 is the root's (`Input.hasRoot`).
	private let hasRoot: Bool
	/// Whether the root's body takes values `mock()` is passed (`Input.rootTakesMockValues`).
	private let rootTakesMockValues: Bool
	/// Per source, what the mock root's pins make of it (`Input.sourcePins`), with the offsets of each variant's calls and
	/// each call's sources that find it; all empty where no source can be pinned. One byte per source of a mock root's
	/// world, held as long as the world.
	private let sourcePins: [Input.SourcePin]
	private let pinnedCallOffsets: [Int32]
	private let pinnedSourceOffsets: [Int32]

	/// The lattice of every cell and the worklist of the cells that changed.
	private struct Cells {
		init(rules: [Input.CellRule], readOffsets: [Int32], families: [VariantFamily]) {
			var readsBeforeFunction = [Bool](repeating: false, count: rules.count)
			for (variant, family) in families.enumerated() where family == .sendable {
				for cell in Int(readOffsets[variant])..<Int(readOffsets[variant + 1]) where rules[cell] == .valueOutsideSendableFunctions {
					readsBeforeFunction[cell] = true
				}
			}
			self.readsBeforeFunction = readsBeforeFunction
			outcomes = rules.map { $0 == .keysVariant ? .keysVariant : .none }
			self.rules = rules
			isKnown = rules.map { $0 == .keysVariant }
			isQueued = [Bool](repeating: false, count: rules.count)
			logsChanges = false
		}

		/// No cell yet, logging each cell whose outcome changes (`takeChangedCells()`): the fold over rounds of seeds.
		init(loggingChanges _: Void) {
			readsBeforeFunction = []
			outcomes = []
			rules = []
			isKnown = []
			isQueued = []
			logsChanges = true
		}

		/// Adds a cell of `rule`, unknown, whose statements are read before a `@Sendable` function where
		/// `readsBeforeFunction` says so.
		mutating func append(rule: Input.CellRule, readsBeforeFunction: Bool) {
			self.readsBeforeFunction.append(readsBeforeFunction)
			outcomes.append(rule == .keysVariant ? .keysVariant : .none)
			rules.append(rule)
			isKnown.append(rule == .keysVariant)
			isQueued.append(false)
		}

		/// Each cell whose outcome changed since the last call, once or more, which the log then forgets.
		mutating func takeChangedCells() -> [Int32] {
			defer { changedCells = [] }
			return changedCells
		}

		var count: Int {
			rules.count
		}

		private(set) var outcomes: [Outcome]
		private(set) var joins = 0

		/// Joins `offered`, which a call at `edge` hands, into the cell. A statement a `@Sendable` function cannot capture is
		/// read before it, as the cell’s rule says: before `edge`, which opens the function, unless a caller already reads it
		/// before an edge further out.
		mutating func join(_ offered: Outcome, into cell: Int, through edge: Int32) {
			joins += 1
			let candidate: Outcome = switch offered.form {
			case .captured:
				readsBeforeFunction[cell] ? Outcome(form: .readBeforeSendableFunction, declaration: offered.declaration, boundBefore: edge) : offered
			case .readBeforeSendableFunction:
				readsBeforeFunction[cell] ? offered : .statement(offered.declaration)
			case .none, .parameter, .keysVariant:
				offered
			}
			let joined: Outcome = if !isKnown[cell] || outcomes[cell] == candidate {
				candidate
			} else {
				.parameter
			}
			guard rules[cell] != .keysVariant, !isKnown[cell] || joined != outcomes[cell] else { return }
			outcomes[cell] = joined
			isKnown[cell] = true
			if logsChanges {
				changedCells.append(Int32(cell))
			}
			if !isQueued[cell] {
				isQueued[cell] = true
				changed.append(Int32(cell))
			}
		}

		mutating func nextChanged() -> Int? {
			guard let cell = changed.popLast() else { return nil }
			isQueued[Int(cell)] = false
			return Int(cell)
		}

		private var rules: [Input.CellRule]
		private var readsBeforeFunction: [Bool]
		private var isKnown: [Bool]
		private var isQueued: [Bool]
		private var changed = [Int32]()
		private let logsChanges: Bool
		private var changedCells = [Int32]()
	}

	private init(readOffsets: [Int32], forms: [TypeFactsOutcome], declarations: [Int32], boundBefore: [Int32], joins: Int) {
		self.readOffsets = readOffsets
		self.forms = forms
		self.declarations = declarations
		self.boundBefore = boundBefore
		callAnswers = []
		cellReadsOnlyIfAvailable = []
		hasRoot = true
		rootTakesMockValues = true
		sourcePins = []
		pinnedCallOffsets = []
		pinnedSourceOffsets = []
		self.joins = joins
	}

	/// The fold of a graph with no root, the mock worlds' shared graph, over rounds of seeds: each round folds only the
	/// variants no round before reached and the outcomes the round's seeds offer, and joins what changes into the cells
	/// it feeds, old ones included. A join is commutative and each cell climbs its lattice at most twice, so the cells after
	/// every round equal one fold over every round's variants and seeds, and the rounds together cost what that one fold
	/// costs: linear in the variants, their calls' sources and the seeds' reads, however the seeds are split into rounds.
	///
	/// It holds every cell, each passed-through source's dependent and each read's outcome columns for as long as its
	/// owner keeps it: the shared graph's rounds, which drop it with their other state once the last round is added.
	struct Rounds: Sendable {
		init() {}

		/// Folds the variants from `variants.count` before this round on, with `cellRule` and `edgeOffset` as `Input`
		/// takes them, then `seedOutcomes`, the outcomes this round's
		/// seeds offer the variants they are, and joins each change into the cells it feeds.
		/// - Returns: How many variants this round folded. Its other work is a constant per source of their calls and per
		/// read of the seeds, and a constant per passed-through dependent each time a cell changes, which is at most twice
		/// over every round.
		mutating func add(
			_ variants: TypeFactsVariants,
			cellRule: (_ variant: Int, _ position: Int) -> Input.CellRule,
			edgeOffset: (_ declaration: Int) -> Int,
			seedOutcomes: [(variant: Int32, outcomes: [Outcome])],
		) -> Int {
			let firstNewVariant = readOffsets.count - 1
			for variant in firstNewVariant..<variants.count {
				let isSendable = variants.family(of: variant) == .sendable
				for position in 0..<variants.keys(of: variant).count {
					let rule = cellRule(variant, position)
					cells.append(rule: rule, readsBeforeFunction: isSendable && rule == .valueOutsideSendableFunctions)
					firstDependent.append(-1)
					forms.append(rule == .keysVariant ? .keysVariant : .none)
					declarations.append(-1)
					boundBefore.append(-1)
				}
				readOffsets.append(Int32(cells.count))
				edgeOffsets.append(edgeOffset(Int(variants.node(of: variant))))
			}
			// A graph with no root has no body that is the root's, so a bound source is a parameter (`init`'s `bodyIsRoot`).
			for caller in firstNewVariant..<variants.count {
				let firstEdge = edgeOffsets[caller]
				for (edgeIndex, callee) in variants.callees(of: caller).enumerated() {
					let edge = Int32(firstEdge + edgeIndex)
					for (read, source) in variants.sources(ofCall: variants.callOffset(of: caller) + edgeIndex).enumerated() {
						let cell = Int(readOffsets[Int(callee)]) + read
						switch source.kind {
						case .none:
							cells.join(.none, into: cell, through: edge)
						case .bound:
							cells.join(.parameter, into: cell, through: edge)
						case .passedThrough:
							let callerCell = Int(readOffsets[caller] + source.payload)
							dependentCells.append(Int32(cell))
							dependentEdges.append(edge)
							nextDependent.append(firstDependent[callerCell])
							firstDependent[callerCell] = Int32(dependentCells.count - 1)
							// The caller's cell is new too, so whatever it holds yet is queued and reaches this dependent below.
						}
					}
				}
			}
			for (variant, offered) in seedOutcomes {
				for (read, outcome) in offered.enumerated() {
					cells.join(outcome, into: Int(readOffsets[Int(variant)]) + read, through: -1)
				}
			}
			while let cell = cells.nextChanged() {
				let outcome = cells.outcomes[cell]
				var dependent = firstDependent[cell]
				while dependent >= 0 {
					cells.join(outcome, into: Int(dependentCells[Int(dependent)]), through: dependentEdges[Int(dependent)])
					dependent = nextDependent[Int(dependent)]
				}
			}
			for cell in cells.takeChangedCells() {
				let outcome = cells.outcomes[Int(cell)]
				forms[Int(cell)] = outcome.form
				declarations[Int(cell)] = outcome.declaration
				boundBefore[Int(cell)] = outcome.boundBefore
			}
			return variants.count - firstNewVariant
		}

		/// The outcomes after every round so far.
		var outcomes: TypeFactsOutcomes {
			TypeFactsOutcomes(readOffsets: readOffsets, forms: forms, declarations: declarations, boundBefore: boundBefore, joins: cells.joins)
		}

		private var cells = Cells(loggingChanges: ())
		private var readOffsets: [Int32] = [0]
		/// Each variant's first edge among every declaration's edges (`OrderedGraph.edgeOffset(of:)`).
		private var edgeOffsets = [Int]()
		private var forms = [TypeFactsOutcome]()
		private var declarations = [Int32]()
		private var boundBefore = [Int32]()
		/// Each caller cell's passed-through dependents, as a list through `nextDependent` from `firstDependent`, -1 at its end.
		private var firstDependent = [Int32]()
		private var dependentCells = [Int32]()
		private var dependentEdges = [Int32]()
		private var nextDependent = [Int32]()
	}
}

/// What one call hands its callee's read (`TypeFactsWorld.callAnswer(ofCall:of:at:)`): the per-call fact a variant's
/// function reads where its calls answer a read only if available apart. A cell whose calls hand more than one answer
/// takes the read as one optional parameter, which each call passes as its own answer spells it; a cell whose calls hand
/// one answer keeps its outcome.
enum TypeFactsCallAnswer: Hashable, Sendable {
	/// No declaration answers the read at the call: nothing above binds it, a later child hides it, or a required receive
	/// of the caller's type pins the mock root's value (`TypeFactsOutcomes.Input.SourcePin.pinned`). The call passes `nil`.
	case nilValue
	/// The mock root's own value of a read its pins can pin, which the root's body hands a call no pin reaches.
	case mockRootValue
	/// The declaration the caller binds at the call's edge.
	case declaration(DeclarationID)
	/// The caller's own answer to its read at `position`: what the caller's body has of the label, its parameter where
	/// the caller's calls answer apart.
	case callersOwn(position: Int32)
}

/// What the calls into a read only if available hand it (`TypeFactsOutcomes.callAnswers(of:at:)`): the mock root's own
/// value, `nil`, a declaration's value, or several. Where it holds more than one, the variant takes the read as one optional
/// parameter, which each call passes as its own answer spells it.
struct TypeFactsCallAnswers: OptionSet, Hashable, Sendable {
	let rawValue: UInt8

	static let mockRootValue = TypeFactsCallAnswers(rawValue: 1 << 0)
	static let nilValue = TypeFactsCallAnswers(rawValue: 1 << 1)
	static let declaration = TypeFactsCallAnswers(rawValue: 1 << 2)
	/// What a route to a seam's fill holds, which the fill's site knows and its world's call does not: beside the answers
	/// above, never an answer of its own (`TypeFactsOutcomes.callAnswers(of:at:)` leaves it out).
	static let fillSite = TypeFactsCallAnswers(rawValue: 1 << 3)

	/// What a pinned source hands on of these: the mock root's value is `nil` beneath the pin.
	var pinned: TypeFactsCallAnswers {
		contains(.mockRootValue) ? subtracting(.mockRootValue).union(.nilValue) : self
	}
}
