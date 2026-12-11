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

/// A mock whose fill of another module’s public mock’s place builds a cycle that calls that public mock again: the call
/// inside the cycle re-enters the fill, and hands it what the fill’s tree receives only if available as the cycle’s
/// caller declares it, so each function of the cycle takes that value as a parameter, as it takes a value its own tree
/// receives.
///
/// `Catalog` declares `Store` and `Banner`, a public mock that instantiates `store: Store`, which no type `Catalog` sees
/// fulfills. In `App`, `LiveStore` fulfills `Store`, instantiates `Chain` and receives `marker` only if available; `Chain`
/// instantiates `marker` and `Lead`; `Lead` holds an `Instantiator<Lead>` and `Follow`; and `Follow` holds an
/// `Instantiator<Banner>` and an `Instantiator<Lead>` that closes the cycle. `Root`’s mock calls `Banner`’s.
struct SafeDIToolCallingMockReenteredFillCycleTests: ~Copyable {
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
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsCycleFunctionsCallersValue_whenPublicMockCallInsideCycleReentersFillThatReceivesValueOnlyIfAvailable() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Catalog)
		import Catalog
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            marker: Marker? = nil
		        ) {
		            self.marker = marker
		        }

		        let marker: Marker?
		    }

		    static func mock(
		        storeBuilder: (() -> Store)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let marker: Marker? = safeDIOverrides.marker
		        func __safeDI_banner() -> Banner {
		            func __safeDI_storeBuilder_Banner_store(_ scope: Banner.SafeDIMockScope_Store.store_Values, marker: Marker?) -> Store {
		                func __safeDI_store() -> LiveStore {
		                    func __safeDI_chain() -> Chain {
		                        let marker = Marker()
		                        func __safeDI_lead(marker: Marker?) -> Lead {
		                            let again = Instantiator<Lead> {
		                                __safeDI_lead(marker: marker)
		                            }
		                            let follow: Follow = __safeDI_follow(marker: marker)
		                            return Lead(again: again, follow: follow)
		                        }
		                        func __safeDI_follow(marker: Marker?) -> Follow {
		                            func __safeDI_bannerBuilder() -> Banner {
		                                Banner.__safeDI_mock(storeBuilder: storeBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_storeBuilder_Banner(marker: marker))
		                            }
		                            let bannerBuilder = Instantiator<Banner>(__safeDI_bannerBuilder)
		                            let back = Instantiator<Lead> {
		                                __safeDI_lead(marker: marker)
		                            }
		                            return Follow(bannerBuilder: bannerBuilder, back: back)
		                        }
		                        let lead: Lead = __safeDI_lead(marker: marker)
		                        return Chain(marker: marker, lead: lead)
		                    }
		                    let chain: Chain = __safeDI_chain()
		                    return LiveStore(chain: chain, marker: marker)
		                }
		                let store: Store = __safeDI_store()
		                return store
		            }
		            func __safeDI_storeBuilder_Banner(marker: Marker?) -> Banner.SafeDIMockScope_Store.__safeDI_Builder<Store> {
		                .init(store: { scope in __safeDI_storeBuilder_Banner_store(scope, marker: marker) })
		            }
		            _ = Banner.__safeDI_Banner_mock_5C40598CDA83EDBC.self // If this line does not compile, compile the code SafeDI generates for module Catalog into Catalog: under Bazel, add Catalog’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Banner.__safeDI_mock(storeBuilder: storeBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_storeBuilder_Banner(marker: marker))
		        }
		        let banner: Banner = __safeDI_banner()
		        return Root(banner: banner)
		    }
		}
		#endif
		"""])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let modules = [
		ModuleFixture(name: "Catalog", packageName: "Shelf", swiftFileContent: [
			"""
			import SafeDI

			public protocol Store {}

			@Instantiable(generateMock: .public)
			public final class Banner: Instantiable {
			    init(store: Store) {
			        self.store = store
			    }

			    @Instantiated let store: Store
			}
			""",
		]),
		ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
			"""
			@Instantiable
			public final class Chain: Instantiable {
			    public init(marker: Marker, lead: Lead) {
			        self.marker = marker
			        self.lead = lead
			    }

			    @Instantiated let marker: Marker
			    @Instantiated let lead: Lead
			}
			""",
			"""
			@Instantiable
			public final class Follow: Instantiable {
			    public init(bannerBuilder: Instantiator<Banner>, back: Instantiator<Lead>) {
			        self.bannerBuilder = bannerBuilder
			        self.back = back
			    }

			    @Instantiated let bannerBuilder: Instantiator<Banner>
			    @Instantiated let back: Instantiator<Lead>
			}
			""",
			"""
			@Instantiable
			public final class Lead: Instantiable {
			    public init(again: Instantiator<Lead>, follow: Follow) {
			        self.again = again
			        self.follow = follow
			    }

			    @Instantiated let again: Instantiator<Lead>
			    @Instantiated let follow: Follow
			}
			""",
			"""
			@Instantiable(fulfillingAdditionalTypes: [Store.self])
			public final class LiveStore: Store, Instantiable {
			    public init(chain: Chain, marker: Marker?) {
			        self.chain = chain
			        self.marker = marker
			    }

			    @Instantiated let chain: Chain
			    @Received(onlyIfAvailable: true) let marker: Marker?
			}
			""",
			"""
			@Instantiable
			public final class Marker: Instantiable {
			    public init() {}
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(banner: Banner) {
			        self.banner = banner
			    }

			    @Instantiated let banner: Banner
			}
			""",
		].map { "import Catalog\nimport SafeDI\n\n" + $0 }, dependencies: ["Catalog"]),
	]
}
