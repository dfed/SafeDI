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

/// A mock root whose tree calls another module's public mock asks its world, and the module's fold
/// (`TypeFactsWorldAnswersFold`), the two questions a root that holds no call asks (`MockRootTreeChecks`): whether a
/// `@Sendable` function reads a wrapper that is not `Sendable` from outside it, and whether a cycle's function may be
/// handed a label no one parameter can pass. The executors' oracle (`MockRootTreeChecksOracle`) holds every test to the
/// answers' soundness; these tests pin what the fold and the world answer where the call's fills hold each shape.
/// Where a root laid out from node records keeps its tree for its fills, its world is asked for its labels once before
/// the tree is built and once as it is built, which the laid-out counts hold.
struct SafeDIToolMockWorldAnswersCallTests: ~Copyable {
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

	@Test(arguments: MockLayout.allCases)
	mutating func mock_worldAnswersNoToBothQuestions_whenRootCallsPublicMockWhoseFillHoldsNoWrapper(layout: MockLayout) async throws {
		// `Root` calls `F`'s public mock, filling its hole with `Live`: no `@Sendable` function and no cycle anywhere. The
		// fold clears the capture question, since nothing of the world is `Sendable`, though it does not read the call, and
		// the cycle label question, since no cycle is reached through any edge. The count holds `F`’s own
		// two questions too (`answersOfRoot`).
		let answers = try await answersOfRoot(layout: layout, feat: Self.featHoldingHole, app: """
		@Instantiable(fulfillingAdditionalTypes: [Api.self])
		public struct Live: Api, Instantiable {
		    public init() {}
		}

		\(Self.root(holding: []))
		""")
		switch layout {
		case .byTheWalk:
			// The root keeps its tree, laid out by the walk, so its world also answers the check of its fills
			// (`MockRootTreeChecks.asksWorldForFillFindings`).
			#expect(answers == Answers(
				questionsAskedOfWorld: 5,
				sendableCapture: CaptureFinding(foldClears: true, world: false),
				cycleLabel: Finding(foldClears: true, world: false, tree: false),
			))
		case .laidOut:
			// A root laid out from node records compares no tree with its world, so nothing answers for it.
			#expect(answers == nil)
		}
	}

	@Test(arguments: MockLayout.allCases)
	mutating func mock_worldHoldsNoUnpassableCycleLabel_whenFillClosesLazyCycleRedeclaringLabelItsFunctionReceivesInFormsOneParameterPasses(layout: MockLayout) async throws {
		// The fill `A` requires `x: X`, and `B` beneath it receives `x: X?`; `S` declares `x` again on the cycle that closes
		// on `A`: one parameter `x: X` passes both forms, whichever of them the function's body receives or requires, so the
		// world, which holds the fill's subtree along the fill's edge, holds no label no one parameter passes.
		let answers = try await answersOfRoot(layout: layout, feat: Self.featHoldingHole, app: """
		@Instantiable public final class X: Instantiable { public init() {} }

		@Instantiable(fulfillingAdditionalTypes: [Api.self])
		public final class A: Api, Instantiable {
		    @Received let x: X
		    @Instantiated let b: B
		    @Instantiated let sBuilder: Instantiator<S>
		    public init(x: X, b: B, sBuilder: Instantiator<S>) { self.x = x; self.b = b; self.sBuilder = sBuilder }
		}

		@Instantiable public final class B: Instantiable {
		    @Received(onlyIfAvailable: true) let x: X?
		    public init(x: X?) { self.x = x }
		}

		@Instantiable public final class S: Instantiable {
		    @Instantiated let x: X
		    @Instantiated let aBuilder: Instantiator<A>
		    public init(x: X, aBuilder: Instantiator<A>) { self.x = x; self.aBuilder = aBuilder }
		}

		\(Self.root(holding: ["x: X"]))
		""")
		// The count holds `F`’s own two questions too (`answersOfRoot`).
		switch layout {
		case .byTheWalk:
			// The root keeps its tree, laid out by the walk, so its world also answers the check of its fills
			// (`MockRootTreeChecks.asksWorldForFillFindings`).
			#expect(answers == Answers(
				questionsAskedOfWorld: 5,
				sendableCapture: CaptureFinding(foldClears: true, world: false),
				cycleLabel: Finding(foldClears: false, world: false, tree: false),
			))
		case .laidOut:
			// Laid out, the root's world answers that no label is unpassable, so the root leaves its tree unbuilt and no tree
			// answers beside the world.
			#expect(answers == nil)
		}
	}

	@Test(arguments: MockLayout.allCases)
	mutating func mock_worldFindsSendableCapture_whenFillBuildsSendableInstantiatorReadingInstantiatorRootBuilds(layout: MockLayout) async throws {
		// The fill `Live` builds `Worker` in a `@Sendable` function, and `Worker` receives `Root`'s `Instantiator`.
		let answers = try await answersOfRoot(layout: layout, feat: Self.featHoldingHole, app: """
		\(Self.leafAndWorker)

		@Instantiable(fulfillingAdditionalTypes: [Api.self])
		public struct Live: Api, Instantiable {
		    @Instantiated let workerBuilder: SendableInstantiator<Worker>
		    public init(workerBuilder: SendableInstantiator<Worker>) { self.workerBuilder = workerBuilder }
		}

		\(Self.root(holding: ["xBuilder: Instantiator<X>"]))
		""", expectsError: true)
		switch layout {
		case .byTheWalk:
			// The root keeps its tree, laid out by the walk, so its world also answers the check of its fills
			// (`MockRootTreeChecks.asksWorldForFillFindings`).
			#expect(answers == Answers(
				questionsAskedOfWorld: 3,
				sendableCapture: CaptureFinding(foldClears: false, world: true),
				cycleLabel: Finding(foldClears: true, world: false, tree: false),
			))
		case .laidOut:
			// A root whose filled calls are left to its world asks it only for its labels where it is named, so nothing
			// compares its answers: its world's capture fold reports the capture (`DependencyTreeGenerator.sendableCaptures(of:boundProperties:instancesReadThroughWrapperParameters:worldAnswers:worldBuiltWhole:callPlaces:)`).
			#expect(answers == nil)
		}
	}

	@Test
	mutating func mock_worldFindsSendableCapture_whenCallIsMadeInSendableFunctionAndFillReadsInstantiatorRootBuilds() async throws {
		// `Root` builds `F` in a `@Sendable` function, so the call and its fill `Live`, which receives `Root`'s
		// `Instantiator`, are made inside it.
		let answers = try await answersOfRoot(feat: Self.featHoldingHole, app: """
		\(Self.leafAndWorker)

		@Instantiable(fulfillingAdditionalTypes: [Api.self])
		public struct Live: Api, Instantiable {
		    @Received let xBuilder: Instantiator<X>
		    public init(xBuilder: Instantiator<X>) { self.xBuilder = xBuilder }
		}

		@Instantiable(generateMock: true)
		public struct Root: Instantiable {
		    @Instantiated let xBuilder: Instantiator<X>
		    @Instantiated let fBuilder: SendableInstantiator<F>
		    public init(xBuilder: Instantiator<X>, fBuilder: SendableInstantiator<F>) { self.xBuilder = xBuilder; self.fBuilder = fBuilder }
		}
		""", expectsError: true)
		// The root's filled call is left to its world, which is asked only for its labels where the root is named, so nothing
		// compares its answers: its world's capture fold reports the capture, the error this test expects.
		#expect(answers == nil)
	}

	@Test(arguments: MockLayout.allCases)
	mutating func mock_worldFindsSendableCapture_whenHoleIsBeneathSendableWrapperAndFillReadsInstantiatorRootBuilds(layout: MockLayout) async throws {
		// `F` builds `G` in a `@Sendable` function, and `G` holds the hole, so `Root`'s fill `Live`, which receives `Root`'s
		// `Instantiator`, is built inside it.
		let answers = try await answersOfRoot(layout: layout, feat: """
		@Instantiable
		public struct G: Instantiable {
		    init(api: any Api) { self.api = api }
		    @Instantiated let api: any Api
		}

		@Instantiable(generateMock: .public)
		public struct F: Instantiable {
		    init(gBuilder: SendableInstantiator<G>) { self.gBuilder = gBuilder }
		    @Instantiated let gBuilder: SendableInstantiator<G>
		}
		""", app: """
		\(Self.leafAndWorker)

		@Instantiable(fulfillingAdditionalTypes: [Api.self])
		public struct Live: Api, Instantiable {
		    @Received let xBuilder: Instantiator<X>
		    public init(xBuilder: Instantiator<X>) { self.xBuilder = xBuilder }
		}

		\(Self.root(holding: ["xBuilder: Instantiator<X>"]))
		""", expectsError: true)
		switch layout {
		case .byTheWalk:
			// The root keeps its tree, laid out by the walk, so its world also answers the check of its fills
			// (`MockRootTreeChecks.asksWorldForFillFindings`).
			#expect(answers == Answers(
				questionsAskedOfWorld: 3,
				sendableCapture: CaptureFinding(foldClears: false, world: true),
				cycleLabel: Finding(foldClears: true, world: false, tree: false),
			))
		case .laidOut:
			// A root whose filled calls are left to its world asks it only for its labels where it is named, so nothing
			// compares its answers: its world's capture fold reports the capture (`DependencyTreeGenerator.sendableCaptures(of:boundProperties:instancesReadThroughWrapperParameters:worldAnswers:worldBuiltWhole:callPlaces:)`).
			#expect(answers == nil)
		}
	}

	// MARK: Private

	/// What the fold and the root's world find of a `Sendable` capture. The world's capture is the error reported, so no tree
	/// is compared.
	private struct CaptureFinding: Equatable {
		let foldClears: Bool
		let world: Bool?
	}

	private struct Finding: Equatable {
		let foldClears: Bool
		let world: Bool?
		/// What the tree finds of a `Sendable` capture; what the world's facts find of a label no one parameter can pass.
		let tree: Bool
	}

	private struct Answers: Equatable {
		/// The questions the root's scopes leave to its world each time it is asked (`GenerationWork.Step.askingMockRootWorld`):
		/// a run that reports an error generates the module again.
		let questionsAskedOfWorld: Int
		let sendableCapture: CaptureFinding
		let cycleLabel: Finding
	}

	private var filesToDelete: [URL]

	/// What the fold clears of the mock of `App`'s `Root`, and what its world and its tree find, in a run over module `Base`,
	/// which declares `Api`, `Feat`, holding `feat`, and `App`, holding `app`, which reports an error exactly where
	/// `expectsError`.
	private mutating func answersOfRoot(layout: MockLayout = .laidOut, feat: String, app: String, expectsError: Bool = false) async throws -> Answers? {
		let modules = [
			ModuleFixture(name: "Base", packageName: "Base", swiftFileContentByFilePath: [
				"BaseTypes.swift": """
				import SafeDI

				public protocol Api {}
				""",
			]),
			ModuleFixture(name: "Feat", packageName: "Feat", swiftFileContentByFilePath: [
				"FeatTypes.swift": "import Base\nimport SafeDI\n\n" + feat,
			], dependencies: ["Base"]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: [
				"AppTypes.swift": "import Base\nimport Feat\nimport SafeDI\n\n" + app,
			], dependencies: ["Base", "Feat"]),
		]
		let (foldComparisons, foldContinuation) = AsyncStream.makeStream(of: MockRootWorldAnswersFoldComparison.self)
		let (treeComparisons, treeContinuation) = AsyncStream.makeStream(of: MockRootTreeChecksComparison.self)
		let (workStream, workContinuation) = AsyncStream.makeStream(of: GenerationWork.self)
		await MockRootTreeChecksObservation.$comparesFold.withValue(TaskLocalFunction { foldContinuation.yield($0) }) {
			await MockRootTreeChecksObservation.$comparesTree.withValue(TaskLocalFunction { treeContinuation.yield($0) }) {
				await GenerationWork.$observer.withValue(TaskLocalFunction { workContinuation.yield($0) }) {
					await layout.generating {
						do {
							_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
							#expect(!expectsError)
						} catch {
							// The tree reports the capture it finds as the error.
							#expect(expectsError, "\(error)")
						}
					}
				}
			}
		}
		foldContinuation.finish()
		treeContinuation.finish()
		workContinuation.finish()
		// `App`'s `Root` asks each time it is generated. `F`'s public mock, left unbuilt in `Feat`'s run with the builders its
		// facts shape for its hole, asks its world for its fills and its wrapper captures, and the step counts those two too:
		// the count per ask of `Root` is its own questions and `F`'s two, divided by its asks, rounded down.
		var questionsAskedOfWorld = 0
		for await work in workStream where work.step == .askingMockRootWorld {
			questionsAskedOfWorld += work.elementCount
		}
		var foldsByRoot = [String: MockRootWorldAnswersFoldComparison]()
		var asksOfRoot = 0
		for await comparison in foldComparisons {
			foldsByRoot[comparison.root] = comparison
			asksOfRoot += comparison.root == "Root" ? 1 : 0
		}
		var answers: Answers?
		for await comparison in treeComparisons where comparison.root == "Root" {
			guard let fold = foldsByRoot[comparison.root] else { continue }
			answers = Answers(
				questionsAskedOfWorld: asksOfRoot == 0 ? 0 : questionsAskedOfWorld / asksOfRoot,
				sendableCapture: CaptureFinding(foldClears: fold.sendableCapture.foldClears, world: fold.sendableCapture.worldFinds),
				cycleLabel: Finding(foldClears: fold.cycleLabel.foldClears, world: fold.cycleLabel.worldFinds, tree: fold.cycleLabel.factsFind),
			)
		}
		return answers
	}

	/// Module `Feat`'s public mock `F`, which instantiates `api: any Api`, a hole: no type of `Feat` fulfills `Api`.
	private static let featHoldingHole = """
	@Instantiable(generateMock: .public)
	public struct F: Instantiable {
	    init(api: any Api) { self.api = api }
	    @Instantiated let api: any Api
	}
	"""

	/// `X`, and `Worker`, which receives an `Instantiator` of it.
	private static let leafAndWorker = """
	@Instantiable
	public struct X: Instantiable {
	    public init() {}
	}

	@Instantiable
	public struct Worker: Instantiable {
	    @Received let xBuilder: Instantiator<X>
	    public init(xBuilder: Instantiator<X>) { self.xBuilder = xBuilder }
	}
	"""

	/// The mock root `Root`, which instantiates `f: F` after each of `properties`.
	private static func root(holding properties: [String]) -> String {
		let all = properties + ["f: F"]
		return """
		@Instantiable(generateMock: true)
		public struct Root: Instantiable {
		\(all.map { "    @Instantiated let \($0)" }.joined(separator: "\n"))
		    public init(\(all.joined(separator: ", "))) {
		\(all.map { "        self.\($0.prefix { $0 != ":" }) = \($0.prefix { $0 != ":" })" }.joined(separator: "\n"))
		    }
		}
		"""
	}
}
