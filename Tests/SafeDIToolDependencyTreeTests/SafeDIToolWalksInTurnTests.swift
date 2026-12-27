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

/// A run that generates a module's trees and its mocks does both at once, except that the mocks’ walk of every route starts
/// once the trees’ has ended, and what the trees judge right after it (`EndOfTreesWalk`). These tests run `generate` as the tool does, without the comparison that
/// makes the walk run on every graph.
struct SafeDIToolWalksInTurnTests: ~Copyable {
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
	mutating func generate_startsWalkOfMocksRoutesOnceWalkOfTreesRoutesEnded_whenFoldSendsBothToWalk() async throws {
		// The trees' walk is held at its start for longer than the mocks need to reach their own.
		let run = try await run(Self.loopWalkedInTreesAndMocks, holdingTreesWalkFor: 0.5)

		#expect(run.error == nil)
		// The last walk is of `Root`'s mock once its tree is promoted, which only the mocks have.
		#expect(run.walks == [
			.startedWalkOfEveryRoute(ofMocks: false),
			.endedWalkOfEveryRoute(ofMocks: false),
			.startedWalkOfEveryRoute(ofMocks: true),
			.endedWalkOfEveryRoute(ofMocks: true),
			.startedWalkOfEveryRoute(ofMocks: true),
			.endedWalkOfEveryRoute(ofMocks: true),
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_startsWalkOfMocksRoutesOnceWalkOfTreesRoutesEnded_whenMockFillsPlaceOfPublicMockItCalls() async throws {
		// The trees a mock builds inline, with what fills the place of the public mock it calls, have a walk of their own. `App`
		// can’t call `Frame`'s initializer, so its mock calls `Frame`'s.
		let library = ModuleFixture(name: "Library", packageName: "Library", swiftFileContent: [
			"public protocol Content: AnyObject {}",
			"""
			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Frame: Instantiable {
			    init(content: any Content) {
			        self.content = content
			    }

			    @Instantiated let content: any Content
			}
			""",
		])
		let app = ModuleFixture(name: "App", packageName: "App", swiftFileContent: (Self.loopWalkedInTreesAndMocks + [
			Self.mocked(seamFixtureType(named: "Wall", isFinalClass: true, declarations: ["@Instantiated let frame: Frame"])),
			"""
			@Instantiable(fulfillingAdditionalTypes: [Content.self])
			public final class Picture: Instantiable, Content {
			    public init() {}
			}
			""",
		]).map { "import Library\n\n\($0)" }, dependencies: ["Library"])

		let walks = try await walks(holdingTreesWalkFor: 0.5) { filesToDelete in
			_ = try await executeSafeDIToolMultiModuleTest(modules: [library, app], integration: .moduleInfo, filesToDelete: &filesToDelete)
		}

		// The mocks' last two walks are the ones a module without such a call has.
		#expect(walks == [
			.startedWalkOfEveryRoute(ofMocks: false),
			.endedWalkOfEveryRoute(ofMocks: false),
			.startedWalkOfEveryRoute(ofMocks: true),
			.endedWalkOfEveryRoute(ofMocks: true),
			.startedWalkOfEveryRoute(ofMocks: true),
			.endedWalkOfEveryRoute(ofMocks: true),
			.startedWalkOfEveryRoute(ofMocks: true),
			.endedWalkOfEveryRoute(ofMocks: true),
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_startsWalkOfMocksRoutesOnceLabelsOfLibrarysLoopsAreJudged_whenAppFillsPlaceOfLibraryType() async throws {
		// `Reader` receives `tag` lazily and `LiveApi`, which fills `Hub`'s place, as a value, so the trees judge whether one
		// parameter can hand on both.
		let library = ModuleFixture(name: "Library", packageName: "Library", swiftFileContent: [
			"public protocol Api {}",
			seamFixtureType(named: "Tag", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Reader", declarations: ["@Received public let tag: LazilyInstantiated<Tag>"]),
			seamFixtureType(named: "Page", declarations: ["@Instantiated public let reader: Reader", "@Instantiated public let api: any Api"]),
			seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let tag: LazilyInstantiated<Tag>", "@Instantiated public let pageBuilder: Instantiator<Page>"]),
		])
		let app = ModuleFixture(name: "App", packageName: "App", swiftFileContent: (Self.loopWalkedInTreesAndMocks + [
			seamFixtureType(named: "Lobby", isRoot: true, declarations: ["@Instantiated public let hub: Hub"]),
			"""
			@Instantiable(fulfillingAdditionalTypes: [Api.self])
			public final class LiveApi: Instantiable, Api {
			    public init(tag: Tag?) {
			        self.tag = tag
			    }

			    @Received(onlyIfAvailable: true) let tag: Tag?
			}
			""",
		]).map { "import Library\n\n\($0)" }, dependencies: ["Library"])
		let (stream, continuation) = AsyncStream.makeStream(of: String.self)

		try await GenerationLayerObservation.$observer.withValue(TaskLocalFunction { _, layer in
			if case let .walkOfForeignSeam(type, _) = layer {
				// Held for longer than the mocks need to reach their walk.
				Thread.sleep(forTimeInterval: 0.5)
				continuation.yield("labels of \(type.asSource) judged")
			}
		}) {
			try await FulfillmentFoldChecks.$comparesFoldWithWalk.withValue(false) {
				try await ValidationWalkObservation.$observer.withValue(TaskLocalFunction { observation in
					if case let .startedWalkOfEveryRoute(ofMocks) = observation {
						continuation.yield(ofMocks ? "mocks walked" : "trees walked")
					}
				}) {
					_ = try await executeSafeDIToolMultiModuleTest(modules: [library, app], integration: .moduleInfo, filesToDelete: &filesToDelete)
				}
			}
		}

		continuation.finish()
		var steps = [String]()
		for await step in stream {
			steps.append(step)
		}
		#expect(steps == ["trees walked", "labels of Hub judged", "mocks walked", "mocks walked"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsErrorOfTrees_whicheverOfTreesAndMocksIsReadyFirst_whenBothHoldFault() async throws {
		let fixture = Self.loopWalkedInTreesAndMocks + [
			// Only the trees hold this fault: a mock takes what nothing above it provides.
			seamFixtureType(named: "Broken", isRoot: true, declarations: ["@Instantiated let reader: Reader"]),
			seamFixtureType(named: "Reader", declarations: ["@Received let missing: Missing"]),
			seamFixtureType(named: "Missing", declarations: []),
			// Only the mocks hold this one: no root reaches the cycle.
		] + Self.mockedCycleOfValues
		for runNumber in 0..<20 {
			// In every second run the mocks are ready for their walk long before the trees' has ended.
			let run = try await run(fixture, holdingTreesWalkFor: runNumber.isMultiple(of: 2) ? 0 : 0.1)

			#expect(run.error == """
			Reader.swift:7:5: error: @Received property `missing: Missing` is not @Instantiated or @Forwarded in chain: Broken -> Reader. Declare `@Instantiated let missing: Missing` on `Broken` or on another type in the chain to fix.
			""", "run \(runNumber)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsErrorOfMocks_whenOnlyMocksHoldFault() async throws {
		let run = try await run(Self.loopWalkedInTreesAndMocks + Self.mockedCycleOfValues, holdingTreesWalkFor: 0)

		#expect(run.error == """
		Lamp.swift:7:5: error: Dependency cycle: `Shade` -> `Lamp` -> `Shade`. SafeDI accepts a dependency cycle when one of the dependencies that instantiate along it is an @Instantiated instantiator, such as an `Instantiator` or `ErasedInstantiator`, which builds its type each time it is called. Change one of `shade: Shade`, `lamp: Lamp` to an instantiator.
		Shade.swift:1:1: note: `Shade` is part of the cycle
		Lamp.swift:1:1: note: `Lamp` is part of the cycle
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The walks of every route a run started and ended, in order, and its error.
	private struct Run {
		let walks: [ValidationWalkObservation]
		let error: String?
	}

	/// A loop the fold sends to the walk in the trees and in the mocks, and which each walk accepts: `Detail` builds `Panel`
	/// under the label `Panel` itself receives, and `Screen` builds `Panel` under another label.
	private static let loopWalkedInTreesAndMocks = [
		mocked(seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>", "@Instantiated let screenBuilder: Instantiator<Screen>"])),
		seamFixtureType(named: "Panel", isFinalClass: true, declarations: ["@Received let panelBuilder: Instantiator<Panel>", "@Instantiated let screenBuilder: Instantiator<Screen>"]),
		mocked(seamFixtureType(named: "Screen", isFinalClass: true, declarations: ["@Instantiated let sidePanelBuilder: Instantiator<Panel>", "@Instantiated let detailBuilder: Instantiator<Detail>"])),
		seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"]),
	]

	/// A type with a mock that a cycle of values builds, which no root reaches.
	private static let mockedCycleOfValues = [
		mocked(seamFixtureType(named: "Lamp", isFinalClass: true, declarations: ["@Instantiated let shade: Shade"])),
		seamFixtureType(named: "Shade", isFinalClass: true, declarations: ["@Instantiated let lamp: Lamp"]),
	]

	/// `type`, a declaration `seamFixtureType` wrote, with a mock.
	private static func mocked(_ type: String) -> String {
		type
			.replacingOccurrences(of: "@Instantiable(isRoot: true)", with: "@Instantiable(isRoot: true, generateMock: true)")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n")
	}

	/// Runs `generate` over `fixture`, with the trees' walk of every route held at its start for `treesWalkHold` seconds.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func run(_ fixture: [String], holdingTreesWalkFor treesWalkHold: TimeInterval) async throws -> Run {
		var error: String?
		let walks = try await walks(holdingTreesWalkFor: treesWalkHold) { filesToDelete in
			do {
				_ = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			} catch let toolError as SafeDIToolTestError {
				// Each diagnostic's location without its fixture's directory, which every run names anew.
				error = toolError.description.split(separator: "\n", omittingEmptySubsequences: false).map { line in
					if let swiftRange = line.range(of: ".swift:"), let slash = line[..<swiftRange.lowerBound].lastIndex(of: "/") {
						String(line[line.index(after: slash)...])
					} else {
						String(line)
					}
				}.joined(separator: "\n")
			}
		}
		return Run(walks: walks, error: error)
	}

	/// The walks of every route that `generate` starts and ends, in order, with the trees' held at its start for
	/// `treesWalkHold` seconds.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func walks(holdingTreesWalkFor treesWalkHold: TimeInterval, during generate: (inout [URL]) async throws -> Void) async throws -> [ValidationWalkObservation] {
		let (stream, continuation) = AsyncStream.makeStream(of: ValidationWalkObservation.self)
		let observer = TaskLocalFunction<@Sendable (ValidationWalkObservation) -> Void> { observation in
			switch observation {
			case let .startedWalkOfEveryRoute(ofMocks):
				continuation.yield(observation)
				if !ofMocks {
					Thread.sleep(forTimeInterval: treesWalkHold)
				}
			case .endedWalkOfEveryRoute:
				continuation.yield(observation)
			case .validatedScope, .skippedCleanSubtree, .collectedReceivedPropertiesOfScope, .keyedSubtree:
				break
			}
		}
		try await FulfillmentFoldChecks.$comparesFoldWithWalk.withValue(false) {
			try await ValidationWalkObservation.$observer.withValue(observer) {
				try await generate(&filesToDelete)
			}
		}
		continuation.finish()
		var walks = [ValidationWalkObservation]()
		for await walk in stream {
			walks.append(walk)
		}
		return walks
	}
}
