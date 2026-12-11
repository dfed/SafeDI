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

/// Node records of a type that receives a property only if available (`NodeRecords.receivesOnlyIfAvailableClaim(of:in:)`):
/// each place reads the declaration its call finds, or `nil`, as the tree's place does.
struct SafeDIToolNodeRecordsOnlyIfAvailableTests: ~Copyable {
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
	mutating func generate_laysOutRootFromNodeRecords_whenReceivesOnlyIfAvailableFindValueNilOrSiblingBuiltBefore() async throws {
		// `Screen` receives `theme` only if available, which no declaration above provides, and `session`, which its sibling
		// is, built before it; `Banner` receives `screen` only if available, but `Screen` requires `banner`, so
		// `Banner` is built first and passed `nil`.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public struct Root: Instantiable {
				    public init(session: Session, banner: Banner, screen: Screen) {
				        self.session = session
				        self.banner = banner
				        self.screen = screen
				    }
				    @Instantiated let session: Session
				    @Instantiated let banner: Banner
				    @Instantiated let screen: Screen
				}
				""",
				"""
				@Instantiable
				public final class Banner: Instantiable {
				    public init(screen: Screen?) {
				        self.screen = screen
				    }
				    @Received(onlyIfAvailable: true) let screen: Screen?
				}
				""",
				"""
				@Instantiable
				public final class Screen: Instantiable {
				    public init(banner: Banner, session: Session?, theme: Theme?) {
				        self.banner = banner
				        self.session = session
				        self.theme = theme
				    }
				    @Received let banner: Banner
				    @Received(onlyIfAvailable: true) let session: Session?
				    @Received(onlyIfAvailable: true) let theme: Theme?
				}
				""",
				"""
				@Instantiable
				public final class Session: Instantiable {
				    public init() {}
				}
				""",
				"""
				public struct Theme {}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public init() {
			        let session = Session()
			        let banner = Banner(screen: nil)
			        let screen = Screen(banner: banner, session: session, theme: nil)
			        self.init(session: session, banner: banner, screen: screen)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenAReceiveOnlyIfAvailableIsDeclaredByAWrapperBuiltAfterIt() async throws {
		// `Session` requires `reader`, so the root builds `reader` before the wrapper of `session`: the call of `Reader` is
		// handed no declaration of the label it receives only if available, which its record passes `nil`, as the tree does.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public struct Root: Instantiable {
				    public init(reader: Reader, session: LazilyInstantiated<Session>) {
				        self.reader = reader
				        self.session = session
				    }
				    @Instantiated let reader: Reader
				    @Instantiated let session: LazilyInstantiated<Session>
				}
				""",
				"""
				@Instantiable
				public final class Reader: Instantiable {
				    public init(session: Session?) {
				        self.session = session
				    }
				    @Received(onlyIfAvailable: true) let session: Session?
				}
				""",
				"""
				@Instantiable
				public final class Session: Instantiable {
				    public init(reader: Reader) {
				        self.reader = reader
				    }
				    @Received let reader: Reader
				}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public init() {
			        let reader = Reader(session: nil)
			        func __safeDI_session() -> Session {
			            Session(reader: reader)
			        }
			        let session = LazilyInstantiated<Session>(__safeDI_session)
			        self.init(reader: reader, session: session)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenTwoCallsOfOneTypeFindValueAndNil() async throws {
		// `Badge` is built inside `first`, before `session`, which requires `first`, and inside `second`, after it: one
		// variant under rule 1, whose read is the value. Its place is inline at both calls, so the call inside `first`
		// writes `nil`, as the tree writes it.
		let (output, _) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public struct Root: Instantiable {
				    public init(first: First, session: Session, second: Second) {
				        self.first = first
				        self.session = session
				        self.second = second
				    }
				    @Instantiated let first: First
				    @Instantiated let session: Session
				    @Instantiated let second: Second
				}
				""",
				"""
				@Instantiable
				public final class First: Instantiable {
				    public init(badge: Badge) {
				        self.badge = badge
				    }
				    @Instantiated let badge: Badge
				}
				""",
				"""
				@Instantiable
				public final class Second: Instantiable {
				    public init(session: Session, badge: Badge) {
				        self.session = session
				        self.badge = badge
				    }
				    @Received let session: Session
				    @Instantiated let badge: Badge
				}
				""",
				"""
				@Instantiable
				public final class Badge: Instantiable {
				    public init(session: Session?) {
				        self.session = session
				    }
				    @Received(onlyIfAvailable: true) let session: Session?
				}
				""",
				"""
				@Instantiable
				public final class Session: Instantiable {
				    public init(first: First) {
				        self.first = first
				    }
				    @Received let first: First
				}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public init() {
		        func __safeDI_first() -> First {
		            let badge = Badge(session: nil)
		            return First(badge: badge)
		        }
		        let first: First = __safeDI_first()
		        let session = Session(first: first)
		        func __safeDI_second() -> Second {
		            let badge = Badge(session: session)
		            return Second(session: session, badge: badge)
		        }
		        let second: Second = __safeDI_second()
		        self.init(first: first, session: session, second: second)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenTypeReceivesInstantiatorThatBuildsItOnlyIfAvailable() async throws {
		// `Editor` receives `editorBuilder`, the `Instantiator` being built around it: a loop of one, whose function begins by
		// making `editorBuilder` again, so its read only if available reads that.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public struct Root: Instantiable {
				    public init(editorBuilder: Instantiator<Editor>) {
				        self.editorBuilder = editorBuilder
				    }
				    @Instantiated let editorBuilder: Instantiator<Editor>
				}
				""",
				"""
				@Instantiable
				public struct Editor: Instantiable {
				    public init(editorBuilder: Instantiator<Editor>?) {
				        self.editorBuilder = editorBuilder
				    }
				    @Received(onlyIfAvailable: true) let editorBuilder: Instantiator<Editor>?
				}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public init() {
			        func __safeDI_editorBuilder() -> Editor {
			            let editorBuilder = Instantiator<Editor>(__safeDI_editorBuilder)
			            return Editor(editorBuilder: editorBuilder)
			        }
			        let editorBuilder = Instantiator<Editor>(__safeDI_editorBuilder)
			        self.init(editorBuilder: editorBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenLoopMemberReceivesSiblingsBuilderOnlyIfAvailable() async throws {
		// `A` receives `bBuilder` only if available and `B` receives `aBuilder`: `A`'s function begins by making `bBuilder`
		// again, which its construction reads, though the root builds `bBuilder` after `aBuilder`.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"]),
				seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let bBuilder: Instantiator<B>?"]),
				seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Received let aBuilder: Instantiator<A>"]),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_aBuilder() -> A {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            return A(bBuilder: bBuilder)
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        func __safeDI_bBuilder() -> B {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return B(aBuilder: aBuilder)
			        }
			        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			        self.init(aBuilder: aBuilder, bBuilder: bBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenTypeReceivesBuilderBuiltAfterItOnlyIfAvailableOutsideItsLoop() async throws {
		// `T4` receives `t2Builder` only if available, which the root builds after `t4Builder`, since `t2Builder` waits on
		// `t3`, which requires `t4Builder`. No loop makes `t2Builder` again, so `T4` is passed `nil`, while its receive of
		// `t4Builder` reads the rebinding at its own top.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let t3: T3", "@Instantiated let t2Builder: Instantiator<T2>", "@Instantiated let t4Builder: Instantiator<T4>"]),
				seamFixtureType(named: "T2", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let t3: T3?"]),
				seamFixtureType(named: "T3", isFinalClass: true, declarations: ["@Received let t4Builder: Instantiator<T4>"]),
				seamFixtureType(named: "T4", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let t4Builder: Instantiator<T4>?", "@Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?"]),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t4Builder() -> T4 {
			            let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
			            return T4(t4Builder: t4Builder, t2Builder: nil)
			        }
			        let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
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
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenLoopMemberRenamesOnlyIfAvailableARenameOneCallSeesAndAnotherDoesNot() async throws {
		// `Detail` receives `screenBuilder`, so `Screen`, `Row` and `Detail` close a loop and every `Detail` place calls one
		// function. Its rename only if available of `screenBuilderAlias` sees `Row`'s rename inside `Row` and nothing at the
		// root, so the root's place binds it to `nil` and `Row`'s binds it from the rename, as 2.4.6 writes them.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(detailBuilder: Instantiator<Detail>, screenBuilder: Instantiator<Screen>) {
				        self.detailBuilder = detailBuilder
				        self.screenBuilder = screenBuilder
				    }

				    @Instantiated let detailBuilder: Instantiator<Detail>
				    @Instantiated let screenBuilder: Instantiator<Screen>
				}
				""",
				"""
				@Instantiable
				public final class Screen: Instantiable {
				    public init(rowBuilder: Instantiator<Row>, detailBuilderAlias: Instantiator<Detail>) {
				        self.rowBuilder = rowBuilder
				        self.detailBuilderAlias = detailBuilderAlias
				    }

				    @Instantiated let rowBuilder: Instantiator<Row>
				    @Received(fulfilledByDependencyNamed: "detailBuilder", ofType: Instantiator<Detail>.self) let detailBuilderAlias: Instantiator<Detail>
				}
				""",
				"""
				@Instantiable
				public final class Row: Instantiable {
				    public init(detailBuilder: Instantiator<Detail>, screenBuilderAlias: Instantiator<Screen>?) {
				        self.detailBuilder = detailBuilder
				        self.screenBuilderAlias = screenBuilderAlias
				    }

				    @Instantiated let detailBuilder: Instantiator<Detail>
				    @Received(fulfilledByDependencyNamed: "screenBuilder", ofType: Instantiator<Screen>.self, onlyIfAvailable: true) let screenBuilderAlias: Instantiator<Screen>?
				}
				""",
				"""
				@Instantiable
				public final class Detail: Instantiable {
				    public init(screenBuilder: Instantiator<Screen>?, screenBuilderAliasAlias: Instantiator<Screen>?) {
				        self.screenBuilder = screenBuilder
				        self.screenBuilderAliasAlias = screenBuilderAliasAlias
				    }

				    @Received(onlyIfAvailable: true) let screenBuilder: Instantiator<Screen>?
				    @Received(fulfilledByDependencyNamed: "screenBuilderAlias", ofType: Instantiator<Screen>?.self, onlyIfAvailable: true) let screenBuilderAliasAlias: Instantiator<Screen>?
				}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_detailBuilder() -> Detail {
		            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		            let screenBuilderAliasAlias: Instantiator<Screen>? = nil // Declared as Detail.screenBuilderAliasAlias
		            return Detail(screenBuilder: screenBuilder, screenBuilderAliasAlias: screenBuilderAliasAlias)
		        }
		        let detailBuilder = Instantiator<Detail>(__safeDI_detailBuilder)
		        func __safeDI_screenBuilder() -> Screen {
		            let detailBuilder = Instantiator<Detail>(__safeDI_detailBuilder)
		            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		            func __safeDI_rowBuilder() -> Row {
		                let screenBuilderAlias: Instantiator<Screen>? = screenBuilder // Declared as Row.screenBuilderAlias
		                func __safeDI_detailBuilder() -> Detail {
		                    let screenBuilderAliasAlias: Instantiator<Screen>? = screenBuilderAlias // Declared as Detail.screenBuilderAliasAlias
		                    return Detail(screenBuilder: screenBuilder, screenBuilderAliasAlias: screenBuilderAliasAlias)
		                }
		                let detailBuilder = Instantiator<Detail>(__safeDI_detailBuilder)
		                return Row(detailBuilder: detailBuilder, screenBuilderAlias: screenBuilderAlias)
		            }
		            let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
		            let detailBuilderAlias: Instantiator<Detail> = detailBuilder // Declared as Screen.detailBuilderAlias
		            return Screen(rowBuilder: rowBuilder, detailBuilderAlias: detailBuilderAlias)
		        }
		        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		        self.init(detailBuilder: detailBuilder, screenBuilder: screenBuilder)
		    }
		}
		"""])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenOnlyIfAvailableReceiveIsBuiltBesideABuilderOfItsTypeAndBesideItsType() async throws {
		// `Leaf` receives `token` only if available. Inside `Source` the nearest `token` is a builder of `Token`, a form the
		// receive does not read, so that place passes `nil`; inside `Middle` it is a `Token`, which that place passes, as
		// 2.4.6 writes them.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(token: Instantiator<Token>, source: Source, middle: Middle) {
				        self.token = token
				        self.source = source
				        self.middle = middle
				    }

				    @Instantiated let token: Instantiator<Token>
				    @Instantiated let source: Source
				    @Instantiated let middle: Middle
				}
				""",
				"""
				@Instantiable
				public final class Source: Instantiable {
				    public init(token: Instantiator<Token>, leaf: Leaf) {
				        self.token = token
				        self.leaf = leaf
				    }

				    @Received let token: Instantiator<Token>
				    @Instantiated let leaf: Leaf
				}
				""",
				"""
				@Instantiable
				public final class Middle: Instantiable {
				    public init(token: Token, other: Other) {
				        self.token = token
				        self.other = other
				    }

				    @Instantiated let token: Token
				    @Instantiated let other: Other
				}
				""",
				"""
				@Instantiable
				public final class Other: Instantiable {
				    public init(leaf: Leaf) {
				        self.leaf = leaf
				    }

				    @Instantiated let leaf: Leaf
				}
				""",
				"""
				@Instantiable
				public final class Leaf: Instantiable {
				    public init(token: Token?) {
				        self.token = token
				    }

				    @Received(onlyIfAvailable: true) let token: Token?
				}
				""",
				"""
				@Instantiable
				public final class Token: Instantiable {
				    public init() {}
				}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_token() -> Token {
		            Token()
		        }
		        let token = Instantiator<Token>(__safeDI_token)
		        func __safeDI_source() -> Source {
		            let leaf = Leaf(token: nil)
		            return Source(token: token, leaf: leaf)
		        }
		        let source: Source = __safeDI_source()
		        func __safeDI_other(token: Token?) -> Other {
		            let leaf = Leaf(token: token)
		            return Other(leaf: leaf)
		        }
		        func __safeDI_middle() -> Middle {
		            let token = Token()
		            let other: Other = __safeDI_other(token: token)
		            return Middle(token: token, other: other)
		        }
		        let middle: Middle = __safeDI_middle()
		        self.init(token: token, source: source, middle: middle)
		    }
		}
		"""])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenTypeBuiltOutsideCycleReadsForwardedValueItsCycleMemberReadsAsNil() async throws {
		// `B` receives `b` only if available. Built by `bBuilder`, it reads the `b` that `Host` forwards; built again as `A`'s
		// `b` around the cycle through the erased `anyABuilder`, it reads `nil`, since `b` is being built. Its two places are
		// two functions: the cycle's member takes no parameter for `b`.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(hostBuilder: Instantiator<Host>) {
			        self.hostBuilder = hostBuilder
			    }
			    @Instantiated let hostBuilder: Instantiator<Host>
			}
			""",
			"""
			@Instantiable
			public final class Host: Instantiable {
			    public init(b: B?, aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {
			        self.b = b
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }
			    @Forwarded let b: B?
			    @Instantiated let aBuilder: SendableInstantiator<A>
			    @Instantiated let bBuilder: SendableInstantiator<B>
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable, Sendable {
			    public init(b: B) {
			        self.b = b
			    }
			    @Instantiated let b: B
			}

			public final class AnyA: Sendable {
			    public init(_ value: A) {
			        self.value = value
			    }
			    public let value: A
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable, Sendable {
			    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, b: B?) {
			        self.anyABuilder = anyABuilder
			        self.b = b
			    }
			    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) let anyABuilder: SendableErasedInstantiator<(), AnyA>
			    @Received(onlyIfAvailable: true) let b: B?
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_aBuilder() -> A {
		            let b: B = __safeDI_b()
		            return A(b: b)
		        }
		        @Sendable nonisolated func __safeDI_b() -> B {
		            let anyABuilder = SendableErasedInstantiator<(), AnyA> {
		                AnyA(__safeDI_aBuilder())
		            }
		            return B(anyABuilder: anyABuilder, b: nil)
		        }
		        @Sendable nonisolated func __safeDI_bBuilder(b: B?) -> B {
		            let anyABuilder = SendableErasedInstantiator<(), AnyA> {
		                AnyA(__safeDI_aBuilder())
		            }
		            return B(anyABuilder: anyABuilder, b: b)
		        }
		        func __safeDI_hostBuilder(b: B?) -> Host {
		            let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder)
		            let bBuilder = SendableInstantiator<B> {
		                __safeDI_bBuilder(b: b)
		            }
		            return Host(b: b, aBuilder: aBuilder, bBuilder: bBuilder)
		        }
		        let hostBuilder = Instantiator<Host> {
		            __safeDI_hostBuilder(b: $0)
		        }
		        self.init(hostBuilder: hostBuilder)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenCalleeRequiresLabelItsSubtreeAlsoReadsOnlyIfAvailableInAnotherType() async throws {
		// `T3` requires `t0: T2`, and the `T2` beneath it reads `t0: T1?` only if available. The root's call of `T3` answers
		// that read `nil`, and `T1`'s hands on its own answer, so the calls answer it apart; but the label is also `T3`'s
		// required read, so no call passes `t0` `nil`: each passes the root's `t0`, which the `T2` beneath finds of another
		// type and reads as `nil`, as the tree does.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let t0: T2", "@Instantiated let t3Builder: Instantiator<T3>", "@Instantiated let t1Builder: Instantiator<T1>"]),
				seamFixtureType(named: "T1", isFinalClass: true, declarations: ["@Instantiated let t3Builder: Instantiator<T3>", "@Received(onlyIfAvailable: true) let t0: T2?"]),
				seamFixtureType(named: "T2", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let t0: T1?"]),
				seamFixtureType(named: "T3", isFinalClass: true, declarations: ["@Instantiated let t2Builder: Instantiator<T2>", "@Received let t0: T2"]),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let t0 = T2(t0: nil)
			        func __safeDI_t3Builder() -> T3 {
			            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
			            return T3(t2Builder: t2Builder, t0: t0)
			        }
			        func __safeDI_t2Builder() -> T2 {
			            T2(t0: nil)
			        }
			        let t3Builder = Instantiator<T3>(__safeDI_t3Builder)
			        func __safeDI_t1Builder() -> T1 {
			            let t3Builder = Instantiator<T3>(__safeDI_t3Builder)
			            return T1(t3Builder: t3Builder, t0: t0)
			        }
			        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
			        self.init(t0: t0, t3Builder: t3Builder, t1Builder: t1Builder)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenCloserReachesFunctionWhosePlaceSeesLabelOfAnotherType() async throws {
		// `T3` receives `t2: T4?` only if available, and `T4` forwards `t2: T2`. `T3` built beneath `T4` closes a cycle on
		// `T2`'s function, whose own place sees that forwarded `t2` too: the closer hands the function nothing of the label,
		// whose one read is of another type, so every `T3` is passed `nil`, as the tree passes it.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let t2: T2"]),
				seamFixtureType(named: "T1", isFinalClass: true, declarations: ["@Instantiated let t4Builder: Instantiator<T4>", "@Instantiated let t3Builder: Instantiator<T3>"]),
				seamFixtureType(named: "T2", isFinalClass: true, declarations: ["@Instantiated let t5Builder: Instantiator<T5>", "@Instantiated(fulfilledByType: \"T1\", erasedToConcreteExistential: true) let anyT1Builder: ErasedInstantiator<(), AnyT1>"]),
				seamFixtureType(named: "T3", isFinalClass: true, declarations: ["@Instantiated let t2Builder: Instantiator<T2>", "@Received(onlyIfAvailable: true) let t2: T4?"]),
				seamFixtureType(named: "T4", isFinalClass: true, declarations: ["@Forwarded let t2: T2", "@Instantiated let t2Builder: Instantiator<T2>"]),
				seamFixtureType(named: "T5", isFinalClass: true, declarations: ["@Instantiated let t1Builder: Instantiator<T1>"]),
				"""
				public final class AnyT1 {
				    public init(_ value: T1) {
				        self.value = value
				    }
				    public let value: T1
				}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t2() -> T2 {
			            let t5Builder = Instantiator<T5>(__safeDI_t5Builder)
			            let anyT1Builder = ErasedInstantiator<(), AnyT1> {
			                AnyT1(__safeDI_t1Builder())
			            }
			            return T2(t5Builder: t5Builder, anyT1Builder: anyT1Builder)
			        }
			        func __safeDI_t5Builder() -> T5 {
			            let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
			            return T5(t1Builder: t1Builder)
			        }
			        func __safeDI_t1Builder() -> T1 {
			            let t4Builder = Instantiator<T4> {
			                __safeDI_t4Builder(t2: $0)
			            }
			            let t3Builder = Instantiator<T3>(__safeDI_t3Builder)
			            return T1(t4Builder: t4Builder, t3Builder: t3Builder)
			        }
			        func __safeDI_t4Builder(t2: T2) -> T4 {
			            let t2Builder = Instantiator<T2>(__safeDI_t2)
			            return T4(t2: t2, t2Builder: t2Builder)
			        }
			        func __safeDI_t3Builder() -> T3 {
			            let t2Builder = Instantiator<T2>(__safeDI_t2)
			            return T3(t2Builder: t2Builder, t2: nil)
			        }
			        let t2: T2 = __safeDI_t2()
			        self.init(t2: t2)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNilToFunctionOfLabelItsOwnPlaceDeclares_whenCloserIsBeneathAnotherDeclarationOfTheLabel() async throws {
		// `T2` builds `t0: T0` beneath the root's own `t0`, by a call of the function the root's `t0` places. The `T1` beneath
		// reads `t0` only if available, and the place being built hides every `t0` above it, so the call passes `nil`, as the
		// tree does, though the function's place sees the root's `t0` too.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let t0: T0", "@Instantiated let t1: T0", "@Instantiated let t3: T3"]),
				seamFixtureType(named: "T0", isFinalClass: true, declarations: ["@Instantiated let t1Builder: Instantiator<T1>"]),
				seamFixtureType(named: "T1", isFinalClass: true, declarations: ["@Received(fulfilledByDependencyNamed: \"t0\", ofType: T0.self, onlyIfAvailable: true) let t1: T0?"]),
				seamFixtureType(named: "T2", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let t1: T0?", "@Instantiated let t0: T0"]),
				seamFixtureType(named: "T3", isFinalClass: true, declarations: ["@Instantiated let t2: T2", "@Received(onlyIfAvailable: true) let t0: T0?"]),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t0(t0: T0?) -> T0 {
			            let t1Builder = Instantiator<T1> {
			                __safeDI_t1Builder(t0: t0)
			            }
			            return T0(t1Builder: t1Builder)
			        }
			        func __safeDI_t1Builder(t0: T0?) -> T1 {
			            let t1: T0? = t0 // Declared as T1.t1
			            return T1(t1: t1)
			        }
			        let t0: T0 = __safeDI_t0(t0: nil)
			        let t1: T0 = __safeDI_t0(t0: t0)
			        func __safeDI_t2() -> T2 {
			            let t0: T0 = __safeDI_t0(t0: nil)
			            return T2(t1: t1, t0: t0)
			        }
			        func __safeDI_t3() -> T3 {
			            let t2: T2 = __safeDI_t2()
			            return T3(t2: t2, t0: t0)
			        }
			        let t3: T3 = __safeDI_t3()
			        self.init(t0: t0, t1: t1, t3: t3)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func layingOutRoots<Output>(
		filesToDelete: inout [URL],
		_ body: (inout [URL]) async throws -> Output,
	) async throws -> (Output, [NodeRecordsReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await body(&filesMade)
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream {
			reports.append(report)
		}
		return (output, reports)
	}
}
