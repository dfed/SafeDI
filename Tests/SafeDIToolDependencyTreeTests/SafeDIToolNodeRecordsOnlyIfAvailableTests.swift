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

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsFormsDeclaredByLabelInWorkLinearInTheWorld_whenCycleIsBuiltByEachOfManyTypes() async throws {
		// The loop of builders `A` and `C` is built from the root's `a` and `c` and from each `B<i>`'s `inner`; `C` receives
		// `a` only if available as an `Other?` that no declaration of `a` provides, and each `B<i>` receives the root's `a`.
		// The forms each label's declarations provide are found once per world, a look at each declaration, and each call
		// binding nothing for `a` looks at the receives of `a` the table holds beneath it: doubling the `B`s doubles the
		// part of the work they add, and no product of them appears.
		var totals = [Int]()
		for count in [4, 8, 16] {
			let workLog = GenerationWorkLog(of: [.findingFormsDeclaredByLabel])
			_ = try await GenerationWork.$observer.withValue(workLog.observer) {
				try await executeSafeDIToolTest(
					swiftFileContent: Self.cycleBuiltByEachOf(count: count),
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					// The code is what `generate_passesNilInCycleBuiltSeveralWays…` compares; this test counts the work.
					skipCompileVerification: true,
				)
			}
			totals.append(workLog.recorded.filter { $0.step == .findingFormsDeclaredByLabel }.map(\.elementCount).reduce(0, +))
		}
		// 24 plus 6 for each `B`: each step of four `B`s adds the same work.
		#expect(totals == [48, 72, 120])
	}

	/// `Root`, which declares `a: A`, `c: C` and `b<i>: B<i>` for each of `count` types `B<i>`; `A` and `C`, a loop of
	/// builders, where `C` receives `a` only if available as an `Other?`; each `B<i>` builds `inner: A` and receives `a`
	/// only if available as an `A?`.
	private static func cycleBuiltByEachOf(count: Int) -> [String] {
		let bDeclarations = (0..<count).map { "@Instantiated let b\($0): B\($0)" }
		var files = [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(a: A, c: C, \((0..<count).map { "b\($0): B\($0)" }.joined(separator: ", "))) {
			        self.a = a
			        self.c = c
			\((0..<count).map { "        self.b\($0) = b\($0)" }.joined(separator: "\n"))
			    }
			    @Instantiated let a: A
			    @Instantiated let c: C
			\(bDeclarations.map { "    " + $0 }.joined(separator: "\n"))
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable {
			    public init(cBuilder: Instantiator<C>) {
			        self.cBuilder = cBuilder
			    }
			    @Instantiated let cBuilder: Instantiator<C>
			}
			""",
			"""
			@Instantiable
			public final class C: Instantiable {
			    public init(aBuilder: Instantiator<A>, a: Other?) {
			        self.aBuilder = aBuilder
			        self.a = a
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Received(onlyIfAvailable: true) let a: Other?
			}
			""",
			"""
			public final class Other {}
			""",
		]
		for index in 0..<count {
			files.append("""
			@Instantiable
			public final class B\(index): Instantiable {
			    public init(inner: A, a: A?) {
			        self.inner = inner
			        self.a = a
			    }
			    @Instantiated let inner: A
			    @Received(onlyIfAvailable: true) let a: A?
			}
			""")
		}
		return files
	}

	@Test
	mutating func generate_passesTheHandedValueToEveryC_whenSeamIsHandedTheLabelThatASiblingDeclaresAsAnotherType() async throws {
		// The seam `Panel` builds the loop of `A` and `C` from `B`'s `inner` and from its own `c`. `C` receives `a` only if
		// available as an `Other?`, which the seam is handed from outside; its sibling `X` declares `a` as a `Marker`, which no
		// receive reads. The handed `a` is a declaration of the seam's world too, so every `C` reads it, as 2.4.5's does.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(a: Other, panel: Panel) {
			        self.a = a
			        self.panel = panel
			    }
			    @Instantiated let a: Other
			    @Instantiated let panel: Panel
			}
			""",
			"""
			@Instantiable(generateDependencyTree: true)
			public final class Panel: Instantiable {
			    public init(x: X, b: B, c: C) {
			        self.x = x
			        self.b = b
			        self.c = c
			    }
			    @Instantiated let x: X
			    @Instantiated let b: B
			    @Instantiated let c: C
			}
			""",
			"""
			@Instantiable
			public final class X: Instantiable {
			    public init(a: Marker) {
			        self.a = a
			    }
			    @Instantiated let a: Marker
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable {
			    public init(cBuilder: Instantiator<C>) {
			        self.cBuilder = cBuilder
			    }
			    @Instantiated let cBuilder: Instantiator<C>
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(inner: A) {
			        self.inner = inner
			    }
			    @Instantiated let inner: A
			}
			""",
			"""
			@Instantiable
			public final class C: Instantiable {
			    public init(aBuilder: Instantiator<A>, a: Other?) {
			        self.aBuilder = aBuilder
			        self.a = a
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Received(onlyIfAvailable: true) let a: Other?
			}
			""",
			"""
			@Instantiable
			public final class Other: Instantiable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public final class Marker: Instantiable {
			    public init() {}
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let a = Other()
			        func __safeDI_panel() -> Panel {
			            _ = Panel.__safeDI_Panel_69082C37D09491DA.self
			            return Panel(__safeDI_a: a)
			        }
			        let panel: Panel = __safeDI_panel()
			        self.init(a: a, panel: panel)
			    }
			}
			""",
			"Panel+SafeDI.swift": generatedFileHeader + """
			extension Panel {
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_a __safeDI_a_: @autoclosure @escaping () -> Other?) {
			        let a = LazilyInstantiated<Other?>(__safeDI_a_)
			        @inline(never) func __safeDI_x() -> X {
			            let a = Marker()
			            return X(a: a)
			        }
			        let x: X = __safeDI_x()
			        @inline(never) func __safeDI_inner() -> A {
			            let cBuilder = Instantiator<C>(__safeDI_cBuilder)
			            return A(cBuilder: cBuilder)
			        }
			        @inline(never) func __safeDI_cBuilder() -> C {
			            let aBuilder = Instantiator<A>(__safeDI_inner)
			            return C(aBuilder: aBuilder, a: a.instance)
			        }
			        @inline(never) func __safeDI_b() -> B {
			            let inner: A = __safeDI_inner()
			            return B(inner: inner)
			        }
			        let b: B = __safeDI_b()
			        let c: C = __safeDI_cBuilder()
			        self.init(x: x, b: b, c: c)
			    }
			}

			extension Panel {
			    public enum __safeDI_Panel_69082C37D09491DA {}
			}
			""",
		])
	}

	@Test
	mutating func generate_passesNilInCycleBuiltSeveralWays_whenOnlyIfAvailableReceiveReadsLabelDeclaredAboveOnlyInAnotherType() async throws {
		// `A` and `C` form a loop of builders, built from `Root`'s `a`, `Root`'s `c` and `B`'s `inner`. `C` receives `a` only if
		// available as an `Other?`, which no declaration of `a` provides: the root's `a` is an `A`, which `B` receives only if
		// available. So every call of `C` passes `nil`, and no function takes `a`.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(a: A, b: B, c: C) {
			        self.a = a
			        self.b = b
			        self.c = c
			    }
			    @Instantiated let a: A
			    @Instantiated let b: B
			    @Instantiated let c: C
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable {
			    public init(cBuilder: Instantiator<C>) {
			        self.cBuilder = cBuilder
			    }
			    @Instantiated let cBuilder: Instantiator<C>
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(inner: A, a: A?) {
			        self.inner = inner
			        self.a = a
			    }
			    @Instantiated let inner: A
			    @Received(onlyIfAvailable: true) let a: A?
			}
			""",
			"""
			@Instantiable
			public final class C: Instantiable {
			    public init(aBuilder: Instantiator<A>, a: Other?) {
			        self.aBuilder = aBuilder
			        self.a = a
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Received(onlyIfAvailable: true) let a: Other?
			}

			public final class Other {}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_a() -> A {
		            let cBuilder = Instantiator<C>(__safeDI_cBuilder)
		            return A(cBuilder: cBuilder)
		        }
		        func __safeDI_cBuilder() -> C {
		            let aBuilder = Instantiator<A>(__safeDI_a)
		            return C(aBuilder: aBuilder, a: nil)
		        }
		        let a: A = __safeDI_a()
		        func __safeDI_inner() -> A {
		            let cBuilder = Instantiator<C>(__safeDI_cBuilder)
		            return A(cBuilder: cBuilder)
		        }
		        func __safeDI_b() -> B {
		            let inner: A = __safeDI_inner()
		            return B(inner: inner, a: a)
		        }
		        let b: B = __safeDI_b()
		        func __safeDI_c() -> C {
		            let aBuilder = Instantiator<A>(__safeDI_a)
		            return C(aBuilder: aBuilder, a: nil)
		        }
		        let c: C = __safeDI_c()
		        self.init(a: a, b: b, c: c)
		    }
		}
		"""])
	}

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
