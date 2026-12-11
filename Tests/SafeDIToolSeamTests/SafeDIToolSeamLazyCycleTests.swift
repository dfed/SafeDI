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

/// A lazy cycle that re-enters a seam calls the seam's generated initializer again, passing the nearest declaration of
/// each label the seam receives, as the Manual's `@Received` rule says. Inline, the builder function the cycle closes on
/// takes the labels a scope between it and the cycle-closing scope declares again as parameters, so both builds agree. A
/// call in that function's body of a tier that omits such a parameter drops the value each call of the function passes.
struct SafeDIToolSeamLazyCycleTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: A lazy cycle that re-enters the seam

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNearestDeclarationToSeamReenteredThroughLazyCycle_whenTypeInsideSeamDeclaresLabelSeamReceives() async throws {
		// `T3`, the seam, instantiates `T0` through an instantiator and receives `t1Builder`; `T0` declares its own `t1Builder` and
		// instantiates `T3` again. The nested call passes `T0`'s declaration, the nearest, as the `@Received` rule says, and so does
		// the inline build's cycle-closing scope, which passes it to `Root`'s builder function.
		let fixture = Self.lazyCycleFixture
		let output = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t1Builder() -> T1 {
			            T1()
			        }
			        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
			        func __safeDI_t3Builder() -> T3 {
			            _ = T3.__safeDI_T3_637A336A650792AD.self
			            return T3(__safeDI_t1Builder: t1Builder)
			        }
			        let t3Builder = Instantiator<T3>(__safeDI_t3Builder)
			        self.init(t1Builder: t1Builder, t3Builder: t3Builder)
			    }
			}
			""",
			"T3+SafeDI.swift": generatedFileHeader + """
			extension T3 {
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_t1Builder t1Builder: Instantiator<T1>) {
			        @inline(never) func __safeDI_t1Builder() -> T1 {
			            T1()
			        }
			        @inline(never) func __safeDI_t0Builder() -> T0 {
			            let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
			            @inline(never) func __safeDI_t3Builder() -> T3 {
			                _ = T3.__safeDI_T3_637A336A650792AD.self
			                return T3(__safeDI_t1Builder: t1Builder)
			            }
			            let t3Builder = Instantiator<T3>(__safeDI_t3Builder)
			            return T0(t1Builder: t1Builder, t3Builder: t3Builder)
			        }
			        let t0Builder = Instantiator<T0>(__safeDI_t0Builder)
			        self.init(t0Builder: t0Builder, t1Builder: t1Builder)
			    }
			}

			extension T3 {
			    public enum __safeDI_T3_637A336A650792AD {}
			}
			""",
		])
		let inlineOutput = try await executeSafeDIToolTest(swiftFileContent: inlineFixture(fixture), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(inlineOutput.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t1Builder() -> T1 {
			            T1()
			        }
			        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
			        func __safeDI_t3Builder(t1Builder: Instantiator<T1>) -> T3 {
			            let t0Builder = Instantiator<T0>(__safeDI_t0Builder)
			            return T3(t0Builder: t0Builder, t1Builder: t1Builder)
			        }
			        func __safeDI_t0Builder() -> T0 {
			            let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
			            let t3Builder = Instantiator<T3> {
			                __safeDI_t3Builder(t1Builder: t1Builder)
			            }
			            return T0(t1Builder: t1Builder, t3Builder: t3Builder)
			        }
			        let t3Builder = Instantiator<T3> {
			            __safeDI_t3Builder(t1Builder: t1Builder)
			        }
			        self.init(t1Builder: t1Builder, t3Builder: t3Builder)
			    }
			}
			""",
		])
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: Self.fixtureFiles(fixture), generatedFiles: output.dependencyTreeFiles),
			knownRight: DifferentialValuePath(fixtureFiles: Self.fixtureFiles(inlineFixture(fixture)), generatedFiles: inlineOutput.dependencyTreeFiles),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNilToSeamReadingLazyValueThatBuildsIt_whenTypeBuildsItselfAgainThroughSendableInstantiator() async throws {
		// `Screen` builds `Feed`, the seam, through `lazyFeed` and builds itself again through `screenBuilder`; `Feed`'s `Row`
		// reads `lazyFeed` only if available, which every call of the seam is still building, so each passes `nil`, as inline.
		// The root is laid out from node records, where `screenBuilder`'s call of its own function once handed that function
		// its own `lazyFeed` and refused the root.
		let fixture = [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable, Sendable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}
			""",
			"""
			@Instantiable
			public final class Screen: Instantiable, Sendable {
			    public init(lazyFeed: SendableLazilyInstantiated<AnyFeed>, screenBuilder: SendableInstantiator<Screen>) {
			        self.lazyFeed = lazyFeed
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated(fulfilledByType: "Feed", erasedToConcreteExistential: true) let lazyFeed: SendableLazilyInstantiated<AnyFeed>
			    @Instantiated let screenBuilder: SendableInstantiator<Screen>
			}
			""",
			"""
			@Instantiable(generateDependencyTree: true)
			public final class Feed: Instantiable, Sendable {
			    public init(rowBuilder: SendableInstantiator<Row>) {
			        self.rowBuilder = rowBuilder
			    }

			    @Instantiated let rowBuilder: SendableInstantiator<Row>
			}

			public final class AnyFeed: Sendable {
			    public init(_ value: Feed) {
			        self.value = value
			    }

			    public let value: Feed
			}
			""",
			"""
			@Instantiable
			public final class Row: Instantiable, Sendable {
			    public init(lazyFeed: AnyFeed?) {
			        self.lazyFeed = lazyFeed
			    }

			    @Received(onlyIfAvailable: true) let lazyFeed: AnyFeed?
			}
			""",
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.dependencyTreeFiles == [
			"Feed+SafeDI.swift": generatedFileHeader + """
			extension Feed {
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_lazyFeed: @autoclosure @escaping @Sendable () -> AnyFeed?) {
			        let lazyFeed = SendableLazilyInstantiated<AnyFeed?>(__safeDI_lazyFeed)
			        @inline(never) @Sendable nonisolated func __safeDI_rowBuilder() -> Row {
			            Row(lazyFeed: lazyFeed.instance)
			        }
			        let rowBuilder = SendableInstantiator<Row>(__safeDI_rowBuilder)
			        self.init(rowBuilder: rowBuilder)
			    }
			}

			extension Feed {
			    public enum __safeDI_Feed_76E40454FFA3D32F {}
			}
			""",
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
			            @Sendable nonisolated func __safeDI_lazyFeed() -> Feed {
			                _ = Feed.__safeDI_Feed_76E40454FFA3D32F.self
			                return Feed(__safeDI_lazyFeed: nil)
			            }
			            let lazyFeed = SendableLazilyInstantiated<AnyFeed> {
			                AnyFeed(__safeDI_lazyFeed())
			            }
			            let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
			            return Screen(lazyFeed: lazyFeed, screenBuilder: screenBuilder)
			        }
			        func __safeDI_screen() -> Screen {
			            @Sendable nonisolated func __safeDI_lazyFeed() -> Feed {
			                _ = Feed.__safeDI_Feed_76E40454FFA3D32F.self
			                return Feed(__safeDI_lazyFeed: nil)
			            }
			            let lazyFeed = SendableLazilyInstantiated<AnyFeed> {
			                AnyFeed(__safeDI_lazyFeed())
			            }
			            let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
			            return Screen(lazyFeed: lazyFeed, screenBuilder: screenBuilder)
			        }
			        let screen: Screen = __safeDI_screen()
			        self.init(screen: screen)
			    }
			}
			""",
		])
		let inlineOutput = try await executeSafeDIToolTest(swiftFileContent: inlineFixture(fixture), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: Self.fixtureFiles(fixture), generatedFiles: output.dependencyTreeFiles),
			knownRight: DifferentialValuePath(fixtureFiles: Self.fixtureFiles(inlineFixture(fixture)), generatedFiles: inlineOutput.dependencyTreeFiles),
			probes: [
				DifferentialValueProbe("Root()"),
				DifferentialValueProbe("Root().screen.lazyFeed.instance.value.rowBuilder.instantiate()"),
				DifferentialValueProbe("Root().screen.screenBuilder.instantiate().lazyFeed.instance.value.rowBuilder.instantiate()"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsHiddenErrorFromSeamsChain_whenTypeInsideSeamDeclaresLabelSeamReceivesWithAnotherType() async {
		// `T0` declares `t1Builder` as `Instantiator<Other>`, so the nested call's receive of `t1Builder: Instantiator<T1>` is hidden
		// beneath it: the hidden-label error from the seam's chain.
		let fixture = Self.hiddenCycleFixture
		await assertThrowsError(diagnostics: { fixtures in
			"""
			\(fixtures["T3.swift"]):9:5: error: @Received property `t1Builder: Instantiator<T1>` is hidden in chain: T3 -> Instantiator<T0> -> T3. `T0` declares `t1Builder: Instantiator<Other>` with the same label, so the types below `T0` receive `t1Builder: Instantiator<Other>` instead. Give `t1Builder: Instantiator<Other>` on `T0` a different label to fix.
			\(fixtures["T0.swift"]):8:5: note: `t1Builder: Instantiator<Other>` is declared here
			"""
		}) {
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		// Inline, the cycle-closing scope would pass `T0`'s declaration to `Root`'s builder function: the same error, from
		// `Root`'s chain.
		await assertThrowsError(diagnostics: { fixtures in
			"""
			\(fixtures["T3.swift"]):9:5: error: @Received property `t1Builder: Instantiator<T1>` is hidden in chain: Root -> Instantiator<T3> -> Instantiator<T0> -> T3. `T0` declares `t1Builder: Instantiator<Other>` with the same label, so the types below `T0` receive `t1Builder: Instantiator<Other>` instead. Give `t1Builder: Instantiator<Other>` on `T0` a different label to fix.
			\(fixtures["T0.swift"]):8:5: note: `t1Builder: Instantiator<Other>` is declared here
			"""
		}) {
			try await executeSafeDIToolTest(swiftFileContent: inlineFixture(fixture), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	// MARK: A lazy cycle inside the seam's tree

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNearestDeclarationToFunctionLazyCycleClosesOn_whenCycleIsInsideSeamsTree() async throws {
		// `Top`, the seam, builds `A` through an instantiator; `A` receives `x` only if available and builds `Mid`, which
		// declares `x` and builds `A` again. The cycle is inside the seam's tree: `A`'s builder function takes `x`, which
		// `Top` passes the value it takes – `nil` from `Root` – and `Mid` its own, as the inline build does.
		let fixture = [
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let top: Top"]),
			seamFixtureType(named: "Top", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let aBuilder: Instantiator<A>"]),
			seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let x: X?", "@Instantiated let midBuilder: Instantiator<Mid>"]),
			seamFixtureType(named: "Mid", isFinalClass: true, declarations: ["@Instantiated let x: X", "@Instantiated let aBuilder: Instantiator<A>"]),
			seamFixtureType(named: "X", isFinalClass: true, declarations: []),
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_top() -> Top {
			            _ = Top.__safeDI_Top_4D7DF7CAE6B5A7D3.self
			            return Top(__safeDI_x: nil)
			        }
			        let top: Top = __safeDI_top()
			        self.init(top: top)
			    }
			}
			""",
			"Top+SafeDI.swift": generatedFileHeader + """
			extension Top {
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_x __safeDI_x_: @autoclosure @escaping () -> X?) {
			        let x = LazilyInstantiated<X?>(__safeDI_x_)
			        @inline(never) func __safeDI_aBuilder(x: X?) -> A {
			            let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
			            return A(x: x, midBuilder: midBuilder)
			        }
			        @inline(never) func __safeDI_midBuilder() -> Mid {
			            let x = X()
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(x: x)
			            }
			            return Mid(x: x, aBuilder: aBuilder)
			        }
			        let aBuilder = Instantiator<A> {
			            __safeDI_aBuilder(x: x.instance)
			        }
			        self.init(aBuilder: aBuilder)
			    }
			}

			extension Top {
			    public enum __safeDI_Top_4D7DF7CAE6B5A7D3 {}
			}
			""",
		])
		let inlineOutput = try await executeSafeDIToolTest(swiftFileContent: inlineFixture(fixture), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: Self.fixtureFiles(fixture), generatedFiles: output.dependencyTreeFiles),
			knownRight: DifferentialValuePath(fixtureFiles: Self.fixtureFiles(inlineFixture(fixture)), generatedFiles: inlineOutput.dependencyTreeFiles),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: A lazy cycle inside a seam with a hole

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesLazyWrapperToFunctionLazyCycleClosesOn_whenSeamHasHole() async throws {
		// `Seam` receives `tag`, which `CycleC` declares again inside the cycle of `CycleA` and `CycleB`, and `CycleB` holds the
		// hole `service`, which `App` fills. The seam takes `tag` as an autoclosure and makes it only when a `CycleB`, whose
		// `Reader` receives it, is built, as the seam does without the hole: `CycleA`'s function takes the wrapper, where 2.4.6
		// took the value and made `tag` when it built `a`.
		let feature = [
			seamFixtureType(named: "Seam", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let a: CycleA"], conformances: ", Sendable") + "\n\npublic protocol Service: Sendable {}",
			seamFixtureType(named: "CycleA", isFinalClass: true, declarations: ["@Instantiated let bBuilder: SendableInstantiator<CycleB>"], conformances: ", Sendable"),
			seamFixtureType(named: "CycleB", isFinalClass: true, declarations: ["@Instantiated let reader: Reader", "@Instantiated let service: any Service", "@Instantiated let cBuilder: SendableInstantiator<CycleC>", "@Instantiated let a: CycleA"], conformances: ", Sendable"),
			seamFixtureType(named: "CycleC", isFinalClass: true, declarations: ["@Instantiated let tag: Tag", "@Instantiated let bBuilder: SendableInstantiator<CycleB>"], conformances: ", Sendable"),
			seamFixtureType(named: "Reader", isFinalClass: true, declarations: ["@Received let tag: Tag"], conformances: ", Sendable"),
			seamFixtureType(named: "Tag", isFinalClass: true, declarations: [], conformances: ", Sendable"),
		]
		let app = [
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let tag: Tag", "@Instantiated let seam: Seam"], conformances: ", Sendable"),
			seamFixtureType(named: "ServiceImpl", isFinalClass: true, declarations: [], conformances: ", Service")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Service.self])\n"),
		]
		let modules = [
			ModuleFixture(name: "Feature", packageName: "pkg", swiftFileContentByFilePath: Self.fixtureFiles(feature)),
			ModuleFixture(name: "App", packageName: "app", swiftFileContent: app.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let featureOutput = try #require(output.modules["Feature"])
		#expect(featureOutput.generatedFiles == ["Feature.swift": generatedFileHeader + """
		extension Seam {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ServiceCarrier_CycleB<__safeDI_Built> {
		        public let service: (Tag, Reader, SendableInstantiator<CycleC>, CycleA) -> __safeDI_Built

		        public init(service: @escaping (Tag, Reader, SendableInstantiator<CycleC>, CycleA) -> __safeDI_Built) {
		            self.service = service
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ServiceSendableCarrier<__safeDI_Built>: Sendable {
		        public let a_Sendable: __safeDI_ServiceSendableCarrier_CycleA<__safeDI_Built>

		        public init(a_Sendable: __safeDI_ServiceSendableCarrier_CycleA<__safeDI_Built>) {
		            self.a_Sendable = a_Sendable
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ServiceSendableCarrier_CycleA<__safeDI_Built>: Sendable {
		        public let bBuilder: @Sendable () -> __safeDI_ServiceCarrier_CycleB<__safeDI_Built>

		        public init(bBuilder: @escaping @Sendable () -> __safeDI_ServiceCarrier_CycleB<__safeDI_Built>) {
		            self.bBuilder = bBuilder
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_tag __safeDI_tag_: @autoclosure @escaping @Sendable () -> Tag, __safeDI_serviceSendableBuilder: __safeDI_ServiceSendableCarrier<any Service>) {
		        let tag = SendableLazilyInstantiated<Tag>(__safeDI_tag_)
		        @inline(never) @Sendable nonisolated func __safeDI_a(tag: SendableLazilyInstantiated<Tag>) -> CycleA {
		            let __safeDI_serviceSendableBuilder_a_Sendable = __safeDI_serviceSendableBuilder.a_Sendable
		            let bBuilder = SendableInstantiator<CycleB> {
		                __safeDI_bBuilder(__safeDI_serviceSendableBuilder_a_Sendable: __safeDI_serviceSendableBuilder_a_Sendable, tag: tag.instance)
		            }
		            return CycleA(bBuilder: bBuilder)
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_bBuilder(__safeDI_serviceSendableBuilder_a_Sendable: __safeDI_ServiceSendableCarrier_CycleA<any Service>, tag: Tag) -> CycleB {
		            let __safeDI_serviceSendableBuilder_bBuilder = __safeDI_serviceSendableBuilder_a_Sendable.bBuilder()
		            let reader = Reader(tag: tag)
		            let cBuilder = SendableInstantiator<CycleC> {
		                __safeDI_cBuilder(__safeDI_serviceSendableBuilder_a_Sendable: __safeDI_serviceSendableBuilder_a_Sendable)
		            }
		            let a: CycleA = __safeDI_a(tag: SendableLazilyInstantiated<Tag> { tag })
		            let service: any Service = __safeDI_serviceSendableBuilder_bBuilder.service(tag, reader, cBuilder, a)
		            return CycleB(reader: reader, service: service, cBuilder: cBuilder, a: a)
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_cBuilder(__safeDI_serviceSendableBuilder_a_Sendable: __safeDI_ServiceSendableCarrier_CycleA<any Service>) -> CycleC {
		            let tag = Tag()
		            let bBuilder = SendableInstantiator<CycleB> {
		                __safeDI_bBuilder(__safeDI_serviceSendableBuilder_a_Sendable: __safeDI_serviceSendableBuilder_a_Sendable, tag: tag)
		            }
		            return CycleC(tag: tag, bBuilder: bBuilder)
		        }
		        let a: CycleA = __safeDI_a(tag: tag)
		        self.init(a: a)
		    }
		}

		extension Seam {
		    public enum __safeDI_Seam_784CF62F30C319F3 {}
		}
		"""])
	}

	// MARK: An onlyIfAvailable alias of a label the function a lazy cycle closes on takes

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_createsSeamsAliasAsInlineDoes_whenSeamBetweenLazyCyclesFunctionAndItsCycleClosingScopeAliasesLabelFunctionTakes() async throws {
		// `Mid`, the seam, declares an `onlyIfAvailable` alias `renamed` of its `x`, whose `X` receives `renamed` only if
		// available, and builds `A` again, which receives `renamed`. The seam's tree creates the alias after `x` and hands it
		// to `A`. Inline, `A`'s builder function takes `renamed`, which `Root` passes `nil`; that parameter does not keep
		// `Mid`'s alias from being created, as nothing above the function provides `renamed`, so the inline build agrees.
		let fixture = [
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let aBuilder: Instantiator<A>"]),
			seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let renamed: X?", "@Instantiated let midBuilder: Instantiator<Mid>"]),
			seamFixtureType(named: "Mid", isSeam: true, isFinalClass: true, declarations: [
				"@Instantiated let x: X",
				#"@Received(fulfilledByDependencyNamed: "x", ofType: X.self, onlyIfAvailable: true) let renamed: X?"#,
				"@Instantiated let aBuilder: Instantiator<A>",
			]),
			seamFixtureType(named: "X", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let renamed: X?"]),
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_aBuilder() -> A {
			            func __safeDI_midBuilder() -> Mid {
			                _ = Mid.__safeDI_Mid_CBF29CE484222325.self
			                return Mid()
			            }
			            let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
			            return A(renamed: nil, midBuilder: midBuilder)
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        self.init(aBuilder: aBuilder)
			    }
			}
			""",
			"Mid+SafeDI.swift": generatedFileHeader + """
			extension Mid {
			    /// Code you write and code SafeDI generates can both call this initializer.
			    public convenience init() {
			        let x = X(renamed: nil)
			        let renamed: X? = x // Declared as Mid.renamed
			        @inline(never) func __safeDI_aBuilder() -> A {
			            @inline(never) func __safeDI_midBuilder() -> Mid {
			                _ = Mid.__safeDI_Mid_CBF29CE484222325.self
			                return Mid()
			            }
			            let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
			            return A(renamed: renamed, midBuilder: midBuilder)
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        self.init(x: x, renamed: renamed, aBuilder: aBuilder)
			    }
			}

			extension Mid {
			    public enum __safeDI_Mid_CBF29CE484222325 {}
			}
			""",
		])
		let inlineOutput = try await executeSafeDIToolTest(swiftFileContent: inlineFixture(fixture), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(inlineOutput.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_aBuilder(renamed: X?) -> A {
			            let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
			            return A(renamed: renamed, midBuilder: midBuilder)
			        }
			        func __safeDI_midBuilder() -> Mid {
			            let x = X(renamed: nil)
			            let renamed: X? = x // Declared as Mid.renamed
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(renamed: renamed)
			            }
			            return Mid(x: x, renamed: renamed, aBuilder: aBuilder)
			        }
			        let aBuilder = Instantiator<A> {
			            __safeDI_aBuilder(renamed: nil)
			        }
			        self.init(aBuilder: aBuilder)
			    }
			}
			""",
		])
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: Self.fixtureFiles(fixture), generatedFiles: output.dependencyTreeFiles),
			knownRight: DifferentialValuePath(fixtureFiles: Self.fixtureFiles(inlineFixture(fixture)), generatedFiles: inlineOutput.dependencyTreeFiles),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_createsAliasInFillAsInlineDoes_whenFillInsideLazyCyclesFunctionAliasesLabelFunctionTakes() async throws {
		// `A`'s builder function takes `renamed`, which `Mid` declares again before building `A` again, and `A` calls `Service`,
		// whose hole `routerBuilder` `App` fills with `Router`, which declares an `onlyIfAvailable` alias `renamed` of its `x`.
		// The fill is declared inside the function, but its parameter does not keep `Router`'s alias from being created, as
		// nothing above the function provides `renamed`, so the fill builds what `Router` built inline builds.
		let core = Self.routingServiceCore
		let aliasOfX = #"@Received(fulfilledByDependencyNamed: "x", ofType: X.self, onlyIfAvailable: true) let renamed: X?"#
		let app = [
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let aBuilder: Instantiator<A>"]),
			seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let renamed: X?", "@Instantiated let service: Service", "@Instantiated let midBuilder: Instantiator<Mid>"]),
			seamFixtureType(named: "Mid", isFinalClass: true, declarations: ["@Instantiated let x: X", aliasOfX, "@Instantiated let aBuilder: Instantiator<A>"]),
			seamFixtureType(named: "Router", isFinalClass: true, declarations: ["@Instantiated let x: X", aliasOfX], conformances: ", Routing"),
			seamFixtureType(named: "X", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let renamed: X?"]),
		]
		let modules = [
			ModuleFixture(name: "Core", packageName: "pkg", swiftFileContentByFilePath: ["Service.swift": core]),
			ModuleFixture(name: "App", packageName: "app", swiftFileContent: app.map { "import Core\n\n" + $0 }, dependencies: ["Core"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let appOutput = try #require(output.modules["App"])
		#expect(appOutput.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_router_AnyRoutingBuilder_Service_routerBuilder() -> ErasedInstantiator<(), AnyRouting>.Builder {
		            func __safeDI_routerBuilder() -> Router {
		                let x = X(renamed: nil)
		                let renamed: X? = x // Declared as Router.renamed
		                return Router(x: x, renamed: renamed)
		            }
		            return { _ in AnyRouting(__safeDI_routerBuilder()) }
		        }
		        func __safeDI_router_AnyRoutingBuilder_Service() -> Service.__safeDI_Router_AnyRoutingCarrier<AnyRouting> {
		            .init(routerBuilder: { __safeDI_router_AnyRoutingBuilder_Service_routerBuilder() })
		        }
		        func __safeDI_aBuilder(renamed: X?) -> A {
		            func __safeDI_service() -> Service {
		                _ = Service.__safeDI_Service_174A522880642CA5.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Service(__safeDI_router_AnyRoutingBuilder: __safeDI_router_AnyRoutingBuilder_Service())
		            }
		            let service: Service = __safeDI_service()
		            let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
		            return A(renamed: renamed, service: service, midBuilder: midBuilder)
		        }
		        func __safeDI_midBuilder() -> Mid {
		            let x = X(renamed: nil)
		            let renamed: X? = x // Declared as Mid.renamed
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(renamed: renamed)
		            }
		            return Mid(x: x, renamed: renamed, aBuilder: aBuilder)
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(renamed: nil)
		        }
		        self.init(aBuilder: aBuilder)
		    }
		}
		"""])
		let inlineModules = [ModuleFixture(name: "App", packageName: "app", swiftFileContentByFilePath: ["Service.swift": inlineFixture([core])[0]].merging(Self.fixtureFiles(app)) { first, _ in first })]
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let inlineAppOutput = try #require(inlineOutput.modules["App"])
		#expect(inlineAppOutput.generatedFiles == ["App.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_aBuilder(renamed: X?) -> A {
		            let service: Service = __safeDI_service()
		            let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
		            return A(renamed: renamed, service: service, midBuilder: midBuilder)
		        }
		        func __safeDI_midBuilder() -> Mid {
		            let x = X(renamed: nil)
		            let renamed: X? = x // Declared as Mid.renamed
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(renamed: renamed)
		            }
		            return Mid(x: x, renamed: renamed, aBuilder: aBuilder)
		        }
		        func __safeDI_service() -> Service {
		            let routerBuilder = ErasedInstantiator<(), AnyRouting> {
		                AnyRouting(__safeDI_routerBuilder())
		            }
		            return Service(routerBuilder: routerBuilder)
		        }
		        func __safeDI_routerBuilder() -> Router {
		            let x = X(renamed: nil)
		            let renamed: X? = x // Declared as Router.renamed
		            return Router(x: x, renamed: renamed)
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(renamed: nil)
		        }
		        self.init(aBuilder: aBuilder)
		    }
		}
		"""])
		// An `ErasedInstantiator` is not traversed, so the probe holds the `Router` each `A` – the first, and the one `Mid`
		// builds again – builds.
		try await expectDifferentialValuesAgree(
			feature: Self.differentialValuePath(of: output, modules: modules),
			knownRight: Self.differentialValuePath(of: inlineOutput, modules: inlineModules),
			probes: [DifferentialValueProbe(#"{ () -> (Router, Router) in let a = Root().aBuilder.instantiate(); let aBuiltAgain = a.midBuilder.instantiate().aBuilder.instantiate(); return (a.service.routerBuilder.instantiate().routing as! Router, aBuiltAgain.service.routerBuilder.instantiate().routing as! Router) }()"#)],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNilInFillAsInlineDoes_whenFillInsideLazyCyclesFunctionBuildsTypeAsLabelFunctionTakes() async throws {
		// `A`'s builder function takes `renamed`, which `Mid` declares again before building `A` again, and `A` calls `Service`,
		// whose hole `routerBuilder` `App` fills with `Router`, which instantiates `renamed: X`, whose `X` receives `renamed`
		// only if available. The fill is declared inside the function, but the parameter does not stand in for `renamed`
		// while `Router`'s is still being built, so the fill passes `X` `nil`, as `Router` built inline does.
		let core = Self.routingServiceCore
		let app = [
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let renamed: X", "@Instantiated let aBuilder: Instantiator<A>"]),
			seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let renamed: X?", "@Instantiated let service: Service", "@Instantiated let midBuilder: Instantiator<Mid>"]),
			seamFixtureType(named: "Mid", isFinalClass: true, declarations: ["@Instantiated let renamed: X", "@Instantiated let aBuilder: Instantiator<A>"]),
			seamFixtureType(named: "Router", isFinalClass: true, declarations: ["@Instantiated let renamed: X"], conformances: ", Routing"),
			seamFixtureType(named: "X", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let renamed: X?"]),
		]
		let modules = [
			ModuleFixture(name: "Core", packageName: "pkg", swiftFileContentByFilePath: ["Service.swift": core]),
			ModuleFixture(name: "App", packageName: "app", swiftFileContent: app.map { "import Core\n\n" + $0 }, dependencies: ["Core"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let appOutput = try #require(output.modules["App"])
		#expect(appOutput.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_router_AnyRoutingBuilder_Service_routerBuilder() -> ErasedInstantiator<(), AnyRouting>.Builder {
		            func __safeDI_routerBuilder() -> Router {
		                let renamed = X(renamed: nil)
		                return Router(renamed: renamed)
		            }
		            return { _ in AnyRouting(__safeDI_routerBuilder()) }
		        }
		        func __safeDI_router_AnyRoutingBuilder_Service() -> Service.__safeDI_Router_AnyRoutingCarrier<AnyRouting> {
		            .init(routerBuilder: { __safeDI_router_AnyRoutingBuilder_Service_routerBuilder() })
		        }
		        let renamed = X(renamed: nil)
		        func __safeDI_aBuilder(renamed: X?) -> A {
		            func __safeDI_service() -> Service {
		                _ = Service.__safeDI_Service_174A522880642CA5.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Service(__safeDI_router_AnyRoutingBuilder: __safeDI_router_AnyRoutingBuilder_Service())
		            }
		            let service: Service = __safeDI_service()
		            let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
		            return A(renamed: renamed, service: service, midBuilder: midBuilder)
		        }
		        func __safeDI_midBuilder() -> Mid {
		            let renamed = X(renamed: nil)
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(renamed: renamed)
		            }
		            return Mid(renamed: renamed, aBuilder: aBuilder)
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(renamed: renamed)
		        }
		        self.init(renamed: renamed, aBuilder: aBuilder)
		    }
		}
		"""])
		let inlineModules = [ModuleFixture(name: "App", packageName: "app", swiftFileContentByFilePath: ["Service.swift": inlineFixture([core])[0]].merging(Self.fixtureFiles(app)) { first, _ in first })]
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let inlineAppOutput = try #require(inlineOutput.modules["App"])
		#expect(inlineAppOutput.generatedFiles == ["App.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        let renamed = X(renamed: nil)
		        func __safeDI_aBuilder(renamed: X?) -> A {
		            let service: Service = __safeDI_service()
		            let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
		            return A(renamed: renamed, service: service, midBuilder: midBuilder)
		        }
		        func __safeDI_midBuilder() -> Mid {
		            let renamed = X(renamed: nil)
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(renamed: renamed)
		            }
		            return Mid(renamed: renamed, aBuilder: aBuilder)
		        }
		        func __safeDI_service() -> Service {
		            let routerBuilder = ErasedInstantiator<(), AnyRouting> {
		                AnyRouting(__safeDI_routerBuilder())
		            }
		            return Service(routerBuilder: routerBuilder)
		        }
		        func __safeDI_routerBuilder() -> Router {
		            let renamed = X(renamed: nil)
		            return Router(renamed: renamed)
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(renamed: renamed)
		        }
		        self.init(renamed: renamed, aBuilder: aBuilder)
		    }
		}
		"""])
		// An `ErasedInstantiator` is not traversed, so the probe holds the `Router` each `A` – the first, and the one `Mid`
		// builds again – builds.
		try await expectDifferentialValuesAgree(
			feature: Self.differentialValuePath(of: output, modules: modules),
			knownRight: Self.differentialValuePath(of: inlineOutput, modules: inlineModules),
			probes: [DifferentialValueProbe(#"{ () -> (Router, Router) in let a = Root().aBuilder.instantiate(); let aBuiltAgain = a.midBuilder.instantiate().aBuilder.instantiate(); return (a.service.routerBuilder.instantiate().routing as! Router, aBuiltAgain.service.routerBuilder.instantiate().routing as! Router) }()"#)],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNearestDeclarationToSeamReenteredThroughCycleClosedByConstant_whenTypeInsideSeamDeclaresLabelSeamReceives() async throws {
		// The test above with `T3` instantiated as a constant: the seam's own tree calls `T3`'s generated initializer again,
		// and the inline build closes the cycle with the constant `t3` inside `T0`, which calls `Root`'s builder function with
		// `T0`'s `t1Builder`, the nearest.
		let fixture = [
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let t1Builder: Instantiator<T1>", "@Instantiated let t3: T3"]),
			seamFixtureType(named: "T0", isFinalClass: true, declarations: ["@Instantiated let t1Builder: Instantiator<T1>", "@Instantiated let t3: T3"]),
			Self.t1,
			Self.t3,
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t1Builder() -> T1 {
			            T1()
			        }
			        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
			        func __safeDI_t3() -> T3 {
			            _ = T3.__safeDI_T3_637A336A650792AD.self
			            return T3(__safeDI_t1Builder: t1Builder)
			        }
			        let t3: T3 = __safeDI_t3()
			        self.init(t1Builder: t1Builder, t3: t3)
			    }
			}
			""",
			"T3+SafeDI.swift": generatedFileHeader + """
			extension T3 {
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_t1Builder t1Builder: Instantiator<T1>) {
			        @inline(never) func __safeDI_t1Builder() -> T1 {
			            T1()
			        }
			        @inline(never) func __safeDI_t0Builder() -> T0 {
			            let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
			            @inline(never) func __safeDI_t3() -> T3 {
			                _ = T3.__safeDI_T3_637A336A650792AD.self
			                return T3(__safeDI_t1Builder: t1Builder)
			            }
			            let t3: T3 = __safeDI_t3()
			            return T0(t1Builder: t1Builder, t3: t3)
			        }
			        let t0Builder = Instantiator<T0>(__safeDI_t0Builder)
			        self.init(t0Builder: t0Builder, t1Builder: t1Builder)
			    }
			}

			extension T3 {
			    public enum __safeDI_T3_637A336A650792AD {}
			}
			""",
		])
		let inlineOutput = try await executeSafeDIToolTest(swiftFileContent: inlineFixture(fixture), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(inlineOutput.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t1Builder() -> T1 {
			            T1()
			        }
			        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
			        func __safeDI_t3(t1Builder: Instantiator<T1>) -> T3 {
			            let t0Builder = Instantiator<T0>(__safeDI_t0Builder)
			            return T3(t0Builder: t0Builder, t1Builder: t1Builder)
			        }
			        func __safeDI_t0Builder() -> T0 {
			            let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
			            let t3: T3 = __safeDI_t3(t1Builder: t1Builder)
			            return T0(t1Builder: t1Builder, t3: t3)
			        }
			        let t3: T3 = __safeDI_t3(t1Builder: t1Builder)
			        self.init(t1Builder: t1Builder, t3: t3)
			    }
			}
			""",
		])
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: Self.fixtureFiles(fixture), generatedFiles: output.dependencyTreeFiles),
			knownRight: DifferentialValuePath(fixtureFiles: Self.fixtureFiles(inlineFixture(fixture)), generatedFiles: inlineOutput.dependencyTreeFiles),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_closesCyclesInsideSeamsInitializer_whenSeamsTreeHoldsCyclesClosedByConstantAndByLazilyInstantiatedDependency() async throws {
		// `S`'s tree holds `a -> b -> cBuilder -> a`, closed by `C`'s constant `a`, and `d -> eBuilder -> d`, closed by `E`'s
		// lazily instantiated `d`: its generated initializer holds both, and `Root` calls it.
		let fixture = [
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let s: S"]),
			seamFixtureType(named: "S", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let a: A", "@Instantiated let d: D"]),
			seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Instantiated let b: B"]),
			seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Instantiated let cBuilder: Instantiator<C>"]),
			seamFixtureType(named: "C", isFinalClass: true, declarations: ["@Instantiated let a: A"]),
			seamFixtureType(named: "D", isFinalClass: true, declarations: ["@Instantiated let eBuilder: Instantiator<E>"]),
			seamFixtureType(named: "E", isFinalClass: true, declarations: ["@Instantiated let d: LazilyInstantiated<D>"]),
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_s() -> S {
			            _ = S.__safeDI_S_CBF29CE484222325.self
			            return S()
			        }
			        let s: S = __safeDI_s()
			        self.init(s: s)
			    }
			}
			""",
			"S+SafeDI.swift": generatedFileHeader + """
			extension S {
			    /// Code you write and code SafeDI generates can both call this initializer.
			    public convenience init() {
			        @inline(never) func __safeDI_a() -> A {
			            let b: B = __safeDI_b()
			            return A(b: b)
			        }
			        @inline(never) func __safeDI_b() -> B {
			            let cBuilder = Instantiator<C>(__safeDI_cBuilder)
			            return B(cBuilder: cBuilder)
			        }
			        @inline(never) func __safeDI_cBuilder() -> C {
			            let a: A = __safeDI_a()
			            return C(a: a)
			        }
			        let a: A = __safeDI_a()
			        @inline(never) func __safeDI_d() -> D {
			            let eBuilder = Instantiator<E>(__safeDI_eBuilder)
			            return D(eBuilder: eBuilder)
			        }
			        @inline(never) func __safeDI_eBuilder() -> E {
			            let d = LazilyInstantiated<D>(__safeDI_d)
			            return E(d: d)
			        }
			        let d: D = __safeDI_d()
			        self.init(a: a, d: d)
			    }
			}

			extension S {
			    public enum __safeDI_S_CBF29CE484222325 {}
			}
			""",
		])
		let inlineOutput = try await executeSafeDIToolTest(swiftFileContent: inlineFixture(fixture), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: Self.fixtureFiles(fixture), generatedFiles: output.dependencyTreeFiles),
			knownRight: DifferentialValuePath(fixtureFiles: Self.fixtureFiles(inlineFixture(fixture)), generatedFiles: inlineOutput.dependencyTreeFiles),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: A lazy cycle around a call of a tier that omits a parameter

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorAtScopeBetween_whenCycleClosingScopePassesValueThatTierCalledInClosedOnFunctionOmits() async {
		// `Mid` declares `theme` between `A` and a scope that closes the cycle on `A`'s builder function, which therefore takes
		// `theme`: `Root` passes `nil`, `Mid`'s cycle-closing scope its own `theme`, and `Detour`'s the function's parameter. The
		// function's body calls `Service`'s `public` tier, which omits `theme`: built inline, the `Badge` of the `A` built again
		// under `Mid` would be handed `Mid`'s.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			Self.tierOmissionError(provider: "Mid", fixtures)
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.tierOmissionModules(appPackage: "Other", appFiles: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let aBuilder: Instantiator<A>"]),
				seamFixtureType(named: "A", declarations: ["@Instantiated let service: Service", "@Instantiated let midBuilder: Instantiator<Mid>", "@Instantiated let detourBuilder: Instantiator<Detour>"]),
				seamFixtureType(named: "Mid", declarations: ["@Forwarded let theme: [3 of Int]", "@Instantiated let aBuilder: Instantiator<A>"]),
				seamFixtureType(named: "Detour", declarations: ["@Instantiated let aBuilder: Instantiator<A>"]),
			]), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorAtScopeBetween_whenSeamsOwnTreesCycleClosingScopePassesValueThatTierCalledInClosedOnFunctionOmits() async {
		// As above, with `Root` a seam: its own tree is judged as a production root's is. The value `Service`'s `public`
		// tier omits is a parameter of `A`'s builder function, which the seam's place graph judges at the calls of the
		// function: `Mid`'s call, which closes the cycle on `A`, passes its own `theme`.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			Self.tierOmissionError(provider: "Mid", fixtures)
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.tierOmissionModules(appPackage: "Other", appFiles: [
				seamFixtureType(named: "Root", isSeam: true, declarations: ["@Instantiated let aBuilder: Instantiator<A>"]),
				seamFixtureType(named: "A", declarations: ["@Instantiated let service: Service", "@Instantiated let midBuilder: Instantiator<Mid>", "@Instantiated let detourBuilder: Instantiator<Detour>"]),
				seamFixtureType(named: "Mid", declarations: ["@Forwarded let theme: [3 of Int]", "@Instantiated let aBuilder: Instantiator<A>"]),
				seamFixtureType(named: "Detour", declarations: ["@Instantiated let aBuilder: Instantiator<A>"]),
			]), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorAtScopeBetween_whenSeamsOwnTreeBuildsTypeTakingCycleParameterAlongTwoRoutes() async {
		// The seam `Root` builds `T` and `C`, each of which builds the other: `T` is built in line beneath `Root` and beneath
		// `Root`'s `C`, and beneath `Root`'s `T` the `C` that builds `T` again closes the cycle on it, passing its `theme` to
		// `T`'s builder function. `T` calls `Service`'s `public` tier, which omits `theme`. The value the tier omits is a
		// parameter of `T`'s builder function, judged at the calls of the function: `C`'s `theme` is dropped on both routes,
		// and reported once.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			Self.tierOmissionError(provider: "C", fixtures)
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.tierOmissionModules(appPackage: "Other", appFiles: [
				seamFixtureType(named: "Root", isSeam: true, declarations: ["@Instantiated let tBuilder: Instantiator<T>", "@Instantiated let cBuilder: Instantiator<C>"]),
				seamFixtureType(named: "T", declarations: ["@Instantiated let service: Service", "@Instantiated let cBuilder: Instantiator<C>"]),
				seamFixtureType(named: "C", declarations: ["@Forwarded let theme: [3 of Int]", "@Instantiated let tBuilder: Instantiator<T>"]),
			]), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorAtEachProvider_whenRingMembersFunctionTakesOmittedValueAtSomePlacesOfLevelReachedAlongSeveralRoutes() async {
		// The ring above, with the seam `Root` and `M0` forwarding `theme` and `M1` and `M2` receiving it: where a call closes
		// the cycle on a member's function decides whether the function takes `theme` there, while its level, reached along
		// several routes, holds one list of what it takes at any place. `Service`'s `public` tier omits `theme`, which `M0`
		// and the seam provide.
		let members = ["M0", "M1", "M2"]
		var appFiles = [seamFixtureType(named: "Root", isSeam: true, declarations: ["@Forwarded let theme: [3 of Int]"] + members.map { "@Instantiated let mark\($0): Mark\($0)" } + members.map { "@Instantiated let \($0.lowercased())Builder: Instantiator<\($0)>" })]
		for member in members {
			let others = members.filter { $0 != member }
			appFiles.append(seamFixtureType(named: "Mark\(member)", isFinalClass: true, declarations: []))
			appFiles.append(seamFixtureType(named: member, declarations: [member == "M0" ? "@Forwarded let theme: [3 of Int]" : "@Received let theme: [3 of Int]", "@Instantiated let mark\(member): Mark\(member)"] + others.map { "@Received let mark\($0): Mark\($0)" } + others.map { "@Instantiated let \($0.lowercased())Builder: Instantiator<\($0)>" } + ["@Instantiated let service: Service"]))
		}
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			Self.tierOmissionError(provider: "M0", line: 16, fixtures) + "\n" + Self.tierOmissionError(provider: "Root", line: 16, fixtures)
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.tierOmissionModules(appPackage: "Other", appFiles: appFiles), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorAtScopeBetween_whenConstantClosingCycleOnLazilyInstantiatedDeclarationPassesValueThatTierCalledInClosedOnFunctionOmits() async {
		// As above, with `Root` declaring `a` lazily instantiated and `Mid`'s constant `a` closing the cycle on it: the
		// function the cycle closes on is the wrapper's, which `Mid`'s `a` calls with its own `theme`.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			Self.tierOmissionError(provider: "Mid", fixtures)
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.tierOmissionModules(appPackage: "Other", appFiles: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let a: LazilyInstantiated<A>"]),
				seamFixtureType(named: "A", declarations: ["@Instantiated let service: Service", "@Instantiated let midBuilder: Instantiator<Mid>", "@Instantiated let detourBuilder: Instantiator<Detour>"]),
				seamFixtureType(named: "Mid", declarations: ["@Forwarded let theme: [3 of Int]", "@Instantiated let a: A"]),
				seamFixtureType(named: "Detour", declarations: ["@Instantiated let aBuilder: Instantiator<A>"]),
			]), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorAtScopeBetweenAlone_whenScopeDeclaringFunctionBuildsItsDeclarationAfterCallingIt() async {
		// `Root`'s `theme` receives `aBuilder`, so it is built after it, and `Root`'s call of `A`'s builder function passes `nil`:
		// only `Mid`'s cycle-closing scope passes the function a `theme` that `Service`'s `public` tier omits. `AppTheme`, in
		// another package, conforms to `Hub.Space.Theme`, which SafeDI proves narrower than `public` (`hubSpaceThemeModules`).
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			Self.hubSpaceThemeTierOmissionError(provider: "Mid", fixtures)
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.hubSpaceThemeModules(appPackage: "Other", appFiles: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let theme: any Hub.Space.Theme"]),
				Self.appTheme(declarations: ["@Received let aBuilder: Instantiator<A>"]),
				seamFixtureType(named: "A", declarations: ["@Instantiated let service: Service", "@Instantiated let midBuilder: Instantiator<Mid>"]),
				seamFixtureType(named: "Mid", declarations: ["@Forwarded let theme: any Hub.Space.Theme", "@Instantiated let aBuilder: Instantiator<A>"]),
			]), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorAtEachDeclarationCallsPass_whenFunctionsCallPassesParameterOfEnclosingFunction() async {
		// `B`'s builder function takes `theme`, which `Mid` declares before closing the cycle on it, and is declared in the body of
		// `A`'s, which takes `theme` too, since `X` declares it before closing the cycle on `A`: `A`'s function passes its parameter
		// on to `B`'s, and `Shell` and `X`'s cycle-closing scope pass it theirs. Built inline, the `Badge` in `B`'s body would be
		// handed each of the three, which `Service`'s `public` tier omits.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			["Mid", "Shell", "X"].map { Self.tierOmissionError(provider: $0, fixtures) }.joined(separator: "\n")
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.tierOmissionModules(appPackage: "Other", appFiles: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let shellBuilder: Instantiator<Shell>"]),
				seamFixtureType(named: "Shell", declarations: ["@Forwarded let theme: [3 of Int]", "@Instantiated let aBuilder: Instantiator<A>"]),
				seamFixtureType(named: "A", declarations: ["@Instantiated let bBuilder: Instantiator<B>", "@Instantiated let xBuilder: Instantiator<X>"]),
				seamFixtureType(named: "X", declarations: ["@Forwarded let theme: [3 of Int]", "@Instantiated let aBuilder: Instantiator<A>"]),
				seamFixtureType(named: "B", declarations: ["@Instantiated let service: Service", "@Instantiated let midBuilder: Instantiator<Mid>"]),
				seamFixtureType(named: "Mid", declarations: ["@Forwarded let theme: [3 of Int]", "@Instantiated let bBuilder: Instantiator<B>"]),
			]), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_callsTierPassingNothing_whenCycleClosingScopeIsBuiltInsideTreeOfDeclarationBetween() async throws {
		// The cycle closes inside the tree of `Mid`'s `theme`, which is still being built there, so the cycle-closing scope
		// passes `nil`, as `Root` does: no call holds a value the `public` tier omits. `Hub.Space.Theme` is `public`, but SafeDI
		// proves it narrower (`hubSpaceThemeModules`), so `Service`'s `public` tier omits `theme`. The values agree with a
		// build in `Feature`'s package.
		let modules = Self.hubSpaceThemeModules(appPackage: "Other", appFiles: Self.cycleBetweenAppFiles)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(Hubs)
		import Hubs
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Root {
		    public init() {
		        func __safeDI_aBuilder() -> A {
		            func __safeDI_service() -> Service {
		                _ = Service.__safeDI_Service_DC70414D97AA0952.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return Service()
		            }
		            let service: Service = __safeDI_service()
		            let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
		            return A(service: service, midBuilder: midBuilder)
		        }
		        func __safeDI_midBuilder() -> Mid {
		            let theme: any Hub.Space.Theme = __safeDI_theme()
		            return Mid(theme: theme)
		        }
		        func __safeDI_theme() -> AppTheme {
		            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
		            return AppTheme(aBuilder: aBuilder)
		        }
		        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
		        self.init(aBuilder: aBuilder)
		    }
		}
		"""])
		guard compileVerificationIsEnabled else { return }
		let samePackageModules = Self.hubSpaceThemeModules(appPackage: "Shop", appFiles: Self.cycleBetweenAppFiles)
		let samePackageOutput = try await executeSafeDIToolMultiModuleTest(modules: samePackageModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: Self.differentialValuePath(of: output, modules: modules),
			knownRight: Self.differentialValuePath(of: samePackageOutput, modules: samePackageModules),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_closesLazyCycleOnHolePropertyInsideFill_whenRootFillsSeamsBuilder() async throws {
		// `Root` fills the builder of `Service`'s erased hole `routerBuilder` with `Router`, whose `tBuilder` builds `T`, which
		// instantiates `routerBuilder` again: a lazy cycle that closes on the hole's property inside the fill. `T` declares
		// `analytics` again, so the function the cycle closes on, declared inside the fill, takes `analytics`, which the
		// fill passes from the field it binds and `T` passes its own, as any scope's function does. Generation ends, and
		// every module compiles.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Core", packageName: "pkg", swiftFileContent: [
					"""
					@Instantiable
					public final class Analytics: Instantiable {
					    public init() {}
					}

					public protocol Routing {}

					public struct AnyRouting {
					    public init(_ routing: any Routing) {}
					}

					@Instantiable
					public struct Profile: Instantiable {
					    public init(routing: AnyRouting) {
					        self.routing = routing
					    }

					    @Received let routing: AnyRouting
					}

					@Instantiable(generateDependencyTree: true)
					public final class Service: Instantiable {
					    public init(analytics: Analytics, routerBuilder: ErasedInstantiator<(), AnyRouting>) {
					        self.analytics = analytics
					        self.routerBuilder = routerBuilder
					    }

					    @Received let analytics: Analytics
					    @Instantiated(fulfilledByType: "Router", erasedToConcreteExistential: true) let routerBuilder: ErasedInstantiator<(), AnyRouting>
					}
					""",
				]),
				ModuleFixture(name: "App", packageName: "app", swiftFileContent: [
					"""
					import Core

					@Instantiable
					public final class Router: Instantiable, Routing {
					    public init(analytics: Analytics, tBuilder: Instantiator<T>) {
					        self.analytics = analytics
					        self.tBuilder = tBuilder
					    }

					    @Received let analytics: Analytics
					    @Instantiated let tBuilder: Instantiator<T>
					}

					@Instantiable
					public final class T: Instantiable {
					    public init(analytics: Analytics, routerBuilder: ErasedInstantiator<(), AnyRouting>) {
					        self.analytics = analytics
					        self.routerBuilder = routerBuilder
					    }

					    @Instantiated let analytics: Analytics
					    @Instantiated(fulfilledByType: "Router", erasedToConcreteExistential: true) let routerBuilder: ErasedInstantiator<(), AnyRouting>
					}

					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(analytics: Analytics, service: Service) {
					        self.analytics = analytics
					        self.service = service
					    }

					    @Instantiated let analytics: Analytics
					    @Instantiated let service: Service
					}
					""",
				], dependencies: ["Core"]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_router_AnyRoutingBuilder_Service_routerBuilder(analytics: Analytics) -> ErasedInstantiator<(), AnyRouting>.Builder {
		            func __safeDI_routerBuilder(analytics: Analytics) -> Router {
		                func __safeDI_tBuilder() -> T {
		                    let analytics = Analytics()
		                    let routerBuilder = ErasedInstantiator<(), AnyRouting> {
		                        AnyRouting(__safeDI_routerBuilder(analytics: analytics))
		                    }
		                    return T(analytics: analytics, routerBuilder: routerBuilder)
		                }
		                let tBuilder = Instantiator<T>(__safeDI_tBuilder)
		                return Router(analytics: analytics, tBuilder: tBuilder)
		            }
		            return { _ in AnyRouting(__safeDI_routerBuilder(analytics: analytics)) }
		        }
		        func __safeDI_router_AnyRoutingBuilder_Service() -> Service.__safeDI_Router_AnyRoutingCarrier<AnyRouting> {
		            .init(routerBuilder: { values_analytics in __safeDI_router_AnyRoutingBuilder_Service_routerBuilder(analytics: values_analytics) })
		        }
		        let analytics = Analytics()
		        func __safeDI_service() -> Service {
		            _ = Service.__safeDI_Service_50A44EBD1F95C049.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Service(__safeDI_analytics: analytics, __safeDI_router_AnyRoutingBuilder: __safeDI_router_AnyRoutingBuilder_Service())
		        }
		        let service: Service = __safeDI_service()
		        self.init(analytics: analytics, service: service)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorAtScopeBetween_whenCycleClosingScopePassesValueThatPublicMockTierCalledInClosedOnFunctionOmits() async {
		// As for a seam's tier: `Screen`'s mock builds `A` again under `Mid`, and the inline mock would hand `Mid`'s `filter` to
		// `TokenCache`, in the tree of the `public` mock of `Service` that `A`'s builder function calls, which omits `filter`.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["Mid.swift"]):11:5: error: `Mid` provides `filter: [3 of Int]`, but the `public` mock SafeDI generated for `Service` in module `Core`, the narrowest one module `App` can call, does not take it: `Service.mock` takes `filter` only on its `package` tier, so this call would pass `nil` to `TokenCache`, which the inline mock would hand `filter`. `[3 of Int]` is `package` as far as SafeDI can tell: SafeDI cannot read its spelling, and every initializer, `instantiate(…)` and mock method that mentions it in module `Core` or on a type that receives it is `package` (`TokenCache.init(filter:)`); a mention on any other declaration matches it by name alone, so it does not count. Widen `TokenCache.init(filter:)` to `public`; mention `[3 of Int]` in a `public` initializer, `instantiate(…)` or mock method SafeDI records; or stop providing `filter` on this path.
			\(fixtures["Core"]!["Service.swift"]):9:5: note: `TokenCache` receives `filter: [3 of Int]?` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(name: "Core", packageName: "pkg", swiftFileContentByFilePath: ["Service.swift": """
					import SafeDI

					@Instantiable
					package struct TokenCache: Instantiable {
					    package init(filter: [3 of Int]?) {
					        self.filter = filter
					    }

					    @Received(onlyIfAvailable: true) let filter: [3 of Int]?
					}

					@Instantiable(generateMock: .public)
					public struct Service: Instantiable {
					    package init(tokenCache: TokenCache) {
					        self.tokenCache = tokenCache
					    }

					    @Instantiated let tokenCache: TokenCache
					}
					"""]),
					ModuleFixture(name: "App", packageName: "app", swiftFileContent: [
						seamFixtureType(named: "Screen", declarations: ["@Instantiated let aBuilder: Instantiator<A>"])
							.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n"),
						seamFixtureType(named: "A", declarations: ["@Instantiated let service: Service", "@Instantiated let midBuilder: Instantiator<Mid>"]),
						seamFixtureType(named: "Mid", declarations: ["@Forwarded let filter: [3 of Int]", "@Instantiated let aBuilder: Instantiator<A>"]),
					].map { "import Core\nimport SafeDI\n\n" + $0 }, dependencies: ["Core"]),
				],
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorAtScopeBetween_whenConstantClosingCycleOnLazilyInstantiatedDeclarationPassesValueThatPublicMockTierCalledInClosedOnFunctionOmits() async {
		// As above, with `Screen` declaring `a` lazily instantiated and `Mid`'s constant `a` closing the cycle on it.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["Mid.swift"]):11:5: error: `Mid` provides `filter: [3 of Int]`, but the `public` mock SafeDI generated for `Service` in module `Core`, the narrowest one module `App` can call, does not take it: `Service.mock` takes `filter` only on its `package` tier, so this call would pass `nil` to `TokenCache`, which the inline mock would hand `filter`. `[3 of Int]` is `package` as far as SafeDI can tell: SafeDI cannot read its spelling, and every initializer, `instantiate(…)` and mock method that mentions it in module `Core` or on a type that receives it is `package` (`TokenCache.init(filter:)`); a mention on any other declaration matches it by name alone, so it does not count. Widen `TokenCache.init(filter:)` to `public`; mention `[3 of Int]` in a `public` initializer, `instantiate(…)` or mock method SafeDI records; or stop providing `filter` on this path.
			\(fixtures["Core"]!["Service.swift"]):9:5: note: `TokenCache` receives `filter: [3 of Int]?` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(name: "Core", packageName: "pkg", swiftFileContentByFilePath: ["Service.swift": """
					import SafeDI

					@Instantiable
					package struct TokenCache: Instantiable {
					    package init(filter: [3 of Int]?) {
					        self.filter = filter
					    }

					    @Received(onlyIfAvailable: true) let filter: [3 of Int]?
					}

					@Instantiable(generateMock: .public)
					public struct Service: Instantiable {
					    package init(tokenCache: TokenCache) {
					        self.tokenCache = tokenCache
					    }

					    @Instantiated let tokenCache: TokenCache
					}
					"""]),
					ModuleFixture(name: "App", packageName: "app", swiftFileContent: [
						seamFixtureType(named: "Screen", declarations: ["@Instantiated let a: LazilyInstantiated<A>"])
							.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n"),
						seamFixtureType(named: "A", declarations: ["@Instantiated let service: Service", "@Instantiated let midBuilder: Instantiator<Mid>"]),
						seamFixtureType(named: "Mid", declarations: ["@Forwarded let filter: [3 of Int]", "@Instantiated let a: A"]),
					].map { "import Core\nimport SafeDI\n\n" + $0 }, dependencies: ["Core"]),
				],
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// MARK: A lazy cycle around a call of a public mock, for a label the mock binds nothing for

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesOverrideWhereClosedOnFunctionIsDeclared_whenOnlyCallOfPublicMockReceivesLabelAndNothingAboveProvidesIt() async throws {
		// `A`'s builder function calls `Service`'s `public` mock, which takes `filter` for `TokenCache`, and takes `filter` itself, since
		// `Mid` forwards it before closing the cycle on `A`. Only that call receives `filter`, so `Screen`'s internal mock takes an
		// override for it, as for a receive only if available in its own tree, and passes the function that override, which is
		// `nil` unless a test sets it, as a production root passes `nil` where nothing above provides a receive only if available.
		// `Mid`'s cycle-closing scope passes its own `filter`.
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.publicMockLazyCycleModules(core: Self.coreWhosePublicMockTakesFilter, appFiles: [
			Self.screen(generateMock: "true"),
			Self.aCallingPublicMock,
			Self.midForwardingFilter,
		]), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            aBuilder: A.SafeDIMockConfiguration = .init(),
		            filter: Filter? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                aBuilder: aBuilder
		            )
		            self.filter = filter
		        }

		        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }
		        let filter: Filter?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                aBuilder: A.SafeDIMockConfiguration
		            ) {
		                self.aBuilder = aBuilder
		            }

		            let aBuilder: A.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let filter: Filter? = safeDIOverrides.filter
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_aBuilder(filter: Filter?, __safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
		            _ = Service.__safeDI_Service_mock_7257C1618F8CE2B3.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let service = Service.__safeDI_mock(filter: filter, safeDIOverrides: __safeDI_entered.configuration.service)
		            let midBuilder = Instantiator<Mid> { __safeDI_midBuilder(filter: $0, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.midBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(service, midBuilder) } else { A(service: service, midBuilder: midBuilder) }
		        }
		        func __safeDI_midBuilder(filter: Filter, __safeDI_entered: __safeDI_Entered<Mid.SafeDIMockConfiguration>) -> Mid {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(filter: filter, __safeDI_entered: __safeDI_entered.entering(0, A.SafeDIMockConfiguration()))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(filter, aBuilder) } else { Mid(filter: filter, aBuilder: aBuilder) }
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(filter: filter, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.aBuilder))
		        }
		        return Screen(aBuilder: aBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Mid {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            _ safeDIBuilder: ((Filter, Instantiator<A>) -> Mid)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Filter, Instantiator<A>) -> Mid)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                safeDIBuilder: ((Filter, Instantiator<A>) -> Mid)?
		            ) {
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let safeDIBuilder: ((Filter, Instantiator<A>) -> Mid)?
		        }
		    }
		}

		extension A {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            service: Service.SafeDIOverrides = .init(),
		            midBuilder: Mid.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Service, Instantiator<Mid>) -> A)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                service: service,
		                midBuilder: midBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var service: Service.SafeDIOverrides { __safeDI_storage.service }
		        var midBuilder: Mid.SafeDIMockConfiguration { __safeDI_storage.midBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Service, Instantiator<Mid>) -> A)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                service: Service.SafeDIOverrides,
		                midBuilder: Mid.SafeDIMockConfiguration,
		                safeDIBuilder: ((Service, Instantiator<Mid>) -> A)?
		            ) {
		                self.service = service
		                self.midBuilder = midBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let service: Service.SafeDIOverrides
		            let midBuilder: Mid.SafeDIMockConfiguration
		            let safeDIBuilder: ((Service, Instantiator<Mid>) -> A)?
		        }
		    }
		}

		final class __safeDI_Made<Configuration> {
		    init(_ make: @escaping () -> Configuration) {
		        self.make = make
		    }
		    lazy var configuration: Configuration = make()
		    let make: () -> Configuration
		}
		struct __safeDI_Configured<Configuration> {
		    let made: __safeDI_Made<Configuration>
		}
		final class __safeDI_Place {
		    let slot: Int?
		    let isNearestOfType: Bool
		    let configured: Any
		    let above: __safeDI_Place?
		    let jump: __safeDI_Place?
		    let nearestOfTypeAbove: __safeDI_Place?
		    let configuredType: ObjectIdentifier
		    let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		    let depth: Int
		    let entered0: UInt64
		    init(slot: Int?, isNearestOfType: Bool, configured: Any, above: __safeDI_Place?) {
		        self.slot = slot
		        self.isNearestOfType = isNearestOfType
		        self.configured = configured
		        self.above = above
		        let depthAbove = above?.depth ?? 0
		        let near = above?.jump
		        let nearDepth = near?.depth ?? 0
		        depth = depthAbove + 1
		        jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		        let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        nearestOfTypeAbove = nearestAbove
		        configuredType = ObjectIdentifier(type(of: configured))
		        if isNearestOfType, let nearestAbove {
		            var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		            nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		            nearestOfEachTypeAbove = nearestOfEachType
		        } else {
		            nearestOfEachTypeAbove = [:]
		        }
		        let word = slot.map { $0 >> 6 } ?? -1
		        let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		        entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		    }
		    func has(_ slot: Int) -> Bool {
		        let bit: UInt64 = 1 << UInt64(slot & 63)
		        switch slot >> 6 {
		        case 0: return entered0 & bit != 0
		        default: return false
		        }
		    }
		}
		struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil) {
		        self.init(made: __safeDI_Made(configuration), top: top)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?) {
		        self.made = made
		        self.top = top
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		        let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		        var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        if let candidate = place, candidate.configuredType != type {
		            place = candidate.nearestOfEachTypeAbove[type]
		        }
		        guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		        return found.made
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		        if var place = top, place.has(slot) {
		            while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                place = next
		            }
		            if let found = place.configured as? __safeDI_Configured<Handed> {
		                return .init(made: found.made, top: place)
		            }
		        }
		        if nearestOfType, let nearest = nearest(Handed.self) {
		            return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), above: top))
		        }
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), above: top))
		    }
		}
		#endif
		""" + "\n"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesOverrideWhereClosedOnFunctionIsDeclared_whenOnlyCallOfPublicMockReceivesInstantiatorAndNothingAboveProvidesIt() async throws {
		// As for a constant: only the call of `Service`'s `public` mock receives `filterBuilder: Instantiator<Filter>?`, so `Screen`'s
		// mock passes `A`'s builder function its override, and `Mid`'s cycle-closing scope its own `filterBuilder`.
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.publicMockLazyCycleModules(core: Self.coreWhosePublicMockTakesFilterBuilder, appFiles: [
			Self.screen(generateMock: "true"),
			Self.aCallingPublicMock,
			seamFixtureType(named: "Mid", declarations: ["@Forwarded let filterBuilder: Instantiator<Filter>", "@Instantiated let aBuilder: Instantiator<A>"]),
		]), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            aBuilder: A.SafeDIMockConfiguration = .init(),
		            filterBuilder: Instantiator<Filter>? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                aBuilder: aBuilder
		            )
		            self.filterBuilder = filterBuilder
		        }

		        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }
		        let filterBuilder: Instantiator<Filter>?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                aBuilder: A.SafeDIMockConfiguration
		            ) {
		                self.aBuilder = aBuilder
		            }

		            let aBuilder: A.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let filterBuilder: Instantiator<Filter>? = safeDIOverrides.filterBuilder
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_aBuilder(filterBuilder: Instantiator<Filter>?, __safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
		            _ = Service.__safeDI_Service_mock_7BB6CDEEAD5D6D34.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let service = Service.__safeDI_mock(filterBuilder: filterBuilder, safeDIOverrides: __safeDI_entered.configuration.service)
		            let midBuilder = Instantiator<Mid> { __safeDI_midBuilder(filterBuilder: $0, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.midBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(service, midBuilder) } else { A(service: service, midBuilder: midBuilder) }
		        }
		        func __safeDI_midBuilder(filterBuilder: Instantiator<Filter>, __safeDI_entered: __safeDI_Entered<Mid.SafeDIMockConfiguration>) -> Mid {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(filterBuilder: filterBuilder, __safeDI_entered: __safeDI_entered.entering(0, A.SafeDIMockConfiguration()))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(filterBuilder, aBuilder) } else { Mid(filterBuilder: filterBuilder, aBuilder: aBuilder) }
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(filterBuilder: filterBuilder, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.aBuilder))
		        }
		        return Screen(aBuilder: aBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Mid {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            _ safeDIBuilder: ((Instantiator<Filter>, Instantiator<A>) -> Mid)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Filter>, Instantiator<A>) -> Mid)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                safeDIBuilder: ((Instantiator<Filter>, Instantiator<A>) -> Mid)?
		            ) {
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let safeDIBuilder: ((Instantiator<Filter>, Instantiator<A>) -> Mid)?
		        }
		    }
		}

		extension A {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            service: Service.SafeDIOverrides = .init(),
		            midBuilder: Mid.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Service, Instantiator<Mid>) -> A)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                service: service,
		                midBuilder: midBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var service: Service.SafeDIOverrides { __safeDI_storage.service }
		        var midBuilder: Mid.SafeDIMockConfiguration { __safeDI_storage.midBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Service, Instantiator<Mid>) -> A)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                service: Service.SafeDIOverrides,
		                midBuilder: Mid.SafeDIMockConfiguration,
		                safeDIBuilder: ((Service, Instantiator<Mid>) -> A)?
		            ) {
		                self.service = service
		                self.midBuilder = midBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let service: Service.SafeDIOverrides
		            let midBuilder: Mid.SafeDIMockConfiguration
		            let safeDIBuilder: ((Service, Instantiator<Mid>) -> A)?
		        }
		    }
		}

		final class __safeDI_Made<Configuration> {
		    init(_ make: @escaping () -> Configuration) {
		        self.make = make
		    }
		    lazy var configuration: Configuration = make()
		    let make: () -> Configuration
		}
		struct __safeDI_Configured<Configuration> {
		    let made: __safeDI_Made<Configuration>
		}
		final class __safeDI_Place {
		    let slot: Int?
		    let isNearestOfType: Bool
		    let configured: Any
		    let above: __safeDI_Place?
		    let jump: __safeDI_Place?
		    let nearestOfTypeAbove: __safeDI_Place?
		    let configuredType: ObjectIdentifier
		    let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		    let depth: Int
		    let entered0: UInt64
		    init(slot: Int?, isNearestOfType: Bool, configured: Any, above: __safeDI_Place?) {
		        self.slot = slot
		        self.isNearestOfType = isNearestOfType
		        self.configured = configured
		        self.above = above
		        let depthAbove = above?.depth ?? 0
		        let near = above?.jump
		        let nearDepth = near?.depth ?? 0
		        depth = depthAbove + 1
		        jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		        let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        nearestOfTypeAbove = nearestAbove
		        configuredType = ObjectIdentifier(type(of: configured))
		        if isNearestOfType, let nearestAbove {
		            var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		            nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		            nearestOfEachTypeAbove = nearestOfEachType
		        } else {
		            nearestOfEachTypeAbove = [:]
		        }
		        let word = slot.map { $0 >> 6 } ?? -1
		        let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		        entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		    }
		    func has(_ slot: Int) -> Bool {
		        let bit: UInt64 = 1 << UInt64(slot & 63)
		        switch slot >> 6 {
		        case 0: return entered0 & bit != 0
		        default: return false
		        }
		    }
		}
		struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil) {
		        self.init(made: __safeDI_Made(configuration), top: top)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?) {
		        self.made = made
		        self.top = top
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		        let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		        var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        if let candidate = place, candidate.configuredType != type {
		            place = candidate.nearestOfEachTypeAbove[type]
		        }
		        guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		        return found.made
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		        if var place = top, place.has(slot) {
		            while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                place = next
		            }
		            if let found = place.configured as? __safeDI_Configured<Handed> {
		                return .init(made: found.made, top: place)
		            }
		        }
		        if nearestOfType, let nearest = nearest(Handed.self) {
		            return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), above: top))
		        }
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), above: top))
		    }
		}
		#endif
		""" + "\n"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilWhereClosedOnFunctionIsDeclaredAndCalledAgain_whenPublicMockOmitsLabelDeclaredBetweenAndCycleClosesInsideItsTree() async throws {
		// `Service`'s `public` mock omits `filter`, and `A`'s builder function takes it, since `Mid` declares it before the cycle closes
		// on `A`. The cycle closes inside the tree of `Mid`'s `filter`, which is still being built there, so the cycle-closing scope
		// passes `nil`, as `Screen`'s mock does, which binds nothing for `filter`: no call holds a value the mock omits. The mock twin
		// of `generate_callsTierPassingNothing_whenCycleClosingScopeIsBuiltInsideTreeOfDeclarationBetween`. `AppFilter`, in another
		// package, conforms to `Hub.Space.FilterProtocol`, which SafeDI proves narrower than `public` (`hubSpaceFilterModules`).
		// The values agree with a build in `Core`'s package, whose mock builds `Service`'s tree and takes `filter` as an override.
		let appFiles = [
			Self.screen(generateMock: "true"),
			Self.aCallingPublicMock,
			Self.midInstantiatingFilter,
			Self.appFilter,
		]
		let modules = Self.hubSpaceFilterModules(appFiles: appFiles)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Hubs)
		import Hubs
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            aBuilder: A.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                aBuilder: aBuilder
		            )
		        }

		        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                aBuilder: A.SafeDIMockConfiguration
		            ) {
		                self.aBuilder = aBuilder
		            }

		            let aBuilder: A.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_aBuilder(__safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
		            _ = Service.__safeDI_Service_mock_4D061AF06C28784E.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let service = Service.__safeDI_mock(safeDIOverrides: __safeDI_entered.configuration.service)
		            let midBuilder = Instantiator<Mid> { __safeDI_midBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.midBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(service, midBuilder) } else { A(service: service, midBuilder: midBuilder) }
		        }
		        func __safeDI_midBuilder(__safeDI_entered: __safeDI_Entered<Mid.SafeDIMockConfiguration>) -> Mid {
		            let filter: any Hub.Space.FilterProtocol = __safeDI_filter(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.filter))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(filter) } else { Mid(filter: filter) }
		        }
		        func __safeDI_filter(__safeDI_entered: __safeDI_Entered<AppFilter.SafeDIMockConfiguration>) -> any Hub.Space.FilterProtocol {
		            let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, A.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder) } else { AppFilter(aBuilder: aBuilder) }
		        }
		        let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.aBuilder)) }
		        return Screen(aBuilder: aBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension AppFilter {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            _ safeDIBuilder: ((Instantiator<A>) -> AppFilter)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<A>) -> AppFilter)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                safeDIBuilder: ((Instantiator<A>) -> AppFilter)?
		            ) {
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let safeDIBuilder: ((Instantiator<A>) -> AppFilter)?
		        }
		    }
		}

		extension Mid {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            filter: AppFilter.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((any Hub.Space.FilterProtocol) -> Mid)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                filter: filter,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var filter: AppFilter.SafeDIMockConfiguration { __safeDI_storage.filter }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((any Hub.Space.FilterProtocol) -> Mid)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                filter: AppFilter.SafeDIMockConfiguration,
		                safeDIBuilder: ((any Hub.Space.FilterProtocol) -> Mid)?
		            ) {
		                self.filter = filter
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let filter: AppFilter.SafeDIMockConfiguration
		            let safeDIBuilder: ((any Hub.Space.FilterProtocol) -> Mid)?
		        }
		    }
		}

		extension A {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            service: Service.SafeDIOverrides = .init(),
		            midBuilder: Mid.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Service, Instantiator<Mid>) -> A)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                service: service,
		                midBuilder: midBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var service: Service.SafeDIOverrides { __safeDI_storage.service }
		        var midBuilder: Mid.SafeDIMockConfiguration { __safeDI_storage.midBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Service, Instantiator<Mid>) -> A)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                service: Service.SafeDIOverrides,
		                midBuilder: Mid.SafeDIMockConfiguration,
		                safeDIBuilder: ((Service, Instantiator<Mid>) -> A)?
		            ) {
		                self.service = service
		                self.midBuilder = midBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let service: Service.SafeDIOverrides
		            let midBuilder: Mid.SafeDIMockConfiguration
		            let safeDIBuilder: ((Service, Instantiator<Mid>) -> A)?
		        }
		    }
		}

		final class __safeDI_Made<Configuration> {
		    init(_ make: @escaping () -> Configuration) {
		        self.make = make
		    }
		    lazy var configuration: Configuration = make()
		    let make: () -> Configuration
		}
		struct __safeDI_Configured<Configuration> {
		    let made: __safeDI_Made<Configuration>
		}
		final class __safeDI_Place {
		    let slot: Int?
		    let isNearestOfType: Bool
		    let configured: Any
		    let above: __safeDI_Place?
		    let jump: __safeDI_Place?
		    let nearestOfTypeAbove: __safeDI_Place?
		    let configuredType: ObjectIdentifier
		    let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		    let depth: Int
		    let entered0: UInt64
		    init(slot: Int?, isNearestOfType: Bool, configured: Any, above: __safeDI_Place?) {
		        self.slot = slot
		        self.isNearestOfType = isNearestOfType
		        self.configured = configured
		        self.above = above
		        let depthAbove = above?.depth ?? 0
		        let near = above?.jump
		        let nearDepth = near?.depth ?? 0
		        depth = depthAbove + 1
		        jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		        let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        nearestOfTypeAbove = nearestAbove
		        configuredType = ObjectIdentifier(type(of: configured))
		        if isNearestOfType, let nearestAbove {
		            var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		            nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		            nearestOfEachTypeAbove = nearestOfEachType
		        } else {
		            nearestOfEachTypeAbove = [:]
		        }
		        let word = slot.map { $0 >> 6 } ?? -1
		        let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		        entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		    }
		    func has(_ slot: Int) -> Bool {
		        let bit: UInt64 = 1 << UInt64(slot & 63)
		        switch slot >> 6 {
		        case 0: return entered0 & bit != 0
		        default: return false
		        }
		    }
		}
		struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil) {
		        self.init(made: __safeDI_Made(configuration), top: top)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?) {
		        self.made = made
		        self.top = top
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		        let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		        var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        if let candidate = place, candidate.configuredType != type {
		            place = candidate.nearestOfEachTypeAbove[type]
		        }
		        guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		        return found.made
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		        if var place = top, place.has(slot) {
		            while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                place = next
		            }
		            if let found = place.configured as? __safeDI_Configured<Handed> {
		                return .init(made: found.made, top: place)
		            }
		        }
		        if nearestOfType, let nearest = nearest(Handed.self) {
		            return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), above: top))
		        }
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), above: top))
		    }
		}
		#endif
		""" + "\n"])
		guard compileVerificationIsEnabled else { return }
		let samePackageModules = Self.hubSpaceFilterModules(appPackage: "pkg", appFiles: appFiles)
		let samePackageOutput = try await executeSafeDIToolMultiModuleTest(modules: samePackageModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: Self.differentialValuePath(of: output, modules: modules),
			knownRight: Self.differentialValuePath(of: samePackageOutput, modules: samePackageModules),
			probes: [DifferentialValueProbe("Screen.mock()")],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_passesNilWhereClosedOnFunctionIsDeclared_whenEveryCallOfPublicMockOmitsLabel() async throws {
		// `Screen`'s `public` mock takes, as its own parameter, a label its calls of other modules' `public` mocks take. Its one call
		// omits `filter`, so it takes none, binds nothing for `filter`, and passes `A`'s builder function `nil`. `AppFilter`, in
		// another package, conforms to `Hub.Space.FilterProtocol`, which SafeDI proves narrower than `public`
		// (`hubSpaceFilterModules`). The values agree with a build in `Core`'s package, whose mock builds `Service`'s tree and
		// takes `filter` as a parameter of its `internal` tier.
		let appFiles = [
			Self.screen(generateMock: ".public"),
			Self.aCallingPublicMock,
			Self.midInstantiatingFilter,
			Self.appFilter,
		]
		let modules = Self.hubSpaceFilterModules(appFiles: appFiles)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Hubs)
		import Hubs
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            aBuilder: __safeDI_App_A_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                aBuilder: aBuilder
		            )
		        }

		        public var aBuilder: __safeDI_App_A_MockConfiguration { __safeDI_storage.aBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                aBuilder: __safeDI_App_A_MockConfiguration
		            ) {
		                self.aBuilder = aBuilder
		            }

		            let aBuilder: __safeDI_App_A_MockConfiguration
		        }
		    }

		    public static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        Screen.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        final class __safeDI_Made<Configuration> {
		            init(_ make: @escaping () -> Configuration) {
		                self.make = make
		            }
		            lazy var configuration: Configuration = make()
		            let make: () -> Configuration
		        }
		        struct __safeDI_Configured<Configuration> {
		            let made: __safeDI_Made<Configuration>
		        }
		        final class __safeDI_Place {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: Any
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: Any, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        struct __safeDI_Entered<Configuration> {
		            init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil) {
		                self.init(made: __safeDI_Made(configuration), top: top)
		            }
		            init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?) {
		                self.made = made
		                self.top = top
		            }
		            let made: __safeDI_Made<Configuration>
		            var configuration: Configuration { made.configuration }
		            let top: __safeDI_Place?
		            func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.made
		            }
		            func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(made: found.made, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), above: top))
		                }
		                let made = __safeDI_Made(handed)
		                return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_aBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_A_MockConfiguration>) -> A {
		            _ = Service.__safeDI_Service_mock_4D061AF06C28784E.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let service = Service.__safeDI_mock(safeDIOverrides: __safeDI_entered.configuration.service)
		            let midBuilder = Instantiator<Mid> { __safeDI_midBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.midBuilder)) }
		            return A.__safeDI_init(service: service, midBuilder: midBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_midBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_Mid_MockConfiguration>) -> Mid {
		            let filter: any Hub.Space.FilterProtocol = __safeDI_filter(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.filter))
		            return Mid.__safeDI_init(filter: filter, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_filter(__safeDI_entered: __safeDI_Entered<__safeDI_App_AppFilter_MockConfiguration>) -> any Hub.Space.FilterProtocol {
		            let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_App_A_MockConfiguration())) }
		            return AppFilter.__safeDI_init(aBuilder: aBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.aBuilder)) }
		        return Screen(aBuilder: aBuilder)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_mock_51799E6AA5E7B634 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `AppFilter` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_AppFilter_MockConfiguration {
		    public init(
		        _ safeDIBuilder: ((Instantiator<A>) -> AppFilter)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    /// Overrides how `AppFilter` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((Instantiator<A>) -> AppFilter)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            safeDIBuilder: ((Instantiator<A>) -> AppFilter)?
		        ) {
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let safeDIBuilder: ((Instantiator<A>) -> AppFilter)?
		    }
		}

		extension AppFilter {
		    static func __safeDI_init(aBuilder: Instantiator<A>, safeDIBuilder: ((Instantiator<A>) -> AppFilter)?) -> AppFilter {
		        if let safeDIBuilder { safeDIBuilder(aBuilder) } else { AppFilter(aBuilder: aBuilder) }
		    }
		}

		/// Configuration for how `Mid` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Mid_MockConfiguration {
		    public init(
		        filter: __safeDI_App_AppFilter_MockConfiguration = .init()
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            filter: filter,
		            safeDIBuilder: nil
		        )
		    }

		    init(
		        filter: __safeDI_App_AppFilter_MockConfiguration = .init(),
		        _ safeDIBuilder: ((any Hub.Space.FilterProtocol) -> Mid)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            filter: filter,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var filter: __safeDI_App_AppFilter_MockConfiguration { __safeDI_storage.filter }
		    /// Overrides how `Mid` is constructed. Parameters match the type’s initializer or custom mock method.
		    var safeDIBuilder: ((any Hub.Space.FilterProtocol) -> Mid)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            filter: __safeDI_App_AppFilter_MockConfiguration,
		            safeDIBuilder: ((any Hub.Space.FilterProtocol) -> Mid)?
		        ) {
		            self.filter = filter
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let filter: __safeDI_App_AppFilter_MockConfiguration
		        let safeDIBuilder: ((any Hub.Space.FilterProtocol) -> Mid)?
		    }
		}

		extension Mid {
		    static func __safeDI_init(filter: any Hub.Space.FilterProtocol, safeDIBuilder: ((any Hub.Space.FilterProtocol) -> Mid)?) -> Mid {
		        if let safeDIBuilder { safeDIBuilder(filter) } else { Mid(filter: filter) }
		    }
		}

		/// Configuration for how `A` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_A_MockConfiguration {
		    public init(
		        service: Service.SafeDIOverrides = .init(),
		        midBuilder: __safeDI_App_Mid_MockConfiguration = .init(),
		        _ safeDIBuilder: ((Service, Instantiator<Mid>) -> A)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            service: service,
		            midBuilder: midBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var service: Service.SafeDIOverrides { __safeDI_storage.service }
		    public var midBuilder: __safeDI_App_Mid_MockConfiguration { __safeDI_storage.midBuilder }
		    /// Overrides how `A` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((Service, Instantiator<Mid>) -> A)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            service: Service.SafeDIOverrides,
		            midBuilder: __safeDI_App_Mid_MockConfiguration,
		            safeDIBuilder: ((Service, Instantiator<Mid>) -> A)?
		        ) {
		            self.service = service
		            self.midBuilder = midBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let service: Service.SafeDIOverrides
		        let midBuilder: __safeDI_App_Mid_MockConfiguration
		        let safeDIBuilder: ((Service, Instantiator<Mid>) -> A)?
		    }
		}

		extension A {
		    static func __safeDI_init(service: Service, midBuilder: Instantiator<Mid>, safeDIBuilder: ((Service, Instantiator<Mid>) -> A)?) -> A {
		        if let safeDIBuilder { safeDIBuilder(service, midBuilder) } else { A(service: service, midBuilder: midBuilder) }
		    }
		}
		#endif
		""" + "\n"])
		guard compileVerificationIsEnabled else { return }
		let samePackageModules = Self.hubSpaceFilterModules(appPackage: "pkg", appFiles: appFiles)
		let samePackageOutput = try await executeSafeDIToolMultiModuleTest(modules: samePackageModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: Self.differentialValuePath(of: output, modules: modules),
			knownRight: Self.differentialValuePath(of: samePackageOutput, modules: samePackageModules),
			probes: [DifferentialValueProbe("Screen.mock()")],
			filesToDelete: &filesToDelete,
		)
	}

	@Test(arguments: ["true", ".public"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesEachCallsAnswer_whenConstantReadingLabelIsAlsoBuiltByCallerWhoseFunctionDoesNotTakeIt(generateMock: String) async throws {
		// The two tests above in `Core`'s package, with `Screen` also building `Service`'s tree outside the cycle. `TokenCache`
		// is a constant built in its caller's body, and the calls of `A`'s function answer its `filter` apart. `Screen`'s
		// function, which builds `otherService`, takes no `filter`; the calls of the functions `Service`'s trees share answer it
		// per call, which 2.4.5 generates with the same values (the value kit compares them).
		let appFiles = [
			Self.screen(generateMock: generateMock, declarations: ["@Instantiated let otherService: Service"]),
			Self.aCallingPublicMock,
			Self.midInstantiatingFilter,
			Self.appFilter,
		]
		let modules = Self.hubSpaceFilterModules(appPackage: "pkg", appFiles: appFiles)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let expected = generateMock == ".public" ? """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Hubs)
		import Hubs
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            otherService: __safeDI_App_Service_MockConfiguration = .init(),
		            aBuilder: __safeDI_App_A_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                otherService: otherService,
		                aBuilder: aBuilder
		            )
		        }

		        public var otherService: __safeDI_App_Service_MockConfiguration { __safeDI_storage.otherService }
		        public var aBuilder: __safeDI_App_A_MockConfiguration { __safeDI_storage.aBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                otherService: __safeDI_App_Service_MockConfiguration,
		                aBuilder: __safeDI_App_A_MockConfiguration
		            ) {
		                self.otherService = otherService
		                self.aBuilder = aBuilder
		            }

		            let otherService: __safeDI_App_Service_MockConfiguration
		            let aBuilder: __safeDI_App_A_MockConfiguration
		        }
		    }

		    public static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        Screen.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        Screen.__safeDI_mock(filter: nil, safeDIOverrides: safeDIOverrides)
		    }

		    static func mock(
		        filter: (any Hub.Space.FilterProtocol)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        Screen.__safeDI_mock(filter: filter, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    static func __safeDI_mock(
		        filter: (any Hub.Space.FilterProtocol)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        final class __safeDI_Made<Configuration> {
		            init(_ make: @escaping () -> Configuration) {
		                self.make = make
		            }
		            lazy var configuration: Configuration = make()
		            let make: () -> Configuration
		        }
		        struct __safeDI_Configured<Configuration> {
		            let made: __safeDI_Made<Configuration>
		        }
		        final class __safeDI_Place {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: Any
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: Any, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        struct __safeDI_Entered<Configuration> {
		            init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil) {
		                self.init(made: __safeDI_Made(configuration), top: top)
		            }
		            init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?) {
		                self.made = made
		                self.top = top
		            }
		            let made: __safeDI_Made<Configuration>
		            var configuration: Configuration { made.configuration }
		            let top: __safeDI_Place?
		            func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.made
		            }
		            func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(made: found.made, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), above: top))
		                }
		                let made = __safeDI_Made(handed)
		                return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_otherService(filter: (any Hub.Space.FilterProtocol)?, safeDIOverrides: __safeDI_App_Service_MockConfiguration) -> Service {
		            let tokenCache = if let safeDIBuilder = safeDIOverrides.tokenCache { safeDIBuilder(filter) } else { TokenCache(filter: filter) }
		            return Service.__safeDI_init(tokenCache: tokenCache, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let otherService: Service = __safeDI_otherService(filter: filter, safeDIOverrides: safeDIOverrides.otherService)
		        func __safeDI_aBuilder(filter: (any Hub.Space.FilterProtocol)?, __safeDI_entered: __safeDI_Entered<__safeDI_App_A_MockConfiguration>) -> A {
		            let service: Service = __safeDI_otherService(filter: filter, safeDIOverrides: __safeDI_entered.configuration.service)
		            let midBuilder = Instantiator<Mid> { __safeDI_midBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.midBuilder)) }
		            return A.__safeDI_init(service: service, midBuilder: midBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_midBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_Mid_MockConfiguration>) -> Mid {
		            let filter: any Hub.Space.FilterProtocol = __safeDI_filter(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.filter))
		            return Mid.__safeDI_init(filter: filter, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_filter(__safeDI_entered: __safeDI_Entered<__safeDI_App_AppFilter_MockConfiguration>) -> any Hub.Space.FilterProtocol {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(filter: nil, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_App_A_MockConfiguration()))
		            }
		            return AppFilter.__safeDI_init(aBuilder: aBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(filter: filter, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.aBuilder))
		        }
		        return Screen(otherService: otherService, aBuilder: aBuilder)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_mock_4D061AF06C28784E {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Service` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Service_MockConfiguration {
		    public init() {
		        __safeDI_storage = __safeDI_Storage(
		            tokenCache: nil,
		            safeDIBuilder: nil
		        )
		    }

		    package init(
		        _ safeDIBuilder: ((TokenCache) -> Service)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            tokenCache: nil,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    init(
		        tokenCache: (((any Hub.Space.FilterProtocol)?) -> TokenCache)? = nil,
		        _ safeDIBuilder: ((TokenCache) -> Service)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            tokenCache: tokenCache,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    var tokenCache: (((any Hub.Space.FilterProtocol)?) -> TokenCache)? { __safeDI_storage.tokenCache }
		    /// Overrides how `Service` is constructed. Parameters match the type’s initializer or custom mock method.
		    package var safeDIBuilder: ((TokenCache) -> Service)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            tokenCache: (((any Hub.Space.FilterProtocol)?) -> TokenCache)?,
		            safeDIBuilder: ((TokenCache) -> Service)?
		        ) {
		            self.tokenCache = tokenCache
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let tokenCache: (((any Hub.Space.FilterProtocol)?) -> TokenCache)?
		        let safeDIBuilder: ((TokenCache) -> Service)?
		    }
		}

		extension Service {
		    static func __safeDI_init(tokenCache: TokenCache, safeDIBuilder: ((TokenCache) -> Service)?) -> Service {
		        if let safeDIBuilder { safeDIBuilder(tokenCache) } else { Service(tokenCache: tokenCache) }
		    }
		}

		/// Configuration for how `AppFilter` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_AppFilter_MockConfiguration {
		    public init(
		        _ safeDIBuilder: ((Instantiator<A>) -> AppFilter)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    /// Overrides how `AppFilter` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((Instantiator<A>) -> AppFilter)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            safeDIBuilder: ((Instantiator<A>) -> AppFilter)?
		        ) {
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let safeDIBuilder: ((Instantiator<A>) -> AppFilter)?
		    }
		}

		extension AppFilter {
		    static func __safeDI_init(aBuilder: Instantiator<A>, safeDIBuilder: ((Instantiator<A>) -> AppFilter)?) -> AppFilter {
		        if let safeDIBuilder { safeDIBuilder(aBuilder) } else { AppFilter(aBuilder: aBuilder) }
		    }
		}

		/// Configuration for how `Mid` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Mid_MockConfiguration {
		    public init(
		        filter: __safeDI_App_AppFilter_MockConfiguration = .init()
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            filter: filter,
		            safeDIBuilder: nil
		        )
		    }

		    init(
		        filter: __safeDI_App_AppFilter_MockConfiguration = .init(),
		        _ safeDIBuilder: ((any Hub.Space.FilterProtocol) -> Mid)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            filter: filter,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var filter: __safeDI_App_AppFilter_MockConfiguration { __safeDI_storage.filter }
		    /// Overrides how `Mid` is constructed. Parameters match the type’s initializer or custom mock method.
		    var safeDIBuilder: ((any Hub.Space.FilterProtocol) -> Mid)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            filter: __safeDI_App_AppFilter_MockConfiguration,
		            safeDIBuilder: ((any Hub.Space.FilterProtocol) -> Mid)?
		        ) {
		            self.filter = filter
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let filter: __safeDI_App_AppFilter_MockConfiguration
		        let safeDIBuilder: ((any Hub.Space.FilterProtocol) -> Mid)?
		    }
		}

		extension Mid {
		    static func __safeDI_init(filter: any Hub.Space.FilterProtocol, safeDIBuilder: ((any Hub.Space.FilterProtocol) -> Mid)?) -> Mid {
		        if let safeDIBuilder { safeDIBuilder(filter) } else { Mid(filter: filter) }
		    }
		}

		/// Configuration for how `A` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_A_MockConfiguration {
		    public init(
		        service: __safeDI_App_Service_MockConfiguration = .init(),
		        midBuilder: __safeDI_App_Mid_MockConfiguration = .init(),
		        _ safeDIBuilder: ((Service, Instantiator<Mid>) -> A)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            service: service,
		            midBuilder: midBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var service: __safeDI_App_Service_MockConfiguration { __safeDI_storage.service }
		    public var midBuilder: __safeDI_App_Mid_MockConfiguration { __safeDI_storage.midBuilder }
		    /// Overrides how `A` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((Service, Instantiator<Mid>) -> A)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            service: __safeDI_App_Service_MockConfiguration,
		            midBuilder: __safeDI_App_Mid_MockConfiguration,
		            safeDIBuilder: ((Service, Instantiator<Mid>) -> A)?
		        ) {
		            self.service = service
		            self.midBuilder = midBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let service: __safeDI_App_Service_MockConfiguration
		        let midBuilder: __safeDI_App_Mid_MockConfiguration
		        let safeDIBuilder: ((Service, Instantiator<Mid>) -> A)?
		    }
		}

		extension A {
		    static func __safeDI_init(service: Service, midBuilder: Instantiator<Mid>, safeDIBuilder: ((Service, Instantiator<Mid>) -> A)?) -> A {
		        if let safeDIBuilder { safeDIBuilder(service, midBuilder) } else { A(service: service, midBuilder: midBuilder) }
		    }
		}
		#endif
		""" : """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Hubs)
		import Hubs
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            otherService: Service.SafeDIMockConfiguration = .init(),
		            aBuilder: A.SafeDIMockConfiguration = .init(),
		            filter: (any Hub.Space.FilterProtocol)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                otherService: otherService,
		                aBuilder: aBuilder
		            )
		            self.filter = filter
		        }

		        var otherService: Service.SafeDIMockConfiguration { __safeDI_storage.otherService }
		        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }
		        let filter: (any Hub.Space.FilterProtocol)?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                otherService: Service.SafeDIMockConfiguration,
		                aBuilder: A.SafeDIMockConfiguration
		            ) {
		                self.otherService = otherService
		                self.aBuilder = aBuilder
		            }

		            let otherService: Service.SafeDIMockConfiguration
		            let aBuilder: A.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let filter: (any Hub.Space.FilterProtocol)? = safeDIOverrides.filter
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_otherService(filter: (any Hub.Space.FilterProtocol)?, safeDIOverrides: Service.SafeDIMockConfiguration) -> Service {
		            let tokenCache = if let safeDIBuilder = safeDIOverrides.tokenCache { safeDIBuilder(filter) } else { TokenCache(filter: filter) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(tokenCache) } else { Service(tokenCache: tokenCache) }
		        }
		        let otherService: Service = __safeDI_otherService(filter: filter, safeDIOverrides: safeDIOverrides.otherService)
		        func __safeDI_aBuilder(filter: (any Hub.Space.FilterProtocol)?, __safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
		            let service: Service = __safeDI_otherService(filter: filter, safeDIOverrides: __safeDI_entered.configuration.service)
		            let midBuilder = Instantiator<Mid> { __safeDI_midBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.midBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(service, midBuilder) } else { A(service: service, midBuilder: midBuilder) }
		        }
		        func __safeDI_midBuilder(__safeDI_entered: __safeDI_Entered<Mid.SafeDIMockConfiguration>) -> Mid {
		            let filter: any Hub.Space.FilterProtocol = __safeDI_filter(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.filter))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(filter) } else { Mid(filter: filter) }
		        }
		        func __safeDI_filter(__safeDI_entered: __safeDI_Entered<AppFilter.SafeDIMockConfiguration>) -> any Hub.Space.FilterProtocol {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(filter: nil, __safeDI_entered: __safeDI_entered.entering(0, A.SafeDIMockConfiguration()))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder) } else { AppFilter(aBuilder: aBuilder) }
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(filter: filter, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.aBuilder))
		        }
		        return Screen(otherService: otherService, aBuilder: aBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Service {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            tokenCache: (((any Hub.Space.FilterProtocol)?) -> TokenCache)? = nil,
		            _ safeDIBuilder: ((TokenCache) -> Service)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                tokenCache: tokenCache,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var tokenCache: (((any Hub.Space.FilterProtocol)?) -> TokenCache)? { __safeDI_storage.tokenCache }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((TokenCache) -> Service)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                tokenCache: (((any Hub.Space.FilterProtocol)?) -> TokenCache)?,
		                safeDIBuilder: ((TokenCache) -> Service)?
		            ) {
		                self.tokenCache = tokenCache
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let tokenCache: (((any Hub.Space.FilterProtocol)?) -> TokenCache)?
		            let safeDIBuilder: ((TokenCache) -> Service)?
		        }
		    }
		}

		extension AppFilter {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            _ safeDIBuilder: ((Instantiator<A>) -> AppFilter)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<A>) -> AppFilter)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                safeDIBuilder: ((Instantiator<A>) -> AppFilter)?
		            ) {
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let safeDIBuilder: ((Instantiator<A>) -> AppFilter)?
		        }
		    }
		}

		extension Mid {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            filter: AppFilter.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((any Hub.Space.FilterProtocol) -> Mid)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                filter: filter,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var filter: AppFilter.SafeDIMockConfiguration { __safeDI_storage.filter }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((any Hub.Space.FilterProtocol) -> Mid)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                filter: AppFilter.SafeDIMockConfiguration,
		                safeDIBuilder: ((any Hub.Space.FilterProtocol) -> Mid)?
		            ) {
		                self.filter = filter
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let filter: AppFilter.SafeDIMockConfiguration
		            let safeDIBuilder: ((any Hub.Space.FilterProtocol) -> Mid)?
		        }
		    }
		}

		extension A {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            service: Service.SafeDIMockConfiguration = .init(),
		            midBuilder: Mid.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Service, Instantiator<Mid>) -> A)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                service: service,
		                midBuilder: midBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var service: Service.SafeDIMockConfiguration { __safeDI_storage.service }
		        var midBuilder: Mid.SafeDIMockConfiguration { __safeDI_storage.midBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Service, Instantiator<Mid>) -> A)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                service: Service.SafeDIMockConfiguration,
		                midBuilder: Mid.SafeDIMockConfiguration,
		                safeDIBuilder: ((Service, Instantiator<Mid>) -> A)?
		            ) {
		                self.service = service
		                self.midBuilder = midBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let service: Service.SafeDIMockConfiguration
		            let midBuilder: Mid.SafeDIMockConfiguration
		            let safeDIBuilder: ((Service, Instantiator<Mid>) -> A)?
		        }
		    }
		}

		final class __safeDI_Made<Configuration> {
		    init(_ make: @escaping () -> Configuration) {
		        self.make = make
		    }
		    lazy var configuration: Configuration = make()
		    let make: () -> Configuration
		}
		struct __safeDI_Configured<Configuration> {
		    let made: __safeDI_Made<Configuration>
		}
		final class __safeDI_Place {
		    let slot: Int?
		    let isNearestOfType: Bool
		    let configured: Any
		    let above: __safeDI_Place?
		    let jump: __safeDI_Place?
		    let nearestOfTypeAbove: __safeDI_Place?
		    let configuredType: ObjectIdentifier
		    let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		    let depth: Int
		    let entered0: UInt64
		    init(slot: Int?, isNearestOfType: Bool, configured: Any, above: __safeDI_Place?) {
		        self.slot = slot
		        self.isNearestOfType = isNearestOfType
		        self.configured = configured
		        self.above = above
		        let depthAbove = above?.depth ?? 0
		        let near = above?.jump
		        let nearDepth = near?.depth ?? 0
		        depth = depthAbove + 1
		        jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		        let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        nearestOfTypeAbove = nearestAbove
		        configuredType = ObjectIdentifier(type(of: configured))
		        if isNearestOfType, let nearestAbove {
		            var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		            nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		            nearestOfEachTypeAbove = nearestOfEachType
		        } else {
		            nearestOfEachTypeAbove = [:]
		        }
		        let word = slot.map { $0 >> 6 } ?? -1
		        let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		        entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		    }
		    func has(_ slot: Int) -> Bool {
		        let bit: UInt64 = 1 << UInt64(slot & 63)
		        switch slot >> 6 {
		        case 0: return entered0 & bit != 0
		        default: return false
		        }
		    }
		}
		struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil) {
		        self.init(made: __safeDI_Made(configuration), top: top)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?) {
		        self.made = made
		        self.top = top
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		        let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		        var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        if let candidate = place, candidate.configuredType != type {
		            place = candidate.nearestOfEachTypeAbove[type]
		        }
		        guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		        return found.made
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		        if var place = top, place.has(slot) {
		            while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                place = next
		            }
		            if let found = place.configured as? __safeDI_Configured<Handed> {
		                return .init(made: found.made, top: place)
		            }
		        }
		        if nearestOfType, let nearest = nearest(Handed.self) {
		            return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), above: top))
		        }
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), above: top))
		    }
		}
		#endif
		"""
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + expected + "\n"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesOverrideWhereClosedOnFunctionIsDeclared_whenHandWrittenMockBuildsClosedOnType() async throws {
		// `A`'s hand-written mock builds `A` in the closed-on function, which calls `Service`'s `public` mock: as when `init` builds
		// it, `Screen`'s mock passes the function its override for `filter`.
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.publicMockLazyCycleModules(core: Self.coreWhosePublicMockTakesFilter, appFiles: [
			Self.screen(generateMock: "true"),
			"""
			@Instantiable
			public struct A: Instantiable {
			    public init(service: Service, midBuilder: Instantiator<Mid>) {
			        self.service = service
			        self.midBuilder = midBuilder
			    }

			    public static func mock(service: Service, midBuilder: Instantiator<Mid>) -> A {
			        A(service: service, midBuilder: midBuilder)
			    }

			    @Instantiated let service: Service
			    @Instantiated let midBuilder: Instantiator<Mid>
			}
			""",
			Self.midForwardingFilter,
		]), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            aBuilder: A.SafeDIMockConfiguration = .init(),
		            filter: Filter? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                aBuilder: aBuilder
		            )
		            self.filter = filter
		        }

		        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }
		        let filter: Filter?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                aBuilder: A.SafeDIMockConfiguration
		            ) {
		                self.aBuilder = aBuilder
		            }

		            let aBuilder: A.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let filter: Filter? = safeDIOverrides.filter
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_aBuilder(filter: Filter?, __safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
		            _ = Service.__safeDI_Service_mock_7257C1618F8CE2B3.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let service = Service.__safeDI_mock(filter: filter, safeDIOverrides: __safeDI_entered.configuration.service)
		            let midBuilder = Instantiator<Mid> { __safeDI_midBuilder(filter: $0, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.midBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(service, midBuilder) } else { A.mock(service: service, midBuilder: midBuilder) }
		        }
		        func __safeDI_midBuilder(filter: Filter, __safeDI_entered: __safeDI_Entered<Mid.SafeDIMockConfiguration>) -> Mid {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(filter: filter, __safeDI_entered: __safeDI_entered.entering(0, A.SafeDIMockConfiguration()))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(filter, aBuilder) } else { Mid(filter: filter, aBuilder: aBuilder) }
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(filter: filter, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.aBuilder))
		        }
		        return Screen(aBuilder: aBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Mid {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            _ safeDIBuilder: ((Filter, Instantiator<A>) -> Mid)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Filter, Instantiator<A>) -> Mid)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                safeDIBuilder: ((Filter, Instantiator<A>) -> Mid)?
		            ) {
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let safeDIBuilder: ((Filter, Instantiator<A>) -> Mid)?
		        }
		    }
		}

		extension A {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            service: Service.SafeDIOverrides = .init(),
		            midBuilder: Mid.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Service, Instantiator<Mid>) -> A)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                service: service,
		                midBuilder: midBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var service: Service.SafeDIOverrides { __safeDI_storage.service }
		        var midBuilder: Mid.SafeDIMockConfiguration { __safeDI_storage.midBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Service, Instantiator<Mid>) -> A)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                service: Service.SafeDIOverrides,
		                midBuilder: Mid.SafeDIMockConfiguration,
		                safeDIBuilder: ((Service, Instantiator<Mid>) -> A)?
		            ) {
		                self.service = service
		                self.midBuilder = midBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let service: Service.SafeDIOverrides
		            let midBuilder: Mid.SafeDIMockConfiguration
		            let safeDIBuilder: ((Service, Instantiator<Mid>) -> A)?
		        }
		    }
		}

		final class __safeDI_Made<Configuration> {
		    init(_ make: @escaping () -> Configuration) {
		        self.make = make
		    }
		    lazy var configuration: Configuration = make()
		    let make: () -> Configuration
		}
		struct __safeDI_Configured<Configuration> {
		    let made: __safeDI_Made<Configuration>
		}
		final class __safeDI_Place {
		    let slot: Int?
		    let isNearestOfType: Bool
		    let configured: Any
		    let above: __safeDI_Place?
		    let jump: __safeDI_Place?
		    let nearestOfTypeAbove: __safeDI_Place?
		    let configuredType: ObjectIdentifier
		    let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		    let depth: Int
		    let entered0: UInt64
		    init(slot: Int?, isNearestOfType: Bool, configured: Any, above: __safeDI_Place?) {
		        self.slot = slot
		        self.isNearestOfType = isNearestOfType
		        self.configured = configured
		        self.above = above
		        let depthAbove = above?.depth ?? 0
		        let near = above?.jump
		        let nearDepth = near?.depth ?? 0
		        depth = depthAbove + 1
		        jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		        let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        nearestOfTypeAbove = nearestAbove
		        configuredType = ObjectIdentifier(type(of: configured))
		        if isNearestOfType, let nearestAbove {
		            var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		            nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		            nearestOfEachTypeAbove = nearestOfEachType
		        } else {
		            nearestOfEachTypeAbove = [:]
		        }
		        let word = slot.map { $0 >> 6 } ?? -1
		        let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		        entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		    }
		    func has(_ slot: Int) -> Bool {
		        let bit: UInt64 = 1 << UInt64(slot & 63)
		        switch slot >> 6 {
		        case 0: return entered0 & bit != 0
		        default: return false
		        }
		    }
		}
		struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil) {
		        self.init(made: __safeDI_Made(configuration), top: top)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?) {
		        self.made = made
		        self.top = top
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		        let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		        var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        if let candidate = place, candidate.configuredType != type {
		            place = candidate.nearestOfEachTypeAbove[type]
		        }
		        guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		        return found.made
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		        if var place = top, place.has(slot) {
		            while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                place = next
		            }
		            if let found = place.configured as? __safeDI_Configured<Handed> {
		                return .init(made: found.made, top: place)
		            }
		        }
		        if nearestOfType, let nearest = nearest(Handed.self) {
		            return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), above: top))
		        }
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), above: top))
		    }
		}
		#endif
		""" + "\n"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesForwardedParameterWhereClosedOnFunctionIsDeclared_whenMockedTypeForwardsLabelOnlyCallOfPublicMockReceives() async throws {
		// `Screen` forwards `filter`, so its mock takes `filter` and passes it to `A`'s builder function.
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.publicMockLazyCycleModules(core: Self.coreWhosePublicMockTakesFilter, appFiles: [
			Self.screen(generateMock: "true", declarations: ["@Forwarded let filter: Filter"]),
			Self.aCallingPublicMock,
			Self.midForwardingFilter,
		]), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            aBuilder: A.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                aBuilder: aBuilder
		            )
		        }

		        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                aBuilder: A.SafeDIMockConfiguration
		            ) {
		                self.aBuilder = aBuilder
		            }

		            let aBuilder: A.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        filter: Filter,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_aBuilder(filter: Filter?, __safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
		            _ = Service.__safeDI_Service_mock_7257C1618F8CE2B3.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let service = Service.__safeDI_mock(filter: filter, safeDIOverrides: __safeDI_entered.configuration.service)
		            let midBuilder = Instantiator<Mid> { __safeDI_midBuilder(filter: $0, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.midBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(service, midBuilder) } else { A(service: service, midBuilder: midBuilder) }
		        }
		        func __safeDI_midBuilder(filter: Filter, __safeDI_entered: __safeDI_Entered<Mid.SafeDIMockConfiguration>) -> Mid {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(filter: filter, __safeDI_entered: __safeDI_entered.entering(0, A.SafeDIMockConfiguration()))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(filter, aBuilder) } else { Mid(filter: filter, aBuilder: aBuilder) }
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(filter: filter, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.aBuilder))
		        }
		        return Screen(filter: filter, aBuilder: aBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Mid {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            _ safeDIBuilder: ((Filter, Instantiator<A>) -> Mid)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Filter, Instantiator<A>) -> Mid)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                safeDIBuilder: ((Filter, Instantiator<A>) -> Mid)?
		            ) {
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let safeDIBuilder: ((Filter, Instantiator<A>) -> Mid)?
		        }
		    }
		}

		extension A {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            service: Service.SafeDIOverrides = .init(),
		            midBuilder: Mid.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Service, Instantiator<Mid>) -> A)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                service: service,
		                midBuilder: midBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var service: Service.SafeDIOverrides { __safeDI_storage.service }
		        var midBuilder: Mid.SafeDIMockConfiguration { __safeDI_storage.midBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Service, Instantiator<Mid>) -> A)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                service: Service.SafeDIOverrides,
		                midBuilder: Mid.SafeDIMockConfiguration,
		                safeDIBuilder: ((Service, Instantiator<Mid>) -> A)?
		            ) {
		                self.service = service
		                self.midBuilder = midBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let service: Service.SafeDIOverrides
		            let midBuilder: Mid.SafeDIMockConfiguration
		            let safeDIBuilder: ((Service, Instantiator<Mid>) -> A)?
		        }
		    }
		}

		final class __safeDI_Made<Configuration> {
		    init(_ make: @escaping () -> Configuration) {
		        self.make = make
		    }
		    lazy var configuration: Configuration = make()
		    let make: () -> Configuration
		}
		struct __safeDI_Configured<Configuration> {
		    let made: __safeDI_Made<Configuration>
		}
		final class __safeDI_Place {
		    let slot: Int?
		    let isNearestOfType: Bool
		    let configured: Any
		    let above: __safeDI_Place?
		    let jump: __safeDI_Place?
		    let nearestOfTypeAbove: __safeDI_Place?
		    let configuredType: ObjectIdentifier
		    let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		    let depth: Int
		    let entered0: UInt64
		    init(slot: Int?, isNearestOfType: Bool, configured: Any, above: __safeDI_Place?) {
		        self.slot = slot
		        self.isNearestOfType = isNearestOfType
		        self.configured = configured
		        self.above = above
		        let depthAbove = above?.depth ?? 0
		        let near = above?.jump
		        let nearDepth = near?.depth ?? 0
		        depth = depthAbove + 1
		        jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		        let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        nearestOfTypeAbove = nearestAbove
		        configuredType = ObjectIdentifier(type(of: configured))
		        if isNearestOfType, let nearestAbove {
		            var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		            nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		            nearestOfEachTypeAbove = nearestOfEachType
		        } else {
		            nearestOfEachTypeAbove = [:]
		        }
		        let word = slot.map { $0 >> 6 } ?? -1
		        let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		        entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		    }
		    func has(_ slot: Int) -> Bool {
		        let bit: UInt64 = 1 << UInt64(slot & 63)
		        switch slot >> 6 {
		        case 0: return entered0 & bit != 0
		        default: return false
		        }
		    }
		}
		struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil) {
		        self.init(made: __safeDI_Made(configuration), top: top)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?) {
		        self.made = made
		        self.top = top
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		        let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		        var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        if let candidate = place, candidate.configuredType != type {
		            place = candidate.nearestOfEachTypeAbove[type]
		        }
		        guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		        return found.made
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		        if var place = top, place.has(slot) {
		            while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                place = next
		            }
		            if let found = place.configured as? __safeDI_Configured<Handed> {
		                return .init(made: found.made, top: place)
		            }
		        }
		        if nearestOfType, let nearest = nearest(Handed.self) {
		            return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), above: top))
		        }
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), above: top))
		    }
		}
		#endif
		""" + "\n"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesOverrideWhereClosedOnFunctionIsDeclared_whenTypeBesideCallOfPublicMockReceivesLabelOnlyIfAvailable() async throws {
		// `A` receives `filter` only if available beside its call of `Service`'s `public` mock, so `Screen`'s mock binds `filter` as an
		// override and passes it to `A`'s builder function.
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.publicMockLazyCycleModules(core: Self.coreWhosePublicMockTakesFilter, appFiles: [
			Self.screen(generateMock: "true"),
			seamFixtureType(named: "A", declarations: ["@Received(onlyIfAvailable: true) let filter: Filter?", "@Instantiated let service: Service", "@Instantiated let midBuilder: Instantiator<Mid>"]),
			Self.midForwardingFilter,
		]), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            aBuilder: A.SafeDIMockConfiguration = .init(),
		            filter: Filter? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                aBuilder: aBuilder
		            )
		            self.filter = filter
		        }

		        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }
		        let filter: Filter?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                aBuilder: A.SafeDIMockConfiguration
		            ) {
		                self.aBuilder = aBuilder
		            }

		            let aBuilder: A.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let filter: Filter? = safeDIOverrides.filter
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_aBuilder(filter: Filter?, __safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
		            _ = Service.__safeDI_Service_mock_7257C1618F8CE2B3.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let service = Service.__safeDI_mock(filter: filter, safeDIOverrides: __safeDI_entered.configuration.service)
		            let midBuilder = Instantiator<Mid> { __safeDI_midBuilder(filter: $0, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.midBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(filter, service, midBuilder) } else { A(filter: filter, service: service, midBuilder: midBuilder) }
		        }
		        func __safeDI_midBuilder(filter: Filter, __safeDI_entered: __safeDI_Entered<Mid.SafeDIMockConfiguration>) -> Mid {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(filter: filter, __safeDI_entered: __safeDI_entered.entering(0, A.SafeDIMockConfiguration()))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(filter, aBuilder) } else { Mid(filter: filter, aBuilder: aBuilder) }
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(filter: filter, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.aBuilder))
		        }
		        return Screen(aBuilder: aBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Mid {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            _ safeDIBuilder: ((Filter, Instantiator<A>) -> Mid)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Filter, Instantiator<A>) -> Mid)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                safeDIBuilder: ((Filter, Instantiator<A>) -> Mid)?
		            ) {
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let safeDIBuilder: ((Filter, Instantiator<A>) -> Mid)?
		        }
		    }
		}

		extension A {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            service: Service.SafeDIOverrides = .init(),
		            midBuilder: Mid.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Filter?, Service, Instantiator<Mid>) -> A)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                service: service,
		                midBuilder: midBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var service: Service.SafeDIOverrides { __safeDI_storage.service }
		        var midBuilder: Mid.SafeDIMockConfiguration { __safeDI_storage.midBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Filter?, Service, Instantiator<Mid>) -> A)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                service: Service.SafeDIOverrides,
		                midBuilder: Mid.SafeDIMockConfiguration,
		                safeDIBuilder: ((Filter?, Service, Instantiator<Mid>) -> A)?
		            ) {
		                self.service = service
		                self.midBuilder = midBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let service: Service.SafeDIOverrides
		            let midBuilder: Mid.SafeDIMockConfiguration
		            let safeDIBuilder: ((Filter?, Service, Instantiator<Mid>) -> A)?
		        }
		    }
		}

		final class __safeDI_Made<Configuration> {
		    init(_ make: @escaping () -> Configuration) {
		        self.make = make
		    }
		    lazy var configuration: Configuration = make()
		    let make: () -> Configuration
		}
		struct __safeDI_Configured<Configuration> {
		    let made: __safeDI_Made<Configuration>
		}
		final class __safeDI_Place {
		    let slot: Int?
		    let isNearestOfType: Bool
		    let configured: Any
		    let above: __safeDI_Place?
		    let jump: __safeDI_Place?
		    let nearestOfTypeAbove: __safeDI_Place?
		    let configuredType: ObjectIdentifier
		    let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		    let depth: Int
		    let entered0: UInt64
		    init(slot: Int?, isNearestOfType: Bool, configured: Any, above: __safeDI_Place?) {
		        self.slot = slot
		        self.isNearestOfType = isNearestOfType
		        self.configured = configured
		        self.above = above
		        let depthAbove = above?.depth ?? 0
		        let near = above?.jump
		        let nearDepth = near?.depth ?? 0
		        depth = depthAbove + 1
		        jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		        let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        nearestOfTypeAbove = nearestAbove
		        configuredType = ObjectIdentifier(type(of: configured))
		        if isNearestOfType, let nearestAbove {
		            var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		            nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		            nearestOfEachTypeAbove = nearestOfEachType
		        } else {
		            nearestOfEachTypeAbove = [:]
		        }
		        let word = slot.map { $0 >> 6 } ?? -1
		        let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		        entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		    }
		    func has(_ slot: Int) -> Bool {
		        let bit: UInt64 = 1 << UInt64(slot & 63)
		        switch slot >> 6 {
		        case 0: return entered0 & bit != 0
		        default: return false
		        }
		    }
		}
		struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil) {
		        self.init(made: __safeDI_Made(configuration), top: top)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?) {
		        self.made = made
		        self.top = top
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		        let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		        var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        if let candidate = place, candidate.configuredType != type {
		            place = candidate.nearestOfEachTypeAbove[type]
		        }
		        guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		        return found.made
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		        if var place = top, place.has(slot) {
		            while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                place = next
		            }
		            if let found = place.configured as? __safeDI_Configured<Handed> {
		                return .init(made: found.made, top: place)
		            }
		        }
		        if nearestOfType, let nearest = nearest(Handed.self) {
		            return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), above: top))
		        }
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), above: top))
		    }
		}
		#endif
		""" + "\n"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_passesItsParameterWhereClosedOnFunctionIsDeclared_whenCallOfPublicMockTakesLabel() async throws {
		// `Screen`'s `public` mock takes `filter`, which its call of `Service`'s `public` mock takes, as its own parameter, and passes it
		// to `A`'s builder function.
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.publicMockLazyCycleModules(core: Self.coreWhosePublicMockTakesFilter, appFiles: [
			Self.screen(generateMock: ".public"),
			Self.aCallingPublicMock,
			Self.midForwardingFilter,
		]), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            aBuilder: __safeDI_App_A_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                aBuilder: aBuilder
		            )
		        }

		        public var aBuilder: __safeDI_App_A_MockConfiguration { __safeDI_storage.aBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                aBuilder: __safeDI_App_A_MockConfiguration
		            ) {
		                self.aBuilder = aBuilder
		            }

		            let aBuilder: __safeDI_App_A_MockConfiguration
		        }
		    }

		    public static func mock(
		        filter: Filter? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        Screen.__safeDI_mock(filter: filter, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        filter: Filter? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        final class __safeDI_Made<Configuration> {
		            init(_ make: @escaping () -> Configuration) {
		                self.make = make
		            }
		            lazy var configuration: Configuration = make()
		            let make: () -> Configuration
		        }
		        struct __safeDI_Configured<Configuration> {
		            let made: __safeDI_Made<Configuration>
		        }
		        final class __safeDI_Place {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: Any
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: Any, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        struct __safeDI_Entered<Configuration> {
		            init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil) {
		                self.init(made: __safeDI_Made(configuration), top: top)
		            }
		            init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?) {
		                self.made = made
		                self.top = top
		            }
		            let made: __safeDI_Made<Configuration>
		            var configuration: Configuration { made.configuration }
		            let top: __safeDI_Place?
		            func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.made
		            }
		            func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(made: found.made, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), above: top))
		                }
		                let made = __safeDI_Made(handed)
		                return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_aBuilder(filter: Filter?, __safeDI_entered: __safeDI_Entered<__safeDI_App_A_MockConfiguration>) -> A {
		            _ = Service.__safeDI_Service_mock_7257C1618F8CE2B3.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let service = Service.__safeDI_mock(filter: filter, safeDIOverrides: __safeDI_entered.configuration.service)
		            let midBuilder = Instantiator<Mid> { __safeDI_midBuilder(filter: $0, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.midBuilder)) }
		            return A.__safeDI_init(service: service, midBuilder: midBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_midBuilder(filter: Filter, __safeDI_entered: __safeDI_Entered<__safeDI_App_Mid_MockConfiguration>) -> Mid {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(filter: filter, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_App_A_MockConfiguration()))
		            }
		            return Mid.__safeDI_init(filter: filter, aBuilder: aBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(filter: filter, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.aBuilder))
		        }
		        return Screen(aBuilder: aBuilder)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_mock_7257C1618F8CE2B3 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Mid` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Mid_MockConfiguration {
		    public init(
		        _ safeDIBuilder: ((Filter, Instantiator<A>) -> Mid)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    /// Overrides how `Mid` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((Filter, Instantiator<A>) -> Mid)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            safeDIBuilder: ((Filter, Instantiator<A>) -> Mid)?
		        ) {
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let safeDIBuilder: ((Filter, Instantiator<A>) -> Mid)?
		    }
		}

		extension Mid {
		    static func __safeDI_init(filter: Filter, aBuilder: Instantiator<A>, safeDIBuilder: ((Filter, Instantiator<A>) -> Mid)?) -> Mid {
		        if let safeDIBuilder { safeDIBuilder(filter, aBuilder) } else { Mid(filter: filter, aBuilder: aBuilder) }
		    }
		}

		/// Configuration for how `A` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_A_MockConfiguration {
		    public init(
		        service: Service.SafeDIOverrides = .init(),
		        midBuilder: __safeDI_App_Mid_MockConfiguration = .init(),
		        _ safeDIBuilder: ((Service, Instantiator<Mid>) -> A)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            service: service,
		            midBuilder: midBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var service: Service.SafeDIOverrides { __safeDI_storage.service }
		    public var midBuilder: __safeDI_App_Mid_MockConfiguration { __safeDI_storage.midBuilder }
		    /// Overrides how `A` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((Service, Instantiator<Mid>) -> A)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            service: Service.SafeDIOverrides,
		            midBuilder: __safeDI_App_Mid_MockConfiguration,
		            safeDIBuilder: ((Service, Instantiator<Mid>) -> A)?
		        ) {
		            self.service = service
		            self.midBuilder = midBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let service: Service.SafeDIOverrides
		        let midBuilder: __safeDI_App_Mid_MockConfiguration
		        let safeDIBuilder: ((Service, Instantiator<Mid>) -> A)?
		    }
		}

		extension A {
		    static func __safeDI_init(service: Service, midBuilder: Instantiator<Mid>, safeDIBuilder: ((Service, Instantiator<Mid>) -> A)?) -> A {
		        if let safeDIBuilder { safeDIBuilder(service, midBuilder) } else { A(service: service, midBuilder: midBuilder) }
		    }
		}
		#endif
		""" + "\n"])
	}

	// MARK: A function the cycle closes on that calls a seam whose tree receives the seam's builder

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_closesCycleOnFunctionCallingSeam_whenSeamsTreeReceivesSeamsOwnBuilder() async throws {
		// `T3` builds the seam `T2` through an instantiator and itself again through an erased instantiator. `T2`'s tree
		// builds `T5`, which receives `t2Builder`, so the call of `T2` makes `t2Builder` again at the top of its function
		// and passes that binding, which no declaration outside the function answers.
		let fixture = Self.seamReceivingOwnBuilderFixture
		let output = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t3Builder() -> T3 {
			            func __safeDI_t2Builder() -> T2 {
			                let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
			                _ = T2.__safeDI_T2_DF24D2D69A5FE4EB.self
			                return T2(__safeDI_t2Builder: t2Builder)
			            }
			            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
			            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
			                AnyT3(__safeDI_t3Builder())
			            }
			            return T3(t2Builder: t2Builder, anyT3Builder: anyT3Builder)
			        }
			        let t3Builder = Instantiator<T3>(__safeDI_t3Builder)
			        self.init(t3Builder: t3Builder)
			    }
			}
			""",
			"T2+SafeDI.swift": generatedFileHeader + """
			extension T2 {
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_t2Builder t2Builder: Instantiator<T2>) {
			        @inline(never) func __safeDI_anyT5Builder(t2: T2) -> T5 {
			            T5(t2: t2, t2Builder: t2Builder)
			        }
			        let anyT5Builder = ErasedInstantiator<T2, AnyT5> {
			            AnyT5(__safeDI_anyT5Builder(t2: $0))
			        }
			        self.init(anyT5Builder: anyT5Builder)
			    }
			}

			extension T2 {
			    public enum __safeDI_T2_DF24D2D69A5FE4EB {}
			}
			""",
		])
		let inlineOutput = try await executeSafeDIToolTest(swiftFileContent: inlineFixture(fixture), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(inlineOutput.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t3Builder() -> T3 {
			            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
			            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
			                AnyT3(__safeDI_t3Builder())
			            }
			            return T3(t2Builder: t2Builder, anyT3Builder: anyT3Builder)
			        }
			        func __safeDI_t2Builder() -> T2 {
			            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
			            let anyT5Builder = ErasedInstantiator<T2, AnyT5> {
			                AnyT5(__safeDI_anyT5Builder(t2: $0, t2Builder: t2Builder))
			            }
			            return T2(anyT5Builder: anyT5Builder)
			        }
			        func __safeDI_anyT5Builder(t2: T2, t2Builder: Instantiator<T2>) -> T5 {
			            T5(t2: t2, t2Builder: t2Builder)
			        }
			        let t3Builder = Instantiator<T3>(__safeDI_t3Builder)
			        self.init(t3Builder: t3Builder)
			    }
			}
			""",
		])
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: Self.fixtureFiles(fixture), generatedFiles: output.dependencyTreeFiles),
			knownRight: DifferentialValuePath(fixtureFiles: Self.fixtureFiles(inlineFixture(fixture)), generatedFiles: inlineOutput.dependencyTreeFiles),
			probes: [
				DifferentialValueProbe("Root()"),
				DifferentialValueProbe(#"{ () -> (AnyT3, AnyT5) in let t3 = Root().t3Builder.instantiate(); let t2 = t3.t2Builder.instantiate(); return (t3.anyT3Builder.instantiate(), t2.anyT5Builder.instantiate(t2)) }()"#),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_closesCycleOnFunctionCallingFilledSeam_whenSeamsTreeReceivesSeamsOwnBuilder() async throws {
		// As above, with a hole in `T2`'s tree that `App` fills: the filled call makes `t2Builder` again at the top of its
		// function too, and passes that binding, which no declaration outside the function answers.
		let feature = [
			"public protocol P {}",
			seamFixtureType(named: "T2", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let p: any P", #"@Instantiated(fulfilledByType: "T5", erasedToConcreteExistential: true) let anyT5Builder: ErasedInstantiator<T2, AnyT5>"#]),
			seamFixtureType(named: "T5", isFinalClass: true, declarations: ["@Forwarded let t2: T2", "@Received let t2Builder: Instantiator<T2>"]),
			"public final class AnyT5 {\n    public init(_ value: T5) { self.value = value }\n    public let value: T5\n}",
		]
		let app = [
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let t3Builder: Instantiator<T3>"]),
			seamFixtureType(named: "T3", isFinalClass: true, declarations: ["@Instantiated let t2Builder: Instantiator<T2>", #"@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>"#]),
			"public final class AnyT3 {\n    public init(_ value: T3) { self.value = value }\n    public let value: T3\n}",
			"@Instantiable(fulfillingAdditionalTypes: [(any P).self])\npublic final class PImpl: Instantiable, P {\n    public init() {}\n}",
		]
		let modules = [
			ModuleFixture(name: "Feature", packageName: "pkg", swiftFileContentByFilePath: Self.fixtureFiles(feature)),
			ModuleFixture(name: "App", packageName: "app", swiftFileContent: app.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let appOutput = try #require(output.modules["App"])
		#expect(appOutput.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_pBuilder_T2() -> T2.__safeDI_PCarrier<any P> {
		            .init(p: { scope_t2Builder, scope_anyT5Builder in
		                let p: any P = PImpl()
		                return p
		            })
		        }
		        func __safeDI_t3Builder() -> T3 {
		            func __safeDI_t2Builder() -> T2 {
		                let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
		                _ = T2.__safeDI_T2_765C473D7CF3D7AD.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return T2(__safeDI_t2Builder: t2Builder, __safeDI_pBuilder: __safeDI_pBuilder_T2())
		            }
		            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
		            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
		                AnyT3(__safeDI_t3Builder())
		            }
		            return T3(t2Builder: t2Builder, anyT3Builder: anyT3Builder)
		        }
		        let t3Builder = Instantiator<T3>(__safeDI_t3Builder)
		        self.init(t3Builder: t3Builder)
		    }
		}
		"""])
		let inlineModules = [ModuleFixture(name: "App", packageName: "app", swiftFileContentByFilePath: Self.fixtureFiles(inlineFixture(feature)).merging(Self.fixtureFiles(app)) { first, _ in first })]
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let inlineAppOutput = try #require(inlineOutput.modules["App"])
		#expect(inlineAppOutput.generatedFiles == ["App.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_t3Builder() -> T3 {
		            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
		            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
		                AnyT3(__safeDI_t3Builder())
		            }
		            return T3(t2Builder: t2Builder, anyT3Builder: anyT3Builder)
		        }
		        func __safeDI_t2Builder() -> T2 {
		            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
		            let p: any P = PImpl()
		            let anyT5Builder = ErasedInstantiator<T2, AnyT5> {
		                AnyT5(__safeDI_anyT5Builder(t2: $0, t2Builder: t2Builder))
		            }
		            return T2(p: p, anyT5Builder: anyT5Builder)
		        }
		        func __safeDI_anyT5Builder(t2: T2, t2Builder: Instantiator<T2>) -> T5 {
		            T5(t2: t2, t2Builder: t2Builder)
		        }
		        let t3Builder = Instantiator<T3>(__safeDI_t3Builder)
		        self.init(t3Builder: t3Builder)
		    }
		}
		"""])
		try await expectDifferentialValuesAgree(
			feature: Self.differentialValuePath(of: output, modules: modules),
			knownRight: Self.differentialValuePath(of: inlineOutput, modules: inlineModules),
			probes: [
				DifferentialValueProbe("Root()"),
				DifferentialValueProbe(#"{ () -> (AnyT3, AnyT5) in let t3 = Root().t3Builder.instantiate(); let t2 = t3.t2Builder.instantiate(); return (t3.anyT3Builder.instantiate(), t2.anyT5Builder.instantiate(t2)) }()"#),
			],
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Feature`'s public seam `Service`, whose `Badge` receives `theme: [3 of Int]` only if available on a `package`
	/// initializer, the only declaration that mentions `[3 of Int]`, a spelling SafeDI cannot read, and `App`, in package
	/// `appPackage`, with `appFiles`. A module in another package can name the type, while SafeDI proves it only `package`.
	private static func tierOmissionModules(appPackage: String, appFiles: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"@Instantiable\npublic struct Badge: Instantiable {\n    package init(theme: [3 of Int]?) {\n        self.theme = theme\n    }\n\n    @Received(onlyIfAvailable: true) let theme: [3 of Int]?\n}",
				seamFixtureType(named: "Service", isSeam: true, declarations: ["@Instantiated let badge: Badge"]),
			]),
			ModuleFixture(name: "App", packageName: appPackage, swiftFileContent: appFiles.map { "import Feature\nimport SafeDI\n\n" + $0 }, dependencies: ["Feature"]),
		]
	}

	/// `Feature`, in package `Shop`, whose public seam `Service` instantiates `Badge`, which receives
	/// `theme: (any Hub.Space.Theme)?` only if available on its `package` initializer, and `App`, in package `appPackage`,
	/// with `appFiles`. `Hub.Space.Theme` is a `public` protocol in an extension of `Hub.Space`, which `Feature` declares
	/// `@Instantiable` in an extension of another module's `Hub` (`hubTheme(named:declarations:)`): SafeDI proves
	/// `Hub.Space`, and so the protocol, narrower than `public`, while a module in another package can conform to it.
	private static func hubSpaceThemeModules(appPackage: String, appFiles: [String]) -> [ModuleFixture] {
		[
			hubsModule,
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"import Hubs\n\n@Instantiable\npublic struct Badge: Instantiable {\n    package init(theme: (any Hub.Space.Theme)?) {\n        self.theme = theme\n    }\n\n    @Received(onlyIfAvailable: true) let theme: (any Hub.Space.Theme)?\n}",
				seamFixtureType(named: "Service", isSeam: true, declarations: ["@Instantiated let badge: Badge"]),
				hubTheme(named: "Space"),
				"import Hubs\n\nextension Hub.Space {\n    public protocol Theme {}\n}",
			], dependencies: ["Hubs"]),
			ModuleFixture(name: "App", packageName: appPackage, swiftFileContent: appFiles.map { "import Feature\nimport Hubs\nimport SafeDI\n\n" + $0 }, dependencies: ["Feature", "Hubs"]),
		]
	}

	/// `App`'s files for `hubSpaceThemeModules` in which `A`, `Mid` and `AppTheme` form a lazy cycle through the tree of
	/// `Mid`'s `theme`.
	private static let cycleBetweenAppFiles = [
		seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let aBuilder: Instantiator<A>"]),
		seamFixtureType(named: "A", declarations: ["@Instantiated let service: Service", "@Instantiated let midBuilder: Instantiator<Mid>"]),
		seamFixtureType(named: "Mid", declarations: ["@Instantiated let theme: any Hub.Space.Theme"]),
		appTheme(declarations: ["@Instantiated let aBuilder: Instantiator<A>"]),
	]

	/// `AppTheme`, with `declarations`, which fulfills `Hub.Space.Theme`.
	private static func appTheme(declarations: [String]) -> String {
		seamFixtureType(named: "AppTheme", declarations: declarations, conformances: ", Hub.Space.Theme")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Hub.Space.Theme.self])\n")
	}

	/// The error a call of `Service`'s `public` tier in a tree of `hubSpaceThemeModules` reports for the `theme` `provider`
	/// forwards, its first declaration.
	private static func hubSpaceThemeTierOmissionError(provider: String, _ fixtures: [String: FixturePaths]) -> String {
		"""
		\(fixtures["App"]!["\(provider).swift"]):12:5: error: `\(provider)` provides `theme: any Hub.Space.Theme`, but the `public` initializer SafeDI generated for `Service` in module `Feature`, the narrowest one module `App` can call, does not take it: `Service` takes `theme` only on its `internal` initializer, so this call would pass `nil` to `Badge`, which the tree would hand `theme` were it built inline. `Hub.Space.Theme` is nested in `Hub.Space`, which is `internal` as far as SafeDI can tell: it is declared inside an extension of `Hub` that spells no access level, which SafeDI counts as `internal`, since it reads `Hub`’s access only from a declaration of `Hub` in the same module that is outside every extension, or inside an extension of a type it reads the same way. If `Hub` can be `public`, spell the extension’s access level (`public extension Hub { … }`, dropping the modifier on `Space` that Swift then reports as redundant; the compiler rejects a level wider than `Hub`’s), or declare `Space` in `Hub`’s body or at top level; mention `Hub.Space` in a `public` initializer, `instantiate(…)` or mock method SafeDI records; or stop providing `theme` on this path.
		\(fixtures["Feature"]!["Badge.swift"]):9:5: note: `Badge` receives `theme: (any Hub.Space.Theme)?` here.
		"""
	}

	/// The error a call of `Service`'s `public` tier in a tree of `tierOmissionModules` reports for the `theme` `provider`
	/// forwards, its first declaration.
	private static func tierOmissionError(provider: String, line: Int = 11, _ fixtures: [String: FixturePaths]) -> String {
		"""
		\(fixtures["App"]!["\(provider).swift"]):\(line):5: error: `\(provider)` provides `theme: [3 of Int]`, but the `public` initializer SafeDI generated for `Service` in module `Feature`, the narrowest one module `App` can call, does not take it: `Service` takes `theme` only on its `package` initializer, so this call would pass `nil` to `Badge`, which the tree would hand `theme` were it built inline. `[3 of Int]` is `package` as far as SafeDI can tell: SafeDI cannot read its spelling, and every initializer, `instantiate(…)` and mock method that mentions it in module `Feature` or on a type that receives it is `package` (`Badge.init(theme:)`); a mention on any other declaration matches it by name alone, so it does not count. Widen `Badge.init(theme:)` to `public`; mention `[3 of Int]` in a `public` initializer, `instantiate(…)` or mock method SafeDI records; or stop providing `theme` on this path.
		\(fixtures["Feature"]!["Badge.swift"]):7:5: note: `Badge` receives `theme: [3 of Int]?` here.
		"""
	}

	/// `Core`'s `Service`, a seam whose hole `routerBuilder` is an `ErasedInstantiator` of `AnyRouting` that `Router` fills.
	private static let routingServiceCore = """
	public protocol Routing {}

	public struct AnyRouting {
	    public init(_ routing: any Routing) {
	        self.routing = routing
	    }

	    public let routing: any Routing
	}

	@Instantiable(generateDependencyTree: true)
	public final class Service: Instantiable {
	    public init(routerBuilder: ErasedInstantiator<(), AnyRouting>) {
	        self.routerBuilder = routerBuilder
	    }

	    @Instantiated(fulfilledByType: "Router", erasedToConcreteExistential: true) let routerBuilder: ErasedInstantiator<(), AnyRouting>
	}
	"""

	/// The path the differential value comparator builds from `output`, the run of `modules`: each module's files as the
	/// harness wrote them, and the files the tool generated for it.
	private static func differentialValuePath(of output: MultiModuleTestOutput, modules: [ModuleFixture]) throws -> DifferentialValuePath {
		try DifferentialValuePath(modules: modules.map { module in
			let sourceDirectory = output.fixtureRoot.appendingPathComponent(module.packageName).appendingPathComponent("Sources").appendingPathComponent(module.name)
			var fixtureFiles = [String: String]()
			for fileName in try FileManager.default.contentsOfDirectory(atPath: sourceDirectory.path) where fileName.hasSuffix(".swift") {
				fixtureFiles[fileName] = try String(contentsOf: sourceDirectory.appendingPathComponent(fileName), encoding: .utf8)
			}
			return DifferentialValueModule(
				name: module.name,
				packageName: module.packageName,
				dependencyModuleNames: module.dependencies,
				fixtureFiles: fixtureFiles,
				generatedFiles: output.modules[module.name]?.generatedFiles ?? [:],
			)
		})
	}

	private static let root = seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let t1Builder: Instantiator<T1>", "@Instantiated let t3Builder: Instantiator<T3>"])
	private static let t1 = seamFixtureType(named: "T1", isFinalClass: true, declarations: [])
	private static let t3 = seamFixtureType(named: "T3", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let t0Builder: Instantiator<T0>", "@Received let t1Builder: Instantiator<T1>"])
	private static let lazyCycleFixture = [
		root,
		seamFixtureType(named: "T0", isFinalClass: true, declarations: ["@Instantiated let t1Builder: Instantiator<T1>", "@Instantiated let t3Builder: Instantiator<T3>"]),
		t1,
		t3,
	]
	private static let hiddenCycleFixture = [
		root,
		seamFixtureType(named: "T0", isFinalClass: true, declarations: ["@Instantiated let t1Builder: Instantiator<Other>", "@Instantiated let t3Builder: Instantiator<T3>"]),
		t1,
		t3,
		seamFixtureType(named: "Other", isFinalClass: true, declarations: []),
	]
	/// `Root` builds `T3`, which builds the seam `T2` and itself again, erased; `T2`'s tree builds `T5`, which receives
	/// `t2Builder`.
	private static let seamReceivingOwnBuilderFixture = [
		seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let t3Builder: Instantiator<T3>"]),
		seamFixtureType(named: "T3", isFinalClass: true, declarations: ["@Instantiated let t2Builder: Instantiator<T2>", #"@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>"#]),
		seamFixtureType(named: "T2", isSeam: true, isFinalClass: true, declarations: [#"@Instantiated(fulfilledByType: "T5", erasedToConcreteExistential: true) let anyT5Builder: ErasedInstantiator<T2, AnyT5>"#]),
		seamFixtureType(named: "T5", isFinalClass: true, declarations: ["@Forwarded let t2: T2", "@Received let t2Builder: Instantiator<T2>"]),
		"public final class AnyT3 {\n    public init(_ value: T3) { self.value = value }\n    public let value: T3\n}",
		"public final class AnyT5 {\n    public init(_ value: T5) { self.value = value }\n    public let value: T5\n}",
	]

	/// `files` named as `executeSafeDIToolTest` names them, after the type each declares.
	private static func fixtureFiles(_ files: [String]) -> [String: String] {
		var fixtureFiles = [String: String]()
		for file in files {
			let name = file.split(separator: "\n").compactMap { line -> String? in
				guard let classRange = line.range(of: "final class ") else { return nil }
				return String(line[classRange.upperBound...].prefix { $0 != ":" })
			}.first ?? "File"
			fixtureFiles["\(name).swift"] = file
		}
		return fixtureFiles
	}

	/// `Core`, in package `pkg`, with `core` as its file `Service.swift`, and `App`, in package `appPackage`, with `appFiles`.
	private static func publicMockLazyCycleModules(core: String, appPackage: String = "app", appFiles: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Core", packageName: "pkg", swiftFileContentByFilePath: ["Service.swift": core]),
			ModuleFixture(name: "App", packageName: appPackage, swiftFileContent: appFiles.map { "import Core\nimport SafeDI\n\n" + $0 }, dependencies: ["Core"]),
		]
	}

	/// `Core`'s file for a lazy cycle around a call of `Service`'s `public` mock: `Service`'s initializer is `package`, so a module
	/// of another package calls the mock rather than building `Service`'s tree, in which `TokenCache` receives `filter: Filter?`
	/// only if available on a `public` initializer, so the `public` mock takes `filter`. `Filter` is declared `public` in
	/// every clause of a platform-conditioned block, which SafeDI reads as it reads a declaration outside every block.
	private static let coreWhosePublicMockTakesFilter = """
	import SafeDI

	#if canImport(Foundation)
	public struct Filter {
	    public init() {}
	}
	#endif

	@Instantiable
	public struct TokenCache: Instantiable {
	    public init(filter: Filter?) {
	        self.filter = filter
	    }

	    @Received(onlyIfAvailable: true) let filter: Filter?
	}

	@Instantiable(generateMock: .public)
	public struct Service: Instantiable {
	    package init(tokenCache: TokenCache) {
	        self.tokenCache = tokenCache
	    }

	    @Instantiated let tokenCache: TokenCache
	}
	"""

	/// `coreWhosePublicMockTakesFilter` with `TokenCache` receiving `filterBuilder: Instantiator<Filter>?` instead, where `Filter`
	/// conforms to `Instantiable` by hand, so SafeDI builds no `Filter`.
	private static let coreWhosePublicMockTakesFilterBuilder = """
	import SafeDI

	#if canImport(Foundation)
	public struct Filter: Instantiable {
	    public init() {}
	}
	#endif

	@Instantiable
	public struct TokenCache: Instantiable {
	    public init(filterBuilder: Instantiator<Filter>?) {
	        self.filterBuilder = filterBuilder
	    }

	    @Received(onlyIfAvailable: true) let filterBuilder: Instantiator<Filter>?
	}

	@Instantiable(generateMock: .public)
	public struct Service: Instantiable {
	    package init(tokenCache: TokenCache) {
	        self.tokenCache = tokenCache
	    }

	    @Instantiated let tokenCache: TokenCache
	}
	"""

	/// The errors `generate` reports for `modules` under the module-info integration, without their locations, or none
	/// where it generates every module.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func errorMessages(generating modules: [ModuleFixture], filesToDelete: inout [URL]) async -> [String] {
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		do {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
			return []
		} catch {
			return "\(error)".split(separator: "\n").map { line in
				line.components(separatedBy: ": error: ").last ?? String(line)
			}
		}
	}

	/// `hubsModule`; `Core`, in package `pkg`, with `coreWhosePublicMockOmitsFilter` as its file `Service.swift`, and
	/// `Hub.Space` and `Hub.Space.FilterProtocol`, a `public` protocol in an extension of `Hub.Space`, which `Core` declares
	/// `@Instantiable` in an extension of another module's `Hub` (`hubTheme(named:declarations:)`): SafeDI proves
	/// `Hub.Space`, and so the protocol, narrower than `public`, while a module in another package can conform to it; and
	/// `App`, in package `appPackage`, with `appFiles`.
	private static func hubSpaceFilterModules(appPackage: String = "app", appFiles: [String]) -> [ModuleFixture] {
		[
			hubsModule,
			ModuleFixture(name: "Core", packageName: "pkg", swiftFileContentByFilePath: [
				"Service.swift": coreWhosePublicMockOmitsFilter,
				"Space.swift": hubTheme(named: "Space"),
				"FilterProtocol.swift": "import Hubs\n\nextension Hub.Space {\n    public protocol FilterProtocol {}\n}",
			], dependencies: ["Hubs"]),
			ModuleFixture(name: "App", packageName: appPackage, swiftFileContent: appFiles.map { "import Core\nimport Hubs\nimport SafeDI\n\n" + $0 }, dependencies: ["Core", "Hubs"]),
		]
	}

	/// `Core`'s `Service.swift` for `hubSpaceFilterModules`: `coreWhosePublicMockTakesFilter` with `TokenCache` receiving
	/// `filter: (any Hub.Space.FilterProtocol)?` on a `package` initializer, so the `public` mock omits `filter`.
	private static let coreWhosePublicMockOmitsFilter = """
	import Hubs
	import SafeDI

	@Instantiable
	package struct TokenCache: Instantiable {
	    package init(filter: (any Hub.Space.FilterProtocol)?) {
	        self.filter = filter
	    }

	    @Received(onlyIfAvailable: true) let filter: (any Hub.Space.FilterProtocol)?
	}

	@Instantiable(generateMock: .public)
	public struct Service: Instantiable {
	    package init(tokenCache: TokenCache) {
	        self.tokenCache = tokenCache
	    }

	    @Instantiated let tokenCache: TokenCache
	}
	"""

	/// `Screen`, whose mock `generateMock` generates, with `declarations` and then `aBuilder: Instantiator<A>`.
	private static func screen(generateMock: String, declarations: [String] = []) -> String {
		seamFixtureType(named: "Screen", declarations: declarations + ["@Instantiated let aBuilder: Instantiator<A>"])
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: \(generateMock))\n")
	}

	private static let aCallingPublicMock = seamFixtureType(named: "A", declarations: ["@Instantiated let service: Service", "@Instantiated let midBuilder: Instantiator<Mid>"])
	private static let midForwardingFilter = seamFixtureType(named: "Mid", declarations: ["@Forwarded let filter: Filter", "@Instantiated let aBuilder: Instantiator<A>"])
	private static let midInstantiatingFilter = seamFixtureType(named: "Mid", declarations: ["@Instantiated let filter: any Hub.Space.FilterProtocol"])
	private static let appFilter = seamFixtureType(named: "AppFilter", declarations: ["@Instantiated let aBuilder: Instantiator<A>"], conformances: ", Hub.Space.FilterProtocol")
		.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Hub.Space.FilterProtocol.self])\n")
}
