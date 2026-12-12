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

/// The public mock corpus's roll of the tag-first fold, drawn only where its switch is on, so that the corpus draws none of
/// it and its pins stand: `GraphFuzzerPublicMockDraw.drawReenteredFillReadingLabelDeclaredInCycle` draws a public mock's
/// fill that builds the called mock again from cycles whose members declare the label it reads, which a mock laid out from
/// node records refused (`TypeFactsGraph.fillReentryHidings`' `.closesCycle`, "mock keeps tree") until the fold recorded
/// the first declaration every path meets. Each named seed is generated, compiled, and compared by value with the mock the
/// walk lays out: values, identities and creation order.
struct SafeDIToolGraphFuzzerReenteredFillFoldTests: ~Copyable {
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
	func publicMockCorpus_drawsReenteredFillReadingLabelDeclaredInCycle_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		let seeds = (0..<UInt64(SafeDIToolGraphFuzzerTests.publicMockCorpusSeedCount)).filter { seed in
			GraphFuzzerPublicMockDraw.$drawsReenteredFillDeclaredInCycle.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateMockPublic]).swiftFileContent.joined(separator: "\n")
			}.contains("_FoldRoot:")
		}
		#expect(seeds.count == 535)
	}

	@Test(arguments: [UInt64(0), 3, 5])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValues_whenReenteredFillReadsLabelDeclaredInCycle(seed: UInt64) async throws {
		// With the fold reverted (`TypeFactsFillReentryHidings.swift` as it was before it), seeds 0 and 5 are rejected:
		// "SafeDI cannot yet generate code for `S0_FoldRoot`: mock keeps tree (treeCheck)."
		let fixture = GraphFuzzerPublicMockDraw.$drawsReenteredFillDeclaredInCycle.withValueInItsOwnFrame(true) {
			GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateMockPublic])
		}
		let prefix = "S\(seed)_"
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("\(prefix)FoldRoot:"))
		let toolRuns = try await GraphFuzzerOracle.toolRuns(of: fixture, renamings: [])
		guard case .accepted = toolRuns.firstOutcome else {
			Issue.record("seed \(seed) is rejected: \(toolRuns.firstOutcome)")
			return
		}
		let failures = try await GraphFuzzerOracle.compilationFailures(of: [toolRuns])
		#expect(failures.isEmpty, "\(failures.values.map { String(describing: $0) }.joined(separator: "\n"))")
		let storingFixture = GraphFuzzerPublicMockDraw.$drawsReenteredFillDeclaredInCycle.withValueInItsOwnFrame(true) {
			GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateMockPublic], storingEveryParameter: true)
		}
		let fileModules = try #require(storingFixture.modules)
		// Every module of a named seed's graph has a package, which `ModuleFixture` names.
		#expect(storingFixture.modulesOmittingPackageName.isEmpty)
		let presentModules = GraphFuzzerModule.allCases.filter(Set(fileModules).contains)
		let modules = presentModules.map { module in
			ModuleFixture(
				name: module.name,
				packageName: module.packageName,
				swiftFileContentByFilePath: Dictionary(uniqueKeysWithValues: fileModules.indices.filter { fileModules[$0] == module }.map { (storingFixture.fileNames[$0], storingFixture.swiftFileContent[$0]) }),
				dependencies: module.dependencies.filter(presentModules.contains).map(\.name),
			)
		}
		let walkOutput = try await NodeRecordsChecks.$pinnedLaysOutMockRoots.withValue(false) { [modules] in
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		let recordsOutput = try await NodeRecordsChecks.$pinnedLaysOutMockRoots.withValue(true) { [modules] in
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: recordsOutput, modules: modules),
			knownRight: DifferentialValuePath(output: walkOutput, modules: modules),
			probes: [DifferentialValueProbe("\(prefix)FoldRoot.mock()")],
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
