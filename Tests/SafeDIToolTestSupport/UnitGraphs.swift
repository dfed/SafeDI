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
import Synchronization
import Testing
@testable import SafeDIToolLibrary

/// Census only (the everything copy): where `SAFEDI_UNIT_GRAPHS` names a directory, each test's graph is written there as
/// one JSON file, in the shape `GraphFuzzerAcceptedFixtures` writes a fuzzer graph (`seed`, `isSplit`, `modules`) plus
/// `test`, the test's id: the union of the modules the test's accepted runs of `generate` were handed, each with the
/// modules whose `.safedi` files its run read. A module run without `--module-name` is named `Module`. The file is written
/// again after each run, so it holds every run the test made.
enum UnitGraphs {
	static let directory = ProcessInfo.processInfo.environment["SAFEDI_UNIT_GRAPHS"].flatMap { $0.isEmpty ? nil : URL(fileURLWithPath: $0) }

	private struct TestGraph {
		var modules = [String: GraphFuzzerAcceptedFixtures.Module]()
		var moduleNameByModuleInfoPath = [String: String]()
	}

	private struct Graph: Encodable {
		let seed: UInt64
		let isSplit: Bool
		let modules: [GraphFuzzerAcceptedFixtures.Module]
		let test: String
	}

	private static let graphs = Mutex([String: TestGraph]())

	/// Adds the module `arguments` runs `generate` for to the current test's graph, and writes the graph.
	static func record(arguments: [String]) {
		guard let directory, let test = Test.current?.id.description, let generate = try? Generate.parse(arguments) else { return }
		let moduleName = generate.moduleName ?? "Module"
		var filePaths = (try? generate.swiftSourcesFilePath.map { try String(contentsOfFile: $0, encoding: .utf8).parsedPathListCSV() }) ?? []
		for include in generate.include {
			let enumerator = FileManager.default.enumerator(atPath: include)
			while let relativePath = enumerator?.nextObject() as? String {
				if relativePath.hasSuffix(".swift") {
					filePaths.append((include as NSString).appendingPathComponent(relativePath))
				}
			}
		}
		let directoryOfFiles = commonDirectory(of: filePaths)
		var files = [String: String]()
		for path in filePaths {
			guard let content = try? String(contentsOfFile: path, encoding: .utf8) else { continue }
			files[String(path.dropFirst(directoryOfFiles.count)).trimmingPrefix("/").description] = content
		}
		let moduleInfoPaths = [generate.dependentModuleInfoFilePath, generate.transitiveModuleInfoFilePath].compactMap { csvPath in
			csvPath.flatMap { try? String(contentsOfFile: $0, encoding: .utf8).parsedPathListCSV() }
		}.flatMap(\.self)
		let graph = graphs.withLock { graphs -> Graph in
			var testGraph = graphs[test, default: TestGraph()]
			if let moduleInfoOutput = generate.moduleInfoOutput {
				testGraph.moduleNameByModuleInfoPath[moduleInfoOutput] = moduleName
			}
			let dependencies = Set(moduleInfoPaths.map { testGraph.moduleNameByModuleInfoPath[$0] ?? (($0 as NSString).lastPathComponent as NSString).deletingPathExtension }).sorted()
			let previous = testGraph.modules[moduleName]
			testGraph.modules[moduleName] = GraphFuzzerAcceptedFixtures.Module(
				name: moduleName,
				passesModuleName: generate.moduleName != nil,
				packageName: generate.packageName ?? "",
				dependencies: Set(dependencies + (previous?.dependencies ?? [])).sorted(),
				activeCompilationConditions: generate.activeCompilationConditions,
				files: (previous?.files ?? [:]).merging(files, uniquingKeysWith: { _, new in new }),
			)
			graphs[test] = testGraph
			let modules = testGraph.modules.values.sorted { $0.name < $1.name }
			return Graph(seed: 0, isSplit: modules.count > 1, modules: modules, test: test)
		}
		let fileName = String(test.map { $0.isLetter || $0.isNumber || $0 == "." || $0 == "-" ? $0 : "_" }.prefix(200)) + ".json"
		try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.sortedKeys]
		try? encoder.encode(graph).write(to: directory.appendingPathComponent(fileName))
	}

	private static func commonDirectory(of paths: [String]) -> String {
		guard let first = paths.first else { return "" }
		var components = (first as NSString).deletingLastPathComponent.split(separator: "/", omittingEmptySubsequences: false)
		for path in paths.dropFirst() {
			let other = (path as NSString).deletingLastPathComponent.split(separator: "/", omittingEmptySubsequences: false)
			let shared = zip(components, other).prefix { $0 == $1 }.count
			components = Array(components.prefix(shared))
		}
		return components.joined(separator: "/")
	}
}
