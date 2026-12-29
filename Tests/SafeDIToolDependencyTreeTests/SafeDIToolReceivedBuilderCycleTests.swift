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

/// A type can receive an instantiator declared above it even when that instantiator builds the receiver or a type
/// above it: builders of one scope whose trees receive one another form a loop, which is accepted when every property
/// on it is an instantiator. Each builder function on a loop starts by wrapping again the functions of the members its
/// tree receives, so each receiver gets an instantiator of its own and a tree released by its owner is freed. A loop
/// with a property on it that is not an instantiator stays an error.
struct SafeDIToolReceivedBuilderCycleTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests – Builders that receive each other

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsEachOtherBuilderInsideEachFunction_whenTwoRootBuildersReceiveEachOther() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("A", "@Received let bBuilder: Instantiator<B>"),
			Self.type("B", "@Received let aBuilder: Instantiator<A>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_bBuilder(aBuilder: Instantiator<A>) -> B {
			            B(aBuilder: aBuilder)
			        }
			        func __safeDI_aBuilder(bBuilder: Instantiator<B>) -> A {
			            A(bBuilder: bBuilder)
			        }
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
			        self.init(aBuilder: aBuilder, bBuilder: bBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsTheNextBuilderInsideEachFunction_whenThreeRootBuildersReceiveOneAnotherInARing() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>", "@Instantiated let cBuilder: Instantiator<C>"),
			Self.type("A", "@Received let bBuilder: Instantiator<B>"),
			Self.type("B", "@Received let cBuilder: Instantiator<C>"),
			Self.type("C", "@Received let aBuilder: Instantiator<A>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_bBuilder(cBuilder: Instantiator<C>) -> B {
			            B(cBuilder: cBuilder)
			        }
			        func __safeDI_cBuilder(aBuilder: Instantiator<A>) -> C {
			            C(aBuilder: aBuilder)
			        }
			        func __safeDI_aBuilder(bBuilder: Instantiator<B>) -> A {
			            A(bBuilder: bBuilder)
			        }
			        func __safeDI_make_aBuilder() -> Instantiator<A> {
			            Instantiator<A> {
			                __safeDI_aBuilder(bBuilder: __safeDI_make_bBuilder())
			            }
			        }
			        func __safeDI_make_bBuilder() -> Instantiator<B> {
			            Instantiator<B> {
			                __safeDI_bBuilder(cBuilder: __safeDI_make_cBuilder())
			            }
			        }
			        func __safeDI_make_cBuilder() -> Instantiator<C> {
			            Instantiator<C> {
			                __safeDI_cBuilder(aBuilder: __safeDI_make_aBuilder())
			            }
			        }
			        let aBuilder = __safeDI_make_aBuilder()
			        let bBuilder = __safeDI_make_bBuilder()
			        let cBuilder = __safeDI_make_cBuilder()
			        self.init(aBuilder: aBuilder, bBuilder: bBuilder, cBuilder: cBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachMembersMakeFunctionTheValueItsBuildHolds_whenLoopIsBuiltInPlainAndSendableBuildsOfOneType() async throws {
		// `Holder` is built by value and in a `@Sendable` builder, each building its own `tag`, and its `Flow` holds a loop of
		// builders whose member `B` receives `tag`. Each member's `__safeDI_make_` function, declared in
		// the `Flow` function that binds the loop, passes the `tag` that function takes, so each build's loop reads that
		// build's `tag`.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let holder: Holder", "@Instantiated let holderBuilder: SendableInstantiator<Holder>"),
			Self.type("Holder", "@Instantiated let tag: Tag", "@Instantiated let pingBuilder: Instantiator<Ping>", "@Instantiated let flow: Flow", conformances: ", @unchecked Sendable"),
			Self.type("Tag", [], conformances: ", Sendable"),
			Self.type("Flow", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("A", "@Received let bBuilder: Instantiator<B>"),
			Self.type("B", "@Received let aBuilder: Instantiator<A>", "@Received let tag: Tag"),
			Self.type("Ping", "@Instantiated let againBuilder: SendableInstantiator<Holder>", conformances: ", @unchecked Sendable"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_pingBuilder() -> Ping {
			            let againBuilder = SendableInstantiator<Holder>(__safeDI_againBuilder)
			            return Ping(againBuilder: againBuilder)
			        }
			        @Sendable nonisolated func __safeDI_againBuilder() -> Holder {
			            let tag = Tag()
			            let pingBuilder = Instantiator<Ping>(__safeDI_pingBuilder_)
			            let flow: Flow = __safeDI_flow(tag: tag)
			            return Holder(tag: tag, pingBuilder: pingBuilder, flow: flow)
			        }
			        @Sendable nonisolated func __safeDI_pingBuilder_() -> Ping {
			            let againBuilder = SendableInstantiator<Holder>(__safeDI_againBuilder)
			            return Ping(againBuilder: againBuilder)
			        }
			        @Sendable nonisolated func __safeDI_flow(tag: Tag) -> Flow {
			            func __safeDI_make_aBuilder() -> Instantiator<A> {
			                Instantiator<A> {
			                    __safeDI_aBuilder(bBuilder: __safeDI_make_bBuilder())
			                }
			            }
			            func __safeDI_make_bBuilder() -> Instantiator<B> {
			                Instantiator<B> {
			                    __safeDI_bBuilder(aBuilder: __safeDI_make_aBuilder(), tag: tag)
			                }
			            }
			            let aBuilder = __safeDI_make_aBuilder()
			            let bBuilder = __safeDI_make_bBuilder()
			            return Flow(aBuilder: aBuilder, bBuilder: bBuilder)
			        }
			        @Sendable nonisolated func __safeDI_aBuilder(bBuilder: Instantiator<B>) -> A {
			            A(bBuilder: bBuilder)
			        }
			        @Sendable nonisolated func __safeDI_bBuilder(aBuilder: Instantiator<A>, tag: Tag) -> B {
			            B(aBuilder: aBuilder, tag: tag)
			        }
			        func __safeDI_flow_(tag: Tag) -> Flow {
			            func __safeDI_make_aBuilder_() -> Instantiator<A> {
			                Instantiator<A> {
			                    __safeDI_aBuilder_(bBuilder: __safeDI_make_bBuilder_())
			                }
			            }
			            func __safeDI_make_bBuilder_() -> Instantiator<B> {
			                Instantiator<B> {
			                    __safeDI_bBuilder_(aBuilder: __safeDI_make_aBuilder_(), tag: tag)
			                }
			            }
			            let aBuilder = __safeDI_make_aBuilder_()
			            let bBuilder = __safeDI_make_bBuilder_()
			            return Flow(aBuilder: aBuilder, bBuilder: bBuilder)
			        }
			        func __safeDI_aBuilder_(bBuilder: Instantiator<B>) -> A {
			            A(bBuilder: bBuilder)
			        }
			        func __safeDI_bBuilder_(aBuilder: Instantiator<A>, tag: Tag) -> B {
			            B(aBuilder: aBuilder, tag: tag)
			        }
			        func __safeDI_holder() -> Holder {
			            let tag = Tag()
			            let pingBuilder = Instantiator<Ping>(__safeDI_pingBuilder)
			            let flow: Flow = __safeDI_flow_(tag: tag)
			            return Holder(tag: tag, pingBuilder: pingBuilder, flow: flow)
			        }
			        let holder: Holder = __safeDI_holder()
			        let holderBuilder = SendableInstantiator<Holder>(__safeDI_againBuilder)
			        self.init(holder: holder, holderBuilder: holderBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheLoopsMakeFunctionsTheirOwnersValue_whenTheMemberBuildsTheLoopsOwnerAgainWithAValueOfItsOwn() async throws {
		// `Middle` holds a loop of builders, `Profile` and `Followers`, and `Profile` builds a `Middle` again beside a `token`
		// of its own, so the loop is built twice and its `Followers` read a `token` each build binds apart: the root's in
		// the root's `Middle`, the `Profile`'s own in the `Middle` each `Profile` builds. The one `Middle`
		// function takes the `token` from its caller, and the functions in it that make the loop's builders pass it on. Each `Followers` reads the `token` 2.4.5's reads. Where
		// the spelling differs from 2.4.5's: 2.4.5 writes `Middle` and its loop twice, the inner one inside the `Profile`
		// function, whose `token` it captures; here each type has one function in the root's body, and takes the `token` as a
		// parameter.
		let output = try await executeSafeDIToolTest(swiftFileContent: Self.loopBuiltAgainBesideAValueOfItsOwn(middleReceivesToken: false), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let token = Token()
			        func __safeDI_middle(token: Token) -> Middle {
			            func __safeDI_make_profileBuilder() -> Instantiator<Profile> {
			                Instantiator<Profile> {
			                    __safeDI_profileBuilder(followersBuilder: __safeDI_make_followersBuilder())
			                }
			            }
			            func __safeDI_make_followersBuilder() -> Instantiator<Followers> {
			                Instantiator<Followers> {
			                    __safeDI_followersBuilder(profileBuilder: __safeDI_make_profileBuilder(), token: token)
			                }
			            }
			            let profileBuilder = __safeDI_make_profileBuilder()
			            let followersBuilder = __safeDI_make_followersBuilder()
			            return Middle(profileBuilder: profileBuilder, followersBuilder: followersBuilder)
			        }
			        func __safeDI_profileBuilder(followersBuilder: Instantiator<Followers>) -> Profile {
			            let token = Token()
			            let middleBuilder = Instantiator<Middle> {
			                __safeDI_middle(token: token)
			            }
			            return Profile(followersBuilder: followersBuilder, token: token, middleBuilder: middleBuilder)
			        }
			        func __safeDI_followersBuilder(profileBuilder: Instantiator<Profile>, token: Token) -> Followers {
			            Followers(profileBuilder: profileBuilder, token: token)
			        }
			        let middle: Middle = __safeDI_middle(token: token)
			        self.init(middle: middle, token: token)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheLoopsMakeFunctionsTheirOwnersValue_whenTheLoopsOwnerReceivesTheValueTheMemberBuildsAgain() async throws {
		// As above, with `Middle` receiving `token` too: the root's `Middle` reads the root's, and each `Middle` a `Profile`
		// builds reads that `Profile`'s, as 2.4.5's do.
		let output = try await executeSafeDIToolTest(swiftFileContent: Self.loopBuiltAgainBesideAValueOfItsOwn(middleReceivesToken: true), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let token = Token()
			        func __safeDI_middle(token: Token) -> Middle {
			            func __safeDI_make_profileBuilder() -> Instantiator<Profile> {
			                Instantiator<Profile> {
			                    __safeDI_profileBuilder(followersBuilder: __safeDI_make_followersBuilder())
			                }
			            }
			            func __safeDI_make_followersBuilder() -> Instantiator<Followers> {
			                Instantiator<Followers> {
			                    __safeDI_followersBuilder(profileBuilder: __safeDI_make_profileBuilder(), token: token)
			                }
			            }
			            let profileBuilder = __safeDI_make_profileBuilder()
			            let followersBuilder = __safeDI_make_followersBuilder()
			            return Middle(profileBuilder: profileBuilder, followersBuilder: followersBuilder, token: token)
			        }
			        func __safeDI_profileBuilder(followersBuilder: Instantiator<Followers>) -> Profile {
			            let token = Token()
			            let middleBuilder = Instantiator<Middle> {
			                __safeDI_middle(token: token)
			            }
			            return Profile(followersBuilder: followersBuilder, token: token, middleBuilder: middleBuilder)
			        }
			        func __safeDI_followersBuilder(profileBuilder: Instantiator<Profile>, token: Token) -> Followers {
			            Followers(profileBuilder: profileBuilder, token: token)
			        }
			        let middle: Middle = __safeDI_middle(token: token)
			        self.init(middle: middle, token: token)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsMembersValueOfTheirOwnBuild_whenAMateReceivesAValueTheLoopsOwnerBuildsAgain() async throws {
		// `Board` holds a loop of builders, `Tile` and `Tray`, beside a `marker` of its own, which `Tray` receives, and `Tray`
		// builds a `Board` again, so the loop and the `marker` are built twice. Each build's `Tile` makes its `Tray` again
		// through the `__safeDI_make_trayBuilder` function that build declares, which passes that build's `marker`: the `Tray`
		// a `Tile` of the inner `Board` makes reads the inner `Board`'s `marker`, as 2.4.5's does.
		let output = try await executeSafeDIToolTest(swiftFileContent: Self.loopBuiltAgainByAMateBesideTheOwnersValue(trayReceivesMarker: true), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_board() -> Board {
			            let marker = Marker()
			            func __safeDI_make_tileBuilder() -> Instantiator<Tile> {
			                Instantiator<Tile> {
			                    __safeDI_tileBuilder(trayBuilder: __safeDI_make_trayBuilder())
			                }
			            }
			            func __safeDI_make_trayBuilder() -> Instantiator<Tray> {
			                Instantiator<Tray> {
			                    __safeDI_trayBuilder(tileBuilder: __safeDI_make_tileBuilder(), marker: marker)
			                }
			            }
			            let tileBuilder = __safeDI_make_tileBuilder()
			            let trayBuilder = __safeDI_make_trayBuilder()
			            return Board(tileBuilder: tileBuilder, marker: marker, trayBuilder: trayBuilder)
			        }
			        func __safeDI_trayBuilder(tileBuilder: Instantiator<Tile>, marker: Marker) -> Tray {
			            let boardBuilder = Instantiator<Board>(__safeDI_board)
			            return Tray(tileBuilder: tileBuilder, boardBuilder: boardBuilder, marker: marker)
			        }
			        func __safeDI_tileBuilder(trayBuilder: Instantiator<Tray>) -> Tile {
			            Tile(trayBuilder: trayBuilder)
			        }
			        let board: Board = __safeDI_board()
			        self.init(board: board)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresLoopsFunctionsInsideTheirOwner_whenNoMateReceivesAValueTheLoopsOwnerBuildsAgain() async throws {
		// As above, without `Tray` receiving `marker`: the make functions stay inside `Board`'s function, and the functions of
		// `Tray` and `Tile` are declared once, in the root's body.
		let output = try await executeSafeDIToolTest(swiftFileContent: Self.loopBuiltAgainByAMateBesideTheOwnersValue(trayReceivesMarker: false), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_board() -> Board {
			            func __safeDI_make_tileBuilder() -> Instantiator<Tile> {
			                Instantiator<Tile> {
			                    __safeDI_tileBuilder(trayBuilder: __safeDI_make_trayBuilder())
			                }
			            }
			            func __safeDI_make_trayBuilder() -> Instantiator<Tray> {
			                Instantiator<Tray> {
			                    __safeDI_trayBuilder(tileBuilder: __safeDI_make_tileBuilder())
			                }
			            }
			            let tileBuilder = __safeDI_make_tileBuilder()
			            let trayBuilder = __safeDI_make_trayBuilder()
			            let marker = Marker()
			            return Board(tileBuilder: tileBuilder, marker: marker, trayBuilder: trayBuilder)
			        }
			        func __safeDI_trayBuilder(tileBuilder: Instantiator<Tile>) -> Tray {
			            let boardBuilder = Instantiator<Board>(__safeDI_board)
			            return Tray(tileBuilder: tileBuilder, boardBuilder: boardBuilder)
			        }
			        func __safeDI_tileBuilder(trayBuilder: Instantiator<Tray>) -> Tile {
			            Tile(trayBuilder: trayBuilder)
			        }
			        let board: Board = __safeDI_board()
			        self.init(board: board)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsBuilderInsideItsOwnFunction_whenTypeReceivesBuilderThatBuildsIt() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let nodeBuilder: Instantiator<Node>"),
			Self.type("Node", "@Received let nodeBuilder: Instantiator<Node>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_nodeBuilder(nodeBuilder: Instantiator<Node>) -> Node {
			            Node(nodeBuilder: nodeBuilder)
			        }
			        func __safeDI_make_nodeBuilder() -> Instantiator<Node> {
			            Instantiator<Node> {
			                __safeDI_nodeBuilder(nodeBuilder: __safeDI_make_nodeBuilder())
			            }
			        }
			        let nodeBuilder = __safeDI_make_nodeBuilder()
			        self.init(nodeBuilder: nodeBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsBuildersInTheOrderTheBodyFirstReceivesThem_whenTwoChildrenBuildOneTypeThatReceivesALaterMember() async throws {
		// `A`'s body first receives `cBuilder`, in the `Shared` its first child builds, then `bBuilder`, in its second child,
		// which builds `Shared` again: the function rebinds them in that order, which neither their labels nor the root's
		// declaration order give.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>", "@Instantiated let cBuilder: Instantiator<C>"),
			Self.type("A", "@Instantiated let left: Left", "@Instantiated let right: Right"),
			Self.type("Left", "@Instantiated let shared: Shared"),
			Self.type("Right", "@Received let bBuilder: Instantiator<B>", "@Instantiated let shared: Shared"),
			Self.type("Shared", "@Received let cBuilder: Instantiator<C>"),
			Self.type("B", "@Received let aBuilder: Instantiator<A>"),
			Self.type("C", "@Received let aBuilder: Instantiator<A>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_left(cBuilder: Instantiator<C>) -> Left {
			            let shared = Shared(cBuilder: cBuilder)
			            return Left(shared: shared)
			        }
			        func __safeDI_right(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>) -> Right {
			            let shared = Shared(cBuilder: cBuilder)
			            return Right(bBuilder: bBuilder, shared: shared)
			        }
			        func __safeDI_bBuilder(aBuilder: Instantiator<A>) -> B {
			            B(aBuilder: aBuilder)
			        }
			        func __safeDI_cBuilder(aBuilder: Instantiator<A>) -> C {
			            C(aBuilder: aBuilder)
			        }
			        func __safeDI_aBuilder(cBuilder: Instantiator<C>, bBuilder: Instantiator<B>) -> A {
			            let left: Left = __safeDI_left(cBuilder: cBuilder)
			            let right: Right = __safeDI_right(bBuilder: bBuilder, cBuilder: cBuilder)
			            return A(left: left, right: right)
			        }
			        func __safeDI_make_aBuilder() -> Instantiator<A> {
			            Instantiator<A> {
			                __safeDI_aBuilder(cBuilder: __safeDI_make_cBuilder(), bBuilder: __safeDI_make_bBuilder())
			            }
			        }
			        func __safeDI_make_bBuilder() -> Instantiator<B> {
			            Instantiator<B> {
			                __safeDI_bBuilder(aBuilder: __safeDI_make_aBuilder())
			            }
			        }
			        func __safeDI_make_cBuilder() -> Instantiator<C> {
			            Instantiator<C> {
			                __safeDI_cBuilder(aBuilder: __safeDI_make_aBuilder())
			            }
			        }
			        let aBuilder = __safeDI_make_aBuilder()
			        let bBuilder = __safeDI_make_bBuilder()
			        let cBuilder = __safeDI_make_cBuilder()
			        self.init(aBuilder: aBuilder, bBuilder: bBuilder, cBuilder: cBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsBuilderInsideItsOwnFunction_whenConstantInsideItsTreeReceivesIt() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let aBuilder: Instantiator<A>"),
			Self.type("A", "@Instantiated let b: B"),
			Self.type("B", "@Received let aBuilder: Instantiator<A>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_aBuilder(aBuilder: Instantiator<A>) -> A {
			            let b = B(aBuilder: aBuilder)
			            return A(b: b)
			        }
			        func __safeDI_make_aBuilder() -> Instantiator<A> {
			            Instantiator<A> {
			                __safeDI_aBuilder(aBuilder: __safeDI_make_aBuilder())
			            }
			        }
			        let aBuilder = __safeDI_make_aBuilder()
			        self.init(aBuilder: aBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsBuilderInsideItsOwnFunction_whenLazilyInstantiatedValueInsideItsTreeReceivesIt() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let aBuilder: Instantiator<A>"),
			Self.type("A", "@Instantiated let b: LazilyInstantiated<B>"),
			Self.type("B", "@Received let aBuilder: Instantiator<A>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_b(aBuilder: Instantiator<A>) -> B {
			            B(aBuilder: aBuilder)
			        }
			        func __safeDI_aBuilder(aBuilder: Instantiator<A>) -> A {
			            let b = LazilyInstantiated<B> {
			                __safeDI_b(aBuilder: aBuilder)
			            }
			            return A(b: b)
			        }
			        func __safeDI_make_aBuilder() -> Instantiator<A> {
			            Instantiator<A> {
			                __safeDI_aBuilder(aBuilder: __safeDI_make_aBuilder())
			            }
			        }
			        let aBuilder = __safeDI_make_aBuilder()
			        self.init(aBuilder: aBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsRouterBuilderInsideItsFunction_whenScreensTheRouterInstantiatesReceiveIt() async throws {
		// The adopter's router: the router instantiates the screens' builders, and each screen receives `routerBuilder`, under a nested builder.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			public protocol Router: AnyObject {
			    func open(_ name: String, id: Int) -> Screen
			}

			open class Screen {
			    public init() {}
			}

			@Instantiable
			public final class Service: Instantiable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public final class Home: Screen, Instantiable {
			    public init(id: Int, service: Service, routerBuilder: ErasedInstantiator<(), any Router>) {
			        self.id = id
			        self.service = service
			        self.routerBuilder = routerBuilder
			        super.init()
			    }

			    @Forwarded let id: Int
			    @Received let service: Service
			    @Received let routerBuilder: ErasedInstantiator<(), any Router>
			}
			""",
			"""
			@Instantiable
			public final class Detail: Screen, Instantiable {
			    public init(id: Int, service: Service, routerBuilder: ErasedInstantiator<(), any Router>) {
			        self.id = id
			        self.service = service
			        self.routerBuilder = routerBuilder
			        super.init()
			    }

			    @Forwarded let id: Int
			    @Received let service: Service
			    @Received let routerBuilder: ErasedInstantiator<(), any Router>
			}
			""",
			"""
			@Instantiable(fulfillingAdditionalTypes: [Router.self])
			public final class OwningRouter: Router, Instantiable {
			    public init(service: Service, homeBuilder: ErasedInstantiator<Int, Screen>, detailBuilder: ErasedInstantiator<Int, Screen>) {
			        self.service = service
			        self.homeBuilder = homeBuilder
			        self.detailBuilder = detailBuilder
			    }

			    public func open(_ name: String, id: Int) -> Screen {
			        name == "home" ? homeBuilder.instantiate(id) : detailBuilder.instantiate(id)
			    }

			    @Received let service: Service
			    @Instantiated(fulfilledByType: "Home") let homeBuilder: ErasedInstantiator<Int, Screen>
			    @Instantiated(fulfilledByType: "Detail") let detailBuilder: ErasedInstantiator<Int, Screen>
			}
			""",
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(service: Service, routerBuilder: ErasedInstantiator<(), any Router>) {
			        self.service = service
			        self.routerBuilder = routerBuilder
			    }

			    @Instantiated let service: Service
			    @Instantiated(fulfilledByType: "OwningRouter") let routerBuilder: ErasedInstantiator<(), any Router>
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let service = Service()
			        func __safeDI_homeBuilder(id: Int, routerBuilder: ErasedInstantiator<(), any Router>) -> Home {
			            Home(id: id, service: service, routerBuilder: routerBuilder)
			        }
			        func __safeDI_detailBuilder(id: Int, routerBuilder: ErasedInstantiator<(), any Router>) -> Detail {
			            Detail(id: id, service: service, routerBuilder: routerBuilder)
			        }
			        func __safeDI_routerBuilder(routerBuilder: ErasedInstantiator<(), any Router>) -> OwningRouter {
			            let homeBuilder = ErasedInstantiator<Int, Screen> {
			                __safeDI_homeBuilder(id: $0, routerBuilder: routerBuilder)
			            }
			            let detailBuilder = ErasedInstantiator<Int, Screen> {
			                __safeDI_detailBuilder(id: $0, routerBuilder: routerBuilder)
			            }
			            return OwningRouter(service: service, homeBuilder: homeBuilder, detailBuilder: detailBuilder)
			        }
			        func __safeDI_make_routerBuilder() -> ErasedInstantiator<(), any Router> {
			            ErasedInstantiator<(), any Router> {
			                __safeDI_routerBuilder(routerBuilder: __safeDI_make_routerBuilder())
			            }
			        }
			        let routerBuilder = __safeDI_make_routerBuilder()
			        self.init(service: service, routerBuilder: routerBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsRouterBuilderInsideEachScreenFunction_whenRouterReceivesTheScreensBuilders() async throws {
		// The adopter's router in its other spelling: the root declares the screens' builders and the router's, and the router receives the screens' builders.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			public protocol Router: AnyObject {
			    func open(_ name: String, id: Int) -> Screen
			}

			open class Screen {
			    public init() {}
			}

			@Instantiable
			public final class Service: Instantiable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public final class Home: Screen, Instantiable {
			    public init(id: Int, service: Service, routerBuilder: ErasedInstantiator<(), any Router>) {
			        self.id = id
			        self.service = service
			        self.routerBuilder = routerBuilder
			        super.init()
			    }

			    @Forwarded let id: Int
			    @Received let service: Service
			    @Received let routerBuilder: ErasedInstantiator<(), any Router>
			}
			""",
			"""
			@Instantiable
			public final class Detail: Screen, Instantiable {
			    public init(id: Int, service: Service, routerBuilder: ErasedInstantiator<(), any Router>) {
			        self.id = id
			        self.service = service
			        self.routerBuilder = routerBuilder
			        super.init()
			    }

			    @Forwarded let id: Int
			    @Received let service: Service
			    @Received let routerBuilder: ErasedInstantiator<(), any Router>
			}
			""",
			"""
			@Instantiable(fulfillingAdditionalTypes: [Router.self])
			public final class ReceivingRouter: Router, Instantiable {
			    public init(homeBuilder: ErasedInstantiator<Int, Screen>, detailBuilder: ErasedInstantiator<Int, Screen>) {
			        self.homeBuilder = homeBuilder
			        self.detailBuilder = detailBuilder
			    }

			    public func open(_ name: String, id: Int) -> Screen {
			        name == "home" ? homeBuilder.instantiate(id) : detailBuilder.instantiate(id)
			    }

			    @Received let homeBuilder: ErasedInstantiator<Int, Screen>
			    @Received let detailBuilder: ErasedInstantiator<Int, Screen>
			}
			""",
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(service: Service, routerBuilder: ErasedInstantiator<(), any Router>, homeBuilder: ErasedInstantiator<Int, Screen>, detailBuilder: ErasedInstantiator<Int, Screen>) {
			        self.service = service
			        self.routerBuilder = routerBuilder
			        self.homeBuilder = homeBuilder
			        self.detailBuilder = detailBuilder
			    }

			    @Instantiated let service: Service
			    @Instantiated(fulfilledByType: "ReceivingRouter") let routerBuilder: ErasedInstantiator<(), any Router>
			    @Instantiated(fulfilledByType: "Home") let homeBuilder: ErasedInstantiator<Int, Screen>
			    @Instantiated(fulfilledByType: "Detail") let detailBuilder: ErasedInstantiator<Int, Screen>
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let service = Service()
			        func __safeDI_homeBuilder(id: Int, routerBuilder: ErasedInstantiator<(), any Router>) -> Home {
			            Home(id: id, service: service, routerBuilder: routerBuilder)
			        }
			        func __safeDI_detailBuilder(id: Int, routerBuilder: ErasedInstantiator<(), any Router>) -> Detail {
			            Detail(id: id, service: service, routerBuilder: routerBuilder)
			        }
			        func __safeDI_routerBuilder(homeBuilder: ErasedInstantiator<Int, Screen>, detailBuilder: ErasedInstantiator<Int, Screen>) -> ReceivingRouter {
			            ReceivingRouter(homeBuilder: homeBuilder, detailBuilder: detailBuilder)
			        }
			        func __safeDI_make_routerBuilder() -> ErasedInstantiator<(), any Router> {
			            ErasedInstantiator<(), any Router> {
			                __safeDI_routerBuilder(homeBuilder: __safeDI_make_homeBuilder(), detailBuilder: __safeDI_make_detailBuilder())
			            }
			        }
			        func __safeDI_make_homeBuilder() -> ErasedInstantiator<Int, Screen> {
			            ErasedInstantiator<Int, Screen> {
			                __safeDI_homeBuilder(id: $0, routerBuilder: __safeDI_make_routerBuilder())
			            }
			        }
			        func __safeDI_make_detailBuilder() -> ErasedInstantiator<Int, Screen> {
			            ErasedInstantiator<Int, Screen> {
			                __safeDI_detailBuilder(id: $0, routerBuilder: __safeDI_make_routerBuilder())
			            }
			        }
			        let routerBuilder = __safeDI_make_routerBuilder()
			        let homeBuilder = __safeDI_make_homeBuilder()
			        let detailBuilder = __safeDI_make_detailBuilder()
			        self.init(service: service, routerBuilder: routerBuilder, homeBuilder: homeBuilder, detailBuilder: detailBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsErasingWrapperAsDeclared_whenBuilderErasedToConcreteExistentialIsOnLoop() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated(fulfilledByType: \"A\", erasedToConcreteExistential: true) let aBuilder: ErasedInstantiator<(), AnyScreen>", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("A", "@Received let bBuilder: Instantiator<B>", conformances: ", Screen"),
			Self.type("B", "@Received let aBuilder: ErasedInstantiator<(), AnyScreen>"),
			"""
			public protocol Screen {}

			public struct AnyScreen {
			    public init(_ screen: some Screen) {}
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_bBuilder(aBuilder: ErasedInstantiator<(), AnyScreen>) -> B {
			            B(aBuilder: aBuilder)
			        }
			        func __safeDI_aBuilder(bBuilder: Instantiator<B>) -> A {
			            A(bBuilder: bBuilder)
			        }
			        func __safeDI_make_aBuilder() -> ErasedInstantiator<(), AnyScreen> {
			            ErasedInstantiator<(), AnyScreen> {
			                AnyScreen(__safeDI_aBuilder(bBuilder: __safeDI_make_bBuilder()))
			            }
			        }
			        func __safeDI_make_bBuilder() -> Instantiator<B> {
			            Instantiator<B> {
			                __safeDI_bBuilder(aBuilder: __safeDI_make_aBuilder())
			            }
			        }
			        let aBuilder = __safeDI_make_aBuilder()
			        let bBuilder = __safeDI_make_bBuilder()
			        self.init(aBuilder: aBuilder, bBuilder: bBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsLoopOfNestedScope_whenLoopIsDeclaredBelowRootAndReceivesRootBuilder() async throws {
		// A loop declared below the root: `Flow`, built by an instantiator, forwards `flowID`, instantiates a `session` and declares two builders that receive each other; `ScreenA` also receives the root's `flowBuilder` from inside the tree it builds.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable
			public final class Session: Instantiable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public final class ScreenA: Instantiable {
			    public init(id: Int, flowID: String, session: Session, screenBBuilder: Instantiator<ScreenB>, flowBuilder: Instantiator<Flow>) {
			        self.id = id
			        self.flowID = flowID
			        self.session = session
			        self.screenBBuilder = screenBBuilder
			        self.flowBuilder = flowBuilder
			    }

			    @Forwarded let id: Int
			    @Received let flowID: String
			    @Received let session: Session
			    @Received let screenBBuilder: Instantiator<ScreenB>
			    @Received let flowBuilder: Instantiator<Flow>
			}
			""",
			"""
			@Instantiable
			public final class ScreenB: Instantiable {
			    public init(id: Int, flowID: String, session: Session, screenABuilder: Instantiator<ScreenA>?) {
			        self.id = id
			        self.flowID = flowID
			        self.session = session
			        self.screenABuilder = screenABuilder
			    }

			    @Forwarded let id: Int
			    @Received let flowID: String
			    @Received let session: Session
			    @Received(onlyIfAvailable: true) let screenABuilder: Instantiator<ScreenA>?
			}
			""",
			"""
			@Instantiable
			public final class Flow: Instantiable {
			    public init(flowID: String, session: Session, screenABuilder: Instantiator<ScreenA>, screenBBuilder: Instantiator<ScreenB>) {
			        self.flowID = flowID
			        self.session = session
			        self.screenABuilder = screenABuilder
			        self.screenBBuilder = screenBBuilder
			    }

			    @Forwarded let flowID: String
			    @Instantiated let session: Session
			    @Instantiated let screenABuilder: Instantiator<ScreenA>
			    @Instantiated let screenBBuilder: Instantiator<ScreenB>
			}
			""",
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let flowBuilder: Instantiator<Flow>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_screenABuilder(id: Int, flowID: String, session: Session, screenBBuilder: Instantiator<ScreenB>, flowBuilder: Instantiator<Flow>) -> ScreenA {
			            ScreenA(id: id, flowID: flowID, session: session, screenBBuilder: screenBBuilder, flowBuilder: flowBuilder)
			        }
			        func __safeDI_screenBBuilder(id: Int, flowID: String, session: Session, screenABuilder: Instantiator<ScreenA>?) -> ScreenB {
			            ScreenB(id: id, flowID: flowID, session: session, screenABuilder: screenABuilder)
			        }
			        func __safeDI_flowBuilder(flowID: String, flowBuilder: Instantiator<Flow>) -> Flow {
			            let session = Session()
			            func __safeDI_make_screenABuilder() -> Instantiator<ScreenA> {
			                Instantiator<ScreenA> {
			                    __safeDI_screenABuilder(id: $0, flowID: flowID, session: session, screenBBuilder: __safeDI_make_screenBBuilder(), flowBuilder: flowBuilder)
			                }
			            }
			            func __safeDI_make_screenBBuilder() -> Instantiator<ScreenB> {
			                Instantiator<ScreenB> {
			                    __safeDI_screenBBuilder(id: $0, flowID: flowID, session: session, screenABuilder: __safeDI_make_screenABuilder())
			                }
			            }
			            let screenABuilder = __safeDI_make_screenABuilder()
			            let screenBBuilder = __safeDI_make_screenBBuilder()
			            return Flow(flowID: flowID, session: session, screenABuilder: screenABuilder, screenBBuilder: screenBBuilder)
			        }
			        func __safeDI_make_flowBuilder() -> Instantiator<Flow> {
			            Instantiator<Flow> {
			                __safeDI_flowBuilder(flowID: $0, flowBuilder: __safeDI_make_flowBuilder())
			            }
			        }
			        let flowBuilder = __safeDI_make_flowBuilder()
			        self.init(flowBuilder: flowBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsReceiversRenameSource_whenTypeRenamesBuilderThatBuildsIt() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let screenBuilder: Instantiator<Screen>"),
			Self.type("Screen", "@Received(fulfilledByDependencyNamed: \"screenBuilder\", ofType: Instantiator<Screen>.self) let next: Instantiator<Screen>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_screenBuilder(screenBuilder: Instantiator<Screen>) -> Screen {
			            let next: Instantiator<Screen> = screenBuilder // Declared as Screen.next
			            return Screen(next: next)
			        }
			        func __safeDI_make_screenBuilder() -> Instantiator<Screen> {
			            Instantiator<Screen> {
			                __safeDI_screenBuilder(screenBuilder: __safeDI_make_screenBuilder())
			            }
			        }
			        let screenBuilder = __safeDI_make_screenBuilder()
			        self.init(screenBuilder: screenBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsDeclaringScopesRenameUnderItsOwnLabel_whenTypeReceivesRenameOfBuilderThatBuildsIt() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Received(fulfilledByDependencyNamed: \"screenBuilder\", ofType: Instantiator<Screen>.self) let detailBuilder: Instantiator<Screen>"),
			Self.type("Screen", "@Received let detailBuilder: Instantiator<Screen>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_screenBuilder(detailBuilder: Instantiator<Screen>) -> Screen {
			            Screen(detailBuilder: detailBuilder)
			        }
			        func __safeDI_make_screenBuilder() -> Instantiator<Screen> {
			            Instantiator<Screen> {
			                __safeDI_screenBuilder(detailBuilder: __safeDI_make_detailBuilder())
			            }
			        }
			        func __safeDI_make_detailBuilder() -> Instantiator<Screen> {
			            __safeDI_make_screenBuilder()
			        }
			        let screenBuilder = __safeDI_make_screenBuilder()
			        let detailBuilder = __safeDI_make_detailBuilder()
			        self.init(screenBuilder: screenBuilder, detailBuilder: detailBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsLoopInsideFunctionItsMemberBuildsAgain_whenTypeBeneathMemberClosesCycleOnLoopsEnclosingFunction() async throws {
		// `F`'s builders `aBuilder` and `bBuilder` receive each other, and `H`, beneath `B`, builds `F` again: `A`'s view
		// rebinds a sibling whose function closes a cycle beneath its own body, so the type key keys it by its declarations.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let fBuilder: Instantiator<F>"),
			Self.type("F", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("A", "@Received let bBuilder: Instantiator<B>"),
			Self.type("B", "@Received let aBuilder: Instantiator<A>", "@Instantiated let h: H"),
			Self.type("H", "@Instantiated let fBuilder: Instantiator<F>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_fBuilder() -> F {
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
			            return F(aBuilder: aBuilder, bBuilder: bBuilder)
			        }
			        func __safeDI_bBuilder(aBuilder: Instantiator<A>) -> B {
			            let h: H = __safeDI_h()
			            return B(aBuilder: aBuilder, h: h)
			        }
			        func __safeDI_h() -> H {
			            let fBuilder = Instantiator<F>(__safeDI_fBuilder)
			            return H(fBuilder: fBuilder)
			        }
			        func __safeDI_aBuilder(bBuilder: Instantiator<B>) -> A {
			            A(bBuilder: bBuilder)
			        }
			        let fBuilder = Instantiator<F>(__safeDI_fBuilder)
			        self.init(fBuilder: fBuilder)
			    }
			}
			""",
		])
	}

	// MARK: Tests – Sendable builders

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsSendableTwins_whenSendableBuildersReceiveEachOther() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let aBuilder: SendableInstantiator<A>", "@Instantiated(fulfilledByType: \"B\") let bBuilder: SendableErasedInstantiator<(), any Screen>"),
			Self.type("A", "@Received let bBuilder: SendableErasedInstantiator<(), any Screen>", conformances: ", Sendable"),
			Self.type("B", "@Received let aBuilder: SendableInstantiator<A>", conformances: ", Screen"),
			"""
			public protocol Screen: Sendable {}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        @Sendable nonisolated func __safeDI_bBuilder(aBuilder: SendableInstantiator<A>) -> B {
			            B(aBuilder: aBuilder)
			        }
			        @Sendable nonisolated func __safeDI_aBuilder(bBuilder: SendableErasedInstantiator<(), any Screen>) -> A {
			            A(bBuilder: bBuilder)
			        }
			        @Sendable nonisolated func __safeDI_make_aBuilder() -> SendableInstantiator<A> {
			            SendableInstantiator<A> {
			                __safeDI_aBuilder(bBuilder: __safeDI_make_bBuilder())
			            }
			        }
			        @Sendable nonisolated func __safeDI_make_bBuilder() -> SendableErasedInstantiator<(), any Screen> {
			            SendableErasedInstantiator<(), any Screen> {
			                __safeDI_bBuilder(aBuilder: __safeDI_make_aBuilder())
			            }
			        }
			        let aBuilder = __safeDI_make_aBuilder()
			        let bBuilder = __safeDI_make_bBuilder()
			        self.init(aBuilder: aBuilder, bBuilder: bBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsSendableCaptureError_whenSendableBuilderRequiresBuilderThatIsNotSendableOnItsLoop() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["A.swift"]):7:5: error: @Received property `bBuilder: Instantiator<B>` cannot be received inside a `@Sendable` function in chain: Root -> A. SafeDI builds `aBuilder: SendableInstantiator<A>` on `Root` in a `@Sendable` function, which cannot capture `bBuilder: Instantiator<B>` on `Root`, because `Instantiator<B>` is not `Sendable`. Declare `bBuilder` on `Root`, and this property, as `SendableInstantiator<B>` to fix. `SendableInstantiator<B>` builds `B` in a `@Sendable` function, so what the tree of `B` receives from outside that function must be `Sendable` too.
				\(fixtures["Root.swift"]):9:5: note: `bBuilder: Instantiator<B>` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(swiftFileContent: [
				Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let aBuilder: SendableInstantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"),
				Self.type("A", "@Received let bBuilder: Instantiator<B>", conformances: ", Sendable"),
				Self.type("B", "@Received let aBuilder: SendableInstantiator<A>"),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsSendableCaptureError_whenSendableBuilderDeclaredSecondRequiresBuilderThatIsNotSendableOnItsLoop() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["B.swift"]):7:5: error: @Received property `aBuilder: Instantiator<A>` cannot be received inside a `@Sendable` function in chain: Root -> B. SafeDI builds `bBuilder: SendableInstantiator<B>` on `Root` in a `@Sendable` function, which cannot capture `aBuilder: Instantiator<A>` on `Root`, because `Instantiator<A>` is not `Sendable`. Declare `aBuilder` on `Root`, and this property, as `SendableInstantiator<A>` to fix. `SendableInstantiator<A>` builds `A` in a `@Sendable` function, so what the tree of `A` receives from outside that function must be `Sendable` too.
				\(fixtures["Root.swift"]):8:5: note: `aBuilder: Instantiator<A>` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(swiftFileContent: [
				Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: SendableInstantiator<B>"),
				Self.type("A", "@Received let bBuilder: SendableInstantiator<B>"),
				Self.type("B", "@Received let aBuilder: Instantiator<A>", conformances: ", Sendable"),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsTypeOutsideAndInsideSendableBuilder_whenTypeReceivingItsOwnBuilderIsBuiltAgainInsideSendableBuilderOfItsTree() async throws {
		// `A` is built at the root and again inside `B`, whose `SendableInstantiator` `A` declares. The function that builds
		// `A` inside `bBuilder` receives the builder `B` declares there, and the one outside it receives the builder declared
		// above it, so no `@Sendable` function captures an `Instantiator`.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("A", "@Instantiated let bBuilder: SendableInstantiator<B>", "@Received let aBuilder: Instantiator<A>", conformances: ", @unchecked Sendable"),
			Self.type("B", "@Instantiated let bBuilder: Instantiator<B>", "@Instantiated let aBuilder: Instantiator<A>", conformances: ", @unchecked Sendable"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_aBuilder(aBuilder: Instantiator<A>) -> A {
			            let bBuilder = SendableInstantiator<B>(__safeDI_bBuilder)
			            return A(bBuilder: bBuilder, aBuilder: aBuilder)
			        }
			        @Sendable nonisolated func __safeDI_bBuilder() -> B {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            func __safeDI_make_aBuilder_() -> Instantiator<A> {
			                Instantiator<A> {
			                    __safeDI_aBuilder_(aBuilder: __safeDI_make_aBuilder_())
			                }
			            }
			            let aBuilder = __safeDI_make_aBuilder_()
			            return B(bBuilder: bBuilder, aBuilder: aBuilder)
			        }
			        @Sendable nonisolated func __safeDI_aBuilder_(aBuilder: Instantiator<A>) -> A {
			            let bBuilder = SendableInstantiator<B>(__safeDI_bBuilder)
			            return A(bBuilder: bBuilder, aBuilder: aBuilder)
			        }
			        func __safeDI_make_aBuilder() -> Instantiator<A> {
			            Instantiator<A> {
			                __safeDI_aBuilder(aBuilder: __safeDI_make_aBuilder())
			            }
			        }
			        let aBuilder = __safeDI_make_aBuilder()
			        func __safeDI_bBuilder_() -> B {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder_)
			            func __safeDI_make_aBuilder_3() -> Instantiator<A> {
			                Instantiator<A> {
			                    __safeDI_aBuilder(aBuilder: __safeDI_make_aBuilder_3())
			                }
			            }
			            let aBuilder = __safeDI_make_aBuilder_3()
			            return B(bBuilder: bBuilder, aBuilder: aBuilder)
			        }
			        let bBuilder = Instantiator<B>(__safeDI_bBuilder_)
			        self.init(aBuilder: aBuilder, bBuilder: bBuilder)
			    }
			}
			""",
		])
	}

	// MARK: Tests – Receives only if available

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesBuilder_whenTypeReceivesBuilderThatBuildsItOnlyIfAvailable() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let nodeBuilder: Instantiator<Node>"),
			Self.type("Node", "@Received(onlyIfAvailable: true) let nodeBuilder: Instantiator<Node>?"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_nodeBuilder(nodeBuilder: Instantiator<Node>?) -> Node {
			            Node(nodeBuilder: nodeBuilder)
			        }
			        func __safeDI_make_nodeBuilder() -> Instantiator<Node> {
			            Instantiator<Node> {
			                __safeDI_nodeBuilder(nodeBuilder: __safeDI_make_nodeBuilder())
			            }
			        }
			        let nodeBuilder = __safeDI_make_nodeBuilder()
			        self.init(nodeBuilder: nodeBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesBuilder_whenConstantInsideItsTreeReceivesBuilderOnlyIfAvailable() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let aBuilder: Instantiator<A>"),
			Self.type("A", "@Instantiated let b: B"),
			Self.type("B", "@Received(onlyIfAvailable: true) let aBuilder: Instantiator<A>?"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_aBuilder(aBuilder: Instantiator<A>?) -> A {
			            let b = B(aBuilder: aBuilder)
			            return A(b: b)
			        }
			        func __safeDI_make_aBuilder() -> Instantiator<A> {
			            Instantiator<A> {
			                __safeDI_aBuilder(aBuilder: __safeDI_make_aBuilder())
			            }
			        }
			        let aBuilder = __safeDI_make_aBuilder()
			        self.init(aBuilder: aBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesEachBuilder_whenTwoBuildersReceiveEachOtherOnlyIfAvailable() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("A", "@Received(onlyIfAvailable: true) let bBuilder: Instantiator<B>?"),
			Self.type("B", "@Received(onlyIfAvailable: true) let aBuilder: Instantiator<A>?"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_bBuilder(aBuilder: Instantiator<A>?) -> B {
			            B(aBuilder: aBuilder)
			        }
			        func __safeDI_aBuilder(bBuilder: Instantiator<B>?) -> A {
			            A(bBuilder: bBuilder)
			        }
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
			        self.init(aBuilder: aBuilder, bBuilder: bBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesBuilder_whenBuilderReceivesOnlyIfAvailableBuilderThatRequiresIt() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("A", "@Received let bBuilder: Instantiator<B>"),
			Self.type("B", "@Received(onlyIfAvailable: true) let aBuilder: Instantiator<A>?"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_bBuilder(aBuilder: Instantiator<A>?) -> B {
			            B(aBuilder: aBuilder)
			        }
			        func __safeDI_aBuilder(bBuilder: Instantiator<B>) -> A {
			            A(bBuilder: bBuilder)
			        }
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
			        self.init(aBuilder: aBuilder, bBuilder: bBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesBuilder_whenTypeRenamesBuilderThatBuildsItOnlyIfAvailable() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let screenBuilder: Instantiator<Screen>"),
			Self.type("Screen", "@Received(fulfilledByDependencyNamed: \"screenBuilder\", ofType: Instantiator<Screen>.self, onlyIfAvailable: true) let next: Instantiator<Screen>?"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_screenBuilder(screenBuilder: Instantiator<Screen>?) -> Screen {
			            let next: Instantiator<Screen>? = screenBuilder // Declared as Screen.next
			            return Screen(next: next)
			        }
			        func __safeDI_make_screenBuilder() -> Instantiator<Screen> {
			            Instantiator<Screen> {
			                __safeDI_screenBuilder(screenBuilder: __safeDI_make_screenBuilder())
			            }
			        }
			        let screenBuilder = __safeDI_make_screenBuilder()
			        self.init(screenBuilder: screenBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesDeclaringScopesRename_whenTypeReceivesRenameOfBuilderThatBuildsItOnlyIfAvailable() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Received(fulfilledByDependencyNamed: \"screenBuilder\", ofType: Instantiator<Screen>.self) let detailBuilder: Instantiator<Screen>"),
			Self.type("Screen", "@Received(onlyIfAvailable: true) let detailBuilder: Instantiator<Screen>?"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_screenBuilder(detailBuilder: Instantiator<Screen>?) -> Screen {
			            Screen(detailBuilder: detailBuilder)
			        }
			        func __safeDI_make_screenBuilder() -> Instantiator<Screen> {
			            Instantiator<Screen> {
			                __safeDI_screenBuilder(detailBuilder: __safeDI_make_detailBuilder())
			            }
			        }
			        func __safeDI_make_detailBuilder() -> Instantiator<Screen> {
			            __safeDI_make_screenBuilder()
			        }
			        let screenBuilder = __safeDI_make_screenBuilder()
			        let detailBuilder = __safeDI_make_detailBuilder()
			        self.init(screenBuilder: screenBuilder, detailBuilder: detailBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsDeclaringScopesOnlyIfAvailableRename_whenTypeReceivesItOnlyIfAvailableInsideTheBuildersTree() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Received(fulfilledByDependencyNamed: \"screenBuilder\", ofType: Instantiator<Screen>.self, onlyIfAvailable: true) let detailBuilder: Instantiator<Screen>?"),
			Self.type("Screen", "@Received(onlyIfAvailable: true) let detailBuilder: Instantiator<Screen>?"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_screenBuilder(detailBuilder: Instantiator<Screen>?) -> Screen {
			            Screen(detailBuilder: detailBuilder)
			        }
			        func __safeDI_make_screenBuilder() -> Instantiator<Screen> {
			            Instantiator<Screen> {
			                __safeDI_screenBuilder(detailBuilder: __safeDI_make_detailBuilder())
			            }
			        }
			        func __safeDI_make_detailBuilder() -> Instantiator<Screen>? {
			            __safeDI_make_screenBuilder()
			        }
			        let screenBuilder = __safeDI_make_screenBuilder()
			        let detailBuilder = __safeDI_make_detailBuilder()
			        self.init(screenBuilder: screenBuilder, detailBuilder: detailBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsDeclaringScopesOnlyIfAvailableRename_whenTypeRequiresItInsideTheBuildersTree() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Received(fulfilledByDependencyNamed: \"screenBuilder\", ofType: Instantiator<Screen>.self, onlyIfAvailable: true) let detailBuilder: Instantiator<Screen>?"),
			Self.type("Screen", "@Received let detailBuilder: Instantiator<Screen>?"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_screenBuilder(detailBuilder: Instantiator<Screen>?) -> Screen {
			            Screen(detailBuilder: detailBuilder)
			        }
			        func __safeDI_make_screenBuilder() -> Instantiator<Screen> {
			            Instantiator<Screen> {
			                __safeDI_screenBuilder(detailBuilder: __safeDI_make_detailBuilder())
			            }
			        }
			        func __safeDI_make_detailBuilder() -> Instantiator<Screen>? {
			            __safeDI_make_screenBuilder()
			        }
			        let screenBuilder = __safeDI_make_screenBuilder()
			        let detailBuilder = __safeDI_make_detailBuilder()
			        self.init(screenBuilder: screenBuilder, detailBuilder: detailBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsNilForBuilderAndBuilderForValue_whenValueWaitsInTheCircleTheReceiveWouldClose() async throws {
		// `A` requires `bBuilder` and `v`; `v` receives `bBuilder` only if available, and gets it; `B` receives `aBuilder` only if available, and gets `nil`, since `v`, which is not an instantiator, waits in the circle that receive would close.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>", "@Instantiated let v: V"),
			Self.type("A", "@Received let bBuilder: Instantiator<B>", "@Received let v: V"),
			Self.type("B", "@Received(onlyIfAvailable: true) let aBuilder: Instantiator<A>?"),
			Self.type("V", "@Received(onlyIfAvailable: true) let bBuilder: Instantiator<B>?"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_bBuilder() -> B {
			            B(aBuilder: nil)
			        }
			        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			        let v = V(bBuilder: bBuilder)
			        func __safeDI_aBuilder() -> A {
			            A(bBuilder: bBuilder, v: v)
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        self.init(aBuilder: aBuilder, bBuilder: bBuilder, v: v)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNeitherContestedBuilder_whenTwoReceivesCanEachBeGivenAloneButNotTogether() async throws {
		// `b` receives `a` and `c` receives `d` only if available. Either alone would close a circle of instantiators, but both together close one through `v`, which is not one, so neither is given.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let a: Instantiator<A>", "@Instantiated let b: Instantiator<B>", "@Instantiated let c: Instantiator<C>", "@Instantiated let d: Instantiator<D>", "@Instantiated let v: V"),
			Self.type("A", "@Received let b: Instantiator<B>", "@Received let v: V"),
			Self.type("B", "@Received(onlyIfAvailable: true) let a: Instantiator<A>?"),
			Self.type("V", "@Received let c: Instantiator<C>"),
			Self.type("C", "@Received(onlyIfAvailable: true) let d: Instantiator<D>?"),
			Self.type("D", "@Received let c: Instantiator<C>", "@Received let b: Instantiator<B>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_b() -> B {
			            B(a: nil)
			        }
			        let b = Instantiator<B>(__safeDI_b)
			        func __safeDI_c() -> C {
			            C(d: nil)
			        }
			        let c = Instantiator<C>(__safeDI_c)
			        let v = V(c: c)
			        func __safeDI_a() -> A {
			            A(b: b, v: v)
			        }
			        let a = Instantiator<A>(__safeDI_a)
			        func __safeDI_d() -> D {
			            D(c: c, b: b)
			        }
			        let d = Instantiator<D>(__safeDI_d)
			        self.init(a: a, b: b, c: c, d: d, v: v)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNeitherContestedBuilder_whenContestedSiblingsAreDeclaredInAnotherOrder() async throws {
		// The test above with the root's properties declared in another order: the same receives are `nil`.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let d: Instantiator<D>", "@Instantiated let v: V", "@Instantiated let c: Instantiator<C>", "@Instantiated let b: Instantiator<B>", "@Instantiated let a: Instantiator<A>"),
			Self.type("A", "@Received let b: Instantiator<B>", "@Received let v: V"),
			Self.type("B", "@Received(onlyIfAvailable: true) let a: Instantiator<A>?"),
			Self.type("V", "@Received let c: Instantiator<C>"),
			Self.type("C", "@Received(onlyIfAvailable: true) let d: Instantiator<D>?"),
			Self.type("D", "@Received let c: Instantiator<C>", "@Received let b: Instantiator<B>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_c() -> C {
			            C(d: nil)
			        }
			        let c = Instantiator<C>(__safeDI_c)
			        func __safeDI_b() -> B {
			            B(a: nil)
			        }
			        let b = Instantiator<B>(__safeDI_b)
			        func __safeDI_d() -> D {
			            D(c: c, b: b)
			        }
			        let d = Instantiator<D>(__safeDI_d)
			        let v = V(c: c)
			        func __safeDI_a() -> A {
			            A(b: b, v: v)
			        }
			        let a = Instantiator<A>(__safeDI_a)
			        self.init(d: d, v: v, c: c, b: b, a: a)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNil_whenConstantOnTheCircleRequiresBuilderThatReceivesItOnlyIfAvailable() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let router: Router", "@Instantiated let screenBuilder: Instantiator<Screen>"),
			Self.type("Router", "@Received let screenBuilder: Instantiator<Screen>"),
			Self.type("Screen", "@Received(onlyIfAvailable: true) let router: Router?"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_screenBuilder() -> Screen {
			            Screen(router: nil)
			        }
			        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
			        let router = Router(screenBuilder: screenBuilder)
			        self.init(router: router, screenBuilder: screenBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsSendableCaptureError_whenSendableBuilderReceivesBuilderThatIsNotSendableOnlyIfAvailableOnItsLoop() async {
		// `B` requires `aBuilder`, so `A`'s receive of `bBuilder` only if available closes a loop of instantiators and is
		// given: the error the same receive is outside a loop.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["A.swift"]):7:5: error: @Received property `bBuilder: Instantiator<B>?` cannot be received inside a `@Sendable` function in chain: Root -> A. SafeDI builds `aBuilder: SendableInstantiator<A>` on `Root` in a `@Sendable` function, which cannot capture `bBuilder: Instantiator<B>` on `Root`, because `Instantiator<B>` is not `Sendable`. Declare `bBuilder` on `Root`, and this property, as `SendableInstantiator<B>` to fix. `SendableInstantiator<B>` builds `B` in a `@Sendable` function, so what the tree of `B` receives from outside that function must be `Sendable` too.
				\(fixtures["Root.swift"]):9:5: note: `bBuilder: Instantiator<B>` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(swiftFileContent: [
				Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let aBuilder: SendableInstantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"),
				Self.type("A", "@Received(onlyIfAvailable: true) let bBuilder: Instantiator<B>?", conformances: ", Sendable"),
				Self.type("B", "@Received let aBuilder: SendableInstantiator<A>"),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Tests – A builder its own type receives, beside a builder that waits on it through a value

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsBuilderInsideItsOwnFunction_whenItsTypeRenamesItBesideAnOnlyIfAvailableReceiveOfABuilderWaitingOnItThroughAValue() async throws {
		// `t4Builder`'s receive of `t2Builder` is left `nil`, since `t2Builder` waits on `t3`, which waits on `t4Builder`.
		// That receive closes a circle through the value `t3`, so it is not given, and `t4Builder` still receives itself.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let t2Builder: Instantiator<T2>", "@Instantiated let t4Builder: Instantiator<T4>", "@Instantiated let t3: T3"),
			Self.type("T2", "@Received(onlyIfAvailable: true) let t3: T3?"),
			Self.type("T3", "@Instantiated let t4: T4"),
			Self.type("T4", "@Received(fulfilledByDependencyNamed: \"t4Builder\", ofType: Instantiator<T4>.self) let t4BuilderAlias: Instantiator<T4>", "@Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t4Builder(t4Builder: Instantiator<T4>) -> T4 {
			            let t4BuilderAlias: Instantiator<T4> = t4Builder // Declared as T4.t4BuilderAlias
			            return T4(t4BuilderAlias: t4BuilderAlias, t2Builder: nil)
			        }
			        func __safeDI_make_t4Builder() -> Instantiator<T4> {
			            Instantiator<T4> {
			                __safeDI_t4Builder(t4Builder: __safeDI_make_t4Builder())
			            }
			        }
			        let t4Builder = __safeDI_make_t4Builder()
			        func __safeDI_t3() -> T3 {
			            let t4: T4 = __safeDI_t4Builder(t4Builder: t4Builder)
			            return T3(t4: t4)
			        }
			        let t3: T3 = __safeDI_t3()
			        func __safeDI_t2Builder() -> T2 {
			            T2(t3: t3)
			        }
			        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
			        self.init(t2Builder: t2Builder, t4Builder: t4Builder, t3: t3)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsBuilderInsideItsOwnFunction_whenItsTypeReceivesItBesideAnOnlyIfAvailableReceiveOfABuilderWaitingOnItThroughAValue() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let t2Builder: Instantiator<T2>", "@Instantiated let t4Builder: Instantiator<T4>", "@Instantiated let t3: T3"),
			Self.type("T2", "@Received(onlyIfAvailable: true) let t3: T3?"),
			Self.type("T3", "@Instantiated let t4: T4"),
			Self.type("T4", "@Received let t4Builder: Instantiator<T4>", "@Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t4Builder(t4Builder: Instantiator<T4>) -> T4 {
			            T4(t4Builder: t4Builder, t2Builder: nil)
			        }
			        func __safeDI_make_t4Builder() -> Instantiator<T4> {
			            Instantiator<T4> {
			                __safeDI_t4Builder(t4Builder: __safeDI_make_t4Builder())
			            }
			        }
			        let t4Builder = __safeDI_make_t4Builder()
			        func __safeDI_t3() -> T3 {
			            let t4 = T4(t4Builder: t4Builder, t2Builder: nil)
			            return T3(t4: t4)
			        }
			        let t3: T3 = __safeDI_t3()
			        func __safeDI_t2Builder() -> T2 {
			            T2(t3: t3)
			        }
			        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
			        self.init(t2Builder: t2Builder, t4Builder: t4Builder, t3: t3)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsBuilderInsideItsOwnFunction_whenItsTypeRenamesItBesideAnOnlyIfAvailableReceiveOfABuilderRequiringAValueBuiltWithIt() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let t2Builder: Instantiator<T2>", "@Instantiated let t4Builder: Instantiator<T4>", "@Instantiated let t3: T3"),
			Self.type("T2", "@Received let t3: T3"),
			Self.type("T3", "@Instantiated let t4: T4"),
			Self.type("T4", "@Received(fulfilledByDependencyNamed: \"t4Builder\", ofType: Instantiator<T4>.self) let t4BuilderAlias: Instantiator<T4>", "@Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t4Builder(t4Builder: Instantiator<T4>) -> T4 {
			            let t4BuilderAlias: Instantiator<T4> = t4Builder // Declared as T4.t4BuilderAlias
			            return T4(t4BuilderAlias: t4BuilderAlias, t2Builder: nil)
			        }
			        func __safeDI_make_t4Builder() -> Instantiator<T4> {
			            Instantiator<T4> {
			                __safeDI_t4Builder(t4Builder: __safeDI_make_t4Builder())
			            }
			        }
			        let t4Builder = __safeDI_make_t4Builder()
			        func __safeDI_t3() -> T3 {
			            let t4: T4 = __safeDI_t4Builder(t4Builder: t4Builder)
			            return T3(t4: t4)
			        }
			        let t3: T3 = __safeDI_t3()
			        func __safeDI_t2Builder() -> T2 {
			            T2(t3: t3)
			        }
			        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
			        self.init(t2Builder: t2Builder, t4Builder: t4Builder, t3: t3)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsBuilderInsideItsOwnFunction_whenItsTypeRenamesItBesideARequiredReceiveOfABuilderReceivingAValueBuiltWithItOnlyIfAvailable() async throws {
		// Here `t2Builder` is built first, and its receive of `t3` is left `nil`.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let t2Builder: Instantiator<T2>", "@Instantiated let t4Builder: Instantiator<T4>", "@Instantiated let t3: T3"),
			Self.type("T2", "@Received(onlyIfAvailable: true) let t3: T3?"),
			Self.type("T3", "@Instantiated let t4: T4"),
			Self.type("T4", "@Received(fulfilledByDependencyNamed: \"t4Builder\", ofType: Instantiator<T4>.self) let t4BuilderAlias: Instantiator<T4>", "@Received let t2Builder: Instantiator<T2>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t2Builder() -> T2 {
			            T2(t3: nil)
			        }
			        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
			        func __safeDI_t4Builder(t4Builder: Instantiator<T4>) -> T4 {
			            let t4BuilderAlias: Instantiator<T4> = t4Builder // Declared as T4.t4BuilderAlias
			            return T4(t4BuilderAlias: t4BuilderAlias, t2Builder: t2Builder)
			        }
			        func __safeDI_make_t4Builder() -> Instantiator<T4> {
			            Instantiator<T4> {
			                __safeDI_t4Builder(t4Builder: __safeDI_make_t4Builder())
			            }
			        }
			        let t4Builder = __safeDI_make_t4Builder()
			        func __safeDI_t3() -> T3 {
			            let t4: T4 = __safeDI_t4Builder(t4Builder: t4Builder)
			            return T3(t4: t4)
			        }
			        let t3: T3 = __safeDI_t3()
			        self.init(t2Builder: t2Builder, t4Builder: t4Builder, t3: t3)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsBuilderInsideItsOwnFunction_whenItsTypeRenamesItOnlyIfAvailableBesideAnOnlyIfAvailableReceiveOfABuilderReceivingAValueBuiltWithIt() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let t2Builder: Instantiator<T2>", "@Instantiated let t4Builder: Instantiator<T4>", "@Instantiated let t3: T3"),
			Self.type("T2", "@Received(onlyIfAvailable: true) let t3: T3?"),
			Self.type("T3", "@Instantiated let t4: T4"),
			Self.type("T4", "@Received(fulfilledByDependencyNamed: \"t4Builder\", ofType: Instantiator<T4>.self, onlyIfAvailable: true) let t4BuilderAlias: Instantiator<T4>?", "@Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t4(t4Builder: Instantiator<T4>?, t2Builder: Instantiator<T2>?) -> T4 {
			            let t4BuilderAlias: Instantiator<T4>? = t4Builder // Declared as T4.t4BuilderAlias
			            return T4(t4BuilderAlias: t4BuilderAlias, t2Builder: t2Builder)
			        }
			        func __safeDI_t3() -> T3 {
			            let t4: T4 = __safeDI_t4(t4Builder: nil, t2Builder: nil)
			            return T3(t4: t4)
			        }
			        let t3: T3 = __safeDI_t3()
			        func __safeDI_t2Builder() -> T2 {
			            T2(t3: t3)
			        }
			        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
			        func __safeDI_make_t4Builder() -> Instantiator<T4> {
			            Instantiator<T4> {
			                __safeDI_t4(t4Builder: __safeDI_make_t4Builder(), t2Builder: t2Builder)
			            }
			        }
			        let t4Builder = __safeDI_make_t4Builder()
			        self.init(t2Builder: t2Builder, t4Builder: t4Builder, t3: t3)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsSendableBuilderInsideItsOwnFunction_whenItsTypeRenamesItBesideAnOnlyIfAvailableReceiveOfABuilderWaitingOnItThroughAValue() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let t2Builder: SendableInstantiator<T2>", "@Instantiated let t4Builder: SendableInstantiator<T4>", "@Instantiated let t3: T3"),
			Self.type("T2", "@Received(onlyIfAvailable: true) let t3: T3?", conformances: ", Sendable"),
			Self.type("T3", "@Instantiated let t4: T4", conformances: ", Sendable"),
			Self.type("T4", "@Received(fulfilledByDependencyNamed: \"t4Builder\", ofType: SendableInstantiator<T4>.self) let t4BuilderAlias: SendableInstantiator<T4>", "@Received(onlyIfAvailable: true) let t2Builder: SendableInstantiator<T2>?", conformances: ", Sendable"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        @Sendable nonisolated func __safeDI_t4Builder(t4Builder: SendableInstantiator<T4>) -> T4 {
			            let t4BuilderAlias: SendableInstantiator<T4> = t4Builder // Declared as T4.t4BuilderAlias
			            return T4(t4BuilderAlias: t4BuilderAlias, t2Builder: nil)
			        }
			        @Sendable nonisolated func __safeDI_make_t4Builder() -> SendableInstantiator<T4> {
			            SendableInstantiator<T4> {
			                __safeDI_t4Builder(t4Builder: __safeDI_make_t4Builder())
			            }
			        }
			        let t4Builder = __safeDI_make_t4Builder()
			        func __safeDI_t4() -> T4 {
			            let t4BuilderAlias: SendableInstantiator<T4> = t4Builder // Declared as T4.t4BuilderAlias
			            return T4(t4BuilderAlias: t4BuilderAlias, t2Builder: nil)
			        }
			        func __safeDI_t3() -> T3 {
			            let t4: T4 = __safeDI_t4()
			            return T3(t4: t4)
			        }
			        let t3: T3 = __safeDI_t3()
			        @Sendable nonisolated func __safeDI_t2Builder() -> T2 {
			            T2(t3: t3)
			        }
			        let t2Builder = SendableInstantiator<T2>(__safeDI_t2Builder)
			        self.init(t2Builder: t2Builder, t4Builder: t4Builder, t3: t3)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsSendableBuilderInsideItsOwnFunction_whenItsTypeRenamesItBesideAnOnlyIfAvailableReceiveOfABuilderThatIsNotSendableWaitingOnItThroughAValue() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let t2Builder: Instantiator<T2>", "@Instantiated let t4Builder: SendableInstantiator<T4>", "@Instantiated let t3: T3"),
			Self.type("T2", "@Received(onlyIfAvailable: true) let t3: T3?"),
			Self.type("T3", "@Instantiated let t4: T4"),
			Self.type("T4", "@Received(fulfilledByDependencyNamed: \"t4Builder\", ofType: SendableInstantiator<T4>.self) let t4BuilderAlias: SendableInstantiator<T4>", "@Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?", conformances: ", @unchecked Sendable"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        @Sendable nonisolated func __safeDI_t4Builder(t4Builder: SendableInstantiator<T4>) -> T4 {
			            let t4BuilderAlias: SendableInstantiator<T4> = t4Builder // Declared as T4.t4BuilderAlias
			            return T4(t4BuilderAlias: t4BuilderAlias, t2Builder: nil)
			        }
			        @Sendable nonisolated func __safeDI_make_t4Builder() -> SendableInstantiator<T4> {
			            SendableInstantiator<T4> {
			                __safeDI_t4Builder(t4Builder: __safeDI_make_t4Builder())
			            }
			        }
			        let t4Builder = __safeDI_make_t4Builder()
			        func __safeDI_t4() -> T4 {
			            let t4BuilderAlias: SendableInstantiator<T4> = t4Builder // Declared as T4.t4BuilderAlias
			            return T4(t4BuilderAlias: t4BuilderAlias, t2Builder: nil)
			        }
			        func __safeDI_t3() -> T3 {
			            let t4: T4 = __safeDI_t4()
			            return T3(t4: t4)
			        }
			        let t3: T3 = __safeDI_t3()
			        func __safeDI_t2Builder() -> T2 {
			            T2(t3: t3)
			        }
			        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
			        self.init(t2Builder: t2Builder, t4Builder: t4Builder, t3: t3)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsEachBuilderOfTwoBuilderLoop_whenOneReceivesOnlyIfAvailableABuilderWaitingOnTheLoopThroughAValue() async throws {
		// `aBuilder` and `bBuilder` receive each other. `aBuilder`'s receive of `cBuilder` is left `nil`, since `cBuilder`
		// waits on `v`, which waits on `aBuilder`; that circle holds the value `v`, so the receive is not given, and the two
		// builders are still a loop.
		let output = try await executeSafeDIToolTest(swiftFileContent: Self.twoBuilderLoopBesideReceiveWaitingOnItThroughValue, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_bBuilder(aBuilder: Instantiator<A>) -> B {
			            B(aBuilder: aBuilder)
			        }
			        func __safeDI_aBuilder(bBuilder: Instantiator<B>) -> A {
			            A(bBuilder: bBuilder, cBuilder: nil)
			        }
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
			        let v = V(aBuilder: aBuilder)
			        func __safeDI_cBuilder() -> C {
			            C(v: v)
			        }
			        let cBuilder = Instantiator<C>(__safeDI_cBuilder)
			        self.init(aBuilder: aBuilder, bBuilder: bBuilder, cBuilder: cBuilder, v: v)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsDependencyCycleError_whenTypeRenamesItsOwnLazilyInstantiatedWrapperBesideAnOnlyIfAvailableReceiveOfABuilderWaitingOnIt() async {
		// A lazily instantiated dependency is validated as the constant it stands for, so receiving it inside its own tree is
		// a cycle with no instantiator on it.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["T4.swift"]):8:5: error: Dependency cycle: @Instantiated `lazyT4: T4` -> @Received `lazyT4: T4`. `lazyT4: T4` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required. A lazily instantiated dependency is created once, so it cannot break a dependency cycle: `lazyT4: LazilyInstantiated<T4>` is validated as `lazyT4: T4`.
				"""
			},
		) {
			try await executeSafeDIToolTest(swiftFileContent: [
				Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let t2Builder: Instantiator<T2>", "@Instantiated let lazyT4: LazilyInstantiated<T4>", "@Instantiated let t3: T3"),
				Self.type("T2", "@Received(onlyIfAvailable: true) let t3: T3?"),
				Self.type("T3", "@Instantiated let t4: T4"),
				Self.type("T4", "@Received(fulfilledByDependencyNamed: \"lazyT4\", ofType: LazilyInstantiated<T4>.self) let lazyT4Alias: LazilyInstantiated<T4>", "@Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?"),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Tests – A builder its own type receives only if available, beside a receive left nil

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesBuilderToTypeItBuilds_whenThatTypeReceivesItOnlyIfAvailableBesideAReceiveLeftNilThroughAValue() async throws {
		// `t4Builder`'s receive of `t2Builder` is left `nil`, since `t2Builder` waits on `t3`, which requires `t4Builder`:
		// that circle holds the value `t3`. `T4`'s receive of `t4Builder`, which builds it, closes no circle but its own,
		// so it is given.
		let output = try await executeSafeDIToolTest(swiftFileContent: Self.typeReceivingItsBuilderOnlyIfAvailableBesideReceiveLeftNilThroughValue, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t4Builder(t4Builder: Instantiator<T4>?) -> T4 {
			            T4(t4Builder: t4Builder, t2Builder: nil)
			        }
			        func __safeDI_make_t4Builder() -> Instantiator<T4> {
			            Instantiator<T4> {
			                __safeDI_t4Builder(t4Builder: __safeDI_make_t4Builder())
			            }
			        }
			        let t4Builder = __safeDI_make_t4Builder()
			        let t3 = T3(t4Builder: t4Builder)
			        func __safeDI_t2Builder() -> T2 {
			            T2(t3: t3)
			        }
			        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
			        self.init(t2Builder: t2Builder, t4Builder: t4Builder, t3: t3)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesBuilderToTypeItBuilds_whenItsBuilderIsDeclaredLast() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let t3: T3", "@Instantiated let t2Builder: Instantiator<T2>", "@Instantiated let t4Builder: Instantiator<T4>"),
			Self.type("T2", "@Received(onlyIfAvailable: true) let t3: T3?"),
			Self.type("T3", "@Received let t4Builder: Instantiator<T4>"),
			Self.type("T4", "@Received(onlyIfAvailable: true) let t4Builder: Instantiator<T4>?", "@Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t4Builder(t4Builder: Instantiator<T4>?) -> T4 {
			            T4(t4Builder: t4Builder, t2Builder: nil)
			        }
			        func __safeDI_make_t4Builder() -> Instantiator<T4> {
			            Instantiator<T4> {
			                __safeDI_t4Builder(t4Builder: __safeDI_make_t4Builder())
			            }
			        }
			        let t4Builder = __safeDI_make_t4Builder()
			        let t3 = T3(t4Builder: t4Builder)
			        func __safeDI_t2Builder() -> T2 {
			            T2(t3: t3)
			        }
			        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
			        self.init(t3: t3, t2Builder: t2Builder, t4Builder: t4Builder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesEachBuilderToTypeItBuilds_whenItsOtherReceiveIsConsideredFirst() async throws {
		// `t4Builder` is declared before `t2Builder`, so its receive of `t2Builder` is considered first and honored, and
		// `t2Builder`'s receive of `t3` is left `nil`, which is no candidate, since `t3` is not an instantiator.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let t3: T3", "@Instantiated let t4Builder: Instantiator<T4>", "@Instantiated let t2Builder: Instantiator<T2>"),
			Self.type("T2", "@Received(onlyIfAvailable: true) let t3: T3?"),
			Self.type("T3", "@Received let t4Builder: Instantiator<T4>"),
			Self.type("T4", "@Received(onlyIfAvailable: true) let t4Builder: Instantiator<T4>?", "@Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t2Builder() -> T2 {
			            T2(t3: nil)
			        }
			        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
			        func __safeDI_t4Builder(t4Builder: Instantiator<T4>?) -> T4 {
			            T4(t4Builder: t4Builder, t2Builder: t2Builder)
			        }
			        func __safeDI_make_t4Builder() -> Instantiator<T4> {
			            Instantiator<T4> {
			                __safeDI_t4Builder(t4Builder: __safeDI_make_t4Builder())
			            }
			        }
			        let t4Builder = __safeDI_make_t4Builder()
			        let t3 = T3(t4Builder: t4Builder)
			        self.init(t3: t3, t4Builder: t4Builder, t2Builder: t2Builder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesBuilderToTypeItBuilds_whenThatTypeRenamesItOnlyIfAvailableBesideAReceiveLeftNilThroughAValue() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let t2Builder: Instantiator<T2>", "@Instantiated let t4Builder: Instantiator<T4>", "@Instantiated let t3: T3"),
			Self.type("T2", "@Received(onlyIfAvailable: true) let t3: T3?"),
			Self.type("T3", "@Received let t4Builder: Instantiator<T4>"),
			Self.type("T4", "@Received(fulfilledByDependencyNamed: \"t4Builder\", ofType: Instantiator<T4>.self, onlyIfAvailable: true) let t4BuilderAlias: Instantiator<T4>?", "@Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t4Builder(t4Builder: Instantiator<T4>?) -> T4 {
			            let t4BuilderAlias: Instantiator<T4>? = t4Builder // Declared as T4.t4BuilderAlias
			            return T4(t4BuilderAlias: t4BuilderAlias, t2Builder: nil)
			        }
			        func __safeDI_make_t4Builder() -> Instantiator<T4> {
			            Instantiator<T4> {
			                __safeDI_t4Builder(t4Builder: __safeDI_make_t4Builder())
			            }
			        }
			        let t4Builder = __safeDI_make_t4Builder()
			        let t3 = T3(t4Builder: t4Builder)
			        func __safeDI_t2Builder() -> T2 {
			            T2(t3: t3)
			        }
			        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
			        self.init(t2Builder: t2Builder, t4Builder: t4Builder, t3: t3)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesBuilderToTypeInsideTreeItBuilds_whenThatTypeReceivesItOnlyIfAvailableBesideAReceiveLeftNilThroughAValue() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let t2Builder: Instantiator<T2>", "@Instantiated let t4Builder: Instantiator<T4>", "@Instantiated let t3: T3"),
			Self.type("T2", "@Received(onlyIfAvailable: true) let t3: T3?"),
			Self.type("T3", "@Received let t4Builder: Instantiator<T4>"),
			Self.type("T4", "@Instantiated let t5: T5", "@Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?"),
			Self.type("T5", "@Received(onlyIfAvailable: true) let t4Builder: Instantiator<T4>?"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t4Builder(t4Builder: Instantiator<T4>?) -> T4 {
			            let t5 = T5(t4Builder: t4Builder)
			            return T4(t5: t5, t2Builder: nil)
			        }
			        func __safeDI_make_t4Builder() -> Instantiator<T4> {
			            Instantiator<T4> {
			                __safeDI_t4Builder(t4Builder: __safeDI_make_t4Builder())
			            }
			        }
			        let t4Builder = __safeDI_make_t4Builder()
			        let t3 = T3(t4Builder: t4Builder)
			        func __safeDI_t2Builder() -> T2 {
			            T2(t3: t3)
			        }
			        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
			        self.init(t2Builder: t2Builder, t4Builder: t4Builder, t3: t3)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesSendableBuilderToTypeItBuilds_whenThatTypeReceivesItOnlyIfAvailableBesideAReceiveLeftNilThroughAValue() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let t2Builder: SendableInstantiator<T2>", "@Instantiated let t4Builder: SendableInstantiator<T4>", "@Instantiated let t3: T3"),
			Self.type("T2", "@Received(onlyIfAvailable: true) let t3: T3?", conformances: ", Sendable"),
			Self.type("T3", "@Received let t4Builder: SendableInstantiator<T4>", conformances: ", Sendable"),
			Self.type("T4", "@Received(onlyIfAvailable: true) let t4Builder: SendableInstantiator<T4>?", "@Received(onlyIfAvailable: true) let t2Builder: SendableInstantiator<T2>?", conformances: ", Sendable"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        @Sendable nonisolated func __safeDI_t4Builder(t4Builder: SendableInstantiator<T4>?) -> T4 {
			            T4(t4Builder: t4Builder, t2Builder: nil)
			        }
			        @Sendable nonisolated func __safeDI_make_t4Builder() -> SendableInstantiator<T4> {
			            SendableInstantiator<T4> {
			                __safeDI_t4Builder(t4Builder: __safeDI_make_t4Builder())
			            }
			        }
			        let t4Builder = __safeDI_make_t4Builder()
			        let t3 = T3(t4Builder: t4Builder)
			        @Sendable nonisolated func __safeDI_t2Builder() -> T2 {
			            T2(t3: t3)
			        }
			        let t2Builder = SendableInstantiator<T2>(__safeDI_t2Builder)
			        self.init(t2Builder: t2Builder, t4Builder: t4Builder, t3: t3)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesBuilderToTypeItBuilds_whenThatTypeRequiresItBesideAReceiveLeftNilThroughAValue() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let t2Builder: Instantiator<T2>", "@Instantiated let t4Builder: Instantiator<T4>", "@Instantiated let t3: T3"),
			Self.type("T2", "@Received(onlyIfAvailable: true) let t3: T3?"),
			Self.type("T3", "@Received let t4Builder: Instantiator<T4>"),
			Self.type("T4", "@Received let t4Builder: Instantiator<T4>", "@Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t4Builder(t4Builder: Instantiator<T4>) -> T4 {
			            T4(t4Builder: t4Builder, t2Builder: nil)
			        }
			        func __safeDI_make_t4Builder() -> Instantiator<T4> {
			            Instantiator<T4> {
			                __safeDI_t4Builder(t4Builder: __safeDI_make_t4Builder())
			            }
			        }
			        let t4Builder = __safeDI_make_t4Builder()
			        let t3 = T3(t4Builder: t4Builder)
			        func __safeDI_t2Builder() -> T2 {
			            T2(t3: t3)
			        }
			        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
			        self.init(t2Builder: t2Builder, t4Builder: t4Builder, t3: t3)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesEachBuilderToTypeItBuilds_whenTwoTypesEachReceiveTheirOwnOnlyIfAvailableBesideReceivesLeftNilThroughAValue() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let t2Builder: Instantiator<T2>", "@Instantiated let t4Builder: Instantiator<T4>", "@Instantiated let t6Builder: Instantiator<T6>", "@Instantiated let t3: T3"),
			Self.type("T2", "@Received(onlyIfAvailable: true) let t3: T3?"),
			Self.type("T3", "@Received let t4Builder: Instantiator<T4>", "@Received let t6Builder: Instantiator<T6>"),
			Self.type("T4", "@Received(onlyIfAvailable: true) let t4Builder: Instantiator<T4>?", "@Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?", "@Received(onlyIfAvailable: true) let t6Builder: Instantiator<T6>?"),
			Self.type("T6", "@Received(onlyIfAvailable: true) let t6Builder: Instantiator<T6>?", "@Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?", "@Received(onlyIfAvailable: true) let t4Builder: Instantiator<T4>?"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t6Builder(t6Builder: Instantiator<T6>?) -> T6 {
			            T6(t6Builder: t6Builder, t2Builder: nil, t4Builder: nil)
			        }
			        func __safeDI_make_t6Builder() -> Instantiator<T6> {
			            Instantiator<T6> {
			                __safeDI_t6Builder(t6Builder: __safeDI_make_t6Builder())
			            }
			        }
			        let t6Builder = __safeDI_make_t6Builder()
			        func __safeDI_t4Builder(t4Builder: Instantiator<T4>?) -> T4 {
			            T4(t4Builder: t4Builder, t2Builder: nil, t6Builder: t6Builder)
			        }
			        func __safeDI_make_t4Builder() -> Instantiator<T4> {
			            Instantiator<T4> {
			                __safeDI_t4Builder(t4Builder: __safeDI_make_t4Builder())
			            }
			        }
			        let t4Builder = __safeDI_make_t4Builder()
			        let t3 = T3(t4Builder: t4Builder, t6Builder: t6Builder)
			        func __safeDI_t2Builder() -> T2 {
			            T2(t3: t3)
			        }
			        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
			        self.init(t2Builder: t2Builder, t4Builder: t4Builder, t6Builder: t6Builder, t3: t3)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesBuilderToTypeInsideTreeItBuilds_whenBuilderIsOnRequiredLoopBesideAReceiveLeftNilThroughAValue() async throws {
		// `t4Builder` and `t5Builder` require each other, a loop of two; `X`, inside `t4Builder`'s tree, receives
		// `t4Builder` only if available.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let t2Builder: Instantiator<T2>", "@Instantiated let t4Builder: Instantiator<T4>", "@Instantiated let t5Builder: Instantiator<T5>", "@Instantiated let t3: T3"),
			Self.type("T2", "@Received(onlyIfAvailable: true) let t3: T3?"),
			Self.type("T3", "@Received let t4Builder: Instantiator<T4>"),
			Self.type("T4", "@Instantiated let x: X", "@Received let t5Builder: Instantiator<T5>", "@Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?"),
			Self.type("T5", "@Received let t4Builder: Instantiator<T4>"),
			Self.type("X", "@Received(onlyIfAvailable: true) let t4Builder: Instantiator<T4>?"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t5Builder(t4Builder: Instantiator<T4>) -> T5 {
			            T5(t4Builder: t4Builder)
			        }
			        func __safeDI_t4Builder(t5Builder: Instantiator<T5>, t4Builder: Instantiator<T4>?) -> T4 {
			            let x = X(t4Builder: t4Builder)
			            return T4(x: x, t5Builder: t5Builder, t2Builder: nil)
			        }
			        func __safeDI_make_t4Builder() -> Instantiator<T4> {
			            Instantiator<T4> {
			                __safeDI_t4Builder(t5Builder: __safeDI_make_t5Builder(), t4Builder: __safeDI_make_t4Builder())
			            }
			        }
			        func __safeDI_make_t5Builder() -> Instantiator<T5> {
			            Instantiator<T5> {
			                __safeDI_t5Builder(t4Builder: __safeDI_make_t4Builder())
			            }
			        }
			        let t4Builder = __safeDI_make_t4Builder()
			        let t5Builder = __safeDI_make_t5Builder()
			        let t3 = T3(t4Builder: t4Builder)
			        func __safeDI_t2Builder() -> T2 {
			            T2(t3: t3)
			        }
			        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
			        self.init(t2Builder: t2Builder, t4Builder: t4Builder, t5Builder: t5Builder, t3: t3)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesBuilderToTypeItBuilds_whenThatTypeRenamesItOnlyIfAvailableOnRequiredLoopBesideAReceiveLeftNilThroughAValue() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let t2Builder: Instantiator<T2>", "@Instantiated let t4Builder: Instantiator<T4>", "@Instantiated let t7Builder: Instantiator<T7>", "@Instantiated let t3: T3"),
			Self.type("T2", "@Received(onlyIfAvailable: true) let t3: T3?"),
			Self.type("T3", "@Received let t4Builder: Instantiator<T4>"),
			Self.type("T4", "@Received(fulfilledByDependencyNamed: \"t4Builder\", ofType: Instantiator<T4>.self, onlyIfAvailable: true) let mine: Instantiator<T4>?", "@Received let t7Builder: Instantiator<T7>", "@Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?"),
			Self.type("T7", "@Received let t4Builder: Instantiator<T4>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t7Builder(t4Builder: Instantiator<T4>) -> T7 {
			            T7(t4Builder: t4Builder)
			        }
			        func __safeDI_t4Builder(t4Builder: Instantiator<T4>?, t7Builder: Instantiator<T7>) -> T4 {
			            let mine: Instantiator<T4>? = t4Builder // Declared as T4.mine
			            return T4(mine: mine, t7Builder: t7Builder, t2Builder: nil)
			        }
			        func __safeDI_make_t4Builder() -> Instantiator<T4> {
			            Instantiator<T4> {
			                __safeDI_t4Builder(t4Builder: __safeDI_make_t4Builder(), t7Builder: __safeDI_make_t7Builder())
			            }
			        }
			        func __safeDI_make_t7Builder() -> Instantiator<T7> {
			            Instantiator<T7> {
			                __safeDI_t7Builder(t4Builder: __safeDI_make_t4Builder())
			            }
			        }
			        let t4Builder = __safeDI_make_t4Builder()
			        let t7Builder = __safeDI_make_t7Builder()
			        let t3 = T3(t4Builder: t4Builder)
			        func __safeDI_t2Builder() -> T2 {
			            T2(t3: t3)
			        }
			        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
			        self.init(t2Builder: t2Builder, t4Builder: t4Builder, t7Builder: t7Builder, t3: t3)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesBuilderToTypeItBuilds_whenThatTypeForwardsAValueBesideAReceiveLeftNilThroughAValue() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let t2Builder: Instantiator<T2>", "@Instantiated let t4Builder: Instantiator<T4>", "@Instantiated let t3: T3"),
			Self.type("T2", "@Received(onlyIfAvailable: true) let t3: T3?"),
			Self.type("T3", "@Received let t4Builder: Instantiator<T4>"),
			Self.type("T4", "@Forwarded let name: String", "@Received(onlyIfAvailable: true) let t4Builder: Instantiator<T4>?", "@Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t4Builder(name: String, t4Builder: Instantiator<T4>?) -> T4 {
			            T4(name: name, t4Builder: t4Builder, t2Builder: nil)
			        }
			        func __safeDI_make_t4Builder() -> Instantiator<T4> {
			            Instantiator<T4> {
			                __safeDI_t4Builder(name: $0, t4Builder: __safeDI_make_t4Builder())
			            }
			        }
			        let t4Builder = __safeDI_make_t4Builder()
			        let t3 = T3(t4Builder: t4Builder)
			        func __safeDI_t2Builder() -> T2 {
			            T2(t3: t3)
			        }
			        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
			        self.init(t2Builder: t2Builder, t4Builder: t4Builder, t3: t3)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesErasedBuilderToTypeItBuilds_whenThatTypeReceivesItOnlyIfAvailableBesideAReceiveLeftNilThroughAValue() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"public protocol P4 {}",
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let t2Builder: Instantiator<T2>", "@Instantiated(fulfilledByType: \"T4\") let t4Builder: ErasedInstantiator<(), any P4>", "@Instantiated let t3: T3"),
			Self.type("T2", "@Received(onlyIfAvailable: true) let t3: T3?"),
			Self.type("T3", "@Received let t4Builder: ErasedInstantiator<(), any P4>"),
			Self.type("T4", "@Received(onlyIfAvailable: true) let t4Builder: ErasedInstantiator<(), any P4>?", "@Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?", conformances: ", P4"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t4Builder(t4Builder: ErasedInstantiator<(), any P4>?) -> T4 {
			            T4(t4Builder: t4Builder, t2Builder: nil)
			        }
			        func __safeDI_make_t4Builder() -> ErasedInstantiator<(), any P4> {
			            ErasedInstantiator<(), any P4> {
			                __safeDI_t4Builder(t4Builder: __safeDI_make_t4Builder())
			            }
			        }
			        let t4Builder = __safeDI_make_t4Builder()
			        let t3 = T3(t4Builder: t4Builder)
			        func __safeDI_t2Builder() -> T2 {
			            T2(t3: t3)
			        }
			        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
			        self.init(t2Builder: t2Builder, t4Builder: t4Builder, t3: t3)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsSendableCaptureError_whenTypeInsideSendableBuilderReceivesBuilderThatIsNotSendableOnlyIfAvailableBesideAReceiveLeftNilThroughAValue() async {
		// `Inner`, built in `T4`'s tree by a `Sendable` builder, receives `t4Builder` only if available: given, as it is
		// without `T4`'s receive of `t2Builder`, so the same error as there.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Inner.swift"]):7:5: error: @Received property `t4Builder: Instantiator<T4>?` cannot be received inside a `@Sendable` function in chain: Root -> T4 -> Inner. SafeDI builds `innerBuilder: SendableInstantiator<Inner>` on `T4` in a `@Sendable` function, which cannot capture `t4Builder: Instantiator<T4>` on `Root`, because `Instantiator<T4>` is not `Sendable`. Declare `t4Builder` on `Root`, and this property, as `SendableInstantiator<T4>` to fix. `SendableInstantiator<T4>` builds `T4` in a `@Sendable` function, so what the tree of `T4` receives from outside that function must be `Sendable` too.
				\(fixtures["Root.swift"]):10:5: note: `t4Builder: Instantiator<T4>` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(swiftFileContent: [
				Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let t2Builder: Instantiator<T2>", "@Instantiated let t4Builder: Instantiator<T4>", "@Instantiated let t3: T3"),
				Self.type("T2", "@Received(onlyIfAvailable: true) let t3: T3?"),
				Self.type("T3", "@Received let t4Builder: Instantiator<T4>"),
				Self.type("T4", "@Instantiated let innerBuilder: SendableInstantiator<Inner>", "@Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?"),
				Self.type("Inner", "@Received(onlyIfAvailable: true) let t4Builder: Instantiator<T4>?"),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsSendableCaptureError_whenTypeInsideSendableBuilderReceivesBuilderThatIsNotSendableOnlyIfAvailableInsideTreeItBuilds() async {
		// `Inner`, built in `T4`'s tree by a `Sendable` builder, receives `t4Builder` only if available: given, so the
		// `Sendable` capture error, as the same receive is outside the instantiator's own tree.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Inner.swift"]):7:5: error: @Received property `t4Builder: Instantiator<T4>?` cannot be received inside a `@Sendable` function in chain: Root -> T4 -> Inner. SafeDI builds `innerBuilder: SendableInstantiator<Inner>` on `T4` in a `@Sendable` function, which cannot capture `t4Builder: Instantiator<T4>` on `Root`, because `Instantiator<T4>` is not `Sendable`. Declare `t4Builder` on `Root`, and this property, as `SendableInstantiator<T4>` to fix. `SendableInstantiator<T4>` builds `T4` in a `@Sendable` function, so what the tree of `T4` receives from outside that function must be `Sendable` too.
				\(fixtures["Root.swift"]):7:5: note: `t4Builder: Instantiator<T4>` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(swiftFileContent: [
				Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let t4Builder: Instantiator<T4>"),
				Self.type("T4", "@Instantiated let innerBuilder: SendableInstantiator<Inner>"),
				Self.type("Inner", "@Received(onlyIfAvailable: true) let t4Builder: Instantiator<T4>?"),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Tests – Builders whose functions take cycle parameters

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsOwnBuilderWithOwnParameters_whenLoopMemberFunctionTakesCycleParameter() async throws {
		// `Step` declares its own `session` and closes a cycle on `screenBuilder`, so `__safeDI_screenBuilder` takes `session`. `Detail` and `History` receive `screenBuilder` inside its tree.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Session"),
			Self.type("Settings"),
			Self.type("Screen", "@Received let session: Session", "@Received let settings: Settings", "@Instantiated let stepBuilder: Instantiator<Step>", "@Instantiated let detail: Detail", "@Instantiated let history: LazilyInstantiated<History>"),
			Self.type("Detail", "@Received let screenBuilder: Instantiator<Screen>"),
			Self.type("History", "@Received let session: Session", "@Received let screenBuilder: Instantiator<Screen>"),
			Self.type("Step", "@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>"),
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let session: Session", "@Instantiated let settings: LazilyInstantiated<Settings>", "@Instantiated let screenBuilder: Instantiator<Screen>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let session = Session()
			        func __safeDI_settings() -> Settings {
			            Settings()
			        }
			        let settings = LazilyInstantiated<Settings>(__safeDI_settings)
			        func __safeDI_screenBuilder(session: Session, screenBuilder: Instantiator<Screen>) -> Screen {
			            let stepBuilder = Instantiator<Step>(__safeDI_stepBuilder)
			            let detail = Detail(screenBuilder: screenBuilder)
			            let history = LazilyInstantiated<History> {
			                __safeDI_history(session: session, screenBuilder: screenBuilder)
			            }
			            return Screen(session: session, settings: settings.instance, stepBuilder: stepBuilder, detail: detail, history: history)
			        }
			        func __safeDI_stepBuilder() -> Step {
			            let session = Session()
			            func __safeDI_make_screenBuilder_() -> Instantiator<Screen> {
			                Instantiator<Screen> {
			                    __safeDI_screenBuilder(session: session, screenBuilder: __safeDI_make_screenBuilder_())
			                }
			            }
			            let screenBuilder = __safeDI_make_screenBuilder_()
			            return Step(session: session, screenBuilder: screenBuilder)
			        }
			        func __safeDI_history(session: Session, screenBuilder: Instantiator<Screen>) -> History {
			            History(session: session, screenBuilder: screenBuilder)
			        }
			        func __safeDI_make_screenBuilder() -> Instantiator<Screen> {
			            Instantiator<Screen> {
			                __safeDI_screenBuilder(session: session, screenBuilder: __safeDI_make_screenBuilder())
			            }
			        }
			        let screenBuilder = __safeDI_make_screenBuilder()
			        self.init(session: session, settings: settings, screenBuilder: screenBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesMakeFunctionApart_whenSiblingsBuilderFunctionHasItsName() async throws {
		// `Root` declares `make_screenBuilder`, whose builder function is `__safeDI_make_screenBuilder`, so the function that makes `screenBuilder` takes another name.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Session"),
			Self.type("Other"),
			Self.type("Screen", "@Received let session: Session", "@Instantiated let stepBuilder: Instantiator<Step>", "@Instantiated let detail: Detail"),
			Self.type("Detail", "@Received let screenBuilder: Instantiator<Screen>"),
			Self.type("Step", "@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>"),
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let make_screenBuilder: Instantiator<Other>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let session = Session()
			        func __safeDI_screenBuilder(session: Session, screenBuilder: Instantiator<Screen>) -> Screen {
			            let stepBuilder = Instantiator<Step>(__safeDI_stepBuilder)
			            let detail = Detail(screenBuilder: screenBuilder)
			            return Screen(session: session, stepBuilder: stepBuilder, detail: detail)
			        }
			        func __safeDI_stepBuilder() -> Step {
			            let session = Session()
			            func __safeDI_make_screenBuilder_3() -> Instantiator<Screen> {
			                Instantiator<Screen> {
			                    __safeDI_screenBuilder(session: session, screenBuilder: __safeDI_make_screenBuilder_3())
			                }
			            }
			            let screenBuilder = __safeDI_make_screenBuilder_3()
			            return Step(session: session, screenBuilder: screenBuilder)
			        }
			        func __safeDI_make_screenBuilder_() -> Instantiator<Screen> {
			            Instantiator<Screen> {
			                __safeDI_screenBuilder(session: session, screenBuilder: __safeDI_make_screenBuilder_())
			            }
			        }
			        let screenBuilder = __safeDI_make_screenBuilder_()
			        func __safeDI_make_screenBuilder() -> Other {
			            Other()
			        }
			        let make_screenBuilder = Instantiator<Other>(__safeDI_make_screenBuilder)
			        self.init(session: session, screenBuilder: screenBuilder, make_screenBuilder: make_screenBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesMakeFunctionApart_whenCycleClosingScopeBeneathRefersToEnclosingFunctionOfItsName() async throws {
		// `Shell` declares `make_screenBuilder`, whose builder function `__safeDI_make_screenBuilder` encloses `Flow`'s body, and `Tail`, beneath that body, closes a cycle on it by name, so the function that makes `screenBuilder` takes another name.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Session"),
			Self.type("Screen", "@Received let session: Session", "@Instantiated let stepBuilder: Instantiator<Step>", "@Instantiated let detail: Detail"),
			Self.type("Detail", "@Received let screenBuilder: Instantiator<Screen>"),
			Self.type("Step", "@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>"),
			Self.type("Tail", "@Instantiated let make_screenBuilder: Instantiator<Flow>"),
			Self.type("Flow", "@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let tail: Tail"),
			Self.type("Shell", attributes: "(isRoot: true)", "@Instantiated let make_screenBuilder: Instantiator<Flow>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Shell+SafeDI.swift": generatedFileHeader + """
			extension Shell {
			    public convenience init() {
			        func __safeDI_make_screenBuilder() -> Flow {
			            let session = Session()
			            func __safeDI_make_screenBuilder_() -> Instantiator<Screen> {
			                Instantiator<Screen> {
			                    __safeDI_screenBuilder(session: session, screenBuilder: __safeDI_make_screenBuilder_())
			                }
			            }
			            let screenBuilder = __safeDI_make_screenBuilder_()
			            let tail: Tail = __safeDI_tail()
			            return Flow(session: session, screenBuilder: screenBuilder, tail: tail)
			        }
			        func __safeDI_tail() -> Tail {
			            let make_screenBuilder = Instantiator<Flow>(__safeDI_make_screenBuilder)
			            return Tail(make_screenBuilder: make_screenBuilder)
			        }
			        func __safeDI_screenBuilder(session: Session, screenBuilder: Instantiator<Screen>) -> Screen {
			            let stepBuilder = Instantiator<Step>(__safeDI_stepBuilder)
			            let detail = Detail(screenBuilder: screenBuilder)
			            return Screen(session: session, stepBuilder: stepBuilder, detail: detail)
			        }
			        func __safeDI_stepBuilder() -> Step {
			            let session = Session()
			            func __safeDI_make_screenBuilder_3() -> Instantiator<Screen> {
			                Instantiator<Screen> {
			                    __safeDI_screenBuilder(session: session, screenBuilder: __safeDI_make_screenBuilder_3())
			                }
			            }
			            let screenBuilder = __safeDI_make_screenBuilder_3()
			            return Step(session: session, screenBuilder: screenBuilder)
			        }
			        let make_screenBuilder = Instantiator<Flow>(__safeDI_make_screenBuilder)
			        self.init(make_screenBuilder: make_screenBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesMakeFunctionApart_whenAnotherMembersBodyDeclaresBuilderFunctionOfItsName() async throws {
		// `Peer`, on the loop with `screenBuilder`, declares `make_screenBuilder`, whose builder function in `__safeDI_peerBuilder`'s body has the name of the function that makes `screenBuilder`, so one of the two takes another name.
		let fixture = [
			Self.type("Session"),
			Self.type("Other"),
			Self.type("Screen", "@Received let session: Session", "@Instantiated let stepBuilder: Instantiator<Step>", "@Instantiated let detail: Detail"),
			Self.type("Detail", "@Received let peerBuilder: Instantiator<Peer>"),
			Self.type("Peer", "@Received let screenBuilder: Instantiator<Screen>", "@Instantiated let make_screenBuilder: Instantiator<Other>"),
			Self.type("Step", "@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>"),
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let peerBuilder: Instantiator<Peer>"),
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let session = Session()
			        func __safeDI_screenBuilder(session: Session, peerBuilder: Instantiator<Peer>) -> Screen {
			            let stepBuilder = Instantiator<Step> {
			                __safeDI_stepBuilder(peerBuilder: peerBuilder)
			            }
			            let detail = Detail(peerBuilder: peerBuilder)
			            return Screen(session: session, stepBuilder: stepBuilder, detail: detail)
			        }
			        func __safeDI_stepBuilder(peerBuilder: Instantiator<Peer>) -> Step {
			            let session = Session()
			            let screenBuilder = Instantiator<Screen> {
			                __safeDI_screenBuilder(session: session, peerBuilder: peerBuilder)
			            }
			            return Step(session: session, screenBuilder: screenBuilder)
			        }
			        func __safeDI_peerBuilder(screenBuilder: Instantiator<Screen>) -> Peer {
			            let make_screenBuilder = Instantiator<Other>(__safeDI_make_screenBuilder)
			            return Peer(screenBuilder: screenBuilder, make_screenBuilder: make_screenBuilder)
			        }
			        func __safeDI_make_screenBuilder() -> Other {
			            Other()
			        }
			        func __safeDI_make_screenBuilder_() -> Instantiator<Screen> {
			            Instantiator<Screen> {
			                __safeDI_screenBuilder(session: session, peerBuilder: __safeDI_make_peerBuilder())
			            }
			        }
			        func __safeDI_make_peerBuilder() -> Instantiator<Peer> {
			            Instantiator<Peer> {
			                __safeDI_peerBuilder(screenBuilder: __safeDI_make_screenBuilder_())
			            }
			        }
			        let screenBuilder = __safeDI_make_screenBuilder_()
			        let peerBuilder = __safeDI_make_peerBuilder()
			        self.init(session: session, screenBuilder: screenBuilder, peerBuilder: peerBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_spellsMakeFunctionAsRawIdentifier_whenLoopMembersLabelIsRawIdentifier() async throws {
		let fixture = [
			Self.type("Session"),
			Self.type("Screen", "@Received let `c d`: Session", "@Instantiated let `a b`: Instantiator<Step>", "@Instantiated let detail: Detail"),
			Self.type("Detail", "@Received let `some thing`: Instantiator<Screen>", "@Received let peer: Instantiator<Peer>"),
			Self.type("Peer", "@Received let `some thing`: Instantiator<Screen>"),
			Self.type("Step", "@Instantiated let `c d`: Session", "@Instantiated let `some thing`: Instantiator<Screen>"),
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let `c d`: Session", "@Instantiated let `some thing`: Instantiator<Screen>", "@Instantiated let peer: Instantiator<Peer>"),
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let `c d` = Session()
			        func `__safeDI_some thing`(`c d`: Session, `some thing`: Instantiator<Screen>, peer: Instantiator<Peer>) -> Screen {
			            let `a b` = Instantiator<Step> {
			                `__safeDI_a b`(peer: peer)
			            }
			            let detail = Detail(`some thing`: `some thing`, peer: peer)
			            return Screen(`c d`: `c d`, `a b`: `a b`, detail: detail)
			        }
			        func `__safeDI_a b`(peer: Instantiator<Peer>) -> Step {
			            let `c d` = Session()
			            func `__safeDI_make_some thing_`() -> Instantiator<Screen> {
			                Instantiator<Screen> {
			                    `__safeDI_some thing`(`c d`: `c d`, `some thing`: `__safeDI_make_some thing_`(), peer: peer)
			                }
			            }
			            let `some thing` = `__safeDI_make_some thing_`()
			            return Step(`c d`: `c d`, `some thing`: `some thing`)
			        }
			        func __safeDI_peer(`some thing`: Instantiator<Screen>) -> Peer {
			            Peer(`some thing`: `some thing`)
			        }
			        func `__safeDI_make_some thing`() -> Instantiator<Screen> {
			            Instantiator<Screen> {
			                `__safeDI_some thing`(`c d`: `c d`, `some thing`: `__safeDI_make_some thing`(), peer: __safeDI_make_peer())
			            }
			        }
			        func __safeDI_make_peer() -> Instantiator<Peer> {
			            Instantiator<Peer> {
			                __safeDI_peer(`some thing`: `__safeDI_make_some thing`())
			            }
			        }
			        let `some thing` = `__safeDI_make_some thing`()
			        let peer = __safeDI_make_peer()
			        self.init(`c d`: `c d`, `some thing`: `some thing`, peer: peer)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_wrapsMakeFunctionPassingDeclaringScopesValue_whenReceiverForwardsValueOfCycleParametersLabel() async throws {
		// `A` forwards a `session` of its own, which must not reach the `B` it builds: `__safeDI_bBuilder` takes `session` as a parameter, and `__safeDI_make_bBuilder` passes the root's.
		let fixture = [
			Self.type("Session"),
			"""
			@Instantiable
			public final class A: Instantiable {
			    public init(session: Session, bBuilder: Instantiator<B>) {
			        self.session = session
			        self.bBuilder = bBuilder
			    }

			    @Forwarded let session: Session
			    @Received let bBuilder: Instantiator<B>
			}
			""",
			Self.type("B", "@Received let session: Session", "@Received let aBuilder: Instantiator<A>", "@Instantiated let stepBuilder: Instantiator<Step>"),
			Self.type("Step", "@Instantiated let session: Session", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let session: Session", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"),
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let session = Session()
			        func __safeDI_bBuilder(session: Session, aBuilder: Instantiator<A>) -> B {
			            let stepBuilder = Instantiator<Step> {
			                __safeDI_stepBuilder(aBuilder: aBuilder)
			            }
			            return B(session: session, aBuilder: aBuilder, stepBuilder: stepBuilder)
			        }
			        func __safeDI_stepBuilder(aBuilder: Instantiator<A>) -> Step {
			            let session = Session()
			            let bBuilder = Instantiator<B> {
			                __safeDI_bBuilder(session: session, aBuilder: aBuilder)
			            }
			            return Step(session: session, bBuilder: bBuilder)
			        }
			        func __safeDI_aBuilder(session: Session, bBuilder: Instantiator<B>) -> A {
			            A(session: session, bBuilder: bBuilder)
			        }
			        func __safeDI_make_aBuilder() -> Instantiator<A> {
			            Instantiator<A> {
			                __safeDI_aBuilder(session: $0, bBuilder: __safeDI_make_bBuilder())
			            }
			        }
			        func __safeDI_make_bBuilder() -> Instantiator<B> {
			            Instantiator<B> {
			                __safeDI_bBuilder(session: session, aBuilder: __safeDI_make_aBuilder())
			            }
			        }
			        let aBuilder = __safeDI_make_aBuilder()
			        let bBuilder = __safeDI_make_bBuilder()
			        self.init(session: session, aBuilder: aBuilder, bBuilder: bBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_wrapsLoopMemberCycleArgumentInsideMakeFunction_whenCycleParameterIsMemberOfSameLoop() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Other", "@Received let screenBuilder: Instantiator<Screen>"),
			Self.type("Detail", "@Received let otherBuilder: Instantiator<Other>"),
			Self.type("Screen", "@Instantiated let detail: Detail", "@Instantiated let stepBuilder: Instantiator<Step>"),
			Self.type("Step", "@Instantiated let otherBuilder: Instantiator<Other>", "@Instantiated let screenBuilder: Instantiator<Screen>"),
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let otherBuilder: Instantiator<Other>", "@Instantiated let screenBuilder: Instantiator<Screen>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_otherBuilder(screenBuilder: Instantiator<Screen>) -> Other {
			            Other(screenBuilder: screenBuilder)
			        }
			        func __safeDI_screenBuilder(otherBuilder: Instantiator<Other>) -> Screen {
			            let detail = Detail(otherBuilder: otherBuilder)
			            let stepBuilder = Instantiator<Step>(__safeDI_stepBuilder)
			            return Screen(detail: detail, stepBuilder: stepBuilder)
			        }
			        func __safeDI_stepBuilder() -> Step {
			            func __safeDI_make_otherBuilder_() -> Instantiator<Other> {
			                Instantiator<Other> {
			                    __safeDI_otherBuilder(screenBuilder: __safeDI_make_screenBuilder_())
			                }
			            }
			            func __safeDI_make_screenBuilder_() -> Instantiator<Screen> {
			                Instantiator<Screen> {
			                    __safeDI_screenBuilder(otherBuilder: __safeDI_make_otherBuilder_())
			                }
			            }
			            let otherBuilder = __safeDI_make_otherBuilder_()
			            let screenBuilder = __safeDI_make_screenBuilder_()
			            return Step(otherBuilder: otherBuilder, screenBuilder: screenBuilder)
			        }
			        func __safeDI_make_otherBuilder() -> Instantiator<Other> {
			            Instantiator<Other> {
			                __safeDI_otherBuilder(screenBuilder: __safeDI_make_screenBuilder())
			            }
			        }
			        func __safeDI_make_screenBuilder() -> Instantiator<Screen> {
			            Instantiator<Screen> {
			                __safeDI_screenBuilder(otherBuilder: __safeDI_make_otherBuilder())
			            }
			        }
			        let otherBuilder = __safeDI_make_otherBuilder()
			        let screenBuilder = __safeDI_make_screenBuilder()
			        self.init(otherBuilder: otherBuilder, screenBuilder: screenBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_wrapsNestedCloserThroughMakeFunction_whenMateIsDeclaredAfterMember() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Screen", "@Received let otherBuilder: Instantiator<Other>", "@Instantiated let stepBuilder: Instantiator<Step>"),
			Self.type("Other", "@Received let screenBuilder: Instantiator<Screen>"),
			Self.type("Step", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let otherBuilder: Instantiator<Other>"),
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let otherBuilder: Instantiator<Other>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_screenBuilder(otherBuilder: Instantiator<Other>) -> Screen {
			            let stepBuilder = Instantiator<Step>(__safeDI_stepBuilder)
			            return Screen(otherBuilder: otherBuilder, stepBuilder: stepBuilder)
			        }
			        func __safeDI_stepBuilder() -> Step {
			            func __safeDI_make_screenBuilder_() -> Instantiator<Screen> {
			                Instantiator<Screen> {
			                    __safeDI_screenBuilder(otherBuilder: __safeDI_make_otherBuilder_())
			                }
			            }
			            func __safeDI_make_otherBuilder_() -> Instantiator<Other> {
			                Instantiator<Other> {
			                    __safeDI_otherBuilder(screenBuilder: __safeDI_make_screenBuilder_())
			                }
			            }
			            let screenBuilder = __safeDI_make_screenBuilder_()
			            let otherBuilder = __safeDI_make_otherBuilder_()
			            return Step(screenBuilder: screenBuilder, otherBuilder: otherBuilder)
			        }
			        func __safeDI_otherBuilder(screenBuilder: Instantiator<Screen>) -> Other {
			            Other(screenBuilder: screenBuilder)
			        }
			        func __safeDI_make_screenBuilder() -> Instantiator<Screen> {
			            Instantiator<Screen> {
			                __safeDI_screenBuilder(otherBuilder: __safeDI_make_otherBuilder())
			            }
			        }
			        func __safeDI_make_otherBuilder() -> Instantiator<Other> {
			            Instantiator<Other> {
			                __safeDI_otherBuilder(screenBuilder: __safeDI_make_screenBuilder())
			            }
			        }
			        let screenBuilder = __safeDI_make_screenBuilder()
			        let otherBuilder = __safeDI_make_otherBuilder()
			        self.init(screenBuilder: screenBuilder, otherBuilder: otherBuilder)
			    }
			}
			""",
		])
	}

	/// The loop of `generate_wrapsNestedCloserThroughMakeFunction_whenMateIsDeclaredAfterMember` beneath `Holder`, which the
	/// root builds in a `@Sendable` function and in a plain one: each twin's `Holder` function makes its
	/// loop's builders itself, and the plain twin's functions are named apart from the `@Sendable` twin's.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesMakeFunctionsApart_whenSendableAndPlainTwinsOfLoopAreDeclaredAtTheRoot() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Screen", "@Received let otherBuilder: Instantiator<Other>", "@Instantiated let stepBuilder: Instantiator<Step>"),
			Self.type("Other", "@Received let screenBuilder: Instantiator<Screen>"),
			Self.type("Step", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let otherBuilder: Instantiator<Other>"),
			Self.type("Holder", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let otherBuilder: Instantiator<Other>"),
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let holderBuilder: SendableInstantiator<Holder>", "@Instantiated let holder: Holder"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        @Sendable nonisolated func __safeDI_screenBuilder(otherBuilder: Instantiator<Other>) -> Screen {
			            let stepBuilder = Instantiator<Step>(__safeDI_stepBuilder)
			            return Screen(otherBuilder: otherBuilder, stepBuilder: stepBuilder)
			        }
			        @Sendable nonisolated func __safeDI_stepBuilder() -> Step {
			            func __safeDI_make_screenBuilder_() -> Instantiator<Screen> {
			                Instantiator<Screen> {
			                    __safeDI_screenBuilder(otherBuilder: __safeDI_make_otherBuilder_())
			                }
			            }
			            func __safeDI_make_otherBuilder_() -> Instantiator<Other> {
			                Instantiator<Other> {
			                    __safeDI_otherBuilder(screenBuilder: __safeDI_make_screenBuilder_())
			                }
			            }
			            let screenBuilder = __safeDI_make_screenBuilder_()
			            let otherBuilder = __safeDI_make_otherBuilder_()
			            return Step(screenBuilder: screenBuilder, otherBuilder: otherBuilder)
			        }
			        @Sendable nonisolated func __safeDI_otherBuilder(screenBuilder: Instantiator<Screen>) -> Other {
			            Other(screenBuilder: screenBuilder)
			        }
			        @Sendable nonisolated func __safeDI_holderBuilder() -> Holder {
			            func __safeDI_make_screenBuilder() -> Instantiator<Screen> {
			                Instantiator<Screen> {
			                    __safeDI_screenBuilder(otherBuilder: __safeDI_make_otherBuilder())
			                }
			            }
			            func __safeDI_make_otherBuilder() -> Instantiator<Other> {
			                Instantiator<Other> {
			                    __safeDI_otherBuilder(screenBuilder: __safeDI_make_screenBuilder())
			                }
			            }
			            let screenBuilder = __safeDI_make_screenBuilder()
			            let otherBuilder = __safeDI_make_otherBuilder()
			            return Holder(screenBuilder: screenBuilder, otherBuilder: otherBuilder)
			        }
			        let holderBuilder = SendableInstantiator<Holder>(__safeDI_holderBuilder)
			        func __safeDI_screenBuilder_(otherBuilder: Instantiator<Other>) -> Screen {
			            let stepBuilder = Instantiator<Step>(__safeDI_stepBuilder_)
			            return Screen(otherBuilder: otherBuilder, stepBuilder: stepBuilder)
			        }
			        func __safeDI_stepBuilder_() -> Step {
			            func __safeDI_make_screenBuilder_4() -> Instantiator<Screen> {
			                Instantiator<Screen> {
			                    __safeDI_screenBuilder_(otherBuilder: __safeDI_make_otherBuilder_4())
			                }
			            }
			            func __safeDI_make_otherBuilder_4() -> Instantiator<Other> {
			                Instantiator<Other> {
			                    __safeDI_otherBuilder_(screenBuilder: __safeDI_make_screenBuilder_4())
			                }
			            }
			            let screenBuilder = __safeDI_make_screenBuilder_4()
			            let otherBuilder = __safeDI_make_otherBuilder_4()
			            return Step(screenBuilder: screenBuilder, otherBuilder: otherBuilder)
			        }
			        func __safeDI_otherBuilder_(screenBuilder: Instantiator<Screen>) -> Other {
			            Other(screenBuilder: screenBuilder)
			        }
			        func __safeDI_holder() -> Holder {
			            func __safeDI_make_screenBuilder_3() -> Instantiator<Screen> {
			                Instantiator<Screen> {
			                    __safeDI_screenBuilder_(otherBuilder: __safeDI_make_otherBuilder_3())
			                }
			            }
			            func __safeDI_make_otherBuilder_3() -> Instantiator<Other> {
			                Instantiator<Other> {
			                    __safeDI_otherBuilder_(screenBuilder: __safeDI_make_screenBuilder_3())
			                }
			            }
			            let screenBuilder = __safeDI_make_screenBuilder_3()
			            let otherBuilder = __safeDI_make_otherBuilder_3()
			            return Holder(screenBuilder: screenBuilder, otherBuilder: otherBuilder)
			        }
			        let holder: Holder = __safeDI_holder()
			        self.init(holderBuilder: holderBuilder, holder: holder)
			    }
			}
			""",
		])
	}

	/// The loop of `generate_wrapsNestedCloserThroughMakeFunction_whenMateIsDeclaredAfterMember`, whose closer on
	/// `Screen` beneath `Step` makes `Other` again rather than passing `nil` for it, as 2.4.5's code does: the root builds
	/// 2.4.5's values.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_builds245Values_whenNestedCloserIsWrappedThroughMakeFunctionAndMateIsDeclaredAfterMember() async throws {
		let fixtureFiles = ["Root.swift": [
			Self.type("Screen", "@Received let otherBuilder: Instantiator<Other>", "@Instantiated let stepBuilder: Instantiator<Step>"),
			Self.type("Other", "@Received let screenBuilder: Instantiator<Screen>"),
			Self.type("Step", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let otherBuilder: Instantiator<Other>"),
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let otherBuilder: Instantiator<Other>"),
		].joined(separator: "\n") + "\n"]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		// 2.4.5 writes `Step`'s function inside `Screen`'s, and `Other`'s inside each level that builds it.
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_screenBuilder(otherBuilder: Instantiator<Other>) -> Screen {
			            func __safeDI_stepBuilder() -> Step {
			                func __safeDI_screenBuilder_received() -> Screen {
			                    let otherBuilder = Instantiator<Other>(__safeDI_otherBuilder)
			                    return __safeDI_screenBuilder(otherBuilder: otherBuilder)
			                }
			                let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
			                func __safeDI_otherBuilder() -> Other {
			                    let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
			                    return Other(screenBuilder: screenBuilder)
			                }
			                let otherBuilder = Instantiator<Other>(__safeDI_otherBuilder)
			                return Step(screenBuilder: screenBuilder, otherBuilder: otherBuilder)
			            }
			            let stepBuilder = Instantiator<Step>(__safeDI_stepBuilder)
			            return Screen(otherBuilder: otherBuilder, stepBuilder: stepBuilder)
			        }
			        func __safeDI_screenBuilder_received() -> Screen {
			            let otherBuilder = Instantiator<Other>(__safeDI_otherBuilder)
			            return __safeDI_screenBuilder(otherBuilder: otherBuilder)
			        }
			        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
			        func __safeDI_otherBuilder() -> Other {
			            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
			            return Other(screenBuilder: screenBuilder)
			        }
			        let otherBuilder = Instantiator<Other>(__safeDI_otherBuilder)
			        self.init(screenBuilder: screenBuilder, otherBuilder: otherBuilder)
			    }
			}
			"""]) { $1 }),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// A loop whose level `Level` is built only beneath the member `Member`, which the root builds with no mate: each
	/// type has one function in the root's body, and `Mate`'s takes the `Member` builder that `Level` makes. The root builds
	/// 2.4.5's values.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_builds245Values_whenMatesFunctionAtRootTakesBuilderOfMemberTheRootBuildsWithNoMate() async throws {
		let fixtureFiles = ["Root.swift": """
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(memberBuilder: Instantiator<Member>) {
		        self.memberBuilder = memberBuilder
		    }

		    @Instantiated let memberBuilder: Instantiator<Member>
		}

		@Instantiable
		public final class Member: Instantiable {
		    public init(mateBuilder: Instantiator<Mate>?, levelBuilder: Instantiator<Level>) {
		        self.mateBuilder = mateBuilder
		        self.levelBuilder = levelBuilder
		    }

		    @Received(onlyIfAvailable: true) let mateBuilder: Instantiator<Mate>?
		    @Instantiated let levelBuilder: Instantiator<Level>
		}

		@Instantiable
		public final class Mate: Instantiable {
		    public init(memberBuilder: Instantiator<Member>) {
		        self.memberBuilder = memberBuilder
		    }

		    @Received let memberBuilder: Instantiator<Member>
		}

		@Instantiable
		public final class Level: Instantiable {
		    public init(memberBuilder: Instantiator<Member>, mateBuilder: Instantiator<Mate>) {
		        self.memberBuilder = memberBuilder
		        self.mateBuilder = mateBuilder
		    }

		    @Instantiated let memberBuilder: Instantiator<Member>
		    @Instantiated let mateBuilder: Instantiator<Mate>
		}
		"""]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		// 2.4.5 writes `Level`'s function inside `Member`'s, and `Member`'s `_received` function and `Mate`'s inside `Level`'s.
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_memberBuilder(mateBuilder: Instantiator<Mate>?) -> Member {
			            func __safeDI_levelBuilder() -> Level {
			                func __safeDI_memberBuilder_received() -> Member {
			                    let mateBuilder = Instantiator<Mate>(__safeDI_mateBuilder)
			                    return __safeDI_memberBuilder(mateBuilder: mateBuilder)
			                }
			                let memberBuilder = Instantiator<Member>(__safeDI_memberBuilder_received)
			                func __safeDI_mateBuilder() -> Mate {
			                    let memberBuilder = Instantiator<Member>(__safeDI_memberBuilder_received)
			                    return Mate(memberBuilder: memberBuilder)
			                }
			                let mateBuilder = Instantiator<Mate>(__safeDI_mateBuilder)
			                return Level(memberBuilder: memberBuilder, mateBuilder: mateBuilder)
			            }
			            let levelBuilder = Instantiator<Level>(__safeDI_levelBuilder)
			            return Member(mateBuilder: mateBuilder, levelBuilder: levelBuilder)
			        }
			        let memberBuilder = Instantiator<Member> {
			            __safeDI_memberBuilder(mateBuilder: nil)
			        }
			        self.init(memberBuilder: memberBuilder)
			    }
			}
			"""]) { $1 }),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresMakeFunctionForEachMember_whenEachMemberFunctionTakesTheOtherAsCycleParameter() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("DetailA", "@Received let bBuilder: Instantiator<B>"),
			Self.type("DetailB", "@Received let aBuilder: Instantiator<A>"),
			Self.type("A", "@Instantiated let detail: DetailA", "@Instantiated let stepBuilder: Instantiator<StepA>"),
			Self.type("B", "@Instantiated let detail: DetailB", "@Instantiated let stepBuilder: Instantiator<StepB>"),
			Self.type("StepA", "@Instantiated let bBuilder: Instantiator<B>", "@Instantiated let aBuilder: Instantiator<A>"),
			Self.type("StepB", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_aBuilder(bBuilder: Instantiator<B>) -> A {
			            let detail = DetailA(bBuilder: bBuilder)
			            let stepBuilder = Instantiator<StepA>(__safeDI_stepBuilder)
			            return A(detail: detail, stepBuilder: stepBuilder)
			        }
			        func __safeDI_stepBuilder() -> StepA {
			            func __safeDI_make_bBuilder_() -> Instantiator<B> {
			                Instantiator<B> {
			                    __safeDI_bBuilder(aBuilder: __safeDI_make_aBuilder_())
			                }
			            }
			            func __safeDI_make_aBuilder_() -> Instantiator<A> {
			                Instantiator<A> {
			                    __safeDI_aBuilder(bBuilder: __safeDI_make_bBuilder_())
			                }
			            }
			            let bBuilder = __safeDI_make_bBuilder_()
			            let aBuilder = __safeDI_make_aBuilder_()
			            return StepA(bBuilder: bBuilder, aBuilder: aBuilder)
			        }
			        func __safeDI_bBuilder(aBuilder: Instantiator<A>) -> B {
			            let detail = DetailB(aBuilder: aBuilder)
			            let stepBuilder = Instantiator<StepB>(__safeDI_stepBuilder_)
			            return B(detail: detail, stepBuilder: stepBuilder)
			        }
			        func __safeDI_stepBuilder_() -> StepB {
			            func __safeDI_make_aBuilder_3() -> Instantiator<A> {
			                Instantiator<A> {
			                    __safeDI_aBuilder(bBuilder: __safeDI_make_bBuilder_3())
			                }
			            }
			            func __safeDI_make_bBuilder_3() -> Instantiator<B> {
			                Instantiator<B> {
			                    __safeDI_bBuilder(aBuilder: __safeDI_make_aBuilder_3())
			                }
			            }
			            let aBuilder = __safeDI_make_aBuilder_3()
			            let bBuilder = __safeDI_make_bBuilder_3()
			            return StepB(aBuilder: aBuilder, bBuilder: bBuilder)
			        }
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
			        self.init(aBuilder: aBuilder, bBuilder: bBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresSendableMakeFunction_whenSendableLoopMemberFunctionTakesCycleParameter() async throws {
		let fixture = [
			"""
			public protocol Screen: Sendable {
			    var session: Session { get }
			}
			""",
			Self.type("Session", conformances: ", Sendable"),
			"""
			@Instantiable
			public final class A: Screen, Instantiable, Sendable {
			    public init(session: Session, bBuilder: SendableErasedInstantiator<(), any Screen>) {
			        self.session = session
			        self.bBuilder = bBuilder
			    }

			    @Forwarded public let session: Session
			    @Received let bBuilder: SendableErasedInstantiator<(), any Screen>
			}
			""",
			Self.type("Step", "@Instantiated let session: Session", "@Instantiated(fulfilledByType: \"B\") let bBuilder: SendableErasedInstantiator<(), any Screen>", conformances: ", Sendable"),
			"""
			@Instantiable
			public final class B: Screen, Instantiable, Sendable {
			    public init(session: Session, aBuilder: SendableInstantiator<A>, stepBuilder: SendableInstantiator<Step>) {
			        self.session = session
			        self.aBuilder = aBuilder
			        self.stepBuilder = stepBuilder
			    }

			    @Received public let session: Session
			    @Received let aBuilder: SendableInstantiator<A>
			    @Instantiated let stepBuilder: SendableInstantiator<Step>
			}
			""",
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let session: Session", "@Instantiated let aBuilder: SendableInstantiator<A>", "@Instantiated(fulfilledByType: \"B\") let bBuilder: SendableErasedInstantiator<(), any Screen>", conformances: ", Sendable"),
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let session = Session()
			        @Sendable nonisolated func __safeDI_bBuilder(session: Session, aBuilder: SendableInstantiator<A>) -> B {
			            let stepBuilder = SendableInstantiator<Step> {
			                __safeDI_stepBuilder(aBuilder: aBuilder)
			            }
			            return B(session: session, aBuilder: aBuilder, stepBuilder: stepBuilder)
			        }
			        @Sendable nonisolated func __safeDI_stepBuilder(aBuilder: SendableInstantiator<A>) -> Step {
			            let session = Session()
			            let bBuilder = SendableErasedInstantiator<(), any Screen> {
			                __safeDI_bBuilder(session: session, aBuilder: aBuilder)
			            }
			            return Step(session: session, bBuilder: bBuilder)
			        }
			        @Sendable nonisolated func __safeDI_aBuilder(session: Session, bBuilder: SendableErasedInstantiator<(), any Screen>) -> A {
			            A(session: session, bBuilder: bBuilder)
			        }
			        @Sendable nonisolated func __safeDI_make_aBuilder() -> SendableInstantiator<A> {
			            SendableInstantiator<A> {
			                __safeDI_aBuilder(session: $0, bBuilder: __safeDI_make_bBuilder())
			            }
			        }
			        @Sendable nonisolated func __safeDI_make_bBuilder() -> SendableErasedInstantiator<(), any Screen> {
			            SendableErasedInstantiator<(), any Screen> {
			                __safeDI_bBuilder(session: session, aBuilder: __safeDI_make_aBuilder())
			            }
			        }
			        let aBuilder = __safeDI_make_aBuilder()
			        let bBuilder = __safeDI_make_bBuilder()
			        self.init(session: session, aBuilder: aBuilder, bBuilder: bBuilder)
			    }
			}
			""",
		])
	}

	// MARK: Tests – Receives through a cycle-closing scope

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsNothingInsideClosedOnBuildersTree_whenOnlyCycleClosingCallReceivesBuilderThroughRequiredRename() async throws {
		// The `B` inside `A` calls the enclosing `__safeDI_bBuilder`, which binds its own `aBuilder`: nothing in `A`'s function reads one.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("B", "@Instantiated let aBuilder: Instantiator<A>", "@Received(fulfilledByDependencyNamed: \"aBuilder\", ofType: Instantiator<A>.self) let aBuilderAlias: Instantiator<A>"),
			Self.type("A", "@Instantiated let bBuilder: Instantiator<B>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_bBuilder() -> B {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            let aBuilderAlias: Instantiator<A> = aBuilder // Declared as B.aBuilderAlias
			            return B(aBuilder: aBuilder, aBuilderAlias: aBuilderAlias)
			        }
			        func __safeDI_aBuilder() -> A {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            return A(bBuilder: bBuilder)
			        }
			        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			        self.init(bBuilder: bBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsNothingInsideClosedOnBuildersTree_whenOnlyCycleClosingCallReceivesBuilderThroughOnlyIfAvailableRename() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("B", "@Instantiated let aBuilder: Instantiator<A>", "@Received(fulfilledByDependencyNamed: \"aBuilder\", ofType: Instantiator<A>.self, onlyIfAvailable: true) let aBuilderAlias: Instantiator<A>?"),
			Self.type("A", "@Instantiated let bBuilder: Instantiator<B>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_bBuilder() -> B {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            let aBuilderAlias: Instantiator<A>? = aBuilder // Declared as B.aBuilderAlias
			            return B(aBuilder: aBuilder, aBuilderAlias: aBuilderAlias)
			        }
			        func __safeDI_aBuilder() -> A {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            return A(bBuilder: bBuilder)
			        }
			        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			        self.init(bBuilder: bBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsBuilderInsideItsOwnFunction_whenItsTypeReceivesItBesideCycleClosingCallThatReceivesItThroughRename() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("B", "@Instantiated let aBuilder: Instantiator<A>", "@Received(fulfilledByDependencyNamed: \"aBuilder\", ofType: Instantiator<A>.self, onlyIfAvailable: true) let aBuilderAlias: Instantiator<A>?"),
			Self.type("A", "@Instantiated let bBuilder: Instantiator<B>", "@Received let aBuilder: Instantiator<A>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_bBuilder() -> B {
			            func __safeDI_make_aBuilder() -> Instantiator<A> {
			                Instantiator<A> {
			                    __safeDI_aBuilder(aBuilder: __safeDI_make_aBuilder())
			                }
			            }
			            let aBuilder = __safeDI_make_aBuilder()
			            let aBuilderAlias: Instantiator<A>? = aBuilder // Declared as B.aBuilderAlias
			            return B(aBuilder: aBuilder, aBuilderAlias: aBuilderAlias)
			        }
			        func __safeDI_aBuilder(aBuilder: Instantiator<A>) -> A {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            return A(bBuilder: bBuilder, aBuilder: aBuilder)
			        }
			        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			        self.init(bBuilder: bBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsBuilderInsideItsOwnFunction_whenAnotherTypeInItsTreeReceivesItBesideCycleClosingCall() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("B", "@Instantiated let aBuilder: Instantiator<A>", "@Received(fulfilledByDependencyNamed: \"aBuilder\", ofType: Instantiator<A>.self) let aBuilderAlias: Instantiator<A>"),
			Self.type("A", "@Instantiated let bBuilder: Instantiator<B>", "@Instantiated let c: C"),
			Self.type("C", "@Received let aBuilder: Instantiator<A>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_bBuilder() -> B {
			            func __safeDI_make_aBuilder() -> Instantiator<A> {
			                Instantiator<A> {
			                    __safeDI_aBuilder(aBuilder: __safeDI_make_aBuilder())
			                }
			            }
			            let aBuilder = __safeDI_make_aBuilder()
			            let aBuilderAlias: Instantiator<A> = aBuilder // Declared as B.aBuilderAlias
			            return B(aBuilder: aBuilder, aBuilderAlias: aBuilderAlias)
			        }
			        func __safeDI_aBuilder(aBuilder: Instantiator<A>) -> A {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            let c = C(aBuilder: aBuilder)
			            return A(bBuilder: bBuilder, c: c)
			        }
			        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			        self.init(bBuilder: bBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_ordersRebindingsByFirstReceiveInItsTreeOfTypes_whenCycleClosingCallsTypeRenamesItsOwnBuilderFirst() async throws {
		// `A`'s function makes `aBuilder` and `xBuilder` again in the order its tree of types first receives each, depth first:
		// the `B` its body closes on comes first, and `X`, which `B` builds, receives `aBuilder` before `C` receives `xBuilder`.
		// The tree, which walks no further than a call that closes a cycle, orders them by `C`'s receives; the two orders build
		// the same values.
		let fixture = [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("B", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let xBuilder: Instantiator<X>", "@Received(fulfilledByDependencyNamed: \"aBuilder\", ofType: Instantiator<A>.self) let aBuilderAlias: Instantiator<A>"),
			Self.type("A", "@Instantiated let bBuilder: Instantiator<B>", "@Instantiated let c: C"),
			Self.type("C", "@Received let xBuilder: Instantiator<X>", "@Received let aBuilder: Instantiator<A>"),
			Self.type("X", "@Received let aBuilder: Instantiator<A>"),
		]
		// `Root`’s node records differ from its tree’s in text alone, which no longer gates a release: the records’ code builds
		// the tree’s values, which the end of the test compares.
		let output = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_bBuilder() -> B {
			            func __safeDI_make_aBuilder() -> Instantiator<A> {
			                Instantiator<A> {
			                    __safeDI_aBuilder(xBuilder: __safeDI_make_xBuilder(), aBuilder: __safeDI_make_aBuilder())
			                }
			            }
			            func __safeDI_make_xBuilder() -> Instantiator<X> {
			                Instantiator<X> {
			                    __safeDI_xBuilder(aBuilder: __safeDI_make_aBuilder())
			                }
			            }
			            let aBuilder = __safeDI_make_aBuilder()
			            let xBuilder = __safeDI_make_xBuilder()
			            let aBuilderAlias: Instantiator<A> = aBuilder // Declared as B.aBuilderAlias
			            return B(aBuilder: aBuilder, xBuilder: xBuilder, aBuilderAlias: aBuilderAlias)
			        }
			        func __safeDI_aBuilder(xBuilder: Instantiator<X>, aBuilder: Instantiator<A>) -> A {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            let c = C(xBuilder: xBuilder, aBuilder: aBuilder)
			            return A(bBuilder: bBuilder, c: c)
			        }
			        func __safeDI_xBuilder(aBuilder: Instantiator<A>) -> X {
			            X(aBuilder: aBuilder)
			        }
			        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			        self.init(bBuilder: bBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsValueBeforeBuilderThatReceivesIt_whenValuesTreeCallsEnclosingFunctionOfTypeThatRenamesTheBuilder() async throws {
		// The `B` inside `C` calls the enclosing `__safeDI_bBuilder`, whose rename reads the `aBuilder` that function binds, so
		// `c` waits on nothing and is built before `aBuilder`, whose `A` receives it.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("B", "@Instantiated let c: C", "@Instantiated let aBuilder: Instantiator<A>", "@Received(fulfilledByDependencyNamed: \"aBuilder\", ofType: Instantiator<A>.self) let aBuilderAlias: Instantiator<A>"),
			Self.type("C", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("A", "@Received let c: C"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_bBuilder() -> B {
			            let c: C = __safeDI_c()
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(c: c)
			            }
			            let aBuilderAlias: Instantiator<A> = aBuilder // Declared as B.aBuilderAlias
			            return B(c: c, aBuilder: aBuilder, aBuilderAlias: aBuilderAlias)
			        }
			        func __safeDI_c() -> C {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            return C(bBuilder: bBuilder)
			        }
			        func __safeDI_aBuilder(c: C) -> A {
			            A(c: c)
			        }
			        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			        self.init(bBuilder: bBuilder)
			    }
			}
			""",
		])
	}

	// MARK: Tests – Still rejected

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsDependencyCycleError_whenScreenReceivesRouterBuiltAsValueThatRequiresScreensBuilder() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Router.swift"]):7:5: error: Dependency cycle: @Instantiated `screenBuilder: Instantiator<Screen>` -> @Received `router: Router` -> @Received `screenBuilder: Instantiator<Screen>`. `screenBuilder: Instantiator<Screen>` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(swiftFileContent: [
				Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let router: Router", "@Instantiated let screenBuilder: Instantiator<Screen>"),
				Self.type("Router", "@Received let screenBuilder: Instantiator<Screen>"),
				Self.type("Screen", "@Received let router: Router"),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsDependencyCycleError_whenScreenReceivesLazilyInstantiatedRouterThatRequiresScreensBuilder() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Router.swift"]):7:5: error: Dependency cycle: @Instantiated `screenBuilder: Instantiator<Screen>` -> @Received `router: Router` -> @Received `screenBuilder: Instantiator<Screen>`. `screenBuilder: Instantiator<Screen>` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required. A lazily instantiated dependency is created once, so it cannot break a dependency cycle: `router: LazilyInstantiated<Router>` is validated as `router: Router`.
				"""
			},
		) {
			try await executeSafeDIToolTest(swiftFileContent: [
				Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let router: LazilyInstantiated<Router>", "@Instantiated let screenBuilder: Instantiator<Screen>"),
				Self.type("Router", "@Received let screenBuilder: Instantiator<Screen>"),
				Self.type("Screen", "@Received let router: LazilyInstantiated<Router>"),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsDependencyCycleError_whenConstantIsOnRingOfBuilders() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["B.swift"]):7:5: error: Dependency cycle: @Instantiated `aBuilder: Instantiator<A>` -> @Received `v: V` -> @Received `bBuilder: Instantiator<B>` -> @Received `aBuilder: Instantiator<A>`. `aBuilder: Instantiator<A>` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(swiftFileContent: [
				Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>", "@Instantiated let v: V"),
				Self.type("A", "@Received let v: V"),
				Self.type("V", "@Received let bBuilder: Instantiator<B>"),
				Self.type("B", "@Received let aBuilder: Instantiator<A>"),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsDependencyCycleError_whenTypeReceivesErasingRenameOfBuilderThatBuildsIt() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Screen.swift"]):7:5: error: Dependency cycle: @Instantiated `screenBuilder: Instantiator<Screen>` -> @Received `anyBuilder: AnyBuilder` -> @Received `screenBuilder: Instantiator<Screen>`. `screenBuilder: Instantiator<Screen>` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(swiftFileContent: [
				Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Received(fulfilledByDependencyNamed: \"screenBuilder\", ofType: Instantiator<Screen>.self, erasedToConcreteExistential: true) let anyBuilder: AnyBuilder"),
				Self.type("Screen", "@Received let anyBuilder: AnyBuilder"),
				"""
				public struct AnyBuilder {
				    public init(_ builder: Instantiator<Screen>) {}
				}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_reportsChainThroughValue_whenCircleOfBuildersSharesItsMembersWithCircleThroughValue() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["V.swift"]):7:5: error: Dependency cycle: @Instantiated `aBuilder: Instantiator<A>` -> @Received `v: V` -> @Received `aBuilder: Instantiator<A>`. `aBuilder: Instantiator<A>` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(swiftFileContent: [
				Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>", "@Instantiated let v: V"),
				Self.type("A", "@Received let bBuilder: Instantiator<B>", "@Received let v: V"),
				Self.type("B", "@Received let aBuilder: Instantiator<A>"),
				Self.type("V", "@Received let aBuilder: Instantiator<A>"),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsDependencyCycleError_whenLazilyInstantiatedValueIsReceivedInsideTheTreeItBuilds() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["B.swift"]):7:5: error: Dependency cycle: `A` -> `Instantiator<B>` -> `A`. `B` receives `a: LazilyInstantiated<A>`, which is still being built when `B` is built. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required. A lazily instantiated dependency is created once, so it cannot break a dependency cycle: `a: LazilyInstantiated<A>` is validated as `a: A`.
				\(fixtures["A.swift"]):1:1: note: `A` is part of the cycle
				\(fixtures["B.swift"]):1:1: note: `B` is part of the cycle
				"""
			},
		) {
			try await executeSafeDIToolTest(swiftFileContent: [
				Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let a: LazilyInstantiated<A>"),
				Self.type("A", "@Instantiated let bBuilder: Instantiator<B>"),
				Self.type("B", "@Received let a: LazilyInstantiated<A>"),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Tests – Determinism

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_emitsLoopInDeclarationOrderAfterWhatItReceives_whenTwentyFourBuildersInOneLoopAreDeclaredOutOfOrder() async throws {
		// Each of twenty-four builders receives the builders two and one after it, in that order, so each function takes
		// two members in the order its type receives them, not in label order. The root declares a value that receives a
		// member first, then the builders in a permuted order, then a value a member receives: the loop is emitted as one
		// unit, its members in declaration order, after the value it receives and before the value that receives it.
		let count = 24
		let declarationOrder = (0..<count).map { ($0 * 7) % count }
		let rootDeclarations = ["@Instantiated let consumer: Consumer"]
			+ declarationOrder.map { "@Instantiated let b\($0)Builder: Instantiator<B\($0)>" }
			+ ["@Instantiated let service: Service"]
		var fixture = [
			Self.type("Root", attributes: "(isRoot: true)", rootDeclarations),
			Self.type("Consumer", ["@Received let b0Builder: Instantiator<B0>"]),
			Self.type("Service", []),
		]
		for index in 0..<count {
			var declarations = [
				"@Received let b\((index + 2) % count)Builder: Instantiator<B\((index + 2) % count)>",
				"@Received let b\((index + 1) % count)Builder: Instantiator<B\((index + 1) % count)>",
			]
			if index == 5 {
				declarations.append("@Received let service: Service")
			}
			fixture.append(Self.type("B\(index)", declarations))
		}
		let output = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		// Written by the rule the test states, since written out it is over two hundred lines that differ in a number each.
		var lines = [
			"extension Root {",
			"    public convenience init() {",
			"        let service = Service()",
		]
		// The functions stand in the order the root's calls first reach them, the first builder's last, since only the root
		// calls it first.
		for index in declarationOrder.dropFirst() + declarationOrder.prefix(1) {
			let second = (index + 2) % count
			let first = (index + 1) % count
			lines += [
				"        func __safeDI_b\(index)Builder(b\(second)Builder: Instantiator<B\(second)>, b\(first)Builder: Instantiator<B\(first)>) -> B\(index) {",
				"            B\(index)(b\(second)Builder: b\(second)Builder, b\(first)Builder: b\(first)Builder\(index == 5 ? ", service: service" : ""))",
				"        }",
			]
		}
		for index in declarationOrder {
			let second = (index + 2) % count
			let first = (index + 1) % count
			lines += [
				"        func __safeDI_make_b\(index)Builder() -> Instantiator<B\(index)> {",
				"            Instantiator<B\(index)> {",
				"                __safeDI_b\(index)Builder(b\(second)Builder: __safeDI_make_b\(second)Builder(), b\(first)Builder: __safeDI_make_b\(first)Builder())",
				"            }",
				"        }",
			]
		}
		lines += declarationOrder.map { "        let b\($0)Builder = __safeDI_make_b\($0)Builder()" }
		lines += [
			"        let consumer = Consumer(b0Builder: b0Builder)",
			"        self.init(consumer: consumer, \(declarationOrder.map { "b\($0)Builder: b\($0)Builder" }.joined(separator: ", ")), service: service)",
			"    }",
			"}",
		]
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + lines.joined(separator: "\n")])
	}

	/// The first root’s world numbers the values that the second root’s world reads. `Desk`’s loop closes through `Yard`, which
	/// `Zoo` opens again, before `Wall` receives what `Yard` makes, so those values are met where only their numbers could tell
	/// which comes first.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTheSameLoop_whenAnEarlierRootMakesItsSixValuesInAnotherOrder() async throws {
		let values = ["amber", "beryl", "coral", "delft", "ebony", "flint"]
		let desk = ["@Instantiated let yardBuilder: Instantiator<Yard>", "@Instantiated let zooBuilder: Instantiator<Zoo>", "@Instantiated let wallBuilder: Instantiator<Wall>"]
		let made = values.map { "@Instantiated let \($0): \($0.capitalized)" }
		var filesOfRoot = [String?]()
		for valuesOfEarlierRoot in [values, values.reversed(), ["delft", "amber", "flint", "coral", "beryl", "ebony"]] {
			let output = try await executeSafeDIToolTest(swiftFileContent: [
				Self.type("Early", attributes: "(isRoot: true)", valuesOfEarlierRoot.map { "@Instantiated let \($0): \($0.capitalized)" } + ["@Instantiated let sill: Sill"]),
				Self.type("Sill", valuesOfEarlierRoot.map { "@Received(onlyIfAvailable: true) let \($0): \($0.capitalized)?" }),
				Self.type("Root", attributes: "(isRoot: true)", made + ["@Instantiated let deskBuilder: Instantiator<Desk>"]),
				Self.type("Desk", desk),
				Self.type("Yard", made + ["@Instantiated let deskBuilder: Instantiator<Desk>"]),
				Self.type("Zoo", "@Instantiated let yardBuilder: Instantiator<Yard>"),
				Self.type("Wall", values.map { "@Received let \($0): \($0.capitalized)" }),
			] + values.map { Self.type($0.capitalized) }, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			filesOfRoot.append(output.generatedFiles?["Root+SafeDI.swift"])
		}

		let fileOfRoot = try #require(filesOfRoot[0])
		#expect(filesOfRoot == [fileOfRoot, fileOfRoot, fileOfRoot])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesEveryBuilderReceivedOnlyIfAvailable_whenTwentyFourBuildersInOneLoopAreDeclaredOutOfOrder() async throws {
		// Each of twenty-four builders receives the builders five and one after it only if available, in that order. The
		// sibling order gives some of these receives and leaves the rest `nil`; the second pass gives every one, since the
		// circle each closes holds only builders, so each function takes both, in the order its type receives them.
		let count = 24
		let declarationOrder = (0..<count).map { ($0 * 7) % count }
		var fixture = [
			Self.type("Root", attributes: "(isRoot: true)", declarationOrder.map { "@Instantiated let b\($0)Builder: Instantiator<B\($0)>" }),
		]
		for index in 0..<count {
			fixture.append(Self.type("B\(index)", [
				"@Received(onlyIfAvailable: true) let b\((index + 5) % count)Builder: Instantiator<B\((index + 5) % count)>?",
				"@Received(onlyIfAvailable: true) let b\((index + 1) % count)Builder: Instantiator<B\((index + 1) % count)>?",
			]))
		}
		let output = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		// Written by the rule the test states, since written out it is over two hundred lines that differ in a number each.
		var lines = [
			"extension Root {",
			"    public convenience init() {",
		]
		for index in declarationOrder.dropFirst() + declarationOrder.prefix(1) {
			let first = (index + 5) % count
			let second = (index + 1) % count
			lines += [
				"        func __safeDI_b\(index)Builder(b\(first)Builder: Instantiator<B\(first)>?, b\(second)Builder: Instantiator<B\(second)>?) -> B\(index) {",
				"            B\(index)(b\(first)Builder: b\(first)Builder, b\(second)Builder: b\(second)Builder)",
				"        }",
			]
		}
		for index in declarationOrder {
			let first = (index + 5) % count
			let second = (index + 1) % count
			lines += [
				"        func __safeDI_make_b\(index)Builder() -> Instantiator<B\(index)> {",
				"            Instantiator<B\(index)> {",
				"                __safeDI_b\(index)Builder(b\(first)Builder: __safeDI_make_b\(first)Builder(), b\(second)Builder: __safeDI_make_b\(second)Builder())",
				"            }",
				"        }",
			]
		}
		lines += declarationOrder.map { "        let b\($0)Builder = __safeDI_make_b\($0)Builder()" }
		lines += [
			"        self.init(\(declarationOrder.map { "b\($0)Builder: b\($0)Builder" }.joined(separator: ", ")))",
			"    }",
			"}",
		]
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + lines.joined(separator: "\n")])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsNameOfFunctionThatMakesBuilder_whenAliasInLoopHasItsLabel() async throws {
		// `Screen`’s alias `make_screenBuilder` declares no function, so the function that makes `screenBuilder` in `Root` keeps its name.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				seamFixtureType(named: "Session", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Screen", isFinalClass: true, declarations: ["@Received let session: Session", "@Received(fulfilledByDependencyNamed: \"session\", ofType: Session.self) let make_screenBuilder: Session", "@Instantiated let stepBuilder: Instantiator<Step>", "@Instantiated let detail: Detail"]),
				seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Received let screenBuilder: Instantiator<Screen>"]),
				seamFixtureType(named: "Step", isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>"]),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>"]),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			extension Root {
			    public convenience init() {
			        let session = Session()
			        func __safeDI_screenBuilder(session: Session, screenBuilder: Instantiator<Screen>) -> Screen {
			            let make_screenBuilder: Session = session // Declared as Screen.make_screenBuilder
			            let stepBuilder = Instantiator<Step>(__safeDI_stepBuilder)
			            let detail = Detail(screenBuilder: screenBuilder)
			            return Screen(session: session, make_screenBuilder: make_screenBuilder, stepBuilder: stepBuilder, detail: detail)
			        }
			        func __safeDI_stepBuilder() -> Step {
			            let session = Session()
			            func __safeDI_make_screenBuilder_() -> Instantiator<Screen> {
			                Instantiator<Screen> {
			                    __safeDI_screenBuilder(session: session, screenBuilder: __safeDI_make_screenBuilder_())
			                }
			            }
			            let screenBuilder = __safeDI_make_screenBuilder_()
			            return Step(session: session, screenBuilder: screenBuilder)
			        }
			        func __safeDI_make_screenBuilder() -> Instantiator<Screen> {
			            Instantiator<Screen> {
			                __safeDI_screenBuilder(session: session, screenBuilder: __safeDI_make_screenBuilder())
			            }
			        }
			        let screenBuilder = __safeDI_make_screenBuilder()
			        self.init(session: session, screenBuilder: screenBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesFunctionThatMakesBuilderApart_whenPropertyAroundItHasItsLabel() async throws {
		// `Flow` builds itself again through `make_screenBuilder`, so `__safeDI_make_screenBuilder` is the function that builds `Flow`. The
		// function that makes `screenBuilder` inside it gets a name of its own.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				seamFixtureType(named: "Session", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Screen", isFinalClass: true, declarations: ["@Received let session: Session", "@Instantiated let stepBuilder: Instantiator<Step>", "@Instantiated let detail: Detail"]),
				seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Received let screenBuilder: Instantiator<Screen>"]),
				seamFixtureType(named: "Step", isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>"]),
				seamFixtureType(named: "Flow", isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let make_screenBuilder: Instantiator<Flow>"]),
				seamFixtureType(named: "Shell", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let make_screenBuilder: Instantiator<Flow>"]),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.generatedFiles == [
			"Shell+SafeDI.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			extension Shell {
			    public convenience init() {
			        func __safeDI_make_screenBuilder() -> Flow {
			            let session = Session()
			            func __safeDI_make_screenBuilder_() -> Instantiator<Screen> {
			                Instantiator<Screen> {
			                    __safeDI_screenBuilder(session: session, screenBuilder: __safeDI_make_screenBuilder_())
			                }
			            }
			            let screenBuilder = __safeDI_make_screenBuilder_()
			            let make_screenBuilder = Instantiator<Flow>(__safeDI_make_screenBuilder)
			            return Flow(session: session, screenBuilder: screenBuilder, make_screenBuilder: make_screenBuilder)
			        }
			        func __safeDI_screenBuilder(session: Session, screenBuilder: Instantiator<Screen>) -> Screen {
			            let stepBuilder = Instantiator<Step>(__safeDI_stepBuilder)
			            let detail = Detail(screenBuilder: screenBuilder)
			            return Screen(session: session, stepBuilder: stepBuilder, detail: detail)
			        }
			        func __safeDI_stepBuilder() -> Step {
			            let session = Session()
			            func __safeDI_make_screenBuilder_3() -> Instantiator<Screen> {
			                Instantiator<Screen> {
			                    __safeDI_screenBuilder(session: session, screenBuilder: __safeDI_make_screenBuilder_3())
			                }
			            }
			            let screenBuilder = __safeDI_make_screenBuilder_3()
			            return Step(session: session, screenBuilder: screenBuilder)
			        }
			        let make_screenBuilder = Instantiator<Flow>(__safeDI_make_screenBuilder)
			        self.init(make_screenBuilder: make_screenBuilder)
			    }
			}
			""",
		])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesTheMateAgainInEveryChain_whenRootBuildsALoopMembersTypeAgainUnderAnotherLabel() async throws {
		// The root's `panelBuilder` is handed a `screenBuilder` made again, and its `otherPanelBuilder` the root's own: both
		// chains share `Row`'s one body, whose `panelBuilder` hands on the `screenBuilder` `Row` receives, as 2.4.5's tree
		// does. An `Instantiator` holds nothing, so both chains build the same values from
		// the same function and captures (value kit against 2.4.5: equal).
		let output = try await executeSafeDIToolTest(swiftFileContent: Self.rootBuildingLoopMembersTypeUnderTwoLabels(), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_panelBuilder(screenBuilder: Instantiator<Screen>) -> Panel {
			            let rowBuilder = Instantiator<Row> {
			                __safeDI_rowBuilder(screenBuilder: screenBuilder)
			            }
			            return Panel(screenBuilder: screenBuilder, rowBuilder: rowBuilder)
			        }
			        func __safeDI_rowBuilder(screenBuilder: Instantiator<Screen>) -> Row {
			            let panelBuilder = Instantiator<Panel> {
			                __safeDI_panelBuilder(screenBuilder: screenBuilder)
			            }
			            return Row(panelBuilder: panelBuilder, screenBuilder: screenBuilder)
			        }
			        func __safeDI_screenBuilder(panelBuilder: Instantiator<Panel>) -> Screen {
			            Screen(panelBuilder: panelBuilder)
			        }
			        func __safeDI_make_screenBuilder() -> Instantiator<Screen> {
			            Instantiator<Screen> {
			                __safeDI_screenBuilder(panelBuilder: __safeDI_make_panelBuilder())
			            }
			        }
			        func __safeDI_make_panelBuilder() -> Instantiator<Panel> {
			            Instantiator<Panel> {
			                __safeDI_panelBuilder(screenBuilder: __safeDI_make_screenBuilder())
			            }
			        }
			        let screenBuilder = __safeDI_make_screenBuilder()
			        let panelBuilder = __safeDI_make_panelBuilder()
			        let otherPanelBuilder = Instantiator<Panel> {
			            __safeDI_panelBuilder(screenBuilder: screenBuilder)
			        }
			        self.init(screenBuilder: screenBuilder, panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRowItsOwnPanelsLazyInstance_whenRootBuildsALoopMembersTypeAgainUnderAnotherLabel() async throws {
		// As above, with a `LazilyInstantiated` in the loop: each `Panel` makes its own `badge`, which each `Row` it builds
		// receives, in both chains, as the path key does. Only builders are made again: a lazy holds its one instance.
		let output = try await executeSafeDIToolTest(swiftFileContent: Self.rootBuildingLoopMembersTypeUnderTwoLabels(panelHoldsLazyBadge: true), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_panelBuilder(screenBuilder: Instantiator<Screen>) -> Panel {
			            let badge = LazilyInstantiated<Badge>(__safeDI_badge)
			            let rowBuilder = Instantiator<Row> {
			                __safeDI_rowBuilder(screenBuilder: screenBuilder, badge: badge)
			            }
			            return Panel(screenBuilder: screenBuilder, rowBuilder: rowBuilder, badge: badge)
			        }
			        func __safeDI_rowBuilder(screenBuilder: Instantiator<Screen>, badge: LazilyInstantiated<Badge>) -> Row {
			            let panelBuilder = Instantiator<Panel> {
			                __safeDI_panelBuilder(screenBuilder: screenBuilder)
			            }
			            return Row(panelBuilder: panelBuilder, screenBuilder: screenBuilder, badge: badge)
			        }
			        func __safeDI_badge() -> Badge {
			            Badge()
			        }
			        func __safeDI_screenBuilder(panelBuilder: Instantiator<Panel>) -> Screen {
			            Screen(panelBuilder: panelBuilder)
			        }
			        func __safeDI_make_screenBuilder() -> Instantiator<Screen> {
			            Instantiator<Screen> {
			                __safeDI_screenBuilder(panelBuilder: __safeDI_make_panelBuilder())
			            }
			        }
			        func __safeDI_make_panelBuilder() -> Instantiator<Panel> {
			            Instantiator<Panel> {
			                __safeDI_panelBuilder(screenBuilder: __safeDI_make_screenBuilder())
			            }
			        }
			        let screenBuilder = __safeDI_make_screenBuilder()
			        let panelBuilder = __safeDI_make_panelBuilder()
			        let otherPanelBuilder = Instantiator<Panel> {
			            __safeDI_panelBuilder(screenBuilder: screenBuilder)
			        }
			        self.init(screenBuilder: screenBuilder, panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresTheBuilderEveryMakeFunctionCalls_whenATypeReceivesAValueItsLoopsOwnerBuildsBesideTheLoop() async throws {
		// `Hub` builds a `Gadget` and a loop of builders, `Panel` and `Badge`: `Panel` builds a `Hub` again and receives
		// `badgeBuilder`, and `Badge` receives `gadget` and, only if available, `panelBuilder`. The loop is built again in
		// each `Hub` a `Panel` builds, each build reading that `Hub`'s `gadget`. The `Panel` function that every
		// function that makes a `Panel` builder calls is declared where they all find it, so the root compiles, as 2.4.5's
		// does. Each `Badge` reads the `gadget` 2.4.5's reads. Where the spelling differs from
		// 2.4.5's: the inner `Hub` and its loop are declared beside the outer loop rather than inside the `Panel` function,
		// and take the `gadget` as a parameter.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable
			public final class Hub: Instantiable, Sendable {
				public init(gadget: Gadget, panelBuilder: SendableInstantiator<Panel>, badgeBuilder: SendableInstantiator<Badge>) { self.gadget = gadget; self.panelBuilder = panelBuilder; self.badgeBuilder = badgeBuilder }
				@Instantiated let gadget: Gadget
				@Instantiated let panelBuilder: SendableInstantiator<Panel>
				@Instantiated let badgeBuilder: SendableInstantiator<Badge>
			}
			@Instantiable
			public final class Panel: Instantiable, Sendable {
				public init(hubBuilder: SendableInstantiator<Hub>, badgeBuilder: SendableInstantiator<Badge>) { self.hubBuilder = hubBuilder; self.badgeBuilder = badgeBuilder }
				@Instantiated let hubBuilder: SendableInstantiator<Hub>
				@Received let badgeBuilder: SendableInstantiator<Badge>
			}
			@Instantiable
			public final class Badge: Instantiable, Sendable {
				public init(panelBuilder: SendableInstantiator<Panel>?, gadget: Gadget) { self.panelBuilder = panelBuilder; self.gadget = gadget }
				@Received(onlyIfAvailable: true) let panelBuilder: SendableInstantiator<Panel>?
				@Received let gadget: Gadget
			}
			@Instantiable
			public final class Gadget: Instantiable, Sendable {
				public init() {  }
			}
			@Instantiable(isRoot: true)
			public final class App: Instantiable, Sendable {
				public init(hub: Hub) { self.hub = hub }
				@Instantiated let hub: Hub
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Hub+SafeDI.swift": generatedFileHeader + """
			extension App {
			    public convenience init() {
			        @Sendable nonisolated func __safeDI_panelBuilder(badgeBuilder: SendableInstantiator<Badge>) -> Panel {
			            let hubBuilder = SendableInstantiator<Hub>(__safeDI_hubBuilder)
			            return Panel(hubBuilder: hubBuilder, badgeBuilder: badgeBuilder)
			        }
			        @Sendable nonisolated func __safeDI_hubBuilder() -> Hub {
			            let gadget = Gadget()
			            @Sendable nonisolated func __safeDI_make_panelBuilder_() -> SendableInstantiator<Panel> {
			                SendableInstantiator<Panel> {
			                    __safeDI_panelBuilder(badgeBuilder: __safeDI_make_badgeBuilder_())
			                }
			            }
			            @Sendable nonisolated func __safeDI_make_badgeBuilder_() -> SendableInstantiator<Badge> {
			                SendableInstantiator<Badge> {
			                    __safeDI_badgeBuilder(panelBuilder: __safeDI_make_panelBuilder_(), gadget: gadget)
			                }
			            }
			            let panelBuilder = __safeDI_make_panelBuilder_()
			            let badgeBuilder = __safeDI_make_badgeBuilder_()
			            return Hub(gadget: gadget, panelBuilder: panelBuilder, badgeBuilder: badgeBuilder)
			        }
			        @Sendable nonisolated func __safeDI_badgeBuilder(panelBuilder: SendableInstantiator<Panel>?, gadget: Gadget) -> Badge {
			            Badge(panelBuilder: panelBuilder, gadget: gadget)
			        }
			        func __safeDI_hub() -> Hub {
			            let gadget = Gadget()
			            @Sendable nonisolated func __safeDI_make_panelBuilder() -> SendableInstantiator<Panel> {
			                SendableInstantiator<Panel> {
			                    __safeDI_panelBuilder(badgeBuilder: __safeDI_make_badgeBuilder())
			                }
			            }
			            @Sendable nonisolated func __safeDI_make_badgeBuilder() -> SendableInstantiator<Badge> {
			                SendableInstantiator<Badge> {
			                    __safeDI_badgeBuilder(panelBuilder: __safeDI_make_panelBuilder(), gadget: gadget)
			                }
			            }
			            let panelBuilder = __safeDI_make_panelBuilder()
			            let badgeBuilder = __safeDI_make_badgeBuilder()
			            return Hub(gadget: gadget, panelBuilder: panelBuilder, badgeBuilder: badgeBuilder)
			        }
			        let hub: Hub = __safeDI_hub()
			        self.init(hub: hub)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesTheSameMatesAgain_whenRootBuildingALoopMembersTypeUnderTwoLabelsIsRenamed() async throws {
		// Which call makes a mate again follows from the graph, not from names: renamed so that every name sorts the other
		// way, the root's code is the same code under the new names.
		let names = [("screenBuilder", "zoneBuilder"), ("otherPanelBuilder", "aPanelBuilder"), ("panelBuilder", "yPanelBuilder"), ("rowBuilder", "bRowBuilder"), ("Screen", "Zone"), ("Panel", "Pane"), ("Row", "Cell")]
		func renamed(_ text: String) -> String {
			names.reduce(text) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
		}
		let output = try await executeSafeDIToolTest(swiftFileContent: Self.rootBuildingLoopMembersTypeUnderTwoLabels(), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let renamedOutput = try await executeSafeDIToolTest(swiftFileContent: Self.rootBuildingLoopMembersTypeUnderTwoLabels().map(renamed), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let code = try #require(output.generatedFiles?["Root+SafeDI.swift"])
		let renamedCode = try #require(renamedOutput.generatedFiles?["Root+SafeDI.swift"])
		#expect(renamedCode.split(separator: "\n").sorted() == renamed(code).split(separator: "\n").sorted())
	}

	/// A root that builds `Middle` and a `Token`; `Middle` builds `Profile` and `Followers`, which receive each other's
	/// builders, and `Followers` receives `token`; `Profile` builds a `Token` and a `Middle` of its own. Where
	/// `middleReceivesToken` is set, `Middle` receives `token` too.
	private static func loopBuiltAgainBesideAValueOfItsOwn(middleReceivesToken: Bool) -> [String] {
		[
			type("Token", []),
			type("Root", attributes: "(isRoot: true)", "@Instantiated let middle: Middle", "@Instantiated let token: Token"),
			type("Middle", ["@Instantiated let profileBuilder: Instantiator<Profile>", "@Instantiated let followersBuilder: Instantiator<Followers>"] + (middleReceivesToken ? ["@Received let token: Token"] : [])),
			type("Profile", "@Received let followersBuilder: Instantiator<Followers>", "@Instantiated let token: Token", "@Instantiated let middleBuilder: Instantiator<Middle>"),
			type("Followers", "@Received let profileBuilder: Instantiator<Profile>", "@Received let token: Token"),
		]
	}

	/// `Board` builds `tileBuilder`, `marker` and `trayBuilder`; `Tile` and `Tray` receive each other's builders, and `Tray`
	/// builds a `Board` again. Where `trayReceivesMarker` is set, `Tray` receives the `marker` of the `Board` around it.
	private static func loopBuiltAgainByAMateBesideTheOwnersValue(trayReceivesMarker: Bool) -> [String] {
		[
			type("Root", attributes: "(isRoot: true)", "@Instantiated let board: Board"),
			type("Board", "@Instantiated let tileBuilder: Instantiator<Tile>", "@Instantiated let marker: Marker", "@Instantiated let trayBuilder: Instantiator<Tray>"),
			type("Tile", "@Received let trayBuilder: Instantiator<Tray>"),
			type("Marker", []),
			type("Tray", ["@Received let tileBuilder: Instantiator<Tile>", "@Instantiated let boardBuilder: Instantiator<Board>"] + (trayReceivesMarker ? ["@Received let marker: Marker"] : [])),
		]
	}

	/// `aBuilder` and `bBuilder` receive each other, and `A` receives `cBuilder` only if available; `cBuilder` waits on `v`,
	/// which waits on `aBuilder`.
	private static let twoBuilderLoopBesideReceiveWaitingOnItThroughValue = [
		type("Root", attributes: "(isRoot: true)", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>", "@Instantiated let cBuilder: Instantiator<C>", "@Instantiated let v: V"),
		type("A", "@Received let bBuilder: Instantiator<B>", "@Received(onlyIfAvailable: true) let cBuilder: Instantiator<C>?"),
		type("B", "@Received let aBuilder: Instantiator<A>"),
		type("C", "@Received let v: V"),
		type("V", "@Received let aBuilder: Instantiator<A>"),
	]

	/// `T4` receives `t4Builder`, which builds it, only if available, and `t2Builder` only if available, which waits on
	/// `t3`, which requires `t4Builder`: that receive is left `nil`, and `t4Builder` still receives itself.
	private static let typeReceivingItsBuilderOnlyIfAvailableBesideReceiveLeftNilThroughValue = [
		type("Root", attributes: "(isRoot: true)", "@Instantiated let t2Builder: Instantiator<T2>", "@Instantiated let t4Builder: Instantiator<T4>", "@Instantiated let t3: T3"),
		type("T2", "@Received(onlyIfAvailable: true) let t3: T3?"),
		type("T3", "@Received let t4Builder: Instantiator<T4>"),
		type("T4", "@Received(onlyIfAvailable: true) let t4Builder: Instantiator<T4>?", "@Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?"),
	]

	/// A root that builds `Panel` as `panelBuilder`, whose function makes `screenBuilder` again since `Screen` and `Panel`
	/// receive each other's builders, and again as `otherPanelBuilder`, which holds the root's; `Panel`'s `Row` builds a
	/// `Panel` of its own. Where `panelHoldsLazyBadge` is set, each `Panel` builds a lazy `Badge` its `Row` receives.
	private static func rootBuildingLoopMembersTypeUnderTwoLabels(panelHoldsLazyBadge: Bool = false) -> [String] {
		[
			type("Root", attributes: "(isRoot: true)", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let panelBuilder: Instantiator<Panel>", "@Instantiated let otherPanelBuilder: Instantiator<Panel>"),
			type("Screen", "@Received let panelBuilder: Instantiator<Panel>"),
			type("Panel", ["@Received let screenBuilder: Instantiator<Screen>", "@Instantiated let rowBuilder: Instantiator<Row>"] + (panelHoldsLazyBadge ? ["@Instantiated let badge: LazilyInstantiated<Badge>"] : [])),
			type("Row", ["@Instantiated let panelBuilder: Instantiator<Panel>", "@Received let screenBuilder: Instantiator<Screen>"] + (panelHoldsLazyBadge ? ["@Received let badge: LazilyInstantiated<Badge>"] : [])),
		] + (panelHoldsLazyBadge ? [type("Badge")] : [])
	}

	private static func type(_ name: String, attributes: String = "", _ declarations: String..., conformances: String = "") -> String {
		type(name, attributes: attributes, declarations, conformances: conformances)
	}

	private static func type(_ name: String, attributes: String = "", _ declarations: [String], conformances: String = "") -> String {
		let type = seamFixtureType(named: name, isFinalClass: true, declarations: declarations, conformances: conformances)
		guard !attributes.isEmpty else { return type }
		return "@Instantiable\(attributes)" + type.dropFirst("@Instantiable".count)
	}
}
