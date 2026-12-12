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

/// The public mock corpus's roll of a call closing a cycle on a loop member another body places, in a root built two ways,
/// drawn only where its switch is on, so that the corpus draws none of it and its pins stand:
/// `GraphFuzzerPublicMockDraw.drawLoopMateMadeAgainInClosersBody` draws `MateRoot`, whose `MateMid` closes a cycle on the
/// root's `mateT0Builder` and makes its mate `anyMateT2Builder` again. Production named that rebinding from `MateMid`'s
/// body, which wraps no `anyMateT2Builder`, so the cycle beneath it was handed `nil` for `mateT0Builder`. The root's mock
/// builds the same tree as 2.4.5 does, so each named seed compares what production hands that cycle with what the mock
/// hands it.
struct SafeDIToolGraphFuzzerMateMadeAgainDrawTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test
	func publicMockCorpus_drawsLoopMateMadeAgainInClosersBody_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		let seeds = (0..<UInt64(SafeDIToolGraphFuzzerTests.publicMockCorpusSeedCount)).filter { seed in
			GraphFuzzerPublicMockDraw.$drawsLoopMateMadeAgainInClosersBody.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateMockPublic]).swiftFileContent.joined(separator: "\n")
			}.contains("_MateRoot:")
		}
		#expect(seeds.count == 536, "\(seeds.prefix(30))")
	}

	@Test(arguments: [UInt64(2), 3, 8, 12, 15, 17])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func init_handsCycleBeneathMateMadeAgainWhatMockHandsIt_whenCallClosingOnMemberInAnotherBodyMakesMateAgain(seed: UInt64) async throws {
		let fixture = GraphFuzzerPublicMockDraw.$drawsLoopMateMadeAgainInClosersBody.withValueInItsOwnFrame(true) {
			GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateMockPublic])
		}
		let prefix = "S\(seed)_"
		let source = fixture.swiftFileContent.joined(separator: "\n")
		#expect(source.contains("\(prefix)MateRoot:"))
		let toolRuns = try await GraphFuzzerOracle.toolRuns(of: fixture, renamings: [])
		guard case .accepted = toolRuns.firstOutcome else {
			Issue.record("seed \(seed) is rejected: \(toolRuns.firstOutcome)")
			return
		}
		let failures = try await GraphFuzzerOracle.compilationFailures(of: [toolRuns])
		#expect(failures.isEmpty, "\(failures.values.map { String(describing: $0) }.joined(separator: "\n"))")
		let fileModules = try #require(fixture.modules)
		// Every module of a named seed's graph has a package, which `ModuleFixture` names.
		#expect(fixture.modulesOmittingPackageName.isEmpty)
		let presentModules = GraphFuzzerModule.allCases.filter(Set(fileModules).contains)
		let modules = presentModules.map { module in
			ModuleFixture(
				name: module.name,
				packageName: module.packageName,
				swiftFileContentByFilePath: Dictionary(uniqueKeysWithValues: fileModules.indices.filter { fileModules[$0] == module }.map { (fixture.fileNames[$0], fixture.swiftFileContent[$0]) }),
				dependencies: module.dependencies.filter(presentModules.contains).map(\.name),
			)
		}
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let path = try DifferentialValuePath(output: output, modules: modules)
		let mid = source.contains("let mateMid: \(prefix)MateMid\n") ? ".mateMid" : ".mateMid.instantiate()"
		func probe(named name: String, through route: String, reading reads: [String]) -> DifferentialValueProbe {
			func expression(_ root: String) -> String {
				"{ let t0 = \(root)\(route).mateT0Builder.instantiate(); let t2 = t0.anyMateT2Builder?.instantiate().value; return [\(reads.map { "t2?\($0) != nil" }.joined(separator: ", "))] }()"
			}
			return DifferentialValueProbe(name: name, expression: expression("\(prefix)MateRoot()"), knownRightExpression: expression("\(prefix)MateRoot.mock()"))
		}
		try await expectDifferentialValuesAgree(
			feature: path,
			knownRight: path,
			probes: [
				probe(named: "builder handed to the cycle beneath the mate made again", through: ".mateT0Builder.instantiate().mateMidBuilder.instantiate()", reading: [".mateT0Builder", ".mateT3.mateT0Builder", ".mateT3.mateT1Builder.instantiate().mateT2Builder.instantiate().mateT0Builder"]),
				probe(named: "builder handed to the cycle beneath the root's mid", through: "\(mid).mateT0Builder.instantiate().mateMidBuilder.instantiate()", reading: [".mateT0Builder", ".mateT3.mateT0Builder"]),
			],
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
