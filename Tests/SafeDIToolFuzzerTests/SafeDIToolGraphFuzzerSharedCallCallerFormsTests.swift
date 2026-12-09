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

/// The public mock corpus's draw of two mocked consumers that call one public mock whose fill captures a value they
/// declare in two forms (`GraphFuzzerPublicMockDraw.drawCallerValueFormsOfSharedCall`): `ShareValueRoot` declares
/// `shareToken` by value and `ShareLazyRoot` lazily, and `ShareLive`, the fill of `ShareCall`'s place, receives it. The
/// named seeds lay the mocks out from node records with mock worlds shared and compare their values, identities and
/// creation order with the walk's, with and without an override of `shareToken`. The corpus draws none of it
/// (`drawsCallerValueFormsOfSharedCall`), so these tests switch the draw on.
struct SafeDIToolGraphFuzzerSharedCallCallerFormsTests: ~Copyable {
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
	func publicMockCorpus_drawsCallerValueFormsOfSharedCall_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		var valueRootFirst = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.publicMockCorpusSeedCount) {
			let source = GraphFuzzerPublicMockDraw.$drawsCallerValueFormsOfSharedCall.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateMockPublic]).swiftFileContent.joined(separator: "\n")
			}
			guard let valueRoot = source.range(of: "_ShareValueRoot:"), let lazyRoot = source.range(of: "_ShareLazyRoot:") else { continue }
			drawn += 1
			if valueRoot.lowerBound < lazyRoot.lowerBound {
				valueRootFirst += 1
			}
		}
		#expect(drawn == 542)
		#expect(valueRootFirst == 265)
	}

	@Test(arguments: [UInt64(134), 408, 485, 826])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValuesWithSharedWorlds_whenMockRootsDeclareValueTheFillCapturesInTwoForms(seed: UInt64) async throws {
		// Seeds 134, 408 and 485 fail with the part of `ShareCall`'s call made in one root's world and read in the
		// other's: the lazy root's fill is handed the wrapper where it takes the value, or the value root's the wrapper's
		// instance, and the feature's code does not compile. Seed 826 draws the `SendableLazilyInstantiated` form.
		let fixture = GraphFuzzerPublicMockDraw.$drawsCallerValueFormsOfSharedCall.withValueInItsOwnFrame(true) {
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
		let walkOutput = try await NodeRecordsChecks.$pinnedLaysOutMockRoots.withValue(false) { [modules] in
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		let recordsOutput = try await NodeRecordsChecks.$pinnedLaysOutMockRoots.withValue(true) { [modules] in
			try await NodeRecordsChecks.$pinnedRecordsFilledCalls.withValue(true) {
				try await NodeRecordsChecks.$pinnedSharesMockWorlds.withValue(true) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
				}
			}
		}
		let prefix = "S\(seed)_"
		let override = ".init(shareToken: { \(prefix)ShareToken() })"
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: recordsOutput, modules: modules),
			knownRight: DifferentialValuePath(output: walkOutput, modules: modules),
			probes: ["ShareValueRoot", "ShareLazyRoot"].flatMap { root in
				[
					DifferentialValueProbe("\(prefix)\(root).mock()"),
					DifferentialValueProbe("\(prefix)\(root).mock(safeDIOverrides: \(override))"),
				]
			},
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
