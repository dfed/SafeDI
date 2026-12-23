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
import Testing
@testable import SafeDICore
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// A production root one of whose types is built where a label it receives only if available has a declaration and where
/// it has none, on a cycle or off it, laid out from node records (`OnlyIfAvailableAnswers`,
/// `DeclarationsAnsweringReads`): the type's function takes the label as one optional parameter, and the call that finds
/// no declaration passes `nil`, as the tree writes it.
struct SafeDIToolNodeRecordsOptionalParameterTests: ~Copyable {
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
	mutating func generate_passesNilToFunctionOfTypeBuiltTwice_whenOneCallerBuildsSessionAfterItAndAnotherBefore() async throws {
		// `Session` and `ViewModel` receive each other only if available, so `A` builds `session` first and `B` builds
		// `viewModel` first: one `__safeDI_viewModel`, which `B` passes `nil`, and whose `avatar` reads its parameter.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [Self.fixtureOfSessionBuiltBeforeAndAfter], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_viewModel(session: Session?) -> ViewModel {
		            let avatar = Avatar(session: session)
		            return ViewModel(session: session, avatar: avatar)
		        }
		        func __safeDI_a() -> A {
		            let session = Session(viewModel: nil)
		            let viewModel: ViewModel = __safeDI_viewModel(session: session)
		            return A(viewModel: viewModel, session: session)
		        }
		        let a: A = __safeDI_a()
		        func __safeDI_b() -> B {
		            let viewModel: ViewModel = __safeDI_viewModel(session: nil)
		            let session = Session(viewModel: viewModel)
		            return B(session: session, viewModel: viewModel)
		        }
		        let b: B = __safeDI_b()
		        self.init(a: a, b: b)
		    }
		}
		""", "Unexpected output \(output.dependencyTreeFiles["Root+SafeDI.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsRenameToNilWhereRootBuildsItsLabelLater_whenTypeBuiltBeneathLabelToo() async throws {
		// `Home` renames `detailBuilder` only if available. The root builds `home` before `detailBuilder`, so that call binds
		// the rename `nil`, while `homeBuilder`, which `Detail` receives, builds `Home` where `detailBuilder` is declared,
		// so that call binds it: the two calls answer the label apart, and the root's own call hands it no value.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [Self.fixtureOfRenamedLabelRootBuildsLater], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_home(detailBuilder: Instantiator<Detail>?) -> Home {
		            let detailBuilderAlias: Instantiator<Detail>? = detailBuilder // Declared as Home.detailBuilderAlias
		            return Home(detailBuilderAlias: detailBuilderAlias)
		        }
		        let home: Home = __safeDI_home(detailBuilder: nil)
		        func __safeDI_detailBuilder(homeBuilder: Instantiator<Home>) -> Detail {
		            Detail(home: home, homeBuilder: homeBuilder)
		        }
		        func __safeDI_make_detailBuilder() -> Instantiator<Detail> {
		            Instantiator<Detail> {
		                __safeDI_detailBuilder(homeBuilder: __safeDI_make_homeBuilder())
		            }
		        }
		        func __safeDI_make_homeBuilder() -> Instantiator<Home> {
		            Instantiator<Home> {
		                __safeDI_home(detailBuilder: __safeDI_make_detailBuilder())
		            }
		        }
		        let detailBuilder = __safeDI_make_detailBuilder()
		        let homeBuilder = __safeDI_make_homeBuilder()
		        self.init(home: home, detailBuilder: detailBuilder, homeBuilder: homeBuilder)
		    }
		}
		""", "Unexpected output \(output.dependencyTreeFiles["Root+SafeDI.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsRenameToNilWhereNearestDeclarationIsInstantiatorOfLabel_whenTypeBuiltBeneathValueOfLabelToo() async throws {
		// `Leaf` renames `token` only if available as a `Token`. `Middle` declares `token: Token` above the `Leaf` its
		// `Screen` builds, which binds the rename, while `Host` declares `token: Instantiator<Token>` above the `Leaf` its
		// `Maker` builds, which provides no form the rename reads, so that place binds it `nil`, as a place that sees no
		// declaration of the label does.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [Self.fixtureOfRenamedLabelDeclaredAsInstantiatorAndAsValue], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_token() -> Token {
		            Token()
		        }
		        func __safeDI_source(token: Instantiator<Token>) -> Source {
		            let maker: Maker = __safeDI_maker()
		            return Source(token: token, maker: maker)
		        }
		        func __safeDI_maker() -> Maker {
		            let leafBuilder = Instantiator<Leaf> {
		                __safeDI_leafBuilder(token: nil)
		            }
		            return Maker(leafBuilder: leafBuilder)
		        }
		        func __safeDI_leafBuilder(token: Token?) -> Leaf {
		            let tokenAlias: Token? = token // Declared as Leaf.tokenAlias
		            return Leaf(tokenAlias: tokenAlias)
		        }
		        func __safeDI_middle(source: Source) -> Middle {
		            let token = Token()
		            let screen: Screen = __safeDI_screen(source: source, token: token)
		            return Middle(token: token, screen: screen)
		        }
		        func __safeDI_screen(source: Source, token: Token?) -> Screen {
		            let leaf: Leaf = __safeDI_leafBuilder(token: token)
		            return Screen(leaf: leaf, source: source)
		        }
		        func __safeDI_host() -> Host {
		            let token = Instantiator<Token>(__safeDI_token)
		            let source: Source = __safeDI_source(token: token)
		            let middle: Middle = __safeDI_middle(source: source)
		            return Host(token: token, source: source, middle: middle)
		        }
		        let host: Host = __safeDI_host()
		        self.init(host: host)
		    }
		}
		""", "Unexpected output \(output.dependencyTreeFiles["Root+SafeDI.swift"] ?? "")")
	}

	@Test(arguments: ShapeLaidOut.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeWritesIt_whenOnlyOneCallerAnswersReadOnlyIfAvailable(shape: ShapeLaidOut) async throws {
		let (output, _) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [shape.fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": shape.expectedRootFile])
	}

	@Test(arguments: ShapeLaidOut.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysRootOutFromRecordsAsTheTreeWritesIt_whenSeamInModuleAndOnlyOneCallerAnswersReadOnlyIfAvailable(shape: ShapeLaidOut) async throws {
		// A root of a module that holds a seam is laid out from its records where nothing in its world forces its tree
		// (`seamWorldRootLayout`): this root calls no seam, so its records lay it out as the root of a module without one.
		let seam = """
		@Instantiable(generateDependencyTree: true)
		public struct Harbor: Instantiable {
		    public init(dock: Dock) {
		        self.dock = dock
		    }

		    @Instantiated let dock: Dock
		}

		@Instantiable
		public struct Dock: Instantiable {
		    public init() {}
		}
		"""
		let output = try await executeSafeDIToolTest(swiftFileContent: [shape.fixture, seam], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.dependencyTreeFiles == [
			"Harbor+SafeDI.swift": generatedFileHeader + """
			extension Harbor {
			    /// Code you write and code SafeDI generates can both call this initializer.
			    public init() {
			        let dock = Dock()
			        self.init(dock: dock)
			    }
			}

			extension Harbor {
			    public enum __safeDI_Harbor_CBF29CE484222325 {}
			}
			""",
			"Root+SafeDI.swift": shape.expectedRootFile,
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenRootHoldingLoopOfBuildersDiffersOnlyByOptionalParametersArguments() async throws {
		// `Leaf` is built by `A`, which builds a `mark` first, and by `B` and `Flow`, which build none, so one function with
		// an optional parameter serves its `widget`. `A`, `B` and `C` are a loop of builders, which the engine lays out:
		// `A`'s call passes its `mark`, and the others pass `nil`.
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    public init(flow: Flow) {
					        self.flow = flow
					    }

					    @Instantiated let flow: Flow
					}

					@Instantiable
					public struct Flow: Instantiable {
					    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, leaf: Leaf) {
					        self.aBuilder = aBuilder
					        self.bBuilder = bBuilder
					        self.cBuilder = cBuilder
					        self.leaf = leaf
					    }

					    @Instantiated let aBuilder: Instantiator<A>
					    @Instantiated let bBuilder: Instantiator<B>
					    @Instantiated let cBuilder: Instantiator<C>
					    @Instantiated let leaf: Leaf
					}

					@Instantiable
					public struct A: Instantiable {
					    public init(mark: Mark, leaf: Leaf) {
					        self.mark = mark
					        self.leaf = leaf
					    }

					    @Instantiated let mark: Mark
					    @Instantiated let leaf: Leaf
					}

					@Instantiable
					public struct B: Instantiable {
					    public init(aBuilder: Instantiator<A>, leaf: Leaf) {
					        self.aBuilder = aBuilder
					        self.leaf = leaf
					    }

					    @Received let aBuilder: Instantiator<A>
					    @Instantiated let leaf: Leaf
					}

					@Instantiable
					public struct C: Instantiable {
					    public init(bBuilder: Instantiator<B>, id: Int) {
					        self.bBuilder = bBuilder
					        self.id = id
					    }

					    @Received let bBuilder: Instantiator<B>
					    @Forwarded let id: Int
					}

					@Instantiable
					public struct Leaf: Instantiable {
					    public init(cBuilder: Instantiator<C>, widget: Widget) {
					        self.cBuilder = cBuilder
					        self.widget = widget
					    }

					    @Received let cBuilder: Instantiator<C>
					    @Instantiated let widget: Widget
					}

					@Instantiable
					public struct Widget: Instantiable {
					    public init(mark: Mark?) {
					        self.mark = mark
					    }

					    @Received(onlyIfAvailable: true) let mark: Mark?
					}

					@Instantiable
					public final class Mark: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesMade,
			)
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream {
			reports.append(report)
		}
		#expect(reports.map(\.root) == ["Root"])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public init() {
		        func __safeDI_aBuilder(cBuilder: Instantiator<C>) -> A {
		            let mark = Mark()
		            let leaf: Leaf = __safeDI_leaf(cBuilder: cBuilder, mark: mark)
		            return A(mark: mark, leaf: leaf)
		        }
		        func __safeDI_leaf(cBuilder: Instantiator<C>, mark: Mark?) -> Leaf {
		            let widget = Widget(mark: mark)
		            return Leaf(cBuilder: cBuilder, widget: widget)
		        }
		        func __safeDI_bBuilder(aBuilder: Instantiator<A>, cBuilder: Instantiator<C>) -> B {
		            let leaf: Leaf = __safeDI_leaf(cBuilder: cBuilder, mark: nil)
		            return B(aBuilder: aBuilder, leaf: leaf)
		        }
		        func __safeDI_cBuilder(id: Int, bBuilder: Instantiator<B>) -> C {
		            C(bBuilder: bBuilder, id: id)
		        }
		        func __safeDI_flow() -> Flow {
		            func __safeDI_make_aBuilder() -> Instantiator<A> {
		                Instantiator<A> {
		                    __safeDI_aBuilder(cBuilder: __safeDI_make_cBuilder())
		                }
		            }
		            func __safeDI_make_bBuilder() -> Instantiator<B> {
		                Instantiator<B> {
		                    __safeDI_bBuilder(aBuilder: __safeDI_make_aBuilder(), cBuilder: __safeDI_make_cBuilder())
		                }
		            }
		            func __safeDI_make_cBuilder() -> Instantiator<C> {
		                Instantiator<C> {
		                    __safeDI_cBuilder(id: $0, bBuilder: __safeDI_make_bBuilder())
		                }
		            }
		            let aBuilder = __safeDI_make_aBuilder()
		            let bBuilder = __safeDI_make_bBuilder()
		            let cBuilder = __safeDI_make_cBuilder()
		            let leaf: Leaf = __safeDI_leaf(cBuilder: cBuilder, mark: nil)
		            return Flow(aBuilder: aBuilder, bBuilder: bBuilder, cBuilder: cBuilder, leaf: leaf)
		        }
		        let flow: Flow = __safeDI_flow()
		        self.init(flow: flow)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenRootBesideLoopOfBuildersDiffersOnlyByOptionalParameter() async throws {
		// Beside the root's loop of builders, which the engine lays out, one function serves both callers: the call that finds
		// no declaration passes `nil`.
		let fixture = ShapeLaidOut.callerDeclaresNothing.fixture.replacingOccurrences(
			of: """
			    @Instantiated let b: B
			    public init(a: A, b: B) { self.a = a; self.b = b }
			""",
			with: """
			    @Instantiated let b: B
			    @Instantiated let xBuilder: Instantiator<X>
			    @Instantiated let yBuilder: Instantiator<Y>
			    public init(a: A, b: B, xBuilder: Instantiator<X>, yBuilder: Instantiator<Y>) { self.a = a; self.b = b; self.xBuilder = xBuilder; self.yBuilder = yBuilder }
			""",
		) + "\n" + """
		@Instantiable public final class X: Instantiable {
		    @Received let yBuilder: Instantiator<Y>
		    public init(yBuilder: Instantiator<Y>) { self.yBuilder = yBuilder }
		}
		@Instantiable public final class Y: Instantiable {
		    @Received let xBuilder: Instantiator<X>
		    public init(xBuilder: Instantiator<X>) { self.xBuilder = xBuilder }
		}
		"""
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream where report.root == "Root" {
			reports.append(report)
		}
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_viewModel(session: Session?) -> ViewModel {
		            let avatar = Avatar(session: session)
		            return ViewModel(session: session, avatar: avatar)
		        }
		        func __safeDI_a() -> A {
		            let viewModel: ViewModel = __safeDI_viewModel(session: nil)
		            return A(viewModel: viewModel)
		        }
		        let a: A = __safeDI_a()
		        func __safeDI_b() -> B {
		            let session = Session()
		            let viewModel: ViewModel = __safeDI_viewModel(session: session)
		            return B(session: session, viewModel: viewModel)
		        }
		        let b: B = __safeDI_b()
		        func __safeDI_yBuilder(xBuilder: Instantiator<X>) -> Y {
		            Y(xBuilder: xBuilder)
		        }
		        func __safeDI_xBuilder(yBuilder: Instantiator<Y>) -> X {
		            X(yBuilder: yBuilder)
		        }
		        func __safeDI_make_xBuilder() -> Instantiator<X> {
		            Instantiator<X> {
		                __safeDI_xBuilder(yBuilder: __safeDI_make_yBuilder())
		            }
		        }
		        func __safeDI_make_yBuilder() -> Instantiator<Y> {
		            Instantiator<Y> {
		                __safeDI_yBuilder(xBuilder: __safeDI_make_xBuilder())
		            }
		        }
		        let xBuilder = __safeDI_make_xBuilder()
		        let yBuilder = __safeDI_make_yBuilder()
		        self.init(a: a, b: b, xBuilder: xBuilder, yBuilder: yBuilder)
		    }
		}
		"""])
	}

	@Test(arguments: 0..<6)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeWritesIt_whateverOrderCallersThatAnswerAndDoNotAreMetIn(rotation: Int) async throws {
		let fixture = Self.fixtureOfSixCallers(rotatedBy: rotation)
		let (output, _) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": Self.expectedRootFilesOfSixCallers[rotation]])
	}

	/// What the records read where the tree reads `nil` of `mark`, with whether the comparison names the difference an
	/// optional parameter's.
	enum RecordsArguments: CaseIterable {
		case theSame
		case declarationOfTheLabel
		case declarationOfAnotherLabel
		case lazyInstanceOfTheLabel
		case lazyInstanceThroughOptionalOfTheLabel
		case lazyInstanceOfAnotherLabel
		case anotherArgumentLabel
		case oneArgumentMore
		case noArgument

		var isOfAnOptionalParameter: Bool {
			switch self {
			case .theSame, .declarationOfTheLabel, .lazyInstanceOfTheLabel, .lazyInstanceThroughOptionalOfTheLabel:
				true
			case .declarationOfAnotherLabel, .lazyInstanceOfAnotherLabel, .anotherArgumentLabel, .oneArgumentMore, .noArgument:
				false
			}
		}
	}

	@Test(arguments: RecordsArguments.allCases)
	func differOnlyWhereTreeReadsNilOfLabel_namesOnlyTheDeclarationOfTheLabelReadWhereTheTreeReadsNil(recordsArguments: RecordsArguments) {
		let property = Property(label: "mark", typeDescription: .optional(.simple(name: "Mark")))
		let unchanged = PlaceRead(argumentLabel: "name", label: "name", property: Property(label: "name", typeDescription: .simple(name: "Name")), source: .binding(label: "name"))
		let tree = [unchanged, PlaceRead(argumentLabel: "mark", label: "mark", property: property, source: .nil)]
		let nodeRecords: [PlaceRead] = switch recordsArguments {
		case .theSame:
			tree
		case .declarationOfTheLabel:
			[unchanged, PlaceRead(argumentLabel: "mark", label: "mark", property: property, source: .binding(label: "mark"))]
		case .declarationOfAnotherLabel:
			[unchanged, PlaceRead(argumentLabel: "mark", label: "mark", property: property, source: .binding(label: "name"))]
		case .lazyInstanceOfTheLabel:
			[unchanged, PlaceRead(argumentLabel: "mark", label: "mark", property: property, source: .lazyInstance(label: "mark", throughOptional: false))]
		case .lazyInstanceThroughOptionalOfTheLabel:
			[unchanged, PlaceRead(argumentLabel: "mark", label: "mark", property: property, source: .lazyInstance(label: "mark", throughOptional: true))]
		case .lazyInstanceOfAnotherLabel:
			[unchanged, PlaceRead(argumentLabel: "mark", label: "mark", property: property, source: .lazyInstance(label: "name", throughOptional: false))]
		case .anotherArgumentLabel:
			[unchanged, PlaceRead(argumentLabel: "other", label: "mark", property: property, source: .binding(label: "mark"))]
		case .oneArgumentMore:
			tree + [PlaceRead(argumentLabel: "mark", label: "mark", property: property, source: .binding(label: "mark"))]
		case .noArgument:
			[]
		}
		#expect(NodeRecordsObservation.differOnlyWhereTreeReadsNilOfLabel(tree, nodeRecords) == recordsArguments.isOfAnOptionalParameter)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeWritesIt_whenCycleMemberCalledWhereLabelIsAndIsNotDeclaredNeverReadsIt() async throws {
		// `Leaf` builds itself again through `leafBuilder`, which `A` builds where nothing declares `session` and `B` where it
		// does. No read of `Leaf`’s tree reads `session`, so one function serves both calls, as in the tree.
		let fixture = """
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		    @Instantiated let a: A
		    @Instantiated let b: B
		    @Instantiated let reader: Reader
		    public init(a: A, b: B, reader: Reader) { self.a = a; self.b = b; self.reader = reader }
		}
		@Instantiable public final class A: Instantiable {
		    @Instantiated let leafBuilder: Instantiator<Leaf>
		    public init(leafBuilder: Instantiator<Leaf>) { self.leafBuilder = leafBuilder }
		}
		@Instantiable public final class B: Instantiable {
		    @Instantiated let session: Session
		    @Instantiated let leafBuilder: Instantiator<Leaf>
		    public init(session: Session, leafBuilder: Instantiator<Leaf>) { self.session = session; self.leafBuilder = leafBuilder }
		}
		@Instantiable public final class Leaf: Instantiable {
		    @Instantiated let leafBuilder: Instantiator<Leaf>
		    public init(leafBuilder: Instantiator<Leaf>) { self.leafBuilder = leafBuilder }
		}
		@Instantiable public final class Session: Instantiable {
		    public init() {}
		}
		@Instantiable public final class Reader: Instantiable {
		    @Received(onlyIfAvailable: true) let session: Session?
		    public init(session: Session?) { self.session = session }
		}
		"""
		let (output, _) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_leafBuilder() -> Leaf {
		            let leafBuilder = Instantiator<Leaf>(__safeDI_leafBuilder)
		            return Leaf(leafBuilder: leafBuilder)
		        }
		        func __safeDI_a() -> A {
		            let leafBuilder = Instantiator<Leaf>(__safeDI_leafBuilder)
		            return A(leafBuilder: leafBuilder)
		        }
		        let a: A = __safeDI_a()
		        func __safeDI_b() -> B {
		            let session = Session()
		            let leafBuilder = Instantiator<Leaf>(__safeDI_leafBuilder)
		            return B(session: session, leafBuilder: leafBuilder)
		        }
		        let b: B = __safeDI_b()
		        let reader = Reader(session: nil)
		        self.init(a: a, b: b, reader: reader)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeWritesIt_whenDeclarationAboveIsHiddenAtOneCallOfFunction() async throws {
		// `Avatar` is built inside the root's `session`, which nothing answers; inside `A`'s `session`, whose being built hides
		// the root's; and inside `B`, which reads the root's. Its function takes the read, which each call passes as that
		// call answers it (the facts' call answers): `nil` inside both builds of `Session`, the root's `session` inside `B`.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [Self.fixtureOfDeclarationAboveHiddenAtOneCall], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true], "\(reports.map(\.everyRefusal))")
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        func __safeDI_session() -> Session {
		            let avatar = Avatar(session: nil)
		            return Session(avatar: avatar)
		        }
		        let session: Session = __safeDI_session()
		        func __safeDI_a() -> A {
		            let session: Session = __safeDI_session()
		            return A(session: session)
		        }
		        let a: A = __safeDI_a()
		        func __safeDI_b() -> B {
		            let avatar = Avatar(session: session)
		            return B(avatar: avatar)
		        }
		        let b: B = __safeDI_b()
		        self.init(session: session, a: a, b: b)
		    }
		}
		""", "Unexpected output \(output.dependencyTreeFiles["Root+SafeDI.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutOneFunctionThatACallPassesNil_whenOneCallerDeclaresLabelWithTypeNoReadReads() async throws {
		// `Avatar` receives `session: Session?` only if available. `A` builds a `Session` before `viewModel`, and `B` builds
		// a `Ledger` under the label `session` before it, which no read of the label reads: `B`'s call answers the read as a
		// call that sees no declaration does, so one `__safeDI_viewModel` takes the read and `B` passes it `nil`.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [Self.fixtureOfLabelDeclaredWithTypeNoReadReads], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.refusal) == [nil], "\(reports.map(\.everyRefusal))")
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_viewModel(session: Session?) -> ViewModel {
		            let avatar = Avatar(session: session)
		            return ViewModel(avatar: avatar)
		        }
		        func __safeDI_a() -> A {
		            let session = Session()
		            let viewModel: ViewModel = __safeDI_viewModel(session: session)
		            return A(session: session, viewModel: viewModel)
		        }
		        let a: A = __safeDI_a()
		        func __safeDI_b() -> B {
		            let session = Ledger()
		            let viewModel: ViewModel = __safeDI_viewModel(session: nil)
		            return B(session: session, viewModel: viewModel)
		        }
		        let b: B = __safeDI_b()
		        self.init(a: a, b: b)
		    }
		}
		""", "Unexpected output \(output.dependencyTreeFiles["Root+SafeDI.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutOneFunctionThatACallPassesNil_whenCallerDeclaringLabelWithTypeNoReadReadsIsBuiltFirst() async throws {
		// The shape above with `B`, whose `Ledger` no read of `session` reads, built before `A`: the call that sees a declaration
		// the read reads is merged second, and the function still takes the read.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [Self.fixtureOfLabelDeclaredWithTypeNoReadReadsBuiltFirst], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.refusal) == [nil], "\(reports.map(\.everyRefusal))")
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_viewModel(session: Session?) -> ViewModel {
		            let avatar = Avatar(session: session)
		            return ViewModel(avatar: avatar)
		        }
		        func __safeDI_b() -> B {
		            let session = Ledger()
		            let viewModel: ViewModel = __safeDI_viewModel(session: nil)
		            return B(session: session, viewModel: viewModel)
		        }
		        let b: B = __safeDI_b()
		        func __safeDI_a() -> A {
		            let session = Session()
		            let viewModel: ViewModel = __safeDI_viewModel(session: session)
		            return A(session: session, viewModel: viewModel)
		        }
		        let a: A = __safeDI_a()
		        self.init(b: b, a: a)
		    }
		}
		""", "Unexpected output \(output.dependencyTreeFiles["Root+SafeDI.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutOneFunctionThatACallPassesNil_whenOneCallerBuildsTheReadInstantiatorLater() async throws {
		// `Feed` receives `detailBuilder: Instantiator<Detail>?` only if available. The root builds `feed` before
		// `detailBuilder`, so its call passes `nil`, and the `feed` `profileBuilder` builds after it sees it available: one
		// function takes the read.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [Self.fixtureOfInstantiatorBuiltLaterAtOneCaller], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.refusal) == [nil], "\(reports.map(\.everyRefusal))")
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        let service = Service()
		        func __safeDI_feed(detailBuilder: Instantiator<Detail>?) -> Feed {
		            let feedBuilder = Instantiator<Feed> {
		                __safeDI_feed(detailBuilder: detailBuilder)
		            }
		            return Feed(feedBuilder: feedBuilder, detailBuilder: detailBuilder, service: service)
		        }
		        let feed: Feed = __safeDI_feed(detailBuilder: nil)
		        func __safeDI_detailBuilder() -> Detail {
		            Detail(feed: feed, service: service)
		        }
		        let detailBuilder = Instantiator<Detail>(__safeDI_detailBuilder)
		        func __safeDI_profileBuilder() -> Profile {
		            let feed: Feed = __safeDI_feed(detailBuilder: detailBuilder)
		            let detail = Detail(feed: feed, service: service)
		            return Profile(feed: feed, detail: detail)
		        }
		        let profileBuilder = Instantiator<Profile>(__safeDI_profileBuilder)
		        self.init(profileBuilder: profileBuilder, feed: feed, detailBuilder: detailBuilder, service: service)
		    }
		}
		""", "Unexpected output \(output.dependencyTreeFiles["Root+SafeDI.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutOneFunction_whenItsCallersSeeLabelApartAndNothingBeneathItReadsTheLabel() async throws {
		// `Banner` receives `profileBuilder: Instantiator<Profile>?` only if available, so the label is followed. `Detail` is
		// built inside `profileBuilder`, which is being built there, and at the root, where it is available; `Detail` declares
		// its own `profileBuilder`, so nothing beneath it reads the root's, and one function serves both calls.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [Self.fixtureOfLabelSeenApartAndReadOutsideTheCallee], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.refusal) == [nil], "\(reports.map(\.everyRefusal))")
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        let banner = Banner(profileBuilder: nil)
		        func __safeDI_profileBuilder() -> Profile {
		            let headerBuilder = Instantiator<Header> {
		                __safeDI_headerBuilder(profile: $0)
		            }
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(header: $0)
		            }
		            return Profile(headerBuilder: headerBuilder, detailBuilder: detailBuilder, banner: banner)
		        }
		        func __safeDI_detailBuilder(header: Header) -> Detail {
		            let profileBuilder = Instantiator<Profile>(__safeDI_profileBuilder)
		            return Detail(header: header, profileBuilder: profileBuilder)
		        }
		        func __safeDI_headerBuilder(profile: Profile) -> Header {
		            Header(profile: profile, banner: banner)
		        }
		        let profileBuilder = Instantiator<Profile>(__safeDI_profileBuilder)
		        let detailBuilder = Instantiator<Detail> {
		            __safeDI_detailBuilder(header: $0)
		        }
		        self.init(profileBuilder: profileBuilder, banner: banner, detailBuilder: detailBuilder)
		    }
		}
		""", "Unexpected output \(output.dependencyTreeFiles["Root+SafeDI.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeWritesIt_whenFunctionPassesOnReadItsCallsAnswerApart() async throws {
		// `Avatar` reads `session` beneath `Hop` and `Mid`, which read none of it themselves. `Hop` is built inside the root's
		// `session`, whose being built hides the root's, and inside `B`, which reads the root's: `Hop`'s function takes the
		// read and passes its own parameter on to `Mid`'s, and each call of `Hop` passes it as that call answers it.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [Self.fixtureOfFunctionPassingOnReadAnsweredApart], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true], "\(reports.map(\.everyRefusal))")
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        func __safeDI_hop(session: Session?) -> Hop {
		            let mid: Mid = __safeDI_mid(session: session)
		            return Hop(mid: mid)
		        }
		        func __safeDI_mid(session: Session?) -> Mid {
		            let avatar = Avatar(session: session)
		            return Mid(avatar: avatar)
		        }
		        func __safeDI_session() -> Session {
		            let hop: Hop = __safeDI_hop(session: nil)
		            return Session(hop: hop)
		        }
		        let session: Session = __safeDI_session()
		        func __safeDI_b() -> B {
		            let hop: Hop = __safeDI_hop(session: session)
		            return B(hop: hop)
		        }
		        let b: B = __safeDI_b()
		        self.init(session: session, b: b)
		    }
		}
		""", "Unexpected output \(output.dependencyTreeFiles["Root+SafeDI.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromRecordsAsTheTreeWritesIt_whenTwoCallsSeeLabelApartThatNothingBeneathReads() async throws {
		// `Shared` is built by `First`, whose own `token` is built after it and hides the root’s, and by `Second`, which sees
		// the root’s: the two calls see `token` apart. Only `Second` reads the label, and nothing `Shared` builds does, so one
		// function serves both calls, as in the tree.
		let fixture = """
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		    @Instantiated let token: Token
		    @Instantiated let first: First
		    @Instantiated let second: Second
		    public init(token: Token, first: First, second: Second) { self.token = token; self.first = first; self.second = second }
		}
		@Instantiable public final class First: Instantiable {
		    @Instantiated let shared: Shared
		    @Instantiated let token: Token
		    public init(shared: Shared, token: Token) { self.shared = shared; self.token = token }
		}
		@Instantiable public final class Second: Instantiable {
		    @Received(onlyIfAvailable: true) let token: Token?
		    @Instantiated let shared: Shared
		    public init(token: Token?, shared: Shared) { self.token = token; self.shared = shared }
		}
		@Instantiable public final class Shared: Instantiable {
		    public init() {}
		}
		@Instantiable public final class Token: Instantiable {
		    public init() {}
		}
		"""
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        let token = Token()
		        func __safeDI_first() -> First {
		            let shared = Shared()
		            let token = Token()
		            return First(shared: shared, token: token)
		        }
		        let first: First = __safeDI_first()
		        func __safeDI_second() -> Second {
		            let shared = Shared()
		            return Second(token: token, shared: shared)
		        }
		        let second: Second = __safeDI_second()
		        self.init(token: token, first: first, second: second)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeWritesIt_whenOneCallAlsoSeesDeclarationTheNearerOneBeingBuiltHides() async throws {
		// `Child` is built inside the root's `childBuilder`, which is being built there, and inside `Inner`'s, which is being
		// built there too and hides the root's. One call sees one declaration of the label and the other two, but each finds
		// the nearer one, being built, so both answer the label alike.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [Self.fixtureOfDeclarationBeingBuiltOverAnother], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true], "\(reports.map(\.everyRefusal))")
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        func __safeDI_childBuilder() -> Child {
		            Child()
		        }
		        let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
		        func __safeDI_inner() -> Inner {
		            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
		            return Inner(childBuilder: childBuilder)
		        }
		        func __safeDI_hostBuilder() -> Host {
		            let inner: Inner = __safeDI_inner()
		            return Host(inner: inner, childBuilder: childBuilder)
		        }
		        let hostBuilder = Instantiator<Host>(__safeDI_hostBuilder)
		        self.init(childBuilder: childBuilder, hostBuilder: hostBuilder)
		    }
		}
		""", "Unexpected output \(output.dependencyTreeFiles["Root+SafeDI.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeWritesIt_whenLabelOnlyOneCallerAnswersFulfillsRename() async throws {
		// `Holder` renames `session` only if available, which only `B` declares: `Holder`'s function takes `session` as an
		// optional parameter, which `A`'s call passes `nil` and `B`'s call its `session`.
		let (output, _) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [Self.fixtureOfLabelFulfillingRename], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_viewModel(session: Session?) -> Holder {
		            let renamed: Session? = session // Declared as Holder.renamed
		            let reader = Reader(renamed: renamed)
		            return Holder(renamed: renamed, reader: reader)
		        }
		        func __safeDI_a() -> A {
		            let viewModel: Holder = __safeDI_viewModel(session: nil)
		            return A(viewModel: viewModel)
		        }
		        let a: A = __safeDI_a()
		        func __safeDI_b() -> B {
		            let session = Session()
		            let viewModel: Holder = __safeDI_viewModel(session: session)
		            return B(session: session, viewModel: viewModel)
		        }
		        let b: B = __safeDI_b()
		        self.init(a: a, b: b)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsRenamesOwnDeclarationAtEveryCall_whenCallersSeeRenamedLabelAsOtherTypes() async throws {
		// `T4` renames `v5` only if available and declares `v5` itself, so the rename reads `T4`’s own `v5` at every call:
		// `Root`’s call sees `v5: T5` above and `T3`’s sees `v5: Q5`, which neither call answers, so one function serves
		// both, as 2.4.6 writes it (graph fuzzer seed 11493).
		let (output, _) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
						public init(v5: T5, v4Builder: Instantiator<T4>, v3: T3) {
							self.v5 = v5
							self.v4Builder = v4Builder
							self.v3 = v3
						}
						@Instantiated let v5: T5
						@Instantiated let v4Builder: Instantiator<T4>
						@Instantiated let v3: T3
					}
					@Instantiable
					public final class T3: Instantiable {
						public init(v5: Q5, v4Builder: Instantiator<T4>) {
							self.v5 = v5
							self.v4Builder = v4Builder
						}
						@Instantiated let v5: Q5
						@Instantiated let v4Builder: Instantiator<T4>
					}
					@Instantiable
					public final class T4: Instantiable {
						public init(yv5: T5?, v5: T5) {
							self.yv5 = yv5
							self.v5 = v5
						}
						@Received(fulfilledByDependencyNamed: "v5", ofType: T5.self, onlyIfAvailable: true) let yv5: T5?
						@Instantiated let v5: T5
					}
					public protocol Q5: AnyObject {}
					@Instantiable(fulfillingAdditionalTypes: [Q5.self])
					public final class T5: Instantiable, Q5 {
						public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        let v5 = T5()
		        func __safeDI_v4Builder() -> T4 {
		            let v5 = T5()
		            let yv5: T5? = v5 // Declared as T4.yv5
		            return T4(yv5: yv5, v5: v5)
		        }
		        let v4Builder = Instantiator<T4>(__safeDI_v4Builder)
		        func __safeDI_v3() -> T3 {
		            let v5: Q5 = T5()
		            let v4Builder = Instantiator<T4>(__safeDI_v4Builder)
		            return T3(v5: v5, v4Builder: v4Builder)
		        }
		        let v3: T3 = __safeDI_v3()
		        self.init(v5: v5, v4Builder: v4Builder, v3: v3)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeWritesIt_whenCycleMemberReceivesLabelOnlyOneCallerAnswers() async throws {
		// `Leaf` receives `session` only if available and builds itself again through `leafBuilder`, so its function takes
		// `session` as an optional cycle parameter, which `A`'s call passes `nil` and `B`'s call its `session`: one body
		// serves both, as the tree writes it.
		let (output, _) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [Self.fixtureOfCycleMemberReadingSession], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_leafBuilder(session: Session?) -> Leaf {
		            let leafBuilder = Instantiator<Leaf> {
		                __safeDI_leafBuilder(session: session)
		            }
		            return Leaf(session: session, leafBuilder: leafBuilder)
		        }
		        func __safeDI_a() -> A {
		            let leafBuilder = Instantiator<Leaf> {
		                __safeDI_leafBuilder(session: nil)
		            }
		            return A(leafBuilder: leafBuilder)
		        }
		        let a: A = __safeDI_a()
		        func __safeDI_b() -> B {
		            let session = Session()
		            let leafBuilder = Instantiator<Leaf> {
		                __safeDI_leafBuilder(session: session)
		            }
		            return B(session: session, leafBuilder: leafBuilder)
		        }
		        let b: B = __safeDI_b()
		        self.init(a: a, b: b)
		    }
		}
		"""])
	}

	@Test(arguments: LazyWrapperAnsweredApart.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsCaptureError_whenALazyWrapperOneCallOfAVariantAnswersIsReadInsideASendableFunction(shape: LazyWrapperAnsweredApart) async {
		// `T0` is built through the `SendableErasedInstantiator` `T4` receives, so before the wrapper, where its read only if
		// available is answered `nil`, and through a second builder declared before the wrapper, where it is answered. One
		// variant for both calls would capture the wrapper inside the `@Sendable` function that builds `T1`, which no check
		// of the records sees: the records refuse the world (`onlyIfAvailableAnsweredApart`), and the tree reports the
		// capture.
		await assertThrowsError(diagnostics: { fixtures in shape.expectedDiagnostics(fixtures) }) {
			try await executeSafeDIToolTest(swiftFileContent: [shape.fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Shapes

	/// `A` builds `Leaf` where nothing declares `session`, and `B` where it does; `Leaf` receives it and is on a cycle.
	private static let fixtureOfCycleMemberReadingSession =
		"""
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		    @Instantiated let a: A
		    @Instantiated let b: B
		    public init(a: A, b: B) { self.a = a; self.b = b }
		}
		@Instantiable public final class A: Instantiable {
		    @Instantiated let leafBuilder: Instantiator<Leaf>
		    public init(leafBuilder: Instantiator<Leaf>) { self.leafBuilder = leafBuilder }
		}
		@Instantiable public final class B: Instantiable {
		    @Instantiated let session: Session
		    @Instantiated let leafBuilder: Instantiator<Leaf>
		    public init(session: Session, leafBuilder: Instantiator<Leaf>) { self.session = session; self.leafBuilder = leafBuilder }
		}
		@Instantiable public final class Leaf: Instantiable {
		    @Received(onlyIfAvailable: true) let session: Session?
		    @Instantiated let leafBuilder: Instantiator<Leaf>
		    public init(session: Session?, leafBuilder: Instantiator<Leaf>) { self.session = session; self.leafBuilder = leafBuilder }
		}
		@Instantiable public final class Session: Instantiable {
		    public init() {}
		}
		"""

	enum ShapeLaidOut: CaseIterable {
		/// `A` declares no `session`, and `B` builds one before its `viewModel`.
		case callerDeclaresNothing
		/// The type is built through an `Instantiator`, with a forwarded argument.
		case builtThroughInstantiator
		/// The type is built through a `LazilyInstantiated`.
		case builtThroughLazilyInstantiated
		/// `A` forwards `session`, and `B` declares none.
		case answerIsForwarded
		/// `A` forwards an optional `session`, and `B` declares none.
		case answerIsForwardedOptional
		/// `A` and `B` each build two types that read `session`, which only `B` declares.
		case twoTypesInOneBody

		var fixture: String {
			switch self {
			case .callerDeclaresNothing:
				"""
				@Instantiable(isRoot: true) public final class Root: Instantiable {
				    @Instantiated let a: A
				    @Instantiated let b: B
				    public init(a: A, b: B) { self.a = a; self.b = b }
				}
				@Instantiable public final class A: Instantiable {
				    @Instantiated let viewModel: ViewModel
				    public init(viewModel: ViewModel) { self.viewModel = viewModel }
				}
				@Instantiable public final class B: Instantiable {
				    @Instantiated let session: Session
				    @Instantiated let viewModel: ViewModel
				    public init(session: Session, viewModel: ViewModel) { self.session = session; self.viewModel = viewModel }
				}
				@Instantiable public final class ViewModel: Instantiable {
				    @Received(onlyIfAvailable: true) let session: Session?
				    @Instantiated let avatar: Avatar
				    public init(session: Session?, avatar: Avatar) { self.session = session; self.avatar = avatar }
				}
				@Instantiable public final class Avatar: Instantiable {
				    @Received(onlyIfAvailable: true) let session: Session?
				    public init(session: Session?) { self.session = session }
				}
				@Instantiable public final class Session: Instantiable {
				    public init() {}
				}
				"""
			case .builtThroughInstantiator:
				"""
				@Instantiable(isRoot: true) public final class Root: Instantiable {
				    @Instantiated let a: A
				    @Instantiated let b: B
				    public init(a: A, b: B) { self.a = a; self.b = b }
				}
				@Instantiable public final class A: Instantiable {
				    @Instantiated let screenBuilder: Instantiator<Screen>
				    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
				}
				@Instantiable public final class B: Instantiable {
				    @Instantiated let session: Session
				    @Instantiated let screenBuilder: Instantiator<Screen>
				    public init(session: Session, screenBuilder: Instantiator<Screen>) { self.session = session; self.screenBuilder = screenBuilder }
				}
				@Instantiable public final class Screen: Instantiable {
				    @Forwarded let title: String
				    @Received(onlyIfAvailable: true) let session: Session?
				    @Instantiated let avatar: Avatar
				    public init(title: String, session: Session?, avatar: Avatar) { self.title = title; self.session = session; self.avatar = avatar }
				}
				@Instantiable public final class Avatar: Instantiable {
				    @Received(onlyIfAvailable: true) let session: Session?
				    @Received let title: String
				    public init(session: Session?, title: String) { self.session = session; self.title = title }
				}
				@Instantiable public final class Session: Instantiable {
				    public init() {}
				}
				"""
			case .builtThroughLazilyInstantiated:
				"""
				@Instantiable(isRoot: true) public final class Root: Instantiable {
				    @Instantiated let a: A
				    @Instantiated let b: B
				    public init(a: A, b: B) { self.a = a; self.b = b }
				}
				@Instantiable public final class A: Instantiable {
				    @Instantiated let formatter: LazilyInstantiated<Formatter>
				    public init(formatter: LazilyInstantiated<Formatter>) { self.formatter = formatter }
				}
				@Instantiable public final class B: Instantiable {
				    @Instantiated let session: Session
				    @Instantiated let formatter: LazilyInstantiated<Formatter>
				    public init(session: Session, formatter: LazilyInstantiated<Formatter>) { self.session = session; self.formatter = formatter }
				}
				@Instantiable public final class Formatter: Instantiable {
				    @Received(onlyIfAvailable: true) let session: Session?
				    @Instantiated let avatar: Avatar
				    public init(session: Session?, avatar: Avatar) { self.session = session; self.avatar = avatar }
				}
				@Instantiable public final class Avatar: Instantiable {
				    @Received(onlyIfAvailable: true) let session: Session?
				    public init(session: Session?) { self.session = session }
				}
				@Instantiable public final class Session: Instantiable {
				    public init() {}
				}
				"""
			case .answerIsForwarded:
				"""
				@Instantiable(isRoot: true) public final class Root: Instantiable {
				    @Instantiated let aBuilder: Instantiator<A>
				    @Instantiated let b: B
				    public init(aBuilder: Instantiator<A>, b: B) { self.aBuilder = aBuilder; self.b = b }
				}
				@Instantiable public final class A: Instantiable {
				    @Forwarded let session: Session
				    @Instantiated let viewModel: ViewModel
				    public init(session: Session, viewModel: ViewModel) { self.session = session; self.viewModel = viewModel }
				}
				@Instantiable public final class B: Instantiable {
				    @Instantiated let viewModel: ViewModel
				    public init(viewModel: ViewModel) { self.viewModel = viewModel }
				}
				@Instantiable public final class ViewModel: Instantiable {
				    @Received(onlyIfAvailable: true) let session: Session?
				    @Instantiated let avatar: Avatar
				    public init(session: Session?, avatar: Avatar) { self.session = session; self.avatar = avatar }
				}
				@Instantiable public final class Avatar: Instantiable {
				    @Received(onlyIfAvailable: true) let session: Session?
				    public init(session: Session?) { self.session = session }
				}
				@Instantiable public final class Session: Instantiable {
				    public init() {}
				}
				"""
			case .answerIsForwardedOptional:
				"""
				@Instantiable(isRoot: true) public final class Root: Instantiable {
				    @Instantiated let aBuilder: Instantiator<A>
				    @Instantiated let b: B
				    public init(aBuilder: Instantiator<A>, b: B) { self.aBuilder = aBuilder; self.b = b }
				}
				@Instantiable public final class A: Instantiable {
				    @Forwarded let session: Session?
				    @Instantiated let viewModel: ViewModel
				    public init(session: Session?, viewModel: ViewModel) { self.session = session; self.viewModel = viewModel }
				}
				@Instantiable public final class B: Instantiable {
				    @Instantiated let viewModel: ViewModel
				    public init(viewModel: ViewModel) { self.viewModel = viewModel }
				}
				@Instantiable public final class ViewModel: Instantiable {
				    @Received(onlyIfAvailable: true) let session: Session?
				    @Instantiated let avatar: Avatar
				    public init(session: Session?, avatar: Avatar) { self.session = session; self.avatar = avatar }
				}
				@Instantiable public final class Avatar: Instantiable {
				    @Received(onlyIfAvailable: true) let session: Session?
				    public init(session: Session?) { self.session = session }
				}
				@Instantiable public final class Session: Instantiable {
				    public init() {}
				}
				"""
			case .twoTypesInOneBody:
				"""
				@Instantiable(isRoot: true) public final class Root: Instantiable {
				    @Instantiated let a: A
				    @Instantiated let b: B
				    public init(a: A, b: B) { self.a = a; self.b = b }
				}
				@Instantiable public final class A: Instantiable {
				    @Instantiated let viewModel: ViewModel
				    @Instantiated let footer: Footer
				    public init(viewModel: ViewModel, footer: Footer) { self.viewModel = viewModel; self.footer = footer }
				}
				@Instantiable public final class B: Instantiable {
				    @Instantiated let session: Session
				    @Instantiated let footer: Footer
				    @Instantiated let viewModel: ViewModel
				    public init(session: Session, footer: Footer, viewModel: ViewModel) { self.session = session; self.footer = footer; self.viewModel = viewModel }
				}
				@Instantiable public final class Footer: Instantiable {
				    @Received(onlyIfAvailable: true) let session: Session?
				    @Instantiated let avatar: Avatar
				    public init(session: Session?, avatar: Avatar) { self.session = session; self.avatar = avatar }
				}
				@Instantiable public final class ViewModel: Instantiable {
				    @Received(onlyIfAvailable: true) let session: Session?
				    @Instantiated let avatar: Avatar
				    public init(session: Session?, avatar: Avatar) { self.session = session; self.avatar = avatar }
				}
				@Instantiable public final class Avatar: Instantiable {
				    @Received(onlyIfAvailable: true) let session: Session?
				    public init(session: Session?) { self.session = session }
				}
				@Instantiable public final class Session: Instantiable {
				    public init() {}
				}
				"""
			}
		}

		/// The root’s file the walk writes at the frozen head, and its records too.
		var expectedRootFile: String {
			switch self {
			case .callerDeclaresNothing:
				generatedFileHeader + """
				extension Root {
				    public convenience init() {
				        func __safeDI_viewModel(session: Session?) -> ViewModel {
				            let avatar = Avatar(session: session)
				            return ViewModel(session: session, avatar: avatar)
				        }
				        func __safeDI_a() -> A {
				            let viewModel: ViewModel = __safeDI_viewModel(session: nil)
				            return A(viewModel: viewModel)
				        }
				        let a: A = __safeDI_a()
				        func __safeDI_b() -> B {
				            let session = Session()
				            let viewModel: ViewModel = __safeDI_viewModel(session: session)
				            return B(session: session, viewModel: viewModel)
				        }
				        let b: B = __safeDI_b()
				        self.init(a: a, b: b)
				    }
				}
				"""
			case .builtThroughInstantiator:
				generatedFileHeader + """
				extension Root {
				    public convenience init() {
				        func __safeDI_screenBuilder(title: String, session: Session?) -> Screen {
				            let avatar = Avatar(session: session, title: title)
				            return Screen(title: title, session: session, avatar: avatar)
				        }
				        func __safeDI_a() -> A {
				            let screenBuilder = Instantiator<Screen> {
				                __safeDI_screenBuilder(title: $0, session: nil)
				            }
				            return A(screenBuilder: screenBuilder)
				        }
				        let a: A = __safeDI_a()
				        func __safeDI_b() -> B {
				            let session = Session()
				            let screenBuilder = Instantiator<Screen> {
				                __safeDI_screenBuilder(title: $0, session: session)
				            }
				            return B(session: session, screenBuilder: screenBuilder)
				        }
				        let b: B = __safeDI_b()
				        self.init(a: a, b: b)
				    }
				}
				"""
			case .builtThroughLazilyInstantiated:
				generatedFileHeader + """
				extension Root {
				    public convenience init() {
				        func __safeDI_formatter(session: Session?) -> Formatter {
				            let avatar = Avatar(session: session)
				            return Formatter(session: session, avatar: avatar)
				        }
				        func __safeDI_a() -> A {
				            let formatter = LazilyInstantiated<Formatter> {
				                __safeDI_formatter(session: nil)
				            }
				            return A(formatter: formatter)
				        }
				        let a: A = __safeDI_a()
				        func __safeDI_b() -> B {
				            let session = Session()
				            let formatter = LazilyInstantiated<Formatter> {
				                __safeDI_formatter(session: session)
				            }
				            return B(session: session, formatter: formatter)
				        }
				        let b: B = __safeDI_b()
				        self.init(a: a, b: b)
				    }
				}
				"""
			case .answerIsForwarded:
				generatedFileHeader + """
				extension Root {
				    public convenience init() {
				        func __safeDI_viewModel(session: Session?) -> ViewModel {
				            let avatar = Avatar(session: session)
				            return ViewModel(session: session, avatar: avatar)
				        }
				        func __safeDI_aBuilder(session: Session) -> A {
				            let viewModel: ViewModel = __safeDI_viewModel(session: session)
				            return A(session: session, viewModel: viewModel)
				        }
				        let aBuilder = Instantiator<A> {
				            __safeDI_aBuilder(session: $0)
				        }
				        func __safeDI_b() -> B {
				            let viewModel: ViewModel = __safeDI_viewModel(session: nil)
				            return B(viewModel: viewModel)
				        }
				        let b: B = __safeDI_b()
				        self.init(aBuilder: aBuilder, b: b)
				    }
				}
				"""
			case .answerIsForwardedOptional:
				generatedFileHeader + """
				extension Root {
				    public convenience init() {
				        func __safeDI_viewModel(session: Session?) -> ViewModel {
				            let avatar = Avatar(session: session)
				            return ViewModel(session: session, avatar: avatar)
				        }
				        func __safeDI_aBuilder(session: Session?) -> A {
				            let viewModel: ViewModel = __safeDI_viewModel(session: session)
				            return A(session: session, viewModel: viewModel)
				        }
				        let aBuilder = Instantiator<A> {
				            __safeDI_aBuilder(session: $0)
				        }
				        func __safeDI_b() -> B {
				            let viewModel: ViewModel = __safeDI_viewModel(session: nil)
				            return B(viewModel: viewModel)
				        }
				        let b: B = __safeDI_b()
				        self.init(aBuilder: aBuilder, b: b)
				    }
				}
				"""
			case .twoTypesInOneBody:
				generatedFileHeader + """
				extension Root {
				    public convenience init() {
				        func __safeDI_viewModel(session: Session?) -> ViewModel {
				            let avatar = Avatar(session: session)
				            return ViewModel(session: session, avatar: avatar)
				        }
				        func __safeDI_footer(session: Session?) -> Footer {
				            let avatar = Avatar(session: session)
				            return Footer(session: session, avatar: avatar)
				        }
				        func __safeDI_a() -> A {
				            let viewModel: ViewModel = __safeDI_viewModel(session: nil)
				            let footer: Footer = __safeDI_footer(session: nil)
				            return A(viewModel: viewModel, footer: footer)
				        }
				        let a: A = __safeDI_a()
				        func __safeDI_b() -> B {
				            let session = Session()
				            let footer: Footer = __safeDI_footer(session: session)
				            let viewModel: ViewModel = __safeDI_viewModel(session: session)
				            return B(session: session, footer: footer, viewModel: viewModel)
				        }
				        let b: B = __safeDI_b()
				        self.init(a: a, b: b)
				    }
				}
				"""
			}
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Holder` renames `session` only if available, which only `B` declares.
	private static let fixtureOfLabelFulfillingRename = """
	@Instantiable(isRoot: true) public final class Root: Instantiable {
	    @Instantiated let a: A
	    @Instantiated let b: B
	    public init(a: A, b: B) { self.a = a; self.b = b }
	}
	@Instantiable public final class A: Instantiable {
	    @Instantiated let viewModel: Holder
	    public init(viewModel: Holder) { self.viewModel = viewModel }
	}
	@Instantiable public final class B: Instantiable {
	    @Instantiated let session: Session
	    @Instantiated let viewModel: Holder
	    public init(session: Session, viewModel: Holder) { self.session = session; self.viewModel = viewModel }
	}
	@Instantiable public final class Holder: Instantiable {
	    @Received(fulfilledByDependencyNamed: "session", ofType: Session.self, onlyIfAvailable: true) let renamed: Session?
	    @Instantiated let reader: Reader
	    public init(renamed: Session?, reader: Reader) { self.renamed = renamed; self.reader = reader }
	}
	@Instantiable public final class Reader: Instantiable {
	    @Received(onlyIfAvailable: true) let renamed: Session?
	    public init(renamed: Session?) { self.renamed = renamed }
	}
	@Instantiable public final class Session: Instantiable {
	    public init() {}
	}
	"""

	private static let fixtureOfFunctionPassingOnReadAnsweredApart = """
	@Instantiable(isRoot: true) public final class Root: Instantiable {
	    @Instantiated let session: Session
	    @Instantiated let b: B
	    public init(session: Session, b: B) { self.session = session; self.b = b }
	}
	@Instantiable public final class B: Instantiable {
	    @Instantiated let hop: Hop
	    public init(hop: Hop) { self.hop = hop }
	}
	@Instantiable public final class Session: Instantiable {
	    @Instantiated let hop: Hop
	    public init(hop: Hop) { self.hop = hop }
	}
	@Instantiable public final class Hop: Instantiable {
	    @Instantiated let mid: Mid
	    public init(mid: Mid) { self.mid = mid }
	}
	@Instantiable public final class Mid: Instantiable {
	    @Instantiated let avatar: Avatar
	    public init(avatar: Avatar) { self.avatar = avatar }
	}
	@Instantiable public final class Avatar: Instantiable {
	    @Received(onlyIfAvailable: true) let session: Session?
	    public init(session: Session?) { self.session = session }
	}
	"""

	private static let fixtureOfDeclarationBeingBuiltOverAnother = """
	@Instantiable(isRoot: true) public final class Root: Instantiable {
	    @Instantiated let childBuilder: Instantiator<Child>
	    @Instantiated let hostBuilder: Instantiator<Host>
	    public init(childBuilder: Instantiator<Child>, hostBuilder: Instantiator<Host>) { self.childBuilder = childBuilder; self.hostBuilder = hostBuilder }
	}
	@Instantiable public final class Host: Instantiable {
	    @Instantiated let inner: Inner
	    @Received(onlyIfAvailable: true) let childBuilder: Instantiator<Child>?
	    public init(inner: Inner, childBuilder: Instantiator<Child>?) { self.inner = inner; self.childBuilder = childBuilder }
	}
	@Instantiable public final class Inner: Instantiable {
	    @Instantiated let childBuilder: Instantiator<Child>
	    public init(childBuilder: Instantiator<Child>) { self.childBuilder = childBuilder }
	}
	@Instantiable public final class Child: Instantiable {
	    public init() {}
	}
	"""

	private static let fixtureOfDeclarationAboveHiddenAtOneCall = """
	@Instantiable(isRoot: true) public final class Root: Instantiable {
	    @Instantiated let session: Session
	    @Instantiated let a: A
	    @Instantiated let b: B
	    public init(session: Session, a: A, b: B) { self.session = session; self.a = a; self.b = b }
	}
	@Instantiable public final class A: Instantiable {
	    @Instantiated let session: Session
	    public init(session: Session) { self.session = session }
	}
	@Instantiable public final class B: Instantiable {
	    @Instantiated let avatar: Avatar
	    public init(avatar: Avatar) { self.avatar = avatar }
	}
	@Instantiable public final class Session: Instantiable {
	    @Instantiated let avatar: Avatar
	    public init(avatar: Avatar) { self.avatar = avatar }
	}
	@Instantiable public final class Avatar: Instantiable {
	    @Received(onlyIfAvailable: true) let session: Session?
	    public init(session: Session?) { self.session = session }
	}
	"""

	private static let fixtureOfLabelDeclaredWithTypeNoReadReads = """
	@Instantiable(isRoot: true) public final class Root: Instantiable {
	    @Instantiated let a: A
	    @Instantiated let b: B
	    public init(a: A, b: B) { self.a = a; self.b = b }
	}
	@Instantiable public final class A: Instantiable {
	    @Instantiated let session: Session
	    @Instantiated let viewModel: ViewModel
	    public init(session: Session, viewModel: ViewModel) { self.session = session; self.viewModel = viewModel }
	}
	@Instantiable public final class B: Instantiable {
	    @Instantiated let session: Ledger
	    @Instantiated let viewModel: ViewModel
	    public init(session: Ledger, viewModel: ViewModel) { self.session = session; self.viewModel = viewModel }
	}
	@Instantiable public final class ViewModel: Instantiable {
	    @Instantiated let avatar: Avatar
	    public init(avatar: Avatar) { self.avatar = avatar }
	}
	@Instantiable public final class Avatar: Instantiable {
	    @Received(onlyIfAvailable: true) let session: Session?
	    public init(session: Session?) { self.session = session }
	}
	@Instantiable public final class Session: Instantiable {
	    public init() {}
	}
	@Instantiable public final class Ledger: Instantiable {
	    public init() {}
	}
	"""

	private static let fixtureOfLabelDeclaredWithTypeNoReadReadsBuiltFirst = """
	@Instantiable(isRoot: true) public final class Root: Instantiable {
	    @Instantiated let b: B
	    @Instantiated let a: A
	    public init(b: B, a: A) { self.b = b; self.a = a }
	}
	@Instantiable public final class A: Instantiable {
	    @Instantiated let session: Session
	    @Instantiated let viewModel: ViewModel
	    public init(session: Session, viewModel: ViewModel) { self.session = session; self.viewModel = viewModel }
	}
	@Instantiable public final class B: Instantiable {
	    @Instantiated let session: Ledger
	    @Instantiated let viewModel: ViewModel
	    public init(session: Ledger, viewModel: ViewModel) { self.session = session; self.viewModel = viewModel }
	}
	@Instantiable public final class ViewModel: Instantiable {
	    @Instantiated let avatar: Avatar
	    public init(avatar: Avatar) { self.avatar = avatar }
	}
	@Instantiable public final class Avatar: Instantiable {
	    @Received(onlyIfAvailable: true) let session: Session?
	    public init(session: Session?) { self.session = session }
	}
	@Instantiable public final class Session: Instantiable {
	    public init() {}
	}
	@Instantiable public final class Ledger: Instantiable {
	    public init() {}
	}
	"""

	private static let fixtureOfInstantiatorBuiltLaterAtOneCaller = """
	@Instantiable(isRoot: true) public final class Root: Instantiable {
	    @Instantiated let profileBuilder: Instantiator<Profile>
	    @Instantiated let feed: Feed
	    @Instantiated let detailBuilder: Instantiator<Detail>
	    @Instantiated let service: Service
	    public init(profileBuilder: Instantiator<Profile>, feed: Feed, detailBuilder: Instantiator<Detail>, service: Service) { self.profileBuilder = profileBuilder; self.feed = feed; self.detailBuilder = detailBuilder; self.service = service }
	}
	@Instantiable public final class Profile: Instantiable {
	    @Instantiated let feed: Feed
	    @Instantiated let detail: Detail
	    public init(feed: Feed, detail: Detail) { self.feed = feed; self.detail = detail }
	}
	@Instantiable public final class Feed: Instantiable {
	    @Instantiated let feedBuilder: Instantiator<Feed>
	    @Received(onlyIfAvailable: true) let detailBuilder: Instantiator<Detail>?
	    @Received let service: Service
	    public init(feedBuilder: Instantiator<Feed>, detailBuilder: Instantiator<Detail>?, service: Service) { self.feedBuilder = feedBuilder; self.detailBuilder = detailBuilder; self.service = service }
	}
	@Instantiable public final class Detail: Instantiable {
	    @Received let feed: Feed
	    @Received(onlyIfAvailable: true) let service: Service?
	    public init(feed: Feed, service: Service?) { self.feed = feed; self.service = service }
	}
	@Instantiable public final class Service: Instantiable {
	    public init() {}
	}
	"""

	private static let fixtureOfLabelSeenApartAndReadOutsideTheCallee = """
	@Instantiable(isRoot: true) public final class Root: Instantiable {
	    @Instantiated let profileBuilder: Instantiator<Profile>
	    @Instantiated let banner: Banner
	    @Instantiated let detailBuilder: Instantiator<Detail>
	    public init(profileBuilder: Instantiator<Profile>, banner: Banner, detailBuilder: Instantiator<Detail>) { self.profileBuilder = profileBuilder; self.banner = banner; self.detailBuilder = detailBuilder }
	}
	@Instantiable public final class Profile: Instantiable {
	    @Instantiated let headerBuilder: Instantiator<Header>
	    @Instantiated let detailBuilder: Instantiator<Detail>
	    @Received(onlyIfAvailable: true) let banner: Banner?
	    public init(headerBuilder: Instantiator<Header>, detailBuilder: Instantiator<Detail>, banner: Banner?) { self.headerBuilder = headerBuilder; self.detailBuilder = detailBuilder; self.banner = banner }
	}
	@Instantiable public final class Detail: Instantiable {
	    @Forwarded let header: Header
	    @Instantiated let profileBuilder: Instantiator<Profile>
	    public init(header: Header, profileBuilder: Instantiator<Profile>) { self.header = header; self.profileBuilder = profileBuilder }
	}
	@Instantiable public final class Header: Instantiable {
	    @Forwarded let profile: Profile
	    @Received(onlyIfAvailable: true) let banner: Banner?
	    public init(profile: Profile, banner: Banner?) { self.profile = profile; self.banner = banner }
	}
	@Instantiable public final class Banner: Instantiable {
	    @Received(onlyIfAvailable: true) let profileBuilder: Instantiator<Profile>?
	    public init(profileBuilder: Instantiator<Profile>?) { self.profileBuilder = profileBuilder }
	}
	"""

	private static let fixtureOfRenamedLabelRootBuildsLater = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(home: Home, detailBuilder: Instantiator<Detail>, homeBuilder: Instantiator<Home>) {
	        self.home = home
	        self.detailBuilder = detailBuilder
	        self.homeBuilder = homeBuilder
	    }

	    @Instantiated let home: Home
	    @Instantiated let detailBuilder: Instantiator<Detail>
	    @Instantiated let homeBuilder: Instantiator<Home>
	}

	@Instantiable
	public final class Home: Instantiable {
	    public init(detailBuilderAlias: Instantiator<Detail>?) {
	        self.detailBuilderAlias = detailBuilderAlias
	    }

	    @Received(fulfilledByDependencyNamed: "detailBuilder", ofType: Instantiator<Detail>.self, onlyIfAvailable: true) let detailBuilderAlias: Instantiator<Detail>?
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(home: Home, homeBuilder: Instantiator<Home>) {
	        self.home = home
	        self.homeBuilder = homeBuilder
	    }

	    @Received let home: Home
	    @Received let homeBuilder: Instantiator<Home>
	}
	"""

	private static let fixtureOfRenamedLabelDeclaredAsInstantiatorAndAsValue = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(host: Host) {
	        self.host = host
	    }

	    @Instantiated let host: Host
	}

	@Instantiable
	public final class Host: Instantiable {
	    public init(token: Instantiator<Token>, source: Source, middle: Middle) {
	        self.token = token
	        self.source = source
	        self.middle = middle
	    }

	    @Instantiated let token: Instantiator<Token>
	    @Instantiated let source: Source
	    @Instantiated let middle: Middle
	}

	@Instantiable
	public final class Source: Instantiable {
	    public init(token: Instantiator<Token>, maker: Maker) {
	        self.token = token
	        self.maker = maker
	    }

	    @Received let token: Instantiator<Token>
	    @Instantiated let maker: Maker
	}

	@Instantiable
	public final class Maker: Instantiable {
	    public init(leafBuilder: Instantiator<Leaf>) {
	        self.leafBuilder = leafBuilder
	    }

	    @Instantiated let leafBuilder: Instantiator<Leaf>
	}

	@Instantiable
	public final class Middle: Instantiable {
	    public init(token: Token, screen: Screen) {
	        self.token = token
	        self.screen = screen
	    }

	    @Instantiated let token: Token
	    @Instantiated let screen: Screen
	}

	@Instantiable
	public final class Screen: Instantiable {
	    public init(leaf: Leaf, source: Source) {
	        self.leaf = leaf
	        self.source = source
	    }

	    @Instantiated let leaf: Leaf
	    @Received let source: Source
	}

	@Instantiable
	public final class Leaf: Instantiable {
	    public init(tokenAlias: Token?) {
	        self.tokenAlias = tokenAlias
	    }

	    @Received(fulfilledByDependencyNamed: "token", ofType: Token.self, onlyIfAvailable: true) let tokenAlias: Token?
	}

	@Instantiable
	public final class Token: Instantiable {
	    public init() {}
	}
	"""

	private static let fixtureOfSessionBuiltBeforeAndAfter = """
	@Instantiable(isRoot: true) public final class Root: Instantiable {
	    @Instantiated let a: A
	    @Instantiated let b: B
	    public init(a: A, b: B) { self.a = a; self.b = b }
	}
	@Instantiable public final class A: Instantiable {
	    @Instantiated let viewModel: ViewModel
	    @Instantiated let session: Session
	    public init(viewModel: ViewModel, session: Session) { self.viewModel = viewModel; self.session = session }
	}
	@Instantiable public final class B: Instantiable {
	    @Instantiated let session: Session
	    @Instantiated let viewModel: ViewModel
	    public init(session: Session, viewModel: ViewModel) { self.session = session; self.viewModel = viewModel }
	}
	@Instantiable public final class ViewModel: Instantiable {
	    @Received(onlyIfAvailable: true) let session: Session?
	    @Instantiated let avatar: Avatar
	    public init(session: Session?, avatar: Avatar) { self.session = session; self.avatar = avatar }
	}
	@Instantiable public final class Avatar: Instantiable {
	    @Received(onlyIfAvailable: true) let session: Session?
	    public init(session: Session?) { self.session = session }
	}
	@Instantiable public final class Session: Instantiable {
	    @Received(onlyIfAvailable: true) let viewModel: ViewModel?
	    public init(viewModel: ViewModel?) { self.viewModel = viewModel }
	}
	"""

	/// The root’s file of `fixtureOfSixCallers(rotatedBy:)` for each rotation, as the walk and the records write it.
	private static let expectedRootFilesOfSixCallers = [
		generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_viewModel(session: Session?) -> ViewModel {
		            let avatar = Avatar(session: session)
		            return ViewModel(session: session, avatar: avatar)
		        }
		        func __safeDI_caller0() -> Caller0 {
		            let viewModel: ViewModel = __safeDI_viewModel(session: nil)
		            return Caller0(viewModel: viewModel)
		        }
		        let caller0: Caller0 = __safeDI_caller0()
		        func __safeDI_caller1() -> Caller1 {
		            let session = Session()
		            let viewModel: ViewModel = __safeDI_viewModel(session: session)
		            return Caller1(session: session, viewModel: viewModel)
		        }
		        let caller1: Caller1 = __safeDI_caller1()
		        func __safeDI_caller2() -> Caller2 {
		            let viewModel: ViewModel = __safeDI_viewModel(session: nil)
		            return Caller2(viewModel: viewModel)
		        }
		        let caller2: Caller2 = __safeDI_caller2()
		        func __safeDI_caller3() -> Caller3 {
		            let session = Session()
		            let viewModel: ViewModel = __safeDI_viewModel(session: session)
		            return Caller3(session: session, viewModel: viewModel)
		        }
		        let caller3: Caller3 = __safeDI_caller3()
		        func __safeDI_caller4() -> Caller4 {
		            let viewModel: ViewModel = __safeDI_viewModel(session: nil)
		            return Caller4(viewModel: viewModel)
		        }
		        let caller4: Caller4 = __safeDI_caller4()
		        func __safeDI_caller5() -> Caller5 {
		            let session = Session()
		            let viewModel: ViewModel = __safeDI_viewModel(session: session)
		            return Caller5(session: session, viewModel: viewModel)
		        }
		        let caller5: Caller5 = __safeDI_caller5()
		        self.init(caller0: caller0, caller1: caller1, caller2: caller2, caller3: caller3, caller4: caller4, caller5: caller5)
		    }
		}
		""",
		generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_viewModel(session: Session?) -> ViewModel {
		            let avatar = Avatar(session: session)
		            return ViewModel(session: session, avatar: avatar)
		        }
		        func __safeDI_caller1() -> Caller1 {
		            let session = Session()
		            let viewModel: ViewModel = __safeDI_viewModel(session: session)
		            return Caller1(session: session, viewModel: viewModel)
		        }
		        let caller1: Caller1 = __safeDI_caller1()
		        func __safeDI_caller2() -> Caller2 {
		            let viewModel: ViewModel = __safeDI_viewModel(session: nil)
		            return Caller2(viewModel: viewModel)
		        }
		        let caller2: Caller2 = __safeDI_caller2()
		        func __safeDI_caller3() -> Caller3 {
		            let session = Session()
		            let viewModel: ViewModel = __safeDI_viewModel(session: session)
		            return Caller3(session: session, viewModel: viewModel)
		        }
		        let caller3: Caller3 = __safeDI_caller3()
		        func __safeDI_caller4() -> Caller4 {
		            let viewModel: ViewModel = __safeDI_viewModel(session: nil)
		            return Caller4(viewModel: viewModel)
		        }
		        let caller4: Caller4 = __safeDI_caller4()
		        func __safeDI_caller5() -> Caller5 {
		            let session = Session()
		            let viewModel: ViewModel = __safeDI_viewModel(session: session)
		            return Caller5(session: session, viewModel: viewModel)
		        }
		        let caller5: Caller5 = __safeDI_caller5()
		        func __safeDI_caller0() -> Caller0 {
		            let viewModel: ViewModel = __safeDI_viewModel(session: nil)
		            return Caller0(viewModel: viewModel)
		        }
		        let caller0: Caller0 = __safeDI_caller0()
		        self.init(caller1: caller1, caller2: caller2, caller3: caller3, caller4: caller4, caller5: caller5, caller0: caller0)
		    }
		}
		""",
		generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_viewModel(session: Session?) -> ViewModel {
		            let avatar = Avatar(session: session)
		            return ViewModel(session: session, avatar: avatar)
		        }
		        func __safeDI_caller2() -> Caller2 {
		            let viewModel: ViewModel = __safeDI_viewModel(session: nil)
		            return Caller2(viewModel: viewModel)
		        }
		        let caller2: Caller2 = __safeDI_caller2()
		        func __safeDI_caller3() -> Caller3 {
		            let session = Session()
		            let viewModel: ViewModel = __safeDI_viewModel(session: session)
		            return Caller3(session: session, viewModel: viewModel)
		        }
		        let caller3: Caller3 = __safeDI_caller3()
		        func __safeDI_caller4() -> Caller4 {
		            let viewModel: ViewModel = __safeDI_viewModel(session: nil)
		            return Caller4(viewModel: viewModel)
		        }
		        let caller4: Caller4 = __safeDI_caller4()
		        func __safeDI_caller5() -> Caller5 {
		            let session = Session()
		            let viewModel: ViewModel = __safeDI_viewModel(session: session)
		            return Caller5(session: session, viewModel: viewModel)
		        }
		        let caller5: Caller5 = __safeDI_caller5()
		        func __safeDI_caller0() -> Caller0 {
		            let viewModel: ViewModel = __safeDI_viewModel(session: nil)
		            return Caller0(viewModel: viewModel)
		        }
		        let caller0: Caller0 = __safeDI_caller0()
		        func __safeDI_caller1() -> Caller1 {
		            let session = Session()
		            let viewModel: ViewModel = __safeDI_viewModel(session: session)
		            return Caller1(session: session, viewModel: viewModel)
		        }
		        let caller1: Caller1 = __safeDI_caller1()
		        self.init(caller2: caller2, caller3: caller3, caller4: caller4, caller5: caller5, caller0: caller0, caller1: caller1)
		    }
		}
		""",
		generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_viewModel(session: Session?) -> ViewModel {
		            let avatar = Avatar(session: session)
		            return ViewModel(session: session, avatar: avatar)
		        }
		        func __safeDI_caller3() -> Caller3 {
		            let session = Session()
		            let viewModel: ViewModel = __safeDI_viewModel(session: session)
		            return Caller3(session: session, viewModel: viewModel)
		        }
		        let caller3: Caller3 = __safeDI_caller3()
		        func __safeDI_caller4() -> Caller4 {
		            let viewModel: ViewModel = __safeDI_viewModel(session: nil)
		            return Caller4(viewModel: viewModel)
		        }
		        let caller4: Caller4 = __safeDI_caller4()
		        func __safeDI_caller5() -> Caller5 {
		            let session = Session()
		            let viewModel: ViewModel = __safeDI_viewModel(session: session)
		            return Caller5(session: session, viewModel: viewModel)
		        }
		        let caller5: Caller5 = __safeDI_caller5()
		        func __safeDI_caller0() -> Caller0 {
		            let viewModel: ViewModel = __safeDI_viewModel(session: nil)
		            return Caller0(viewModel: viewModel)
		        }
		        let caller0: Caller0 = __safeDI_caller0()
		        func __safeDI_caller1() -> Caller1 {
		            let session = Session()
		            let viewModel: ViewModel = __safeDI_viewModel(session: session)
		            return Caller1(session: session, viewModel: viewModel)
		        }
		        let caller1: Caller1 = __safeDI_caller1()
		        func __safeDI_caller2() -> Caller2 {
		            let viewModel: ViewModel = __safeDI_viewModel(session: nil)
		            return Caller2(viewModel: viewModel)
		        }
		        let caller2: Caller2 = __safeDI_caller2()
		        self.init(caller3: caller3, caller4: caller4, caller5: caller5, caller0: caller0, caller1: caller1, caller2: caller2)
		    }
		}
		""",
		generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_viewModel(session: Session?) -> ViewModel {
		            let avatar = Avatar(session: session)
		            return ViewModel(session: session, avatar: avatar)
		        }
		        func __safeDI_caller4() -> Caller4 {
		            let viewModel: ViewModel = __safeDI_viewModel(session: nil)
		            return Caller4(viewModel: viewModel)
		        }
		        let caller4: Caller4 = __safeDI_caller4()
		        func __safeDI_caller5() -> Caller5 {
		            let session = Session()
		            let viewModel: ViewModel = __safeDI_viewModel(session: session)
		            return Caller5(session: session, viewModel: viewModel)
		        }
		        let caller5: Caller5 = __safeDI_caller5()
		        func __safeDI_caller0() -> Caller0 {
		            let viewModel: ViewModel = __safeDI_viewModel(session: nil)
		            return Caller0(viewModel: viewModel)
		        }
		        let caller0: Caller0 = __safeDI_caller0()
		        func __safeDI_caller1() -> Caller1 {
		            let session = Session()
		            let viewModel: ViewModel = __safeDI_viewModel(session: session)
		            return Caller1(session: session, viewModel: viewModel)
		        }
		        let caller1: Caller1 = __safeDI_caller1()
		        func __safeDI_caller2() -> Caller2 {
		            let viewModel: ViewModel = __safeDI_viewModel(session: nil)
		            return Caller2(viewModel: viewModel)
		        }
		        let caller2: Caller2 = __safeDI_caller2()
		        func __safeDI_caller3() -> Caller3 {
		            let session = Session()
		            let viewModel: ViewModel = __safeDI_viewModel(session: session)
		            return Caller3(session: session, viewModel: viewModel)
		        }
		        let caller3: Caller3 = __safeDI_caller3()
		        self.init(caller4: caller4, caller5: caller5, caller0: caller0, caller1: caller1, caller2: caller2, caller3: caller3)
		    }
		}
		""",
		generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_viewModel(session: Session?) -> ViewModel {
		            let avatar = Avatar(session: session)
		            return ViewModel(session: session, avatar: avatar)
		        }
		        func __safeDI_caller5() -> Caller5 {
		            let session = Session()
		            let viewModel: ViewModel = __safeDI_viewModel(session: session)
		            return Caller5(session: session, viewModel: viewModel)
		        }
		        let caller5: Caller5 = __safeDI_caller5()
		        func __safeDI_caller0() -> Caller0 {
		            let viewModel: ViewModel = __safeDI_viewModel(session: nil)
		            return Caller0(viewModel: viewModel)
		        }
		        let caller0: Caller0 = __safeDI_caller0()
		        func __safeDI_caller1() -> Caller1 {
		            let session = Session()
		            let viewModel: ViewModel = __safeDI_viewModel(session: session)
		            return Caller1(session: session, viewModel: viewModel)
		        }
		        let caller1: Caller1 = __safeDI_caller1()
		        func __safeDI_caller2() -> Caller2 {
		            let viewModel: ViewModel = __safeDI_viewModel(session: nil)
		            return Caller2(viewModel: viewModel)
		        }
		        let caller2: Caller2 = __safeDI_caller2()
		        func __safeDI_caller3() -> Caller3 {
		            let session = Session()
		            let viewModel: ViewModel = __safeDI_viewModel(session: session)
		            return Caller3(session: session, viewModel: viewModel)
		        }
		        let caller3: Caller3 = __safeDI_caller3()
		        func __safeDI_caller4() -> Caller4 {
		            let viewModel: ViewModel = __safeDI_viewModel(session: nil)
		            return Caller4(viewModel: viewModel)
		        }
		        let caller4: Caller4 = __safeDI_caller4()
		        self.init(caller5: caller5, caller0: caller0, caller1: caller1, caller2: caller2, caller3: caller3, caller4: caller4)
		    }
		}
		""",
	]

	/// A root of six children, the odd ones building `session` before their `viewModel` and the even ones building only
	/// `viewModel`, declared in the order `rotation` turns them to, so that the call that answers is met first, last and
	/// between.
	private static func fixtureOfSixCallers(rotatedBy rotation: Int) -> String {
		let indices = (0..<6).map { ($0 + rotation) % 6 }
		let callers = indices.map { index in
			index.isMultiple(of: 2)
				? """
				@Instantiable public final class Caller\(index): Instantiable {
				    @Instantiated let viewModel: ViewModel
				    public init(viewModel: ViewModel) { self.viewModel = viewModel }
				}
				"""
				: """
				@Instantiable public final class Caller\(index): Instantiable {
				    @Instantiated let session: Session
				    @Instantiated let viewModel: ViewModel
				    public init(session: Session, viewModel: ViewModel) { self.session = session; self.viewModel = viewModel }
				}
				"""
		}
		return """
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		\(indices.map { "    @Instantiated let caller\($0): Caller\($0)" }.joined(separator: "\n"))
		    public init(\(indices.map { "caller\($0): Caller\($0)" }.joined(separator: ", "))) { \(indices.map { "self.caller\($0) = caller\($0)" }.joined(separator: "; ")) }
		}
		\(callers.joined(separator: "\n"))
		@Instantiable public final class ViewModel: Instantiable {
		    @Received(onlyIfAvailable: true) let session: Session?
		    @Instantiated let avatar: Avatar
		    public init(session: Session?, avatar: Avatar) { self.session = session; self.avatar = avatar }
		}
		@Instantiable public final class Avatar: Instantiable {
		    @Received(onlyIfAvailable: true) let session: Session?
		    public init(session: Session?) { self.session = session }
		}
		@Instantiable public final class Session: Instantiable {
		    public init() {}
		}
		"""
	}

	/// A graph of the seed-580 draw: a `LazilyInstantiated` value one call of `T0` is handed and another is not, read only
	/// if available inside a `@Sendable` function.
	struct LazyWrapperAnsweredApart: Sendable, CustomTestStringConvertible {
		enum SecondBuilder: CaseIterable {
			case instantiator
			case erasedInstantiator
			case constant
		}

		/// Whether `T0` builds `T1` through a `SendableErasedInstantiator`, else a `SendableInstantiator`.
		let buildsErasedReader: Bool
		/// Whether the root declares the second builder before the wrapper, else after it.
		let declaresSecondBuilderFirst: Bool
		let secondBuilder: SecondBuilder
		/// Whether `T2`, beneath `T1`, reads the wrapper, else `T1` itself.
		let readsTwoLevelsDown: Bool

		static let allCases: [Self] = [false, true].flatMap { buildsErasedReader in
			[false, true].flatMap { declaresSecondBuilderFirst in
				SecondBuilder.allCases.flatMap { secondBuilder in
					[false, true].map { Self(buildsErasedReader: buildsErasedReader, declaresSecondBuilderFirst: declaresSecondBuilderFirst, secondBuilder: secondBuilder, readsTwoLevelsDown: $0) }
				}
			}
		}

		var testDescription: String {
			"\(buildsErasedReader ? "erased" : "plain") reader, \(declaresSecondBuilderFirst ? "second builder first" : "wrapper first"), \(secondBuilder), \(readsTwoLevelsDown ? "two levels down" : "one level down")"
		}

		var fixture: String {
			let wrapper = (label: "lazyT4", type: "LazilyInstantiated<T4>", attribute: "@Instantiated")
			let builder = (label: "anyT0Builder", type: "SendableErasedInstantiator<(), AnyT0>", attribute: #"@Instantiated(fulfilledByType: "T0", erasedToConcreteExistential: true)"#)
			let second = switch secondBuilder {
			case .instantiator:
				(label: "t0Builder", type: "Instantiator<T0>", attribute: "@Instantiated")
			case .erasedInstantiator:
				(label: "anyT0BuilderB", type: "ErasedInstantiator<(), AnyT0>", attribute: #"@Instantiated(fulfilledByType: "T0", erasedToConcreteExistential: true)"#)
			case .constant:
				(label: "t0", type: "T0", attribute: "@Instantiated")
			}
			let properties = declaresSecondBuilderFirst ? [second, wrapper, builder] : [wrapper, second, builder]
			let readerBuilder = buildsErasedReader
				? (label: "anyT1Builder", type: "SendableErasedInstantiator<(), AnyT1>", attribute: #"@Instantiated(fulfilledByType: "T1", erasedToConcreteExistential: true)"#)
				: (label: "t1Builder", type: "SendableInstantiator<T1>", attribute: "@Instantiated")
			let reader = """
				public init(lazyT4: LazilyInstantiated<T4>?) { self.lazyT4 = lazyT4 }
				@Received(onlyIfAvailable: true) let lazyT4: LazilyInstantiated<T4>?
			"""
			let readers = readsTwoLevelsDown
				? """
				@Instantiable
				public final class T1: Instantiable, @unchecked Sendable {
					public init(t2: T2) { self.t2 = t2 }
					@Instantiated let t2: T2
				}
				@Instantiable
				public final class T2: Instantiable, @unchecked Sendable {
				\(reader)
				}
				"""
				: """
				@Instantiable
				public final class T1: Instantiable, @unchecked Sendable {
				\(reader)
				}
				"""
			return """
			import SafeDI

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
				public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "\t\tself.\($0.label) = \($0.label)" }.joined(separator: "\n"))
				}
			\(properties.map { "\t\($0.attribute) let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}
			@Instantiable
			public final class T0: Instantiable, @unchecked Sendable {
				public init(\(readerBuilder.label): \(readerBuilder.type)) { self.\(readerBuilder.label) = \(readerBuilder.label) }
				\(readerBuilder.attribute) let \(readerBuilder.label): \(readerBuilder.type)
			}
			public final class AnyT0: Sendable {
				public init(_ value: T0) { self.value = value }
				public let value: T0
			}
			\(readers)
			public final class AnyT1: Sendable {
				public init(_ value: T1) { self.value = value }
				public let value: T1
			}
			@Instantiable
			public final class T4: Instantiable, @unchecked Sendable {
				public init(anyT0Builder: SendableErasedInstantiator<(), AnyT0>) { self.anyT0Builder = anyT0Builder }
				@Received let anyT0Builder: SendableErasedInstantiator<(), AnyT0>
			}
			"""
		}

		func expectedDiagnostics(_ fixtures: FixturePaths) -> String {
			let readerBuilder = buildsErasedReader ? "anyT1Builder: SendableErasedInstantiator<(), AnyT1>" : "t1Builder: SendableInstantiator<T1>"
			return """
			\(fixtures["Root.swift"]):\(readsTwoLevelsDown ? 31 : 26):2: error: @Received property `lazyT4: LazilyInstantiated<T4>?` cannot be received inside a `@Sendable` function in chain: Root -> T0 -> T1\(readsTwoLevelsDown ? " -> T2" : ""). SafeDI builds `\(readerBuilder)` on `T0` in a `@Sendable` function, which cannot capture `lazyT4: LazilyInstantiated<T4>` on `Root`, because `LazilyInstantiated<T4>` is not `Sendable`. Declare `lazyT4` on `Root`, and this property, as `SendableLazilyInstantiated<T4>` to fix. A `SendableLazilyInstantiated` requires its instance type, `T4`, to be `Sendable`. Or, where it need not be `Sendable`, declare \(buildsErasedReader ? "`anyT1Builder`" : "`t1Builder`") on `T0` as \(buildsErasedReader ? "`ErasedInstantiator<(), AnyT1>`" : "`Instantiator<T1>`").
			\(fixtures["Root.swift"]):\(declaresSecondBuilderFirst ? 11 : 10):2: note: `lazyT4: LazilyInstantiated<T4>` is declared here
			"""
		}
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
