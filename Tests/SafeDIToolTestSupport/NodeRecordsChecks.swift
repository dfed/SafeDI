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
import Synchronization
import Testing
#if canImport(Glibc)
	import Glibc
#endif

/// Soundness rule 1 of node records: at every place of every production root they accept, node records' record of the
/// place's node equals the record the tree's place made (`NodeRecordsObservation`). Where `SAFEDI_NODE_RECORDS_REPORT`
/// names a file, each root's outcome is appended to it as a line: the test, the root, `laid out`, `accepted`, or the
/// refusal's kind, the count of differences, every refusal the world holds, `mock` for a mock's root, and the entries of the
/// approved differences that account for the root's differences (`outcome(of:approving:)`), which
/// `Scripts/node-records-approved-differences.py` tallies. Where `SAFEDI_NODE_RECORDS_LAY_OUT` is `1`, every production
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

	/// Whether a run lays out from node records every internal mock root they accept, as `laysOutRoots` says of
	/// production roots.
	/// A mode the test pins (`pinnedLaysOutMockRoots`) wins over the sweep's switch.
	static var laysOutMockRoots: Bool {
		pinnedLaysOutMockRoots ?? (NodeRecordsObservation.laysOutMockRoots || ProcessInfo.processInfo.environment["SAFEDI_NODE_RECORDS_LAY_OUT_MOCKS"] == "1")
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
		pinnedRecordsFilledCalls ?? (NodeRecordsObservation.recordsFilledCalls || ["1", "seamTrees"].contains(ProcessInfo.processInfo.environment["SAFEDI_NODE_RECORDS_FILLED_CALLS"]))
	}

	/// Whether node records make the records of filled calls in a seam's own tree too
	/// (`NodeRecordsObservation.recordsFilledCallsInSeamTrees`): a test said so, or `SAFEDI_NODE_RECORDS_FILLED_CALLS` is
	/// `seamTrees`, which turns on `recordsFilledCalls` as well.
	static var recordsFilledCallsInSeamTrees: Bool {
		NodeRecordsObservation.recordsFilledCallsInSeamTrees || ProcessInfo.processInfo.environment["SAFEDI_NODE_RECORDS_FILLED_CALLS"] == "seamTrees"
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

	/// Handed each comparison of a mock's whole text laid out from node records with the walk's, with what the approved
	/// mock differences judge of it, which no test's report observer is: a test whose subject is that the comparison runs.
	@TaskLocal static var wholeMockTextObserver: TaskLocalFunction<@Sendable (_ report: NodeRecordsReport, _ approvedEntries: [String], _ differences: [String]) -> Void>?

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
		let enclosingSeamCallObserver = SeamCallRecordObservation.observer
		// What the tree writes of each filled call's functions and closure arguments, and what node records spell of them,
		// compared once the body has run.
		// `Mutex` needs macOS 15, and this target compiles for the package's platforms, so the comparison runs only where it is
		// available, which every host that runs these tests is.
		let filledCalls: (any FilledCallTextsCollecting)? = if #available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *) {
			FilledCallTexts()
		} else {
			nil
		}
		// A seam call's record, as the engine is to spell it, must list what its text reads, binds and declares, and spell
		// the text's guard line and builder arguments.
		let seamCallObserver = TaskLocalFunction<@Sendable (SeamCallRecordObservation) -> Void> { call in
			if let boundNames = call.boundNames {
				for mismatch in HoleSiteRecordObservation.recordMismatches(text: call.text, readNames: call.readNames, boundNames: boundNames, keptFunctionNames: call.keptFunctionNames, place: "a seam call") {
					Issue.record(Comment(rawValue: mismatch))
				}
			}
			for (spelled, written) in zip(call.spelledFromRecord, call.written) where spelled != written {
				Issue.record(Comment(rawValue: "The record of a seam call spells `\(spelled)` where its text writes `\(written)`:\n\(call.text)"))
			}
			filledCalls?.addTree(call.written)
			if call.spelledFromRecord.count != call.written.count {
				Issue.record(Comment(rawValue: "The record of a seam call spells \(call.spelledFromRecord.count) statements and arguments where its text writes \(call.written.count):\n\(call.text)"))
			}
			enclosingSeamCallObserver?(call)
		}
		let enclosingDispatcherObserver = DispatcherRecordObservation.observer
		// A dispatcher's declaration, spelled from the call's records alone, must be the text the tree writes.
		let dispatcherObserver = TaskLocalFunction<@Sendable (DispatcherRecordObservation) -> Void> { dispatcher in
			filledCalls?.addTree([normalizedFilledCallText(dispatcher.text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init))])
			if dispatcher.spelledFromRecord != dispatcher.text {
				Issue.record(Comment(rawValue: "The records of a dispatcher spell\n\(dispatcher.spelledFromRecord)\nwhere the tree writes\n\(dispatcher.text)"))
			}
			enclosingDispatcherObserver?(dispatcher)
		}
		let enclosingFillObserver = FillSignatureObservation.observer
		// A fill's function, up to its tree, spelled from the fill's record alone, must be the text the tree writes.
		let fillObserver = TaskLocalFunction<@Sendable (FillSignatureObservation) -> Void> { fill in
			filledCalls?.addTree([normalizedFilledCallText(fill.written)])
			if fill.spelledFromRecord != fill.written {
				Issue.record(Comment(rawValue: "The record of a fill spells\n\(fill.spelledFromRecord.joined(separator: "\n"))\nwhere the tree writes\n\(fill.written.joined(separator: "\n"))"))
			}
			if fill.scopeParameterNameFromRecord != fill.writtenScopeParameterName {
				Issue.record(Comment(rawValue: "A fill’s record names its scope parameter `\(fill.scopeParameterNameFromRecord)` where the tree names it `\(fill.writtenScopeParameterName)`:\n\(fill.written.joined(separator: "\n"))"))
			}
			enclosingFillObserver?(fill)
		}
		let enclosingDecisionsObserver = FillEmissionDecisionsObservation.observer
		// A root's seam call decides which of its fills and dispatchers are `@Sendable`, held in place, or root functions from
		// their records alone as the tree decides them.
		let decisionsObserver = TaskLocalFunction<@Sendable (FillEmissionDecisionsObservation) -> Void> { decisions in
			if let decisionsReportPath = ProcessInfo.processInfo.environment["SAFEDI_FILL_DECISIONS_REPORT"] {
				append("\(testName)\t\(decisions.fromRecords == decisions.tree ? "agree" : "differ")\t\(decisions.tree.replacingOccurrences(of: "\n", with: " | "))\n", toFileAt: decisionsReportPath)
			}
			if decisions.fromRecords != decisions.tree {
				Issue.record(Comment(rawValue: "The records of a seam call's fills and dispatchers decide\n\(decisions.fromRecords)\nwhere the tree decides\n\(decisions.tree)"))
			}
			enclosingDecisionsObserver?(decisions)
		}
		let enclosingFillFactsObserver = FillFactsObservation.observer
		// Each fill of a root's seam call no fill encloses binds, takes and reads, as node records make its facts from the
		// world, what the tree builds it with.
		let fillFactsObserver = TaskLocalFunction<@Sendable (FillFactsObservation) -> Void> { facts in
			if let fillFactsReportPath = ProcessInfo.processInfo.environment["SAFEDI_FILL_FACTS_REPORT"] {
				let agreeing = facts.fromRecords.filter { facts.tree[$0.key] == $0.value }.count
				append("\(testName)\t\(facts.root)\t\(agreeing)/\(facts.fromRecords.count)\t\(facts.refusals.joined(separator: ","))\n", toFileAt: fillFactsReportPath)
			}
			for (key, projection) in facts.fromRecords.sorted(by: { $0.key < $1.key }) where facts.tree[key] != projection {
				Issue.record(Comment(rawValue: "Root \(facts.root)’s fill \(key) has the facts\n\(projection)\nfrom node records where the tree builds it with\n\(facts.tree[key] ?? "no fill")"))
			}
			if facts.refusals.isEmpty {
				for key in facts.tree.keys.sorted() where facts.fromRecords[key] == nil {
					Issue.record(Comment(rawValue: "Root \(facts.root)’s fill \(key) has no facts from node records"))
				}
			}
			enclosingFillFactsObserver?(facts)
		}
		let enclosingNamesObserver = FillNamesObservation.observer
		// A call's names for its fills' and dispatchers' functions, made from its records alone, must be the names it claims.
		let namesObserver = TaskLocalFunction<@Sendable (FillNamesObservation) -> Void> { names in
			if names.fromRecords != names.claimed {
				Issue.record(Comment(rawValue: "A call’s records name its fills and dispatchers \(names.fromRecords) where the call claims \(names.claimed)"))
			}
			enclosingNamesObserver?(names)
		}
		let enclosingFilledCallObserver = FilledCallRecordsObservation.observer
		let filledCallObserver = TaskLocalFunction<@Sendable (FilledCallRecordsObservation) -> Void> { records in
			filledCalls?.addRecords(records)
			enclosingFilledCallObserver?(records)
		}
		let enclosingLevelFunctionObserver = LevelFunctionRecordsObservation.observer
		// The level functions node records make of a mock world's call of another module's public mock, each among those the
		// tree records.
		let levelFunctions = LevelFunctionTexts()
		let levelFunctionObserver = TaskLocalFunction<@Sendable (LevelFunctionRecordsObservation) -> Void> { records in
			levelFunctions.add(records)
			enclosingLevelFunctionObserver?(records)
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
		let result = try await LevelFunctionRecordsObservation.$observer.withValue(levelFunctionObserver) { try await FilledCallRecordsObservation.$observer.withValue(filledCallObserver) {
			try await checkingFills(seamCallObserver: seamCallObserver, dispatcherObserver: dispatcherObserver, fillObserver: fillObserver, decisionsObserver: decisionsObserver, fillFactsObserver: fillFactsObserver, namesObserver: namesObserver) {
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
		} }
		for mismatch in levelFunctions.mismatches() {
			Issue.record(Comment(rawValue: mismatch))
		}
		if let levelFunctionsReportPath = ProcessInfo.processInfo.environment["SAFEDI_LEVEL_FUNCTIONS_REPORT"] {
			append("\(testName)\t\(levelFunctions.summary)\n", toFileAt: levelFunctionsReportPath)
		}
		// Each function and closure argument node records spell of a root's filled call is one the tree writes.
		for mismatch in filledCalls?.mismatches() ?? [] {
			Issue.record(Comment(rawValue: mismatch))
		}
		if let filledCalls, let filledCallsReportPath = ProcessInfo.processInfo.environment["SAFEDI_FILLED_CALLS_REPORT"] {
			append("\(testName)\t\(filledCalls.summary)\n", toFileAt: filledCallsReportPath)
		}
		return result
	}

	private static func checkingFills<Result>(
		seamCallObserver: TaskLocalFunction<@Sendable (SeamCallRecordObservation) -> Void>,
		dispatcherObserver: TaskLocalFunction<@Sendable (DispatcherRecordObservation) -> Void>,
		fillObserver: TaskLocalFunction<@Sendable (FillSignatureObservation) -> Void>,
		decisionsObserver: TaskLocalFunction<@Sendable (FillEmissionDecisionsObservation) -> Void>,
		fillFactsObserver: TaskLocalFunction<@Sendable (FillFactsObservation) -> Void>,
		namesObserver: TaskLocalFunction<@Sendable (FillNamesObservation) -> Void>,
		_ body: () async throws -> Result,
	) async rethrows -> Result {
		try await FillFactsObservation.$observer.withValue(fillFactsObserver) {
			try await SeamCallRecordObservation.$observer.withValue(seamCallObserver) {
				try await DispatcherRecordObservation.$observer.withValue(dispatcherObserver) {
					try await FillSignatureObservation.$observer.withValue(fillObserver) {
						try await FillEmissionDecisionsObservation.$observer.withValue(decisionsObserver) {
							try await FillNamesObservation.$observer.withValue(namesObserver) {
								try await body()
							}
						}
					}
				}
			}
		}
	}

	private static func checkingNodeRecords<Result>(laysOutRoots: Bool, laysOutMockRoots: Bool, reportPath: String?, testName: String, enclosingObserver: TaskLocalFunction<@Sendable (NodeRecordsReport) -> Void>?, _ body: () async throws -> Result) async rethrows -> Result {
		let wholeMockTextObserver = wholeMockTextObserver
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

	private static func checkingObservedNodeRecords<Result>(laysOutRoots: Bool, laysOutMockRoots: Bool, reportPath: String?, testName: String, enclosingObserver: TaskLocalFunction<@Sendable (NodeRecordsReport) -> Void>?, _ body: () async throws -> Result) async rethrows -> Result {
		let recordsFilledCalls = Self.recordsFilledCalls
		let recordsFilledCallsInSeamTrees = Self.recordsFilledCallsInSeamTrees
		let placesDraftReportPath = ProcessInfo.processInfo.environment["SAFEDI_PLACES_DRAFT_REPORT"]
		return try await NodeRecordsObservation.$laysOutRoots.withValue(laysOutRoots) {
			try await NodeRecordsObservation.$laysOutMockRoots.withValue(laysOutMockRoots) {
				try await NodeRecordsObservation.$recordsFilledCalls.withValue(recordsFilledCalls) {
					try await NodeRecordsObservation.$recordsFilledCallsInSeamTrees.withValue(recordsFilledCallsInSeamTrees) {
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
								let outcome = Self.outcomeJudgingMockText(of: report)
								for difference in outcome.differences {
									let kind = if difference.contains(": holdsCall is ") {
										"holdsCall"
									} else {
										"other"
									}
									CheckKnownIssues.judge(report.root, of: .nodeRecords, kind: kind, fails: true, Comment(rawValue: "Node records differ from the tree’s records of root \(report.root): \(difference)"))
								}
								if let reportPath {
									let state = report.comparesWholeMockText ? "whole text" : report.isLaidOutFromNodeRecords ? "laid out" : report.refusal ?? "accepted"
									append("\(testName)\t\(report.root)\t\(state)\t\(outcome.differences.count)\t\(report.everyRefusal.joined(separator: ","))\t\(report.isMockRoot ? "mock" : "")\t\(outcome.approvedEntries.joined(separator: ","))\n", toFileAt: reportPath)
								}
								// A test reads its roots' reports, of which the comparison of a mock's whole text is not one.
								if !report.comparesWholeMockText {
									enclosingObserver?(report)
								} else {
									wholeMockTextObserver?(report, outcome.approvedEntries, outcome.differences)
								}
							}) {
								try await checkingOracleCoversEveryTakenRoot(body)
							}
						}
					}
				}
			}
		}
	}

	/// Handed the totals of the oracle's events of each run that observes node records (`NodeRecordsOracleTally`), so a
	/// corpus can pin them: a new path that takes a root's code from records and skips the comparison moves a pin.
	@TaskLocal static var oracleTallyObserver: TaskLocalFunction<@Sendable (NodeRecordsOracleTally) -> Void>?

	/// Runs `body` counting the oracle's events (`NodeRecordsOracleObservation`), and fails the test for each root taken from
	/// node records with no exemption that no comparison with the walk or the tree met: a comparison that reports only
	/// differences cannot tell that root from one compared and equal.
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
		for root in tally.rootsTakenAndNeverCompared {
			Issue.record(Comment(rawValue: "Root \(root)’s code was taken from node records with no exemption, and no comparison with the walk or the tree met it"))
		}
		oracleTallyObserver?(tally)
		// A read of many tests' layouts, such as a lift's, takes each test's totals from this file: one line per test, its
		// name, then the totals, then the roots taken and never compared.
		if let tallyReportPath = ProcessInfo.processInfo.environment["SAFEDI_ORACLE_TALLY_REPORT"] {
			append("\(Test.current?.name ?? "unknown test")\t\(tally.pinLine)\t\(tally.rootsTakenAndNeverCompared.joined(separator: ","))\n", toFileAt: tallyReportPath)
		}
		return result
	}

	/// Whether `env` finds python3, asked once a process. Without it `env` exits with its own message for every mock’s
	/// text, which reads as a difference of each mock; with this, each such test fails with one line that names the cause.
	private static let findsPython3: Bool = {
		let process = Process()
		process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
		process.arguments = ["python3", "-c", "pass"]
		process.standardOutput = FileHandle.nullDevice
		process.standardError = FileHandle.nullDevice
		do {
			try process.run()
		} catch {
			return false
		}
		process.waitUntilExit()
		return process.terminationStatus == 0
	}()

	/// `outcome(of:)`, with the entries named as text, except for a mock root's whole text laid out from its records
	/// (`DependencyTreeGenerator.reportMockTextDifferences`): that text either equals the walk's, or equals it once the
	/// approved mock differences are rewritten out of it by `Scripts/node-records-mock-approved-differences.py`, whose
	/// entries then account for every difference. Otherwise each difference fails, and so does the first line the
	/// rewritten texts differ on.
	static func outcomeJudgingMockText(of report: NodeRecordsReport) -> (differences: [String], approvedEntries: [String]) {
		guard report.comparesWholeMockText, let texts = report.comparedTexts else {
			let outcome = outcome(of: report)
			return (outcome.differences, outcome.approvedEntries.map(String.init))
		}
		// A function that takes overrides reads them: a function shared by several bodies that drops the override one of
		// them hands it builds what that body's override says not to (the lead's rule of 12-01 10:40Z).
		let unreadOverrides = functionsNotReadingTheirOverrides(in: texts.nodeRecords)
		guard unreadOverrides.isEmpty else {
			return (report.differences + unreadOverrides.map { "\($0) declares \(ReservedName.mockOverridesParameterName) and never reads it" }, [])
		}
		guard findsPython3 else {
			return (report.differences + ["python3 not found: Scripts/node-records-mock-approved-differences.py judges a mock’s text, so install python3"], [])
		}
		let directory = TestTemporaryDirectory.uniquePath(prefix: "safedi-mock-text-")
		defer { try? FileManager.default.removeItem(at: directory) }
		let recordsFile = directory.appendingPathComponent("records.swift")
		let walkFile = directory.appendingPathComponent("walk.swift")
		let process = Process()
		let output = Pipe()
		let compared = report.homesToRestore.map { homesRestored(in: texts, of: report.root, by: $0) } ?? texts
		// A root whose homes put back read as its walk's text holds no difference to approve.
		guard compared.nodeRecords != compared.tree else { return ([], []) }
		do {
			try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
			try compared.nodeRecords.write(to: recordsFile, atomically: true, encoding: .utf8)
			try compared.tree.write(to: walkFile, atomically: true, encoding: .utf8)
			process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
			process.arguments = ["python3", mockApprovedDifferencesScript.path, recordsFile.path, walkFile.path]
			process.standardOutput = output
			process.standardError = output
			try process.run()
		} catch {
			return (report.differences + ["the approved mock differences could not be judged: \(error)"], [])
		}
		let printed = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
		process.waitUntilExit()
		let approvedPrefix = "equal after rewrite (entries: "
		guard process.terminationStatus == 0, printed.hasPrefix(approvedPrefix), printed.hasSuffix(")") else {
			return (report.differences + ["after the approved mock differences: \(printed)"], [])
		}
		let entries = printed.dropFirst(approvedPrefix.count).dropLast()
		return ([], entries == "none" ? [] : entries.components(separatedBy: ", "))
	}

	/// The functions of `text`, a mock's, that declare a parameter of overrides their body never reads, by name, in order.
	static func functionsNotReadingTheirOverrides(in text: String) -> [String] {
		let lines = text.components(separatedBy: "\n")
		let parameter = ReservedName.mockOverridesParameterName
		var unread = [String]()
		for (index, line) in lines.enumerated() {
			guard let match = functionTakingOverrides.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
			      let indentRange = Range(match.range(at: 1), in: line),
			      let nameRange = Range(match.range(at: 2), in: line),
			      let end = lines[(index + 1)...].firstIndex(of: line[indentRange] + "}")
			else { continue }
			let reads = expression(#"(?<![\w.])"# + parameter + #"(?![\w:])"#)
			if !lines[(index + 1)..<end].contains(where: { matches(reads, $0) }) {
				unread.append(String(line[nameRange]))
			}
		}
		return unread
	}

	private static let functionTakingOverrides = expression(#"^( *)(?:@Sendable )?(?:nonisolated )?func (\w+)\((?:.*, )?"# + ReservedName.mockOverridesParameterName + #": .*\) -> .+ \{$"#)

	/// `texts` of `root`, a mock root whose text laid out from node records calls homes, with each home put back as the local
	/// function the walk declares (`GraphFuzzerRestoredHomes`), both read as the fuzzer compares two runs' mocks. A text
	/// whose claims do not fit keeps its home calls, which differ from the walk's text.
	static func homesRestored(in texts: NodeRecordsComparedTexts, of root: String, by homes: NodeRecordsHomesToRestore) -> NodeRecordsComparedTexts {
		var files = ["root": texts.nodeRecords]
		for (index, declaration) in homes.homeDeclarations.enumerated() {
			files["home\(index)"] = declaration
		}
		let restored = GraphFuzzerRestoredHomes.restoring(files, claimsByType: homes.claims.map { [root: $0] } ?? [:])
		let walk = GraphFuzzerRestoredHomes.restoring(["root": texts.tree], claimsByType: [:])
		return NodeRecordsComparedTexts(tree: comparableWithHomesRestored(walk["root"] ?? texts.tree), nodeRecords: comparableWithHomesRestored(restored["root"] ?? texts.nodeRecords))
	}

	/// `text` as a root's text with its homes put back is compared with its walk's: each local function declared inside
	/// another moved out, at its indentation, but one that reads the overrides the function around it is handed, and each
	/// body's local functions in the order of their text (their names first) before its statements, the script that
	/// approves differences laying out what it rewrites the same way (`comparable_as_walk`), where a home's functions
	/// are put back side by side in the `mock()` that calls it while the walk declares each inside
	/// the one function that calls it; no function marked `@Sendable nonisolated`, which a home's function is wherever a
	/// caller needs it; a parameter every call hands one value read in place of that value, as the walk's function
	/// captures what a home's function is handed; a wrapper (an instantiator, erased or not, or a
	/// `LazilyInstantiated`) that only calls such a function handed it; and each local a function reads its
	/// configuration into read in place (`configurationLocalsReadInPlace`). Where each function is declared, and how it
	/// reaches a value, changes no value, which the value oracles compare.
	static func comparableWithHomesRestored(_ text: String) -> String {
		var joined = hoisted(configurationLocalsReadInPlace(text).components(separatedBy: "\n")[...], indentation: 8).flatMap(\.self).joined(separator: "\n")
		joined = joined.replacingOccurrences(of: "\n        @Sendable nonisolated func ", with: "\n        func ")
		var copied = false
		while let handed = parameterHandedOneValue(in: joined) ?? copiedIntoEachCaller(in: joined) {
			joined = handed
			copied = true
		}
		// The copies sit where their calls are; hoisted again, they read as the walk's functions hoisted once.
		if copied {
			joined = hoisted(joined.components(separatedBy: "\n")[...], indentation: 8).flatMap(\.self).joined(separator: "\n")
		}
		while let moved = movedIntoItsOneCaller(in: joined) {
			joined = moved
		}
		joined = zeroArgumentInstantiator.stringByReplacingMatches(in: joined, range: NSRange(location: 0, length: (joined as NSString).length), withTemplate: "$1($2)")
		// Each body's local functions, in the order of their text, before its statements.
		var lines = [String]()
		var functions = [[String]]()
		var statements = [String]()
		for part in hoisted(joined.components(separatedBy: "\n")[...], indentation: 8) {
			if part.count > 1 {
				functions.append(part)
			} else if part[0].hasPrefix("        ") {
				statements += part
			} else {
				lines += functions.sorted { $0.joined(separator: "\n") < $1.joined(separator: "\n") }.flatMap(\.self) + statements + part
				functions = []
				statements = []
			}
		}
		lines += functions.sorted { $0.joined(separator: "\n") < $1.joined(separator: "\n") }.flatMap(\.self) + statements
		return lines.joined(separator: "\n")
	}

	/// `text` with one function of the mock's body copied to each of its calls, `nil` where there is none: a function whose
	/// calls hand it other values, or that takes a configuration (`safeDIOverrides`). Each copy is declared just before the
	/// statement that calls it, in the innermost function around the call or in the body, as the walk declares a function
	/// before the statement that first uses it, and reads what its call hands, a name or a read of one, in place of that
	/// parameter; the call then hands nothing for it, and a parameter handed anything else stays. Where one function calls
	/// it more than once, each copy takes the name of the binding its call builds (`let t3Builder = Instantiator<T3> {
	/// __safeDI_lazyT3(…) }` calls `__safeDI_t3Builder`), as the walk names a property's function. Refused, so left as it
	/// is: a function that calls itself; two calls in the body itself, which the reader copies; a call that hands the
	/// parameters otherwise than in order, or more than once on a line; two copies in one function without two names; a
	/// copy that would read a name that a function around its call takes or binds before it; a value whose first name a
	/// closure around the call takes; and a read of a configuration a function around the call takes, which waits until
	/// that function is copied or handed one configuration itself.
	private static func copiedIntoEachCaller(in text: String) -> String? {
		let lines = text.components(separatedBy: "\n")
		let ranges = functionRanges(in: lines, within: lines.indices)
		let topLevel = ranges.filter { lines[$0.lowerBound].prefix { $0 == " " }.count == 8 }
		functions: for function in topLevel {
			let line = lines[function.lowerBound]
			guard let header = localFunctionWithParameters.firstMatch(in: line, range: NSRange(location: 0, length: (line as NSString).length)) else { continue }
			let name = (line as NSString).substring(with: header.range(at: 2))
			let parameters = topLevelParts(of: (line as NSString).substring(with: header.range(at: 3)))
			let labels = parameters.map { String($0.prefix { $0 != ":" }) }
			let body = Array(lines[(function.lowerBound + 1)..<function.upperBound])
			guard !body.contains(where: { calls(name, in: $0) }) else { continue }
			// Each call: the innermost function around it (nil for the body) and the value it hands each label.
			var handed = [(caller: ClosedRange<Int>?, line: Int, arguments: [String], values: [String?])]()
			var fits = true
			for index in lines.indices where !function.contains(index) && calls(name, in: lines[index]) {
				let argumentLists = argumentLists(ofCallsOf: name, in: lines[index])
				guard argumentLists.count == 1, argumentLists[0].count == labels.count, zip(labels, argumentLists[0]).allSatisfy({ $1.hasPrefix($0 + ": ") }) else {
					fits = false
					break
				}
				let values = zip(labels, argumentLists[0]).map { label, argument -> String? in
					let value = String(argument.dropFirst(label.count + 2))
					return matches(nameOrRead, value) ? value : nil
				}
				let caller = ranges.filter { $0.contains(index) }.max { $0.lowerBound < $1.lowerBound }
				handed.append((caller, index, argumentLists[0], values))
			}
			// Two calls in the body itself are left to the reader, which places a copy at each.
			guard fits, !handed.isEmpty, handed.allSatisfy({ $0.values.contains { $0 != nil } }), handed.count(where: { $0.caller == nil }) < 2 else { continue }
			let takesConfiguration = labels.contains("safeDIOverrides")
			let differ = Set(handed.map { $0.values.map { $0 ?? "" } }).count > 1
			guard differ || takesConfiguration else { continue }
			// The names the function reads that it does not bind or take.
			let ownNames = Set(body.compactMap { firstGroup(of: bindingName, in: $0) })
			let readNames = Set(body.flatMap { line in readName.matches(in: line, range: NSRange(location: 0, length: (line as NSString).length)).map { (line as NSString).substring(with: $0.range) } }).subtracting(ownNames).subtracting(labels)
			// The names bound around a call, from the body down to it: each function's parameters, and its bindings before
			// the call (for the body, those at its level).
			func boundAround(_ call: (caller: ClosedRange<Int>?, line: Int, arguments: [String], values: [String?])) -> (parameters: Set<String>, bindings: Set<String>, closureParameters: Set<String>) {
				var bound: (parameters: Set<String>, bindings: Set<String>, closureParameters: Set<String>) = ([], [], [])
				for around in ranges where around.contains(call.line) && around != function {
					bound.parameters.formUnion(topLevelParts(of: firstGroup(of: parameterList, in: lines[around.lowerBound]) ?? "").map { String($0.prefix { $0 != ":" }) })
					bound.bindings.formUnion(lines[(around.lowerBound + 1)..<call.line].compactMap { firstGroup(of: bindingName, in: $0) })
					bound.closureParameters.formUnion(lines[(around.lowerBound + 1)...call.line].flatMap { closureParameterNames(in: $0) })
				}
				return bound
			}
			var named = [Int: String]()
			var refused = false
			for call in handed {
				let bound = boundAround(call)
				let valueRoots = call.values.compactMap { $0.map { String($0.prefix { $0 != "." }) } }
				// The copy, first in the function around the call, sees what the function sees, but no closure's
				// parameter; a read of the configuration a function around takes waits until that function is copied or
				// handed one configuration, as `parameterHandedOneValue(in:)` waits.
				guard readNames.isDisjoint(with: bound.parameters.union(bound.bindings).union(bound.closureParameters)), bound.closureParameters.isDisjoint(with: valueRoots), !(valueRoots.contains("safeDIOverrides") && bound.parameters.contains("safeDIOverrides")) else {
					refused = true
					break
				}
				let together = handed.filter { $0.caller == call.caller }
				if together.count == 1 {
					named[call.line] = name
				} else if let label = bindingLabel(ofCallAt: call.line, in: lines) {
					named[call.line] = "__safeDI_" + label
				} else {
					refused = true
					break
				}
			}
			guard !refused else { continue }
			// Two copies in one place need two names, and a copy's name is no other function's of that place.
			let places = Dictionary(grouping: handed, by: { $0.caller?.lowerBound ?? -1 })
			guard places.values.allSatisfy({ calls in Set(calls.map { named[$0.line]! }).count == calls.count }) else { continue }
			let redeclaring = Dictionary(labels.map { ($0, functionsDeclaringParameter($0, in: lines, within: (function.lowerBound + 1)..<function.upperBound)) }, uniquingKeysWith: { first, _ in first })
			// Each copy is declared just before the statement that calls it, as the walk declares a function before the
			// statement that first uses it: a wrapper's `let x = W<T> {` on the line before, or the call's own line.
			func statement(of call: (caller: ClosedRange<Int>?, line: Int, arguments: [String], values: [String?])) -> Int {
				let indentation = lines[call.line].prefix { $0 == " " }.count
				let above = call.line - 1
				return lines[above].hasSuffix(" {") && lines[above].prefix(while: { $0 == " " }).count == indentation - 4 && firstGroup(of: bindingName, in: lines[above]) != nil ? above : call.line
			}
			var copiesByStatement = [Int: [String]]()
			var result = [String]()
			for call in handed.sorted(by: { $0.line < $1.line }) {
				let copyName = named[call.line]!
				let indentation = String(repeating: " ", count: lines[statement(of: call)].prefix { $0 == " " }.count - 8)
				let kept = zip(parameters, call.values).filter { $1 == nil }.map(\.0)
				var copyHeader = (line as NSString).replacingCharacters(in: header.range(at: 3), with: kept.joined(separator: ", "))
				copyHeader = copyHeader.replacingOccurrences(of: "func \(name)(", with: "func \(copyName)(")
				var copy = [indentation + copyHeader]
				for (offset, bodyLine) in (body + [lines[function.upperBound]]).enumerated() {
					var substituted = bodyLine
					// A function beneath that takes a parameter of the label reads its own.
					for case let (label, value?) in zip(labels, call.values) where !(redeclaring[label] ?? []).contains(where: { $0.contains(function.lowerBound + 1 + offset) }) {
						let parameterName = expression("(?<![\\w.])\(NSRegularExpression.escapedPattern(for: label))(?![\\w:])")
						substituted = parameterName.stringByReplacingMatches(in: substituted, range: NSRange(location: 0, length: (substituted as NSString).length), withTemplate: NSRegularExpression.escapedTemplate(for: value))
					}
					copy.append(indentation + substituted)
				}
				copiesByStatement[statement(of: call), default: []] += copy
			}
			for (index, line) in lines.enumerated() where !function.contains(index) {
				result += copiesByStatement[index] ?? []
				if let call = handed.first(where: { $0.line == index }) {
					let original = name + "(" + call.arguments.joined(separator: ", ") + ")"
					let replaced = named[index]! + "(" + zip(call.arguments, call.values).filter { $1 == nil }.map(\.0).joined(separator: ", ") + ")"
					guard line.contains(original) else { continue functions }
					result.append(line.replacingOccurrences(of: original, with: replaced))
				} else {
					result.append(line)
				}
			}
			return result.joined(separator: "\n")
		}
		return nil
	}

	/// The name of the binding a call on `lines[index]` builds: `let x = …` on its line, or a wrapper's `let x = W<T> {`
	/// on the line before, whose closure the call is.
	private static func bindingLabel(ofCallAt index: Int, in lines: [String]) -> String? {
		if let label = firstGroup(of: bindingName, in: lines[index]) {
			label
		} else if index > 0, lines[index - 1].hasSuffix(" {"), let label = firstGroup(of: bindingName, in: lines[index - 1]) {
			label
		} else {
			nil
		}
	}

	/// The names a closure on `line` takes, `{ a, b in`.
	private static func closureParameterNames(in line: String) -> [String] {
		closureParameters.matches(in: line, range: NSRange(location: 0, length: (line as NSString).length)).flatMap { match in
			(line as NSString).substring(with: match.range(at: 1)).components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }
		}
	}

	/// `text` with one function of the mock's body that another function of the body declares again moved into the one
	/// function that calls it, first there, `nil` where there is none: the walk declares the first of one name's copies in
	/// the body and each later one in the function that calls it, which `copiedIntoEachCaller(in:)` copies into each.
	private static func movedIntoItsOneCaller(in text: String) -> String? {
		var lines = text.components(separatedBy: "\n")
		let ranges = functionRanges(in: lines, within: lines.indices)
		let topLevel = ranges.filter { lines[$0.lowerBound].prefix { $0 == " " }.count == 8 }
		for function in topLevel {
			guard let name = functionName(of: lines[function.lowerBound], indentation: 8) else { continue }
			// The functions of the body that declare another of the name: a call there calls theirs.
			let shadowing = topLevel.filter { other in other != function && ranges.contains { other.contains($0.lowerBound) && $0.lowerBound != other.lowerBound && functionName(of: lines[$0.lowerBound], indentation: lines[$0.lowerBound].prefix { $0 == " " }.count) == name } }
			guard !shadowing.isEmpty else { continue }
			let callLines = lines.indices.filter { index in !function.contains(index) && !shadowing.contains { $0.contains(index) } && calls(name, in: lines[index]) }
			guard let caller = topLevel.first(where: { $0.contains(callLines.first ?? -1) }), caller != function, callLines.allSatisfy({ caller.contains($0) }) else { continue }
			let moved = lines[function].map { "    " + $0 }
			lines.insert(contentsOf: moved, at: caller.lowerBound + 1)
			lines.removeSubrange(caller.lowerBound < function.lowerBound ? (function.lowerBound + moved.count)...(function.upperBound + moved.count) : function)
			return lines.joined(separator: "\n")
		}
		return nil
	}

	/// `text` with each local a function reads its whole configuration into (`let __safeDI_<function>__overrides =
	/// safeDIOverrides.<label>…`, `SendableOverrideExtractor`'s `configurationPath`) removed, and each read of it in the rest
	/// of its block spelled as the configuration's path: the walk reads an actor's argument's configuration into that local
	/// before the functions declared inside read it, at the indentation of the function that declares them, where the
	/// records hand each function its configuration's path, and hoisting moves the functions out of the local's block.
	/// Which name holds a configuration changes no value, which the value oracles compare.
	private static func configurationLocalsReadInPlace(_ text: String) -> String {
		var lines = text.components(separatedBy: "\n")
		var index = 0
		while index < lines.count {
			if let local = configurationLocal.firstMatch(in: lines[index], range: NSRange(location: 0, length: (lines[index] as NSString).length)) {
				let line = lines[index] as NSString
				let indentation = line.substring(with: local.range(at: 1)).count
				let name = expression("(?<!\\w)\(NSRegularExpression.escapedPattern(for: line.substring(with: local.range(at: 2))))(?!\\w)")
				let path = NSRegularExpression.escapedTemplate(for: line.substring(with: local.range(at: 3)))
				lines.remove(at: index)
				let end = lines[index...].firstIndex { !$0.isEmpty && $0.prefix { $0 == " " }.count < indentation } ?? lines.endIndex
				for inner in index..<end {
					lines[inner] = name.stringByReplacingMatches(in: lines[inner], range: NSRange(location: 0, length: (lines[inner] as NSString).length), withTemplate: path)
				}
			} else {
				index += 1
			}
		}
		return lines.joined(separator: "\n")
	}

	/// `text` with one parameter of a local function that every call of it hands one value, a name or a read of one,
	/// removed: its body reads that value in its place, and its calls hand nothing for it. `nil` where there is none. A
	/// function is looked up as Swift looks it up: its calls are those in the block that declares it, outside any function
	/// there that declares another of its name; and its body reads the value only outside functions that declare a
	/// parameter of the same name.
	private static func parameterHandedOneValue(in text: String) -> String? {
		var lines = text.components(separatedBy: "\n")
		for (start, line) in lines.enumerated() {
			guard let header = localFunctionWithParameters.firstMatch(in: line, range: NSRange(location: 0, length: (line as NSString).length)) else { continue }
			let indent = (line as NSString).substring(with: header.range(at: 1))
			guard let end = lines[(start + 1)...].firstIndex(of: indent + "}") else { continue }
			let name = (line as NSString).substring(with: header.range(at: 2))
			let parameters = topLevelParts(of: (line as NSString).substring(with: header.range(at: 3)))
			// The block that declares the function: the whole text for a function of a `mock()`'s body, else the body of
			// the function around it.
			var block = lines.indices
			if indent.count > 8 {
				// The nearest line before it at one level further out is the header of the function around it.
				let outerIndent = String(indent.dropLast(4))
				guard let outerStart = lines[..<start].lastIndex(where: { $0.hasPrefix(outerIndent) && !$0.hasPrefix(indent) && !$0.isEmpty }), functionName(of: lines[outerStart], indentation: outerIndent.count) != nil, let outerEnd = lines[(start + 1)...].firstIndex(of: outerIndent + "}") else { continue }
				block = (outerStart + 1)..<outerEnd
			}
			let shadows = shadowingFunctions(of: name, in: lines, within: block)
			let visible = block.filter { index in
				!(start...end).contains(index) && !shadows.contains { $0.contains(index) }
			}
			let outside = visible.map { lines[$0] }.joined(separator: "\n")
			for (index, parameter) in parameters.enumerated() {
				let label = String(parameter.prefix { $0 != ":" })
				let handed = Set(argumentLists(ofCallsOf: name, in: outside).map { arguments in arguments.first { $0.hasPrefix(label + ": ") } })
				guard handed.count == 1, let argument = handed.first ?? nil else { continue }
				let value = String(argument.dropFirst(label.count + 2))
				guard matches(nameOrRead, value), !isParameterOfFunctionCalling(name, root: String(value.prefix { $0 != "." }), in: lines, at: visible) else { continue }
				var kept = parameters
				kept.remove(at: index)
				lines[start] = (line as NSString).replacingCharacters(in: header.range(at: 3), with: kept.joined(separator: ", "))
				let parameterName = expression("(?<![\\w.])\(NSRegularExpression.escapedPattern(for: label))(?![\\w:])")
				let redeclaring = functionsDeclaringParameter(label, in: lines, within: (start + 1)..<end)
				for inner in (start + 1)..<end where !redeclaring.contains(where: { $0.contains(inner) }) {
					lines[inner] = parameterName.stringByReplacingMatches(in: lines[inner], range: NSRange(location: 0, length: (lines[inner] as NSString).length), withTemplate: NSRegularExpression.escapedTemplate(for: value))
				}
				let escapedName = NSRegularExpression.escapedPattern(for: name)
				let escapedArgument = NSRegularExpression.escapedPattern(for: argument)
				let handedArguments = [
					(expression("(\\b\(escapedName)\\()\(escapedArgument)(?=[,)])(?:, )?"), "$1"),
					(expression("(\\b\(escapedName)\\((?:[^()]|\\([^()]*\\))*?), \(escapedArgument)(?=[,)])"), "$1"),
				]
				// A call of the function inside its own body hands the value, the parameter it now reads in its place, too.
				for other in visible + Array((start + 1)..<end) {
					for (handedArgument, template) in handedArguments {
						lines[other] = handedArgument.stringByReplacingMatches(in: lines[other], range: NSRange(location: 0, length: (lines[other] as NSString).length), withTemplate: template)
					}
				}
				return lines.joined(separator: "\n")
			}
		}
		return nil
	}

	/// The lines of each function in `block`, beneath its top level, that declares a function named `name`, header to
	/// closing brace: a call of `name` there calls that function.
	private static func shadowingFunctions(of name: String, in lines: [String], within block: Range<Int>) -> [ClosedRange<Int>] {
		functionRanges(in: lines, within: block).filter { range in
			lines[(range.lowerBound + 1)..<range.upperBound].contains { functionName(of: $0, indentation: $0.prefix { $0 == " " }.count) == name }
		}
	}

	/// The lines of each function in `block` that declares a parameter labeled `label`, header to closing brace: the
	/// label names that parameter there.
	private static func functionsDeclaringParameter(_ label: String, in lines: [String], within block: Range<Int>) -> [ClosedRange<Int>] {
		functionRanges(in: lines, within: block).filter { range in
			guard let header = localFunctionWithParameters.firstMatch(in: lines[range.lowerBound], range: NSRange(location: 0, length: (lines[range.lowerBound] as NSString).length)) else { return false }
			return topLevelParts(of: (lines[range.lowerBound] as NSString).substring(with: header.range(at: 3))).contains { $0.hasPrefix(label + ": ") }
		}
	}

	/// The lines of each local function in `block`, at any depth, header to closing brace.
	private static func functionRanges(in lines: [String], within block: Range<Int>) -> [ClosedRange<Int>] {
		block.compactMap { start in
			let indentation = lines[start].prefix { $0 == " " }.count
			guard functionName(of: lines[start], indentation: indentation) != nil, lines[start].hasSuffix("{"), let end = lines[(start + 1)..<block.upperBound].firstIndex(of: String(repeating: " ", count: indentation) + "}") else { return nil }
			return start...end
		}
	}

	/// Whether a local function whose lines are among `visible` and that calls `name` takes a parameter named `root`: a
	/// value read of it there is that function's own, which the called function, moved out beside it, could not read.
	private static func isParameterOfFunctionCalling(_ name: String, root: String, in lines: [String], at visible: [Int]) -> Bool {
		let call = expression("(?<![\\w.])\(NSRegularExpression.escapedPattern(for: name))\\(")
		let visibleLines = Set(visible)
		for start in visible {
			let line = lines[start]
			guard let header = localFunctionWithParameters.firstMatch(in: line, range: NSRange(location: 0, length: (line as NSString).length)), let end = lines[(start + 1)...].firstIndex(of: (line as NSString).substring(with: header.range(at: 1)) + "}") else { continue }
			let declaresRoot = topLevelParts(of: (line as NSString).substring(with: header.range(at: 3))).contains { $0.hasPrefix(root + ": ") }
			if declaresRoot, ((start + 1)..<end).contains(where: { visibleLines.contains($0) && matches(call, lines[$0]) }) {
				return true
			}
		}
		return false
	}

	/// The arguments of each call of `name` in `text`, split at their top level.
	private static func argumentLists(ofCallsOf name: String, in text: String) -> [[String]] {
		let nsText = text as NSString
		return expression("(?<![\\w.])\(NSRegularExpression.escapedPattern(for: name))\\(").matches(in: text, range: NSRange(location: 0, length: nsText.length)).map { call in
			var depth = 1
			var position = call.range.location + call.range.length
			while position < nsText.length, depth > 0 {
				depth += nsText.character(at: position) == 40 ? 1 : nsText.character(at: position) == 41 ? -1 : 0
				position += 1
			}
			return topLevelParts(of: nsText.substring(with: NSRange(location: call.range.location + call.range.length, length: position - 1 - call.range.location - call.range.length)))
		}
	}

	/// `text` split at each comma outside parentheses, brackets and generic arguments.
	private static func topLevelParts(of text: String) -> [String] {
		var parts = [String]()
		var depth = 0
		var current = ""
		for character in text {
			if character == ",", depth == 0 {
				parts.append(current.trimmingCharacters(in: .whitespaces))
				current = ""
				continue
			}
			if "(<[".contains(character) {
				depth += 1
			} else if ")]".contains(character) || character == ">" && current.last != "-" {
				// The `>` of a function type's `->` closes nothing.
				depth -= 1
			}
			current.append(character)
		}
		parts.append(current.trimmingCharacters(in: .whitespaces))
		return parts
	}

	private static func matches(_ expression: NSRegularExpression, _ text: String) -> Bool {
		expression.firstMatch(in: text, range: NSRange(location: 0, length: (text as NSString).length)) != nil
	}

	private static func expression(_ pattern: String) -> NSRegularExpression {
		try! NSRegularExpression(pattern: pattern)
	}

	private static let configurationLocal = expression(#"^( *)let (__safeDI_\w+__overrides) = (safeDIOverrides(?:\.\w+)+)$"#)
	private static let localFunctionWithParameters = expression(#"^( {8,})(?:@Sendable nonisolated )?func (\w+)\((.+)\) -> .+ \{$"#)
	private static let bindingName = expression(#"^ *(?:let|var) (\w+)"#)
	private static let readName = expression(#"(?<![\w.])[A-Za-z_]\w*"#)
	private static let parameterList = expression(#"\((.*)\) ->"#)
	private static let closureParameters = expression(#"\{ *(\w+(?: *, *\w+)*) in\b"#)

	/// The first group of `expression`'s first match in `text`, `nil` where it does not match.
	private static func firstGroup(of expression: NSRegularExpression, in text: String) -> String? {
		expression.firstMatch(in: text, range: NSRange(location: 0, length: (text as NSString).length)).map { (text as NSString).substring(with: $0.range(at: 1)) }
	}

	private static let nameOrRead = expression(#"^\w+(?:\.\w+)*$"#)
	private static let zeroArgumentInstantiator = expression(#"(\b(?:Sendable)?(?:(?:Erased)?Instantiator|LazilyInstantiated)<[^\n]*>) \{\n *(__safeDI_\w+)\(\)\n *\}"#)

	/// `lines`, a block whose statements sit at `indentation`, as its parts in order: each line that is no local function
	/// at that indentation, and each local function, with the functions declared inside it before it, all at `indentation`.
	/// `namesDeclaredAbove` are the functions the blocks around `lines` declare, which a function moved out into `lines`
	/// would hide.
	private static func hoisted(_ lines: ArraySlice<String>, indentation: Int, namesDeclaredAbove: Set<String> = []) -> [[String]] {
		let indent = String(repeating: " ", count: indentation)
		var parts = [[String]]()
		// The functions this block and the blocks around it declare: a function moved out beside another of its name, or
		// beneath one, would be taken for it, or take its calls, so it stays inside the function around it.
		let declaredNames = namesDeclaredAbove.union(lines.compactMap { functionName(of: $0, indentation: indentation) })
		var movedOut = [String: [String]]()
		var index = lines.startIndex
		while index < lines.endIndex {
			let line = lines[index]
			let declaration = line.dropFirst(indentation).replacingOccurrences(of: "@Sendable nonisolated ", with: "")
			guard line.hasPrefix(indent), declaration.hasPrefix("func "), line.hasSuffix("{"), let end = lines[(index + 1)...].firstIndex(of: indent + "}") else {
				parts.append([line])
				index += 1
				continue
			}
			let takesOverrides = line.contains("safeDIOverrides: ")
			let innerParts = hoisted(lines[(index + 1)..<end], indentation: indentation + 4, namesDeclaredAbove: declaredNames)
			// A function that reads the overrides the function around it is handed stays inside it: moved out, it would
			// read the mock's own. So does one that calls a function that stays, which, moved out, it would no longer see.
			var staying = Set<String>()
			var moves = [Bool]()
			var decided = false
			while !decided {
				var movedHere = movedOut
				moves = innerParts.map { part in
					let movedPart = part.map { String($0.dropFirst(4)) }
					guard part.count > 1, !takesOverrides || !readsEnclosingOverrides(part), let name = functionName(of: movedPart[0], indentation: indentation), !declaredNames.contains(name), movedHere[name].map({ $0 == movedPart }) ?? true, !part.dropFirst().contains(where: { line in staying.contains { calls($0, in: line) } }) else {
						return false
					}
					movedHere[name] = movedPart
					return true
				}
				let stayingNow = Set(zip(innerParts, moves).compactMap { part, moves in moves ? nil : functionName(of: part[0], indentation: indentation + 4) })
				decided = stayingNow == staying
				staying = stayingNow
			}
			var body = [String]()
			for (part, moves) in zip(innerParts, moves) {
				guard moves else {
					body += part
					continue
				}
				let movedPart = part.map { String($0.dropFirst(4)) }
				if let name = functionName(of: movedPart[0], indentation: indentation) {
					movedOut[name] = movedPart
				}
				parts.append(movedPart)
			}
			parts.append([line] + body + [lines[end]])
			index = end + 1
		}
		return parts
	}

	/// Whether `line` names the function `name` (a call, or a function handed by name).
	private static func calls(_ name: String, in line: String) -> Bool {
		line.range(of: "(?<![\\w.])\(NSRegularExpression.escapedPattern(for: name))(?![\\w])", options: .regularExpression) != nil
	}

	/// The name of the local function `line` declares at `indentation`, or `nil` where it declares none there.
	private static func functionName(of line: String, indentation: Int) -> String? {
		guard line.hasPrefix(String(repeating: " ", count: indentation)) else { return nil }
		let declaration = line.dropFirst(indentation).replacingOccurrences(of: "@Sendable nonisolated ", with: "")
		guard declaration.hasPrefix("func "), let open = declaration.firstIndex(of: "(") else { return nil }
		return String(declaration[declaration.index(declaration.startIndex, offsetBy: 5)..<open])
	}

	/// Whether `function` reads `safeDIOverrides` without declaring it: the overrides of the function around it.
	private static func readsEnclosingOverrides(_ function: [String]) -> Bool {
		!function[0].contains("safeDIOverrides: ") && function.dropFirst().contains { matches(overridesRead, $0) }
	}

	private static let overridesRead = expression(#"(?<![\w.])safeDIOverrides(?![\w:])"#)

	/// The script that rewrites the approved mock differences, in this checkout.
	private static let mockApprovedDifferencesScript = URL(fileURLWithPath: #filePath)
		.deletingLastPathComponent()
		.deletingLastPathComponent()
		.deletingLastPathComponent()
		.appendingPathComponent("Scripts/node-records-mock-approved-differences.py")

	/// The differences of `report` that fail its test, and the entries of the approved differences that account for the
	/// rest. A root's differences are approved only together: the code laid out from its records, each approved
	/// difference it holds rewritten as the tree writes it (`ApprovedDifferences`), is the tree's code byte for byte.
	/// Then the records' differences from the tree's, place by place, are that rewrite's and fail nothing. A difference
	/// no text shows always fails, as does every difference of a root whose two texts were not both laid out.
	static func outcome(of report: NodeRecordsReport, approving approvedDifferences: [ApprovedDifference] = ApprovedDifferences.all) -> (differences: [String], approvedEntries: [Int]) {
		guard !report.differences.isEmpty, let texts = report.comparedTexts else { return (report.differences, []) }
		// One function with an optional parameter serves a call that answers a read only if available and a call that
		// does not: its record reads the declaration where the tree's place at the second call reads `nil`, and the two
		// write the same code, the call passing `nil`. The comparison names exactly that difference
		// (`NodeRecordsReport.argumentsOfOptionalParameterDifferenceName`), no text shows it, and no rewrite of the
		// approved differences runs for it, so it is counted under no entry. Any other difference of a root whose texts
		// are equal fails (`ApprovedDifferencesTests`).
		if texts.nodeRecords == texts.tree, report.differences.allSatisfy(NodeRecordsReport.isApprovedWhereTextsAreEqual) {
			return (report.differencesNoTextShows, [])
		} else if texts.nodeRecords == texts.tree, report.writesSharedPlaceOnce {
			// A shared place written once beneath a twin's place above, where one function lays out both twins: the records'
			// places differ from the tree's, which builds the place again, and the comparison projects them onto the texts,
			// which are equal. It is counted under no entry.
			return (report.differencesNoTextShows, [])
		} else if let normalized = ApprovedDifferences.normalized(nodeRecordsText: texts.nodeRecords, treeText: texts.tree, by: approvedDifferences) {
			return (report.differencesNoTextShows, normalized.entries)
		} else {
			return (report.differences, [])
		}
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

/// What the tree writes of a test's filled seam calls, and what node records spell of them (`FilledCallRecordsObservation`),
/// each function as its lines with no indentation, joined.
private protocol FilledCallTextsCollecting: Sendable {
	func addTree(_ texts: [String])
	func addRecords(_ records: FilledCallRecordsObservation)
	func mismatches() -> [String]
	var summary: String { get }
}

/// A filled call's function or closure argument, as its lines with no indentation, joined.
private func normalizedFilledCallText(_ lines: [String]) -> String {
	lines.map { String($0.drop { $0 == " " || $0 == "\t" }) }.joined(separator: "\n")
}

/// `FilledCallTextsCollecting`, holding the texts in a `Mutex`.
@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
private final class FilledCallTexts: FilledCallTextsCollecting {
	private struct State {
		var tree = Set<String>()
		var records = [(root: String, text: String)]()
	}

	private let state = Mutex(State())

	func addTree(_ texts: [String]) {
		state.withLock { $0.tree.formUnion(texts) }
	}

	func addRecords(_ records: FilledCallRecordsObservation) {
		state.withLock { state in
			for (_, lines) in records.functions.sorted(by: { $0.key < $1.key }) {
				state.records.append((records.root, normalizedFilledCallText(lines)))
			}
			for argument in records.closureArguments {
				state.records.append((records.root, argument))
			}
		}
	}

	func mismatches() -> [String] {
		state.withLock { state in
			state.records.filter { !state.tree.contains($0.text) }.map { "Root \($0.root)’s filled call spells, from node records,\n\($0.text)\nwhich the tree writes nowhere" }
		}
	}

	var summary: String {
		state.withLock { state in
			"\(state.records.filter { state.tree.contains($0.text) }.count)/\(state.records.count)"
		}
	}
}

/// The level functions the tree records of a test's calls of other modules' public mocks, and those node records make of
/// them (`LevelFunctionRecordsObservation`), each as its records print.
private final class LevelFunctionTexts: Sendable {
	private struct State {
		var tree = Set<String>()
		var records = [(root: String, projection: String)]()
	}

	// An `NSLock` rather than a `Mutex`, which needs macOS 15: this target compiles for the package’s `platforms`.
	private let lock = NSLock()
	nonisolated(unsafe) private var state = State()

	func add(_ observation: LevelFunctionRecordsObservation) {
		lock.withLock {
			if let root = observation.root {
				state.records.append((root, observation.projection))
			} else {
				state.tree.insert(observation.projection)
			}
		}
	}

	func mismatches() -> [String] {
		lock.withLock {
			state.records.filter { !state.tree.contains($0.projection) }.map { "Root \($0.root)’s call of a public mock has, from node records, the level functions\n\($0.projection)\nwhich the tree records nowhere" }
		}
	}

	var summary: String {
		lock.withLock {
			"\(state.records.filter { state.tree.contains($0.projection) }.count)/\(state.records.count)"
		}
	}
}

/// The totals of one run's oracle events (`NodeRecordsOracleObservation`): how often a root's code was taken from node
/// records, by path, how often it was compared, by what it was compared with, and how often it was exempt, by exemption,
/// with the roots taken with no exemption that no comparison with the walk or the tree met.
public struct NodeRecordsOracleTally: Sendable, Equatable {
	public var takenByPath = [NodeRecordsOracleObservation.TakenPath: Int]()
	public var comparedByKind = [NodeRecordsOracleObservation.ComparedAgainst: Int]()
	public var exemptByCase = [NodeRecordsOracleObservation.Exemption: Int]()
	public var rootsTakenAndNeverCompared = [String]()

	/// The totals of `events`. A root taken with no exemption owes a comparison with the walk or the tree; one with the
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
				case .walk, .tree:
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
