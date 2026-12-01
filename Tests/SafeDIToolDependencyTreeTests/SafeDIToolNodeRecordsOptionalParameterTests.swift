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
	mutating func generate_reportsWorldAsRefused_whenRootThatCannotBeLaidOutDiffersOnlyByOptionalParametersArguments() async throws {
		// `Leaf` is built by `A`, which builds a `mark` first, and by `B` and `Flow`, which build none, so one function with
		// an optional parameter serves its `widget`. `A`, `B` and `C` are a loop of builders, which keeps the root's tree
		// in a plain run, and the engine lays out no text of it to approve the difference against.
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		_ = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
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
		#expect(reports.map(\.refusal) == ["onlyIfAvailableAnsweredApart"])
		#expect(reports.map(\.everyRefusal) == [["onlyIfAvailableAnsweredApart"]])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [false])
		#expect(reports.map(\.differences) == [[]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsWorldAsRefused_whenRootTheEngineCannotLayOutBesideLoopOfBuildersDiffersOnlyByOptionalParameter() async throws {
		// Beside the root's loop of builders, which the engine does not lay out, no text shows the call that finds no
		// declaration passing `nil`, so its world is reported as one function cannot serve (`onlyIfAvailableAnsweredApart`) and the root keeps its tree's code.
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
		_ = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream where report.root == "Root" {
			reports.append(report)
		}
		#expect(reports.map(\.refusal) == [NodeRecordRefusal.onlyIfAvailableAnsweredApart.rawValue])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [false])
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

	@Test(arguments: [
		"root.a.viewModel: arguments is [] in the tree, [] by node records",
		"root.a.viewModel: callCycleArguments is [] in the tree, [] by node records",
	])
	func outcome_failsRootsDifferences_whenItsTextsAreEqualAndADifferenceIsNoOptionalParameters(difference: String) {
		// Beside a difference the optional parameter makes, any other difference of the arguments or of another field fails
		// the root, though its two texts are equal.
		var report = NodeRecordsReport(root: "Root", refusal: nil, everyRefusal: [], isLaidOutFromNodeRecords: true, differences: ["root.b.viewModel: arguments of an optional parameter is [] in the tree, [] by node records", difference], recordCount: 2, treePlaceCount: 2, treeForcers: [])
		report.comparedTexts = NodeRecordsComparedTexts(tree: "text", nodeRecords: "text")
		let outcome = NodeRecordsChecks.outcome(of: report)
		#expect(outcome.differences == report.differences)
		#expect(outcome.approvedEntries == [])
	}

	@Test
	func outcome_failsNoDifference_whenItsTextsAreEqualAndEveryDifferenceIsAnOptionalParameters() {
		var report = NodeRecordsReport(root: "Root", refusal: nil, everyRefusal: [], isLaidOutFromNodeRecords: true, differences: ["root.b.viewModel: arguments of an optional parameter is [] in the tree, [] by node records"], recordCount: 2, treePlaceCount: 2, treeForcers: [])
		report.comparedTexts = NodeRecordsComparedTexts(tree: "text", nodeRecords: "text")
		let outcome = NodeRecordsChecks.outcome(of: report)
		#expect(outcome.differences == [])
		#expect(outcome.approvedEntries == [])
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

	/// A required receive of an optional, fulfilled by a forwarded optional, whose nearest declaration cannot serve it
	/// (another type, or an instantiator of its type) is the hidden-receive error, so no laid-out construction spells such a read: only a read only if
	/// available is passed `nil` for a declaration that cannot serve it (`TypeKeyLayout.spelledArgumentValues`).
	@Test(arguments: NearestDeclarationThatCannotServe.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsHiddenError_whenRequiredOptionalReceiveFindsDeclarationThatCannotServeIt(declaration: NearestDeclarationThatCannotServe) async {
		let fixture = [
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let holderBuilder: Instantiator<Holder>"]),
			seamFixtureType(named: "Holder", isFinalClass: true, declarations: ["@Forwarded let x: X?", "@Instantiated let child: Child"]),
			seamFixtureType(named: "Child", isFinalClass: true, declarations: ["@Instantiated let x: \(declaration.spelling)", "@Instantiated let reader: Reader"]),
			seamFixtureType(named: "Reader", isFinalClass: true, declarations: ["@Received let x: X?"]),
			seamFixtureType(named: "X", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Y", isFinalClass: true, declarations: []),
		]
		await assertThrowsError(diagnostics: { fixtures in
			"""
			\(fixtures["Reader.swift"]):7:5: error: @Received property `x: X?` is hidden in chain: Root -> Instantiator<Holder> -> Child -> Reader. `Child` declares `x: \(declaration.spelling)` with the same label, so the types below `Child` receive `x: \(declaration.spelling)` instead. Give `x: \(declaration.spelling)` on `Child` a different label to fix.
			\(fixtures["Child.swift"]):8:5: note: `x: \(declaration.spelling)` is declared here
			"""
		}) {
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	enum NearestDeclarationThatCannotServe: CaseIterable {
		case anotherType
		case instantiatorOfTheReadsType

		var spelling: String {
			switch self {
			case .anotherType: "Y"
			case .instantiatorOfTheReadsType: "Instantiator<X>"
			}
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeWritesIt_whenBodyDeclaringLabelAfterItsCallAnswersReadOnlyIfAvailableWithNil() async throws {
		// `P1` builds `x` before `cBuilder`, so `C` reads `P1`'s `x`; `P2` builds `x` after `cBuilder`, so `C`'s read there is
		// answered by `P2`'s body, which declares `x` later and so hides nothing it could read: `nil`, as the tree writes it.
		// `X`, built inline in both, finds `cBuilder` built before it in `P1` and after it in `P2`, each by its own look-up.
		// The records' places of `C` in `P2` and of `X` in `P1` read the label where the tree's read `nil`, the one
		// difference the text of a function with an optional parameter does not show.
		let fixture = """
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		    @Instantiated let p1: P1
		    @Instantiated let p2: P2
		    public init(p1: P1, p2: P2) { self.p1 = p1; self.p2 = p2 }
		}
		@Instantiable public final class P1: Instantiable {
		    @Instantiated let cBuilder: Instantiator<C>
		    @Instantiated let x: X
		    public init(cBuilder: Instantiator<C>, x: X) { self.cBuilder = cBuilder; self.x = x }
		}
		@Instantiable public final class P2: Instantiable {
		    @Instantiated let x: X
		    @Instantiated let cBuilder: Instantiator<C>
		    public init(x: X, cBuilder: Instantiator<C>) { self.x = x; self.cBuilder = cBuilder }
		}
		@Instantiable public final class X: Instantiable {
		    @Received(onlyIfAvailable: true) let cBuilder: Instantiator<C>?
		    public init(cBuilder: Instantiator<C>?) { self.cBuilder = cBuilder }
		}
		@Instantiable public final class C: Instantiable {
		    @Received(onlyIfAvailable: true) let x: X?
		    @Instantiated let dBuilder: Instantiator<D>
		    public init(x: X?, dBuilder: Instantiator<D>) { self.x = x; self.dBuilder = dBuilder }
		}
		@Instantiable public final class D: Instantiable {
		    @Instantiated let cBuilder: Instantiator<C>
		    public init(cBuilder: Instantiator<C>) { self.cBuilder = cBuilder }
		}
		"""
		let treeOutput = try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences).filter { $0.contains(": \(NodeRecordsReport.argumentsOfOptionalParameterDifferenceName) is ") }.map { $0.prefix { $0 != ":" } } == ["root.p2.cBuilder", "root.p1.x"])
		#expect(reports.flatMap(\.differences).count == 2)
		#expect(output.generatedFiles == treeOutput.generatedFiles)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeWritesIt_whenRenameOnlyIfAvailableIsBoundToNilAtOneCallAndToValueAtAnother() async throws {
		// `Holder` renames `session` only if available, which only `B` declares: the rename is bound to `nil` in `A`'s
		// `Holder` and to `B`'s `session` in `B`'s, which the tree writes as two statements, so the read keys them apart.
		let treeOutput = try await executeSafeDIToolTest(swiftFileContent: [Self.fixtureOfRenameBoundToNilAtOneCall], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [Self.fixtureOfRenameBoundToNilAtOneCall], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.map(\.differences) == [[]])
		#expect(output.generatedFiles == treeOutput.generatedFiles)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsTheTreesValues_whenRenameOnlyIfAvailableIsBoundToNilAtOneCallAndToValueAtAnother() async throws {
		// `A`'s `Holder` holds `nil` through the rename, and `B`'s holds `B`'s `session`, as the tree's two statements do.
		let fixtureFiles = ["Root.swift": Self.fixtureOfRenameBoundToNilAtOneCall]
		let treeOutput = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		let treeText = try #require(treeOutput.dependencyTreeFiles["Root+SafeDI.swift"])
		let generatedFiles = output.generatedFiles ?? [:]
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": treeText]) { $1 }),
			probes: [DifferentialValueProbe("Root().a.viewModel"), DifferentialValueProbe("Root().b.viewModel")],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeWritesIt_whenOneCallSeesDeclarationBeingBuiltAndAnotherSeesItBuiltLater() async throws {
		// `Root` builds `Screen` in `screenBuilder`, where `stepBuilder` is built later, and in `stepBuilder` itself, which
		// `Step` receives only if available. No read of `Screen`'s tree takes `stepBuilder`, and the tree writes one call
		// inside the builder function it is building and the other beside it: each call hands the variant what its own
		// source says (`OnlyIfAvailableCallSources`), so the records write what the tree writes (base corpus seed 1056).
		let fixture = """
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		    @Instantiated let screenBuilder: Instantiator<Screen>
		    @Instantiated let flow: Flow
		    @Instantiated let lazyScreen: LazilyInstantiated<Screen>
		    @Instantiated let stepBuilder: Instantiator<Screen>
		    @Instantiated let service: Service
		    public init(screenBuilder: Instantiator<Screen>, flow: Flow, lazyScreen: LazilyInstantiated<Screen>, stepBuilder: Instantiator<Screen>, service: Service) {
		        self.screenBuilder = screenBuilder; self.flow = flow; self.lazyScreen = lazyScreen; self.stepBuilder = stepBuilder; self.service = service
		    }
		}
		@Instantiable public final class Screen: Instantiable {
		    @Received(onlyIfAvailable: true) let flow: Flow?
		    @Instantiated let detail: Detail
		    public init(flow: Flow?, detail: Detail) { self.flow = flow; self.detail = detail }
		}
		@Instantiable public final class Flow: Instantiable {
		    @Instantiated let stepBuilder: Instantiator<Step>
		    @Received(fulfilledByDependencyNamed: "screenBuilder", ofType: Instantiator<Screen>.self) let screenBuilderAlias: Instantiator<Screen>
		    @Received let lazyScreen: LazilyInstantiated<Screen>
		    public init(stepBuilder: Instantiator<Step>, screenBuilderAlias: Instantiator<Screen>, lazyScreen: LazilyInstantiated<Screen>) {
		        self.stepBuilder = stepBuilder; self.screenBuilderAlias = screenBuilderAlias; self.lazyScreen = lazyScreen
		    }
		}
		@Instantiable public final class Step: Instantiable {
		    @Received(onlyIfAvailable: true) let stepBuilder: Instantiator<Step>?
		    @Received(onlyIfAvailable: true) let screenBuilderAlias: Instantiator<Screen>?
		    @Received let service: Service
		    public init(stepBuilder: Instantiator<Step>?, screenBuilderAlias: Instantiator<Screen>?, service: Service) {
		        self.stepBuilder = stepBuilder; self.screenBuilderAlias = screenBuilderAlias; self.service = service
		    }
		}
		@Instantiable public final class Detail: Instantiable {
		    public init() {}
		}
		@Instantiable public final class Service: Instantiable {
		    public init() {}
		}
		"""
		let treeOutput = try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.generatedFiles == treeOutput.generatedFiles)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesWorldAsOnlyIfAvailableAnsweredApart_whenOneCallSeesLabelOfProductionRenameAboveVariantThatNoReadOfItsTreeTakes() async throws {
		// `Shell` renames `token` only if available as `tokenAlias`, which `Badge` renames again, and builds `Panel` again.
		// `Panel`'s calls from `Root` and from `Shell` see `tokenAlias` apart, which no read of `Panel`'s tree takes, but a
		// production rename is bound by one statement where its scope is built, so the world keeps the tree. Records that
		// merged the calls handed the seam `Gauge`, built inside the builder function of `anyMeter`, which it receives only
		// if available, the caller being built where the tree passes `nil` (seam corpus seed 1388).
		let fixture = """
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		    @Instantiated let panel: Panel
		    @Instantiated let token: Token
		    @Instantiated let shellBuilder: Instantiator<Shell>
		    public init(panel: Panel, token: Token, shellBuilder: Instantiator<Shell>) { self.panel = panel; self.token = token; self.shellBuilder = shellBuilder }
		}
		@Instantiable public final class Token: Instantiable {
		    public init() {}
		}
		@Instantiable public final class Panel: Instantiable {
		    @Instantiated(fulfilledByType: "Meter", erasedToConcreteExistential: true) let anyMeter: AnyMeter
		    @Instantiated let meter: Meter
		    public init(anyMeter: AnyMeter, meter: Meter) { self.anyMeter = anyMeter; self.meter = meter }
		}
		@Instantiable public final class Meter: Instantiable {
		    @Instantiated let gauge: Gauge
		    public init(gauge: Gauge) { self.gauge = gauge }
		}
		public final class AnyMeter {
		    public init(_ value: Meter) { self.value = value }
		    public let value: Meter
		}
		@Instantiable(generateDependencyTree: true) public final class Gauge: Instantiable {
		    @Received(onlyIfAvailable: true) let anyMeter: AnyMeter?
		    @Instantiated let needle: Needle
		    public init(anyMeter: AnyMeter?, needle: Needle) { self.anyMeter = anyMeter; self.needle = needle }
		}
		@Instantiable public final class Needle: Instantiable {
		    public init() {}
		}
		@Instantiable public final class Shell: Instantiable {
		    @Received(fulfilledByDependencyNamed: "token", ofType: Token.self, onlyIfAvailable: true) let tokenAlias: Token?
		    @Instantiated let panelBuilder: Instantiator<Panel>
		    @Instantiated let badge: Badge
		    public init(tokenAlias: Token?, panelBuilder: Instantiator<Panel>, badge: Badge) { self.tokenAlias = tokenAlias; self.panelBuilder = panelBuilder; self.badge = badge }
		}
		@Instantiable public final class Badge: Instantiable {
		    @Received(fulfilledByDependencyNamed: "tokenAlias", ofType: Token?.self, onlyIfAvailable: true) let tokenAliasAlias: Token?
		    public init(tokenAliasAlias: Token?) { self.tokenAliasAlias = tokenAliasAlias }
		}
		"""
		let treeOutput = try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		// `Root` and `Gauge`'s own root lay out; `Shell`'s root is refused.
		#expect(reports.map(\.refusal) == [nil, nil, "onlyIfAvailableAnsweredApart"])
		#expect(output.generatedFiles == treeOutput.generatedFiles)
	}

	@Test(arguments: RenameKeepingLabel.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsRenameKeepingItsLabelToTheValueAtTheCallThatDeclaresIt_whenRenameOnlyIfAvailableOfOptionalTypeIsFulfilledByPlainValueAtOneCallOnly(shape: RenameKeepingLabel) async throws {
		// `Holder` (`R0`) renames the label it keeps only if available, `ofType:` an optional, and only one caller declares
		// that label, as a plain value: the type is built once where the rename is `nil` and once where it is the caller's
		// value, and records bind each as the tree does, never one statement for both. Where the tree writes the type's
		// functions nested in its callers, which the layout by type key cannot write, the records give the root up
		// (`notLaidOut`) and the tree's code binds each value.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [shape.fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.refusal) == [shape.expectedRefusal])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [shape.expectedRefusal == nil])
		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": shape.expectedRootFile])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_recordsErasedRenameAsTheTreeWritesIt_whenRenameOnlyIfAvailableReadsOptionalCycleParameter() async throws {
		// `A`'s erased rename of `x` only if available is built inside `A`'s function, which `Mid`'s lazy cycle closes on,
		// so it reads the function's parameter `x: X?` and maps over it, though every call passes an `x: X`. The records
		// say so, as the tree does. `Mid`'s call of `A` declares `x` only hidden and `Root`'s declares none, so the walk
		// refuses the root (`onlyIfAvailableAnsweredApart`), which keeps the tree.
		let fixture = """
		@Instantiable public final class A: Instantiable {
		    @Received(fulfilledByDependencyNamed: "x", ofType: X.self, erasedToConcreteExistential: true, onlyIfAvailable: true) let anyX: AnyX?
		    @Instantiated let grand: Grand
		    @Instantiated let midBuilder: Instantiator<Mid>
		    public init(anyX: AnyX?, grand: Grand, midBuilder: Instantiator<Mid>) { self.anyX = anyX; self.grand = grand; self.midBuilder = midBuilder }
		}
		@Instantiable public final class Grand: Instantiable {
		    @Received let anyX: AnyX?
		    public init(anyX: AnyX?) { self.anyX = anyX }
		}
		@Instantiable public final class Mid: Instantiable {
		    @Instantiated let x: X
		    @Instantiated let aBuilder: Instantiator<A>
		    public init(x: X, aBuilder: Instantiator<A>) { self.x = x; self.aBuilder = aBuilder }
		}
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		    @Instantiated let x: X
		    @Instantiated let aBuilder: Instantiator<A>
		    public init(x: X, aBuilder: Instantiator<A>) { self.x = x; self.aBuilder = aBuilder }
		}
		public protocol XProtocol {}
		public struct AnyX { public init(_ x: XProtocol) { self.x = x }; let x: XProtocol }
		@Instantiable public final class X: Instantiable, XProtocol { public init() {} }
		"""
		let (_, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.refusal) == ["onlyIfAvailableAnsweredApart"])
		#expect(reports.map(\.differences) == [[]])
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeWritesIt_whenCycleMemberIsCalledBeneathDeclarationOfAnotherTypeThatItsReadPassesNil() async throws {
		// `Leaf` receives `session` only if available and builds itself again through `leafBuilder`. `A` declares no
		// `session` and `B` declares one of another type, which gives the read nothing: every call passes `nil`, so one
		// function serves both, as the tree writes it.
		let fixture = """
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
		    @Instantiated let session: Other
		    @Instantiated let leafBuilder: Instantiator<Leaf>
		    public init(session: Other, leafBuilder: Instantiator<Leaf>) { self.session = session; self.leafBuilder = leafBuilder }
		}
		@Instantiable public final class Leaf: Instantiable {
		    @Received(onlyIfAvailable: true) let session: Session?
		    @Instantiated let leafBuilder: Instantiator<Leaf>
		    public init(session: Session?, leafBuilder: Instantiator<Leaf>) { self.session = session; self.leafBuilder = leafBuilder }
		}
		@Instantiable public final class Session: Instantiable {
		    public init() {}
		}
		@Instantiable public final class Other: Instantiable {
		    public init() {}
		}
		"""
		let treeOutput = try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.map(\.differences) == [[]])
		#expect(output.generatedFiles == treeOutput.generatedFiles)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeWritesIt_whenInstantiatorBeingBuiltHidesDeclarationAboveOneCallOnly() async throws {
		// `C` receives `cBuilder` only if available. `Root`'s `cBuilder` builds it beneath nothing, and `B`'s beneath
		// `Root`'s `cBuilder`, which `B`'s own hides: each call reads the `cBuilder` its function makes again, so one
		// function serves both, as the tree writes it.
		let fixture = """
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		    @Instantiated let cBuilder: Instantiator<C>
		    @Instantiated let b: B
		    public init(cBuilder: Instantiator<C>, b: B) { self.cBuilder = cBuilder; self.b = b }
		}
		@Instantiable public final class B: Instantiable {
		    @Instantiated let cBuilder: Instantiator<C>
		    public init(cBuilder: Instantiator<C>) { self.cBuilder = cBuilder }
		}
		@Instantiable public final class C: Instantiable {
		    @Received(onlyIfAvailable: true) let cBuilder: Instantiator<C>?
		    public init(cBuilder: Instantiator<C>?) { self.cBuilder = cBuilder }
		}
		"""
		let treeOutput = try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.map(\.differences) == [[]])
		#expect(output.generatedFiles == treeOutput.generatedFiles)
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

	enum RenameKeepingLabel: CaseIterable {
		/// `B` builds `session` by value, and `A` declares none.
		case byValue
		/// The type is built inside a `@Sendable` function, through a `SendableLazilyInstantiated`.
		case insideSendableFunction
		/// The type is built through a `LazilyInstantiated` beneath a type built by value and beneath one built through an `Instantiator`, beside a rename of another label.
		case besideRenameOfAnotherLabel

		/// What the records refuse: nothing where they lay the root out as the tree writes it.
		var expectedRefusal: String? {
			switch self {
			case .byValue, .insideSendableFunction:
				nil
			case .besideRenameOfAnotherLabel:
				"notLaidOut"
			}
		}

		var fixture: String {
			switch self {
			case .byValue:
				"""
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
				    @Received(fulfilledByDependencyNamed: "session", ofType: Session?.self, onlyIfAvailable: true) let session: (any SessionProtocol)?
				    public init(session: (any SessionProtocol)?) { self.session = session }
				}
				public protocol SessionProtocol {}
				@Instantiable public final class Session: Instantiable, SessionProtocol {
				    public init() {}
				}
				"""
			case .insideSendableFunction:
				"""
				@Instantiable(isRoot: true) public final class Root: Instantiable {
				    @Instantiated let a: A
				    @Instantiated let b: B
				    public init(a: A, b: B) { self.a = a; self.b = b }
				}
				@Instantiable public final class A: Instantiable {
				    @Instantiated let viewModel: SendableLazilyInstantiated<Holder>
				    public init(viewModel: SendableLazilyInstantiated<Holder>) { self.viewModel = viewModel }
				}
				@Instantiable public final class B: Instantiable {
				    @Instantiated let session: Session
				    @Instantiated let viewModel: SendableLazilyInstantiated<Holder>
				    public init(session: Session, viewModel: SendableLazilyInstantiated<Holder>) { self.session = session; self.viewModel = viewModel }
				}
				@Instantiable public final class Holder: Instantiable, Sendable {
				    @Received(fulfilledByDependencyNamed: "session", ofType: Session?.self, onlyIfAvailable: true) let session: (any SessionProtocol)?
				    public init(session: (any SessionProtocol)?) { self.session = session }
				}
				public protocol SessionProtocol: Sendable {}
				@Instantiable public final class Session: Instantiable, SessionProtocol, Sendable {
				    public init() {}
				}
				"""
			case .besideRenameOfAnotherLabel:
				"""
				@Instantiable(isRoot: true) public final class Root: Instantiable {
				    public init(p3: P3, p2: P2) { self.p3 = p3; self.p2 = p2 }
				    @Instantiated let p3: P3
				    @Instantiated let p2: P2
				}
				public protocol Q0 {}
				@Instantiable public final class X0: Instantiable, Q0 {
				    public init() {}
				}
				public protocol Q1 {}
				@Instantiable public final class X1: Instantiable, Q1 {
				    public init() {}
				}
				@Instantiable public final class R0: Instantiable {
				    public init(x1: (any Q1)?, r0x0: X0?) { self.x1 = x1; self.r0x0 = r0x0 }
				    @Received(fulfilledByDependencyNamed: "x1", ofType: X1?.self, onlyIfAvailable: true) let x1: (any Q1)?
				    @Received(fulfilledByDependencyNamed: "x0", ofType: X0.self, onlyIfAvailable: true) let r0x0: X0?
				}
				@Instantiable public final class M0: Instantiable {
				    public init(r0: LazilyInstantiated<R0>) { self.r0 = r0 }
				    @Instantiated let r0: LazilyInstantiated<R0>
				}
				@Instantiable public final class P2: Instantiable {
				    public init(x1: X1, m0: M0, x0: LazilyInstantiated<X0>) { self.x1 = x1; self.m0 = m0; self.x0 = x0 }
				    @Instantiated let x1: X1
				    @Instantiated let m0: M0
				    @Instantiated let x0: LazilyInstantiated<X0>
				}
				@Instantiable public final class P3: Instantiable {
				    public init(x0: X0, m0Builder: Instantiator<M0>) { self.x0 = x0; self.m0Builder = m0Builder }
				    @Instantiated let x0: X0
				    @Instantiated let m0Builder: Instantiator<M0>
				}
				"""
			}
		}

		var expectedRootFile: String {
			switch self {
			case .byValue:
				generatedFileHeader + """
				extension Root {
				    public convenience init() {
				        func __safeDI_viewModel() -> Holder {
				            let session: (any SessionProtocol)? = nil // Declared as Holder.session
				            return Holder(session: session)
				        }
				        func __safeDI_a() -> A {
				            let viewModel: Holder = __safeDI_viewModel()
				            return A(viewModel: viewModel)
				        }
				        let a: A = __safeDI_a()
				        func __safeDI_viewModel_(session: Session) -> Holder {
				            let session: (any SessionProtocol)? = session // Declared as Holder.session
				            return Holder(session: session)
				        }
				        func __safeDI_b() -> B {
				            let session = Session()
				            let viewModel: Holder = __safeDI_viewModel_(session: session)
				            return B(session: session, viewModel: viewModel)
				        }
				        let b: B = __safeDI_b()
				        self.init(a: a, b: b)
				    }
				}
				"""
			case .insideSendableFunction:
				generatedFileHeader + """
				extension Root {
				    public convenience init() {
				        @Sendable nonisolated func __safeDI_viewModel() -> Holder {
				            let session: (any SessionProtocol)? = nil // Declared as Holder.session
				            return Holder(session: session)
				        }
				        func __safeDI_a() -> A {
				            let viewModel = SendableLazilyInstantiated<Holder>(__safeDI_viewModel)
				            return A(viewModel: viewModel)
				        }
				        let a: A = __safeDI_a()
				        @Sendable nonisolated func __safeDI_viewModel_(session: Session) -> Holder {
				            let session: (any SessionProtocol)? = session // Declared as Holder.session
				            return Holder(session: session)
				        }
				        func __safeDI_b() -> B {
				            let session = Session()
				            let viewModel = SendableLazilyInstantiated<Holder> {
				                __safeDI_viewModel_(session: session)
				            }
				            return B(session: session, viewModel: viewModel)
				        }
				        let b: B = __safeDI_b()
				        self.init(a: a, b: b)
				    }
				}
				"""
			case .besideRenameOfAnotherLabel:
				generatedFileHeader + """
				extension Root {
				    public convenience init() {
				        func __safeDI_p3() -> P3 {
				            let x0 = X0()
				            func __safeDI_m0Builder() -> M0 {
				                func __safeDI_r0() -> R0 {
				                    let x1: (any Q1)? = nil // Declared as R0.x1
				                    let r0x0: X0? = x0 // Declared as R0.r0x0
				                    return R0(x1: x1, r0x0: r0x0)
				                }
				                let r0 = LazilyInstantiated<R0>(__safeDI_r0)
				                return M0(r0: r0)
				            }
				            let m0Builder = Instantiator<M0>(__safeDI_m0Builder)
				            return P3(x0: x0, m0Builder: m0Builder)
				        }
				        let p3: P3 = __safeDI_p3()
				        func __safeDI_p2() -> P2 {
				            let x1 = X1()
				            func __safeDI_x0() -> X0 {
				                X0()
				            }
				            let x0 = LazilyInstantiated<X0>(__safeDI_x0)
				            func __safeDI_m0() -> M0 {
				                func __safeDI_r0() -> R0 {
				                    let x1: (any Q1)? = x1 // Declared as R0.x1
				                    let r0x0: X0? = x0.instance // Declared as R0.r0x0
				                    return R0(x1: x1, r0x0: r0x0)
				                }
				                let r0 = LazilyInstantiated<R0>(__safeDI_r0)
				                return M0(r0: r0)
				            }
				            let m0: M0 = __safeDI_m0()
				            return P2(x1: x1, m0: m0, x0: x0)
				        }
				        let p2: P2 = __safeDI_p2()
				        self.init(p3: p3, p2: p2)
				    }
				}
				"""
			}
		}
	}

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

	private static let fixtureOfRenameBoundToNilAtOneCall = """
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
			\(fixtures["Root.swift"]):\(readsTwoLevelsDown ? 31 : 26):2: error: @Received property `lazyT4: LazilyInstantiated<T4>?` cannot be received inside a `@Sendable` function in chain: Root -> T0 -> T1\(readsTwoLevelsDown ? " -> T2" : ""). SafeDI builds `\(readerBuilder)` on `T0` in a `@Sendable` function, which cannot capture `lazyT4: LazilyInstantiated<T4>` on `Root`, because `LazilyInstantiated<T4>` is not `Sendable`. Declare `lazyT4` on `Root`, and this property, as `SendableLazilyInstantiated<T4>` to fix. A `SendableLazilyInstantiated` requires its instance type, `T4`, to be `Sendable`.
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
