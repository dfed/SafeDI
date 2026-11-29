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

/// Soundness rule 1 of node records: at every place of every production root they accept, node records' record of the
/// place's node equals the record the tree's place made (`NodeRecordsObservation`). Where `SAFEDI_NODE_RECORDS_REPORT`
/// names a file, each root's outcome is appended to it as a line: the test, the root, `laid out`, `accepted`, or the
/// refusal's kind, the count of differences, every refusal the world holds, `mock` for a mock's root, and the entries of the
/// approved differences that account for the root's differences (`outcome(of:approving:)`), which
/// `Scripts/node-records-approved-differences.py` tallies. Where `SAFEDI_NODE_RECORDS_LAY_OUT` is `1`, every production
/// root node records accept is laid out from them, and where `SAFEDI_NODE_RECORDS_LAY_OUT_MOCKS` is `1`, every internal
/// mock root, and where `SAFEDI_NODE_RECORDS_SHARE_MOCK_WORLDS` is `1`, a module's mock worlds share the rows of their
/// shared graph (`NodeRecordsObservation.sharesMockWorlds`): a sweep's switches, under which a test that compares a file with a function fails on the other text, and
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

	/// Whether the runs inside lay out every internal mock root from node records, whatever the sweep's switch says: set
	/// by a test whose subject is one mode, such as a walk it compares with the records' layout. `nil` leaves the mode to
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
		let enclosingObserver = NodeRecordsObservation.observer
		let enclosingSeamCallObserver = SeamCallRecordObservation.observer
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
			if call.spelledFromRecord.count != call.written.count {
				Issue.record(Comment(rawValue: "The record of a seam call spells \(call.spelledFromRecord.count) statements and arguments where its text writes \(call.written.count):\n\(call.text)"))
			}
			enclosingSeamCallObserver?(call)
		}
		let enclosingDispatcherObserver = DispatcherRecordObservation.observer
		// A dispatcher's declaration, spelled from the call's records alone, must be the text the tree writes.
		let dispatcherObserver = TaskLocalFunction<@Sendable (DispatcherRecordObservation) -> Void> { dispatcher in
			if dispatcher.spelledFromRecord != dispatcher.text {
				Issue.record(Comment(rawValue: "The records of a dispatcher spell\n\(dispatcher.spelledFromRecord)\nwhere the tree writes\n\(dispatcher.text)"))
			}
			enclosingDispatcherObserver?(dispatcher)
		}
		let enclosingFillObserver = FillSignatureObservation.observer
		// A fill's function, up to its tree, spelled from the fill's record alone, must be the text the tree writes.
		let fillObserver = TaskLocalFunction<@Sendable (FillSignatureObservation) -> Void> { fill in
			if fill.spelledFromRecord != fill.written {
				Issue.record(Comment(rawValue: "The record of a fill spells\n\(fill.spelledFromRecord.joined(separator: "\n"))\nwhere the tree writes\n\(fill.written.joined(separator: "\n"))"))
			}
			enclosingFillObserver?(fill)
		}
		// Where `SAFEDI_PLACES_FROM_FACTS` is `1`, each seam's place graph is the one its facts drafts assemble: the oracle of
		// the places from facts. The switch is set only then, so a default run sets no more task-local values.
		let assemblesPlacesFromFacts = ProcessInfo.processInfo.environment["SAFEDI_PLACES_FROM_FACTS"] == "1"
		return try await SeamCallRecordObservation.$observer.withValue(seamCallObserver) {
			try await DispatcherRecordObservation.$observer.withValue(dispatcherObserver) {
				try await FillSignatureObservation.$observer.withValue(fillObserver) {
					try await NodeRecordsObservation.$sharesMockWorlds.withValue(sharesMockWorlds) {
						guard assemblesPlacesFromFacts else {
							return try await checkingNodeRecords(laysOutRoots: laysOutRoots, laysOutMockRoots: laysOutMockRoots, reportPath: reportPath, testName: testName, enclosingObserver: enclosingObserver, body)
						}
						return try await NodeRecordsObservation.$assemblesPlacesFromFacts.withValue(true) {
							try await checkingNodeRecords(laysOutRoots: laysOutRoots, laysOutMockRoots: laysOutMockRoots, reportPath: reportPath, testName: testName, enclosingObserver: enclosingObserver, body)
						}
					}
				}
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

	private static func checkingObservedNodeRecords<Result>(laysOutRoots: Bool, laysOutMockRoots: Bool, reportPath: String?, testName: String, enclosingObserver: TaskLocalFunction<@Sendable (NodeRecordsReport) -> Void>?, _ body: () async throws -> Result) async rethrows -> Result {
		let placesDraftReportPath = ProcessInfo.processInfo.environment["SAFEDI_PLACES_DRAFT_REPORT"]
		return try await NodeRecordsObservation.$laysOutRoots.withValue(laysOutRoots) {
			try await NodeRecordsObservation.$laysOutMockRoots.withValue(laysOutMockRoots) {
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
					let outcome = Self.outcome(of: report)
					for difference in outcome.differences {
						Issue.record(Comment(rawValue: "Node records differ from the tree’s records of root \(report.root): \(difference)"))
					}
					if let reportPath {
						let state = report.isLaidOutFromNodeRecords ? "laid out" : report.refusal ?? "accepted"
						append("\(testName)\t\(report.root)\t\(state)\t\(outcome.differences.count)\t\(report.everyRefusal.joined(separator: ","))\t\(report.isMockRoot ? "mock" : "")\t\(outcome.approvedEntries.map(String.init).joined(separator: ","))\n", toFileAt: reportPath)
					}
					enclosingObserver?(report)
				}) {
					try await body()
				}
			}
		}
	}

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
		if texts.nodeRecords == texts.tree, report.differences.allSatisfy({ $0.contains(": \(NodeRecordsReport.argumentsOfOptionalParameterDifferenceName) is ") }) {
			return (report.differencesNoTextShows, [])
		} else if let normalized = ApprovedDifferences.normalized(nodeRecordsText: texts.nodeRecords, treeText: texts.tree, by: approvedDifferences) {
			return (report.differencesNoTextShows, normalized.entries)
		} else {
			return (report.differences, [])
		}
	}

	private static func append(_ line: String, toFileAt path: String) {
		if !FileManager.default.fileExists(atPath: path) {
			_ = FileManager.default.createFile(atPath: path, contents: nil)
		}
		guard let handle = FileHandle(forWritingAtPath: path) else { return }
		defer { try? handle.close() }
		_ = try? handle.seekToEnd()
		try? handle.write(contentsOf: Data(line.utf8))
	}
}
