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

/// What a test observes of node records (`NodeRecords`): for each production root, of a module with seams or without,
/// whether its world was refused and why, whether its code was laid out from the records, and every way the records
/// differ from the records the tree's places made: at every place, the record of the place's node must equal the
/// place's own.
public enum NodeRecordsObservation {
	/// Whether a root whose world node records accept is laid out from them, rather than from its tree's places, whether or
	/// not `observer` is set, which only records. Off unless a test turns it on; the tree's places are laid out where the
	/// engine cannot lay the records out. No tree is planned beside the records: a test holds the code to its expected text
	/// and values.
	@TaskLocal public static var laysOutRoots = false

	/// Whether node records make the record of a production root's seam call that fills places of the seam it calls
	/// (`NodeRecords.filledSeamCallRecord`) where its records assemble, rather than refusing it as `fill`. On, since
	/// production roots are laid out from records. A mock root's filled calls are recorded always.
	@TaskLocal public static var recordsFilledCalls = true

	/// Whether node records make the records of a mock root's calls that fill places, of another module's public mock
	/// (`PublicMockFilledCallRecords`), and the claims of the fills and the nodes of their trees in a mock root's world,
	/// rather than leaving the world to the walk. On by default, with mock roots laid out from node records
	/// (`laysOutMockRoots`).
	@TaskLocal public static var recordsMockFilledCalls = true

	/// `recordsMockFilledCalls` in a mock root's world, `recordsFilledCalls` in any other.
	static func recordsFilledCalls(inMockWorld isMockWorld: Bool) -> Bool {
		isMockWorld ? recordsMockFilledCalls : recordsFilledCalls
	}

	/// Handed each mocked type and its mock root's world (`MockWorldRoot`) as the mock root is built, where a test observes
	/// node records or `laysOutMockRoots` is on
	/// (`DependencyTreeGenerator.promoteMockRootScope`). A task local rather than a parameter: an optional closure
	/// threaded through the mock roots' construction raised the peak memory of a run that sets none by a fifth on Linux.
	@TaskLocal static var recordsMockWorldRoot: TaskLocalFunction<@Sendable (TypeDescription, MockWorldRoot) -> Void>?

	/// Handed each root's report, where set. Only a test sets it.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (NodeRecordsReport) -> Void>?

	/// Handed each production root of a module without seams and what forces its tree (`TreeForcer`), as the run decides
	/// it, before any check of the trees, which can throw: a build that fails writes no `--tree-forcers-output`. Only a
	/// test sets it.
	@TaskLocal public static var treeForcersObserver: TaskLocalFunction<@Sendable (_ root: String, _ treeForcers: [TreeForcer]) -> Void>?

}

/// What a test observes of one root's node records (`NodeRecordsObservation`).
public struct NodeRecordsReport: Sendable {
	/// The root's concrete type.
	public let root: String
	/// Why node records refused the root's world (`NodeRecordRefusal`), or `nil` where they made its records.
	public let refusal: String?
	/// The refusals reported of the root's world: empty where node records made its records.
	public let everyRefusal: [String]
	/// Whether the root's code was laid out from node records.
	public let isLaidOutFromNodeRecords: Bool
	/// Each way the records differ from what they stand for: on a mock root, its text from the walk's; on a production
	/// root, a hole more than one route reaches, or a filled call's levels from those its tree plans.
	public let differences: [String]
	/// How many records node records made: one per variant but the root's.
	public let recordCount: Int
	/// What made the run build the root's tree (`TreeForcer`); empty where its code was laid out from node records alone.
	public let treeForcers: [TreeForcer]
	/// Whether the root is a mock's: its records are compared with no tree's, so `differences` is empty, and a test
	/// compares the code laid out from them, or the values that code builds, with the mock's walk's.
	public var isMockRoot = false
}

/// What node records are made of for a mock root, where a test observes them: the root of the mock root's world, and the
/// receives only if available its promotion found production passes `nil`
/// (`DependencyTreeGenerator.receivesPassedNilInMockTree`), which the mock root's bindings hold for the tree and no fact
/// of the world holds.
struct MockWorldRoot: Sendable {
	let scope: ConstructionScope
	let receivesPassedNil: MockReceivesPassedNil
}
