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
import SafeDIToolLibrary
import Testing
@testable import SafeDIToolTestSupport

/// How each mock root's world is built on a fixture outside the suite: mock150, M80 or the life-like chain, as
/// `Scripts/generate-time-check.py` and the emission lane's mock150 harness write them. 2.4.7's exit states, on each of
/// those shapes, how many worlds are built whole and how many twice (`MockWorldsBuiltChecks`); a world built whole names
/// the input that differs between worlds, or it is a lift owed before the place tree's final slice.
///
/// Runs only where `SAFEDI_MOCK_WORLDS_EXIT_FIXTURE` names a fixture directory: `modules.txt` lists the modules, one a
/// line, each after the modules it depends on; each module's directory holds `dependencies.txt`, the modules it depends
/// on directly, one a line, and its Swift files. Every switch of the move to node records is on (production and mock
/// layout, the mock worlds' sharing, homes), whatever the process's environment holds. Each module runs as Bazel runs
/// `generate`, outside the suite's checks, and its code is not compiled: the counts read no compile. The lines go to the file
/// `SAFEDI_MOCK_WORLDS_EXIT_REPORT` names, or to standard output: each world's line as `MockWorldsBuiltChecks` writes it,
/// with the module's name in place of the test's, then one line of totals.
struct SafeDIToolMockWorldsExitCountTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test(.enabled(if: ProcessInfo.processInfo.environment["SAFEDI_MOCK_WORLDS_EXIT_FIXTURE"] != nil, "Set SAFEDI_MOCK_WORLDS_EXIT_FIXTURE to a fixture directory to run"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesHowEachMockWorldIsBuilt_whenFixtureDirectoryIsNamed() async throws {
		let environment = ProcessInfo.processInfo.environment
		let fixture = URL(fileURLWithPath: try #require(environment["SAFEDI_MOCK_WORLDS_EXIT_FIXTURE"]))
		let workDirectory = fixture.appendingPathComponent(".exit-count-work")
		try? FileManager.default.removeItem(at: workDirectory)
		try FileManager.default.createDirectory(at: workDirectory, withIntermediateDirectories: true)
		filesToDelete.append(workDirectory)
		let (stream, continuation) = AsyncStream.makeStream(of: MockWorldSharingReport.self)
		try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
			try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
				try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
					try await MockBuilderHomesObservation.$writesHomes.withValue(true) {
						try await MockWorldSharingObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
							for module in try Self.lines(of: fixture.appendingPathComponent("modules.txt")) {
								try await Self.generate(module: module, fixture: fixture, workDirectory: workDirectory)
							}
						}
					}
				}
			}
		}
		continuation.finish()
		var text = ""
		var counts = (worlds: 0, topGraph: 0, builtTwice: 0, builtWhole: 0, cleanWorldFallbacks: 0, laidOutAgainWhole: 0)
		for await report in stream {
			text += MockWorldsBuiltChecks.lines(of: report, testName: "module")
			for world in report.worlds {
				counts.worlds += 1
				switch world.builtWholeReason {
				case .none: counts.topGraph += 1
				case .cleanRecordsRefused: counts.builtTwice += 1
				case .some: counts.builtWhole += 1
				}
			}
			counts.cleanWorldFallbacks += report.cleanWorldFallbackCount
			counts.laidOutAgainWhole += report.worldsLaidOutAgainWholeCount
		}
		text += "total\tworlds \(counts.worlds)\ttop graph \(counts.topGraph)\tbuilt whole \(counts.builtWhole)\tbuilt twice \(counts.builtTwice)\tclean world fallbacks \(counts.cleanWorldFallbacks)\tlaid out again whole \(counts.laidOutAgainWhole)\n"
		if let reportPath = environment["SAFEDI_MOCK_WORLDS_EXIT_REPORT"] {
			try text.write(toFile: reportPath, atomically: true, encoding: .utf8)
		} else {
			print(text, terminator: "")
		}
		#expect(counts.worlds > 0, "The fixture generates no mock world")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Runs `generate` on `module` as Bazel runs it, outside the suite's observers, which would compare each root's
	/// records with its tree: the module's Swift files in name order, the module info of the modules it depends on, and its
	/// own module info for the modules after it.
	private static func generate(module: String, fixture: URL, workDirectory: URL) async throws {
		let directory = fixture.appendingPathComponent(module)
		let paths = try FileManager.default.contentsOfDirectory(atPath: directory.path).filter { $0.hasSuffix(".swift") }.sorted().map { directory.appendingPathComponent($0).path }
		let inputsFile = workDirectory.appendingPathComponent("\(module).csv")
		try paths.joined(separator: ",").write(to: inputsFile, atomically: true, encoding: .utf8)
		var arguments = [
			inputsFile.path,
			"--combined-output", workDirectory.appendingPathComponent("\(module).swift").path,
			"--module-info-output", workDirectory.appendingPathComponent("\(module).safedi").path,
			"--module-name", module,
		]
		let dependencies = try lines(of: directory.appendingPathComponent("dependencies.txt"))
		if !dependencies.isEmpty {
			let dependenciesFile = workDirectory.appendingPathComponent("\(module)-dependencies.csv")
			try dependencies.map { workDirectory.appendingPathComponent("\($0).safedi").path }.joined(separator: ",").write(to: dependenciesFile, atomically: true, encoding: .utf8)
			arguments += ["--dependent-module-info-file-path", dependenciesFile.path]
		}
		_ = try await Generate.parse(arguments).generate()
	}

	private static func lines(of file: URL) throws -> [String] {
		try String(contentsOf: file, encoding: .utf8).split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
	}
}
