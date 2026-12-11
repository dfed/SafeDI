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
@testable import SafeDIToolTestSupport

/// The combination draw: every set of three features generation treats differently, drawn touching on one branch
/// (`GraphFuzzerCombination`). The corpora draw none of it; the combination hunt draws it, and compares the values of the
/// graphs the tool accepts with 2.4.5's.
struct SafeDIToolGraphFuzzerCombinationTests {
	@Test
	func combinations_listEveryTripleOnce() {
		let triples = GraphFuzzerCombinationFeature.triples
		#expect(triples.count == 969)
		#expect(Set(triples.map { Set($0) }).count == triples.count)
	}

	@Test
	func combinations_drawEachFeatureOfTheTriple_onTheBranch() {
		// Each feature leaves a spelling on the branch, so a draw that dropped one would show here.
		func spells(_ feature: GraphFuzzerCombinationFeature, in source: String) -> Bool {
			switch feature {
			case .instantiator: source.contains("Instantiator<")
			case .sendableWrapper: source.contains("SendableInstantiator<") || source.contains("SendableLazilyInstantiated<") || source.contains("@MainActor")
			case .lazilyInstantiated: source.contains("LazilyInstantiated<")
			case .actor: source.contains("@MainActor") || source.contains("actor S")
			case .cycle: source.contains("aBuilder") || source.contains("bBuilder") || source.contains("aLazy") || source.contains("bLazy")
			case .lazyMember: source.contains("@Instantiated let v: LazilyInstantiated<") || source.contains("@Instantiated let v: SendableLazilyInstantiated<")
			case .rename: source.contains("fulfilledByDependencyNamed: \"v\"")
			case .onlyIfAvailable: source.contains("onlyIfAvailable: true")
			case .forwarded: source.contains("@Forwarded let f:")
			case .defaultValue: source.contains("flag: Int") || source.contains("countedDefault:")
			case .passedOverride: source.contains("vAtB") || source.contains("@Received let v:") || source.contains("@Received(onlyIfAvailable: true) let v:")
			case .typeErased: source.contains("any S")
			case .sameLabelTwice: source.contains("_V2")
			case .seam: source.contains("generateDependencyTree: true")
			case .holeAndFill: source.contains("_Fill")
			case .publicMock: source.contains("generateMock: .public")
			case .secondModule: source.contains("// module:") || source.contains("import FuzzFeature")
			case .autoclosure: source.contains("@autoclosure")
			case .sendableFunction: source.contains("Sendable")
			}
		}
		var missing = [String]()
		for (index, triple) in GraphFuzzerCombinationFeature.triples.enumerated() {
			let combination = GraphFuzzerCombination(features: triple)
			// Some features sit on the branch only in some draws, so each triple gets a few.
			let sources = (0..<UInt64(8)).map { draw in
				GraphFuzzerGenerator.$drawnCombination.withValue(combination) {
					GraphFuzzerGenerator.fixture(forSeed: UInt64(index * 1_000) + draw, features: combination.isSplit ? [.generateDependencyTree] : []).swiftFileContent.joined(separator: "\n")
				}
			}
			for feature in combination.features where !sources.contains(where: { spells(feature, in: $0) }) {
				missing.append("\(triple.map(\.rawValue).joined(separator: "+")): \(feature.rawValue)")
			}
		}
		#expect(missing == [])
	}

	@Test(arguments: [0, 212, 448, 561])
	func generate_acceptsCombinationAndCompiles_forTriple(index: Int) async throws {
		// A triple in one module with no rejection among its first draws: the tool accepts it, and its output compiles.
		let combination = GraphFuzzerCombination(features: GraphFuzzerCombinationFeature.triples[index])
		var acceptedOne = false
		for draw in 0..<UInt64(8) where !acceptedOne {
			let fixture = GraphFuzzerGenerator.$drawnCombination.withValue(combination) {
				GraphFuzzerGenerator.fixture(forSeed: UInt64(index * 1_000) + draw, features: combination.isSplit ? [.generateDependencyTree] : [])
			}
			guard fixture.modules == nil else { continue }
			var files = [String: String]()
			for (fileIndex, content) in fixture.swiftFileContent.enumerated() {
				files[String(format: "F%03d.swift", fileIndex)] = content
			}
			var filesToDelete = [URL]()
			defer { for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			} }
			let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			acceptedOne = output.generatedFiles?.isEmpty == false
		}
		#expect(acceptedOne)
	}

	/// The combination hunt: `SAFEDI_COMBINATION_DRAWS` graphs of each triple (of those from `SAFEDI_COMBINATION_FROM` to
	/// `SAFEDI_COMBINATION_TO`), run through the tool. Prints, per triple, how many it accepted and why it refused the
	/// rest, then the triples with none accepted; the tool's run writes each accepted graph where `SAFEDI_GRAPH_FUZZER_ACCEPTED_FIXTURES`
	/// names, for the value kit. Off without the variable.
	@Test
	func combinationHunt() async throws {
		let environment = ProcessInfo.processInfo.environment
		guard let perTriple = environment["SAFEDI_COMBINATION_DRAWS"].flatMap(Int.init) else { return }
		let triples = GraphFuzzerCombinationFeature.triples
		let range = (environment["SAFEDI_COMBINATION_FROM"].flatMap(Int.init) ?? 0)..<min(triples.count, environment["SAFEDI_COMBINATION_TO"].flatMap(Int.init) ?? triples.count)
		var lines = [String]()
		var zeros = [String]()
		for tripleIndex in range {
			let combination = GraphFuzzerCombination(features: triples[tripleIndex])
			var accepted = 0
			var refusals = [String: Int]()
			for draw in 0..<perTriple {
				let seed = UInt64(tripleIndex * 1_000 + draw)
				let fixture = GraphFuzzerGenerator.$drawnCombination.withValue(combination) {
					GraphFuzzerGenerator.fixture(forSeed: seed, features: combination.isSplit ? [.generateDependencyTree] : [])
				}
				switch try await GraphFuzzerOracle.toolOutcome(of: fixture) {
				case let .rejected(diagnostics):
					let firstError = diagnostics.split(separator: "\n").first { $0.contains("error") }.map(String.init) ?? String(diagnostics.prefix(160))
					let key = firstError
						.replacingOccurrences(of: #"S\d+_"#, with: "S_", options: String.CompareOptions.regularExpression)
						.replacingOccurrences(of: #"^.*?error: "#, with: "", options: String.CompareOptions.regularExpression)
					refusals[String(key.prefix(160)), default: 0] += 1
				case .accepted:
					// The tool's run writes the graph where `SAFEDI_GRAPH_FUZZER_ACCEPTED_FIXTURES` names.
					accepted += 1
				}
			}
			let name = triples[tripleIndex].map(\.rawValue).joined(separator: "+")
			if accepted == 0 {
				zeros.append(name)
			}
			lines.append("COMBINATION\t\(tripleIndex)\t\(name)\t\(accepted)/\(perTriple)\t" + refusals.sorted { ($0.value, $1.key) > ($1.value, $0.key) }.map { "\($0.value)x \($0.key)" }.joined(separator: " | "))
		}
		print((lines + ["COMBINATION ZEROS \(zeros.count): " + zeros.joined(separator: ", ")]).joined(separator: "\n"))
	}
}
