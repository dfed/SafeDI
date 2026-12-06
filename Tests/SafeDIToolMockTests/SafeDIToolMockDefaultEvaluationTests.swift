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
import SafeDICore
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// How often a generated mock evaluates a default-valued parameter's default. A `SafeDIMockConfiguration` evaluates its
/// defaults once, when `mock()` builds its overrides, and every construction an override reaches reads the stored field;
/// a construction beneath an edge the configurations leave out passes no stamp, so the initializer evaluates its own
/// default, once per instance, as production does. The twins are the base corpus's `TwinRoot` draw (seeds 347, 604 and 652): one
/// label declared by value on `TwinFirst` and lazily on `TwinSecond`, on a cycle through `TwinModel`'s instantiator.
struct SafeDIToolMockDefaultEvaluationTests: ~Copyable {
	private var filesToDelete = [URL]()

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_evaluatesOnlyDefaultsNoOverrideReaches_whenLazyTwinOnCycleIsBuiltAgain(rootBuildsFirstByValue: Bool) async throws {
		// Each type takes `stamp: TwinStamp = TwinStamp()`, whose initializer counts. After `mock()`, building every value
		// the mock offers evaluates two defaults, as 2.4.5's mock does: the two `TwinModel`s built lazily beneath a
		// `TwinSecond`, which no override reaches, each evaluate their initializer's own. It fails where a function the
		// cycle closes on builds a configuration of its own (`TwinModel.SafeDIMockConfiguration()`, or one of a type beneath
		// it) instead of reading the one `mock()` built: each such configuration evaluates every default it holds again
		// (2.4.6 and the line at af9301bf9 count 8).
		let firstProperty = rootBuildsFirstByValue ? "twinFirst: TwinFirst" : "twinFirstBuilder: Instantiator<TwinFirst>"
		let fixtureFiles = [
			"TwinStamp.swift": """
			public enum TwinStampCount {
			    nonisolated(unsafe) public static var value = 0
			}

			public final class TwinStamp {
			    public init() {
			        TwinStampCount.value += 1
			    }
			}
			""",
			"TwinRoot.swift": """
			@Instantiable(isRoot: true, generateMock: true)
			public final class TwinRoot: Instantiable {
			    public init(\(firstProperty), twinSecondBuilder: Instantiator<TwinSecond>, stamp: TwinStamp = TwinStamp()) {
			        self.\(rootBuildsFirstByValue ? "twinFirst = twinFirst" : "twinFirstBuilder = twinFirstBuilder")
			        self.twinSecondBuilder = twinSecondBuilder
			    }

			    @Instantiated let \(firstProperty)
			    @Instantiated let twinSecondBuilder: Instantiator<TwinSecond>
			}
			""",
			"TwinFirst.swift": """
			@Instantiable
			public final class TwinFirst: Instantiable {
			    public init(twinModel: TwinModel, twinScreen: TwinScreen, stamp: TwinStamp = TwinStamp()) {
			        self.twinModel = twinModel
			        self.twinScreen = twinScreen
			    }

			    @Instantiated let twinModel: TwinModel
			    @Instantiated let twinScreen: TwinScreen
			}
			""",
			"TwinSecond.swift": """
			@Instantiable
			public final class TwinSecond: Instantiable {
			    public init(twinModel: LazilyInstantiated<TwinModel>, twinScreen: TwinScreen, stamp: TwinStamp = TwinStamp()) {
			        self.twinModel = twinModel
			        self.twinScreen = twinScreen
			    }

			    @Instantiated let twinModel: LazilyInstantiated<TwinModel>
			    @Instantiated let twinScreen: TwinScreen
			}
			""",
			"TwinModel.swift": """
			@Instantiable
			public final class TwinModel: Instantiable {
			    public init(twinSecondBuilder: Instantiator<TwinSecond>, stamp: TwinStamp = TwinStamp()) {
			        self.twinSecondBuilder = twinSecondBuilder
			    }

			    @Instantiated let twinSecondBuilder: Instantiator<TwinSecond>
			}
			""",
			"TwinScreen.swift": """
			@Instantiable
			public final class TwinScreen: Instantiable {
			    public init(twinModel: TwinModel, twinPanel: TwinPanel, stamp: TwinStamp = TwinStamp()) {
			        self.twinModel = twinModel
			        self.twinPanel = twinPanel
			    }

			    @Received let twinModel: TwinModel
			    @Instantiated let twinPanel: TwinPanel
			}
			""",
			"TwinPanel.swift": """
			@Instantiable
			public final class TwinPanel: Instantiable {
			    public init(twinModel: TwinModel, stamp: TwinStamp = TwinStamp()) {
			        self.twinModel = twinModel
			    }

			    @Received let twinModel: TwinModel
			}
			""",
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let first = rootBuildsFirstByValue ? "root.twinFirst" : "root.twinFirstBuilder.instantiate()"
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			running: """
			let root = TwinRoot.mock()
			let afterMock = TwinStampCount.value
			let first = \(first)
			let second = root.twinSecondBuilder.instantiate()
			let secondModel = second.twinModel.instance
			let secondAgain = secondModel.twinSecondBuilder.instantiate()
			_ = secondAgain.twinModel.instance
			_ = first.twinModel.twinSecondBuilder.instantiate().twinModel.instance
			print("defaults evaluated while building:", TwinStampCount.value - afterMock)

			""",
			filesToDelete: &filesToDelete,
		)
		// `nil` where compile verification is disabled.
		if let printed {
			#expect(printed == """
			defaults evaluated while building: 2

			""")
		}
	}
}
