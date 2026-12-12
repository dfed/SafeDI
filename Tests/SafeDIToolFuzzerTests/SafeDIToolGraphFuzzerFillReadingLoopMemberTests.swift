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

/// The public mock corpus's draw of a call of a public mock whose fill reads a loop of builders its caller is built in
/// (`GraphFuzzerPublicMockDraw.drawFillReadingCallersLoopMember`): `LoopFillLive`, the fill of `LoopFillCall`'s place,
/// builds `LoopFillHelper`, which calls `LoopFillCall`'s public mock and receives `loopFillLive`, which `LoopFillRoot`
/// builds. The named seeds lay the mock out from node records and compare its values with the walk's. The corpus draws
/// none of it (`drawsFillReadingCallersLoopMember`), so these tests switch the draw on.
struct SafeDIToolGraphFuzzerFillReadingLoopMemberTests: ~Copyable {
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
	func publicMockCorpus_drawsFillReadingCallersLoopMember_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		var sendableWrapper = 0
		var throughMiddle = 0
		var onlyIfAvailable = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.publicMockCorpusSeedCount) {
			let source = GraphFuzzerPublicMockDraw.$drawsFillReadingCallersLoopMember.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateMockPublic]).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_LoopFillRoot:") else { continue }
			drawn += 1
			sendableWrapper += source.contains("SendableInstantiator<S\(seed)_LoopFillLive>") ? 1 : 0
			throughMiddle += source.contains("_LoopFillMiddle:") ? 1 : 0
			onlyIfAvailable += source.contains("@Received(onlyIfAvailable: true) let loopFillLive") ? 1 : 0
		}
		#expect(drawn == 340)
		#expect(sendableWrapper == 53)
		#expect(throughMiddle == 110)
		#expect(onlyIfAvailable == 99)
	}

	@Test(arguments: [UInt64(11), 19, 25, 26, 28, 37, 56, 63, 87, 293])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValues_whenFillOfPublicMockCallReadsLoopMemberItsCallerIsBuiltIn(seed: UInt64) async throws {
		// Seeds 19, 26, 37, 63 and 87 draw the `SendableInstantiator` loop, whose call is spelled in a function hoisted
		// beneath `LoopFillLive`: with the fill reading `nil` for the loop's rebinding, the feature's code does not compile.
		// Seeds 11, 25 and 28 draw the `Instantiator` loop, and 56 and 293 the `Sendable` loop received only if available.
		let fixture = GraphFuzzerPublicMockDraw.$drawsFillReadingCallersLoopMember.withValueInItsOwnFrame(true) {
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
		let prefix = "S\(seed)_"
		let source = fixture.swiftFileContent.joined(separator: "\n")
		let helper = source.contains("\(prefix)LoopFillMiddle:") ? ".loopFillMiddleBuilder.instantiate().loopFillHelper" : ".loopFillHelperBuilder.instantiate()"
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: recordsOutput, modules: modules),
			knownRight: DifferentialValuePath(output: walkOutput, modules: modules),
			probes: [
				DifferentialValueProbe("\(prefix)LoopFillRoot.mock()"),
				DifferentialValueProbe("(\(prefix)LoopFillRoot.mock().loopFillLive.instantiate()\(helper).loopFillCall.loopFillApi as! \(prefix)LoopFillLive)\(helper)"),
				DifferentialValueProbe("(\(prefix)LoopFillRoot.mock().loopFillCall.loopFillApi as! \(prefix)LoopFillLive)\(helper)"),
				// What the helper inside the fill receives, which describes `nil` where the fill read none.
				DifferentialValueProbe("String(describing: (\(prefix)LoopFillRoot.mock().loopFillLive.instantiate()\(helper).loopFillCall.loopFillApi as! \(prefix)LoopFillLive)\(helper).loopFillLive)"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
