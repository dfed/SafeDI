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
import SafeDIToolTestSupport
import Synchronization
import Testing

/// The shipped-mock proof's runner: compares every pair of the folder `SAFEDI_MOCK_PROOF_PAIRS` names, as the corpora's
/// gate writes them, and does nothing where the variable is unset. Each pair is a folder holding `records.swift` (the
/// mocks one tool ships for a type), `walk.swift` (the other tool's), the records' other shipped files that declare
/// homes or the module's entered places (`home*.swift`, `module-declarations.swift`), and the walk's that declare
/// functions its mocks call (`walk-home*.swift`), such as a seam's `__safeDI_init`. It writes the folder's verdicts
/// to `<folder>.verdicts.tsv`, the attribute gains each EQUAL passed to `<folder>.gains.tsv`, and the lines of the
/// functions of `records.swift` its run called to `<folder>.called.tsv`, all in pair order, and
/// records an issue for every pair not EQUAL. For each pair not EQUAL whose folder holds the root's production
/// initializer (`production.swift`), it writes whether the records' events come in production's order to
/// `<folder>.production-order.tsv`, which an entry's allowance reads (`Scripts/mock-proof-report.py`).
struct MockProofPairsTests {
	@Test
	func compare_provesEveryPair_inTheFolderTheEnvironmentNames() throws {
		guard let directory = ProcessInfo.processInfo.environment["SAFEDI_MOCK_PROOF_PAIRS"] else { return }
		let folders = try FileManager.default.contentsOfDirectory(atPath: directory).sorted().filter { folder in
			FileManager.default.fileExists(atPath: directory + "/" + folder + "/records.swift")
		}
		// Each pair is compared on a thread of its own (`MockProgramComparison.compare`), so pairs run side by side; each
		// result lands in its pair's slot, and the files are written in pair order.
		let results = Mutex([(verdict: String, gains: [String], called: [Int], productionOrder: String?)?](repeating: nil, count: folders.count))
		DispatchQueue.concurrentPerform(iterations: folders.count) { index in
			let path = directory + "/" + folders[index]
			let result: (verdict: String, gains: [String], called: [Int], productionOrder: String?)
			do {
				let records = try String(contentsOfFile: path + "/records.swift", encoding: .utf8)
				let walk = try String(contentsOfFile: path + "/walk.swift", encoding: .utf8)
				let files = try FileManager.default.contentsOfDirectory(atPath: path).sorted()
				let homes = try files.filter { $0.hasPrefix("home") || $0 == "module-declarations.swift" }.map { try String(contentsOfFile: path + "/" + $0, encoding: .utf8) }
				let walkHomes = try files.filter { $0.hasPrefix("walk-home") }.map { try String(contentsOfFile: path + "/" + $0, encoding: .utf8) }
				let (verdict, gains, called) = MockProgramComparison.comparedNotingReach(records: (records, homes), walk: (walk, walkHomes))
				let productionOrder: String? = if verdict != .equal, files.contains("production.swift") {
					try MockProgramComparison.compareWithProduction(records: (records, homes), production: String(contentsOfFile: path + "/production.swift", encoding: .utf8)).description
				} else {
					nil
				}
				result = (verdict.description, gains, called, productionOrder)
			} catch {
				result = ("HARNESS FAULT: the pair’s files: \(error)", [], [], nil)
			}
			results.withLock { $0[index] = result }
		}
		let verdicts = results.withLock { $0 }.map { $0 ?? ("HARNESS FAULT: no verdict", [], [], nil) }
		let verdictLines = zip(folders, verdicts).map { "\($0)\t\($1.verdict.replacingOccurrences(of: "\n", with: " "))" }
		let gainLines = zip(folders, verdicts).flatMap { folder, result in result.gains.map { "\(folder)\t\($0)" } }
		try (verdictLines.joined(separator: "\n") + "\n").write(toFile: directory + ".verdicts.tsv", atomically: true, encoding: .utf8)
		try (gainLines.joined(separator: "\n") + "\n").write(toFile: directory + ".gains.tsv", atomically: true, encoding: .utf8)
		// The lines of the functions of each pair's records.swift its run called, for a mutation's reach.
		let calledLines = zip(folders, verdicts).map { "\($0)\t\($1.called.map(String.init).joined(separator: ","))" }
		try (calledLines.joined(separator: "\n") + "\n").write(toFile: directory + ".called.tsv", atomically: true, encoding: .utf8)
		let productionOrderLines = zip(folders, verdicts).compactMap { folder, result in result.productionOrder.map { "\(folder)\t\($0.replacingOccurrences(of: "\n", with: " "))" } }
		try (productionOrderLines.map { $0 + "\n" }.joined()).write(toFile: directory + ".production-order.tsv", atomically: true, encoding: .utf8)
		for (folder, result) in zip(folders, verdicts) where result.verdict != MockProgramComparison.Verdict.equal.description {
			Issue.record("\(folder): \(result.verdict)")
		}
	}

	/// The comparison of two releases (`mock-proof-shipped.py --release`), run where `SAFEDI_MOCK_PROOF_RELEASES` names
	/// its output folder, and doing nothing where it is unset. For each graph's folder under `releases/`, it compares the
	/// older release's production (`production-off/`) with the newer's (`production-on/`), module by module in the graph's
	/// order (`modules.txt`), and writes a line per root to `releases.production.tsv`: folder, root, verdict. For each pair
	/// folder under `pairs/`, it compares the older release's mock (`walk.swift`, `walk-home*.swift`,
	/// `walk-module-declarations.swift`, its production) with
	/// the newer's (`records.swift`, `home*.swift`, `module-declarations.swift`, its production), and writes
	/// `pairs.releases.tsv`: folder, verdict. In a verdict, "records" is the older release and "walk" the newer. Records an
	/// issue for every verdict not EQUAL.
	@Test
	func compareReleases_provesEveryRootAndPair_inTheFolderTheEnvironmentNames() throws {
		guard let directory = ProcessInfo.processInfo.environment["SAFEDI_MOCK_PROOF_RELEASES"] else { return }
		@Sendable
		func texts(in folder: String, where isIncluded: (String) -> Bool) throws -> [String] {
			try FileManager.default.contentsOfDirectory(atPath: folder).sorted().filter(isIncluded).map { try String(contentsOfFile: folder + "/" + $0, encoding: .utf8) }
		}
		@Sendable
		func production(of folder: String, side: String) throws -> [String] {
			let modules = try String(contentsOfFile: folder + "/modules.txt", encoding: .utf8).split(separator: "\n").map(String.init)
			return modules.compactMap { module in try? String(contentsOfFile: folder + "/" + side + "/" + module + ".swift", encoding: .utf8) }
		}
		func folders(in parent: String) -> [String] {
			((try? FileManager.default.contentsOfDirectory(atPath: parent)) ?? []).sorted()
		}
		var issues = [String]()
		let graphs = folders(in: directory + "/releases")
		let productionLines = Mutex([[String]?](repeating: nil, count: graphs.count))
		DispatchQueue.concurrentPerform(iterations: graphs.count) { index in
			let folder = directory + "/releases/" + graphs[index]
			let lines: [String]
			do {
				lines = try MockProgramComparison.compareProduction(first: production(of: folder, side: "production-off"), second: production(of: folder, side: "production-on")).map { root, verdict in
					"\(graphs[index])\t\(root)\t\(verdict.description.replacingOccurrences(of: "\n", with: " "))"
				}
			} catch {
				lines = ["\(graphs[index])\t\tHARNESS FAULT: the graph’s files: \(error)"]
			}
			productionLines.withLock { $0[index] = lines }
		}
		let rootLines = productionLines.withLock { $0 }.flatMap { $0 ?? [] }
		try rootLines.map { $0 + "\n" }.joined().write(toFile: directory + "/releases.production.tsv", atomically: true, encoding: .utf8)
		issues += rootLines.filter { !$0.hasSuffix("\t" + MockProgramComparison.Verdict.equal.description) }
		let pairs = folders(in: directory + "/pairs").filter { FileManager.default.fileExists(atPath: directory + "/pairs/" + $0 + "/records.swift") }
		let pairVerdicts = Mutex([String?](repeating: nil, count: pairs.count))
		DispatchQueue.concurrentPerform(iterations: pairs.count) { index in
			let folder = directory + "/pairs/" + pairs[index]
			let verdict: String
			do {
				let newer = try (
					root: String(contentsOfFile: folder + "/records.swift", encoding: .utf8),
					homes: texts(in: folder) { $0.hasPrefix("home") || $0 == "module-declarations.swift" },
					production: production(of: folder, side: "production-on"),
				)
				let older = try (
					root: String(contentsOfFile: folder + "/walk.swift", encoding: .utf8),
					homes: texts(in: folder) { $0.hasPrefix("walk-home") || $0 == "walk-module-declarations.swift" },
					production: production(of: folder, side: "production-off"),
				)
				verdict = MockProgramComparison.compareReleases(first: older, second: newer).description
			} catch {
				verdict = "HARNESS FAULT: the pair’s files: \(error)"
			}
			pairVerdicts.withLock { $0[index] = verdict }
		}
		let pairLines = zip(pairs, pairVerdicts.withLock { $0 }).map { "\($0)\t\(($1 ?? "HARNESS FAULT: no verdict").replacingOccurrences(of: "\n", with: " "))" }
		try pairLines.map { $0 + "\n" }.joined().write(toFile: directory + "/pairs.releases.tsv", atomically: true, encoding: .utf8)
		issues += pairLines.filter { !$0.hasSuffix("\t" + MockProgramComparison.Verdict.equal.description) }
		for issue in issues {
			Issue.record("\(issue)")
		}
	}
}
