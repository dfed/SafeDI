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

/// Where `SAFEDI_GRAPH_FUZZER_ACCEPTED_FIXTURES` names a directory, each graph of the fuzzer's long run that SafeDITool
/// accepts is written there, one JSON file per graph (`<seed>-<UUID>.json`): every variant the oracles run, the drawn
/// graph, its renamed and reordered copies, and the graphs a remedy makes of a rejected draw. The mock proof's shipped
/// run (`Scripts/mock-proof-shipped.py`) generates each with two release tools, the ship set and the head as committed,
/// and compares the mocks they write, so it reads what ships rather than the text the node records oracle compares. A
/// graph the tool rejects is not written, and the script lists every seed with no accepted graph. Unset, nothing is
/// written.
enum GraphFuzzerAcceptedFixtures {
	/// One module of an accepted graph, as the script runs `generate` for it.
	struct Module: Encodable {
		/// The module's name, which names its directory and, where `passesModuleName`, its `--module-name`.
		let name: String
		/// Whether `generate` is given `--module-name` and `--module-info-output`, as a module of a split graph is, and
		/// a graph in one module, which the fuzzer runs as one test, is not.
		let passesModuleName: Bool
		let packageName: String
		/// The modules whose `.safedi` files the module reads, each written before it.
		let dependencies: [String]
		let activeCompilationConditions: [String]
		/// Each file's content, by its path relative to the module's source directory. A file the harness names
		/// after its content is `Fixture<N>.swift`, `N` its index: the two tools read the same files, so the name
		/// changes nothing the proof compares.
		let files: [String: String]

		/// `module` as the harness runs it under `.moduleInfo`, its dependencies limited to `runModules`, the modules
		/// SafeDI runs for, as no `.safedi` exists of any other.
		init(_ module: ModuleFixture, runModules: Set<String>) {
			name = module.name
			passesModuleName = !module.omitsModuleName
			packageName = module.omitsPackageName ? "" : module.packageName
			dependencies = module.dependencies.filter(runModules.contains)
			activeCompilationConditions = module.toolCompilationConditions
			files = module.swiftFileContentByFilePath.merging(
				module.swiftFileContent.enumerated().map { ("Fixture\($0.offset).swift", $0.element) },
				uniquingKeysWith: { first, _ in first },
			)
		}

		init(name: String, passesModuleName: Bool, packageName: String, dependencies: [String], activeCompilationConditions: [String], files: [String: String]) {
			self.name = name
			self.passesModuleName = passesModuleName
			self.packageName = packageName
			self.dependencies = dependencies
			self.activeCompilationConditions = activeCompilationConditions
			self.files = files
		}
	}

	private struct Graph: Encodable {
		let seed: UInt64
		/// Whether the graph was split across modules, which the script runs as Bazel does; one module otherwise.
		let isSplit: Bool
		let modules: [Module]
	}

	static let directory = ProcessInfo.processInfo.environment["SAFEDI_GRAPH_FUZZER_ACCEPTED_FIXTURES"].flatMap { $0.isEmpty ? nil : URL(fileURLWithPath: $0) }

	/// Writes `modules`, a graph of `seed` the tool accepted, when `directory` is set. A file that cannot be written
	/// fails the run, so no accepted graph goes unproved without a word.
	static func write(seed: UInt64, isSplit: Bool, modules: [Module]) throws {
		guard let directory else { return }
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.sortedKeys]
		try encoder.encode(Graph(seed: seed, isSplit: isSplit, modules: modules))
			.write(to: directory.appendingPathComponent("\(seed)-\(UUID().uuidString).json"))
	}

	/// Marks `seed` as one whose graph the tool rejected, as the corpus draws some by design, when `directory` is set: the
	/// proof names the seed and has nothing of it to prove, where a seed with neither a graph nor this mark is an accepted
	/// graph that went missing.
	static func writeRejected(seed: UInt64) throws {
		guard let directory else { return }
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		try Data().write(to: directory.appendingPathComponent("\(seed).rejected"))
	}

	/// Where `SAFEDI_GRAPH_FUZZER_DRAWN_FIXTURES` names a directory, the first graph each seed runs, the drawn graph, is
	/// written there as `<seed>.json` before the tool judges it, accepted or not, in the format `write` uses: a fixed
	/// sample of what the fuzzer draws, which a release's built tool generates outside the harness. A seed's later graphs
	/// (renamed and reordered copies, a remedy's graphs) leave the file as it is. Unset, nothing is written.
	static let drawnDirectory = ProcessInfo.processInfo.environment["SAFEDI_GRAPH_FUZZER_DRAWN_FIXTURES"].flatMap { $0.isEmpty ? nil : URL(fileURLWithPath: $0) }

	/// Writes `modules`, the graph `seed` draws, to `drawnDirectory` before the tool runs, unless the seed has one there.
	static func writeDrawn(seed: UInt64, isSplit: Bool, modules: [Module]) throws {
		guard let drawnDirectory else { return }
		try FileManager.default.createDirectory(at: drawnDirectory, withIntermediateDirectories: true)
		let file = drawnDirectory.appendingPathComponent("\(seed).json")
		guard !FileManager.default.fileExists(atPath: file.path) else { return }
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.sortedKeys]
		do {
			try encoder.encode(Graph(seed: seed, isSplit: isSplit, modules: modules)).write(to: file, options: .withoutOverwriting)
		} catch CocoaError.fileWriteFileExists {
			// Another run of the same seed wrote it first.
		}
	}

	/// Writes `modules`, the split graph `seed` draws, to `drawnDirectory`, leaving out each module SafeDI does not run for.
	static func writeDrawn(seed: UInt64, moduleFixtures: [ModuleFixture]) throws {
		guard drawnDirectory != nil else { return }
		let runModules = moduleFixtures.filter(\.runsSafeDI)
		let runModuleNames = Set(runModules.map(\.name))
		try writeDrawn(seed: seed, isSplit: true, modules: runModules.map { Module($0, runModules: runModuleNames) })
	}

	/// Writes `modules`, a split graph of `seed` the tool accepted, leaving out each module SafeDI does not run for.
	static func write(seed: UInt64, moduleFixtures: [ModuleFixture]) throws {
		guard directory != nil else { return }
		let runModules = moduleFixtures.filter(\.runsSafeDI)
		let runModuleNames = Set(runModules.map(\.name))
		try write(seed: seed, isSplit: true, modules: runModules.map { Module($0, runModules: runModuleNames) })
	}
}
