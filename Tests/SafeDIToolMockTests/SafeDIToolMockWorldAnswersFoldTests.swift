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
			clearances[comparison.root] = Clearance(sendableCapture: comparison.sendableCapture, cycleLabel: comparison.cycleLabel)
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
