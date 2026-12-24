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

/// A mock names the function that builds a property for the property's label, after a prefix that the names of its own
/// declarations share. A label may therefore spell one of those names: the function is then named with an underscore more,
/// and every use of the mock's own name still finds the mock's declaration.
struct SafeDIToolMockGeneratedNameLabelTests: ~Copyable {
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
	mutating func mock_namesFunctionsApartFromThePlacesEntered_whenLabelsInAMockWithLoopsSpellThem() async throws {
		// `mock()` declares `__safeDI_entered` and `__safeDI_enteredSendable`, and spells the types `__safeDI_Entered` and
		// `__safeDI_SendableEntered`, for the loops of `Page` and `Row`. Each function would be named for one of the labels.
		let fixtureFiles = [
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable, Sendable {
			    public init(number: Int = 1) {
			        self.number = number
			    }

			    public let number: Int
			}
			""",
			"Page.swift": """
			@Instantiable
			public final class Page: Instantiable {
			    public init(nextBuilder: Instantiator<Page>) {
			        self.nextBuilder = nextBuilder
			    }

			    @Instantiated let nextBuilder: Instantiator<Page>
			}
			""",
			"Root.swift": """
			@Instantiable(isRoot: true, generateMock: true)
			public final class Root: Instantiable {
			    public init(entered: Leaf, Entered: Leaf, enteredSendable: Leaf, SendableEntered: Leaf, pageBuilder: Instantiator<Page>, rowBuilder: SendableInstantiator<Row>) {
			        self.entered = entered
			        self.Entered = Entered
			        self.enteredSendable = enteredSendable
			        self.SendableEntered = SendableEntered
			        self.pageBuilder = pageBuilder
			        self.rowBuilder = rowBuilder
			    }

			    @Instantiated let entered: Leaf
			    @Instantiated let Entered: Leaf
			    @Instantiated let enteredSendable: Leaf
			    @Instantiated let SendableEntered: Leaf
			    @Instantiated let pageBuilder: Instantiator<Page>
			    @Instantiated let rowBuilder: SendableInstantiator<Row>
			}
			""",
			"Row.swift": """
			@Instantiable
			public final class Row: Instantiable {
			    public init(nextBuilder: SendableInstantiator<Row>) {
			        self.nextBuilder = nextBuilder
			    }

			    @Instantiated let nextBuilder: SendableInstantiator<Row>
			}
			""",
		]
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [],
			swiftFileContentByFilePath: fixtureFiles,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            entered: Leaf.SafeDIMockConfiguration = .init(),
		            Entered: Leaf.SafeDIMockConfiguration = .init(),
		            enteredSendable: Leaf.SafeDIMockConfiguration = .init(),
		            SendableEntered: Leaf.SafeDIMockConfiguration = .init(),
		            pageBuilder: Page.SafeDIMockConfiguration = .init(),
		            rowBuilder: Row.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                entered: entered,
		                Entered: Entered,
		                enteredSendable: enteredSendable,
		                SendableEntered: SendableEntered,
		                pageBuilder: pageBuilder,
		                rowBuilder: rowBuilder
		            )
		        }

		        var entered: Leaf.SafeDIMockConfiguration { __safeDI_storage.entered }
		        var Entered: Leaf.SafeDIMockConfiguration { __safeDI_storage.Entered }
		        var enteredSendable: Leaf.SafeDIMockConfiguration { __safeDI_storage.enteredSendable }
		        var SendableEntered: Leaf.SafeDIMockConfiguration { __safeDI_storage.SendableEntered }
		        var pageBuilder: Page.SafeDIMockConfiguration { __safeDI_storage.pageBuilder }
		        var rowBuilder: Row.SafeDIMockConfiguration { __safeDI_storage.rowBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                entered: Leaf.SafeDIMockConfiguration,
		                Entered: Leaf.SafeDIMockConfiguration,
		                enteredSendable: Leaf.SafeDIMockConfiguration,
		                SendableEntered: Leaf.SafeDIMockConfiguration,
		                pageBuilder: Page.SafeDIMockConfiguration,
		                rowBuilder: Row.SafeDIMockConfiguration
		            ) {
		                self.entered = entered
		                self.Entered = Entered
		                self.enteredSendable = enteredSendable
		                self.SendableEntered = SendableEntered
		                self.pageBuilder = pageBuilder
		                self.rowBuilder = rowBuilder
		            }

		            let entered: Leaf.SafeDIMockConfiguration
		            let Entered: Leaf.SafeDIMockConfiguration
		            let enteredSendable: Leaf.SafeDIMockConfiguration
		            let SendableEntered: Leaf.SafeDIMockConfiguration
		            let pageBuilder: Page.SafeDIMockConfiguration
		            let rowBuilder: Row.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let __safeDI_enteredSendable = __safeDI_SendableEntered(configuration: ())
		        func __safeDI_entered_(safeDIOverrides: Leaf.SafeDIMockConfiguration) -> Leaf {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.number) } else { Leaf(number: safeDIOverrides.number) }
		        }
		        let entered: Leaf = __safeDI_entered_(safeDIOverrides: safeDIOverrides.entered)
		        let Entered: Leaf = __safeDI_entered_(safeDIOverrides: safeDIOverrides.Entered)
		        let enteredSendable: Leaf = __safeDI_entered_(safeDIOverrides: safeDIOverrides.enteredSendable)
		        let SendableEntered: Leaf = __safeDI_entered_(safeDIOverrides: safeDIOverrides.SendableEntered)
		        func __safeDI_pageBuilder(__safeDI_entered: __safeDI_Entered<Page.SafeDIMockConfiguration>) -> Page {
		            let nextBuilder = Instantiator<Page> {
		                __safeDI_pageBuilder(__safeDI_entered: __safeDI_entered.entering(0, Page.SafeDIMockConfiguration(), nearestOfType: true))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(nextBuilder) } else { Page(nextBuilder: nextBuilder) }
		        }
		        let pageBuilder = Instantiator<Page> {
		            __safeDI_pageBuilder(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.pageBuilder))
		        }
		        @Sendable nonisolated func __safeDI_rowBuilder(__safeDI_entered: __safeDI_SendableEntered<Row.SafeDIMockConfiguration>) -> Row {
		            let nextBuilder = SendableInstantiator<Row> {
		                __safeDI_rowBuilder(__safeDI_entered: __safeDI_entered.entering(1, Row.SafeDIMockConfiguration(), nearestOfType: true))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(nextBuilder) } else { Row(nextBuilder: nextBuilder) }
		        }
		        let __safeDI_rowBuilder__overrides = safeDIOverrides.rowBuilder
		        let rowBuilder = SendableInstantiator<Row> {
		            __safeDI_rowBuilder(__safeDI_entered: __safeDI_enteredSendable.enteringNearest(__safeDI_rowBuilder__overrides))
		        }
		        return Root(entered: entered, Entered: Entered, enteredSendable: enteredSendable, SendableEntered: SendableEntered, pageBuilder: pageBuilder, rowBuilder: rowBuilder)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
		let path = try DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles))
		try await expectDifferentialValuesAgree(
			feature: path,
			knownRight: path,
			probes: [
				DifferentialValueProbe(
					name: "entered",
					expression: "Root.mock(safeDIOverrides: .init(entered: .init(number: 2), Entered: .init(number: 3), enteredSendable: .init(number: 4), SendableEntered: .init(number: 5))).entered",
					knownRightExpression: "Leaf(number: 2)",
				),
				DifferentialValueProbe(
					name: "Entered",
					expression: "Root.mock(safeDIOverrides: .init(entered: .init(number: 2), Entered: .init(number: 3), enteredSendable: .init(number: 4), SendableEntered: .init(number: 5))).Entered",
					knownRightExpression: "Leaf(number: 3)",
				),
				DifferentialValueProbe(
					name: "enteredSendable",
					expression: "Root.mock(safeDIOverrides: .init(entered: .init(number: 2), Entered: .init(number: 3), enteredSendable: .init(number: 4), SendableEntered: .init(number: 5))).enteredSendable",
					knownRightExpression: "Leaf(number: 4)",
				),
				DifferentialValueProbe(
					name: "SendableEntered",
					expression: "Root.mock(safeDIOverrides: .init(entered: .init(number: 2), Entered: .init(number: 3), enteredSendable: .init(number: 4), SendableEntered: .init(number: 5))).SendableEntered",
					knownRightExpression: "Leaf(number: 5)",
				),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesFunctionApartFromTheLocalThatHoldsOverrides_whenLabelSpellsTheLocal() async throws {
		// `mock()` reads the overrides of `leafBuilder` into `__safeDI_leafBuilder__overrides`, the name the function that
		// builds `leafBuilder__overrides` would have.
		let fixtureFiles = [
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable, Sendable {
			    public init(number: Int = 1) {
			        self.number = number
			    }

			    public let number: Int
			}
			""",
			"Root.swift": """
			@Instantiable(isRoot: true, generateMock: true)
			public final class Root: Instantiable {
			    public init(leafBuilder: SendableInstantiator<Leaf>, leafBuilder__overrides: Leaf) {
			        self.leafBuilder = leafBuilder
			        self.leafBuilder__overrides = leafBuilder__overrides
			    }

			    @Instantiated let leafBuilder: SendableInstantiator<Leaf>
			    @Instantiated let leafBuilder__overrides: Leaf
			}
			""",
		]
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [],
			swiftFileContentByFilePath: fixtureFiles,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            leafBuilder: Leaf.SafeDIMockConfiguration = .init(),
		            leafBuilder__overrides: Leaf.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leafBuilder: leafBuilder,
		                leafBuilder__overrides: leafBuilder__overrides
		            )
		        }

		        var leafBuilder: Leaf.SafeDIMockConfiguration { __safeDI_storage.leafBuilder }
		        var leafBuilder__overrides: Leaf.SafeDIMockConfiguration { __safeDI_storage.leafBuilder__overrides }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                leafBuilder: Leaf.SafeDIMockConfiguration,
		                leafBuilder__overrides: Leaf.SafeDIMockConfiguration
		            ) {
		                self.leafBuilder = leafBuilder
		                self.leafBuilder__overrides = leafBuilder__overrides
		            }

		            let leafBuilder: Leaf.SafeDIMockConfiguration
		            let leafBuilder__overrides: Leaf.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        @Sendable nonisolated func __safeDI_leafBuilder(safeDIOverrides: Leaf.SafeDIMockConfiguration) -> Leaf {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.number()) } else { Leaf(number: safeDIOverrides.number()) }
		        }
		        let __safeDI_leafBuilder__overrides = safeDIOverrides.leafBuilder
		        let leafBuilder = SendableInstantiator<Leaf> {
		            __safeDI_leafBuilder(safeDIOverrides: __safeDI_leafBuilder__overrides)
		        }
		        func __safeDI_leafBuilder__overrides_(safeDIOverrides: Leaf.SafeDIMockConfiguration) -> Leaf {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.number()) } else { Leaf(number: safeDIOverrides.number()) }
		        }
		        let leafBuilder__overrides: Leaf = __safeDI_leafBuilder__overrides_(safeDIOverrides: safeDIOverrides.leafBuilder__overrides)
		        return Root(leafBuilder: leafBuilder, leafBuilder__overrides: leafBuilder__overrides)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
		let path = try DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles))
		try await expectDifferentialValuesAgree(
			feature: path,
			knownRight: path,
			probes: [
				DifferentialValueProbe(
					name: "leafBuilder",
					expression: "Root.mock(safeDIOverrides: .init(leafBuilder: .init(number: 2), leafBuilder__overrides: .init(number: 3))).leafBuilder.instantiate()",
					knownRightExpression: "Leaf(number: 2)",
				),
				DifferentialValueProbe(
					name: "leafBuilder__overrides",
					expression: "Root.mock(safeDIOverrides: .init(leafBuilder: .init(number: 2), leafBuilder__overrides: .init(number: 3))).leafBuilder__overrides",
					knownRightExpression: "Leaf(number: 3)",
				),
			],
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
