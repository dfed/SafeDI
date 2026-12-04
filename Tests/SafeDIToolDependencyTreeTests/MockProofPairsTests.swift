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
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func compare_provesEveryPair_inTheFolderTheEnvironmentNames() throws {
		guard let directory = ProcessInfo.processInfo.environment["SAFEDI_MOCK_PROOF_PAIRS"] else { return }
		let folders = try FileManager.default.contentsOfDirectory(atPath: directory).sorted().filter { folder in
			FileManager.default.fileExists(atPath: directory + "/" + folder + "/records.swift")
		}
		// Each pair is compared on a thread of its own (`MockProgramComparison.compare`), so pairs run side by side; each
		// result lands in its pair's slot, and the files are written in pair order.
		let results = Mutex([(verdict: String, gains: [String], called: [Int], productionOrder: String?, overrideFields: [(path: String, declared: Bool, readByRecords: Bool, readByWalk: Bool)])?](repeating: nil, count: folders.count))
		DispatchQueue.concurrentPerform(iterations: folders.count) { index in
			let path = directory + "/" + folders[index]
			let result: (verdict: String, gains: [String], called: [Int], productionOrder: String?, overrideFields: [(path: String, declared: Bool, readByRecords: Bool, readByWalk: Bool)])
			do {
				let records = try String(contentsOfFile: path + "/records.swift", encoding: .utf8)
				let walk = try String(contentsOfFile: path + "/walk.swift", encoding: .utf8)
				let files = try FileManager.default.contentsOfDirectory(atPath: path).sorted()
				let homes = try files.filter { $0.hasPrefix("home") || $0 == "module-declarations.swift" }.map { try String(contentsOfFile: path + "/" + $0, encoding: .utf8) }
				let walkHomes = try files.filter { $0.hasPrefix("walk-home") }.map { try String(contentsOfFile: path + "/" + $0, encoding: .utf8) }
				let (verdict, gains, called, readFields) = MockProgramComparison.comparedNotingReach(records: (records, homes), walk: (walk, walkHomes))
				// Every field a caller can set, on either side, beside the fields the runs read: one per path, read where any
				// `mock()` read it.
				var declaredPaths = Set<String>()
				for (root, configurationsFile) in [(records, "configurations.swift"), (walk, "walk-configurations.swift")] where files.contains(configurationsFile) {
					declaredPaths.formUnion(try OverrideFieldTree.declaredPaths(root: root, configurations: String(contentsOfFile: path + "/" + configurationsFile, encoding: .utf8)))
				}
				let overrideFields = Set(declaredPaths).union(readFields.map(\.path)).sorted().map { fieldPath in
					let reads = readFields.filter { $0.path == fieldPath }
					return (path: fieldPath, declared: declaredPaths.contains(fieldPath), readByRecords: reads.contains(where: \.readByRecords), readByWalk: reads.contains(where: \.readByWalk))
				}
				let productionOrder: String? = if verdict != .equal, files.contains("production.swift") {
					try MockProgramComparison.compareWithProduction(records: (records, homes), production: String(contentsOfFile: path + "/production.swift", encoding: .utf8)).description
				} else {
					nil
				}
				result = (verdict.description, gains, called, productionOrder, overrideFields)
			} catch {
				result = ("HARNESS FAULT: the pair’s files: \(error)", [], [], nil, [])
			}
			results.withLock { $0[index] = result }
		}
		let verdicts = results.withLock { $0 }.map { $0 ?? ("HARNESS FAULT: no verdict", [], [], nil, []) }
		let verdictLines = zip(folders, verdicts).map { "\($0)\t\($1.verdict.replacingOccurrences(of: "\n", with: " "))" }
		let gainLines = zip(folders, verdicts).flatMap { folder, result in result.gains.map { "\(folder)\t\($0)" } }
		try (verdictLines.joined(separator: "\n") + "\n").write(toFile: directory + ".verdicts.tsv", atomically: true, encoding: .utf8)
		try (gainLines.joined(separator: "\n") + "\n").write(toFile: directory + ".gains.tsv", atomically: true, encoding: .utf8)
		// The lines of the functions of each pair's records.swift its run called, for a mutation's reach.
		let calledLines = zip(folders, verdicts).map { "\($0)\t\($1.called.map(String.init).joined(separator: ","))" }
		try (calledLines.joined(separator: "\n") + "\n").write(toFile: directory + ".called.tsv", atomically: true, encoding: .utf8)
		let productionOrderLines = zip(folders, verdicts).compactMap { folder, result in result.productionOrder.map { "\(folder)\t\($0.replacingOccurrences(of: "\n", with: " "))" } }
		try (productionOrderLines.map { $0 + "\n" }.joined()).write(toFile: directory + ".production-order.tsv", atomically: true, encoding: .utf8)
		// Every override field of each pair's mocks (`OverrideFieldTree`) and every field a run read, with whether each run
		// read it (`fields.tsv`: folder, path, declared, read by the records, read by the walk): a field neither reads is
		// one the proof never judged, which fails as a difference does.
		let fieldLines = zip(folders, verdicts).flatMap { folder, result in
			result.overrideFields.map { "\(folder)\t\($0.path)\t\($0.declared ? 1 : 0)\t\($0.readByRecords ? 1 : 0)\t\($0.readByWalk ? 1 : 0)\n" }
		}
		try fieldLines.joined().write(toFile: directory + ".fields.tsv", atomically: true, encoding: .utf8)
		for (folder, result) in zip(folders, verdicts) where result.verdict != MockProgramComparison.Verdict.equal.description {
			Issue.record("\(folder): \(result.verdict)")
		}
		// A run stops at its first difference or fault, so only an EQUAL pair's unread fields are unjudged by the proof; the
		// others' pairs already fail.
		for (folder, result) in zip(folders, verdicts) where result.verdict == MockProgramComparison.Verdict.equal.description {
			for field in result.overrideFields where !field.readByRecords && !field.readByWalk {
				Issue.record("\(folder): the proof never judged the override safeDIOverrides.\(field.path): neither mock reads it")
			}
		}
	}

	/// Compares the module-level configurations of every module the folder beside the pairs (`configurations`) holds, as
	/// `Scripts/mock-proof-shipped.py` writes them where two tools declare a module's configurations differently: each
	/// folder holds `records.swift` and `walk.swift`. Writes the verdicts to `configurations.verdicts.tsv` in folder order,
	/// and records an issue for every module not EQUAL. Does nothing where the variable is unset or no module differs.
	@Test
	func compareConfigurations_provesEveryModule_inTheFolderBesideThePairs() throws {
		guard let pairs = ProcessInfo.processInfo.environment["SAFEDI_MOCK_PROOF_PAIRS"] else { return }
		let directory = URL(fileURLWithPath: pairs).deletingLastPathComponent().appendingPathComponent("configurations").path
		guard FileManager.default.fileExists(atPath: directory) else { return }
		let folders = try FileManager.default.contentsOfDirectory(atPath: directory).sorted()
		let verdicts = try folders.map { folder in
			let records = try String(contentsOfFile: directory + "/" + folder + "/records.swift", encoding: .utf8)
			let walk = try String(contentsOfFile: directory + "/" + folder + "/walk.swift", encoding: .utf8)
			return MockProgramComparison.compareConfigurations(records: records, walk: walk).description
		}
		let lines = zip(folders, verdicts).map { "\($0)\t\($1.replacingOccurrences(of: "\n", with: " "))\n" }
		try lines.joined().write(toFile: directory + ".verdicts.tsv", atomically: true, encoding: .utf8)
		for (folder, verdict) in zip(folders, verdicts) where verdict != MockProgramComparison.Verdict.equal.description {
			Issue.record("\(folder): \(verdict)")
		}
	}

	/// Compares, for each module whose two outputs differ (`OUT/modules` beside `SAFEDI_MOCK_PROOF_PAIRS`), every
	/// declaration code outside the generated code reaches (`GeneratedDeclarationSurface`): its access, attributes,
	/// isolation and signature, the attributes and capture lists of the functions and closures in its body, and the
	/// imports. Writes one line per module to `modules.verdicts.tsv` in folder order, `EQUAL` or `DIFFERENT:` with every
	/// difference, and records an issue for every module not EQUAL. Does nothing where the variable is unset or no
	/// module differs.
	@Test
	func compareDeclarations_provesEveryModule_inTheFolderBesideThePairs() throws {
		guard let pairs = ProcessInfo.processInfo.environment["SAFEDI_MOCK_PROOF_PAIRS"] else { return }
		let directory = URL(fileURLWithPath: pairs).deletingLastPathComponent().appendingPathComponent("modules").path
		guard FileManager.default.fileExists(atPath: directory) else { return }
		let folders = try FileManager.default.contentsOfDirectory(atPath: directory).sorted()
		let differences = try folders.map { folder in
			let records = try String(contentsOfFile: directory + "/" + folder + "/records.swift", encoding: .utf8)
			let walk = try String(contentsOfFile: directory + "/" + folder + "/walk.swift", encoding: .utf8)
			return GeneratedDeclarationSurface.differences(records: records, walk: walk)
		}
		let lines = zip(folders, differences).map { folder, differences in
			"\(folder)\t\(differences.isEmpty ? "EQUAL" : "DIFFERENT: " + differences.joined(separator: " | ").replacingOccurrences(of: "\n", with: " "))\n"
		}
		try lines.joined().write(toFile: directory + ".verdicts.tsv", atomically: true, encoding: .utf8)
		for (folder, differences) in zip(folders, differences) where !differences.isEmpty {
			Issue.record("\(folder): \(differences.joined(separator: "\n"))")
		}
	}
}
