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

/// The configuration records of the rows of the mock worlds' shared graph (`MockWorldsRows`): one entry per row and
/// canonical pair a walk reaches it with, each holding the row's own record and its callees' entries by ID, never a copy
/// of them, so a subtree several worlds or parents reach is made once.
///
/// The pair is what a configuration walk carries into a node (`NodeRecords.mockConfigurationRecords(in:handWrittenMockDefaultParameters:)`):
/// whether the node is built where its children's override closures must be `@Sendable`, and whether its children are
/// built for an actor's argument. It keys an entry only, never a row: a row is the same record whatever the pair. Its
/// canonical form clears each bit the row's subtree does not read (its own child fields, or any callee's subtree, change
/// with it), decided bottom-up over the rows' callees (the rows form a DAG, since the table shares nothing a cycle
/// reaches), so two reaches that differ only in an unread bit take one entry. Entries are made only for the pairs a
/// world's top walk, or an entry's callee, asks for.
///
/// What a record reads of the place it is reached from stays unresolved in an entry: its one-way construction's
/// `parentConcreteType` where the entry is reached from a world's top (a callee's parent is the entry's own row), its
/// `walkOrder` (an entry holds each callee's offset from its own), and `isBeneathCycleEdge`, false on every reach since the
/// table shares nothing a cycle reaches and a world that lays out a row beneath an edge the configurations leave out is
/// built whole (`MockWorldsSharing.reasonWorldIsBuiltWhole(ofWorld:)`). An expansion resolves them
/// (`records(expanding:expanded:skipsExpanded:)`).
///
/// Made empty with the module's rows in the mock worlds' pre-pass (`MockWorldsSharing.configurations`), read but not
/// filled by the roots' concurrent lowerings (`frontier(rowByVariant:)`), and filled serially once every root is lowered,
/// by the clean worlds' walks in mocked type order (`surface(of:handWrittenMockDefaultParameters:)`), then expanded once
/// for the module (`configurationRecordsInRootOrder(of:)`). It holds an entry per (row, canonical pair) reached, what each
/// row's subtree reads of the pair, once asked, and the rows it was made from, for as long as `generateMockCode` keeps the
/// pre-pass: one module's mock generation. The mock worlds' report fills a copy of its own
/// (`MockWorldsSharing.report(worldsBuiltWhole:lowerings:typesBuiltWholeByLowering:handWrittenMockDefaultParameters:moduleConfigurationEntryCount:configurationEntriesExpandedCount:worldsWalkedForImports:sharedDeclarationsVisitedForImports:)`).
struct MockWorldsConfigurationRecords: Sendable {
	/// What a configuration walk carries into a node: whether its children's override closures are `@Sendable`, and
	/// whether its children are built for an actor's argument.
	struct Pair: Hashable, Sendable {
		let requiresSendable: Bool
		let childrenAreBuiltForActorArgument: Bool
	}

	/// One row's records, reached with one canonical pair.
	struct Entry: Sendable {
		let row: Int32
		let pair: Pair
		/// The row's own record, `nil` where its node is not overridden by its configuration; its one-way construction
		/// holds no parent's type, walk order 0 and no cycle edge above it until an expansion places it.
		let record: MockLowering.ConfigurationRecord?
		/// The concrete type of the row's node, which places each callee.
		let concreteType: String
		/// The entries of the callees the row's node enters, in its body's order.
		let callees: [Callee]
	}

	/// A callee of an entry: its entry, and its walk order's offset from the entry's own.
	struct Callee: Sendable {
		let entry: Int32
		let walkOffset: Int
	}

	/// Every entry made, by dense ID in the order they were made, callees before the entries that call them.
	private(set) var entries = [Entry]()
	/// The places each row's subtree enters, the row's own included, by row ID: what a walk's order counts for it, `nil`
	/// where they are more than an `Int` counts (`NodeRecords.walkOrder(_:advancedBy:)`).
	let enteredCountByRow: [Int?]
	/// Whether each row's node is overridden by its configuration, by row ID.
	let isOverriddenByConfigurationByRow: [Bool]

	/// What each bit of the pair a row's subtree reads: whether its own child fields, or a callee's canonical pair, change
	/// with it.
	private struct Reads {
		let requiresSendable: Bool
		let childrenAreBuiltForActorArgument: Bool
	}

	private struct Key: Hashable {
		let row: Int32
		let pair: Pair
	}

	/// The module's rows, and the shared graph they were made over, held apart from the shared graph's worlds and top
	/// graphs (`MockWorldsRows.shared`), which the configuration step does not read: the module holds these records until
	/// the roots are lowered, so holding the rows whole would keep every world's top graph through the tree roots' lowering.
	private let rows: [MockWorldsRows.Row]
	private let rowsGraph: TypeFactsGraph
	/// The callees of each row whose node the walk enters, by row ID.
	private let enteredCalleesByRow: [[Int32]]
	private var readsByRow: [Reads?]
	private var entryByKey = [Key: Int32]()

}

/// What a clean mock world's walk of its configured nodes makes before it asks any row's entry
/// (`NodeRecords.mockConfigurationWalk(in:frontier:handWrittenMockDefaultParameters:)`): the members of `mock()`'s overrides
/// for the root's children, the walk's items, each frontier position its row with the pair its frame carries there, and
/// the pairs each frontier variant is reached with. A root's lowering makes it beside the other roots', reading the
/// module's configuration records without filling them; the module's one serial step takes each entry it names
/// (`MockWorldsConfigurationRecords.surface(of:handWrittenMockDefaultParameters:)`). It holds the world's own records and a
/// position per frontier variant, for as long as its root's lowering waits for that step.
struct MockConfigurationWalk: Sendable {
	let overridesFields: [MockLowering.OverridesField]
	let items: [NodeRecords.MockConfigurationItem]
	let pairsByFrontierVariant: [VariantID: [MockWorldsConfigurationRecords.Pair]]
}

