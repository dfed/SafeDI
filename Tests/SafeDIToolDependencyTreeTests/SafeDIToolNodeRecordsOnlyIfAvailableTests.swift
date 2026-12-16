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
	mutating func generate_takesLabelOptionally_whenSharedFunctionsCallFromRootPassesNilAndAnotherPassesValue() async throws {
		// `T2` reads `lazyT4` only if available. The root's `t4Builder` builds `T3`, and so `T2`, with no `lazyT4` above, and
		// `T1`'s `t3Builder` builds them beneath `T1`'s `lazyT4`. One function serves both calls of `T3`: the root's passes
		// `nil`, so the function takes `lazyT4` optionally, as 2.4.5 types it.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(t4Builder: Instantiator<T3>, t1Builder: Instantiator<T1>) {
			        self.t4Builder = t4Builder
			        self.t1Builder = t1Builder
			    }

			    @Instantiated let t4Builder: Instantiator<T3>
			    @Instantiated let t1Builder: Instantiator<T1>
			}

			@Instantiable
			public final class T1: Instantiable {
			    public init(lazyT4: LazilyInstantiated<T4>, t3Builder: Instantiator<T3>) {
			        self.lazyT4 = lazyT4
			        self.t3Builder = t3Builder
			    }

			    @Instantiated let lazyT4: LazilyInstantiated<T4>
			    @Instantiated let t3Builder: Instantiator<T3>
			}

			@Instantiable
			public final class T2: Instantiable {
			    public init(anyT1Builder: ErasedInstantiator<(), AnyT1>, lazyT4: T4?) {
			        self.anyT1Builder = anyT1Builder
			        self.lazyT4 = lazyT4
			    }

			    @Instantiated(fulfilledByType: "T1", erasedToConcreteExistential: true) let anyT1Builder: ErasedInstantiator<(), AnyT1>
			    @Received(onlyIfAvailable: true) let lazyT4: T4?
			}

			@Instantiable
			public final class T3: Instantiable {
			    public init(t2Builder: Instantiator<T2>) {
			        self.t2Builder = t2Builder
			    }

			    @Instantiated let t2Builder: Instantiator<T2>
			}

			@Instantiable
			public final class T4: Instantiable {
			    public init() {}
			}

			public final class AnyT1 {
			    public init(_ value: T1) {
			        self.value = value
			    }

			    public let value: T1
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_t4Builder(lazyT4: LazilyInstantiated<T4>?) -> T3 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder(lazyT4: lazyT4)
		            }
		            return T3(t2Builder: t2Builder)
		        }
		        func __safeDI_t2Builder(lazyT4: LazilyInstantiated<T4>?) -> T2 {
		            let anyT1Builder = ErasedInstantiator<(), AnyT1> {
		                AnyT1(__safeDI_anyT1Builder())
		            }
		            return T2(anyT1Builder: anyT1Builder, lazyT4: lazyT4?.instance)
		        }
		        func __safeDI_anyT1Builder() -> T1 {
		            let lazyT4 = LazilyInstantiated<T4>(__safeDI_lazyT4)
		            let t3Builder = Instantiator<T3> {
		                __safeDI_t4Builder(lazyT4: lazyT4)
		            }
		            return T1(lazyT4: lazyT4, t3Builder: t3Builder)
		        }
		        func __safeDI_lazyT4() -> T4 {
		            T4()
		        }
		        let t4Builder = Instantiator<T3> {
		            __safeDI_t4Builder(lazyT4: nil)
		        }
		        let t1Builder = Instantiator<T1>(__safeDI_anyT1Builder)
		        self.init(t4Builder: t4Builder, t1Builder: t1Builder)
		    }
		}
		"""])
	}

	@Test
	mutating func generate_readsEachCallsValue_whenCycleMemberTheRootBuildsBeforeItsLabelIsBuiltAgainBeneathALoopBuiltAfterIt() async throws {
		// `T1` receives `t3` only if available. The root builds `t1Builder` before `t3`, so its `T1` reads `nil`; the `T1` that
		// `T4` builds beneath the root's later `t2Builder` reads the root's `t3`, as 2.4.5 builds it. Both call `T1`'s one
		// function, which takes `t3`: its construction reads that parameter, which each call passes as it sees it.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(t1Builder: Instantiator<T1>, t3: T3, t2Builder: Instantiator<T2>, anyT3Builder: ErasedInstantiator<(), AnyT3>) {
			        self.t1Builder = t1Builder
			        self.t3 = t3
			        self.t2Builder = t2Builder
			        self.anyT3Builder = anyT3Builder
			    }

			    @Instantiated let t1Builder: Instantiator<T1>
			    @Instantiated let t3: T3
			    @Instantiated let t2Builder: Instantiator<T2>
			    @Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
			}

			@Instantiable
			public final class T1: Instantiable {
			    public init(t2Builder: Instantiator<T2>, t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) {
			        self.t2Builder = t2Builder
			        self.t3 = t3
			        self.anyT3Builder = anyT3Builder
			    }

			    @Instantiated let t2Builder: Instantiator<T2>
			    @Received(onlyIfAvailable: true) let t3: T3?
			    @Received let anyT3Builder: ErasedInstantiator<(), AnyT3>
			}

			@Instantiable
			public final class T2: Instantiable {
			    public init(t4Builder: Instantiator<T4>) {
			        self.t4Builder = t4Builder
			    }

			    @Instantiated let t4Builder: Instantiator<T4>
			}

			@Instantiable
			public final class T4: Instantiable {
			    public init(t1Builder: Instantiator<T1>) {
			        self.t1Builder = t1Builder
			    }

			    @Instantiated let t1Builder: Instantiator<T1>
			}

			@Instantiable
			public final class T3: Instantiable {
			    public init(t1Builder: Instantiator<T1>) {
			        self.t1Builder = t1Builder
			    }

			    @Received let t1Builder: Instantiator<T1>
			}

			public final class AnyT3 {
			    public init(_ value: T3) {
			        self.value = value
			    }

			    public let value: T3
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_anyT3Builder() -> T3 {
		            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
		            return T3(t1Builder: t1Builder)
		        }
		        func __safeDI_anyT3Builder_received() -> T3 {
		            __safeDI_anyT3Builder()
		        }
		        func __safeDI_t1Builder(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder(t3: t3, anyT3Builder: anyT3Builder)
		            }
		            return T1(t2Builder: t2Builder, t3: t3, anyT3Builder: anyT3Builder)
		        }
		        func __safeDI_t2Builder(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T2 {
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder(t3: t3, anyT3Builder: anyT3Builder)
		            }
		            return T2(t4Builder: t4Builder)
		        }
		        func __safeDI_t4Builder(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T4 {
		            func __safeDI_t1Builder_received() -> T1 {
		                __safeDI_t1Builder(t3: t3, anyT3Builder: anyT3Builder)
		            }
		            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
		            return T4(t1Builder: t1Builder)
		        }
		        func __safeDI_t1Builder_received() -> T1 {
		            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
		                AnyT3(__safeDI_anyT3Builder_received())
		            }
		            return __safeDI_t1Builder(t3: nil, anyT3Builder: anyT3Builder)
		        }
		        let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
		        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
		            AnyT3(__safeDI_anyT3Builder_received())
		        }
		        let t3 = T3(t1Builder: t1Builder)
		        let t2Builder = Instantiator<T2> {
		            __safeDI_t2Builder(t3: t3, anyT3Builder: anyT3Builder)
		        }
		        self.init(t1Builder: t1Builder, t3: t3, t2Builder: t2Builder, anyT3Builder: anyT3Builder)
		    }
		}
		"""])
	}

	@Test
	mutating func generate_readsEachCallsValue_whenUnrelatedCycleHoldsMemberDeclaredAsTheLabelCycleMemberReceivesOnlyIfAvailable() async throws {
		// The graph of `generate_readsEachCallsValue_whenCycleMemberTheRootBuildsBeforeItsLabelIsBuiltAgainBeneathALoopBuiltAfterIt`
		// beside a second cycle, of `T6` and the `T7` it declares as `t3`. That `t3` is no member of `T1`'s cycle, so `T1`
		// still reads the root's `t3` from its function's parameter, as 2.4.5 builds it.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(t1Builder: Instantiator<T1>, t3: T3, t2Builder: Instantiator<T2>, anyT3Builder: ErasedInstantiator<(), AnyT3>, t6Builder: Instantiator<T6>, t6: T6) {
			        self.t6Builder = t6Builder
			        self.t6 = t6
			        self.t1Builder = t1Builder
			        self.t3 = t3
			        self.t2Builder = t2Builder
			        self.anyT3Builder = anyT3Builder
			    }

			    @Instantiated let t1Builder: Instantiator<T1>
			    @Instantiated let t3: T3
			    @Instantiated let t2Builder: Instantiator<T2>
			    @Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
			    @Instantiated let t6Builder: Instantiator<T6>
			    @Instantiated let t6: T6
			}

			@Instantiable
			public final class T1: Instantiable {
			    public init(t2Builder: Instantiator<T2>, t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) {
			        self.t2Builder = t2Builder
			        self.t3 = t3
			        self.anyT3Builder = anyT3Builder
			    }

			    @Instantiated let t2Builder: Instantiator<T2>
			    @Received(onlyIfAvailable: true) let t3: T3?
			    @Received let anyT3Builder: ErasedInstantiator<(), AnyT3>
			}

			@Instantiable
			public final class T2: Instantiable {
			    public init(t4Builder: Instantiator<T4>) {
			        self.t4Builder = t4Builder
			    }

			    @Instantiated let t4Builder: Instantiator<T4>
			}

			@Instantiable
			public final class T4: Instantiable {
			    public init(t1Builder: Instantiator<T1>) {
			        self.t1Builder = t1Builder
			    }

			    @Instantiated let t1Builder: Instantiator<T1>
			}

			@Instantiable
			public final class T3: Instantiable {
			    public init(t1Builder: Instantiator<T1>) {
			        self.t1Builder = t1Builder
			    }

			    @Received let t1Builder: Instantiator<T1>
			}

			public final class AnyT3 {
			    public init(_ value: T3) {
			        self.value = value
			    }

			    public let value: T3
			}

			@Instantiable
			public final class T6: Instantiable {
			    public init(t3: T7) {
			        self.t3 = t3
			    }

			    @Instantiated let t3: T7
			}

			@Instantiable
			public final class T7: Instantiable {
			    public init(t6Builder: Instantiator<T6>) {
			        self.t6Builder = t6Builder
			    }

			    @Instantiated let t6Builder: Instantiator<T6>
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_anyT3Builder() -> T3 {
		            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
		            return T3(t1Builder: t1Builder)
		        }
		        func __safeDI_anyT3Builder_received() -> T3 {
		            __safeDI_anyT3Builder()
		        }
		        func __safeDI_t1Builder(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder(t3: t3, anyT3Builder: anyT3Builder)
		            }
		            return T1(t2Builder: t2Builder, t3: t3, anyT3Builder: anyT3Builder)
		        }
		        func __safeDI_t2Builder(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T2 {
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder(t3: t3, anyT3Builder: anyT3Builder)
		            }
		            return T2(t4Builder: t4Builder)
		        }
		        func __safeDI_t4Builder(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T4 {
		            func __safeDI_t1Builder_received() -> T1 {
		                __safeDI_t1Builder(t3: t3, anyT3Builder: anyT3Builder)
		            }
		            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
		            return T4(t1Builder: t1Builder)
		        }
		        func __safeDI_t1Builder_received() -> T1 {
		            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
		                AnyT3(__safeDI_anyT3Builder_received())
		            }
		            return __safeDI_t1Builder(t3: nil, anyT3Builder: anyT3Builder)
		        }
		        let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
		        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
		            AnyT3(__safeDI_anyT3Builder_received())
		        }
		        let t3 = T3(t1Builder: t1Builder)
		        let t2Builder = Instantiator<T2> {
		            __safeDI_t2Builder(t3: t3, anyT3Builder: anyT3Builder)
		        }
		        func __safeDI_t6Builder() -> T6 {
		            let t3: T7 = __safeDI_t3()
		            return T6(t3: t3)
		        }
		        func __safeDI_t3() -> T7 {
		            let t6Builder = Instantiator<T6>(__safeDI_t6Builder)
		            return T7(t6Builder: t6Builder)
		        }
		        let t6Builder = Instantiator<T6>(__safeDI_t6Builder)
		        let t6: T6 = __safeDI_t6Builder()
		        self.init(t1Builder: t1Builder, t3: t3, t2Builder: t2Builder, anyT3Builder: anyT3Builder, t6Builder: t6Builder, t6: t6)
		    }
		}
		"""])
	}

	@Test
	mutating func generate_readsEachCallsValue_whenCycleMemberIsDeclaredAsTheLabelOfAnotherType() async throws {
		// `T1` receives `t3: T3?` only if available. `T2`, of `T1`'s cycle, declares `t3: T8`, another type, and `T4`, beneath
		// it, declares the `t3: T3` that `T5`'s `T1` reads. That `T3` is on no cycle, so `T1`'s construction reads the value each
		// call passes: `T5`'s passes `T4`'s `t3`, and the root's and `T4`'s own, each made before its `t3`, pass `nil`.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(t1Builder: Instantiator<T1>, t3: T3, t2Builder: Instantiator<T2>, anyT3Builder: ErasedInstantiator<(), AnyT3>) {
			        self.t1Builder = t1Builder
			        self.t3 = t3
			        self.t2Builder = t2Builder
			        self.anyT3Builder = anyT3Builder
			    }

			    @Instantiated let t1Builder: Instantiator<T1>
			    @Instantiated let t3: T3
			    @Instantiated let t2Builder: Instantiator<T2>
			    @Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
			}

			@Instantiable
			public final class T1: Instantiable {
			    public init(t2Builder: Instantiator<T2>, t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) {
			        self.t2Builder = t2Builder
			        self.t3 = t3
			        self.anyT3Builder = anyT3Builder
			    }

			    @Instantiated let t2Builder: Instantiator<T2>
			    @Received(onlyIfAvailable: true) let t3: T3?
			    @Received let anyT3Builder: ErasedInstantiator<(), AnyT3>
			}

			@Instantiable
			public final class T2: Instantiable {
			    public init(t3: T8) {
			        self.t3 = t3
			    }
			    @Instantiated let t3: T8
			}
			@Instantiable
			public final class T8: Instantiable {
			    public init(t4Builder: Instantiator<T4>) {
			        self.t4Builder = t4Builder
			    }
			    @Instantiated let t4Builder: Instantiator<T4>
			}
			@Instantiable
			public final class T4: Instantiable {
			    public init(t5Builder: Instantiator<T5>, t1Builder: Instantiator<T1>, t3: T3) {
			        self.t5Builder = t5Builder
			        self.t1Builder = t1Builder
			        self.t3 = t3
			    }
			    @Instantiated let t5Builder: Instantiator<T5>
			    @Instantiated let t1Builder: Instantiator<T1>
			    @Instantiated let t3: T3
			}
			@Instantiable
			public final class T5: Instantiable {
			    public init(t1Builder: Instantiator<T1>) {
			        self.t1Builder = t1Builder
			    }
			    @Instantiated let t1Builder: Instantiator<T1>
			}
			@Instantiable
			public final class T3: Instantiable {
			    public init(t1Builder: Instantiator<T1>) {
			        self.t1Builder = t1Builder
			    }

			    @Received let t1Builder: Instantiator<T1>
			}

			public final class AnyT3 {
			    public init(_ value: T3) {
			        self.value = value
			    }

			    public let value: T3
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_anyT3Builder() -> T3 {
		            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
		            return T3(t1Builder: t1Builder)
		        }
		        func __safeDI_anyT3Builder_received() -> T3 {
		            __safeDI_anyT3Builder()
		        }
		        func __safeDI_t1Builder(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder(anyT3Builder: anyT3Builder)
		            }
		            return T1(t2Builder: t2Builder, t3: t3, anyT3Builder: anyT3Builder)
		        }
		        func __safeDI_t2Builder(anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T2 {
		            let t3: T8 = __safeDI_t3(anyT3Builder: anyT3Builder)
		            return T2(t3: t3)
		        }
		        func __safeDI_t3(anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T8 {
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder(anyT3Builder: anyT3Builder)
		            }
		            return T8(t4Builder: t4Builder)
		        }
		        func __safeDI_t4Builder(anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T4 {
		            func __safeDI_t1Builder_received(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
		                __safeDI_t1Builder(t3: t3, anyT3Builder: anyT3Builder)
		            }
		            let t1Builder = Instantiator<T1> {
		                __safeDI_t1Builder_received(t3: nil, anyT3Builder: anyT3Builder)
		            }
		            let t3 = T3(t1Builder: t1Builder)
		            let t5Builder = Instantiator<T5> {
		                __safeDI_t5Builder(t3: t3, anyT3Builder: anyT3Builder)
		            }
		            return T4(t5Builder: t5Builder, t1Builder: t1Builder, t3: t3)
		        }
		        func __safeDI_t5Builder(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T5 {
		            func __safeDI_t1Builder_received(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
		                __safeDI_t1Builder(t3: t3, anyT3Builder: anyT3Builder)
		            }
		            let t1Builder = Instantiator<T1> {
		                __safeDI_t1Builder_received(t3: t3, anyT3Builder: anyT3Builder)
		            }
		            return T5(t1Builder: t1Builder)
		        }
		        func __safeDI_t1Builder_received() -> T1 {
		            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
		                AnyT3(__safeDI_anyT3Builder_received())
		            }
		            return __safeDI_t1Builder(t3: nil, anyT3Builder: anyT3Builder)
		        }
		        let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
		        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
		            AnyT3(__safeDI_anyT3Builder_received())
		        }
		        let t3 = T3(t1Builder: t1Builder)
		        let t2Builder = Instantiator<T2> {
		            __safeDI_t2Builder(anyT3Builder: anyT3Builder)
		        }
		        self.init(t1Builder: t1Builder, t3: t3, t2Builder: t2Builder, anyT3Builder: anyT3Builder)
		    }
		}
		"""])
	}

	@Test
	mutating func generate_passesNil_whenCycleMemberReceivesOnlyIfAvailableLabelAnotherCycleMemberIsDeclaredAsAnOptionalOf() async throws {
		// The graph of `generate_passesNil_whenCycleMemberReceivesOnlyIfAvailableLabelAnotherCycleMemberIsDeclaredAs`, whose
		// `T0` declares its `t2` as an optional. That `t2` is still being built where it builds `t5Builder` all the same.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(t5Builder: Instantiator<T5>) {
			        self.t5Builder = t5Builder
			    }

			    @Instantiated let t5Builder: Instantiator<T5>
			}

			@Instantiable
			public final class T5: Instantiable {
			    public init(t0Builder: Instantiator<T0>, anyT4Builder: Instantiator<T4>, t2: T2?) {
			        self.t0Builder = t0Builder
			        self.anyT4Builder = anyT4Builder
			        self.t2 = t2
			    }

			    @Instantiated let t0Builder: Instantiator<T0>
			    @Instantiated let anyT4Builder: Instantiator<T4>
			    @Received(onlyIfAvailable: true) let t2: T2?
			}

			@Instantiable
			public final class T0: Instantiable {
			    public init(t2: T2?) {
			        self.t2 = t2
			    }

			    @Instantiated(onlyIfAvailable: true) let t2: T2?
			}

			@Instantiable
			public final class T2: Instantiable {
			    public init(t4Builder: Instantiator<T4>, t5Builder: Instantiator<T5>, t2Builder: Instantiator<T2>?) {
			        self.t4Builder = t4Builder
			        self.t5Builder = t5Builder
			        self.t2Builder = t2Builder
			    }

			    @Instantiated let t4Builder: Instantiator<T4>
			    @Instantiated let t5Builder: Instantiator<T5>
			    @Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?
			}

			@Instantiable
			public final class T4: Instantiable {
			    public init(t2Builder: Instantiator<T2>) {
			        self.t2Builder = t2Builder
			    }

			    @Instantiated let t2Builder: Instantiator<T2>
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_t5Builder(t2: T2?, t2Builder: Instantiator<T2>?) -> T5 {
		            let t0Builder = Instantiator<T0> {
		                __safeDI_t0Builder(t2Builder: t2Builder)
		            }
		            let anyT4Builder = Instantiator<T4>(__safeDI_t4Builder)
		            return T5(t0Builder: t0Builder, anyT4Builder: anyT4Builder, t2: nil)
		        }
		        func __safeDI_t0Builder(t2Builder: Instantiator<T2>?) -> T0 {
		            let t2: T2? = __safeDI_t2(t2Builder: t2Builder)
		            return T0(t2: t2)
		        }
		        func __safeDI_t2(t2Builder: Instantiator<T2>?) -> T2 {
		            let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
		            let t5Builder = Instantiator<T5> {
		                __safeDI_t5Builder(t2: nil, t2Builder: t2Builder)
		            }
		            return T2(t4Builder: t4Builder, t5Builder: t5Builder, t2Builder: t2Builder)
		        }
		        func __safeDI_t4Builder() -> T4 {
		            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
		            return T4(t2Builder: t2Builder)
		        }
		        func __safeDI_t2Builder() -> T2 {
		            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
		            let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
		            let t5Builder = Instantiator<T5> {
		                __safeDI_t5Builder(t2: nil, t2Builder: t2Builder)
		            }
		            return T2(t4Builder: t4Builder, t5Builder: t5Builder, t2Builder: t2Builder)
		        }
		        let t5Builder = Instantiator<T5> {
		            __safeDI_t5Builder(t2: nil, t2Builder: nil)
		        }
		        self.init(t5Builder: t5Builder)
		    }
		}
		"""])
	}

	@Test
	mutating func generate_passesNil_whenCycleMemberIsDeclaredAsTheLabelOfAnotherTypeAndNothingDeclaresItsOwnType() async throws {
		// `T1` receives `t3: T3?` only if available. Nothing declares a `T3`: the one `t3`, which `T2`, of `T1`'s cycle,
		// declares, is a `T8`. So `T1`'s construction writes `nil`.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(t1Builder: Instantiator<T1>, t2Builder: Instantiator<T2>, anyT3Builder: ErasedInstantiator<(), AnyT3>) {
			        self.t1Builder = t1Builder
			        self.t2Builder = t2Builder
			        self.anyT3Builder = anyT3Builder
			    }

			    @Instantiated let t1Builder: Instantiator<T1>
			    @Instantiated let t2Builder: Instantiator<T2>
			    @Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
			}

			@Instantiable
			public final class T1: Instantiable {
			    public init(t2Builder: Instantiator<T2>, t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) {
			        self.t2Builder = t2Builder
			        self.t3 = t3
			        self.anyT3Builder = anyT3Builder
			    }

			    @Instantiated let t2Builder: Instantiator<T2>
			    @Received(onlyIfAvailable: true) let t3: T3?
			    @Received let anyT3Builder: ErasedInstantiator<(), AnyT3>
			}

			@Instantiable
			public final class T2: Instantiable {
			    public init(t3: T8) {
			        self.t3 = t3
			    }
			    @Instantiated let t3: T8
			}
			@Instantiable
			public final class T8: Instantiable {
			    public init(t4Builder: Instantiator<T4>) {
			        self.t4Builder = t4Builder
			    }
			    @Instantiated let t4Builder: Instantiator<T4>
			}
			@Instantiable
			public final class T4: Instantiable {
			    public init(t5Builder: Instantiator<T5>, t1Builder: Instantiator<T1>) {
			        self.t5Builder = t5Builder
			        self.t1Builder = t1Builder
			    }
			    @Instantiated let t5Builder: Instantiator<T5>
			    @Instantiated let t1Builder: Instantiator<T1>
			}
			@Instantiable
			public final class T5: Instantiable {
			    public init(t1Builder: Instantiator<T1>) {
			        self.t1Builder = t1Builder
			    }
			    @Instantiated let t1Builder: Instantiator<T1>
			}
			@Instantiable
			public final class T3: Instantiable {
			    public init(t1Builder: Instantiator<T1>) {
			        self.t1Builder = t1Builder
			    }

			    @Received let t1Builder: Instantiator<T1>
			}

			public final class AnyT3 {
			    public init(_ value: T3) {
			        self.value = value
			    }

			    public let value: T3
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_t1Builder_received() -> T1 {
		            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
		                AnyT3(__safeDI_anyT3Builder_received())
		            }
		            return __safeDI_t1Builder(anyT3Builder: anyT3Builder)
		        }
		        func __safeDI_anyT3Builder() -> T3 {
		            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
		            return T3(t1Builder: t1Builder)
		        }
		        func __safeDI_anyT3Builder_received() -> T3 {
		            __safeDI_anyT3Builder()
		        }
		        func __safeDI_t1Builder(anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder(anyT3Builder: anyT3Builder)
		            }
		            return T1(t2Builder: t2Builder, t3: nil, anyT3Builder: anyT3Builder)
		        }
		        func __safeDI_t2Builder(anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T2 {
		            let t3: T8 = __safeDI_t3(anyT3Builder: anyT3Builder)
		            return T2(t3: t3)
		        }
		        func __safeDI_t3(anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T8 {
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder(anyT3Builder: anyT3Builder)
		            }
		            return T8(t4Builder: t4Builder)
		        }
		        func __safeDI_t4Builder(anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T4 {
		            let t5Builder = Instantiator<T5> {
		                __safeDI_t5Builder(anyT3Builder: anyT3Builder)
		            }
		            func __safeDI_t1Builder_received(anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
		                __safeDI_t1Builder(anyT3Builder: anyT3Builder)
		            }
		            let t1Builder = Instantiator<T1> {
		                __safeDI_t1Builder_received(anyT3Builder: anyT3Builder)
		            }
		            return T4(t5Builder: t5Builder, t1Builder: t1Builder)
		        }
		        func __safeDI_t5Builder(anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T5 {
		            func __safeDI_t1Builder_received(anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
		                __safeDI_t1Builder(anyT3Builder: anyT3Builder)
		            }
		            let t1Builder = Instantiator<T1> {
		                __safeDI_t1Builder_received(anyT3Builder: anyT3Builder)
		            }
		            return T5(t1Builder: t1Builder)
		        }
		        let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
		        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
		            AnyT3(__safeDI_anyT3Builder_received())
		        }
		        let t2Builder = Instantiator<T2> {
		            __safeDI_t2Builder(anyT3Builder: anyT3Builder)
		        }
		        self.init(t1Builder: t1Builder, t2Builder: t2Builder, anyT3Builder: anyT3Builder)
		    }
		}
		"""])
	}

	@Test
	mutating func generate_passesNil_whenCycleMemberReceivesOnlyIfAvailableLabelAnotherCycleMemberIsDeclaredAsWithErasedType() async throws {
		// The graph of `generate_passesNil_whenCycleMemberReceivesOnlyIfAvailableLabelAnotherCycleMemberIsDeclaredAs`, whose
		// `T0` declares its `t2` erased to `AnyT2`, the type `T5` receives.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(t5Builder: Instantiator<T5>) {
			        self.t5Builder = t5Builder
			    }

			    @Instantiated let t5Builder: Instantiator<T5>
			}

			@Instantiable
			public final class T5: Instantiable {
			    public init(t0Builder: Instantiator<T0>, anyT4Builder: Instantiator<T4>, t2: AnyT2?) {
			        self.t0Builder = t0Builder
			        self.anyT4Builder = anyT4Builder
			        self.t2 = t2
			    }

			    @Instantiated let t0Builder: Instantiator<T0>
			    @Instantiated let anyT4Builder: Instantiator<T4>
			    @Received(onlyIfAvailable: true) let t2: AnyT2?
			}

			@Instantiable
			public final class T0: Instantiable {
			    public init(t2: AnyT2) {
			        self.t2 = t2
			    }

			    @Instantiated(fulfilledByType: "T2", erasedToConcreteExistential: true) let t2: AnyT2
			}

			@Instantiable
			public final class T2: Instantiable {
			    public init(t4Builder: Instantiator<T4>, t5Builder: Instantiator<T5>, t2Builder: Instantiator<T2>?) {
			        self.t4Builder = t4Builder
			        self.t5Builder = t5Builder
			        self.t2Builder = t2Builder
			    }

			    @Instantiated let t4Builder: Instantiator<T4>
			    @Instantiated let t5Builder: Instantiator<T5>
			    @Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?
			}

			@Instantiable
			public final class T4: Instantiable {
			    public init(t2Builder: Instantiator<T2>) {
			        self.t2Builder = t2Builder
			    }

			    @Instantiated let t2Builder: Instantiator<T2>
			}

			public final class AnyT2 {
			    public init(_ value: T2) { self.value = value }
			    public let value: T2
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_t5Builder(t2: AnyT2?, t2Builder: Instantiator<T2>?) -> T5 {
		            let t0Builder = Instantiator<T0> {
		                __safeDI_t0Builder(t2Builder: t2Builder)
		            }
		            let anyT4Builder = Instantiator<T4>(__safeDI_t4Builder)
		            return T5(t0Builder: t0Builder, anyT4Builder: anyT4Builder, t2: nil)
		        }
		        func __safeDI_t0Builder(t2Builder: Instantiator<T2>?) -> T0 {
		            let t2 = AnyT2(__safeDI_t2(t2Builder: t2Builder))
		            return T0(t2: t2)
		        }
		        func __safeDI_t2(t2Builder: Instantiator<T2>?) -> T2 {
		            let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
		            let t5Builder = Instantiator<T5> {
		                __safeDI_t5Builder(t2: nil, t2Builder: t2Builder)
		            }
		            return T2(t4Builder: t4Builder, t5Builder: t5Builder, t2Builder: t2Builder)
		        }
		        func __safeDI_t4Builder() -> T4 {
		            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
		            return T4(t2Builder: t2Builder)
		        }
		        func __safeDI_t2Builder() -> T2 {
		            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
		            let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
		            let t5Builder = Instantiator<T5> {
		                __safeDI_t5Builder(t2: nil, t2Builder: t2Builder)
		            }
		            return T2(t4Builder: t4Builder, t5Builder: t5Builder, t2Builder: t2Builder)
		        }
		        let t5Builder = Instantiator<T5> {
		            __safeDI_t5Builder(t2: nil, t2Builder: nil)
		        }
		        self.init(t5Builder: t5Builder)
		    }
		}
		"""])
	}

	@Test
	mutating func generate_passesNil_whenCycleMemberReceivesOnlyIfAvailableLabelAnotherCycleMemberIsDeclaredAsInLazyWrapper() async throws {
		// The graph of `generate_passesNil_whenCycleMemberReceivesOnlyIfAvailableLabelAnotherCycleMemberIsDeclaredAs`, whose
		// `T0` declares its `t2` as a `LazilyInstantiated<T2>`, whose instance `T5` receives.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(t5Builder: Instantiator<T5>) {
			        self.t5Builder = t5Builder
			    }

			    @Instantiated let t5Builder: Instantiator<T5>
			}

			@Instantiable
			public final class T5: Instantiable {
			    public init(t0Builder: Instantiator<T0>, anyT4Builder: Instantiator<T4>, t2: T2?) {
			        self.t0Builder = t0Builder
			        self.anyT4Builder = anyT4Builder
			        self.t2 = t2
			    }

			    @Instantiated let t0Builder: Instantiator<T0>
			    @Instantiated let anyT4Builder: Instantiator<T4>
			    @Received(onlyIfAvailable: true) let t2: T2?
			}

			@Instantiable
			public final class T0: Instantiable {
			    public init(t2: LazilyInstantiated<T2>) {
			        self.t2 = t2
			    }

			    @Instantiated let t2: LazilyInstantiated<T2>
			}

			@Instantiable
			public final class T2: Instantiable {
			    public init(t4Builder: Instantiator<T4>, t5Builder: Instantiator<T5>, t2Builder: Instantiator<T2>?) {
			        self.t4Builder = t4Builder
			        self.t5Builder = t5Builder
			        self.t2Builder = t2Builder
			    }

			    @Instantiated let t4Builder: Instantiator<T4>
			    @Instantiated let t5Builder: Instantiator<T5>
			    @Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?
			}

			@Instantiable
			public final class T4: Instantiable {
			    public init(t2Builder: Instantiator<T2>) {
			        self.t2Builder = t2Builder
			    }

			    @Instantiated let t2Builder: Instantiator<T2>
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_t5Builder(t2: T2?, t2Builder: Instantiator<T2>?) -> T5 {
		            let t0Builder = Instantiator<T0> {
		                __safeDI_t0Builder(t2Builder: t2Builder)
		            }
		            let anyT4Builder = Instantiator<T4>(__safeDI_t4Builder)
		            return T5(t0Builder: t0Builder, anyT4Builder: anyT4Builder, t2: nil)
		        }
		        func __safeDI_t0Builder(t2Builder: Instantiator<T2>?) -> T0 {
		            let t2 = LazilyInstantiated<T2> {
		                __safeDI_t2(t2Builder: t2Builder)
		            }
		            return T0(t2: t2)
		        }
		        func __safeDI_t2(t2Builder: Instantiator<T2>?) -> T2 {
		            let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
		            let t5Builder = Instantiator<T5> {
		                __safeDI_t5Builder(t2: nil, t2Builder: t2Builder)
		            }
		            return T2(t4Builder: t4Builder, t5Builder: t5Builder, t2Builder: t2Builder)
		        }
		        func __safeDI_t4Builder() -> T4 {
		            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
		            return T4(t2Builder: t2Builder)
		        }
		        func __safeDI_t2Builder() -> T2 {
		            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
		            let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
		            let t5Builder = Instantiator<T5> {
		                __safeDI_t5Builder(t2: nil, t2Builder: t2Builder)
		            }
		            return T2(t4Builder: t4Builder, t5Builder: t5Builder, t2Builder: t2Builder)
		        }
		        let t5Builder = Instantiator<T5> {
		            __safeDI_t5Builder(t2: nil, t2Builder: nil)
		        }
		        self.init(t5Builder: t5Builder)
		    }
		}
		"""])
	}

	@Test
	mutating func generate_readsEachCallsValue_whenCycleMemberReceivesOnlyIfAvailableLabelAnotherCycleMemberIsRenamedTo() async throws {
		// The graph of `generate_passesNil_whenCycleMemberReceivesOnlyIfAvailableLabelAnotherCycleMemberIsDeclaredAs`, whose
		// `T0` declares the `T2` as `mate`, which `T9`, beneath it, receives renamed to `t2`. `T9` builds `T5` once `mate` is
		// built, so `T5`'s construction reads the `t2` that `T9`'s call passes, and the root's call passes `nil`.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(t5Builder: Instantiator<T5>) {
			        self.t5Builder = t5Builder
			    }

			    @Instantiated let t5Builder: Instantiator<T5>
			}

			@Instantiable
			public final class T5: Instantiable {
			    public init(t0Builder: Instantiator<T0>, anyT4Builder: Instantiator<T4>, t2: T2?) {
			        self.t0Builder = t0Builder
			        self.anyT4Builder = anyT4Builder
			        self.t2 = t2
			    }

			    @Instantiated let t0Builder: Instantiator<T0>
			    @Instantiated let anyT4Builder: Instantiator<T4>
			    @Received(onlyIfAvailable: true) let t2: T2?
			}

			@Instantiable
			public final class T0: Instantiable {
			    public init(mate: T2, t9Builder: Instantiator<T9>) {
			        self.mate = mate
			        self.t9Builder = t9Builder
			    }

			    @Instantiated let mate: T2
			    @Instantiated let t9Builder: Instantiator<T9>
			}

			@Instantiable
			public final class T2: Instantiable {
			    public init(t4Builder: Instantiator<T4>, t5Builder: Instantiator<T5>, t2Builder: Instantiator<T2>?) {
			        self.t4Builder = t4Builder
			        self.t5Builder = t5Builder
			        self.t2Builder = t2Builder
			    }

			    @Instantiated let t4Builder: Instantiator<T4>
			    @Instantiated let t5Builder: Instantiator<T5>
			    @Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?
			}

			@Instantiable
			public final class T4: Instantiable {
			    public init(t2Builder: Instantiator<T2>) {
			        self.t2Builder = t2Builder
			    }

			    @Instantiated let t2Builder: Instantiator<T2>
			}

			@Instantiable
			public final class T9: Instantiable {
			    public init(t2: T2, t5Builder: Instantiator<T5>) {
			        self.t2 = t2
			        self.t5Builder = t5Builder
			    }

			    @Received(fulfilledByDependencyNamed: "mate", ofType: T2.self) let t2: T2
			    @Instantiated let t5Builder: Instantiator<T5>
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_t5Builder(t2: T2?, t2Builder: Instantiator<T2>?) -> T5 {
		            let t0Builder = Instantiator<T0> {
		                __safeDI_t0Builder(t2Builder: t2Builder, t2: t2)
		            }
		            let anyT4Builder = Instantiator<T4> {
		                __safeDI_t4Builder(t2: t2)
		            }
		            return T5(t0Builder: t0Builder, anyT4Builder: anyT4Builder, t2: t2)
		        }
		        func __safeDI_t0Builder(t2Builder: Instantiator<T2>?, t2: T2?) -> T0 {
		            let mate: T2 = __safeDI_mate(t2Builder: t2Builder, t2: t2)
		            let t9Builder = Instantiator<T9> {
		                __safeDI_t9Builder(mate: mate, t2Builder: t2Builder)
		            }
		            return T0(mate: mate, t9Builder: t9Builder)
		        }
		        func __safeDI_mate(t2Builder: Instantiator<T2>?, t2: T2?) -> T2 {
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder(t2: t2)
		            }
		            let t5Builder = Instantiator<T5> {
		                __safeDI_t5Builder(t2: t2, t2Builder: t2Builder)
		            }
		            return T2(t4Builder: t4Builder, t5Builder: t5Builder, t2Builder: t2Builder)
		        }
		        func __safeDI_t4Builder(t2: T2?) -> T4 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder(t2: t2)
		            }
		            return T4(t2Builder: t2Builder)
		        }
		        func __safeDI_t2Builder(t2: T2?) -> T2 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder(t2: t2)
		            }
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder(t2: t2)
		            }
		            let t5Builder = Instantiator<T5> {
		                __safeDI_t5Builder(t2: t2, t2Builder: t2Builder)
		            }
		            return T2(t4Builder: t4Builder, t5Builder: t5Builder, t2Builder: t2Builder)
		        }
		        func __safeDI_t9Builder(mate: T2, t2Builder: Instantiator<T2>?) -> T9 {
		            let t2: T2 = mate // Declared as T9.t2
		            let t5Builder = Instantiator<T5> {
		                __safeDI_t5Builder(t2: t2, t2Builder: t2Builder)
		            }
		            return T9(t2: t2, t5Builder: t5Builder)
		        }
		        let t5Builder = Instantiator<T5> {
		            __safeDI_t5Builder(t2: nil, t2Builder: nil)
		        }
		        self.init(t5Builder: t5Builder)
		    }
		}
		"""])
	}

	@Test
	mutating func generate_passesNil_whenCycleMemberReceivesOnlyIfAvailableLabelAnotherCycleMemberIsDeclaredAs() async throws {
		// `T5` receives `t2` only if available. The root declares no `t2`, and the `t2` that `T0` declares is a member of
		// `T5`'s cycle, still being built where it builds `t5Builder`. So each call of `T5`'s function passes `nil`, and
		// `T5`'s construction writes `nil` too.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(t5Builder: Instantiator<T5>) {
			        self.t5Builder = t5Builder
			    }

			    @Instantiated let t5Builder: Instantiator<T5>
			}

			@Instantiable
			public final class T5: Instantiable {
			    public init(t0Builder: Instantiator<T0>, anyT4Builder: Instantiator<T4>, t2: T2?) {
			        self.t0Builder = t0Builder
			        self.anyT4Builder = anyT4Builder
			        self.t2 = t2
			    }

			    @Instantiated let t0Builder: Instantiator<T0>
			    @Instantiated let anyT4Builder: Instantiator<T4>
			    @Received(onlyIfAvailable: true) let t2: T2?
			}

			@Instantiable
			public final class T0: Instantiable {
			    public init(t2: T2) {
			        self.t2 = t2
			    }

			    @Instantiated let t2: T2
			}

			@Instantiable
			public final class T2: Instantiable {
			    public init(t4Builder: Instantiator<T4>, t5Builder: Instantiator<T5>, t2Builder: Instantiator<T2>?) {
			        self.t4Builder = t4Builder
			        self.t5Builder = t5Builder
			        self.t2Builder = t2Builder
			    }

			    @Instantiated let t4Builder: Instantiator<T4>
			    @Instantiated let t5Builder: Instantiator<T5>
			    @Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?
			}

			@Instantiable
			public final class T4: Instantiable {
			    public init(t2Builder: Instantiator<T2>) {
			        self.t2Builder = t2Builder
			    }

			    @Instantiated let t2Builder: Instantiator<T2>
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_t5Builder(t2: T2?, t2Builder: Instantiator<T2>?) -> T5 {
		            let t0Builder = Instantiator<T0> {
		                __safeDI_t0Builder(t2Builder: t2Builder)
		            }
		            let anyT4Builder = Instantiator<T4>(__safeDI_t4Builder)
		            return T5(t0Builder: t0Builder, anyT4Builder: anyT4Builder, t2: nil)
		        }
		        func __safeDI_t0Builder(t2Builder: Instantiator<T2>?) -> T0 {
		            let t2: T2 = __safeDI_t2(t2Builder: t2Builder)
		            return T0(t2: t2)
		        }
		        func __safeDI_t2(t2Builder: Instantiator<T2>?) -> T2 {
		            let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
		            let t5Builder = Instantiator<T5> {
		                __safeDI_t5Builder(t2: nil, t2Builder: t2Builder)
		            }
		            return T2(t4Builder: t4Builder, t5Builder: t5Builder, t2Builder: t2Builder)
		        }
		        func __safeDI_t4Builder() -> T4 {
		            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
		            return T4(t2Builder: t2Builder)
		        }
		        func __safeDI_t2Builder() -> T2 {
		            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
		            let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
		            let t5Builder = Instantiator<T5> {
		                __safeDI_t5Builder(t2: nil, t2Builder: t2Builder)
		            }
		            return T2(t4Builder: t4Builder, t5Builder: t5Builder, t2Builder: t2Builder)
		        }
		        let t5Builder = Instantiator<T5> {
		            __safeDI_t5Builder(t2: nil, t2Builder: nil)
		        }
		        self.init(t5Builder: t5Builder)
		    }
		}
		"""])
	}

	@Test(
		arguments: [
			("LazilyInstantiated", "Tag"),
			("SendableLazilyInstantiated", "Tag"),
			("SendableLazilyInstantiated", "LazilyInstantiated<Tag>"),
			("LazilyInstantiated", "SendableLazilyInstantiated<Tag>"),
		],
		[true, false],
	)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNil_whenCycleMemberBuiltInTwoSpellingsReceivesAWrapperOnlyIfAvailableWhoseLabelIsDeclaredInAnotherForm(forms: (received: String, declared: String), leafReceivesTag: Bool) async throws {
		// `Model`, which a cycle builds as `ModelP` and `Ht0` and `Ht1` build as `any ModelP`, receives `tag` as a wrapper no
		// declaration provides: the root declares the value, and `Y`, on the cycle, another form. Every `Model` is passed
		// `nil`, never a wrapper made of the root's `tag` or of `Y`'s.
		let received = forms.received
		let declared = forms.declared
		let leaf = leafReceivesTag ? """
		@Instantiable
		public final class Leaf: Instantiable {
		    public init(tag: \(received)<Tag>?) {
		        self.tag = tag
		    }

		    @Received(onlyIfAvailable: true) let tag: \(received)<Tag>?
		}
		""" : """
		@Instantiable
		public struct Leaf: Instantiable {
		    public init() {}
		}
		"""
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			public protocol ModelP {}
			""",
			"""
			@Instantiable
			public struct Tag: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public final class Ht0: Instantiable {
			    public init(model: any ModelP) {
			        self.model = model
			    }

			    @Instantiated let model: any ModelP
			}
			""",
			"""
			@Instantiable
			public final class Ht1: Instantiable {
			    public init(model: LazilyInstantiated<any ModelP>) {
			        self.model = model
			    }

			    @Instantiated let model: LazilyInstantiated<any ModelP>
			}
			""",
			"""
			@Instantiable
			public final class Hloop: Instantiable {
			    public init(model: ModelP) {
			        self.model = model
			    }

			    @Instantiated let model: ModelP
			}
			""",
			"""
			@Instantiable(fulfillingAdditionalTypes: [ModelP.self])
			public final class Model: Instantiable, ModelP {
			    public init(tag: \(received)<Tag>?, yBuilder: Instantiator<Y>, leaf: Leaf) {
			        self.tag = tag
			        self.yBuilder = yBuilder
			        self.leaf = leaf
			    }

			    @Received(onlyIfAvailable: true) let tag: \(received)<Tag>?
			    @Instantiated let yBuilder: Instantiator<Y>
			    @Instantiated let leaf: Leaf
			}
			""",
			leaf,
			"""
			@Instantiable
			public final class Y: Instantiable {
			    public init(tag: \(declared), model: ModelP) {
			        self.tag = tag
			        self.model = model
			    }

			    @Instantiated let tag: \(declared)
			    @Instantiated let model: ModelP
			}
			""",
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(tag: Tag, ht0: Ht0, ht1: Ht1, hloop: Hloop) {
			        self.tag = tag
			        self.ht0 = ht0
			        self.ht1 = ht1
			        self.hloop = hloop
			    }

			    @Instantiated let tag: Tag
			    @Instantiated let ht0: Ht0
			    @Instantiated let ht1: Ht1
			    @Instantiated let hloop: Hloop
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		// What `Y` builds for its own `tag`, and the function a wrapper of it calls.
		let declaredTag = switch declared {
		case "LazilyInstantiated<Tag>":
			(value: "\(declared)(__safeDI_tag)", function: "\n        func __safeDI_tag() -> Tag {\n            Tag()\n        }")
		case "SendableLazilyInstantiated<Tag>":
			(value: "\(declared)(__safeDI_tag)", function: "\n        @Sendable nonisolated func __safeDI_tag() -> Tag {\n            Tag()\n        }")
		default:
			(value: "Tag()", function: "")
		}
		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        let tag = Tag()
		        func __safeDI_model(tag: \(received)<Tag>?) -> Model {
		            let yBuilder = Instantiator<Y>(__safeDI_yBuilder)
		            let leaf = Leaf(\(leafReceivesTag ? "tag: nil" : ""))
		            return Model(tag: tag, yBuilder: yBuilder, leaf: leaf)
		        }
		        func __safeDI_yBuilder() -> Y {
		            let tag = \(declaredTag.value)
		            let model: ModelP = __safeDI_model(tag: nil)
		            return Y(tag: tag, model: model)
		        }\(declaredTag.function)
		        func __safeDI_ht0() -> Ht0 {
		            let model: any ModelP = __safeDI_model(tag: nil)
		            return Ht0(model: model)
		        }
		        let ht0: Ht0 = __safeDI_ht0()
		        func __safeDI_ht1() -> Ht1 {
		            let model = LazilyInstantiated<any ModelP> {
		                __safeDI_model(tag: nil)
		            }
		            return Ht1(model: model)
		        }
		        let ht1: Ht1 = __safeDI_ht1()
		        func __safeDI_hloop() -> Hloop {
		            let model: ModelP = __safeDI_model(tag: nil)
		            return Hloop(model: model)
		        }
		        let hloop: Hloop = __safeDI_hloop()
		        self.init(tag: tag, ht0: ht0, ht1: ht1, hloop: hloop)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsEachCallsValue_whenSeamBuildsCycleMemberThatReceivesOnlyIfAvailableWhatSeamDeclaresBetweenItsCalls() async throws {
		// A seam is the root of its own module's generation. `Root`'s own `t1Builder`, made before `t3`, passes `T1` `nil`; its
		// `t2Builder`, made after, hands `t3` on to the `T1` it builds again. `T3` receives `t1Builder`, so its `T1` reads `nil` too.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable(generateDependencyTree: true)
			public final class Root: Instantiable {
			    public init(t1Builder: Instantiator<T1>, t3: T3, t2Builder: Instantiator<T2>, anyT3Builder: ErasedInstantiator<(), AnyT3>) {
			        self.t1Builder = t1Builder
			        self.t3 = t3
			        self.t2Builder = t2Builder
			        self.anyT3Builder = anyT3Builder
			    }

			    @Instantiated let t1Builder: Instantiator<T1>
			    @Instantiated let t3: T3
			    @Instantiated let t2Builder: Instantiator<T2>
			    @Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
			}
			""",
			"""
			@Instantiable
			public final class T1: Instantiable {
			    public init(t2Builder: Instantiator<T2>, t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) {
			        self.t2Builder = t2Builder
			        self.t3 = t3
			        self.anyT3Builder = anyT3Builder
			    }

			    @Instantiated let t2Builder: Instantiator<T2>
			    @Received(onlyIfAvailable: true) let t3: T3?
			    @Received let anyT3Builder: ErasedInstantiator<(), AnyT3>
			}
			""",
			"""
			@Instantiable
			public final class T2: Instantiable {
			    public init(t4Builder: Instantiator<T4>) {
			        self.t4Builder = t4Builder
			    }

			    @Instantiated let t4Builder: Instantiator<T4>
			}
			""",
			"""
			@Instantiable
			public final class T4: Instantiable {
			    public init(t1Builder: Instantiator<T1>) {
			        self.t1Builder = t1Builder
			    }

			    @Instantiated let t1Builder: Instantiator<T1>
			}
			""",
			"""
			@Instantiable
			public final class T3: Instantiable {
			    public init(t1Builder: Instantiator<T1>) {
			        self.t1Builder = t1Builder
			    }

			    @Received let t1Builder: Instantiator<T1>
			}
			""",
			"""
			public final class AnyT3 {
			    public init(_ value: T3) {
			        self.value = value
			    }

			    public let value: T3
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    /// Code you write and code SafeDI generates can both call this initializer.
		    public convenience init() {
		        @inline(never) func __safeDI_anyT3Builder() -> T3 {
		            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
		            return T3(t1Builder: t1Builder)
		        }
		        @inline(never) func __safeDI_anyT3Builder_received() -> T3 {
		            __safeDI_anyT3Builder()
		        }
		        @inline(never) func __safeDI_t1Builder(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder(t3: t3, anyT3Builder: anyT3Builder)
		            }
		            return T1(t2Builder: t2Builder, t3: t3, anyT3Builder: anyT3Builder)
		        }
		        @inline(never) func __safeDI_t2Builder(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T2 {
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder(t3: t3, anyT3Builder: anyT3Builder)
		            }
		            return T2(t4Builder: t4Builder)
		        }
		        @inline(never) func __safeDI_t4Builder(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T4 {
		            @inline(never) func __safeDI_t1Builder_received() -> T1 {
		                __safeDI_t1Builder(t3: t3, anyT3Builder: anyT3Builder)
		            }
		            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
		            return T4(t1Builder: t1Builder)
		        }
		        @inline(never) func __safeDI_t1Builder_received() -> T1 {
		            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
		                AnyT3(__safeDI_anyT3Builder_received())
		            }
		            return __safeDI_t1Builder(t3: nil, anyT3Builder: anyT3Builder)
		        }
		        let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
		        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
		            AnyT3(__safeDI_anyT3Builder_received())
		        }
		        let t3 = T3(t1Builder: t1Builder)
		        let t2Builder = Instantiator<T2> {
		            __safeDI_t2Builder(t3: t3, anyT3Builder: anyT3Builder)
		        }
		        self.init(t1Builder: t1Builder, t3: t3, t2Builder: t2Builder, anyT3Builder: anyT3Builder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_CBF29CE484222325 {}
		}
		"""])
	}

	@Test
	mutating func generate_passesNilToSharedFunction_whenParentBuildsLabelAfterCallThatAnotherCallSeesAbove() async throws {
		// `Reader` renames `value` only if available. Built in `Opener`'s lazy wrapper, it reads the root's `value`; built by
		// `Parent`, which builds its own `value` after it (`Value`'s `Leaf` reads `reader`), it reads `nil`, since `Parent`'s
		// later `value` hides the root's. One function serves both places: it takes `value`, which `Parent`'s call passes `nil`.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(openerBuilder: Instantiator<Opener>, parent: Parent, value: Value) {
			        self.openerBuilder = openerBuilder
			        self.parent = parent
			        self.value = value
			    }
			    @Instantiated let openerBuilder: Instantiator<Opener>
			    @Instantiated let parent: Parent
			    @Instantiated let value: Value
			}
			""",
			"""
			@Instantiable
			public final class Parent: Instantiable {
			    public init(value: Value, reader: Reader) {
			        self.value = value
			        self.reader = reader
			    }
			    @Instantiated let value: Value
			    @Instantiated let reader: Reader
			}
			""",
			"""
			@Instantiable
			public final class Value: Instantiable {
			    public init(leaf: Leaf) {
			        self.leaf = leaf
			    }
			    @Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(reader: Reader?) {
			        self.reader = reader
			    }
			    @Received(onlyIfAvailable: true) let reader: Reader?
			}
			""",
			"""
			@Instantiable
			public final class Opener: Instantiable {
			    public init(reader: LazilyInstantiated<Reader>) {
			        self.reader = reader
			    }
			    @Instantiated let reader: LazilyInstantiated<Reader>
			}
			""",
			"""
			@Instantiable
			public final class Reader: Instantiable {
			    public init(readValue: Value?) {
			        self.readValue = readValue
			    }
			    @Received(fulfilledByDependencyNamed: "value", ofType: Value.self, onlyIfAvailable: true) let readValue: Value?
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_value(reader: Reader?) -> Value {
		            let leaf = Leaf(reader: reader)
		            return Value(leaf: leaf)
		        }
		        let value: Value = __safeDI_value(reader: nil)
		        func __safeDI_reader(value: Value?) -> Reader {
		            let readValue: Value? = value // Declared as Reader.readValue
		            return Reader(readValue: readValue)
		        }
		        func __safeDI_openerBuilder() -> Opener {
		            let reader = LazilyInstantiated<Reader> {
		                __safeDI_reader(value: value)
		            }
		            return Opener(reader: reader)
		        }
		        let openerBuilder = Instantiator<Opener>(__safeDI_openerBuilder)
		        func __safeDI_parent() -> Parent {
		            let reader: Reader = __safeDI_reader(value: nil)
		            let value: Value = __safeDI_value(reader: reader)
		            return Parent(value: value, reader: reader)
		        }
		        let parent: Parent = __safeDI_parent()
		        self.init(openerBuilder: openerBuilder, parent: parent, value: value)
		    }
		}
		"""])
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
