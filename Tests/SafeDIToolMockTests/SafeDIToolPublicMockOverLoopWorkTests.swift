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

/// The work of generating a public mock whose tree holds a dependency loop: `Member0` to `Member<n - 1>`, each of which
/// holds an `Instantiator` of the next two, so the routes through the ring grow by a factor with each member while its
/// declarations grow by three. Each member also instantiates an `Engine` no type of the module fulfills, so each is a
/// place of the mock's builder.
struct SafeDIToolPublicMockOverLoopWorkTests: ~Copyable {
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
	mutating func mock_walksNoCycleFunctionBody_whenNoLoopMemberReceivesLabelLoopDeclares() async throws {
		// No function the loop closes on can take a parameter, so no place of one is kept apart, however many routes lead to
		// it. Walked, the places counted one per route.
		let work = try await work(of: .walkingCycleFunctionBodies, memberCounts: [4, 6, 8], receivesMark: false)
		#expect(work == [4: 0, 6: 0, 8: 0])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_walksEachCycleFunctionBodyOnce_whenLoopMemberReceivesLabelLoopDeclares() async throws {
		// Every other member receives `mark`, which the members between declare again, so the loop's functions are solved for
		// their parameters: once for the mock root. Solved apart for the root's builders and for the places they are read in,
		// each count doubled. That the count follows the routes is known growth, which one hole per case of a public mock removes.
		let work = try await work(of: .walkingCycleFunctionBodies, memberCounts: [4, 6, 8], receivesMark: true)
		#expect(work == [4: 116, 6: 419, 8: 1_352])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_shapesBuildersOnce_whenNoParameterHasBuildersLabel() async throws {
		// Four names the builders are claimed apart from are taken each time the builders are shaped: shaped again with
		// nothing to name them apart from, the count was 25.
		let work = try await work(of: .namingSeamBuilders, memberCounts: [4], receivesMark: false)
		#expect(work == [4: 21])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_findsLabelsReceivedInLoopsInLineWithTypesAndMockRoots_whenLoopsGrow() async throws {
		// Each declaration on a mock root's loop is read once, with the labels its subtree receives, whatever the routes.
		var workByRootCount = [Int: [Int: Int]]()
		for rootCount in [1, 2, 4] {
			workByRootCount[rootCount] = try await work(of: .findingLabelsReceivedInCycles, memberCounts: [4, 6, 8], receivesMark: true, rootCount: rootCount)
		}
		#expect(workByRootCount == [1: [4: 8, 6: 11, 8: 14], 2: [4: 16, 6: 22, 8: 28], 4: [4: 32, 6: 44, 8: 56]])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_findsLabelsReceivedInSharedLoopOncePerMockRoot_whenMockRootsAboveLoopGrow() async throws {
		// The loop's parameters are solved once for each mock root whose types hold it, and the loop's labels are read with
		// them: never once per route, and not twice per root. One hole per case of a public mock removes the solve.
		var workByRootCount = [Int: [Int: Int]]()
		for rootCount in [1, 2, 4] {
			workByRootCount[rootCount] = try await work(of: .findingLabelsReceivedInCycles, memberCounts: [4, 6], receivesMark: true, rootCountAboveOneRing: rootCount)
		}
		#expect(workByRootCount == [1: [4: 8, 6: 11], 2: [4: 16, 6: 22], 4: [4: 32, 6: 44]])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_walksCycleFunctionBodies_whenOnlyFillThatCalledMockBindsReceivesLabelLoopDeclares() async throws {
		// `Root`'s mock calls `Feed`'s public mock of `Screen`, whose `service` `DefaultService` fills. Beneath the fill are two
		// loops, of `First` with `Second` and with `Third`, which both declare `tag`, and `First` calls the mock again, whose
		// fill receives `tag`. That call enters the fill it is beneath again, so no type of the loops has `tag` among what its
		// subtree receives, yet a body of a loop reads it, so the bodies are walked.
		let workTotals = GenerationWorkTotals()
		_ = try await GenerationWork.$observer.withValue(workTotals.observer) {
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(
						name: "Feed",
						packageName: "Feed",
						swiftFileContent: [
							"""
							public protocol Service {}
							""",
							"""
							@Instantiable(generateMock: .public)
							public final class Screen: Instantiable {
							    init(service: Service) {
							        self.service = service
							    }

							    @Instantiated let service: Service
							}
							""",
						],
					),
					ModuleFixture(
						name: "App",
						packageName: "App",
						swiftFileContent: [
							"""
							import Feed

							@Instantiable(generateMock: true)
							public final class Root: Instantiable {
							    public init(tag: Tag, screen: Screen) {
							        self.tag = tag
							        self.screen = screen
							    }

							    @Instantiated let tag: Tag
							    @Instantiated let screen: Screen
							}
							""",
							"""
							@Instantiable
							public final class Tag: Instantiable {
							    public init() {}
							}
							""",
							"""
							import Feed

							@Instantiable(fulfillingAdditionalTypes: [Service.self])
							public final class DefaultService: Service, Instantiable {
							    public init(first: First, secondBuilder: Instantiator<Second>, renamedTag: Tag?) {
							        self.first = first
							        self.secondBuilder = secondBuilder
							        self.renamedTag = renamedTag
							    }

							    @Instantiated let first: First
							    @Instantiated let secondBuilder: Instantiator<Second>
							    @Received(fulfilledByDependencyNamed: "tag", ofType: Tag.self, onlyIfAvailable: true) let renamedTag: Tag?
							}
							""",
							"""
							import Feed

							@Instantiable
							public final class First: Instantiable {
							    public init(thirdBuilder: Instantiator<Third>, secondBuilder: Instantiator<Second>, screenBuilder: Instantiator<Screen>) {
							        self.thirdBuilder = thirdBuilder
							        self.secondBuilder = secondBuilder
							        self.screenBuilder = screenBuilder
							    }

							    @Instantiated let thirdBuilder: Instantiator<Third>
							    @Instantiated let secondBuilder: Instantiator<Second>
							    @Instantiated let screenBuilder: Instantiator<Screen>
							}
							""",
							"""
							@Instantiable
							public final class Second: Instantiable {
							    public init(first: First, tag: Tag) {
							        self.first = first
							        self.tag = tag
							    }

							    @Instantiated let first: First
							    @Instantiated let tag: Tag
							}
							""",
							"""
							@Instantiable
							public final class Third: Instantiable {
							    public init(first: First, tag: Tag) {
							        self.first = first
							        self.tag = tag
							    }

							    @Instantiated let first: First
							    @Instantiated let tag: Tag
							}
							""",
						],
						dependencies: ["Feed"],
					),
				],
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(workTotals.recorded.filter { $0.step == .walkingCycleFunctionBodies }.map(\.elementCount).reduce(0, +) == 34)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The elements counted of `step` in a run over `rootCount` rings of each of `memberCounts` members, the first of each with
	/// a public mock, or over one ring that `rootCountAboveOneRing` types with a public mock each hold.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func work(of step: GenerationWork.Step, memberCounts: [Int], receivesMark: Bool, rootCount: Int = 1, rootCountAboveOneRing: Int? = nil) async throws -> [Int: Int] {
		var workByMemberCount = [Int: Int]()
		for memberCount in memberCounts {
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: [Self.sharedDeclarations] + (0..<rootCount).map { Self.ring($0, memberCount: memberCount, receivesMark: receivesMark, isMocked: rootCountAboveOneRing == nil) } + (0..<(rootCountAboveOneRing ?? 0)).map(Self.rootAboveRing),
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					// Only the counted work is checked.
					skipCompileVerification: true,
				)
			}
			workByMemberCount[memberCount] = workTotals.recorded.filter { $0.step == step }.map(\.elementCount).reduce(0, +)
		}
		return workByMemberCount
	}

	private static let sharedDeclarations = """
	public final class Engine {
	    public init() {}
	}

	@Instantiable
	public final class Mark: Instantiable {
	    public init() {}
	}
	"""

	/// The type numbered `root`, with a public mock, that holds the first member of the ring numbered 0.
	private static func rootAboveRing(_ root: Int) -> String {
		"""
		@Instantiable(generateMock: .public)
		public final class Root\(root): Instantiable {
		    public init(memberBuilder: Instantiator<Ring0Member0>) {
		        self.memberBuilder = memberBuilder
		    }

		    @Instantiated let memberBuilder: Instantiator<Ring0Member0>
		}
		"""
	}

	/// The ring numbered `ring`, of `memberCount` members, the first with a public mock where `isMocked`. With `receivesMark`, each also
	/// holds `mark`, which the first and every odd member instantiates and the others receive.
	private static func ring(_ ring: Int, memberCount: Int, receivesMark: Bool, isMocked: Bool) -> String {
		var source = ""
		for index in 0..<memberCount {
			var properties = [(attribute: "@Instantiated", label: "engine", type: "Engine")]
			if receivesMark {
				properties.append((attribute: index == 0 || index % 2 == 1 ? "@Instantiated" : "@Received", label: "mark", type: "Mark"))
			}
			for offset in 1...2 {
				let next = (index + offset) % memberCount
				properties.append((attribute: "@Instantiated", label: "member\(next)Builder", type: "Instantiator<Ring\(ring)Member\(next)>"))
			}
			source += """
			@Instantiable\(index == 0 && isMocked ? "(generateMock: .public)" : "")
			public final class Ring\(ring)Member\(index): Instantiable {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(properties.map { "    \($0.attribute) let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}


			"""
		}
		return source
	}
}
