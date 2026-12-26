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

/// A public mock whose tree calls another module's public mock that fills a place is laid out from its node records with
/// no generator tree, and generates what its tree generates, and stores the plan its tree stores.
struct SafeDIToolPublicMockCallPlacesTreeSkipTests: ~Copyable {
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
	mutating func mock_laysOutPublicMockFromRecords_whenItsCallFillsOnePlaceAndPassesUpAnother() async throws {
		let feed = """
		import SafeDI

		public protocol Store {}
		public protocol Api {}

		@Instantiable(generateMock: .public)
		public final class Detail: Instantiable {
		    init(store: Store, api: Api) {
		        self.store = store
		        self.api = api
		    }

		    @Instantiated let store: Store
		    @Instantiated let api: Api
		}
		"""
		let app = """
		@Instantiable(generateMock: .public)
		public final class Root: Instantiable {
		    public init(detail: Detail) {
		        self.detail = detail
		    }

		    @Instantiated let detail: Detail
		}

		@Instantiable(fulfillingAdditionalTypes: [Store.self])
		public final class LiveStore: Store, Instantiable {
		    public init() {}
		}
		"""
		let (mockFile, _) = try await mockOfRoot(feed: feed, app: app, integration: .moduleInfo)
		#expect(mockFile == generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    nonisolated public enum SafeDIMockScope_Api {
		        nonisolated public struct detail_Values: Sendable {}

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let detail: (detail_Values) -> Detail.SafeDIMockScope_Api.__safeDI_Builder<__safeDI_Built>

		            public init(detail: @escaping (detail_Values) -> Detail.SafeDIMockScope_Api.__safeDI_Builder<__safeDI_Built>) {
		                self.detail = detail
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                self.init(detail: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		            }
		        }
		    }

		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init() {}
		    }

		    public static func mock(
		        apiBuilder: @escaping () -> Api,
		        storeBuilder: (() -> Store)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(apiBuilder: .init(__safeDI_noScope: apiBuilder), storeBuilder: storeBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        apiBuilder __safeDI_apiBuilder: Root.SafeDIMockScope_Api.__safeDI_Builder<Api>,
		        storeBuilder __safeDI_storeBuilder: (() -> Store)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_storeBuilder_() -> Detail.SafeDIMockScope_Store.__safeDI_Builder<Store> {
		            .init(store: { _ in LiveStore() })
		        }
		        func __safeDI_detail(up: Detail.SafeDIMockScope_Api.__safeDI_Builder<Api>) -> Detail {
		            _ = Detail.__safeDI_Detail_mock_9DFC61B79CCD8007.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Detail.__safeDI_mock(apiBuilder: up, storeBuilder: __safeDI_storeBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_storeBuilder_())
		        }
		        let detail: Detail = __safeDI_detail(up: __safeDI_apiBuilder.detail(SafeDIMockScope_Api.detail_Values()))
		        return Root(detail: detail)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_023202D04B184CED {}
		}
		#endif
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `App`'s generated mock of `Root` under `integration`, and what became of `Root`'s tree (`MockRootTreeSkipReport`).
	/// Under `.moduleInfo`, also the bytes of the public mock plans `App`'s `.safedi` file stores.
	private mutating func mockOfRoot(feed: String, app: String, integration: MultiModuleIntegration) async throws -> (mockFile: String?, publicMockPlans: [UInt8]?) {
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": feed]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": "import Feed\nimport SafeDI\n\n" + app], dependencies: ["Feed"]),
		]
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: integration, filesToDelete: &filesMade)
		// The SwiftPM plugin writes a file per mocked type, where every other integration writes one file per module.
		let generatedFiles = output.modules["App"]?.generatedFiles
		let moduleInfo = output.modules["App"]?.moduleInfoFile?.publicMockPlans.encoding(writingPositionsAsAbsent: true)
		switch integration {
		case .moduleInfo:
			return (generatedFiles?.values.first, moduleInfo)
		case .swiftPackagePlugin:
			return (generatedFiles?["Root+SafeDIMock.swift"], moduleInfo)
		}
	}
}
