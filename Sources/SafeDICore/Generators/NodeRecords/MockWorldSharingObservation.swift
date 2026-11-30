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

/// What a test observes of sharing between a module's mock worlds, where it sets `observer`. The declarations several
/// mock roots reach live in one module-wide shared graph; the record of each of its variants a world reaches (a row) is
/// made once, and every world that reaches the row takes that one record, building only its own top graph's records.
/// A world that cannot take rows is built whole, as it is with no sharing.
///
/// The mock worlds' pre-pass fills the report (`MockWorldsSharing.report(worldsBuiltWhole:lowerings:typesBuiltWholeByLowering:handWrittenMockDefaultParameters:moduleConfigurationEntryCount:configurationEntriesExpandedCount:worldsWalkedForImports:sharedDeclarationsVisitedForImports:)`), once per module's mock
/// generation, after every mock root is lowered: a root whose world the pre-pass decides clean is laid out from its top
/// graph and its rows, and where `observer` is set its world is built whole too, by the oracle of its lowering
/// (`CleanLoweringOracle`), so that each clean world's records, and its lowering, are compared with those of the same
/// world built whole (`MockWorldSharingReport.differences`). Only a test sets it.
public enum MockWorldSharingObservation {
	/// Handed the sharing report of each module's mock generation, where set. Only a test sets it.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (MockWorldSharingReport) -> Void>?
}

/// The rows a module's mock worlds share, what each world built and took, and every way sharing changed a world's records
/// (`MockWorldSharingObservation`). Made only by the mock worlds' pre-pass.
public struct MockWorldSharingReport: Equatable, Sendable {
	/// One shared record: a variant of the shared graph, with the answers its record read of the names a mock root
	/// decides (`MockRootNames`). Two worlds whose roots answer those questions alike take one row; a root that answers
	/// one of them otherwise makes a row of its own of the same variant.
	public struct Row: Equatable, Sendable {
		/// The row's declaration: its position among the shared graph's declarations, numbered from 0 in the order the
		/// worlds first meet them (worlds in the order of `worlds`, each walked from its root, parent before child, children
		/// in declaration order). Two rows of one declaration share the number.
		public let declaration: Int
		/// The label of the row's property.
		public let label: String
		/// The type of the row's property, as the declaration spells it.
		public let type: String
		/// Whether every parent of the row's declaration, in every world that takes the row, is that world's root.
		public let isEveryParentTheRoot: Bool
		/// Each question the row's record asked of a mock root's names (`MockRootNames`) with the answer it read, in the
		/// order it asked them, each spelled `question: answer`: empty where the record read none.
		public let namesRead: [String]
		/// How many configuration entries of the row were made (`MockWorldsConfigurationRecords`): one per pair the walks
		/// reach the row with that its subtree reads, so one where it reads neither bit.
		public let configurationEntryCount: Int
	}

	/// Why a world takes no row and is built whole, as it is with no sharing.
	public enum BuiltWholeReason: String, Equatable, Sendable {
		/// Node records refuse the world (`NodeRecordRefusal`), so it holds no records to share.
		case recordsRefused
		/// The world's root is on a cycle, which is the world's own.
		case rootOnCycle
		/// The root of a public mock or of a seam reaches a hole, a place its builder fills.
		case rootReachesHole
		/// The root keeps its generator tree and its world does not name it (`UnbuiltMockRoot.namedFromWorld(_:flatParameterMockDefaults:declaredTypeNames:scansForErasedInstantiators:foreignPublicMockTypes:join:worldsBuiltWhole:)`):
		/// the tree names the root inside its walk, after the mock worlds' pre-pass has made the rows
		/// (`MockWorldsSharing`), so the pre-pass holds no names of the world to take rows with.
		case rootKeepsTree
		/// The world reaches a variant of the shared graph that is no row.
		case reachesSharedVariantThatIsNoRow
		/// The world's calls of a shared declaration see declarations of a label the world reads only if available that
		/// one variant cannot be passed together (`MockWorldParents.answersALabelApart`), which the world built whole
		/// refuses (`NodeRecordRefusal.onlyIfAvailableAnsweredApart`) at that variant, though no row's record reads there.
		case answersOnlyIfAvailableLabelApart
		/// A node of the world's top graph built in a `@Sendable` function of its own builds a declaration of the shared
		/// graph, whose own children and parents the top graph does not hold, so its records cannot refuse what the world
		/// built whole refuses of such a node (`NodeRecordRefusal.sendable`).
		case sendableFunctionBuildsSharedSubtree
		/// The world reaches two variants of one shared declaration that differ only in the class a read is offered (a
		/// root statement, a parameter, or nothing): built whole, the world joins their calls into one variant, whose
		/// outcome neither shared variant has.
		case callsSharedDeclarationInOtherClasses
		/// The records of the world's top graph with its rows (`NodeRecords.init(cleanWorld:frontierCalls:rows:rowOfVariant:expandedRows:outerDeclarations:)`)
		/// refuse the world, after the pre-pass named its root and its rows were made.
		case cleanRecordsRefused
	}

	/// One mock root's world.
	public struct World: Equatable, Sendable {
		/// The mocked type.
		public let mockedType: String
		/// Why the world was built whole, or `nil` where it is clean: it built its top graph and took rows.
		public let builtWholeReason: BuiltWholeReason?
		/// How many records the world made itself: one per variant of its top graph but its root's and the rows', or, for
		/// a world built whole, `recordCountBuiltWhole`.
		public let ownRecordCount: Int
		/// How many rows' records the world took: those at the top of each shared subtree it reaches, since a row's record
		/// holds the records beneath it. Zero for a world built whole.
		public let sharedRecordCount: Int
		/// How many records the same world makes when it is built whole: one per variant of its whole graph but its root's.
		public let recordCountBuiltWhole: Int
	}

	/// Each row, in the order the worlds first meet it (as `Row.declaration` orders declarations).
	public let rows: [Row]
	/// Each world, in the order the module lowers its mock roots.
	public let worlds: [World]
	/// Each way a world's records with sharing differ from the records of the same world built whole, record content
	/// compared field by field as `NodeRecordsObservation` compares records, each line starting with the mocked type:
	/// empty where sharing changed nothing. A test fails on any.
	public let differences: [String]
	/// How many configuration entries the rows made for the clean worlds' walks, every row's (`MockWorldsConfigurationRecords`).
	public let configurationEntryCount: Int
	/// How many configuration entries the module's own configuration records made for the clean roots' lowerings, which
	/// the module fills once every root is lowered (`MockWorldsSharing.configurations`).
	public let moduleConfigurationEntryCount: Int
	/// How many of those entries the module expanded into the configuration records of its mock roots, each at most once
	/// (`MockWorldsConfigurationRecords.configurationRecordsInRootOrder(of:)`): every one made, so the records the module
	/// expands grow with its entries, not with its roots.
	public let configurationEntriesExpandedCount: Int
	/// Each way the clean worlds' configuration records, made from the rows' entries, differ from those of the worlds built
	/// whole (`MockWorldsSharing.report(worldsBuiltWhole:lowerings:typesBuiltWholeByLowering:handWrittenMockDefaultParameters:moduleConfigurationEntryCount:configurationEntriesExpandedCount:worldsWalkedForImports:sharedDeclarationsVisitedForImports:)`), each line starting with the
	/// mocked type but the last, of the first record of each construction in root order: empty where they agree. A test
	/// fails on any.
	public let configurationDifferences: [String]
	/// How many clean worlds that lay out are laid out again whole, since the module's pass of rows or the world reading
	/// what it read of the rows refused them (`TypeKeyBody.prelaidRowsComparison(of:)`): zero where every clean world reads
	/// its rows from the pass.
	public let worldsLaidOutAgainWholeCount: Int
	/// How many of the clean worlds that read their rows from the pass read each as a leaf, claiming the names of the rows
	/// it reaches without reading them (`TypeKeyBody.spelledWorldReadingPrelaidRows(ofRootBody:leadingStatements:outerDeclarations:prelaid:)`).
	public let worldsReadingRowsAsLeavesCount: Int
	/// How many mock roots left unbuilt were laid out from their clean world's top graph and rows, with no world built
	/// whole (`ScopeGenerator.lowerUnbuiltMockRoot(_:of:names:context:cleanWorld:prelaidRows:)`).
	public let cleanWorldsLoweredCount: Int
	/// How many mock roots whose world the pre-pass decided clean were laid out from their world built whole after all,
	/// since the records of their clean world refused them.
	public let cleanWorldFallbackCount: Int
	/// How many worlds the lowering of a root laid out from its clean world built whole, the oracle a test's observer runs
	/// beside it aside (`CleanLoweringOracle`): zero, since a clean root builds none.
	public let worldsBuiltWholeForCleanRootsCount: Int
	/// How many mock roots left with no tree folded their imports over their world, each its world's declarations: none
	/// whose world the pre-pass decides clean, which reads them from the shared graph beneath its frontiers.
	public let worldsWalkedForImports: Int
	/// How many rows the clean roots' imports visited, the rows each root's file spells, each once per root that spells
	/// it, never one beneath a home it calls (`MockWorldsSharing.imports(ofCleanMockedType:calledHomeRows:homes:rowsVisited:)`).
	public let sharedDeclarationsVisitedForImports: Int
	/// How many worlds the roots' naming built whole (`UnbuiltMockRoot.namedFromWorld(_:flatParameterMockDefaults:declaredTypeNames:scansForErasedInstantiators:foreignPublicMockTypes:join:worldsBuiltWhole:)`),
	/// each a graph of a root's whole world.
	public let worldsBuiltWholeForNames: Int
	/// How many declarations the tree names of the roots named from their top graphs visited, each top graph's own
	/// (`MockWorldsTopGraphNaming`).
	public let topGraphDeclarationsVisitedForNames: Int
	/// How many shared declarations those names read beneath the top graphs' frontiers, each once per root that reaches it
	/// (`MockWorldsTreeNameListReader`).
	public let sharedDeclarationsReadForNames: Int
}
