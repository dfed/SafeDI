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
@testable import SafeDICore
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// The count of fallbacks to the place tree (`TreeFallback`) on the per-root scaling shapes at their smaller points, with
/// every switch as it ships. Each kind and reason is pinned in `baseline`: a change that builds one more tree fails, and a
/// change that builds fewer lowers its pin in the same change, so the count only falls. The count expires with the tree:
/// when a kind's count reaches zero everywhere, its case is removed from `TreeFallback` with the code that reached it.
struct SafeDIToolTreeFallbackCountTests: ~Copyable {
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

	@Test
	mutating func generate_buildsTreesBaselineCounts_onEveryPerRootScalingShape() async throws {
		var counts = [String: Int]()
		for (name, shape) in [
			("callingPublicMock", SafeDIToolPerRootScalingTests.callingPublicMock),
			("rootsSharingChain", SafeDIToolPerRootScalingTests.rootsSharingChain),
			("rootsSharingChainAndCallingPublicMock", SafeDIToolPerRootScalingTests.rootsSharingChainAndCallingPublicMock),
		] {
			for fallback in try await fallbacks(generating: shape.modules(shape.rootCount, shape.sharedCount)) {
				counts["\(name): \(fallback.kind)" + (fallback.reason.isEmpty ? "" : " (\(fallback.reason))"), default: 0] += 1
			}
		}
		#expect(counts == Self.baseline)
	}

	@Test
	mutating func generate_buildsNoMockRootTree_whenAnotherModuleCallsPublicMockItsModuleLeavesUnbuilt() async throws {
		for integration in MultiModuleIntegration.allCases {
			let (stream, continuation) = AsyncStream.makeStream(of: String.self)
			var filesMade = [URL]()
			defer { filesToDelete += filesMade }
			try await TreeFallbackObservation.$mockRootTreeObserver.withValue(TaskLocalFunction { root in continuation.yield(root) }) {
				_ = try await executeSafeDIToolMultiModuleTest(
					modules: [
						ModuleFixture(name: "Feat", packageName: "App", swiftFileContent: [
							"""
							@Instantiable(generateMock: .public)
							public struct Panel: Instantiable {
							    public init(child: Child) {
							        self.child = child
							    }

							    @Instantiated let child: Child
							}
							""",
							"""
							@Instantiable
							struct Child: Instantiable {
							    init() {}
							}
							""",
						]),
						ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
							"""
							import Feat

							@Instantiable(generateMock: true)
							public struct Screen: Instantiable {
							    public init(panel: Panel) {
							        self.panel = panel
							    }

							    @Instantiated let panel: Panel
							}
							""",
						], dependencies: ["Feat"]),
					],
					integration: integration,
					compileVerification: .skipped,
					filesToDelete: &filesMade,
				)
			}
			continuation.finish()
			var rootsWithTrees = [String]()
			for await root in stream {
				rootsWithTrees.append(root)
			}
			#expect(rootsWithTrees == [], "\(integration)")
		}
	}

	@Test
	func treeFallback_namesEachKindApart_forEveryCase() {
		let fallbacks: [TreeFallback] = [
			.productionRootTree(.reader(.dotGraph)),
			.seamWorldRootTree(.seamWorld),
			.seamOwnRootTree(.signatureReadsTree),
			.seamOwnRootTree(.passedUpPlacesNotReadFromFacts),
			.seamOwnRootTree(.ownSitesNotReadFromFacts),
			.seamOwnRootTree(.seamWorldLayoutSwitchedOff),
			.seamOwnRootTree(.readersOfEveryTree([.reader(.dotGraph), .seamWorld])),
			.seamOwnRootTree(.cycleMemberBuiltOneWay),
			.seamOwnRootTree(.cycleReadsValueOnlyIfAvailable),
			.seamOwnRootTree(.recordsRefused(.notLaidOut)),
			.seamOwnRootTree(.cycleWithoutVariants),
			.seamOwnRootTree(.notLaidOut),
			.cycleVariantTreeView,
			.mockKeepsTree(.treeNames),
			.mockTreeCheck(.fills),
			.mockCallsNeedTree,
			.mockPublicMockNeedsTree,
			.mockPublicMockHolesDeclined(.siteBesideCycle),
			.mockBuiltAfterRecordsRefused(.notLaidOut),
			.mockBuiltAfterRecordsRefused(nil),
			.drawnGraphTree,
			.publicMockPlanTree(.callThatNeedsTree),
			.publicMockPlanTree(.declined([.holes(.siteBesideCycle), .calls(.unread), .fills(.unread)])),
			.publicMockPlanTree(.refused(.erasedInstantiator)),
		]
		#expect(fallbacks.map { "\($0.kind): \($0.reason)" } == [
			"production root tree: DOT graph",
			"seam-world root tree: seam world",
			"seam own root tree: signature reads tree",
			"seam own root tree: passed-up places not read from facts",
			"seam own root tree: own sites not read from facts",
			"seam own root tree: seam world layout switched off",
			"seam own root tree: DOT graph, seam world",
			"seam own root tree: cycle member built one way",
			"seam own root tree: cycle reads value only if available",
			"seam own root tree: notLaidOut",
			"seam own root tree: cycle without variants",
			"seam own root tree: not laid out",
			"cycle variant tree view: ",
			"mock keeps tree: treeNames",
			"mock tree check: fills",
			"mock calls need tree: ",
			"public mock needs tree: ",
			"public mock holes declined: siteBesideCycle",
			"mock built after records refused: notLaidOut",
			"mock built after records refused: no refusal recorded",
			"drawn graph tree: ",
			"public mock plan tree: call that needs tree",
			"public mock plan tree: holes: siteBesideCycle, calls: unread, fills: unread",
			"public mock plan tree: erasedInstantiator",
		])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Each fallback's count, by shape, kind and reason.
	/// Empty: the called public mock of the shapes that call one holds only a hole site of its own, which its facts' builders
	/// bind with no tree.
	private static let baseline = [String: Int]()

	/// The fallbacks generating `modules` makes, in no order.
	private mutating func fallbacks(generating modules: [ModuleFixture]) async throws -> [TreeFallback] {
		let (stream, continuation) = AsyncStream.makeStream(of: TreeFallback.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		try await TreeFallbackObservation.$observer.withValue(TaskLocalFunction { _, fallback in continuation.yield(fallback) }) {
			_ = try await executeSafeDIToolMultiModuleTest(
				modules: modules,
				integration: .moduleInfo,
				compileVerification: .skipped,
				filesToDelete: &filesMade,
			)
		}
		continuation.finish()
		var fallbacks = [TreeFallback]()
		for await fallback in stream {
			fallbacks.append(fallback)
		}
		return fallbacks
	}
}
