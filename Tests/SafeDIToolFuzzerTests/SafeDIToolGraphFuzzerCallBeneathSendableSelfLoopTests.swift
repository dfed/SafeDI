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

/// The public mock corpus's draw of a call of a public mock beneath a mock that builds itself again through a
/// `SendableInstantiator` (`GraphFuzzerPublicMockDraw.drawCallBeneathSendableSelfLoop`): `LapPanel` builds itself again
/// through `SendableInstantiator<LapPanel>` and builds `LapBadge`, another module's public mock, so that the call is built
/// inside the loop's `@Sendable` function and outside it at the root. The named seeds generate code that compiles, lay the
/// mock out from node records and compare its values with the walk's. The corpus draws none of it
/// (`drawsCallBeneathSendableSelfLoop`), so these tests switch the draw on.
struct SafeDIToolGraphFuzzerCallBeneathSendableSelfLoopTests: ~Copyable {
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
	func publicMockCorpus_drawsCallBeneathSendableSelfLoop_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		var publicPanel = 0
		var sendableBadgeBuilder = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.publicMockCorpusSeedCount) {
			let source = GraphFuzzerPublicMockDraw.$drawsCallBeneathSendableSelfLoop.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateMockPublic]).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_LapPanel:") else { continue }
			drawn += 1
			publicPanel += source.contains("@Instantiable(generateMock: .public)\npublic final class S\(seed)_LapPanel") ? 1 : 0
			sendableBadgeBuilder += source.contains("SendableInstantiator<S\(seed)_LapBadge>") ? 1 : 0
		}
		#expect(drawn == 195)
		#expect(publicPanel == 103)
		#expect(sendableBadgeBuilder == 53)
	}

	@Test(arguments: [UInt64(4), 8, 37, 38, 39, 45, 49, 56, 63, 66, 69, 87])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_compilesAndBuildsWalksValues_whenPublicMockCallIsBuiltBeneathSendableSelfLoop(seed: UInt64) async throws {
		// The first twelve seeds below 100 that draw the shape and whose base graph the tool accepts (32, 52 and 76 draw
		// it in a graph the tool rejects for another reason). With the call's functions taking the places, 4, 37, 39, 63 and
		// 66 do not compile: the root's plain closure override is handed in the `Sendable` places, or the loop's function
		// declares the call's override as a plain closure while its configuration holds a `@Sendable` one.
		let fixture = GraphFuzzerPublicMockDraw.$drawsCallBeneathSendableSelfLoop.withValueInItsOwnFrame(true) {
			GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateMockPublic], storingEveryParameter: true)
		}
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
		let walkOutput = try await generatingMocksByTheWalk { [modules] in
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
		let recordsOutput = try await NodeRecordsChecks.$pinnedLaysOutMockRoots.withValue(true) { [modules] in
			try await NodeRecordsChecks.$pinnedRecordsFilledCalls.withValue(true) {
				try await NodeRecordsChecks.$pinnedSharesMockWorlds.withValue(true) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
				}
			}
		}
		let panel = "S\(seed)_LapPanel"
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: recordsOutput, modules: modules),
			knownRight: DifferentialValuePath(output: walkOutput, modules: modules),
			probes: [
				DifferentialValueProbe("\(panel).mock()"),
				DifferentialValueProbe("\(panel).mock().lapBadgeBuilder.instantiate()"),
				DifferentialValueProbe("\(panel).mock().lapPanelBuilder.instantiate()"),
				DifferentialValueProbe("\(panel).mock().lapPanelBuilder.instantiate().lapBadgeBuilder.instantiate()"),
				DifferentialValueProbe("\(panel).mock().lapPanelBuilder.instantiate().lapPanelBuilder.instantiate().lapBadgeBuilder.instantiate()"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
