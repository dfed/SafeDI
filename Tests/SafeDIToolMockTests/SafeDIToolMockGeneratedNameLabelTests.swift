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
			"Acorn.swift": """
			@Instantiable
			public final class Acorn: Instantiable, Sendable {
			    public init(number: Int = 1) {
			        self.number = number
			    }

			    public let number: Int
			}
			""",
			"Birch.swift": """
			@Instantiable
			public final class Birch: Instantiable, Sendable {
			    public init(number: Int = 1) {
			        self.number = number
			    }

			    public let number: Int
			}
			""",
			"Cedar.swift": """
			@Instantiable
			public final class Cedar: Instantiable, Sendable {
			    public init(number: Int = 1) {
			        self.number = number
			    }

			    public let number: Int
			}
			""",
			"Dogwood.swift": """
			@Instantiable
			public final class Dogwood: Instantiable, Sendable {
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
			    public init(entered: Acorn, Entered: Birch, enteredSendable: Cedar, SendableEntered: Dogwood, pageBuilder: Instantiator<Page>, rowBuilder: SendableInstantiator<Row>) {
			        self.entered = entered
			        self.Entered = Entered
			        self.enteredSendable = enteredSendable
			        self.SendableEntered = SendableEntered
			        self.pageBuilder = pageBuilder
			        self.rowBuilder = rowBuilder
			    }

			    @Instantiated let entered: Acorn
			    @Instantiated let Entered: Birch
			    @Instantiated let enteredSendable: Cedar
			    @Instantiated let SendableEntered: Dogwood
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
		            entered: Acorn.SafeDIMockConfiguration = .init(),
		            Entered: Birch.SafeDIMockConfiguration = .init(),
		            enteredSendable: Cedar.SafeDIMockConfiguration = .init(),
		            SendableEntered: Dogwood.SafeDIMockConfiguration = .init(),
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

		        var entered: Acorn.SafeDIMockConfiguration { __safeDI_storage.entered }
		        var Entered: Birch.SafeDIMockConfiguration { __safeDI_storage.Entered }
		        var enteredSendable: Cedar.SafeDIMockConfiguration { __safeDI_storage.enteredSendable }
		        var SendableEntered: Dogwood.SafeDIMockConfiguration { __safeDI_storage.SendableEntered }
		        var pageBuilder: Page.SafeDIMockConfiguration { __safeDI_storage.pageBuilder }
		        var rowBuilder: Row.SafeDIMockConfiguration { __safeDI_storage.rowBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                entered: Acorn.SafeDIMockConfiguration,
		                Entered: Birch.SafeDIMockConfiguration,
		                enteredSendable: Cedar.SafeDIMockConfiguration,
		                SendableEntered: Dogwood.SafeDIMockConfiguration,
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

		            let entered: Acorn.SafeDIMockConfiguration
		            let Entered: Birch.SafeDIMockConfiguration
		            let enteredSendable: Cedar.SafeDIMockConfiguration
		            let SendableEntered: Dogwood.SafeDIMockConfiguration
		            let pageBuilder: Page.SafeDIMockConfiguration
		            let rowBuilder: Row.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let __safeDI_enteredSendable = __safeDI_SendableEntered(configuration: ())
		        func __safeDI_entered_(safeDIOverrides: Acorn.SafeDIMockConfiguration) -> Acorn {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.number) } else { Acorn(number: safeDIOverrides.number) }
		        }
		        let entered: Acorn = __safeDI_entered_(safeDIOverrides: safeDIOverrides.entered)
		        func __safeDI_Entered_(safeDIOverrides: Birch.SafeDIMockConfiguration) -> Birch {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.number) } else { Birch(number: safeDIOverrides.number) }
		        }
		        let Entered: Birch = __safeDI_Entered_(safeDIOverrides: safeDIOverrides.Entered)
		        func __safeDI_enteredSendable_(safeDIOverrides: Cedar.SafeDIMockConfiguration) -> Cedar {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.number) } else { Cedar(number: safeDIOverrides.number) }
		        }
		        let enteredSendable: Cedar = __safeDI_enteredSendable_(safeDIOverrides: safeDIOverrides.enteredSendable)
		        func __safeDI_SendableEntered_(safeDIOverrides: Dogwood.SafeDIMockConfiguration) -> Dogwood {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.number) } else { Dogwood(number: safeDIOverrides.number) }
		        }
		        let SendableEntered: Dogwood = __safeDI_SendableEntered_(safeDIOverrides: safeDIOverrides.SendableEntered)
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
					knownRightExpression: "Acorn(number: 2)",
				),
				DifferentialValueProbe(
					name: "Entered",
					expression: "Root.mock(safeDIOverrides: .init(entered: .init(number: 2), Entered: .init(number: 3), enteredSendable: .init(number: 4), SendableEntered: .init(number: 5))).Entered",
					knownRightExpression: "Birch(number: 3)",
				),
				DifferentialValueProbe(
					name: "enteredSendable",
					expression: "Root.mock(safeDIOverrides: .init(entered: .init(number: 2), Entered: .init(number: 3), enteredSendable: .init(number: 4), SendableEntered: .init(number: 5))).enteredSendable",
					knownRightExpression: "Cedar(number: 4)",
				),
				DifferentialValueProbe(
					name: "SendableEntered",
					expression: "Root.mock(safeDIOverrides: .init(entered: .init(number: 2), Entered: .init(number: 3), enteredSendable: .init(number: 4), SendableEntered: .init(number: 5))).SendableEntered",
					knownRightExpression: "Dogwood(number: 5)",
				),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesFunctionApartFromTheLocalThatHoldsOneOverride_whenLabelSpellsTheLocal() async throws {
		// `mock()` reads the override that `Vault` and its `Shelf` read into `__safeDI_lamp_Lamp__override`, the name the function
		// that builds `lamp_Lamp__override` would have.
		let fixtureFiles = [
			"Types.swift": """
			public final class Lamp {
			    public init(number: Int) {
			        self.number = number
			    }

			    public let number: Int
			}

			@Instantiable
			public final class Vault: Instantiable {
			    public init(lamp: Lamp?, shelf: Shelf) {
			        self.lamp = lamp
			        self.shelf = shelf
			    }

			    @Instantiated(onlyIfAvailable: true) public let lamp: Lamp?
			    @Instantiated public let shelf: Shelf
			}

			@Instantiable
			public final class Finder: Instantiable {
			    public init(found: Lamp?) {
			        self.found = found
			    }

			    @Received(fulfilledByDependencyNamed: "lamp", ofType: Lamp.self, onlyIfAvailable: true) public let found: Lamp?
			}

			@Instantiable
			public final class Shelf: Instantiable {
			    public init(lamp: Lamp?) {
			        self.lamp = lamp
			    }

			    @Received(onlyIfAvailable: true) public let lamp: Lamp?
			}

			@Instantiable
			public final class Leaf: Instantiable {
			    public init(number: Int = 1) {
			        self.number = number
			    }

			    public let number: Int
			}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(lamp: Lamp?, finder: Finder, vault: Vault, lamp_Lamp__override: Leaf, lampBuilder: Instantiator<Leaf>) {
			        self.lamp = lamp
			        self.finder = finder
			        self.vault = vault
			        self.lamp_Lamp__override = lamp_Lamp__override
			        self.lampBuilder = lampBuilder
			    }

			    @Forwarded public let lamp: Lamp?
			    @Instantiated public let finder: Finder
			    @Instantiated public let vault: Vault
			    @Instantiated public let lamp_Lamp__override: Leaf
			    @Instantiated public let lampBuilder: Instantiator<Leaf>
			}
			""",
		]
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [],
			swiftFileContentByFilePath: fixtureFiles,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		let path = try DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles))
		try await expectDifferentialValuesAgree(feature: path, knownRight: path, probes: [
			DifferentialValueProbe(name: "lamp", expression: "Root.mock(lamp: Lamp(number: 7), safeDIOverrides: .init(lamp_Lamp__override: .init(number: 3), lamp_Lamp: Lamp(number: 2))).vault.shelf.lamp?.number", knownRightExpression: "Optional(2)"),
			DifferentialValueProbe(name: "lamp_Lamp__override", expression: "Root.mock(lamp: Lamp(number: 7), safeDIOverrides: .init(lamp_Lamp__override: .init(number: 3), lamp_Lamp: Lamp(number: 2))).lamp_Lamp__override.number", knownRightExpression: "3"),
		], filesToDelete: &filesToDelete)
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_numbersFunctions_whenFourTypesEachHaveALabelThatSpellsTheLocalOfABuildersOverrides() async throws {
		// A mock’s own local may be `__safeDI_leafBuilder__overrides`, so no function has that name. The third and the fourth
		// function are told apart by a number, not by one more underscore each.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [],
			swiftFileContentByFilePath: [
				"Acorn.swift": """
				@Instantiable
				public final class Acorn: Instantiable, Sendable {
				    public init(number: Int = 1) {
				        self.number = number
				    }

				    public let number: Int
				}
				""",
				"Birch.swift": """
				@Instantiable
				public final class Birch: Instantiable, Sendable {
				    public init(number: Int = 1) {
				        self.number = number
				    }

				    public let number: Int
				}
				""",
				"Cedar.swift": """
				@Instantiable
				public final class Cedar: Instantiable, Sendable {
				    public init(number: Int = 1) {
				        self.number = number
				    }

				    public let number: Int
				}
				""",
				"Dogwood.swift": """
				@Instantiable
				public final class Dogwood: Instantiable, Sendable {
				    public init(number: Int = 1) {
				        self.number = number
				    }

				    public let number: Int
				}
				""",
				"FirstRow.swift": """
				@Instantiable
				public final class FirstRow: Instantiable {
				    public init(leafBuilder__overrides: Acorn) {
				        self.leafBuilder__overrides = leafBuilder__overrides
				    }

				    @Instantiated let leafBuilder__overrides: Acorn
				}
				""",
				"SecondRow.swift": """
				@Instantiable
				public final class SecondRow: Instantiable {
				    public init(leafBuilder__overrides: Birch) {
				        self.leafBuilder__overrides = leafBuilder__overrides
				    }

				    @Instantiated let leafBuilder__overrides: Birch
				}
				""",
				"ThirdRow.swift": """
				@Instantiable
				public final class ThirdRow: Instantiable {
				    public init(leafBuilder__overrides: Cedar) {
				        self.leafBuilder__overrides = leafBuilder__overrides
				    }

				    @Instantiated let leafBuilder__overrides: Cedar
				}
				""",
				"FourthRow.swift": """
				@Instantiable
				public final class FourthRow: Instantiable {
				    public init(leafBuilder__overrides: Dogwood) {
				        self.leafBuilder__overrides = leafBuilder__overrides
				    }

				    @Instantiated let leafBuilder__overrides: Dogwood
				}
				""",
				"Root.swift": """
				@Instantiable(isRoot: true, generateMock: true)
				public final class Root: Instantiable {
				    public init(firstRow: FirstRow, secondRow: SecondRow, thirdRow: ThirdRow, fourthRow: FourthRow) {
				        self.firstRow = firstRow
				        self.secondRow = secondRow
				        self.thirdRow = thirdRow
				        self.fourthRow = fourthRow
				    }

				    @Instantiated let firstRow: FirstRow
				    @Instantiated let secondRow: SecondRow
				    @Instantiated let thirdRow: ThirdRow
				    @Instantiated let fourthRow: FourthRow
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            firstRow: FirstRow.SafeDIMockConfiguration = .init(),
		            secondRow: SecondRow.SafeDIMockConfiguration = .init(),
		            thirdRow: ThirdRow.SafeDIMockConfiguration = .init(),
		            fourthRow: FourthRow.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                firstRow: firstRow,
		                secondRow: secondRow,
		                thirdRow: thirdRow,
		                fourthRow: fourthRow
		            )
		        }

		        var firstRow: FirstRow.SafeDIMockConfiguration { __safeDI_storage.firstRow }
		        var secondRow: SecondRow.SafeDIMockConfiguration { __safeDI_storage.secondRow }
		        var thirdRow: ThirdRow.SafeDIMockConfiguration { __safeDI_storage.thirdRow }
		        var fourthRow: FourthRow.SafeDIMockConfiguration { __safeDI_storage.fourthRow }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                firstRow: FirstRow.SafeDIMockConfiguration,
		                secondRow: SecondRow.SafeDIMockConfiguration,
		                thirdRow: ThirdRow.SafeDIMockConfiguration,
		                fourthRow: FourthRow.SafeDIMockConfiguration
		            ) {
		                self.firstRow = firstRow
		                self.secondRow = secondRow
		                self.thirdRow = thirdRow
		                self.fourthRow = fourthRow
		            }

		            let firstRow: FirstRow.SafeDIMockConfiguration
		            let secondRow: SecondRow.SafeDIMockConfiguration
		            let thirdRow: ThirdRow.SafeDIMockConfiguration
		            let fourthRow: FourthRow.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_leafBuilder__overrides_(safeDIOverrides: Acorn.SafeDIMockConfiguration) -> Acorn {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.number) } else { Acorn(number: safeDIOverrides.number) }
		        }
		        func __safeDI_firstRow(safeDIOverrides: FirstRow.SafeDIMockConfiguration) -> FirstRow {
		            let leafBuilder__overrides: Acorn = __safeDI_leafBuilder__overrides_(safeDIOverrides: safeDIOverrides.leafBuilder__overrides)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leafBuilder__overrides) } else { FirstRow(leafBuilder__overrides: leafBuilder__overrides) }
		        }
		        let firstRow: FirstRow = __safeDI_firstRow(safeDIOverrides: safeDIOverrides.firstRow)
		        func __safeDI_leafBuilder__overrides_3(safeDIOverrides: Birch.SafeDIMockConfiguration) -> Birch {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.number) } else { Birch(number: safeDIOverrides.number) }
		        }
		        func __safeDI_secondRow(safeDIOverrides: SecondRow.SafeDIMockConfiguration) -> SecondRow {
		            let leafBuilder__overrides: Birch = __safeDI_leafBuilder__overrides_3(safeDIOverrides: safeDIOverrides.leafBuilder__overrides)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leafBuilder__overrides) } else { SecondRow(leafBuilder__overrides: leafBuilder__overrides) }
		        }
		        let secondRow: SecondRow = __safeDI_secondRow(safeDIOverrides: safeDIOverrides.secondRow)
		        func __safeDI_leafBuilder__overrides_4(safeDIOverrides: Cedar.SafeDIMockConfiguration) -> Cedar {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.number) } else { Cedar(number: safeDIOverrides.number) }
		        }
		        func __safeDI_thirdRow(safeDIOverrides: ThirdRow.SafeDIMockConfiguration) -> ThirdRow {
		            let leafBuilder__overrides: Cedar = __safeDI_leafBuilder__overrides_4(safeDIOverrides: safeDIOverrides.leafBuilder__overrides)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leafBuilder__overrides) } else { ThirdRow(leafBuilder__overrides: leafBuilder__overrides) }
		        }
		        let thirdRow: ThirdRow = __safeDI_thirdRow(safeDIOverrides: safeDIOverrides.thirdRow)
		        func __safeDI_leafBuilder__overrides_5(safeDIOverrides: Dogwood.SafeDIMockConfiguration) -> Dogwood {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.number) } else { Dogwood(number: safeDIOverrides.number) }
		        }
		        func __safeDI_fourthRow(safeDIOverrides: FourthRow.SafeDIMockConfiguration) -> FourthRow {
		            let leafBuilder__overrides: Dogwood = __safeDI_leafBuilder__overrides_5(safeDIOverrides: safeDIOverrides.leafBuilder__overrides)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leafBuilder__overrides) } else { FourthRow(leafBuilder__overrides: leafBuilder__overrides) }
		        }
		        let fourthRow: FourthRow = __safeDI_fourthRow(safeDIOverrides: safeDIOverrides.fourthRow)
		        return Root(firstRow: firstRow, secondRow: secondRow, thirdRow: thirdRow, fourthRow: fourthRow)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
