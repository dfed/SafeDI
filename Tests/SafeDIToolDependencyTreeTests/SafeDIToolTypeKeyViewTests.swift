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

/// How many functions a production root's initializer declares, and what laying them out costs. A type has one function
/// for all the places that build it, so the functions of a tree that reaches each type along many paths grow with its
/// types and the forms of what they read, not with its paths. Each comment names the places the functions stand for.
struct SafeDIToolTypeKeyViewTests: ~Copyable {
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
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_writesOneFunctionPerType_whenTreeReachesEachTypeOnManyPaths() async throws {
		// Four layers of three types, each instantiating the three of the layer beneath. The 81 places of the last layer build
		// constants in place, so 3 + 9 + 27 = 39 places have a builder function, one for each of the nine types they build.
		let letters = ["A", "B", "C"]
		var fixture = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: letters.map { "@Instantiated let l1\($0.lowercased()): L1\($0)" })]
		for layer in 1...4 {
			for letter in letters {
				let declarations = layer < 4 ? letters.map { "@Instantiated let l\(layer + 1)\($0.lowercased()): L\(layer + 1)\($0)" } : []
				fixture.append(seamFixtureType(named: "L\(layer)\(letter)", isFinalClass: true, declarations: declarations))
			}
		}
		#expect(try await functionCount(of: fixture) == 9)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_writesFunctionsThatGrowWithTheLayers_whenScreensOpenTheNextLayer() async throws {
		// Layers of four screens, each opening three of the next layer's through an `Instantiator`, so the places of the last
		// layer grow three times with each layer. Every screen's places read the same `service` and their own `id`, so each
		// screen has one function whatever the paths, as have the last layer's four models, which build an `Api`, and `Home`.
		var counts = [Int]()
		for layerCount in [4, 6] {
			try await counts.append(functionCount(of: Self.screensOpeningTheNextLayer(layerCount: layerCount)))
		}
		#expect(counts == [21, 29])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_writesOneFunctionPerScreen_whenTwelveScreensOpenEachOther() async throws {
		// The graph issue #646 reported, at twelve screens: each opens three others through an `Instantiator`, and each
		// declares, receives, receives if available, or ignores a `Context`. However many paths of the screens' cycles reach a
		// screen, and whichever `Context` they pass, it has one function.
		let roles: [ContextRole] = [.receivesIfAvailable, .none, .declares, .none, .receivesIfAvailable, .receivesIfAvailable, .declares, .declares, .none, .receives, .receivesIfAvailable, .declares]
		let targets = [[2, 3, 10], [2, 8, 10], [4, 7, 11], [0, 7, 8], [0, 8, 10], [1, 3, 10], [0, 10, 11], [3, 6, 11], [3, 7, 9], [3, 5, 8], [3, 7, 11], [0, 6, 8]]
		let count = try await functionCount(of: Self.screensOpeningEachOther(roles: roles, targets: targets))
		#expect(count == 12)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_writesOneFunctionPerScreen_whenScreensOpenEachOtherAtTwoSizes() async throws {
		// The reported graph's form at eight and twelve screens, each screen `i` opening screens `i + 1`, `i + 3` and `i + 7`
		// (modulo the count) and taking the `i`th of the four roles in turn: one function per screen.
		var counts = [Int]()
		for screenCount in [8, 12] {
			let roles = (0..<screenCount).map { ContextRole.allCases[$0 % ContextRole.allCases.count] }
			let targets = (0..<screenCount).map { screen in [1, 3, 7].map { (screen + $0) % screenCount }.sorted() }
			try await counts.append(functionCount(of: Self.screensOpeningEachOther(roles: roles, targets: targets)))
		}
		#expect(counts == [8, 12])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_laysOutRootInWorkLinearInTheLayers_whenScreensOpenTheNextLayer() async throws {
		// The layered screens above, whose last layer's places grow three times with each layer.
		try await TypeBodyWork.expectLinear(inSizes: (4, 6, 8), filesToDelete: &filesToDelete) { Self.screensOpeningTheNextLayer(layerCount: $0) }
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_laysOutRootInWorkLinearInTheScreens_whenScreensOpenEachOther() async throws {
		// The reported graph's form at 12, 24 and 48 screens, as above. The declarations of `Context` that a screen can be
		// reached beneath grow with the screens' cycles; the work grows with the screens.
		try await TypeBodyWork.expectLinear(inSizes: (12, 24, 48), filesToDelete: &filesToDelete) { screenCount in
			Self.screensOpeningEachOther(
				roles: (0..<screenCount).map { ContextRole.allCases[$0 % ContextRole.allCases.count] },
				targets: (0..<screenCount).map { screen in [1, 3, 7].map { (screen + $0) % screenCount }.sorted() },
			)
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_laysOutRootsInWorkLinearInTheRoots_whenRootsOpenTheSameScreens() async throws {
		// The eight screens of `screensReadingLazyLeaf(screenCount:)`, opened by 4, 8 and then 16 roots that each declare a
		// lazily instantiated `leaf`: each root adds the same work.
		try await TypeBodyWork.expectLinear(inSizes: (4, 8, 16), filesToDelete: &filesToDelete) { Self.rootsOpeningScreens(rootCount: $0) }
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_laysOutRootInWorkLinearInTheScreens_whenScreensReadLazyLeafInTwoForms() async throws {
		// 12, 24 and then 48 screens beneath one root that declares a lazily instantiated `leaf`, each opening three others:
		// every fourth declares a lazy `leaf` of its own, every fourth after the second a value of it, and the rest receive it
		// only if available, beside a reader of `service` renamed.
		try await TypeBodyWork.expectLinear(inSizes: (12, 24, 48), filesToDelete: &filesToDelete) { Self.screensReadingLazyLeaf(screenCount: $0) }
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_writesOneFunctionPerScreen_whenEachScreenReceivesTheRouterItsParentDeclares() async throws {
		// Layers of three screens, each declaring a router of its own, receiving its parent's and opening the three screens of
		// the next layer through an `Instantiator`. A screen's places read a router of each of their three parents, which its
		// one function takes as a parameter.
		var counts = [Int]()
		for layerCount in [4, 6] {
			try await counts.append(functionCount(of: Self.screensReceivingTheirParentsRouter(layerCount: layerCount)))
		}
		#expect(counts == [12, 18])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_writesOneFunctionPerScreen_whenEachScreenReceivesTheBuilderItsGrandparentDeclares() async throws {
		// Layers of three screens, each opening the three screens of the next layer through an `Instantiator`, and each below
		// the second layer receiving the `Instantiator` its grandparent declares, which builds its parent's type: a loop of
		// builders, whose members' functions wrap one another again. Each screen has one function, not one per path.
		var counts = [Int]()
		for layerCount in [4, 6] {
			try await counts.append(functionCount(of: Self.screensReceivingTheirGrandparentsBuilder(layerCount: layerCount)))
		}
		// The screens above the last two layers each bind their three builders in a function of its own.
		#expect(counts == [12 + 2 * 9, 18 + 4 * 9])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutLoopOnce_whenLoopMembersTreeClosesCycleOnFunctionAboveLoop() async throws {
		// `Flow`'s `aBuilder` and `bBuilder` receive each other, a loop of builders beneath both `First` and `Second`, and
		// `Detail`, beneath `A`, builds `Flow` again through `flowBuilder`: a cycle closing on the function above the loop. The
		// member `B` closes on `A`, whose function closes on that outer function from beneath its own body, so `B`'s view keys
		// what it closes on by declaration rather than by kind. The loop is still laid out once for both parents.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let first: First", "@Instantiated let second: Second"]),
				seamFixtureType(named: "First", isFinalClass: true, declarations: ["@Instantiated let flowBuilder: Instantiator<Flow>"]),
				seamFixtureType(named: "Second", isFinalClass: true, declarations: ["@Instantiated let flowBuilder: Instantiator<Flow>"]),
				seamFixtureType(named: "Flow", isFinalClass: true, declarations: ["@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"]),
				seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received let bBuilder: Instantiator<B>", "@Instantiated let detail: Detail"]),
				seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Received let aBuilder: Instantiator<A>"]),
				seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Instantiated let flowBuilder: Instantiator<Flow>"]),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        func __safeDI_flowBuilder() -> Flow {
		            func __safeDI_make_aBuilder() -> Instantiator<A> {
		                Instantiator<A> {
		                    __safeDI_aBuilder(bBuilder: __safeDI_make_bBuilder())
		                }
		            }
		            func __safeDI_make_bBuilder() -> Instantiator<B> {
		                Instantiator<B> {
		                    __safeDI_bBuilder(aBuilder: __safeDI_make_aBuilder())
		                }
		            }
		            let aBuilder = __safeDI_make_aBuilder()
		            let bBuilder = __safeDI_make_bBuilder()
		            return Flow(aBuilder: aBuilder, bBuilder: bBuilder)
		        }
		        func __safeDI_aBuilder(bBuilder: Instantiator<B>) -> A {
		            let detail: Detail = __safeDI_detail()
		            return A(bBuilder: bBuilder, detail: detail)
		        }
		        func __safeDI_detail() -> Detail {
		            let flowBuilder = Instantiator<Flow>(__safeDI_flowBuilder)
		            return Detail(flowBuilder: flowBuilder)
		        }
		        func __safeDI_bBuilder(aBuilder: Instantiator<A>) -> B {
		            B(aBuilder: aBuilder)
		        }
		        func __safeDI_first() -> First {
		            let flowBuilder = Instantiator<Flow>(__safeDI_flowBuilder)
		            return First(flowBuilder: flowBuilder)
		        }
		        let first: First = __safeDI_first()
		        func __safeDI_second() -> Second {
		            let flowBuilder = Instantiator<Flow>(__safeDI_flowBuilder)
		            return Second(flowBuilder: flowBuilder)
		        }
		        let second: Second = __safeDI_second()
		        self.init(first: first, second: second)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesEachParentsRouter_whenParentsOfTwoTypesOpenOneScreen() async throws {
		// Two parents of different types each declare a `router` and open one `Detail` that receives it: `Detail`'s places
		// share one function, which takes the router as a parameter, and each call passes its own parent's.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let first: First", "@Instantiated let second: Second"]),
				seamFixtureType(named: "Router", isFinalClass: true, declarations: ["@Forwarded let name: String"]),
				seamFixtureType(named: "First", isFinalClass: true, declarations: ["@Instantiated let router: Instantiator<Router>", "@Instantiated let detailBuilder: Instantiator<Detail>"]),
				seamFixtureType(named: "Second", isFinalClass: true, declarations: ["@Instantiated let router: Instantiator<Router>", "@Instantiated let detailBuilder: Instantiator<Detail>"]),
				seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Received let router: Instantiator<Router>"]),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        func __safeDI_router(name: String) -> Router {
		            Router(name: name)
		        }
		        func __safeDI_detailBuilder(router: Instantiator<Router>) -> Detail {
		            Detail(router: router)
		        }
		        func __safeDI_first() -> First {
		            let router = Instantiator<Router> {
		                __safeDI_router(name: $0)
		            }
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(router: router)
		            }
		            return First(router: router, detailBuilder: detailBuilder)
		        }
		        let first: First = __safeDI_first()
		        func __safeDI_second() -> Second {
		            let router = Instantiator<Router> {
		                __safeDI_router(name: $0)
		            }
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(router: router)
		            }
		            return Second(router: router, detailBuilder: detailBuilder)
		        }
		        let second: Second = __safeDI_second()
		        self.init(first: first, second: second)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutOneFunction_whenParentsSpellTheRoutersTypeApart() async throws {
		// The parents above, one spelling the router's type `any Routing` and the other `Routing`, which name one type: both
		// call one function of `Detail`, whose parameter is typed `any Routing`.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let first: First", "@Instantiated let second: Second"]),
				"public protocol Routing {}",
				seamFixtureType(named: "LiveRouter", isFinalClass: true, declarations: [], conformances: ", Routing"),
				seamFixtureType(named: "First", isFinalClass: true, declarations: ["@Instantiated(fulfilledByType: \"LiveRouter\") let router: any Routing", "@Instantiated let detailBuilder: Instantiator<Detail>"]),
				seamFixtureType(named: "Second", isFinalClass: true, declarations: ["@Instantiated(fulfilledByType: \"LiveRouter\") let router: Routing", "@Instantiated let detailBuilder: Instantiator<Detail>"]),
				seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Received let router: any Routing"]),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        func __safeDI_detailBuilder(router: any Routing) -> Detail {
		            Detail(router: router)
		        }
		        func __safeDI_first() -> First {
		            let router: any Routing = LiveRouter()
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(router: router)
		            }
		            return First(router: router, detailBuilder: detailBuilder)
		        }
		        let first: First = __safeDI_first()
		        func __safeDI_second() -> Second {
		            let router: Routing = LiveRouter()
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(router: router)
		            }
		            return Second(router: router, detailBuilder: detailBuilder)
		        }
		        let second: Second = __safeDI_second()
		        self.init(first: first, second: second)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutOneFunctionWhoseCloserHandsOnItsParameter_whenParentsOfTwoTypesOpenAScreenThatOpensItself() async throws {
		// Two parents of different types each declare a `router` and open one `Detail`, which receives it and opens itself:
		// `Detail`'s places share one function, which is passed two declarations, and its closer hands on the function's own
		// parameter, so one function serves both parents and the closer calls it with the router it was passed.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let first: First", "@Instantiated let second: Second"]),
				seamFixtureType(named: "Router", isFinalClass: true, declarations: []),
				seamFixtureType(named: "First", isFinalClass: true, declarations: ["@Instantiated let router: Router", "@Instantiated let detailBuilder: Instantiator<Detail>"]),
				seamFixtureType(named: "Second", isFinalClass: true, declarations: ["@Instantiated let router: Router", "@Instantiated let detailBuilder: Instantiator<Detail>"]),
				seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Received let router: Router", "@Instantiated let detailBuilder: Instantiator<Detail>"]),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        func __safeDI_detailBuilder(router: Router) -> Detail {
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(router: router)
		            }
		            return Detail(router: router, detailBuilder: detailBuilder)
		        }
		        func __safeDI_first() -> First {
		            let router = Router()
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(router: router)
		            }
		            return First(router: router, detailBuilder: detailBuilder)
		        }
		        let first: First = __safeDI_first()
		        func __safeDI_second() -> Second {
		            let router = Router()
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(router: router)
		            }
		            return Second(router: router, detailBuilder: detailBuilder)
		        }
		        let second: Second = __safeDI_second()
		        self.init(first: first, second: second)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutOneFunctionPerScreen_whenSharedScreensCycleDeclaresTheRouterAgain() async throws {
		// The parents above open a `Detail` that opens a `Mid`, which declares a `router` of its own and opens `Detail` again:
		// the cycle closes on `Detail`'s function, whose `router` parameter `Mid`'s closer passes from `Mid`'s declaration.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let first: First", "@Instantiated let second: Second"]),
				seamFixtureType(named: "Router", isFinalClass: true, declarations: []),
				seamFixtureType(named: "First", isFinalClass: true, declarations: ["@Instantiated let router: Router", "@Instantiated let detailBuilder: Instantiator<Detail>"]),
				seamFixtureType(named: "Second", isFinalClass: true, declarations: ["@Instantiated let router: Router", "@Instantiated let detailBuilder: Instantiator<Detail>"]),
				seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Received let router: Router", "@Instantiated let midBuilder: Instantiator<Mid>"]),
				seamFixtureType(named: "Mid", isFinalClass: true, declarations: ["@Instantiated let router: Router", "@Instantiated let detailBuilder: Instantiator<Detail>"]),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        func __safeDI_detailBuilder(router: Router) -> Detail {
		            let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
		            return Detail(router: router, midBuilder: midBuilder)
		        }
		        func __safeDI_midBuilder() -> Mid {
		            let router = Router()
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(router: router)
		            }
		            return Mid(router: router, detailBuilder: detailBuilder)
		        }
		        func __safeDI_first() -> First {
		            let router = Router()
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(router: router)
		            }
		            return First(router: router, detailBuilder: detailBuilder)
		        }
		        let first: First = __safeDI_first()
		        func __safeDI_second() -> Second {
		            let router = Router()
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(router: router)
		            }
		            return Second(router: router, detailBuilder: detailBuilder)
		        }
		        let second: Second = __safeDI_second()
		        self.init(first: first, second: second)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutOneFunctionPerScreen_whenEveryScreenBuildsALeafFromTheRouterItReads() async throws {
		// The graph above, where `First`, `Second`, `Detail` and `Mid` each build a `Leaf` that receives the `router` they
		// read: each `Leaf` reads the nearest declaration, and `Detail`'s function, shared by both parents, hands its own.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let first: First", "@Instantiated let second: Second"]),
				seamFixtureType(named: "Router", isFinalClass: true, declarations: []),
				seamFixtureType(named: "First", isFinalClass: true, declarations: ["@Instantiated let router: Router", "@Instantiated let detailBuilder: Instantiator<Detail>", "@Instantiated let leaf: Leaf"]),
				seamFixtureType(named: "Second", isFinalClass: true, declarations: ["@Instantiated let router: Router", "@Instantiated let detailBuilder: Instantiator<Detail>", "@Instantiated let leaf: Leaf"]),
				seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Received let router: Router", "@Instantiated let midBuilder: Instantiator<Mid>", "@Instantiated let leaf: Leaf"]),
				seamFixtureType(named: "Mid", isFinalClass: true, declarations: ["@Instantiated let router: Router", "@Instantiated let detailBuilder: Instantiator<Detail>", "@Instantiated let leaf: Leaf"]),
				seamFixtureType(named: "Leaf", isFinalClass: true, declarations: ["@Received let router: Router"]),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        func __safeDI_detailBuilder(router: Router) -> Detail {
		            let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
		            let leaf = Leaf(router: router)
		            return Detail(router: router, midBuilder: midBuilder, leaf: leaf)
		        }
		        func __safeDI_midBuilder() -> Mid {
		            let router = Router()
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(router: router)
		            }
		            let leaf = Leaf(router: router)
		            return Mid(router: router, detailBuilder: detailBuilder, leaf: leaf)
		        }
		        func __safeDI_first() -> First {
		            let router = Router()
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(router: router)
		            }
		            let leaf = Leaf(router: router)
		            return First(router: router, detailBuilder: detailBuilder, leaf: leaf)
		        }
		        let first: First = __safeDI_first()
		        func __safeDI_second() -> Second {
		            let router = Router()
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(router: router)
		            }
		            let leaf = Leaf(router: router)
		            return Second(router: router, detailBuilder: detailBuilder, leaf: leaf)
		        }
		        let second: Second = __safeDI_second()
		        self.init(first: first, second: second)
		    }
		}
		""")
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_writesFunctionsThatGrowWithTheRenames_whenEachTypeOfAChainKeepsTheLabelOfTheRenameAboveIt() async throws {
		// A chain of `n` types, each renaming the `authToken` the type above it renames, keeping its label and retyping it to
		// a protocol the one above refines. Each rename reads the one above it, so each type has one function whatever the
		// chain's length.
		var counts = [Int]()
		for renameCount in [2, 4, 8] {
			try await counts.append(functionCount(of: Self.typesRenamingTheRenameAboveThem(renameCount: renameCount)))
		}
		#expect(counts == [2, 4, 8])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsSendableCapturesInWorkLinearInTheChain_whenMockedTypesEachMockingTheNextDouble() async throws {
		// Ten, twenty and then forty mocked types in a chain, each mocking the next, the last above a lazy loop whose reader
		// builds a type through a `SendableInstantiator`. Every mock root lays the loop out once, so the work over all mock
		// roots grows with the chain's length, never with its square.
		var totals = [Int]()
		for chainLength in [10, 20, 40] {
			let workLog = GenerationWorkLog(of: [.findingSendableCaptures])
			_ = try await GenerationWork.$observer.withValue(workLog.observer) {
				try await executeSafeDIToolTest(
					swiftFileContent: Self.mockedChainAboveSendableLazyLoop(chainLength: chainLength),
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					// The app reads a `LazilyInstantiated` beneath a `SendableInstantiator`, which Swift refuses.
					skipCompileVerification: true,
				)
			}
			totals.append(workLog.recorded.map(\.elementCount).reduce(0, +))
		}
		#expect(totals == [50, 100, 200])
		#expect(totals[2] - totals[1] == 2 * (totals[1] - totals[0]))
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsRootFunctionsReadingLevelsThatDoNotGrowWithThePaths_whenScreensOpenTheNextLayerInline() async throws {
		// The layered screens above, whose last layer's places grow three times with each layer. No place holds a root
		// function, and each place records so as it is built, so the walk for root functions reads the root's own levels
		// and no place's tree: its levels are the same at four and six layers. A walk of every place's tree read 3^layers.
		// A root laid out from its node records finds its root functions twice, once to hoist them and once to ask whether
		// two fills write one body (`DependencyTreeGenerator.laidOutRootCode(of:body:cycleVariants:)`), and a tree once:
		// each walk reads four levels at either size.
		var counts = [[Int]]()
		for layerCount in [4, 6] {
			try await counts.append(workCounts(of: Self.screensOpeningTheNextLayer(layerCount: layerCount).mockingRoots(), by: .findingRootFunctions))
		}
		#expect(counts[0] == counts[1] && !counts[0].isEmpty && counts[0].allSatisfy { $0 == 4 }, "\(counts)")
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsSendableCapturesInEqualWorkForEachRoot_whenRootsOpeningScreensDouble() async throws {
		// The eight screens of `screensReadingLazyLeaf(screenCount:)`, opened by four and then eight roots that each declare
		// a lazily instantiated `leaf`. Each root's layout checks whether a call captures what it reads in the visits of its
		// own call sites that find the lazy wrappers the calls hold, so the work doubles with the roots and is the same for
		// each root.
		var countsByRoots = [[Int]]()
		for rootCount in [4, 8] {
			try await countsByRoots.append(workCounts(of: Self.rootsOpeningScreens(rootCount: rootCount).mockingRoots(publicly: true), by: .findingSendableCaptures))
		}
		#expect(countsByRoots.map(\.count) == [4, 8])
		#expect(Set(countsByRoots.joined()).count == 1)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_laysOutViewsThatGrowWithTheLayers_whenScreensOpenTheNextLayerInline() async throws {
		// N5's screens without seams, as 2.2.0 builds them: layers of four screens, each opening three of the next layer's
		// through an `Instantiator`, so the places of the last layer grow three times with each layer. Every screen's places
		// read the same `service` and their own `id`, so each screen and its model is one view whatever the paths: the views
		// grow by four with each two layers' eight screens and models apart from the last layer's, which build in place.
		var counts = [[Int]]()
		for layerCount in [4, 6] {
			try await counts.append(viewCounts(of: Self.screensOpeningTheNextLayer(layerCount: layerCount).mockingRoots()))
		}
		#expect(counts == [[21], [29]])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_laysOutViewsThatGrowWithTheScreens_whenScreensOpenEachOtherAtTwoSizes() async throws {
		// The reported graph's form at eight and twelve screens, each screen `i` opening screens `i + 1`, `i + 3` and `i + 7`
		// (modulo the count) and taking the `i`th of the four roles in turn. Laid out from the per-type plan of its cycles, as
		// above, the views are one per screen: 8 and 12. A tree's body grew with the declarations of `Context` each screen can
		// be reached beneath, which grow with the screens' cycles: 133 at eight screens and 1,918 at twelve.
		var counts = [[Int]]()
		for screenCount in [8, 12] {
			let roles = (0..<screenCount).map { ContextRole.allCases[$0 % ContextRole.allCases.count] }
			let targets = (0..<screenCount).map { screen in [1, 3, 7].map { (screen + $0) % screenCount }.sorted() }
			try await counts.append(viewCounts(of: Self.screensOpeningEachOther(roles: roles, targets: targets).mockingRoots()))
		}
		#expect(counts == [[8], [12]])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsEachCallSiteOnceForSendableClosers_whenScreensOpenEachOtherAtTwoSizes() async throws {
		// The reported graph's form at eight and twelve screens, as above. Asking whether a `Sendable` wrapper closes a cycle on
		// a class's function reads each call site of the class at most once, so the work grows with the layout's call sites
		// (25 and 37: each screen is called at the three screens that open it, and the root calls the first), not with the paths that reach each screen.
		var totals = [Int]()
		for screenCount in [8, 12] {
			let roles = (0..<screenCount).map { ContextRole.allCases[$0 % ContextRole.allCases.count] }
			let targets = (0..<screenCount).map { screen in [1, 3, 7].map { (screen + $0) % screenCount }.sorted() }
			try await totals.append(workCounts(of: Self.screensOpeningEachOther(roles: roles, targets: targets).mockingRoots(), by: .findingSendableCloserCallSites).reduce(0, +))
		}
		#expect(totals == [25, 37])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_typesParametersInWorkLinearInTheScreens_whenScreensBeneathOneRootReadingLazyLeafDouble() async throws {
		// Eight and then sixteen screens beneath one root that declares a lazily instantiated `leaf`, each opening three
		// others: every fourth declares a lazy `leaf` of its own, every fourth after the second a value of it, and the rest
		// receive it only if available, beside a reader of `service` renamed. Finding what a `@Sendable` call captures
		// reads each call site once for each label its function takes, and finding the lazy wrapper a variant's calls hold
		// reads each call of the class once per pass that types it, so both grow with the screens, not with the paths that
		// reach them.
		var totals = [[Int]]()
		for screenCount in [8, 16] {
			let fixture = Self.screensReadingLazyLeaf(screenCount: screenCount).mockingRoots()
			try await totals.append([
				workCounts(of: fixture, by: .findingSendableCaptures).reduce(0, +),
				workCounts(of: fixture, by: .findingLazyWrapperPassed).reduce(0, +),
			])
		}
		#expect(totals == [[12, 24], [24, 48]])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_checksEachReadAtEveryMemberOncePerClass_whenScreensOpenEachOtherAtTwoSizes() async throws {
		// The reported graph's form at eight and twelve screens, as above, laid out from the per-type plan of its cycles, one
		// view and one class per screen: each statement's reads are asked once per class, reading each member's statement
		// once for all its reads, so the work grows with the views (12 and 17). Over a tree's body, whose views grew from 133
		// to 1,918, the same work was 152 and 2,127; asking it for each read read each member once per read (766 and
		// 11,047); asking it for every member read a class's members once per member, growing with the square of a class's
		// members (15,076 and 2,180,277).
		var totals = [Int]()
		for screenCount in [8, 12] {
			let roles = (0..<screenCount).map { ContextRole.allCases[$0 % ContextRole.allCases.count] }
			let targets = (0..<screenCount).map { screen in [1, 3, 7].map { (screen + $0) % screenCount }.sorted() }
			try await totals.append(workCounts(of: Self.screensOpeningEachOther(roles: roles, targets: targets).mockingRoots(), by: .checkingReadsAtEveryMember).reduce(0, +))
		}
		#expect(totals == [12, 17])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_laysOutOneViewPerScreen_whenEachScreenReceivesTheBuilderItsGrandparentDeclares() async throws {
		// Layers of three screens, each opening the three screens of the next layer through an `Instantiator`, and each below
		// the second layer receiving the `Instantiator` its grandparent declares, which builds its parent's type: a loop of
		// builders, whose members' functions wrap one another again. Each rebinding is a place closing a cycle on a sibling's
		// function, keyed by kind, so each screen is one view, three per layer, where a view per path made three times as
		// many views at each layer.
		var counts = [[Int]]()
		for layerCount in [4, 6] {
			try await counts.append(viewCounts(of: Self.screensReceivingTheirGrandparentsBuilder(layerCount: layerCount).mockingRoots()))
		}
		#expect(counts == [[12], [18]])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_laysOutOneViewPerScreen_whenEachScreenReceivesTheRouterItsParentDeclares() async throws {
		// Layers of three screens, each declaring a router of its own, receiving its parent's and opening the three screens of
		// the next layer through an `Instantiator`. A screen's places read their parent's router, a statement of another place
		// at each of the three parents, so keyed by where that declaration is they were a view per path (3, 9, 27, ...);
		// keyed by what it is (a statement of type `Router` outside the screen), each screen is one view at every layer.
		var counts = [[Int]]()
		for layerCount in [4, 6] {
			try await counts.append(viewCounts(of: Self.screensReceivingTheirParentsRouter(layerCount: layerCount).mockingRoots()))
		}
		#expect(counts == [[12], [18]])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_laysOutViewsOfTheReportedGraph_whenTwelveScreensOpenEachOther() async throws {
		// The graph issue #646 reported, at twelve screens: each opens three others through an `Instantiator`, and each
		// declares, receives, receives if available, or ignores a `Context`. The per-type facts find every label of its cycles
		// passable (`TypeFactsGraph.unpassableCycleLabelValues(of:)`), so the root is laid out from the per-type plan of its
		// cycles, one body per screen: the 12 screens are 12 views. A tree's body, which the root kept while only its tree
		// could tell, laid them out as 232 views, apart wherever the `Context` a place reads is another declaration.
		let roles: [ContextRole] = [.receivesIfAvailable, .none, .declares, .none, .receivesIfAvailable, .receivesIfAvailable, .declares, .declares, .none, .receives, .receivesIfAvailable, .declares]
		let targets = [[2, 3, 10], [2, 8, 10], [4, 7, 11], [0, 7, 8], [0, 8, 10], [1, 3, 10], [0, 10, 11], [3, 6, 11], [3, 7, 9], [3, 5, 8], [3, 7, 11], [0, 6, 8]]
		let counts = try await viewCounts(of: Self.screensOpeningEachOther(roles: roles, targets: targets).mockingRoots())
		#expect(counts == [12])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_laysOutViewsThatGrowWithTheRenames_whenEachTypeOfAChainKeepsTheLabelOfTheRenameAboveIt() async throws {
		// A chain of `n` types, each renaming the `authToken` the type above it renames, keeping its label and retyping it to
		// a protocol the one above refines. Each rename reads the one above it, so each type is one view whatever the chain's
		// length: the views grow by one with each rename.
		var counts = [[Int]]()
		for renameCount in [2, 4, 8] {
			try await counts.append(viewCounts(of: Self.typesRenamingTheRenameAboveThem(renameCount: renameCount).mockingRoots()))
		}
		#expect(counts == [[2], [4], [8]])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_laysOutOneViewPerType_whenTreeReachesEachTypeOnManyPaths() async throws {
		// Four layers of three types, each instantiating the three of the layer beneath. The 81 places of the last layer build
		// constants in place, so 3 + 9 + 27 = 39 places have a builder function; the places of each type read nothing, so
		// they agree, and each type is one view.
		let letters = ["A", "B", "C"]
		var fixture = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: letters.map { "@Instantiated let l1\($0.lowercased()): L1\($0)" })]
		for layer in 1...4 {
			for letter in letters {
				let declarations = layer < 4 ? letters.map { "@Instantiated let l\(layer + 1)\($0.lowercased()): L\(layer + 1)\($0)" } : []
				fixture.append(seamFixtureType(named: "L\(layer)\(letter)", isFinalClass: true, declarations: declarations))
			}
		}
		#expect(try await viewCounts(of: fixture.mockingRoots()) == [9])
	}

	/// The work `step` did each time it ran while `fixture` was generated, in the order it ran.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func workCounts(of fixture: [String], by step: GenerationWork.Step) async throws -> [Int] {
		let workLog = GenerationWorkLog(of: [step])
		_ = try await GenerationWork.$observer.withValue(workLog.observer) {
			try await executeSafeDIToolTest(
				swiftFileContent: fixture + [unrelatedLibraryType],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				// The code is what the type key's other tests compare; this one counts how it is laid out.
				skipCompileVerification: true,
			)
		}
		var counts = [Int]()
		for work in workLog.recorded where work.step == step {
			counts.append(work.elementCount)
		}
		return counts
	}

	/// The views each production root of `fixture` is laid out over, in the order the roots are laid out.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func viewCounts(of fixture: [String]) async throws -> [Int] {
		try await workCounts(of: fixture, by: .layingOutTypeKeyViews)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `layerCount` layers of three screens beneath a root that opens the first layer: each screen instantiates a `Router`
	/// of its own, receives the router of the screen that opened it, and opens the three screens of the next layer through
	/// an `Instantiator`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutOneFunctionPerScreenOfACycle_whenTheCloserHandsOnTheParameterItsEnclosingScreenWasPassed() async throws {
		// Two parents each declare a `router` and open `Detail`, which opens `Mid`, which opens `Detail` again; both receive
		// the router. `Mid`'s closer hands on `Detail`'s parameter through `Mid`'s own, a climb through an enclosing screen:
		// one function per screen serves both parents.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let first: First", "@Instantiated let second: Second"]),
				seamFixtureType(named: "Router", isFinalClass: true, declarations: []),
				seamFixtureType(named: "First", isFinalClass: true, declarations: ["@Instantiated let router: Router", "@Instantiated let detailBuilder: Instantiator<Detail>"]),
				seamFixtureType(named: "Second", isFinalClass: true, declarations: ["@Instantiated let router: Router", "@Instantiated let detailBuilder: Instantiator<Detail>"]),
				seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Received let router: Router", "@Instantiated let midBuilder: Instantiator<Mid>"]),
				seamFixtureType(named: "Mid", isFinalClass: true, declarations: ["@Received let router: Router", "@Instantiated let detailBuilder: Instantiator<Detail>"]),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        func __safeDI_detailBuilder(router: Router) -> Detail {
		            let midBuilder = Instantiator<Mid> {
		                __safeDI_midBuilder(router: router)
		            }
		            return Detail(router: router, midBuilder: midBuilder)
		        }
		        func __safeDI_midBuilder(router: Router) -> Mid {
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(router: router)
		            }
		            return Mid(router: router, detailBuilder: detailBuilder)
		        }
		        func __safeDI_first() -> First {
		            let router = Router()
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(router: router)
		            }
		            return First(router: router, detailBuilder: detailBuilder)
		        }
		        let first: First = __safeDI_first()
		        func __safeDI_second() -> Second {
		            let router = Router()
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(router: router)
		            }
		            return Second(router: router, detailBuilder: detailBuilder)
		        }
		        let second: Second = __safeDI_second()
		        self.init(first: first, second: second)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesMidTheOuterLabel_whenACloserLeavesNilALabelTheFunctionItCallsTakes() async throws {
		// As above, but `Mid` receives the router only if available, as another type, so it is passed `nil`: its closer
		// still hands `Detail`'s function the `router` of the screen above the loop, so `Mid`'s function takes that router
		// as a parameter while building `Mid` with `nil`, as the path key's nested functions capture it.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let first: First", "@Instantiated let second: Second"]),
				seamFixtureType(named: "Router", isFinalClass: true, declarations: []),
				seamFixtureType(named: "First", isFinalClass: true, declarations: ["@Instantiated let router: Router", "@Instantiated let detailBuilder: Instantiator<Detail>"]),
				seamFixtureType(named: "Second", isFinalClass: true, declarations: ["@Instantiated let router: Router", "@Instantiated let detailBuilder: Instantiator<Detail>"]),
				seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Received let router: Router", "@Instantiated let midBuilder: Instantiator<Mid>"]),
				seamFixtureType(named: "Other", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Mid", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let router: Other?", "@Instantiated let detailBuilder: Instantiator<Detail>"]),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        func __safeDI_detailBuilder(router: Router) -> Detail {
		            let midBuilder = Instantiator<Mid> {
		                __safeDI_midBuilder(router: router)
		            }
		            return Detail(router: router, midBuilder: midBuilder)
		        }
		        func __safeDI_midBuilder(router: Router) -> Mid {
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(router: router)
		            }
		            return Mid(router: nil, detailBuilder: detailBuilder)
		        }
		        func __safeDI_first() -> First {
		            let router = Router()
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(router: router)
		            }
		            return First(router: router, detailBuilder: detailBuilder)
		        }
		        let first: First = __safeDI_first()
		        func __safeDI_second() -> Second {
		            let router = Router()
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(router: router)
		            }
		            return Second(router: router, detailBuilder: detailBuilder)
		        }
		        let second: Second = __safeDI_second()
		        self.init(first: first, second: second)
		    }
		}
		""")
	}

	private static func screensReceivingTheirParentsRouter(layerCount: Int) -> [String] {
		var files = [
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (0..<3).map { "@Instantiated let screen0x\($0)Builder: Instantiator<Screen0x\($0)>" }),
			seamFixtureType(named: "Router", isFinalClass: true, declarations: []),
		]
		for layer in 0..<layerCount {
			for position in 0..<3 {
				var declarations = ["@Instantiated let router\(layer): Router"]
				if layer > 0 {
					declarations.append("@Received let router\(layer - 1): Router")
				}
				if layer < layerCount - 1 {
					declarations += (0..<3).map { "@Instantiated let screen\(layer + 1)x\($0)Builder: Instantiator<Screen\(layer + 1)x\($0)>" }
				}
				files.append(seamFixtureType(named: "Screen\(layer)x\(position)", isFinalClass: true, declarations: declarations))
			}
		}
		return files
	}

	/// Layers of three screens beneath a root that opens the first layer's, each screen opening the three screens of the next
	/// layer through an `Instantiator`, and each screen of a layer after the first receiving the `Instantiator` of the screen
	/// of its parent's layer at its own position, which its grandparent declares.
	private static func screensReceivingTheirGrandparentsBuilder(layerCount: Int) -> [String] {
		var files = [
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (0..<3).map { "@Instantiated let screen0x\($0)Builder: Instantiator<Screen0x\($0)>" }),
		]
		for layer in 0..<layerCount {
			for position in 0..<3 {
				var declarations = [String]()
				if layer > 1 {
					declarations.append("@Received let screen\(layer - 1)x\(position)Builder: Instantiator<Screen\(layer - 1)x\(position)>")
				}
				if layer < layerCount - 1 {
					declarations += (0..<3).map { "@Instantiated let screen\(layer + 1)x\($0)Builder: Instantiator<Screen\(layer + 1)x\($0)>" }
				}
				files.append(seamFixtureType(named: "Screen\(layer)x\(position)", isFinalClass: true, declarations: declarations))
			}
		}
		return files
	}

	/// A root that declares `token: Secret` above a chain of `renameCount` types, each instantiating the next. The first
	/// renames `token` to `authToken: (any Auth1)?`, and each after it keeps the label and retypes it to `(any Auth<i>)?`,
	/// a protocol `Auth<i - 1>` refines.
	private static func typesRenamingTheRenameAboveThem(renameCount: Int) -> [String] {
		var files = [
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let token: Secret", "@Instantiated let link1: Link1"]),
			seamFixtureType(named: "Secret", isFinalClass: true, declarations: [], conformances: ", Auth1"),
		]
		for index in 1...renameCount {
			files.append("public protocol Auth\(index)\(index < renameCount ? ": Auth\(index + 1)" : "") {}")
			var declarations = [index == 1
				? "@Received(fulfilledByDependencyNamed: \"token\", ofType: Secret.self, onlyIfAvailable: true) let authToken: (any Auth1)?"
				: "@Received(fulfilledByDependencyNamed: \"authToken\", ofType: (any Auth\(index - 1))?.self, onlyIfAvailable: true) let authToken: (any Auth\(index))?"]
			if index < renameCount {
				declarations.append("@Instantiated let link\(index + 1): Link\(index + 1)")
			}
			files.append(seamFixtureType(named: "Link\(index)", isFinalClass: true, declarations: declarations))
		}
		return files
	}

	/// What a screen of `screensOpeningEachOther` does with the `Context` its root declares.
	private enum ContextRole: CaseIterable {
		case declares
		case receives
		case receivesIfAvailable
		case none
	}

	/// How many functions the initializer of `Root` declares, at any depth, in the code generated for `fixture`.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func functionCount(of fixture: [String]) async throws -> Int {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: fixture,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			// Other tests compile this code; the ones that call this function count what it declares.
			skipCompileVerification: true,
		)
		let rootCode = try #require(output.dependencyTreeFiles["Root+SafeDI.swift"])
		return rootCode.components(separatedBy: "func \(ReservedName.builderFunctionNamePrefix)").count - 1
	}

	/// Screens that each forward an `id`, receive the root's `Service`, take a `Context` in `roles`' way and open the
	/// screens `targets` names through an `Instantiator`, beneath a root that declares both and opens the first screen.
	private static func screensOpeningEachOther(roles: [ContextRole], targets: [[Int]]) -> [String] {
		var files = [
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let service: Service", "@Instantiated let context: Context", "@Instantiated let screen0Builder: Instantiator<Screen0>"]),
			seamFixtureType(named: "Service", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Context", isFinalClass: true, declarations: []),
		]
		for (screen, role) in roles.enumerated() {
			var declarations = ["@Forwarded let id: String", "@Received let service: Service"]
			switch role {
			case .declares:
				declarations.append("@Instantiated let context: Context")
			case .receives:
				declarations.append("@Received let context: Context")
			case .receivesIfAvailable:
				declarations.append("@Received(onlyIfAvailable: true) let context: Context?")
			case .none:
				break
			}
			declarations += targets[screen].map { "@Instantiated let screen\($0)Builder: Instantiator<Screen\($0)>" }
			files.append(seamFixtureType(named: "Screen\(screen)", isFinalClass: true, declarations: declarations))
		}
		return files
	}

	/// `screenCount` screens beneath one root that declares the `Service`, a lazily instantiated `Leaf` and a reader of
	/// `service` renamed, and opens the first screen: each screen forwards an `id`, receives the `Service` and opens the
	/// screens one, three and seven after it through an `Instantiator`; every fourth declares a lazy `leaf` of its own,
	/// every fourth after the second a value of it, and the rest receive `leaf` only if available.
	private static func screensReadingLazyLeaf(screenCount: Int) -> [String] {
		var files = [
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let service: Service", "@Instantiated let leaf: LazilyInstantiated<Leaf>", "@Instantiated let screen0Builder: Instantiator<Screen0>", "@Instantiated let renamedReaderBuilder: Instantiator<RenamedReader>"]),
			seamFixtureType(named: "Service", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Leaf", isFinalClass: true, declarations: []),
			seamFixtureType(named: "RenamedReader", isFinalClass: true, declarations: [#"@Received(fulfilledByDependencyNamed: "service", ofType: Service.self) let currentService: Service"#]),
		]
		for screen in 0..<screenCount {
			var declarations = ["@Forwarded let id: String", "@Received let service: Service"]
			switch screen % 4 {
			case 0:
				declarations.append("@Instantiated let leaf: LazilyInstantiated<Leaf>")
			case 2:
				declarations.append("@Instantiated let leaf: Leaf")
			default:
				declarations.append("@Received(onlyIfAvailable: true) let leaf: Leaf?")
			}
			declarations += [1, 3, 7].map { "@Instantiated let screen\(($0 + screen) % screenCount)Builder: Instantiator<Screen\(($0 + screen) % screenCount)>" }
			files.append(seamFixtureType(named: "Screen\(screen)", isFinalClass: true, declarations: declarations))
		}
		return files
	}

	/// `rootCount` roots that each declare the `Service`, a lazily instantiated `Leaf` and a reader of `service` renamed,
	/// and open the first of the eight screens `screensReadingLazyLeaf(screenCount:)` declares beneath its own root.
	private static func rootsOpeningScreens(rootCount: Int) -> [String] {
		var files = Array(screensReadingLazyLeaf(screenCount: 8).dropFirst())
		for root in 0..<rootCount {
			files.append(seamFixtureType(named: "Root\(root)", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let service: Service", "@Instantiated let leaf: LazilyInstantiated<Leaf>", "@Instantiated let screen0Builder: Instantiator<Screen0>", "@Instantiated let renamedReaderBuilder: Instantiator<RenamedReader>"]))
		}
		return files
	}

	/// `layerCount` layers of four screens beneath a root and a home that opens the first: each screen forwards an `id`,
	/// receives the root's `Service`, instantiates a model of its own and opens the three screens of the next layer but
	/// the one at its own position through an `Instantiator`. The last layer's models instantiate an `Api` the root's
	/// module fulfills.
	private static func screensOpeningTheNextLayer(layerCount: Int) -> [String] {
		var files = [
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let service: Service", "@Instantiated let home: Home"]),
			seamFixtureType(named: "Service", isFinalClass: true, declarations: []) + "\npublic protocol Api {}",
			seamFixtureType(named: "Home", isFinalClass: true, declarations: (0..<4).map { "@Instantiated let screen\($0)Builder: Instantiator<Screen\($0)>" }),
			seamFixtureType(named: "LiveApi", isFinalClass: true, declarations: ["@Received let id: Int", "@Received let service: Service"], conformances: ", Api")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Api.self])\n"),
		]
		for screen in 0..<(layerCount * 4) {
			let layer = screen / 4
			let opened = layer < layerCount - 1 ? (0..<4).filter { $0 != screen % 4 }.map { (layer + 1) * 4 + $0 } : []
			files.append(seamFixtureType(
				named: "Screen\(screen)",
				isFinalClass: true,
				declarations: ["@Forwarded let id: Int", "@Received let service: Service", "@Instantiated let model\(screen): Model\(screen)"]
					+ opened.map { "@Instantiated let screen\($0)Builder: Instantiator<Screen\($0)>" },
			))
			files.append(seamFixtureType(
				named: "Model\(screen)",
				isFinalClass: true,
				declarations: ["@Received let id: Int", "@Received let service: Service"] + (opened.isEmpty ? ["@Instantiated let api: any Api"] : []),
			))
		}
		return files
	}

	/// `chainLength` types, each with `generateMock: true` and an `Instantiator` of the next, beneath a root; the last
	/// builds a loop whose `Opener` declares a lazily instantiated `leaf`, whose `Reader` builds an `Inner` through a
	/// `SendableInstantiator`, and whose `Inner` receives `leaf` only if available.
	private static func mockedChainAboveSendableLazyLoop(chainLength: Int) -> [String] {
		var files = [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(link0Builder: Instantiator<Link0>) { self.link0Builder = link0Builder }
			    @Instantiated public let link0Builder: Instantiator<Link0>
			}

			@Instantiable
			public final class Hub: Instantiable {
			    public init(readerBuilder: Instantiator<Reader>) { self.readerBuilder = readerBuilder }
			    @Instantiated public let readerBuilder: Instantiator<Reader>
			}

			@Instantiable
			public final class Reader: Instantiable {
			    public init(openerBuilder: Instantiator<Opener>, innerBuilder: SendableInstantiator<Inner>) { self.openerBuilder = openerBuilder; self.innerBuilder = innerBuilder }
			    @Instantiated public let openerBuilder: Instantiator<Opener>
			    @Instantiated public let innerBuilder: SendableInstantiator<Inner>
			}

			@Instantiable
			public final class Inner: Instantiable {
			    public init(leaf: Leaf?) { self.leaf = leaf }
			    @Received(onlyIfAvailable: true) public let leaf: Leaf?
			}

			@Instantiable
			public final class Opener: Instantiable {
			    public init(hub: Hub, leaf: LazilyInstantiated<Leaf>) { self.hub = hub; self.leaf = leaf }
			    @Instantiated public let hub: Hub
			    @Instantiated public let leaf: LazilyInstantiated<Leaf>
			}

			@Instantiable
			public final class Leaf: Instantiable, Sendable {
			    public init() {}
			}
			""",
		]
		for link in 0..<chainLength {
			let next = link + 1 < chainLength ? "link\(link + 1)Builder: Instantiator<Link\(link + 1)>" : "hub: Hub"
			let property = link + 1 < chainLength ? "@Instantiated public let link\(link + 1)Builder: Instantiator<Link\(link + 1)>" : "@Instantiated public let hub: Hub"
			let assignment = link + 1 < chainLength ? "self.link\(link + 1)Builder = link\(link + 1)Builder" : "self.hub = hub"
			files.append("""
			@Instantiable(generateMock: true)
			public final class Link\(link): Instantiable {
			    public init(\(next)) { \(assignment) }
			    \(property)
			}
			""")
		}
		return files
	}
}
