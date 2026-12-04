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

/// The module's fold of what mock roots' worlds cannot answer yes to (`TypeFactsWorldAnswersFold`) clears a question
/// without the root's world only where the world answers no to it, which the executors' oracle
/// (`MockRootTreeChecksOracle`) checks on every test graph. These tests pin which questions it clears for the shapes it
/// decides by, and that it folds each declaration once for the module.
struct SafeDIToolMockWorldAnswersFoldTests: ~Copyable {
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
	mutating func mock_clearsBothQuestions_whenSendableFunctionReadsNoWrapperFromAbove() async throws {
		// The worker built in a `@Sendable` function receives a `Sendable` value its root builds, which is no wrapper.
		let clearances = try await clearanceByRoot(of: [
			"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(clock: Clock, workerBuilder: SendableInstantiator<Worker>) {
			        self.clock = clock
			        self.workerBuilder = workerBuilder
			    }

			    @Instantiated let clock: Clock
			    @Instantiated let workerBuilder: SendableInstantiator<Worker>
			}
			""",
			Self.worker(receiving: "clock: Clock"),
			Self.leaf(named: "Clock", conformingToSendable: true),
		])
		#expect(clearances == ["Screen": Clearance(sendableCapture: (foldClears: true, worldFinds: false), cycleLabel: (foldClears: true, worldFinds: false))])
	}

	@Test
	mutating func mock_leavesSendableCaptureOpen_whenSendableFunctionReadsInstantiatorItsRootBuilds() async throws {
		// The worker built in a `@Sendable` function receives an `Instantiator`, which is not `Sendable`, from its root: the
		// fold cannot tell that the world finds the capture without the world, which does.
		let clearances = try await clearanceByRoot(of: [
			"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(clockBuilder: Instantiator<Clock>, workerBuilder: SendableInstantiator<Worker>) {
			        self.clockBuilder = clockBuilder
			        self.workerBuilder = workerBuilder
			    }

			    @Instantiated let clockBuilder: Instantiator<Clock>
			    @Instantiated let workerBuilder: SendableInstantiator<Worker>
			}
			""",
			Self.worker(receiving: "clockBuilder: Instantiator<Clock>"),
			Self.leaf(named: "Clock"),
		], expectsError: true)
		#expect(clearances == ["Screen": Clearance(sendableCapture: (foldClears: false, worldFinds: true), cycleLabel: (foldClears: true, worldFinds: false))])
	}

	@Test
	mutating func mock_clearsSendableCapture_whenSendableFunctionReadsOnlyIfAvailableWrapperStillBeingBuilt() async throws {
		// The worker built in a `@Sendable` function inside `Helper`'s tree receives, only if available, the
		// `LazilyInstantiated<Helper>` its root is building around it, which it is passed `nil`: no capture, which the tree
		// confirms by generating. The world's scan does not see that the wrapper is being built and finds one; the fold, which
		// does, clears it. A label received while it is being built leaves the cycle-label question open, as the world does.
		let clearances = try await clearanceByRoot(of: [
			"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(helper: LazilyInstantiated<Helper>) {
			        self.helper = helper
			    }

			    @Instantiated let helper: LazilyInstantiated<Helper>
			}
			""",
			"""
			@Instantiable
			public final class Helper: Instantiable {
			    public init(workerBuilder: SendableInstantiator<Worker>) {
			        self.workerBuilder = workerBuilder
			    }

			    @Instantiated let workerBuilder: SendableInstantiator<Worker>
			}
			""",
			"""
			@Instantiable
			public final class Worker: Instantiable {
			    public init(helper: LazilyInstantiated<Helper>?) {
			        self.helper = helper
			    }

			    @Received(onlyIfAvailable: true) let helper: LazilyInstantiated<Helper>?
			}
			""",
		])
		#expect(clearances == ["Screen": Clearance(sendableCapture: (foldClears: true, worldFinds: true), cycleLabel: (foldClears: false, worldFinds: false))])
	}

	@Test
	mutating func mock_clearsSendableCapture_whenSendableFunctionReadsSendableWrapperBesideOtherKindItsRootBinds() async throws {
		// The mock binds both wrapper kinds of `clock` at its root; the worker built in a `@Sendable` function reads the
		// `SendableLazilyInstantiated`, which the root declares beside the `LazilyInstantiated` the reader reads: no capture.
		// `clock` is received in two forms, so the world answers yes to the cycle-label question and the fold leaves it open.
		let clearances = try await clearanceByRoot(of: [
			"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(reader: Reader, workerBuilder: SendableInstantiator<Worker>) {
			        self.reader = reader
			        self.workerBuilder = workerBuilder
			    }

			    @Instantiated let reader: Reader
			    @Instantiated let workerBuilder: SendableInstantiator<Worker>
			}
			""",
			"""
			@Instantiable
			public final class Reader: Instantiable {
			    public init(clock: LazilyInstantiated<Clock>) {
			        self.clock = clock
			    }

			    @Received let clock: LazilyInstantiated<Clock>
			}
			""",
			Self.worker(receiving: "clock: SendableLazilyInstantiated<Clock>"),
			Self.leaf(named: "Clock", conformingToSendable: true),
		])
		#expect(clearances == ["Screen": Clearance(sendableCapture: (foldClears: true, worldFinds: false), cycleLabel: (foldClears: false, worldFinds: true))])
	}

	@Test
	mutating func mock_leavesCycleLabelOpen_whenWorldHoldsCycle() async throws {
		// `A` builds `B` lazily, which builds `A` again: a declaration on a cycle, of which the world answers, here no.
		let clearances = try await clearanceByRoot(of: [
			"""
			@Instantiable(generateMock: true)
			public final class A: Instantiable {
			    public init(bBuilder: Instantiator<B>) {
			        self.bBuilder = bBuilder
			    }

			    @Instantiated let bBuilder: Instantiator<B>
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Instantiated let aBuilder: Instantiator<A>
			}
			""",
		])
		#expect(clearances == ["A": Clearance(sendableCapture: (foldClears: true, worldFinds: false), cycleLabel: (foldClears: false, worldFinds: false))])
	}

	@Test
	mutating func mock_foldsEachDeclarationOnce_whenTwoMockRootsReachChainThatGrows() async throws {
		// `Root` and `Other` each build `Link0`, which builds a chain of `length` links: the fold opens each link once, for
		// the first root that asks, and the second finds them folded, so the work grows with the chain.
		var opened = [Int]()
		for length in [4, 8, 16] {
			var fixture = [Self.chainHead(named: "Root"), Self.chainHead(named: "Other")]
			for index in 0..<length {
				let child = index + 1 < length ? "@Instantiated let link\(index + 1): Link\(index + 1)" : ""
				fixture.append("""
				@Instantiable
				public final class Link\(index): Instantiable {
				    public init(\(index + 1 < length ? "link\(index + 1): Link\(index + 1)" : "")) {\(index + 1 < length ? "\n        self.link\(index + 1) = link\(index + 1)" : "")
				    }

				    \(child)
				}
				""")
			}
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			}
			continuation.finish()
			var count = 0
			for await work in stream where work.step == .foldingMockRootWorldAnswers {
				count += work.elementCount
			}
			opened.append(count)
		}
		#expect(opened == [4, 8, 16])
	}

	@Test
	mutating func mock_foldsEachRingMemberAtMostTwice_whenMockRootBuildsRingOfScreensReceivingDistinctLabels() async throws {
		// `Root` builds `service<i>` for each of `length` screens and an `Instantiator` of `Screen0`; screen `i` receives
		// `service<i>` and holds an `Instantiator` of the next screen, the last one's of the first. The ring is one
		// component, whose members' reads travel around it: each member is folded once, and again once what it builds grew.
		// The first lap leaves `Screen1` and `Screen0` reading every label; `Screen0`'s growth refolds the screen that builds
		// it and so on back around the ring down to `Screen1`, which finds nothing new: each service's one fold, and two per
		// screen but `Screen0`, growing with the ring.
		var folds = [Int]()
		for length in [8, 16, 32] {
			let services = (0..<length).map { "@Instantiated let service\($0): Service\($0)" }
			var fixture = ["""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(\((0..<length).map { "service\($0): Service\($0)" }.joined(separator: ", ")), screen0Builder: Instantiator<Screen0>) {
			        \((0..<length).map { "self.service\($0) = service\($0)" }.joined(separator: "\n        "))
			        self.screen0Builder = screen0Builder
			    }

			    \(services.joined(separator: "\n    "))
			    @Instantiated let screen0Builder: Instantiator<Screen0>
			}
			"""]
			for index in 0..<length {
				let next = (index + 1) % length
				fixture.append("""
				@Instantiable
				public final class Screen\(index): Instantiable {
				    public init(service\(index): Service\(index), screen\(next)Builder: Instantiator<Screen\(next)>) {
				        self.service\(index) = service\(index)
				        self.screen\(next)Builder = screen\(next)Builder
				    }

				    @Received let service\(index): Service\(index)
				    @Instantiated let screen\(next)Builder: Instantiator<Screen\(next)>
				}
				""")
				fixture.append(Self.leaf(named: "Service\(index)"))
			}
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			}
			continuation.finish()
			var count = 0
			for await work in stream where work.step == .foldingMockRootWorldAnswers {
				count += work.elementCount
			}
			folds.append(count)
		}
		#expect(folds == [23, 47, 95])
	}

	// MARK: Private

	private struct Clearance: Equatable {
		let sendableCapture: (foldClears: Bool, worldFinds: Bool?)
		let cycleLabel: (foldClears: Bool, worldFinds: Bool?)

		static func == (lhs: Self, rhs: Self) -> Bool {
			lhs.sendableCapture == rhs.sendableCapture && lhs.cycleLabel == rhs.cycleLabel
		}
	}

	private var filesToDelete: [URL]

	/// What the fold clears of each mock root and what its world finds, by mocked type, the last time the root's world is
	/// asked in a run over `swiftFileContent`, which reports an error exactly where `expectsError`.
	private mutating func clearanceByRoot(of swiftFileContent: [String], expectsError: Bool = false) async throws -> [String: Clearance] {
		let (comparisons, continuation) = AsyncStream.makeStream(of: MockRootWorldAnswersFoldComparison.self)
		await MockRootTreeChecksObservation.$comparesFold.withValue(TaskLocalFunction { continuation.yield($0) }) {
			do {
				_ = try await executeSafeDIToolTest(swiftFileContent: swiftFileContent, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
				#expect(!expectsError)
			} catch {
				// The tree reports the capture it finds as the error.
				#expect(expectsError, "\(error)")
			}
		}
		continuation.finish()
		var clearances = [String: Clearance]()
		for await comparison in comparisons {
			clearances[comparison.root] = Clearance(sendableCapture: comparison.sendableCapture, cycleLabel: (foldClears: comparison.cycleLabel.foldClears, worldFinds: comparison.cycleLabel.worldFinds))
		}
		return clearances
	}

	private static func worker(receiving property: String) -> String {
		let label = String(property.prefix { $0 != ":" })
		return """
		@Instantiable
		public final class Worker: Instantiable {
		    public init(\(property)) {
		        self.\(label) = \(label)
		    }

		    @Received let \(property)
		}
		"""
	}

	private static func leaf(named name: String, conformingToSendable: Bool = false) -> String {
		"""
		@Instantiable
		public final class \(name): Instantiable\(conformingToSendable ? ", Sendable" : "") {
		    public init() {}
		}
		"""
	}

	private static func chainHead(named name: String) -> String {
		"""
		@Instantiable(generateMock: true)
		public final class \(name): Instantiable {
		    public init(link0: Link0) {
		        self.link0 = link0
		    }

		    @Instantiated let link0: Link0
		}
		"""
	}
}
