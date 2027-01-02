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

/// A hole inside the builder function a lazy cycle closes on, whose fill receives a label the function takes as a cycle
/// parameter. `Hub`, a seam in `Feature`, instantiates `tag: LazilyInstantiated<Tag>` and `aBuilder: Instantiator<A>`; `A`
/// builds `Reader`, `api: any Api` (a hole) and `bBuilder: Instantiator<B>`; `B` instantiates `tag` again and builds `A`
/// again, so the function that builds `A` takes `tag`. `App` fills the hole with `LiveApi`. The function's body receives
/// `tag` in the forms both `Reader` and `LiveApi` receive. `Hub` hands `App`'s fill one parameter, which must carry them
/// together; where `Feature` declares `LiveApi`, no hole is left and each reads the form it receives.
struct SafeDIToolSeamHoleCycleParameterFormsTests: ~Copyable {
	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Rejected where a caller fills the place

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsUnpassableCycleLabel_whenFillReceivesOnlyIfAvailableFormTheOnlyIfAvailableParameterCannotCarry() async throws {
		// `Reader` receives `tag: LazilyInstantiated<Tag>?` and `LiveApi` `tag: Tag?`, both only if available: the parameter,
		// made optional, offers no instance.
		try await expectRejectedWhereAppFillsThePlace(
			readerReceive: "@Received(onlyIfAvailable: true) public let tag: LazilyInstantiated<Tag>?",
			liveApiReceive: "@Received(onlyIfAvailable: true) public let tag: Tag?",
		) { fixtures in
			"""
			\(fixtures["Feature"]!["Reader.swift"]):7:5: error: @Received property `tag: LazilyInstantiated<Tag>?` is received in chain: A -> Reader. A dependency cycle builds `A` again beneath `B`, which declares `tag: LazilyInstantiated<Tag>` with the same label, and SafeDI hands each `A` one value of `tag`. `A` and the types it builds receive `tag` as `tag: LazilyInstantiated<Tag>?` and `tag: Tag?`, which one value cannot carry together. Receive `tag: LazilyInstantiated<Tag>?` and `tag: Tag?` under different labels to fix.
			\(fixtures["Feature"]!["B.swift"]):8:5: note: `tag: LazilyInstantiated<Tag>` is declared here
			"""
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsUnpassableCycleLabel_whenFillReceivesOnlyIfAvailableFormTheRequiredParameterCannotCarry() async throws {
		// `Reader` requires `tag: Tag`, so the parameter is `tag: Tag`; `LiveApi` receives `tag: LazilyInstantiated<Tag>?` only
		// if available, which `B`'s declaration provides and the parameter cannot carry.
		try await expectRejectedWhereAppFillsThePlace(
			readerReceive: "@Received public let tag: Tag",
			liveApiReceive: "@Received(onlyIfAvailable: true) public let tag: LazilyInstantiated<Tag>?",
		) { fixtures in
			"""
			\(fixtures["Feature"]!["Reader.swift"]):7:5: error: @Received property `tag: Tag` is received in chain: A -> Reader. A dependency cycle builds `A` again beneath `B`, which declares `tag: LazilyInstantiated<Tag>` with the same label, and SafeDI hands each `A` one value of `tag`. `A` and the types it builds receive `tag` as `tag: LazilyInstantiated<Tag>?` and `tag: Tag`, which one value cannot carry together. Receive `tag: LazilyInstantiated<Tag>?` and `tag: Tag` under different labels to fix.
			\(fixtures["Feature"]!["B.swift"]):8:5: note: `tag: LazilyInstantiated<Tag>` is declared here
			"""
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsUnpassableCycleLabel_whenFillRequiresFormBesideOnlyIfAvailableFormTheParameterCannotCarry() async throws {
		// `LiveApi` requires `tag: Tag`, so the parameter is `tag: Tag`, which cannot carry the
		// `tag: LazilyInstantiated<Tag>?` `Reader` receives only if available.
		try await expectRejectedWhereAppFillsThePlace(
			readerReceive: "@Received(onlyIfAvailable: true) public let tag: LazilyInstantiated<Tag>?",
			liveApiReceive: "@Received public let tag: Tag",
		) { fixtures in
			"""
			\(fixtures["Feature"]!["Reader.swift"]):7:5: error: @Received property `tag: LazilyInstantiated<Tag>?` is received in chain: A -> Reader. A dependency cycle builds `A` again beneath `B`, which declares `tag: LazilyInstantiated<Tag>` with the same label, and SafeDI hands each `A` one value of `tag`. `A` and the types it builds receive `tag` as `tag: LazilyInstantiated<Tag>?` and `tag: Tag`, which one value cannot carry together. Receive `tag: LazilyInstantiated<Tag>?` and `tag: Tag` under different labels to fix.
			\(fixtures["Feature"]!["B.swift"]):8:5: note: `tag: LazilyInstantiated<Tag>` is declared here
			"""
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsUnpassableCycleLabel_whenFillReceivesThroughRenameFormTheRequiredParameterCannotCarry() async throws {
		// `Reader` requires `tag: Tag`, so the parameter is `tag: Tag`; `LiveApi` renames `tag: LazilyInstantiated<Tag>` only
		// if available, a receive of that form, which `B`'s declaration provides and the parameter cannot carry.
		try await expectRejectedWhereAppFillsThePlace(
			readerReceive: "@Received public let tag: Tag",
			liveApiReceive: "@Received(fulfilledByDependencyNamed: \"tag\", ofType: LazilyInstantiated<Tag>.self, onlyIfAvailable: true) public let lazyTag: LazilyInstantiated<Tag>?",
		) { fixtures in
			"""
			\(fixtures["Feature"]!["Reader.swift"]):7:5: error: @Received property `tag: Tag` is received in chain: A -> Reader. A dependency cycle builds `A` again beneath `B`, which declares `tag: LazilyInstantiated<Tag>` with the same label, and SafeDI hands each `A` one value of `tag`. `A` and the types it builds receive `tag` as `tag: LazilyInstantiated<Tag>` and `tag: Tag`, which one value cannot carry together. Receive `tag: LazilyInstantiated<Tag>` and `tag: Tag` under different labels to fix.
			\(fixtures["Feature"]!["B.swift"]):8:5: note: `tag: LazilyInstantiated<Tag>` is declared here
			"""
		}
	}

	// MARK: Inline world

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsNoInlineWorldOfSeam_whenSeamsTreeReceivesEachLabelItDeclaresInOneForm() async throws {
		// `Reader` and `LiveApi` receive `tag` in one form, which one parameter always carries, so `App` learns from the
		// scopes alone that `Hub`'s inline world holds no label to report, and builds no world of it.
		let inlineWorlds = try await inlineWorldsOfForeignSeams(
			readerReceive: "@Received(onlyIfAvailable: true) public let tag: LazilyInstantiated<Tag>?",
			liveApiReceive: "@Received(onlyIfAvailable: true) public let tag: LazilyInstantiated<Tag>?",
		)
		#expect(inlineWorlds == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineWorldOfSeam_whenSeamsTreeReceivesLabelItDeclaresInTwoForms() async throws {
		// `Reader` requires `tag: LazilyInstantiated<Tag>` and `LiveApi` receives `tag: Tag?`: two forms of a label `B`
		// declares, which only the facts of `Hub`'s inline world can judge, so `App` builds that world, once.
		let inlineWorlds = try await inlineWorldsOfForeignSeams(
			readerReceive: "@Received public let tag: LazilyInstantiated<Tag>",
			liveApiReceive: "@Received(onlyIfAvailable: true) public let tag: Tag?",
		)
		#expect(inlineWorlds == ["App: Hub"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsFillAboveCycleFunctionInItsPlace_whenCallBeneathClosesOnMemberAboveTheFill() async throws {
		// `Root` builds `Hub` through `hubBuilder`, and `App` fills `A`'s `api` with `LiveApi`, which opens `Join`; `Join` and
		// `Join2` open each other, and `B`, beneath `Join`, builds `hubBuilder` again, so the fill is on the cycle through
		// `Hub`. `LiveApi` receives `tag` only if available, which `Hub` hands the fill, so `B`'s call of `Hub`'s function
		// passes nothing, as that function takes nothing.
		let feature = [
			"public protocol Api {}",
			seamFixtureType(named: "Tag", declarations: []),
			seamFixtureType(named: "Reader", declarations: ["@Received public let tag: Tag"]),
			seamFixtureType(named: "A", declarations: ["@Instantiated public let reader: Reader", "@Instantiated public let api: any Api"]),
			seamFixtureType(named: "Join", declarations: ["@Instantiated public let reader: Reader", "@Instantiated public let join2Builder: Instantiator<Join2>", "@Instantiated public let bBuilder: Instantiator<B>"]),
			seamFixtureType(named: "Join2", declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let joinBuilder: Instantiator<Join>"]),
			seamFixtureType(named: "B", declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let hubBuilder: Instantiator<Hub>"]),
			seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let aBuilder: Instantiator<A>"]),
		]
		let app = [
			seamFixtureType(named: "LiveApi", declarations: ["@Received(onlyIfAvailable: true) public let tag: Tag?", "@Instantiated public let joinBuilder: Instantiator<Join>"], conformances: ", Api")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Api.self])\n"),
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let hubBuilder: Instantiator<Hub>"]),
		]
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
		var filesToDelete = filesToDelete
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		self.filesToDelete = filesToDelete
		#expect(output.modules["App"]?.generatedFiles.values.first == generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		import struct Feature.Tag
		#endif

		extension Root {
		    public init() {
		        func __safeDI_hubBuilder() -> Hub {
		            _ = Hub.__safeDI_Hub_84AE041B6B074FE1.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Hub(__safeDI_apiBuilder: __safeDI_apiBuilder())
		        }
		        func __safeDI_apiBuilder() -> __safeDI_Feature_Hub.__safeDI_ApiCarrier<any Api> {
		            .init(aBuilder: { values_tag in __safeDI_aBuilder(tag: values_tag, tag_above: values_tag) })
		        }
		        func __safeDI_aBuilder(tag: Tag?, tag_above: Tag) -> __safeDI_Feature_Hub.__safeDI_ApiCarrier_A<any Api> {
		            .init(api: { values_reader in __safeDI_api(tag: tag, tag_above: tag_above) })
		        }
		        func __safeDI_api(tag: Tag?, tag_above: Tag) -> LiveApi {
		            let joinBuilder = Instantiator<Join> {
		                __safeDI_joinBuilder(tag: tag_above)
		            }
		            return LiveApi(tag: tag, joinBuilder: joinBuilder)
		        }
		        func __safeDI_joinBuilder(tag: Tag) -> Join {
		            let reader = Reader(tag: tag)
		            let join2Builder = Instantiator<Join2>(__safeDI_join2Builder)
		            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
		            return Join(reader: reader, join2Builder: join2Builder, bBuilder: bBuilder)
		        }
		        func __safeDI_join2Builder() -> Join2 {
		            let tag = Tag()
		            let joinBuilder = Instantiator<Join> {
		                __safeDI_joinBuilder(tag: tag)
		            }
		            return Join2(tag: tag, joinBuilder: joinBuilder)
		        }
		        func __safeDI_bBuilder() -> B {
		            let tag = Tag()
		            let hubBuilder = Instantiator<Hub>(__safeDI_hubBuilder)
		            return B(tag: tag, hubBuilder: hubBuilder)
		        }
		        let hubBuilder = Instantiator<Hub>(__safeDI_hubBuilder)
		        self.init(hubBuilder: hubBuilder)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesTagDeclaredBetweenToSeamCallMadeAgain_whenCallBeneathFillClosesOnSeamCallPassingLabelOn() async throws {
		// As above, but `Hub` declares no `tag`: the call of `Hub` passes `LiveApi` the `tag` it is handed only if available.
		// `B`, beneath `Join`, which `LiveApi` opens, builds `hubBuilder` again, closing the cycle on the call of `Hub`, which
		// is made again in `B`'s body. There it passes `B`'s own `tag`, as 2.4.5 does, where the root's call passes `nil`.
		let feature = [
			"public protocol Api {}",
			seamFixtureType(named: "Tag", declarations: []),
			seamFixtureType(named: "Reader", declarations: ["@Received(onlyIfAvailable: true) public let tag: Tag?"]),
			seamFixtureType(named: "A", declarations: ["@Instantiated public let reader: Reader", "@Instantiated public let api: any Api"]),
			seamFixtureType(named: "Join", declarations: ["@Instantiated public let reader: Reader", "@Instantiated public let join2Builder: Instantiator<Join2>", "@Instantiated public let bBuilder: Instantiator<B>"]),
			seamFixtureType(named: "Join2", declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let joinBuilder: Instantiator<Join>"]),
			seamFixtureType(named: "B", declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let hubBuilder: Instantiator<Hub>"]),
			seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let aBuilder: Instantiator<A>"]),
		]
		let liveApi = seamFixtureType(named: "LiveApi", declarations: ["@Received(onlyIfAvailable: true) public let tag: Tag?", "@Instantiated public let joinBuilder: Instantiator<Join>"], conformances: ", Api")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Api.self])\n")
		let root = seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let hubBuilder: Instantiator<Hub>"])
		func modules(feature: [String], app: [String]) -> [ModuleFixture] {
			[
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
				ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			]
		}
		let seamModules = modules(feature: feature, app: [liveApi, root])
		var filesToDelete = filesToDelete
		let output = try await executeSafeDIToolMultiModuleTest(modules: seamModules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		self.filesToDelete = filesToDelete
		#expect(output.modules["App"]?.generatedFiles.values.first == generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		import struct Feature.Tag
		#endif

		extension Root {
		    public init() {
		        func __safeDI_hubBuilder(tag: Tag?) -> Hub {
		            _ = Hub.__safeDI_Hub_BA02D10FAE2516FA.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Hub(__safeDI_tag: .init { tag }, __safeDI_apiBuilder: __safeDI_apiBuilder(tag: tag))
		        }
		        func __safeDI_apiBuilder(tag: Tag?) -> __safeDI_Feature_Hub.__safeDI_ApiCarrier<any Api> {
		            .init(aBuilder: { values_tag in __safeDI_aBuilder(tag: tag) })
		        }
		        func __safeDI_aBuilder(tag: Tag?) -> __safeDI_Feature_Hub.__safeDI_ApiCarrier_A<any Api> {
		            .init(api: { values_reader in __safeDI_api(tag: tag) })
		        }
		        func __safeDI_api(tag: Tag?) -> LiveApi {
		            let joinBuilder = Instantiator<Join> {
		                __safeDI_joinBuilder(tag: tag)
		            }
		            return LiveApi(tag: tag, joinBuilder: joinBuilder)
		        }
		        func __safeDI_joinBuilder(tag: Tag?) -> Join {
		            let reader = Reader(tag: tag)
		            let join2Builder = Instantiator<Join2>(__safeDI_join2Builder)
		            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
		            return Join(reader: reader, join2Builder: join2Builder, bBuilder: bBuilder)
		        }
		        func __safeDI_join2Builder() -> Join2 {
		            let tag = Tag()
		            let joinBuilder = Instantiator<Join> {
		                __safeDI_joinBuilder(tag: tag)
		            }
		            return Join2(tag: tag, joinBuilder: joinBuilder)
		        }
		        func __safeDI_bBuilder() -> B {
		            let tag = Tag()
		            let hubBuilder = Instantiator<Hub> {
		                __safeDI_hubBuilder(tag: tag)
		            }
		            return B(tag: tag, hubBuilder: hubBuilder)
		        }
		        let hubBuilder = Instantiator<Hub> {
		            __safeDI_hubBuilder(tag: nil)
		        }
		        self.init(hubBuilder: hubBuilder)
		    }
		}
		""")
		guard compileVerificationIsEnabled else { return }
		let inlineModules = modules(feature: feature + [liveApi], app: [root])
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		let hubInB = "(Root().hubBuilder.instantiate().aBuilder.instantiate().api as! LiveApi).joinBuilder.instantiate().bBuilder.instantiate().hubBuilder.instantiate()"
		try await expectDifferentialValuesAgree(
			feature: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: output, modules: seamModules),
			knownRight: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: inlineOutput, modules: inlineModules),
			probes: [
				DifferentialValueProbe("Root().hubBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe("(\(hubInB).aBuilder.instantiate().api as! LiveApi).tag != nil"),
				DifferentialValueProbe("\(hubInB).aBuilder.instantiate().reader.tag != nil"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_walksCycleFunctionBodiesInWorkThatGrowsWithLayers_whenLayersOfBuildersInsideCycleDoubleThePaths() async throws {
		// `A` builds `left` and `right`, the two builders of the first layer, and each builder of a layer builds both of the
		// next, the last building `B`, which builds `A` again: every layer is inside the function the cycle closes on, and
		// the paths to `B` double with each layer. The function's body visits each declaration once, and a builder of a
		// layer, which no call beneath it builds again, is no place of a function, nor part of one beneath it. Keyed by
		// every member of the cycle above it and walked along every path, the work grew with the paths.
		var workByLayerCount = [Int]()
		for layerCount in [4, 6, 8, 10] {
			let modules = Self.modules(
				readerReceive: "@Received public let tag: LazilyInstantiated<Tag>",
				liveApiReceive: "@Received(onlyIfAvailable: true) public let tag: Tag?",
				layerCount: layerCount,
			)
			let workTotals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(workTotals.observer) { [modules] in
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			var work = 0
			for counted in workTotals.recorded where counted.step == .walkingCycleFunctionBodies {
				work += counted.elementCount
			}
			workByLayerCount.append(work)
		}
		// `App` walks the bodies once, for the hole of the seam it calls, and `Feature` once for its seam `Hub` in each pass
		// that settles it: the one the tool runs, and the one a test adds to confirm it (`SkippedConfirmingPassChecks`). Each
		// walks 27, 35, 43 and 51. `Feature`’s walks ran before too, with the observer switched off, so only `App`’s counted.
		#expect(workByLayerCount == [81, 105, 129, 153])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_findsSeamRouteChildrenInWorkThatGrowsWithLayers_whenLayersOfBuildersInsideCycleDoubleThePaths() async throws {
		// The layers of `generate_walksCycleFunctionBodiesInWorkThatGrowsWithLayers_whenLayersOfBuildersInsideCycleDoubleThePaths`.
		// Each two layers add four declarations and eight edges, so work read per declaration grows by the same amount with
		// each two layers. Every layer leads on to `B`'s call that closes the cycle on `A`, so the walk of the seam's own
		// sites enters each route through the layers, and each layer's cycle identity recurs beneath every layer below it,
		// so the route keys the seam's builders are shaped from are one per route too: the work doubled with each layer.
		let workByLayerCount = try await workByLayerCount(of: .findingSeamRouteChildren)
		#expect(workByLayerCount == [44, 60, 76, 92])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsPlacesOfEveryHoleTypeInWorkThatGrowsWithLayers_whenLayersOfBuildersInsideCycleDoubleThePaths() async throws {
		// The layers of `generate_walksCycleFunctionBodiesInWorkThatGrowsWithLayers_whenLayersOfBuildersInsideCycleDoubleThePaths`.
		// The graph of the places of every hole type joins the builds of each declaration, but its walk visits each build
		// along every route to it, and each layer's builders are built on every route through the layers above: the work
		// doubled with each layer.
		let workByLayerCount = try await workByLayerCount(of: .readingPlacesOfEveryHoleType)
		#expect(workByLayerCount == [42, 58, 74, 90])
	}

	// MARK: Accepted

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillBuildsInlineValues_whenFillReceivesOnlyTheFormTheParameterCarries() async throws {
		// `Reader` and `LiveApi` both receive `tag: LazilyInstantiated<Tag>?` only if available, which the parameter carries.
		try await expectValuesEqualInlineBuild(
			readerReceive: "@Received(onlyIfAvailable: true) public let tag: LazilyInstantiated<Tag>?",
			liveApiReceive: "@Received(onlyIfAvailable: true) public let tag: LazilyInstantiated<Tag>?",
			featureFile: [
				"Feature.swift": generatedFileHeader + """
				extension Hub {
				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let aBuilder: (LazilyInstantiated<Tag>) -> __safeDI_ApiCarrier_A<__safeDI_Built>

				        public init(aBuilder: @escaping (LazilyInstantiated<Tag>) -> __safeDI_ApiCarrier_A<__safeDI_Built>) {
				            self.aBuilder = aBuilder
				        }
				    }

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier_A<__safeDI_Built> {
				        public let api: (LazilyInstantiated<Tag>?, Reader, Instantiator<B>) -> __safeDI_Built

				        public init(api: @escaping (LazilyInstantiated<Tag>?, Reader, Instantiator<B>) -> __safeDI_Built) {
				            self.api = api
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public init(__safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
				        @inline(never) func __safeDI_tag() -> Tag {
				            Tag()
				        }
				        let tag = LazilyInstantiated<Tag>(__safeDI_tag)
				        @inline(never) func __safeDI_aBuilder(tag: LazilyInstantiated<Tag>?, up: __safeDI_ApiCarrier_A<any Api>) -> A {
				            let reader = Reader(tag: tag)
				            let bBuilder = Instantiator<B> {
				                __safeDI_bBuilder(up: up)
				            }
				            let api: any Api = up.api(tag, reader, bBuilder)
				            return A(reader: reader, api: api, bBuilder: bBuilder)
				        }
				        @inline(never) func __safeDI_bBuilder(up: __safeDI_ApiCarrier_A<any Api>) -> B {
				            let tag = LazilyInstantiated<Tag>(__safeDI_tag)
				            let aBuilder = Instantiator<A> {
				                __safeDI_aBuilder(tag: tag, up: up)
				            }
				            return B(tag: tag, aBuilder: aBuilder)
				        }
				        let __safeDI_apiBuilder_aBuilder = __safeDI_apiBuilder.aBuilder(tag)
				        let aBuilder = Instantiator<A> {
				            __safeDI_aBuilder(tag: tag, up: __safeDI_apiBuilder_aBuilder)
				        }
				        self.init(tag: tag, aBuilder: aBuilder)
				    }
				}

				public typealias __safeDI_Feature_Hub = Hub

				extension Hub {
				    public enum __safeDI_Hub_193F7642B27B2ED9 {}
				}
				""",
			],
			appFile: [
				"App.swift": generatedFileHeader + """
				#if canImport(Feature)
				import Feature
				#endif

				extension Root {
				    public init() {
				        func __safeDI_apiBuilder() -> __safeDI_Feature_Hub.__safeDI_ApiCarrier<any Api> {
				            .init(aBuilder: { values_tag in __safeDI_aBuilder() })
				        }
				        func __safeDI_aBuilder() -> __safeDI_Feature_Hub.__safeDI_ApiCarrier_A<any Api> {
				            .init(api: { values_tag, values_reader, values_bBuilder in LiveApi(tag: values_tag) })
				        }
				        func __safeDI_hub() -> Hub {
				            _ = Hub.__safeDI_Hub_193F7642B27B2ED9.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Hub(__safeDI_apiBuilder: __safeDI_apiBuilder())
				        }
				        let hub: Hub = __safeDI_hub()
				        self.init(hub: hub)
				    }
				}
				""",
			],
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillBuildsInlineValues_whenOneParameterProvidesEveryFormTheFillReceives() async throws {
		// `Reader` requires `tag: LazilyInstantiated<Tag>`, which provides the `tag: Tag?` `LiveApi` receives only if
		// available: the parameter carries both.
		try await expectValuesEqualInlineBuild(
			readerReceive: "@Received public let tag: LazilyInstantiated<Tag>",
			liveApiReceive: "@Received(onlyIfAvailable: true) public let tag: Tag?",
			featureFile: [
				"Feature.swift": generatedFileHeader + """
				extension Hub {
				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let aBuilder: (LazilyInstantiated<Tag>) -> __safeDI_ApiCarrier_A<__safeDI_Built>

				        public init(aBuilder: @escaping (LazilyInstantiated<Tag>) -> __safeDI_ApiCarrier_A<__safeDI_Built>) {
				            self.aBuilder = aBuilder
				        }
				    }

				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier_A<__safeDI_Built> {
				        public let api: (LazilyInstantiated<Tag>, Reader, Instantiator<B>) -> __safeDI_Built

				        public init(api: @escaping (LazilyInstantiated<Tag>, Reader, Instantiator<B>) -> __safeDI_Built) {
				            self.api = api
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public init(__safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
				        @inline(never) func __safeDI_tag() -> Tag {
				            Tag()
				        }
				        let tag = LazilyInstantiated<Tag>(__safeDI_tag)
				        @inline(never) func __safeDI_aBuilder(tag: LazilyInstantiated<Tag>, up: __safeDI_ApiCarrier_A<any Api>) -> A {
				            let reader = Reader(tag: tag)
				            let bBuilder = Instantiator<B> {
				                __safeDI_bBuilder(up: up)
				            }
				            let api: any Api = up.api(tag, reader, bBuilder)
				            return A(reader: reader, api: api, bBuilder: bBuilder)
				        }
				        @inline(never) func __safeDI_bBuilder(up: __safeDI_ApiCarrier_A<any Api>) -> B {
				            let tag = LazilyInstantiated<Tag>(__safeDI_tag)
				            let aBuilder = Instantiator<A> {
				                __safeDI_aBuilder(tag: tag, up: up)
				            }
				            return B(tag: tag, aBuilder: aBuilder)
				        }
				        let __safeDI_apiBuilder_aBuilder = __safeDI_apiBuilder.aBuilder(tag)
				        let aBuilder = Instantiator<A> {
				            __safeDI_aBuilder(tag: tag, up: __safeDI_apiBuilder_aBuilder)
				        }
				        self.init(tag: tag, aBuilder: aBuilder)
				    }
				}

				public typealias __safeDI_Feature_Hub = Hub

				extension Hub {
				    public enum __safeDI_Hub_2176C1B85F5362C0 {}
				}
				""",
			],
			appFile: [
				"App.swift": generatedFileHeader + """
				#if canImport(Feature)
				import Feature
				#endif

				extension Root {
				    public init() {
				        func __safeDI_apiBuilder() -> __safeDI_Feature_Hub.__safeDI_ApiCarrier<any Api> {
				            .init(aBuilder: { values_tag in __safeDI_aBuilder() })
				        }
				        func __safeDI_aBuilder() -> __safeDI_Feature_Hub.__safeDI_ApiCarrier_A<any Api> {
				            .init(api: { values_tag, values_reader, values_bBuilder in LiveApi(tag: values_tag.instance) })
				        }
				        func __safeDI_hub() -> Hub {
				            _ = Hub.__safeDI_Hub_2176C1B85F5362C0.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Hub(__safeDI_apiBuilder: __safeDI_apiBuilder())
				        }
				        let hub: Hub = __safeDI_hub()
				        self.init(hub: hub)
				    }
				}
				""",
			],
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_walksEachSeamButFoldsNoInlineWorld_whenSeamsWorldsHoldNoCycle() async throws {
		// Each `Hub` receives `tag` in two forms, so `App` walks its inline world, but no declaration of it is on a cycle and
		// none has a twin, so the walk shows no function can take `tag`, and no world is folded.
		let layers = try await foreignSeamLayers(of: Self.seamModules(seamCount: 2, isCyclic: false))
		#expect(layers.walks.map(\.seam) == ["App: Hub0", "App: Hub1"])
		#expect(layers.worlds == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_foldsInlineWorldOncePerSeam_whenEachSeamsWorldHoldsCycle() async throws {
		// Each `Hub`'s `B` builds its `A` again: each world holds a cycle, and is folded once.
		let layers = try await foreignSeamLayers(of: Self.seamModules(seamCount: 4, isCyclic: true))
		#expect(layers.walks.map(\.seam) == ["App: Hub0", "App: Hub1", "App: Hub2", "App: Hub3"])
		#expect(layers.worlds == ["App: Hub0", "App: Hub1", "App: Hub2", "App: Hub3"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_walksDeclarationsInProportionToSeams_whenSeamsReachingDisjointTypesDouble() async throws {
		// Each seam's walk reaches only its own types, so doubling the seams doubles the declarations walked, and doubling the
		// module's other types walks none more.
		let two = try await foreignSeamLayers(of: Self.seamModules(seamCount: 2, isCyclic: true, extraTypeCount: 10)).walkedDeclarations
		let four = try await foreignSeamLayers(of: Self.seamModules(seamCount: 4, isCyclic: true, extraTypeCount: 10)).walkedDeclarations
		let twoWithMoreTypes = try await foreignSeamLayers(of: Self.seamModules(seamCount: 2, isCyclic: true, extraTypeCount: 20)).walkedDeclarations
		#expect(two > 0)
		#expect(four == 2 * two)
		#expect(twoWithMoreTypes == two)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_generatesSameCodeForEveryOrder_whenSixSeamsWithCyclesShareTheirWorldsRecords() async throws {
		// Six `Hub`s reach one `Tag`, `Reader`, `A` and `B`, so the facts the first walk makes of their records serve the
		// rest: every order in which the files list them generates the same code.
		var outputs = Set<[String: String]>()
		for rotation in 0..<6 {
			let modules = Self.seamModules(seamCount: 6, isCyclic: true, sharesTypes: true, rotation: rotation)
			let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			outputs.insert(output.modules["App"]?.generatedFiles ?? [:])
		}
		#expect(outputs.count == 1)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsSameLabels_whenSeamsWithUnpassableLabelsShareSeventyMoreTypes() async throws {
		// Two `Hub`s reach one `A`, which holds `tag` in forms one parameter cannot carry. The facts that the first `Hub`’s world
		// leaves for the second are held by page once there are more than 64 of them (`TypeFactsModuleDeclarationColumn`): a chain
		// of 70 types beneath `A` changes nothing the second reports.
		var reports = [String]()
		for chainedTypeCount in [0, 70] {
			let modules = Self.seamModules(seamCount: 2, isCyclic: true, sharesTypes: true, chainedTypeCount: chainedTypeCount, readerReceive: { "@Received(onlyIfAvailable: true) public let tag: LazilyInstantiated<\($0)>?" })
			do {
				_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
				reports.append("no error")
			} catch {
				// Each run writes its fixtures to a directory of its own, so only each path's file name is compared.
				reports.append(String(describing: error).replacing(#/[^\s`]*/([^/\s`]+\.swift)/#) { $0.output.1 })
			}
		}
		let report = """
		Reader0.swift:7:5: error: @Received property `tag: LazilyInstantiated<Tag0>?` is received in chain: A0 -> Reader0. A dependency cycle builds `A0` again beneath `B0`, which declares `tag: LazilyInstantiated<Tag0>` with the same label, and SafeDI hands each `A0` one value of `tag`. `A0` and the types it builds receive `tag` as `tag: LazilyInstantiated<Tag0>?` and `tag: Tag0?`, which one value cannot carry together. Receive `tag: LazilyInstantiated<Tag0>?` and `tag: Tag0?` under different labels to fix.
		B0.swift:8:5: note: `tag: LazilyInstantiated<Tag0>` is declared here
		"""
		#expect(reports == [report, report])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsSameLabelsForEveryOrder_whenSixSeamsWithCyclesHoldUnpassableLabels() async throws {
		// Each of six `Hub`s holds `tag` in forms one parameter cannot carry: every order in which `Root` builds them and the
		// files list them reports the same labels in the same order.
		var reports = Set<String>()
		for rotation in 0..<6 {
			let modules = Self.seamModules(seamCount: 6, isCyclic: true, readerReceive: { "@Received(onlyIfAvailable: true) public let tag: LazilyInstantiated<\($0)>?" }, rotation: rotation, rotatesRoot: true)
			do {
				_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
				reports.insert("no error")
			} catch {
				// Each run writes its fixtures to a directory of its own, so only each path's file name is compared.
				reports.insert(String(describing: error).replacing(#/[^\s`]*/([^/\s`]+\.swift)/#) { $0.output.1 })
			}
		}
		#expect(reports.count == 1)
		#expect(reports.first?.contains("Reader0.swift") == true)
		#expect(reports.first?.contains("Reader5.swift") == true)
	}

	// MARK: Fixtures

	/// The declaration of `LiveApi`, which fulfills `Api` and receives `tag` as `liveApiReceive` declares it.
	private static func liveApi(_ liveApiReceive: String) -> String {
		seamFixtureType(named: "LiveApi", isFinalClass: true, declarations: [liveApiReceive], conformances: ", Api")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Api.self])\n")
			.replacingOccurrences(of: "public init(", with: "\(stamp)\n\n    public init(")
	}

	/// `Feature`, in package `Shop`, whose `Reader` receives `tag` as `readerReceive` declares it, and `App`, in package
	/// `Other`, which declares `LiveApi`, receiving `tag` as `liveApiReceive` declares it, and `Root`. With
	/// `fulfillerInFeature`, `Feature` declares `LiveApi` instead, so no hole is left, and
	/// without `hubIsSeam`, `Root` builds `Hub`'s tree inline.
	/// With `layerCount` layers, `A` builds the two builders of the first layer, `left` and `right`, in place of `bBuilder`,
	/// each builder of a layer builds both of the next, and those of the last build `B`.
	private static func modules(readerReceive: String, liveApiReceive: String, fulfillerInFeature: Bool = false, hubIsSeam: Bool = true, layerCount: Int = 0) -> [ModuleFixture] {
		let tag = """
		@Instantiable
		public final class Tag: Instantiable {
		    public init() {}

		    \(Self.stamp)
		}
		"""
		var feature = [
			DifferentialValueCreationStamp.counterDeclaration(named: "Counter"),
			"public protocol Api {}",
			tag,
			seamFixtureType(named: "Reader", declarations: [readerReceive]),
			seamFixtureType(named: "A", declarations: ["@Instantiated public let reader: Reader", "@Instantiated public let api: any Api"] + Self.builders(ofLayer: 1, layerCount: layerCount)),
			seamFixtureType(named: "B", declarations: ["@Instantiated public let tag: LazilyInstantiated<Tag>", "@Instantiated public let aBuilder: Instantiator<A>"]),
			seamFixtureType(named: "Hub", isSeam: hubIsSeam, declarations: ["@Instantiated public let tag: LazilyInstantiated<Tag>", "@Instantiated public let aBuilder: Instantiator<A>"]),
		]
		var app = [seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let hub: Hub"])]
		for layer in stride(from: 1, through: layerCount, by: 1) {
			for side in ["Left", "Right"] {
				feature.append(seamFixtureType(named: "Layer\(layer)\(side)", declarations: Self.builders(ofLayer: layer + 1, layerCount: layerCount)))
			}
		}
		if fulfillerInFeature {
			feature.append(liveApi(liveApiReceive))
		} else {
			app.insert(liveApi(liveApiReceive), at: 0)
		}
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
	}

	/// `Feature`, in package `Shop`, with `seamCount` seams `Hub0`…, and `App`, in package `Other`, which fills each seam's
	/// hole and whose `Root` builds every seam, beside `extraTypeCount` types no seam reaches, each module's files listed
	/// from the one `rotation` names, and `Root`'s seams too where `rotatesRoot`. Each `HubN` instantiates `tag: LazilyInstantiated<TagN>` and `aBuilder: Instantiator<AN>`; `AN` builds
	/// `ReaderN`, which receives `tag` as `readerReceive` declares it, and the hole `api: any ApiN`, which `App` fills with
	/// `LiveApiN`, which receives `tag: TagN?` only if available; where `isCyclic`, `AN` builds `BN` too, which builds `AN`
	/// again. Where `sharesTypes`, every seam reaches the types of `Hub0` in place of its own, its hole of `any Api0`.
	/// Each `AN` builds a chain of `chainedTypeCount` types last, which every `AN` shares.
	private static func seamModules(seamCount: Int, isCyclic: Bool, sharesTypes: Bool = false, chainedTypeCount: Int = 0, readerReceive: (String) -> String = { "@Received public let tag: LazilyInstantiated<\($0)>" }, extraTypeCount: Int = 0, rotation: Int = 0, rotatesRoot: Bool = false) -> [ModuleFixture] {
		var feature = [String]()
		var app = [String]()
		for seam in 0..<seamCount {
			let own = sharesTypes ? "0" : "\(seam)"
			feature.append(seamFixtureType(named: "Hub\(seam)", isSeam: true, declarations: ["@Instantiated public let tag: LazilyInstantiated<Tag\(own)>", "@Instantiated public let aBuilder: Instantiator<A\(own)>"]))
			guard !sharesTypes || seam == 0 else { continue }
			feature += [
				"public protocol Api\(seam) {}",
				seamFixtureType(named: "Tag\(seam)", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Reader\(seam)", declarations: [readerReceive("Tag\(seam)")]),
				seamFixtureType(named: "A\(seam)", declarations: ["@Instantiated public let reader: Reader\(seam)", "@Instantiated public let api: any Api\(seam)"] + (isCyclic ? ["@Instantiated public let bBuilder: Instantiator<B\(seam)>"] : []) + (chainedTypeCount > 0 ? ["@Instantiated public let link0: Link0"] : [])),
			]
			if isCyclic {
				feature.append(seamFixtureType(named: "B\(seam)", declarations: ["@Instantiated public let tag: LazilyInstantiated<Tag\(seam)>", "@Instantiated public let aBuilder: Instantiator<A\(seam)>"]))
			}
			app.append(seamFixtureType(named: "LiveApi\(seam)", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) public let tag: Tag\(seam)?"], conformances: ", Api\(seam)")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Api\(seam).self])\n"))
		}
		for link in 0..<chainedTypeCount {
			feature.append(seamFixtureType(named: "Link\(link)", declarations: link + 1 < chainedTypeCount ? ["@Instantiated public let link\(link + 1): Link\(link + 1)"] : []))
		}
		let order = (0..<seamCount).map { ($0 + (rotatesRoot ? rotation : 0)) % seamCount }
		app.append(seamFixtureType(named: "Root", isRoot: true, declarations: order.map { "@Instantiated public let hub\($0): Hub\($0)" }))
		for extra in 0..<extraTypeCount {
			app.append(seamFixtureType(named: "Extra\(extra)", declarations: []))
		}
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: rotated(feature, by: rotation)),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: rotated(app, by: rotation).map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
	}

	/// The work `step` counts in the runs over `modules(readerReceive:liveApiReceive:layerCount:)` with 4, 6, 8 and 10 layers.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func workByLayerCount(of step: GenerationWork.Step) async throws -> [Int] {
		var workByLayerCount = [Int]()
		for layerCount in [4, 6, 8, 10] {
			let modules = Self.modules(
				readerReceive: "@Received public let tag: LazilyInstantiated<Tag>",
				liveApiReceive: "@Received(onlyIfAvailable: true) public let tag: Tag?",
				layerCount: layerCount,
			)
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) { [modules] in
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			continuation.finish()
			var work = 0
			for await counted in stream where counted.step == step {
				work += counted.elementCount
			}
			workByLayerCount.append(work)
		}
		return workByLayerCount
	}

	/// `elements`, starting at the one at `offset`.
	private static func rotated(_ elements: [String], by offset: Int) -> [String] {
		let start = offset % elements.count
		return Array(elements[start...]) + Array(elements[..<start])
	}

	private static let stamp = DifferentialValueCreationStamp.property(counterNamed: "Counter")

	/// What a scope above `layer` builds: both builders of the layer, or `bBuilder` past the last.
	private static func builders(ofLayer layer: Int, layerCount: Int) -> [String] {
		guard layer <= layerCount else { return ["@Instantiated public let bBuilder: Instantiator<B>"] }
		return ["@Instantiated public let left: Instantiator<Layer\(layer)Left>", "@Instantiated public let right: Instantiator<Layer\(layer)Right>"]
	}

	/// Expects the build with `LiveApi` in `App` to generate `featureFile` and `appFile`, to compile, and to construct the
	/// values the same graph builds with `LiveApi` in `Feature`, where no hole is left: the `A` `Hub` builds, and the one its
	/// `B` builds again.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectValuesEqualInlineBuild(
		readerReceive: String,
		liveApiReceive: String,
		featureFile: [String: String],
		appFile: [String: String],
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		let modules = Self.modules(readerReceive: readerReceive, liveApiReceive: liveApiReceive)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == featureFile, sourceLocation: sourceLocation)
		#expect(output.modules["App"]?.generatedFiles == appFile, sourceLocation: sourceLocation)
		try await expectInlineValues(of: output, modules: modules, readerReceive: readerReceive, liveApiReceive: liveApiReceive, sourceLocation: sourceLocation)
	}

	/// Expects the build with `LiveApi` in `App` to throw `diagnostics` in `App`, and the same graph with `LiveApi` in
	/// `Feature`, where `Hub`, still a seam, has no hole left, to construct the values the graph builds without a seam.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectRejectedWhereAppFillsThePlace(
		readerReceive: String,
		liveApiReceive: String,
		sourceLocation: SourceLocation = #_sourceLocation,
		diagnostics: (_ fixtures: [String: FixturePaths]) -> String,
	) async throws {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: diagnostics, sourceLocation: sourceLocation) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(readerReceive: readerReceive, liveApiReceive: liveApiReceive),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
		let modules = Self.modules(readerReceive: readerReceive, liveApiReceive: liveApiReceive, fulfillerInFeature: true)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		try await expectInlineValues(of: output, modules: modules, readerReceive: readerReceive, liveApiReceive: liveApiReceive, sourceLocation: sourceLocation)
	}

	/// Expects `output`, the build of `modules`, to construct the values the same graph builds without a seam.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectInlineValues(of output: MultiModuleTestOutput, modules: [ModuleFixture], readerReceive: String, liveApiReceive: String, sourceLocation: SourceLocation) async throws {
		guard compileVerificationIsEnabled else { return }
		let inlineModules = Self.modules(readerReceive: readerReceive, liveApiReceive: liveApiReceive, fulfillerInFeature: true, hubIsSeam: false)
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: output, modules: modules),
			knownRight: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: inlineOutput, modules: inlineModules),
			probes: [
				DifferentialValueProbe("Root().hub.aBuilder.instantiate()"),
				DifferentialValueProbe("Root().hub.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()"),
			],
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}

	/// The walks and folded inline worlds of other modules' seams the runs of the build of `modules` make, each as the
	/// run's module and the seam's type, in order, with the declarations all the walks reach.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func foreignSeamLayers(of modules: [ModuleFixture]) async throws -> (walks: [(seam: String, declarationCount: Int)], worlds: [String], walkedDeclarations: Int) {
		let (stream, continuation) = AsyncStream.makeStream(of: (seam: String, declarationCount: Int?).self)
		var filesToDelete = filesToDelete
		try await GenerationLayerObservation.$observer.withValue(TaskLocalFunction { runModuleName, layer in
			switch layer {
			case let .walkOfForeignSeam(type, declarationCount):
				continuation.yield(("\(runModuleName ?? "nil"): \(type.asSource)", declarationCount))
			case let .inlineWorldOfForeignSeam(type):
				continuation.yield(("\(runModuleName ?? "nil"): \(type.asSource)", nil))
			case .seamSignatures, .accessProof, .frozenScopeMap, .dependencyTree, .mockScopes:
				break
			}
		}) {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
		self.filesToDelete = filesToDelete
		continuation.finish()
		var walks = [(seam: String, declarationCount: Int)]()
		var worlds = [String]()
		for await layer in stream {
			if let declarationCount = layer.declarationCount {
				walks.append((layer.seam, declarationCount))
			} else {
				worlds.append(layer.seam)
			}
		}
		return (walks, worlds, walks.reduce(0) { $0 + $1.declarationCount })
	}

	/// The inline worlds of other modules' seams that the runs of the build with `LiveApi` in `App` build, each as the
	/// run's module and the seam's type, in order.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func inlineWorldsOfForeignSeams(readerReceive: String, liveApiReceive: String) async throws -> [String] {
		let (stream, continuation) = AsyncStream.makeStream(of: String.self)
		let modules = Self.modules(readerReceive: readerReceive, liveApiReceive: liveApiReceive)
		var filesToDelete = filesToDelete
		try await GenerationLayerObservation.$observer.withValue(TaskLocalFunction { runModuleName, layer in
			switch layer {
			case let .inlineWorldOfForeignSeam(type):
				continuation.yield("\(runModuleName ?? "nil"): \(type.asSource)")
			case .seamSignatures, .accessProof, .frozenScopeMap, .dependencyTree, .walkOfForeignSeam, .mockScopes:
				break
			}
		}) {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
		self.filesToDelete = filesToDelete
		continuation.finish()
		var inlineWorlds = [String]()
		for await inlineWorld in stream {
			inlineWorlds.append(inlineWorld)
		}
		return inlineWorlds
	}

	private var filesToDelete: [URL]
}
