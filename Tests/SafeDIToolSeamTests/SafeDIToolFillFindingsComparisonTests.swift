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

/// Every root whose generator tree is built hands a test its fill findings from the tree and from its world
/// (`FillFindingsObservation`), before the tree's check throws, and `FillFindingsOracle` fails a test whose world answers
/// a kind otherwise than its tree reports it.
struct SafeDIToolFillFindingsComparisonTests: ~Copyable {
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
	mutating func generate_comparesFillFindingsOfMockRoot_whenItsTreeReportsOne() async {
		// `Live`, which fills `api` of `Home`'s public mock, receives `cache`, which the cycle of `Screen` and `Step`
		// declares again, so the mock of `Root` is rejected. Its comparison is made before the error is thrown.
		let comparisons = await fillFindingsComparisons(homeAttribute: "@Instantiable(generateMock: .public)", rootAttribute: "@Instantiable(generateMock: true)")
		// A run that read another module's stored plan and throws runs again computing it, so the root is compared once
		// per run.
		#expect(comparisons.filter { !$0.tree.isEmpty }.map(\.root) == ["mock of Root", "mock of Root"])
		#expect(comparisons.flatMap(\.tree).map(\.kindName) == ["declarationBoundOnCycleReentry", "declarationBoundOnCycleReentry"])
		#expect(comparisons.flatMap(\.facts) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_comparesFillFindingsOfProductionRoot_whenItsTreeReportsOne() async {
		// The same graph with `Home` a seam and `Root` a production root, whose tree fills the seam's hole.
		let comparisons = await fillFindingsComparisons(homeAttribute: "@Instantiable(generateDependencyTree: true)", rootAttribute: "@Instantiable(isRoot: true)")
		// A run that read another module's stored signature and throws runs again computing it, so the root is compared
		// once per run.
		#expect(comparisons.filter { !$0.tree.isEmpty }.map(\.root) == ["Root", "Root"])
		#expect(comparisons.flatMap(\.tree).map(\.kindName) == ["declarationBoundOnCycleReentry", "declarationBoundOnCycleReentry"])
		#expect(comparisons.flatMap(\.facts) == [])
	}

	@Test
	func issues_namesRoot_whenTreeReportsFindingOfAnsweredKindItsWorldLacks() {
		let finding = FillFindingsComparison.Finding(kindName: "fieldNotReadable", diagnostics: ["File.swift:1:1: error: unreadable"])
		let issues = FillFindingsOracle.issues(of: FillFindingsComparison(root: "Root", answeredKindNames: ["fieldNotReadable"], tree: [finding], facts: []))
		#expect(issues == ["""
		The world of Root answers other fill findings than its tree reports.
		tree:
		fieldNotReadable: File.swift:1:1: error: unreadable
		world:
		"""])
	}

	@Test
	func issues_isEmpty_whenWorldAnswersTreesFindingsOfTheKindsItAnswers() {
		let answered = FillFindingsComparison.Finding(kindName: "fieldNotReadable", diagnostics: ["File.swift:1:1: error: unreadable"])
		let unanswered = FillFindingsComparison.Finding(kindName: "closesCycleInSeamTree", diagnostics: ["File.swift:2:1: error: cycle"])
		#expect(FillFindingsOracle.issues(of: FillFindingsComparison(root: "Root", answeredKindNames: ["fieldNotReadable"], tree: [unanswered, answered], facts: [answered])) == [])
	}

	@Test
	func issues_namesKind_whenWorldReportsFindingOfKindItDoesNotAnswer() {
		let finding = FillFindingsComparison.Finding(kindName: "closesCycleInSeamTree", diagnostics: ["File.swift:2:1: error: cycle"])
		let issues = FillFindingsOracle.issues(of: FillFindingsComparison(root: "Root", answeredKindNames: [], tree: [finding], facts: [finding]))
		#expect(issues == ["The world of Root reports fill findings of kinds it does not answer: [\"closesCycleInSeamTree\"]"])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The comparisons of the run of module `App`, which throws, over a graph whose fill of `Home`'s hole reads a value a
	/// cycle of `Home`'s tree declares again.
	private mutating func fillFindingsComparisons(homeAttribute: String, rootAttribute: String) async -> [FillFindingsComparison] {
		let modules = [
			ModuleFixture(name: "Core", packageName: "Shop", swiftFileContentByFilePath: ["Core.swift": """
			public protocol Api {}

			@Instantiable
			public final class Cache: Instantiable {
			    public init() {}
			}
			"""]),
			ModuleFixture(name: "Feat", packageName: "Shop", swiftFileContentByFilePath: ["Feat.swift": """
			import Core

			\(homeAttribute)
			public final class Home: Instantiable {
			    init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}

			@Instantiable
			public final class Screen: Instantiable {
			    init(cache: Cache, stepBuilder: Instantiator<Step>) {
			        self.cache = cache
			        self.stepBuilder = stepBuilder
			    }

			    @Instantiated let cache: Cache
			    @Instantiated let stepBuilder: Instantiator<Step>
			}

			@Instantiable
			public final class Step: Instantiable {
			    init(api: any Api, screenBuilder: Instantiator<Screen>) {
			        self.api = api
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated let api: any Api
			    @Instantiated let screenBuilder: Instantiator<Screen>
			}
			"""], dependencies: ["Core"]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: ["Live.swift": """
			import Core
			import Feat

			@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
			public final class Live: Instantiable, Api {
			    public init(cache: Cache) {
			        self.cache = cache
			    }

			    @Received let cache: Cache
			}

			\(rootAttribute)
			public final class Root: Instantiable {
			    init(home: Home) {
			        self.home = home
			    }

			    @Instantiated let home: Home
			}
			"""], dependencies: ["Core", "Feat"]),
		]
		let (stream, continuation) = AsyncStream.makeStream(of: FillFindingsComparison.self)
		await #expect(throws: (any Error).self) {
			try await FillFindingsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
			}
		}
		continuation.finish()
		var comparisons = [FillFindingsComparison]()
		for await comparison in stream {
			comparisons.append(comparison)
		}
		return comparisons
	}
}
