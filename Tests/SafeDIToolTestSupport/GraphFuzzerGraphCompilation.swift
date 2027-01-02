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
import Testing

/// Which of several graphs can share one compile, for the fuzzer's checks that compile many graphs at once.
///
/// Generated code declares some types once for its module at file scope, such as `__safeDI_SendableConfigured`, whose
/// names no graph's prefix is in. Two graphs that declare one of them can't compile as one module, and a compiler
/// (Swift 6.4.4: "invalid redeclaration", with an error at each use) can take over ten minutes to say so for 50 graphs, each of
/// which compiles in a third of a second alone.
enum GraphFuzzerCompileBatches {
	/// The indices of the graphs that compile together: graphs of one layout, of which no two declare a module's type of
	/// one name. Each batch is in the graphs' order, and the batches in the order of their first graph.
	/// - Parameters:
	///   - layouts: What each graph must share with another to compile beside it.
	///   - moduleTypeNames: The types each graph's generated code declares once for a module (`moduleTypeNames(in:)`).
	static func batches(ofLayouts layouts: [some Hashable], moduleTypeNames: [Set<String>]) -> [[Int]] {
		var batches = [(indices: [Int], moduleTypeNames: Set<String>)]()
		for (index, (layout, names)) in zip(layouts, moduleTypeNames).enumerated() {
			if let batchIndex = batches.firstIndex(where: { layouts[$0.indices[0]] == layout && $0.moduleTypeNames.isDisjoint(with: names) }) {
				batches[batchIndex].indices.append(index)
				batches[batchIndex].moduleTypeNames.formUnion(names)
			} else {
				batches.append(([index], names))
			}
		}
		return batches.map(\.indices)
	}

	/// The names of the types that the code generated for `modules` declares at file scope and names for SafeDI, each with
	/// its module's place among them, since two modules may each declare one name.
	static func moduleTypeNames(in modules: [DifferentialValueModule]) -> Set<String> {
		var names = Set<String>()
		for (moduleIndex, module) in modules.enumerated() {
			for code in module.generatedFiles.values {
				let wholeCode = NSRange(code.startIndex..., in: code)
				for match in declaration.matches(in: code, range: wholeCode) {
					names.insert("\(moduleIndex) " + (code as NSString).substring(with: match.range(at: 1)))
				}
			}
		}
		return names
	}

	private static let declaration = try! NSRegularExpression(
		pattern: #"^(?:(?:nonisolated|public|package|internal|fileprivate|private|final) )*(?:class|struct|enum|protocol|actor|typealias) (__safeDI_\w+)"#,
		options: .anchorsMatchLines,
	)
}

/// Compiles the graphs of a draw with the shared compile check (`verifyModulesCompile`), with `-package-name`,
/// `ExistentialAny` and the verifier's warning filter, and says of each graph what the compiler reports in it.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerGraphCompilation {
	/// One graph the tool accepted: its name, which an error gives, and its modules in dependency order.
	struct Graph: Sendable {
		let name: String
		let modules: [DifferentialValueModule]
	}

	/// What the compile of one graph found.
	enum Finding: Equatable, Sendable {
		/// Every module compiled, without a warning in its generated code.
		case compiles
		/// Nothing was compiled, since the build has nothing to compile against.
		case notCompiled
		/// The first module whose generated code does not compile, and the first line that reports an error.
		case generatedCodeDoesNotCompile(moduleName: String, errorLine: String)
		/// The first module whose generated code draws a warning, and that warning's line.
		case generatedCodeDrawsWarning(moduleName: String, warningLine: String)
	}

	/// What the compiler reports in each of `graphs`, in their order.
	///
	/// Graphs that can share a compile (`GraphFuzzerCompileBatches`) share one. Where one does not compile, each of its
	/// graphs is compiled alone, so that a failure is its own graph's.
	static func findings(in graphs: [Graph]) async throws -> [Finding] {
		let batches = GraphFuzzerCompileBatches.batches(
			ofLayouts: graphs.map { $0.modules.map(\.layout) },
			moduleTypeNames: graphs.map { GraphFuzzerCompileBatches.moduleTypeNames(in: $0.modules) },
		).map { $0.map { (index: $0, graph: graphs[$0]) } }
		var findings = [Finding?](repeating: nil, count: graphs.count)
		var graphsToCompileAlone = [(index: Int, graph: Graph)]()
		for (batch, batchFindings) in try await zip(batches, findingsOfEach(batches.map { $0.map(\.graph) })) {
			if let batchFindings {
				for ((index, _), finding) in zip(batch, batchFindings) {
					findings[index] = finding
				}
			} else {
				graphsToCompileAlone += batch
			}
		}
		for ((index, graph), finding) in try await zip(graphsToCompileAlone, findingsOfEach(graphsToCompileAlone.map { [$0.graph] })) {
			guard let finding = finding?.first else {
				throw GraphFuzzerInfrastructureError(description: "\(graph.name) compiled alone, and nothing says what the compiler reports")
			}
			findings[index] = finding
		}
		return try zip(graphs, findings).map { graph, finding in
			guard let finding else { throw GraphFuzzerInfrastructureError(description: "\(graph.name) was in no compile") }
			return finding
		}
	}

	private static func findingsOfEach(_ batches: [[Graph]]) async throws -> [[Finding]?] {
		try await GraphFuzzerOracle.valuesInOrder(of: batches, concurrent: ProcessInfo.processInfo.activeProcessorCount) { batch in
			do {
				return try await findingsCompilingTogether(batch)
			} catch let error as SwiftCompilerTimeLimitError {
				throw GraphFuzzerInfrastructureError(description: "\(batch.map(\.name).joined(separator: ", ")): \(error)")
			}
		}
	}

	/// What the compiler reports in each of `batch`, compiled as one, a graph's files told apart by its place in the batch
	/// (`g<index>_`), or `nil` where several graphs do not compile together.
	private static func findingsCompilingTogether(_ batch: [Graph]) async throws -> [Finding]? {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let directory = TestTemporaryDirectory.root.appendingPathComponent("graph-compilation-\(UUID().uuidString)")
		filesToDelete.append(directory)
		var sources = [ModuleCompileSources]()
		for (moduleIndex, module) in batch[0].modules.enumerated() {
			let moduleDirectory = directory.appendingPathComponent(module.name)
			try FileManager.default.createDirectory(at: moduleDirectory, withIntermediateDirectories: true)
			var inputFiles = [URL]()
			var generatedFiles = [String: String]()
			for (graphIndex, graph) in batch.enumerated() {
				for (fileName, content) in graph.modules[moduleIndex].fixtureFiles.sorted(by: { $0.key < $1.key }) {
					let file = moduleDirectory.appendingPathComponent("g\(graphIndex)_\(fileName)")
					try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
					try content.write(to: file, atomically: true, encoding: .utf8)
					inputFiles.append(file)
				}
				for (fileName, content) in graph.modules[moduleIndex].generatedFiles {
					generatedFiles["g\(graphIndex)_\(fileName)"] = content
				}
			}
			sources.append(ModuleCompileSources(
				moduleName: module.name,
				packageName: module.packageName,
				dependencyModuleNames: module.dependencyModuleNames,
				inputSwiftFiles: inputFiles,
				generatedFiles: generatedFiles,
				activeCompilationConditions: [],
				mockConditionalCompilation: nil,
			))
		}
		guard let compilation = try await verifyModulesCompile(sources, recordsIssues: false, passedCheckCache: nil, filesToDelete: &filesToDelete) else {
			return batch.map { _ in .notCompiled }
		}
		if let failure = compilation.failure {
			guard batch.count == 1 else { return nil }
			switch failure.failure {
			case let .inputsFailedOnTheirOwn(result):
				// Fixture source that does not compile on its own is the draw's error, not the generator's.
				throw GraphFuzzerInfrastructureError(description: "The fixture of \(batch[0].name) does not compile on its own: " + firstErrorLine(of: result.stderr + result.stdout))
			case .generatedCodeFailedAlongsideInputs, nil:
				return [.generatedCodeDoesNotCompile(moduleName: failure.moduleName, errorLine: firstErrorLine(of: failure.result.stderr + failure.result.stdout))]
			}
		} else {
			return batch.indices.map { graphIndex in
				let prefix = "g\(graphIndex)_"
				for module in compilation.modules {
					if let warning = module.generatedCodeWarnings.first(where: { $0.contains("/" + prefix) || $0.hasPrefix(prefix) }) {
						return .generatedCodeDrawsWarning(moduleName: module.moduleName, warningLine: warning)
					}
				}
				return .compiles
			}
		}
	}

	/// The first line of `output` that reports an error, or its first line where none does.
	static func firstErrorLine(of output: String) -> String {
		let lines = output.components(separatedBy: "\n")
		return lines.first { $0.contains("error:") } ?? lines.first { !$0.isEmpty } ?? ""
	}
}
