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

/// The judgements a body's calls need beyond the nearest declaration of each label (`VariantAnswers`): which member of a
/// loop of builders a call makes again.
struct SafeDIToolVariantAnswersTests: ~Copyable {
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
	mutating func generate_passesLoopMemberMadeAgainAtCall_whenScopeBuildsItAfterCallOfLoopMate() async throws {
		// `Flow` builds `screenBuilder` before `peerBuilder`, its loop mate, which `Screen`’s body takes as a parameter:
		// `Flow`’s call cannot read a declaration it has not made, so it passes the wrapper made again.
		let calls = try await calls(of:
			"""
			@Instantiable(isRoot: true) public final class Root: Instantiable {
			    @Instantiated let flowBuilder: Instantiator<Flow>
			    public init(flowBuilder: Instantiator<Flow>) { self.flowBuilder = flowBuilder }
			}

			@Instantiable public final class Screen: Instantiable {
			    @Received(onlyIfAvailable: true) let peerBuilder: Instantiator<Peer>?
			    @Instantiated let flowBuilder: Instantiator<Flow>
			    public init(peerBuilder: Instantiator<Peer>?, flowBuilder: Instantiator<Flow>) { self.peerBuilder = peerBuilder; self.flowBuilder = flowBuilder }
			}

			@Instantiable public final class Flow: Instantiable {
			    @Instantiated let screenBuilder: Instantiator<Screen>
			    @Instantiated let peerBuilder: Instantiator<Peer>
			    public init(screenBuilder: Instantiator<Screen>, peerBuilder: Instantiator<Peer>) { self.screenBuilder = screenBuilder; self.peerBuilder = peerBuilder }
			}

			@Instantiable public final class Peer: Instantiable {
			    @Received let screenBuilder: Instantiator<Screen>
			    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
			}
			""")

		#expect(calls == [[
			"Root",
			"Root [0] at [0] calls [1] as flowBuilder: Instantiator<Flow> (flowBuilder: flowBuilder: Instantiator<Flow>, being built)",
			"\"flowBuilder: Instantiator<Flow>\" [1] at [0] calls [2] as screenBuilder: Instantiator<Screen> (screenBuilder: screenBuilder: Instantiator<Screen>, being built; peerBuilder: peerBuilder: Instantiator<Peer>, made again at the call)",
			"\"screenBuilder: Instantiator<Screen>\" [2] at [0] calls [1] as flowBuilder: Instantiator<Flow> (flowBuilder: flowBuilder: Instantiator<Flow>, being built)",
		]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesLoopMemberMadeAgainAtEachCall_whenCycleClosesOnFunctionOfLoopMate() async throws {
		// `Root` and `Flow` each build `screenBuilder` before `peerBuilder`: the root’s call and the call that closes the
		// cycle each pass the wrapper made again.
		let calls = try await calls(of:
			"""
			@Instantiable(isRoot: true) public final class Root: Instantiable {
			    @Instantiated let screenBuilder: Instantiator<Screen>
			    @Instantiated let peerBuilder: Instantiator<Peer>
			    public init(screenBuilder: Instantiator<Screen>, peerBuilder: Instantiator<Peer>) { self.screenBuilder = screenBuilder; self.peerBuilder = peerBuilder }
			}

			@Instantiable public final class Screen: Instantiable {
			    @Received(onlyIfAvailable: true) let peerBuilder: Instantiator<Peer>?
			    @Instantiated let flowBuilder: Instantiator<Flow>
			    public init(peerBuilder: Instantiator<Peer>?, flowBuilder: Instantiator<Flow>) { self.peerBuilder = peerBuilder; self.flowBuilder = flowBuilder }
			}

			@Instantiable public final class Flow: Instantiable {
			    @Instantiated let screenBuilder: Instantiator<Screen>
			    @Instantiated let peerBuilder: Instantiator<Peer>
			    public init(screenBuilder: Instantiator<Screen>, peerBuilder: Instantiator<Peer>) { self.screenBuilder = screenBuilder; self.peerBuilder = peerBuilder }
			}

			@Instantiable public final class Peer: Instantiable {
			    @Received let screenBuilder: Instantiator<Screen>
			    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
			}
			""")

		#expect(calls == [[
			"Root",
			"Root [0] at [0] calls [1] as screenBuilder: Instantiator<Screen> (screenBuilder: screenBuilder: Instantiator<Screen>, being built; peerBuilder: peerBuilder: Instantiator<Peer>, made again at the call)",
			"\"screenBuilder: Instantiator<Screen>\" [1] at [0] calls [2] as flowBuilder: Instantiator<Flow> (flowBuilder: flowBuilder: Instantiator<Flow>, being built)",
			"\"flowBuilder: Instantiator<Flow>\" [2] at [0] calls [1] as screenBuilder: Instantiator<Screen> (screenBuilder: screenBuilder: Instantiator<Screen>, being built; peerBuilder: peerBuilder: Instantiator<Peer>, made again at the call)",
		]])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The calls each body of the plan of each root of `swiftFileContent` makes: the root, then a line per call.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func calls(of swiftFileContent: String) async throws -> [[String]] {
		let (stream, continuation) = AsyncStream.makeStream(of: [String].self)
		try await PlanCallsObservation.$observer.withValue(TaskLocalFunction { root, calls in
			continuation.yield([root] + calls)
		}) {
			_ = try await executeSafeDIToolTest(
				swiftFileContent: [swiftFileContent],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		continuation.finish()
		var calls = [[String]]()
		for await call in stream where !calls.contains(call) {
			calls.append(call)
		}
		return calls
	}
}
