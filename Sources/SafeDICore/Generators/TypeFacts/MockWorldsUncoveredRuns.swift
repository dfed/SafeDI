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

/// The dependencies each declaration of the mock worlds' shared graph and the declarations beneath it instantiate that no
/// child builds, as a mock root's tree names read them beneath a frontier, held as runs of pointers so that no
/// declaration holds a copy of what lies beneath it.
///
/// Each run is a declaration's own entries, then pointers to other runs, and a reader flattens a run depth first with a
/// visited set, which is a plain union: a run read once is all of it, however many paths reach it, so the flattening is
/// exact on any acyclic graph, diamonds included. Each flag a root's names read of an entry is a run of its own, and a
/// flag is set by membership:
/// - `U(X)`: the entries the subtree of `X` leaves uncovered, `X`'s own first, then each built child's `U` in generation
///   order (the order a root's walk first meets them), and, apart, the same pointers in the order of the children's
///   declarations (the order a root's creating types follow).
/// - `S(X)`: the entries reached through a child built in a `@Sendable` builder function: for each child, its `U` where
///   the child is built in one, else its `S`.
/// - `H(X)`: the entries some declaration on a path from `X` to a declaration that leaves them uncovered hides, by
///   declaring their label: each child's `H`, and, for each label `X` declares, each child's entries of that label.
/// - `U_L(X)`: the entries of one label `L` beneath `X`, for a contested label only: one some declaration of the module
///   declares that the shared graph leaves uncovered somewhere. `H` points at them, and a top graph's walk reads them for
///   the labels it hands down to a frontier. A label nothing contests has none.
///
/// A declaration's own entries never leave its run, since a declaration never covers what a child leaves uncovered: a
/// dependency it instantiates is its own entry only where no child has its label, and a child's entries are merged in
/// whole. A pointer to an empty run is left out, and a pointer to a run with no entries of its own and one pointer is
/// that pointer, so a reader visits only runs that hold entries or join two or more.
///
/// What it holds grows with the declarations and their edges, plus, for each contested label, the declarations at or
/// above an entry of it, which is the term "Growth" in `CLAUDE.md` allows for the labels a type reads from above. Made
/// once per module by `MockTreeNamesFromWorld.uncoveredRunsBeneath(eachDeclarationOf:…)` and held in
/// `MockWorldsTreeNameLists`, as long as they are.
struct MockWorldsUncoveredRuns: Sendable {
	/// One entry: a dependency a declaration instantiates that none of its children builds, with the declaration's type.
	struct Entry: Sendable {
		let dependency: Dependency
		let creatingType: TypeDescription
	}

	/// A pointer of an `S` run: to a declaration's `U`, or to its `S`.
	enum SendablePointer: Sendable, Hashable {
		case uncovered(DeclarationID)
		case sendable(DeclarationID)
	}

	/// A pointer of an `H` run: to a declaration's `H`, or to a run of one label's entries.
	enum HiddenPointer: Sendable, Hashable {
		case hidden(DeclarationID)
		case ofLabel(Int32)
	}

	/// Every entry, each declaration's own in a run starting at its offset; the last offset is the count.
	let ownOffsets: [Int32]
	let own: [Entry]
	/// `U`'s pointers in generation order and in declaration order, each declaration's in a run starting at its offset.
	let uncoveredNextOffsets: [Int32]
	let uncoveredNext: [Int32]
	let uncoveredNextInDeclarationOrder: [Int32]
	/// `S`'s pointers, each declaration's in a run starting at its offset.
	let sendableNextOffsets: [Int32]
	let sendableNext: [SendablePointer]
	/// `H`'s pointers, each declaration's in a run starting at its offset.
	let hiddenNextOffsets: [Int32]
	let hiddenNext: [HiddenPointer]
	/// Each declaration's runs of one contested label, by the label's ID among `labels`, in a run of `(label, run)` pairs
	/// sorted by label, starting at its offset.
	let ofLabelOffsets: [Int32]
	let ofLabel: [(label: Int32, run: Int32)]
	/// Each run of one label: its own entries, as positions in `own`, and the runs of the same label it points to.
	let labelRunOwnOffsets: [Int32]
	let labelRunOwn: [Int32]
	let labelRunNextOffsets: [Int32]
	let labelRunNext: [Int32]
	/// The contested labels, by ID.
	let labels: [String]
	let labelIDs: [String: Int32]

	/// How many entries and pointers the runs hold together.
	var entriesHeld: Int {
		own.count + uncoveredNext.count + uncoveredNextInDeclarationOrder.count + sendableNext.count + hiddenNext.count + labelRunOwn.count + labelRunNext.count
	}

	func own(of declaration: DeclarationID) -> ArraySlice<Entry> {
		own[Int(ownOffsets[Int(declaration)])..<Int(ownOffsets[Int(declaration) + 1])]
	}

	func uncoveredNext(from declaration: DeclarationID, inDeclarationOrder: Bool) -> ArraySlice<Int32> {
		let range = Int(uncoveredNextOffsets[Int(declaration)])..<Int(uncoveredNextOffsets[Int(declaration) + 1])
		return inDeclarationOrder ? uncoveredNextInDeclarationOrder[range] : uncoveredNext[range]
	}

	func sendableNext(from declaration: DeclarationID) -> ArraySlice<SendablePointer> {
		sendableNext[Int(sendableNextOffsets[Int(declaration)])..<Int(sendableNextOffsets[Int(declaration) + 1])]
	}

	func hiddenNext(from declaration: DeclarationID) -> ArraySlice<HiddenPointer> {
		hiddenNext[Int(hiddenNextOffsets[Int(declaration)])..<Int(hiddenNextOffsets[Int(declaration) + 1])]
	}

	/// The run of `declaration`'s entries of `label` and beneath it, or `nil` where it has none or the label is not
	/// contested.
	func run(ofLabel label: String, beneath declaration: DeclarationID) -> Int32? {
		guard let labelID = labelIDs[label] else { return nil }
		return run(ofLabelID: labelID, beneath: declaration)
	}

	func run(ofLabelID labelID: Int32, beneath declaration: DeclarationID) -> Int32? {
		ofLabel[Int(ofLabelOffsets[Int(declaration)])..<Int(ofLabelOffsets[Int(declaration) + 1])].first { $0.label == labelID }?.run
	}

	func labelRunOwn(of run: Int32) -> ArraySlice<Int32> {
		labelRunOwn[Int(labelRunOwnOffsets[Int(run)])..<Int(labelRunOwnOffsets[Int(run) + 1])]
	}

	func labelRunNext(from run: Int32) -> ArraySlice<Int32> {
		labelRunNext[Int(labelRunNextOffsets[Int(run)])..<Int(labelRunNextOffsets[Int(run) + 1])]
	}
}

/// A mock root's reads of `MockWorldsUncoveredRuns` beneath its frontiers: each a flattening of one kind of run, with a
/// visited set per kind that lasts the root, so a run another frontier of the root read is not read again, since its
/// entries were met then. One reader serves every root of a module in turn, its reads stamped apart.
///
/// It holds the runs and one stamp per declaration and kind, and one per run of a label, for as long as its caller keeps
/// it: the naming of one module's mock roots.
struct MockWorldsUncoveredRunsReader {
	init(runs: MockWorldsUncoveredRuns) {
		self.runs = runs
		let declarationCount = runs.ownOffsets.count - 1
		uncoveredStamps = [Int](repeating: 0, count: declarationCount)
		creatingTypeStamps = [Int](repeating: 0, count: declarationCount)
		sendableStamps = [Int](repeating: 0, count: declarationCount)
		uncoveredForSendableStamps = [Int](repeating: 0, count: declarationCount)
		hiddenStamps = [Int](repeating: 0, count: declarationCount)
		labelRunStamps = [Int](repeating: 0, count: runs.labelRunOwnOffsets.count - 1)
	}

	/// How many runs the current root's reads visited.
	private(set) var runsVisited = 0

	mutating func startRoot() {
		stamp += 1
		runsVisited = 0
	}

	/// Hands `meet` each dependency `U(declaration)` holds that the current root has not read, in the order the tree's walk
	/// from `declaration` first meets them.
	mutating func readUncovered(from declaration: DeclarationID, meet: (Dependency) -> Void) {
		var pending = [Int32(declaration)]
		while let next = pending.popLast() {
			guard uncoveredStamps[Int(next)] != stamp else { continue }
			uncoveredStamps[Int(next)] = stamp
			runsVisited += 1
			for entry in runs.own(of: next) {
				meet(entry.dependency)
			}
			pending.append(contentsOf: runs.uncoveredNext(from: next, inDeclarationOrder: false).reversed())
		}
	}

	/// Hands `meet` each entry of `U(declaration)` with the type of its declaration, in the order of a walk in declaration
	/// order, each run once for the current root.
	mutating func readCreatingTypes(from declaration: DeclarationID, meet: (Property, TypeDescription) -> Void) {
		var pending = [Int32(declaration)]
		while let next = pending.popLast() {
			guard creatingTypeStamps[Int(next)] != stamp else { continue }
			creatingTypeStamps[Int(next)] = stamp
			runsVisited += 1
			for entry in runs.own(of: next) {
				meet(entry.dependency.property, entry.creatingType)
			}
			pending.append(contentsOf: runs.uncoveredNext(from: next, inDeclarationOrder: true).reversed())
		}
	}

	/// Hands `meet` each property instantiated in a `@Sendable` builder function beneath `declaration`: `S(declaration)`, or,
	/// where the walk enters the frontier inside one, all of `U(declaration)`.
	mutating func readInstantiatedInSendableFunction(from declaration: DeclarationID, isInside: Bool, meet: (Property) -> Void) {
		var pending: [MockWorldsUncoveredRuns.SendablePointer] = [isInside ? .uncovered(declaration) : .sendable(declaration)]
		while let pointer = pending.popLast() {
			switch pointer {
			case let .uncovered(next):
				guard uncoveredForSendableStamps[Int(next)] != stamp else { continue }
				uncoveredForSendableStamps[Int(next)] = stamp
				runsVisited += 1
				for entry in runs.own(of: next) {
					meet(entry.dependency.property)
				}
				pending.append(contentsOf: runs.uncoveredNext(from: next, inDeclarationOrder: false).map { .uncovered($0) })
			case let .sendable(next):
				guard sendableStamps[Int(next)] != stamp else { continue }
				sendableStamps[Int(next)] = stamp
				runsVisited += 1
				pending.append(contentsOf: runs.sendableNext(from: next))
			}
		}
	}

	/// Hands `meet` each property `H(declaration)` holds, and each of the labels in `labelsHandedDown` that `declaration`
	/// or a declaration beneath it leaves uncovered: what a declaration hides on its path from the frontier, or above it.
	mutating func readHidden(from declaration: DeclarationID, labelsHandedDown: some Sequence<String>, meet: (Property) -> Void) {
		var pending: [MockWorldsUncoveredRuns.HiddenPointer] = [.hidden(declaration)]
		for label in labelsHandedDown {
			if let run = runs.run(ofLabel: label, beneath: declaration) {
				pending.append(.ofLabel(run))
			}
		}
		while let pointer = pending.popLast() {
			switch pointer {
			case let .hidden(next):
				guard hiddenStamps[Int(next)] != stamp else { continue }
				hiddenStamps[Int(next)] = stamp
				runsVisited += 1
				pending.append(contentsOf: runs.hiddenNext(from: next))
			case let .ofLabel(run):
				guard labelRunStamps[Int(run)] != stamp else { continue }
				labelRunStamps[Int(run)] = stamp
				runsVisited += 1
				for position in runs.labelRunOwn(of: run) {
					meet(runs.own[Int(position)].dependency.property)
				}
				pending.append(contentsOf: runs.labelRunNext(from: run).map { .ofLabel($0) })
			}
		}
	}

	private let runs: MockWorldsUncoveredRuns
	private var stamp = 0
	private var uncoveredStamps: [Int]
	private var creatingTypeStamps: [Int]
	private var sendableStamps: [Int]
	private var uncoveredForSendableStamps: [Int]
	private var hiddenStamps: [Int]
	private var labelRunStamps: [Int]
}
