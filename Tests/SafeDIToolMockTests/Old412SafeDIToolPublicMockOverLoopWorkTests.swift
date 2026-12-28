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
struct Old412SafeDIToolPublicMockOverLoopWorkTests: ~Copyable {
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
	mutating func mock_findsLabelsReceivedInSharedLoopOncePerMockRoot_whenMockRootsAboveLoopGrow() async throws {
		// The loop's parameters are solved once for each mock root whose types hold it, and the loop's labels are read with
		// them: never once per route, and not twice per root. One hole per case of a public mock removes the solve.
		var workByRootCount = [Int: [Int: Int]]()
		for rootCount in [1, 2, 4] {
			workByRootCount[rootCount] = try await work(of: .findingLabelsReceivedInCycles, memberCounts: [4, 6], receivesMark: true, mockedRoots: .aboveEveryRing(count: rootCount))
		}
		#expect(workByRootCount == [1: [4: 8, 6: 11], 2: [4: 16, 6: 22], 4: [4: 32, 6: 44]])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_findsStepsToReenteringCallsOncePerBuild_whenLoopGrows() async throws {
		// The edges of each build of a member, told apart by the members above it, are read once, however many walks pass the
		// build: read again at each visit, they counted once per walk that passes it.
		let work = try await work(of: .findingSeamReentrySteps, memberCounts: [4, 6], receivesMark: true)
		#expect(work == [4: 61, 6: 181])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_refusesMock_whenFillOfAnotherMockBuildsLoopAgain() async {
		// `Menu`'s mock builds the loop of `Home` and `Feed`, and calls `Showcase`'s mock, whose `playerBuilder` `Player` fills,
		// which builds the loop again. The two loops hold the same properties and no call of one closes on the other. With a
		// type of the outer loop taken to stop the walk of the inner one, a place of the inner loop forgot a type its calls
		// close on, and the steps beneath it never ended, where the mock is refused now.
		var messages = [String]()
		do {
			_ = try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(
						name: "Library",
						packageName: "Package",
						swiftFileContent: [
							"""
							public protocol Screening {}
							""",
							"""
							public final class Engine {
							    public init() {}
							}
							""",
							"""
							@Instantiable
							public final class Home: Instantiable {
							    public init(menuBuilder: ErasedInstantiator<(), any Screening>, settingsBuilder: ErasedInstantiator<(), any Screening>, feed: Feed) {
							        self.menuBuilder = menuBuilder
							        self.settingsBuilder = settingsBuilder
							        self.feed = feed
							    }

							    @Instantiated(fulfilledByType: "Menu") let menuBuilder: ErasedInstantiator<(), any Screening>
							    @Instantiated(fulfilledByType: "Settings") let settingsBuilder: ErasedInstantiator<(), any Screening>
							    @Instantiated let feed: Feed
							}
							""",
							"""
							@Instantiable
							public final class Feed: Instantiable {
							    public init(engine: Engine, homeBuilder: Instantiator<Home>) {
							        self.engine = engine
							        self.homeBuilder = homeBuilder
							    }

							    @Instantiated let engine: Engine
							    @Instantiated let homeBuilder: Instantiator<Home>
							}
							""",
							"""
							@Instantiable(generateMock: .public)
							public struct Showcase: Instantiable {
							    public init(playerBuilder: SendableErasedInstantiator<(), any Sendable>) {
							        self.playerBuilder = playerBuilder
							    }

							    @Instantiated(fulfilledByType: "Player") let playerBuilder: SendableErasedInstantiator<(), any Sendable>
							}
							""",
						],
					),
					ModuleFixture(
						name: "Media",
						packageName: "Package",
						swiftFileContent: [
							"""
							import Library

							@Instantiable
							public actor Player: Instantiable {
							    public init(feedBuilder: SendableInstantiator<Feed>) {
							        self.feedBuilder = feedBuilder
							    }

							    @Instantiated let feedBuilder: SendableInstantiator<Feed>
							}
							""",
						],
						dependencies: ["Library"],
					),
					ModuleFixture(
						name: "App",
						packageName: "Package",
						swiftFileContent: [
							"""
							import Library

							@Instantiable
							public struct Settings: Screening, Instantiable {
							    public init(showcase: Showcase) {
							        self.showcase = showcase
							    }

							    @Instantiated let showcase: Showcase
							}
							""",
							"""
							import Library

							@Instantiable(generateMock: .public)
							public struct Menu: Screening, Instantiable, Sendable {
							    init(startBuilder: SendableInstantiator<Home>) {
							        self.startBuilder = startBuilder
							    }

							    @Instantiated let startBuilder: SendableInstantiator<Home>
							}
							""",
						],
						dependencies: ["Library", "Media"],
					),
				],
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		} catch {
			messages = "\(error)".components(separatedBy: "\n").compactMap { line in
				line.range(of: "error: ").map { String(line[$0.upperBound...]) }
			}
		}
		#expect(messages == ["SafeDI cannot yet generate code for `Menu`: mock built after records refused (publicMockCallFills). Please file an issue with this graph."])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Which types of a run have a public mock.
	private enum MockedRoots {
		/// The first member of each ring.
		case firstMemberOfEachRing
		/// `count` types that each hold the first member of every ring.
		case aboveEveryRing(count: Int)
	}

	/// The elements counted of `step` in a run over `ringCount` rings of each of `memberCounts` members.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func work(of step: GenerationWork.Step, memberCounts: [Int], receivesMark: Bool, ringCount: Int = 1, mockedRoots: MockedRoots = .firstMemberOfEachRing) async throws -> [Int: Int] {
		let rootsAboveRings: [String]
		let isFirstMemberMocked: Bool
		switch mockedRoots {
		case .firstMemberOfEachRing:
			rootsAboveRings = []
			isFirstMemberMocked = true
		case let .aboveEveryRing(count):
			rootsAboveRings = (0..<count).map { Self.root($0, aboveRingCount: ringCount) }
			isFirstMemberMocked = false
		}
		var workByMemberCount = [Int: Int]()
		for memberCount in memberCounts {
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: [Self.sharedDeclarations] + (0..<ringCount).map { Self.ring($0, memberCount: memberCount, receivesMark: receivesMark, isFirstMemberMocked: isFirstMemberMocked) } + rootsAboveRings,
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

	/// The type numbered `root`, with a public mock, that holds the first member of each of `ringCount` rings.
	private static func root(_ root: Int, aboveRingCount ringCount: Int) -> String {
		"""
		@Instantiable(generateMock: .public)
		public final class Root\(root): Instantiable {
		    public init(\((0..<ringCount).map { "ring\($0)Builder: Instantiator<Ring\($0)Member0>" }.joined(separator: ", "))) {
		\((0..<ringCount).map { "        self.ring\($0)Builder = ring\($0)Builder" }.joined(separator: "\n"))
		    }

		\((0..<ringCount).map { "    @Instantiated let ring\($0)Builder: Instantiator<Ring\($0)Member0>" }.joined(separator: "\n"))
		}
		"""
	}

	/// The ring numbered `ring`, of `memberCount` members, the first with a public mock where `isFirstMemberMocked`. With `receivesMark`, each also
	/// holds `mark`, which the first and every odd member instantiates and the others receive.
	private static func ring(_ ring: Int, memberCount: Int, receivesMark: Bool, isFirstMemberMocked: Bool) -> String {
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
			@Instantiable\(index == 0 && isFirstMemberMocked ? "(generateMock: .public)" : "")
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
