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

/// A fill of another module’s seam, or a type beneath it, that receives a label only if available in a form the nearest
/// declaration of the label does not provide: it gets `nil`, whatever the order of the properties above it and whatever
/// form another type beneath the fill receives the label in.
struct SafeDIToolSeamFillReadsLabelInOtherFormTests: ~Copyable {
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

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNilInFill_whenRootBuildsLabelInOtherFormBeforeSeam(integration: MultiModuleIntegration) async throws {
		// `Provider`, which fills `Screen`’s `need`, receives `leaf` only if available as a lazy wrapper. `Root` builds `leaf` as a
		// value before `screenBuilder`, and a value provides no lazy wrapper, so `Provider` gets `nil`.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.modules(
				feature: [
					seamFixtureType(named: "Leaf", declarations: []),
					seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let need: any Need"]),
				],
				app: [
					Self.needType(named: "Provider", declarations: ["@Received(onlyIfAvailable: true) let leaf: LazilyInstantiated<Leaf>?"]),
					seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let leaf: Leaf", "@Instantiated let screenBuilder: Instantiator<Screen>"]),
				],
			),
			integration: integration,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles == [
			Self.fileName(integration: integration): generatedFileHeader + """
			#if canImport(Feature)
			import Feature
			#endif

			extension Root {
			    public init() {
			        let leaf = Leaf()
			        func __safeDI_screenBuilder() -> Screen {
			            _ = Screen.__safeDI_Screen_6E20FCECB6070927.self // If this line does not compile, \(Self.remedy(seam: "Screen", integration: integration))
			            func __safeDI_needBuilder_Screen() -> Screen.__safeDI_NeedCarrier<any Need> {
			                .init(need: {
			                    let need: any Need = Provider(leaf: nil)
			                    return need
			                })
			            }
			            return Screen(__safeDI_needBuilder: __safeDI_needBuilder_Screen())
			        }
			        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
			        self.init(leaf: leaf, screenBuilder: screenBuilder)
			    }
			}
			""",
		])
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNilInFill_whenRootBuildsLabelInOtherFormAfterSeam(integration: MultiModuleIntegration) async throws {
		// As above, with `leaf` built after `screenBuilder`: the order of the properties of `Root` decides nothing.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.modules(
				feature: [
					seamFixtureType(named: "Leaf", declarations: []),
					seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let need: any Need"]),
				],
				app: [
					Self.needType(named: "Provider", declarations: ["@Received(onlyIfAvailable: true) let leaf: LazilyInstantiated<Leaf>?"]),
					seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let leaf: Leaf"]),
				],
			),
			integration: integration,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles == [
			Self.fileName(integration: integration): generatedFileHeader + """
			#if canImport(Feature)
			import Feature
			#endif

			extension Root {
			    public init() {
			        func __safeDI_screenBuilder() -> Screen {
			            _ = Screen.__safeDI_Screen_6E20FCECB6070927.self // If this line does not compile, \(Self.remedy(seam: "Screen", integration: integration))
			            func __safeDI_needBuilder_Screen() -> Screen.__safeDI_NeedCarrier<any Need> {
			                .init(need: {
			                    let need: any Need = Provider(leaf: nil)
			                    return need
			                })
			            }
			            return Screen(__safeDI_needBuilder: __safeDI_needBuilder_Screen())
			        }
			        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
			        let leaf = Leaf()
			        self.init(screenBuilder: screenBuilder, leaf: leaf)
			    }
			}
			""",
		])
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNilInFill_whenRootBuildsBuilderAndFillReceivesLazyWrapper(integration: MultiModuleIntegration) async throws {
		// `Root` builds `leaf` as an `Instantiator`, which provides only itself.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.modules(
				feature: [
					seamFixtureType(named: "Leaf", declarations: []),
					seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let need: any Need"]),
				],
				app: [
					Self.needType(named: "Provider", declarations: ["@Received(onlyIfAvailable: true) let leaf: LazilyInstantiated<Leaf>?"]),
					seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let leaf: Instantiator<Leaf>", "@Instantiated let screenBuilder: Instantiator<Screen>"]),
				],
			),
			integration: integration,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles == [
			Self.fileName(integration: integration): generatedFileHeader + """
			#if canImport(Feature)
			import Feature
			#endif

			extension Root {
			    public init() {
			        func __safeDI_leaf() -> Leaf {
			            Leaf()
			        }
			        let leaf = Instantiator<Leaf>(__safeDI_leaf)
			        func __safeDI_screenBuilder() -> Screen {
			            _ = Screen.__safeDI_Screen_6E20FCECB6070927.self // If this line does not compile, \(Self.remedy(seam: "Screen", integration: integration))
			            func __safeDI_needBuilder_Screen() -> Screen.__safeDI_NeedCarrier<any Need> {
			                .init(need: {
			                    let need: any Need = Provider(leaf: nil)
			                    return need
			                })
			            }
			            return Screen(__safeDI_needBuilder: __safeDI_needBuilder_Screen())
			        }
			        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
			        self.init(leaf: leaf, screenBuilder: screenBuilder)
			    }
			}
			""",
		])
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesValueToItsReaderAndNilToFill_whenSeamHandsValueAndFillReceivesOtherForm(integration: MultiModuleIntegration) async throws {
		// `Screen`’s `Panel` is forwarded `leaf: Leaf?`, which its fill carries. `Cell` receives it, and `Provider`, the fill, receives a
		// lazy wrapper of an optional, which the value does not provide.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.modules(
				feature: [
					seamFixtureType(named: "Leaf", declarations: []),
					seamFixtureType(named: "Panel", declarations: ["@Forwarded let leaf: Leaf?", "@Instantiated let need: any Need"]),
					seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"]),
				],
				app: [
					seamFixtureType(named: "Cell", declarations: ["@Received(onlyIfAvailable: true) let leaf: Leaf?"]),
					Self.needType(named: "Provider", declarations: ["@Received(onlyIfAvailable: true) let leaf: LazilyInstantiated<Leaf?>?", "@Instantiated let cell: Cell"]),
					seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let screenBuilder: Instantiator<Screen>"]),
				],
			),
			integration: integration,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles == [
			Self.fileName(integration: integration): generatedFileHeader + """
			#if canImport(Feature)
			import Feature
			#endif

			extension Root {
			    public init() {
			        func __safeDI_screenBuilder() -> Screen {
			            _ = Screen.__safeDI_Screen_BDB6083D2263BE85.self // If this line does not compile, \(Self.remedy(seam: "Screen", integration: integration))
			            func __safeDI_needBuilder_Screen_Panel_Scope_need(_ scope_leaf: Leaf?) -> any Need {
			                let leaf = scope_leaf
			                func __safeDI_need() -> Provider {
			                    let cell = Cell(leaf: leaf)
			                    return Provider(leaf: nil, cell: cell)
			                }
			                let need: any Need = __safeDI_need()
			                return need
			            }
			            func __safeDI_needBuilder_Screen() -> Screen.__safeDI_NeedCarrier<any Need> {
			                .init(panelBuilder: __safeDI_needBuilder_Screen_Panel_Scope())
			            }
			            func __safeDI_needBuilder_Screen_Panel_Scope() -> Screen.__safeDI_NeedCarrier_Panel<any Need> {
			                .init(need: { scope_leaf in __safeDI_needBuilder_Screen_Panel_Scope_need(scope_leaf) })
			            }
			            return Screen(__safeDI_needBuilder: __safeDI_needBuilder_Screen())
			        }
			        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
			        self.init(screenBuilder: screenBuilder)
			    }
			}
			""",
		])
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNilToReaderOfValue_whenSeamHandsLazyWrapperOfOptional(integration: MultiModuleIntegration) async throws {
		// `Panel` is forwarded a lazy wrapper of an optional, which provides only itself (`lazily-instantiated.md`). `Cell`, beneath the
		// fill, receives the wrapper, and `Row`, beside it, receives the value and gets `nil`.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.modules(
				feature: [
					seamFixtureType(named: "Leaf", declarations: []),
					seamFixtureType(named: "Panel", declarations: ["@Forwarded let leaf: LazilyInstantiated<Leaf?>", "@Instantiated let need: any Need"]),
					seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"]),
				],
				app: [
					seamFixtureType(named: "Row", declarations: ["@Received(onlyIfAvailable: true) let leaf: Leaf?"]),
					seamFixtureType(named: "Cell", declarations: ["@Received(onlyIfAvailable: true) let leaf: LazilyInstantiated<Leaf?>?"]),
					Self.needType(named: "Provider", declarations: ["@Instantiated let row: Row", "@Instantiated let cell: Cell"]),
					seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let screenBuilder: Instantiator<Screen>"]),
				],
			),
			integration: integration,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles == [
			Self.fileName(integration: integration): generatedFileHeader + """
			#if canImport(Feature)
			import Feature
			#endif

			extension Root {
			    public init() {
			        func __safeDI_screenBuilder() -> Screen {
			            _ = Screen.__safeDI_Screen_784F3EFE010CFE7E.self // If this line does not compile, \(Self.remedy(seam: "Screen", integration: integration))
			            func __safeDI_needBuilder_Screen_Panel_Scope_need(_ scope_leaf: LazilyInstantiated<Leaf?>) -> any Need {
			                let leaf = scope_leaf
			                func __safeDI_need() -> Provider {
			                    let row = Row(leaf: nil)
			                    let cell = Cell(leaf: leaf)
			                    return Provider(row: row, cell: cell)
			                }
			                let need: any Need = __safeDI_need()
			                return need
			            }
			            func __safeDI_needBuilder_Screen() -> Screen.__safeDI_NeedCarrier<any Need> {
			                .init(panelBuilder: __safeDI_needBuilder_Screen_Panel_Scope())
			            }
			            func __safeDI_needBuilder_Screen_Panel_Scope() -> Screen.__safeDI_NeedCarrier_Panel<any Need> {
			                .init(need: { scope_leaf in __safeDI_needBuilder_Screen_Panel_Scope_need(scope_leaf) })
			            }
			            return Screen(__safeDI_needBuilder: __safeDI_needBuilder_Screen())
			        }
			        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
			        self.init(screenBuilder: screenBuilder)
			    }
			}
			""",
		])
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNilToReaderOfValue_whenSeamHandsLazyWrapperOfOptionalToFillThatBuildsSeamAgain(integration: MultiModuleIntegration) async throws {
		// As above, with `Provider` building the seam again, so the fill’s function takes `leaf` from each call.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.modules(
				feature: [
					seamFixtureType(named: "Leaf", declarations: []),
					seamFixtureType(named: "Panel", declarations: ["@Forwarded let leaf: LazilyInstantiated<Leaf?>", "@Instantiated let need: any Need"]),
					seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"]),
				],
				app: [
					seamFixtureType(named: "Row", declarations: ["@Received(onlyIfAvailable: true) let leaf: Leaf?"]),
					seamFixtureType(named: "Cell", declarations: ["@Received(onlyIfAvailable: true) let leaf: LazilyInstantiated<Leaf?>?"]),
					Self.needType(named: "Provider", declarations: ["@Instantiated let row: Row", "@Instantiated let cell: Cell", "@Instantiated let screenBuilder: Instantiator<Screen>"]),
					seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let screenBuilder: Instantiator<Screen>"]),
				],
			),
			integration: integration,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles == [
			Self.fileName(integration: integration): generatedFileHeader + """
			#if canImport(Feature)
			import Feature
			#endif

			extension Root {
			    public init() {
			        func __safeDI_screenBuilder() -> Screen {
			            _ = Screen.__safeDI_Screen_784F3EFE010CFE7E.self // If this line does not compile, \(Self.remedy(seam: "Screen", integration: integration))
			            func __safeDI_needBuilder_Screen_Panel_Scope_need(_ scope_leaf: LazilyInstantiated<Leaf?>) -> any Need {
			                let leaf = scope_leaf
			                func __safeDI_need() -> Provider {
			                    let row = Row(leaf: nil)
			                    let cell = Cell(leaf: leaf)
			                    func __safeDI_screenBuilder() -> Screen {
			                        _ = Screen.__safeDI_Screen_784F3EFE010CFE7E.self // If this line does not compile, \(Self.remedy(seam: "Screen", integration: integration))
			                        return Screen(__safeDI_needBuilder: __safeDI_needBuilder_Screen())
			                    }
			                    let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
			                    return Provider(row: row, cell: cell, screenBuilder: screenBuilder)
			                }
			                let need: any Need = __safeDI_need()
			                return need
			            }
			            func __safeDI_needBuilder_Screen() -> Screen.__safeDI_NeedCarrier<any Need> {
			                .init(panelBuilder: __safeDI_needBuilder_Screen_Panel_Scope())
			            }
			            func __safeDI_needBuilder_Screen_Panel_Scope() -> Screen.__safeDI_NeedCarrier_Panel<any Need> {
			                .init(need: { scope_leaf in __safeDI_needBuilder_Screen_Panel_Scope_need(scope_leaf) })
			            }
			            return Screen(__safeDI_needBuilder: __safeDI_needBuilder_Screen())
			        }
			        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
			        self.init(screenBuilder: screenBuilder)
			    }
			}
			""",
		])
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsInstanceOfSeamsOwnWrapper_whenFillReceivesOptionalParameterSeamDefers(integration: MultiModuleIntegration) async throws {
		// `Screen` takes `leaf: Leaf?` deferred, which its `@autoclosure` parameter holds in a wrapper SafeDI makes, and `Outer`, a seam,
		// hands that wrapper to the fill. `Reader` receives the value, so it reads the wrapper’s instance, never `nil`.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.modules(
				feature: [
					seamFixtureType(named: "Leaf", declarations: []),
					seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated let screen: Screen"]),
					seamFixtureType(named: "Owner", declarations: ["@Received(onlyIfAvailable: true) let leaf: Leaf?"]),
					seamFixtureType(named: "Panel", declarations: ["@Instantiated let need: any Need"]),
					seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let owner: LazilyInstantiated<Owner>", "@Instantiated let panelBuilder: Instantiator<Panel>"]),
				],
				app: [
					seamFixtureType(named: "Reader", declarations: ["@Received(onlyIfAvailable: true) let leaf: Leaf?"]),
					Self.needType(named: "Provider", declarations: ["@Instantiated let readerBuilder: Instantiator<Reader>"]),
					seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let outer: Outer"]),
				],
			),
			integration: integration,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles == [
			Self.fileName(integration: integration): generatedFileHeader + """
			#if canImport(Feature)
			import Feature
			#endif

			extension Root {
			    public init() {
			        func __safeDI_needBuilder_Screen_Panel_Scope_need(leaf: LazilyInstantiated<Leaf?>) -> any Need {
			            func __safeDI_need() -> Provider {
			                func __safeDI_readerBuilder() -> Reader {
			                    Reader(leaf: leaf.instance)
			                }
			                let readerBuilder = Instantiator<Reader>(__safeDI_readerBuilder)
			                return Provider(readerBuilder: readerBuilder)
			            }
			            let need: any Need = __safeDI_need()
			            return need
			        }
			        func __safeDI_needBuilder_Outer() -> Outer.__safeDI_NeedCarrier<any Need> {
			            .init(screen: __safeDI_needBuilder_Screen())
			        }
			        func __safeDI_needBuilder_Screen() -> Screen.__safeDI_NeedCarrier<any Need> {
			            .init(panelBuilder: { values_leaf, values_owner in __safeDI_needBuilder_Screen_Panel_Scope(leaf: values_leaf) })
			        }
			        func __safeDI_needBuilder_Screen_Panel_Scope(leaf: LazilyInstantiated<Leaf?>) -> Screen.__safeDI_NeedCarrier_Panel<any Need> {
			            .init(need: { __safeDI_needBuilder_Screen_Panel_Scope_need(leaf: leaf) })
			        }
			        func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_2582D4E16D3C990F.self // If this line does not compile, \(Self.remedy(seam: "Outer", integration: integration))
			            return Outer(__safeDI_leaf: nil, __safeDI_needBuilder: __safeDI_needBuilder_Outer())
			        }
			        let outer: Outer = __safeDI_outer()
			        self.init(outer: outer)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilToReaderOfValue_whenPublicMockHandsLazyWrapperOfOptionalFromModuleItsCallerDoesNotRead() async throws {
		// `Root`’s mock calls the public mock of `Screen`, whose `Panel` is in `Base`, a module `App`’s run is not told of. The fill
		// the mock hands reads `leaf` as production’s does: `Cell` gets the wrapper, and `Row` gets `nil`. The
		// mock also binds an override of `leaf` that nothing reads, as 2.4.6’s does, which draws the one warning checked below.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Base", packageName: "Shop", swiftFileContent: [
					"public protocol Need {}",
					seamFixtureType(named: "Leaf", declarations: []),
					seamFixtureType(named: "Panel", declarations: ["@Forwarded let leaf: LazilyInstantiated<Leaf?>", "@Instantiated let need: any Need"]),
				]),
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					"import Base\n\n" + seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"])
						.replacingOccurrences(of: "generateDependencyTree: true", with: "generateDependencyTree: true, generateMock: .public")
						.replacingOccurrences(of: "public init(", with: "init("),
				], dependencies: ["Base"]),
				ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
					seamFixtureType(named: "Row", declarations: ["@Received(onlyIfAvailable: true) let leaf: Leaf?"]),
					seamFixtureType(named: "Cell", declarations: ["@Received(onlyIfAvailable: true) let leaf: LazilyInstantiated<Leaf?>?"]),
					Self.needType(named: "Provider", declarations: ["@Instantiated let row: Row", "@Instantiated let cell: Cell"]),
					seamFixtureType(named: "Root", declarations: ["@Instantiated let screenBuilder: Instantiator<Screen>"])
						.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n"),
				].map { "import Base\nimport Feature\n\n" + $0 }, dependencies: ["Feature"]),
			],
			integration: .moduleInfo,
			compileVerification: .returningOutcomeOnly,
			filesToDelete: &filesToDelete,
		)

		if compileVerificationIsEnabled {
			let compilation = try #require(output.compilation)
			#expect(compilation.failure == nil, "\(compilation.failure.map { "\($0)" } ?? "")")
			// The diagnostic group that ends the message is spelled `[#no-usage]` by Swift 6.2 and `[#NoUsage]` by later
			// compilers, so the comparison drops it.
			#expect(compilation.modules.map { module in
				module.generatedCodeWarnings.map { warning in
					let message = warning.split(separator: "warning: ", maxSplits: 1).last.map(String.init) ?? warning
					return message.range(of: " [#", options: .backwards).map { String(message[..<$0.lowerBound]) } ?? message
				}
			} == [
				[],
				[],
				["immutable value 'leaf' was never used; consider replacing with '_' or removing it"],
			])
		}

		#expect(output.modules["App"]?.generatedFiles == [
			"App.swift": generatedFileHeader + """
			#if canImport(Base)
			import Base
			#endif
			#if canImport(Feature)
			import Feature
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            screenBuilder: Screen.SafeDIOverrides = .init(),
			            leaf: Leaf? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                screenBuilder: screenBuilder
			            )
			            self.leaf = leaf
			        }

			        var screenBuilder: Screen.SafeDIOverrides { __safeDI_storage.screenBuilder }
			        let leaf: Leaf?

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                screenBuilder: Screen.SafeDIOverrides
			            ) {
			                self.screenBuilder = screenBuilder
			            }

			            let screenBuilder: Screen.SafeDIOverrides
			        }
			    }

			    static func mock(
			        needBuilder: (() -> any Need)? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let leaf: Leaf? = safeDIOverrides.leaf
			        func __safeDI_screenBuilder() -> Screen {
			            func __safeDI_needBuilder_Screen_Panel_Scope_need(_ scope: Screen.SafeDIMockScope_Need.Panel_Scope.need_Values) -> any Need {
			                let leaf = scope.leaf
			                func __safeDI_need() -> Provider {
			                    let row = Row(leaf: nil)
			                    let cell = Cell(leaf: leaf)
			                    return Provider(row: row, cell: cell)
			                }
			                let need: any Need = __safeDI_need()
			                return need
			            }
			            func __safeDI_needBuilder_Screen() -> Screen.SafeDIMockScope_Need.__safeDI_Builder<any Need> {
			                .init(panelBuilder: { _ in __safeDI_needBuilder_Screen_Panel_Scope() })
			            }
			            func __safeDI_needBuilder_Screen_Panel_Scope() -> Screen.SafeDIMockScope_Need.Panel_Scope.__safeDI_Builder<any Need> {
			                .init(need: { scope in __safeDI_needBuilder_Screen_Panel_Scope_need(scope) })
			            }
			            _ = Screen.__safeDI_Screen_mock_3E6F653DEC7DFAC5.self // If this line does not compile, \(Self.remedy(seam: "Screen", integration: .moduleInfo))
			            return Screen.__safeDI_mock(needBuilder: needBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_needBuilder_Screen(), safeDIOverrides: safeDIOverrides.screenBuilder)
			        }
			        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
			        return Root(screenBuilder: screenBuilder)
			    }
			}
			#endif
			""",
		])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A type that fulfills `Need`, which the seam leaves to its callers.
	private static func needType(named name: String, declarations: [String]) -> String {
		seamFixtureType(named: name, declarations: declarations, conformances: ", Need")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Need.self])\n")
	}

	private static func modules(feature: [String], app: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["public protocol Need {}"] + feature),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
	}

	/// What the generated comment tells an app to do whose build lacks the code of `seam`’s module.
	private static func remedy(seam: String, integration: MultiModuleIntegration) -> String {
		switch integration {
		case .moduleInfo: "compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes."
		case .swiftPackagePlugin: "add the SafeDI plugin to the target that declares \(seam)."
		}
	}

	/// The file `Root`’s code is written to: the module’s one combined file, or the file the plugin plans for `Root`.
	private static func fileName(integration: MultiModuleIntegration) -> String {
		switch integration {
		case .moduleInfo: "App.swift"
		case .swiftPackagePlugin: "Root+SafeDI.swift"
		}
	}
}
