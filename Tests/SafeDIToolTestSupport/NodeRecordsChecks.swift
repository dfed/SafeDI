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
import Foundation
import SafeDICore
import Testing
#if canImport(Glibc)
	import Glibc
#endif

/// Soundness rule 1 of node records: at every place of every production root they accept, node records' record of the
/// place's node equals the record the tree's place made (`NodeRecordsObservation`). Where `SAFEDI_NODE_RECORDS_REPORT`
/// names a file, each root's outcome is appended to it as a line: the test, the root, `laid out`, `accepted`, or the
/// refusal's kind, the count of differences, every refusal the world holds, `mock` for a mock's root, and an empty last
/// field, where approved differences were once counted (`Scripts/node-records-approved-differences.py`). Where `SAFEDI_NODE_RECORDS_LAY_OUT` is `1`, every production
/// root node records accept is laid out from them, and where `SAFEDI_NODE_RECORDS_LAY_OUT_MOCKS` is `1`, every internal
/// mock root, and where `SAFEDI_NODE_RECORDS_SHARE_MOCK_WORLDS` is `1`, a module's mock worlds share the rows of their
/// shared graph (`NodeRecordsObservation.sharesMockWorlds`), and where `SAFEDI_NODE_RECORDS_WRITES_HOMES` is `1`, those
/// mocks call their types' homes (`MockBuilderHomesObservation.writesHomes`): a sweep's switches, under which a test that compares a file with a function fails on the other text, and
/// what is read is what does not compile.
/// Where `SAFEDI_PLACES_DRAFT_REPORT` names a file, each line of each seam's comparison of its place graph's drafts with
/// its stored places (`NodeRecordsReport.placesDraftDifferences`) is appended to it, after the test and the seam.
enum NodeRecordsChecks {
	/// Whether a run lays out from node records every production root they accept: a test said so, or the sweep's switch
	/// did. A run started outside `checking(_:)`, as the run over split module info files is, reads it too, so that it
	/// generates in the mode of the run it is compared with.
	static var laysOutRoots: Bool {
		NodeRecordsObservation.laysOutRoots || ProcessInfo.processInfo.environment["SAFEDI_NODE_RECORDS_LAY_OUT"] == "1"
	}

	/// Whether a run lays out from node records every internal mock root they accept: always, since the tree that wrote
	/// mocks by the walk is deleted.
	static var laysOutMockRoots: Bool {
		true
	}

	/// Whether a run's mock worlds share the rows of their module's shared graph: a test said so, or the sweep's switch
	/// did, as `laysOutRoots` says of production roots. A mode the test pins (`pinnedSharesMockWorlds`) wins over the
	/// sweep's switch.
	static var sharesMockWorlds: Bool {
		pinnedSharesMockWorlds ?? (NodeRecordsObservation.sharesMockWorlds || ProcessInfo.processInfo.environment["SAFEDI_NODE_RECORDS_SHARE_MOCK_WORLDS"] == "1")
	}

	/// Whether node records make the records of filled calls (`NodeRecordsObservation.recordsFilledCalls`): a test said so,
	/// or `SAFEDI_NODE_RECORDS_FILLED_CALLS` is `1`, as `laysOutRoots` says of laying out. A mode the test pins
	/// (`pinnedRecordsFilledCalls`) wins over the sweep's switch.
	static var recordsFilledCalls: Bool {
		pinnedRecordsFilledCalls ?? (NodeRecordsObservation.recordsFilledCalls || ProcessInfo.processInfo.environment["SAFEDI_NODE_RECORDS_FILLED_CALLS"] == "1")
	}

	/// Whether the mocks the worlds' pre-pass lays out call their types' homes (`MockBuilderHomesObservation.writesHomes`): a
	/// test said so, or `SAFEDI_NODE_RECORDS_WRITES_HOMES` is `1`, as `laysOutRoots` says of laying out. With the other three
	/// switches it runs a suite with mocks in their end state: laid out, worlds shared, filled calls recorded, homes written.
	static var writesHomes: Bool {
		MockBuilderHomesObservation.writesHomes || ProcessInfo.processInfo.environment["SAFEDI_NODE_RECORDS_WRITES_HOMES"] == "1"
	}

	/// Whether the runs inside make the records of filled calls, whatever the sweep's switch says: set by a test whose
	/// subject is the tree's work on a filled call, which a root laid out from records does not do.
	@TaskLocal static var pinnedRecordsFilledCalls: Bool?

	/// Whether the runs inside lay out every internal mock root from node records, whatever the sweep's switch says: set
	/// by a test whose subject is one mode, such as a walk it compares with the records' layout, and by the base corpus's
	/// value oracle, which generates its fixture again with the tree's mocks. `nil` leaves the mode to
	/// `NodeRecordsObservation.laysOutMockRoots` and the sweep's switch, which can only turn it on.
	@TaskLocal static var pinnedLaysOutMockRoots: Bool?

	/// Whether the runs inside share their module's mock worlds, whatever the sweep's switch says, as
	/// `pinnedLaysOutMockRoots` says of the layout: set by a test whose fixture is meant for one path of the rows.
	@TaskLocal static var pinnedSharesMockWorlds: Bool?

	static func checking<Result>(_ body: () async throws -> Result) async rethrows -> Result {
		let reportPath = ProcessInfo.processInfo.environment["SAFEDI_NODE_RECORDS_REPORT"]
		let testName = Test.current?.name ?? "unknown test"
		let laysOutRoots = laysOutRoots
		let laysOutMockRoots = laysOutMockRoots
		let sharesMockWorlds = sharesMockWorlds
		let writesHomes = writesHomes
		let enclosingObserver = NodeRecordsObservation.observer
		let enclosingNamesObserver = FillNamesObservation.observer
		// A call's names for its fills' and dispatchers' functions, made from its records alone, must be the names it claims.
		let namesObserver = TaskLocalFunction<@Sendable (FillNamesObservation) -> Void> { names in
			if names.fromRecords != names.claimed {
				Issue.record(Comment(rawValue: "A call’s records name its fills and dispatchers \(names.fromRecords) where the call claims \(names.claimed)"))
			}
			enclosingNamesObserver?(names)
		}
		// Where `SAFEDI_PLACES_FROM_FACTS` is `1`, each seam's place graph is the one its facts drafts assemble: the oracle of
		// the places from facts. The switch is set only then, so a default run sets no more task-local values.
		let assemblesPlacesFromFacts = ProcessInfo.processInfo.environment["SAFEDI_PLACES_FROM_FACTS"] == "1"
		// Where `SAFEDI_MOCK_WORLDS_TABLE_ORACLE` is `1` and no test observes the table itself, every module's mock worlds'
		// table is the oracle (`MockWorldsTableObservation`): each world's facts taken from the shared graph must equal those
		// of the world built whole, and the shared graph those its worlds make added one per round. A sweep's switch, beside
		// `SAFEDI_NODE_RECORDS_SHARE_MOCK_WORLDS` and `SAFEDI_NODE_RECORDS_LAY_OUT_MOCKS`, which record the worlds it reads. A
		// test that counts generation's work (`GenerationWork.observer`) gets no oracle, whose work it would count.
		let mockWorldsTableObserver = MockWorldsTableObservation.observer ?? (ProcessInfo.processInfo.environment["SAFEDI_MOCK_WORLDS_TABLE_ORACLE"] == "1" && GenerationWork.observer == nil ? TaskLocalFunction { report in
			for difference in report.differences {
				Issue.record(Comment(rawValue: "The mock worlds' shared graph differs from its worlds: \(difference)"))
			}
		} : nil)
		return try await FillNamesObservation.$observer.withValue(namesObserver) {
			guard assemblesPlacesFromFacts else {
				return try await NodeRecordsObservation.$sharesMockWorlds.withValue(sharesMockWorlds) { try await MockBuilderHomesObservation.$writesHomes.withValue(writesHomes) {
					try await MockWorldsTableObservation.$observer.withValue(mockWorldsTableObserver) { try await checkingNodeRecords(laysOutRoots: laysOutRoots, laysOutMockRoots: laysOutMockRoots, reportPath: reportPath, testName: testName, enclosingObserver: enclosingObserver, body) }
				} }
			}
			return try await NodeRecordsObservation.$assemblesPlacesFromFacts.withValue(true) {
				try await NodeRecordsObservation.$sharesMockWorlds.withValue(sharesMockWorlds) { try await MockBuilderHomesObservation.$writesHomes.withValue(writesHomes) {
					try await MockWorldsTableObservation.$observer.withValue(mockWorldsTableObserver) { try await checkingNodeRecords(laysOutRoots: laysOutRoots, laysOutMockRoots: laysOutMockRoots, reportPath: reportPath, testName: testName, enclosingObserver: enclosingObserver, body) }
				} }
			}
		}
	}

	private static func checkingNodeRecords<Result>(laysOutRoots: Bool, laysOutMockRoots: Bool, reportPath: String?, testName: String, enclosingObserver: TaskLocalFunction<@Sendable (NodeRecordsReport) -> Void>?, _ body: () async throws -> Result) async rethrows -> Result {
		// The walk of a world's declarations must find a cycle member may be built two ways wherever the records' per-type plan of cycles holds a
		// variant: where it finds none, a run no test observes keeps a root on its tree that the plan lays out.
		let enclosingCycleVariantsWalkObserver = NodeRecordsObservation.cycleVariantsWalkObserver
		let cycleVariantsWalkObserver = TaskLocalFunction<@Sendable (String, Bool, Bool) -> Void> { root, walkFindsMemberBuiltTwoWays, planHoldsCycleVariant in
			if planHoldsCycleVariant, !walkFindsMemberBuiltTwoWays {
				Issue.record(Comment(rawValue: "The cycle walk of root \(root) finds no cycle member built two ways where the per-type plan of its cycles holds a variant"))
			}
			enclosingCycleVariantsWalkObserver?(root, walkFindsMemberBuiltTwoWays, planHoldsCycleVariant)
		}
		return try await NodeRecordsObservation.$cycleVariantsWalkObserver.withValue(cycleVariantsWalkObserver) {
			try await checkingObservedNodeRecords(laysOutRoots: laysOutRoots, laysOutMockRoots: laysOutMockRoots, reportPath: reportPath, testName: testName, enclosingObserver: enclosingObserver, body)
		}
	}

	private static func checkingObservedNodeRecords<Result>(laysOutRoots: Bool, laysOutMockRoots _: Bool, reportPath: String?, testName: String, enclosingObserver: TaskLocalFunction<@Sendable (NodeRecordsReport) -> Void>?, _ body: () async throws -> Result) async rethrows -> Result {
		let recordsFilledCalls = Self.recordsFilledCalls
		let placesDraftReportPath = ProcessInfo.processInfo.environment["SAFEDI_PLACES_DRAFT_REPORT"]
		return try await NodeRecordsObservation.$laysOutRoots.withValue(laysOutRoots) {
			try await NodeRecordsObservation.$recordsFilledCalls.withValue(recordsFilledCalls) {
				// Node records never accept a root whose fills `validateFills` reports: that root's tree is built only for the check,
				// until records refuse every such fill.
				try await NodeRecordsObservation.$judgesRootFillsOnTree.withValue(TaskLocalFunction { rootFills in
					do {
						try await rootFills.check()
					} catch {
						Issue.record(Comment(rawValue: "Node records laid out root \(rootFills.root), whose fills the checks of fills report on its tree: \(error)"))
						if let reportPath {
							append("\(testName)\t\(rootFills.root)\tfill findings accepted\t1\t\t\t\n", toFileAt: reportPath)
						}
					}
				}) {
					try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { report in
						// A seam's place graph drafted from its facts world is compared with its stored places only in a report until
						// the drafts are assembled into the places (`SAFEDI_PLACES_DRAFT_REPORT`), and an enclosing observer, a growth
						// row's, which reads the report's lines.
						if let placesDraftDifferences = report.placesDraftDifferences {
							if let placesDraftReportPath {
								append(placesDraftDifferences.map { "\(testName)\t\(report.root)\t\($0)\n" }.joined(), toFileAt: placesDraftReportPath)
							}
							enclosingObserver?(report)
							return
						}
						// Where node records differ from the tree’s records only the report counts it: text no longer gates a
						// release, so a test fails on its own checks of expected text, compiled code, values and diagnostics.
						if let reportPath {
							let state = report.isLaidOutFromNodeRecords ? "laid out" : report.refusal ?? "accepted"
							append("\(testName)\t\(report.root)\t\(state)\t\(report.differences.count)\t\(report.everyRefusal.joined(separator: ","))\t\(report.isMockRoot ? "mock" : "")\t\n", toFileAt: reportPath)
						}
						enclosingObserver?(report)
					}) {
						try await checkingOracleCoversEveryTakenRoot(body)
					}
				}
			}
		}
	}

	/// Runs `generate`, holding back each report node records make until it returns, and hands them on, in the order they
	/// came, only if it returns: a run that throws generates nothing, and its mock roots, lowered before a whole-module
	/// check rejects the module, would otherwise be judged and read as roots of the run. Inside
	/// `handingOnReportsOnlyIfEveryGenerateReturns`, the reports wait for every run it holds.
	static func handingOnReportsOnlyIfGenerateReturns<Result>(_ generate: () async throws -> Result) async throws -> Result {
		guard let observer = NodeRecordsObservation.observer else {
			return try await generate()
		}
		let heldReports = HeldNodeRecordsReports()
		let result = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { heldReports.add($0, for: observer) }) {
			try await generate()
		}
		if let reportsOfEnclosingRun {
			reportsOfEnclosingRun.add(heldReports)
		} else {
			heldReports.handOn()
		}
		return result
	}

	/// Runs `body`, which runs `generate` once per module, holding the reports of every run that returns until `body` does,
	/// and hands them on, in the order the runs returned, only if it does: a graph a later module rejects generates nothing.
	static func handingOnReportsOnlyIfEveryGenerateReturns<Result>(_ body: () async throws -> Result) async throws -> Result {
		let heldReports = HeldNodeRecordsReports()
		let result = try await $reportsOfEnclosingRun.withValue(heldReports) {
			try await body()
		}
		if let reportsOfEnclosingRun {
			reportsOfEnclosingRun.add(heldReports)
		} else {
			heldReports.handOn()
		}
		return result
	}

	/// The reports held for a run of several modules (`handingOnReportsOnlyIfEveryGenerateReturns`), if any.
	@TaskLocal private static var reportsOfEnclosingRun: HeldNodeRecordsReports?

	/// Handed the totals of the oracle's events of each run that observes node records (`NodeRecordsOracleTally`), so a
	/// corpus can pin them: a new path that takes a root's code from records and skips the comparison moves a pin.
	@TaskLocal static var oracleTallyObserver: TaskLocalFunction<@Sendable (NodeRecordsOracleTally) -> Void>?

	/// Runs `body` counting the oracle's events (`NodeRecordsOracleObservation`), which a corpus pins. No tree is built to
	/// compare a root's records with, so a root taken from its records and never compared fails nothing: the value harness
	/// compares the generated code with 2.4.5's instead.
	private static func checkingOracleCoversEveryTakenRoot<Result>(_ body: () async throws -> Result) async rethrows -> Result {
		let events = NodeRecordsOracleEvents()
		let enclosingOracleObserver = NodeRecordsOracleObservation.observer
		let result = try await NodeRecordsOracleObservation.$observer.withValue(TaskLocalFunction { event in
			events.add(event)
			enclosingOracleObserver?(event)
		}) {
			try await body()
		}
		let tally = events.tally()
		oracleTallyObserver?(tally)
		// A read of many tests' layouts, such as a lift's, takes each test's totals from this file: one line per test, its
		// name, then the totals, then the roots taken and never compared.
		if let tallyReportPath = ProcessInfo.processInfo.environment["SAFEDI_ORACLE_TALLY_REPORT"] {
			append("\(Test.current?.name ?? "unknown test")\t\(tally.pinLine)\t\(tally.rootsTakenAndNeverCompared.joined(separator: ","))\n", toFileAt: tallyReportPath)
		}
		return result
	}

	/// The differences of `report` that fail its test, and the entries of the approved differences that account for the
	/// rest: none, since no root's text laid out from node records is compared with a tree's any more.
	static func outcome(of report: NodeRecordsReport) -> (differences: [String], approvedEntries: [Int]) {
		(report.differences, [])
	}

	/// Appends `line` to the file at `path` in one `write` to a descriptor opened for appending, so tests running in
	/// parallel, in this process or another, never interleave or lose each other's rows. A seek to the end and a write
	/// apart let two writers land at the same offset. Darwin keeps an appending write whole only up to `PIPE_BUF` (512
	/// bytes), so there a longer line is written under an exclusive lock of the file.
	private static func append(_ line: String, toFileAt path: String) {
		let descriptor = open(path, O_WRONLY | O_APPEND | O_CREAT, 0o644)
		guard descriptor >= 0 else { return }
		defer { close(descriptor) }
		let bytes = Array(line.utf8)
		#if canImport(Darwin)
			let locks = bytes.count > 512
			if locks {
				flock(descriptor, LOCK_EX)
			}
			defer {
				if locks {
					flock(descriptor, LOCK_UN)
				}
			}
		#endif
		_ = bytes.withUnsafeBytes { write(descriptor, $0.baseAddress, $0.count) }
	}
}

/// The totals of one run's oracle events (`NodeRecordsOracleObservation`): how often a root's code was taken from node
/// records, by path, how often it was compared, by what it was compared with, and how often it was exempt, by exemption,
/// with the roots taken with no exemption that no comparison with the walk met.
public struct NodeRecordsOracleTally: Sendable, Equatable {
	public var takenByPath = [NodeRecordsOracleObservation.TakenPath: Int]()
	public var comparedByKind = [NodeRecordsOracleObservation.ComparedAgainst: Int]()
	public var exemptByCase = [NodeRecordsOracleObservation.Exemption: Int]()
	public var rootsTakenAndNeverCompared = [String]()

	/// The totals of `events`. A root taken with no exemption owes a comparison with the walk; one with the
	/// world built whole compares records with records, so it pays nothing.
	public init(events: [NodeRecordsOracleObservation.Event]) {
		var rootsOwingComparison = Set<String>()
		var comparedRoots = Set<String>()
		for event in events {
			switch event {
			case let .taken(root, path, exemption):
				takenByPath[path, default: 0] += 1
				if let exemption {
					exemptByCase[exemption, default: 0] += 1
				} else {
					rootsOwingComparison.insert(root)
				}
			case let .compared(root, against):
				comparedByKind[against, default: 0] += 1
				switch against {
				case .walk:
					comparedRoots.insert(root)
				case .worldBuiltWhole:
					break
				}
			}
		}
		rootsTakenAndNeverCompared = rootsOwingComparison.subtracting(comparedRoots).sorted()
	}

	/// One line a corpus pins: every path, comparison and exemption with its count, in declaration order.
	public var pinLine: String {
		let taken = NodeRecordsOracleObservation.TakenPath.allCases.map { "\($0.rawValue)=\(takenByPath[$0, default: 0])" }
		let compared = NodeRecordsOracleObservation.ComparedAgainst.allCases.map { "\($0.rawValue)=\(comparedByKind[$0, default: 0])" }
		let exempt = NodeRecordsOracleObservation.Exemption.allCases.map { "\($0.rawValue)=\(exemptByCase[$0, default: 0])" }
		return "taken \(taken.joined(separator: " ")); compared \(compared.joined(separator: " ")); exempt \(exempt.joined(separator: " "))"
	}
}

/// The oracle's events of one run, in the order they arrived, which only their totals are read in.
/// The node records reports of runs of `generate` held until they return, each with the observer to hand it to
/// (`NodeRecordsChecks.handingOnReportsOnlyIfGenerateReturns`).
private final class HeldNodeRecordsReports: Sendable {
	// An `NSLock` rather than a `Mutex`, which needs macOS 15: this target compiles for the package’s `platforms`.
	private let lock = NSLock()
	nonisolated(unsafe) private var heldReports = [(report: NodeRecordsReport, observer: TaskLocalFunction<@Sendable (NodeRecordsReport) -> Void>)]()

	func add(_ report: NodeRecordsReport, for observer: TaskLocalFunction<@Sendable (NodeRecordsReport) -> Void>) {
		lock.withLock { heldReports.append((report, observer)) }
	}

	func add(_ other: HeldNodeRecordsReports) {
		let reports = other.lock.withLock { other.heldReports }
		lock.withLock { heldReports += reports }
	}

	/// Hands each held report to its observer, in the order they came.
	func handOn() {
		for (report, observer) in lock.withLock({ heldReports }) {
			observer(report)
		}
	}
}

private final class NodeRecordsOracleEvents: Sendable {
	// An `NSLock` rather than a `Mutex`, which needs macOS 15: this target compiles for the package’s `platforms`.
	private let lock = NSLock()
	nonisolated(unsafe) private var events = [NodeRecordsOracleObservation.Event]()

	func add(_ event: NodeRecordsOracleObservation.Event) {
		lock.withLock { events.append(event) }
	}

	func tally() -> NodeRecordsOracleTally {
		lock.withLock { NodeRecordsOracleTally(events: events) }
	}
}

