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

/// An internal mock root whose world holds a cycle of instantiators, in each shape a cycle can take, laid
/// out from the node records of its world in the
/// slot form of the mock cycle kind. Each mock is to be laid out, and to build the walk's values on every lap, an
/// override set at each place a lap reaches included.
struct SafeDIToolNodeRecordsMockCycleWalkTests: ~Copyable {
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

	/// `Screen`'s function, a member of the loop of `screenBuilder` and `Detail`'s received `screenBuilder`, takes `session`,
	/// which `Step` declares again before the call that closes the cycle: where the mock enters the cycle's places, `Root`
	/// calls the function in a closure that hands them, where the walk binds a `_received` function, and `Step`'s call hands
	/// its own `session` with the place `Root` entered, whose configuration every lap reads. The initializers run in the
	/// walk's order.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenLoopMemberOnCycleTakesParameterStepDeclaresAgain() async throws {
		try await expectRecordedValues(
			.digest("8727d4547ec0091c"),
			fixture: [
				"Root.swift": """
				@Instantiable(isRoot: true, generateMock: true)
				public final class Root: Instantiable, Marked {
				    public init(session: Session, screenBuilder: Instantiator<Screen>) {
				        self.session = session
				        self.screenBuilder = screenBuilder
				        creationOrder.append("Root")
				    }
				    @Instantiated let session: Session
				    @Instantiated let screenBuilder: Instantiator<Screen>
				    public var marker = ""
				}
				""",
				"Session.swift": """
				nonisolated(unsafe) public var creationOrder = [String]()

				@Instantiable
				public final class Session: Instantiable, Marked {
				    public init() { creationOrder.append("Session") }
				    public var marker = ""
				}
				""",
				"Screen.swift": """
				@Instantiable
				public final class Screen: Instantiable, Marked {
				    public init(session: Session, stepBuilder: Instantiator<Step>, detail: Detail) {
				        self.session = session
				        self.stepBuilder = stepBuilder
				        self.detail = detail
				        creationOrder.append("Screen")
				    }
				    @Received let session: Session
				    @Instantiated let stepBuilder: Instantiator<Step>
				    @Instantiated let detail: Detail
				    public var marker = ""
				}
				""",
				"Detail.swift": """
				@Instantiable
				public final class Detail: Instantiable, Marked {
				    public init(screenBuilder: Instantiator<Screen>) {
				        self.screenBuilder = screenBuilder
				        creationOrder.append("Detail")
				    }
				    @Received let screenBuilder: Instantiator<Screen>
				    public var marker = ""
				}
				""",
				"Step.swift": """
				@Instantiable
				public final class Step: Instantiable, Marked {
				    public init(session: Session, screenBuilder: Instantiator<Screen>) {
				        self.session = session
				        self.screenBuilder = screenBuilder
				        creationOrder.append("Step")
				    }
				    @Instantiated let session: Session
				    @Instantiated let screenBuilder: Instantiator<Screen>
				    public var marker = ""
				}
				""",
			], probes: [
				DifferentialValueProbe("Root.mock().screenBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().screenBuilder.instantiate().detail.screenBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().detail.screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.screenBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: \(Self.loopMemberParameterOverrides)).screenBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: \(Self.loopMemberParameterOverrides)).screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: \(Self.loopMemberParameterOverrides)).screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.screenBuilder.instantiate().detail.screenBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: \(Self.loopMemberParameterOverrides)).screenBuilder.instantiate().detail.screenBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().detail.screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: \(Self.loopMemberParameterOverrides)).screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().detail.screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate()"),
				DifferentialValueProbe(name: "mock creation order", expression: Self.creationOrder(of: "Root.mock()", along: "root.screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().detail.screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate()")),
				DifferentialValueProbe(name: "overridden creation order", expression: Self.creationOrder(of: "Root.mock(safeDIOverrides: \(Self.loopMemberParameterOverrides))", along: "root.screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().detail.screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate()")),
			],
		)
	}

	/// `B` is built in a `@Sendable` function, from which the call that closes the cycle refers to `A`'s function, so the
	/// places a lap enters are handed through a `@Sendable` function.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenCycleClosesInsideSendableFunction() async throws {
		try await expectRecordedValues(
			.text("""
			probe Root.mock().aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  aBuilder: Instantiator<A>
			    instantiate(): <2> A
			      bBuilder: SendableInstantiator<B>
			        instantiate(): <3> B
			          aBuilder: Instantiator<A>
			            instantiate(): <4> A
			              bBuilder: SendableInstantiator<B>
			                instantiate(): <5> B
			                  aBuilder: Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <6> B
			                  aBuilder: Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <7> A
			              bBuilder: SendableInstantiator<B>
			                instantiate(): <8> B
			                  aBuilder: Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <9> B
			          aBuilder: Instantiator<A>
			            instantiate(): <10> A
			              bBuilder: SendableInstantiator<B>
			                instantiate(): <11> B
			                  aBuilder: Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <12> A
			      bBuilder: SendableInstantiator<B>
			        instantiate(): <13> B
			          aBuilder: Instantiator<A>
			            instantiate(): <14> A
			              bBuilder: SendableInstantiator<B>
			                instantiate(): <15> B
			                  aBuilder: Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  aBuilder: Instantiator<A>
			    instantiate(): <2> A
			      bBuilder: SendableInstantiator<B>
			        instantiate(): <3> B
			          aBuilder: Instantiator<A>
			            instantiate(): <4> A
			              bBuilder: SendableInstantiator<B>
			                instantiate(): <5> B
			                  aBuilder: Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <6> B
			                  aBuilder: Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <7> A
			              bBuilder: SendableInstantiator<B>
			                instantiate(): <8> B
			                  aBuilder: Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <9> B
			          aBuilder: Instantiator<A>
			            instantiate(): <10> A
			              bBuilder: SendableInstantiator<B>
			                instantiate(): <11> B
			                  aBuilder: Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <12> A
			      bBuilder: SendableInstantiator<B>
			        instantiate(): <13> B
			          aBuilder: Instantiator<A>
			            instantiate(): <14> A
			              bBuilder: SendableInstantiator<B>
			                instantiate(): <15> B
			                  aBuilder: Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()
			<1> A
			  bBuilder: SendableInstantiator<B>
			    instantiate(): <2> B
			      aBuilder: Instantiator<A>
			        instantiate(): <3> A
			          bBuilder: SendableInstantiator<B>
			            instantiate(): <4> B
			              aBuilder: Instantiator<A>
			                instantiate(): <5> A
			                  bBuilder: SendableInstantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <6> A
			                  bBuilder: SendableInstantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <7> B
			              aBuilder: Instantiator<A>
			                instantiate(): <8> A
			                  bBuilder: SendableInstantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <9> A
			          bBuilder: SendableInstantiator<B>
			            instantiate(): <10> B
			              aBuilder: Instantiator<A>
			                instantiate(): <11> A
			                  bBuilder: SendableInstantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <12> B
			      aBuilder: Instantiator<A>
			        instantiate(): <13> A
			          bBuilder: SendableInstantiator<B>
			            instantiate(): <14> B
			              aBuilder: Instantiator<A>
			                instantiate(): <15> A
			                  bBuilder: SendableInstantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe overridden.aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  aBuilder: Instantiator<A>
			    instantiate(): <2> A
			      bBuilder: SendableInstantiator<B>
			        instantiate(): <3> B
			          aBuilder: Instantiator<A>
			            instantiate(): <4> A
			              bBuilder: SendableInstantiator<B>
			                instantiate(): <5> B
			                  aBuilder: Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			                instantiate() again: <6> B
			                  aBuilder: Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			            instantiate() again: <7> A
			              bBuilder: SendableInstantiator<B>
			                instantiate(): <8> B
			                  aBuilder: Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			          marker: String "a.b"
			        instantiate() again: <9> B
			          aBuilder: Instantiator<A>
			            instantiate(): <10> A
			              bBuilder: SendableInstantiator<B>
			                instantiate(): <11> B
			                  aBuilder: Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			          marker: String "a.b"
			      marker: String "a"
			    instantiate() again: <12> A
			      bBuilder: SendableInstantiator<B>
			        instantiate(): <13> B
			          aBuilder: Instantiator<A>
			            instantiate(): <14> A
			              bBuilder: SendableInstantiator<B>
			                instantiate(): <15> B
			                  aBuilder: Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			          marker: String "a.b"
			      marker: String "a"
			  marker: String "a.b"
			probe overridden.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()
			<1> A
			  bBuilder: SendableInstantiator<B>
			    instantiate(): <2> B
			      aBuilder: Instantiator<A>
			        instantiate(): <3> A
			          bBuilder: SendableInstantiator<B>
			            instantiate(): <4> B
			              aBuilder: Instantiator<A>
			                instantiate(): <5> A
			                  bBuilder: SendableInstantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String "a"
			                instantiate() again: <6> A
			                  bBuilder: SendableInstantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String "a"
			              marker: String "a.b"
			            instantiate() again: <7> B
			              aBuilder: Instantiator<A>
			                instantiate(): <8> A
			                  bBuilder: SendableInstantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String "a"
			              marker: String "a.b"
			          marker: String "a"
			        instantiate() again: <9> A
			          bBuilder: SendableInstantiator<B>
			            instantiate(): <10> B
			              aBuilder: Instantiator<A>
			                instantiate(): <11> A
			                  bBuilder: SendableInstantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String "a"
			              marker: String "a.b"
			          marker: String "a"
			      marker: String "a.b"
			    instantiate() again: <12> B
			      aBuilder: Instantiator<A>
			        instantiate(): <13> A
			          bBuilder: SendableInstantiator<B>
			            instantiate(): <14> B
			              aBuilder: Instantiator<A>
			                instantiate(): <15> A
			                  bBuilder: SendableInstantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String "a"
			              marker: String "a.b"
			          marker: String "a"
			      marker: String "a.b"
			  marker: String "a"

			"""),
			fixture: [
				"Root.swift": """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable, Marked {
				    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
				    @Instantiated let aBuilder: Instantiator<A>
				    public var marker = ""
				}
				""",
				"A.swift": """
				@Instantiable
				public final class A: Instantiable, Marked {
				    public init(bBuilder: SendableInstantiator<B>) { self.bBuilder = bBuilder }
				    @Instantiated let bBuilder: SendableInstantiator<B>
				    public var marker = ""
				}
				""",
				"B.swift": """
				@Instantiable
				public final class B: Instantiable, Marked {
				    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
				    @Instantiated let aBuilder: Instantiator<A>
				    public var marker = ""
				}
				""",
			], probes: [
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: .init({ marked(B(aBuilder: $0), \"a.b\") }), { marked(A(bBuilder: $0), \"a\") }))).aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: .init({ marked(B(aBuilder: $0), \"a.b\") }), { marked(A(bBuilder: $0), \"a\") }))).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()"),
			],
		)
	}

	/// The root's own child is built in a `@Sendable` function, which is handed the places `mock()` holds with none entered,
	/// and the call that closes the cycle is made from a function that function calls.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenRootEntersCycleAtSendableFunction() async throws {
		try await expectRecordedValues(
			.text("""
			probe Root.mock().aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  aBuilder: SendableInstantiator<A>
			    instantiate(): <2> A
			      bBuilder: Instantiator<B>
			        instantiate(): <3> B
			          aBuilder: SendableInstantiator<A>
			            instantiate(): <4> A
			              bBuilder: Instantiator<B>
			                instantiate(): <5> B
			                  aBuilder: SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <6> B
			                  aBuilder: SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <7> A
			              bBuilder: Instantiator<B>
			                instantiate(): <8> B
			                  aBuilder: SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <9> B
			          aBuilder: SendableInstantiator<A>
			            instantiate(): <10> A
			              bBuilder: Instantiator<B>
			                instantiate(): <11> B
			                  aBuilder: SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <12> A
			      bBuilder: Instantiator<B>
			        instantiate(): <13> B
			          aBuilder: SendableInstantiator<A>
			            instantiate(): <14> A
			              bBuilder: Instantiator<B>
			                instantiate(): <15> B
			                  aBuilder: SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  aBuilder: SendableInstantiator<A>
			    instantiate(): <2> A
			      bBuilder: Instantiator<B>
			        instantiate(): <3> B
			          aBuilder: SendableInstantiator<A>
			            instantiate(): <4> A
			              bBuilder: Instantiator<B>
			                instantiate(): <5> B
			                  aBuilder: SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <6> B
			                  aBuilder: SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <7> A
			              bBuilder: Instantiator<B>
			                instantiate(): <8> B
			                  aBuilder: SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <9> B
			          aBuilder: SendableInstantiator<A>
			            instantiate(): <10> A
			              bBuilder: Instantiator<B>
			                instantiate(): <11> B
			                  aBuilder: SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <12> A
			      bBuilder: Instantiator<B>
			        instantiate(): <13> B
			          aBuilder: SendableInstantiator<A>
			            instantiate(): <14> A
			              bBuilder: Instantiator<B>
			                instantiate(): <15> B
			                  aBuilder: SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe overridden.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  aBuilder: SendableInstantiator<A>
			    instantiate(): <2> A
			      bBuilder: Instantiator<B>
			        instantiate(): <3> B
			          aBuilder: SendableInstantiator<A>
			            instantiate(): <4> A
			              bBuilder: Instantiator<B>
			                instantiate(): <5> B
			                  aBuilder: SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			                instantiate() again: <6> B
			                  aBuilder: SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			            instantiate() again: <7> A
			              bBuilder: Instantiator<B>
			                instantiate(): <8> B
			                  aBuilder: SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			          marker: String "a.b"
			        instantiate() again: <9> B
			          aBuilder: SendableInstantiator<A>
			            instantiate(): <10> A
			              bBuilder: Instantiator<B>
			                instantiate(): <11> B
			                  aBuilder: SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			          marker: String "a.b"
			      marker: String "a"
			    instantiate() again: <12> A
			      bBuilder: Instantiator<B>
			        instantiate(): <13> B
			          aBuilder: SendableInstantiator<A>
			            instantiate(): <14> A
			              bBuilder: Instantiator<B>
			                instantiate(): <15> B
			                  aBuilder: SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			          marker: String "a.b"
			      marker: String "a"
			  marker: String "a.b"

			"""),
			fixture: [
				"Root.swift": """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable, Marked {
				    public init(aBuilder: SendableInstantiator<A>) { self.aBuilder = aBuilder }
				    @Instantiated let aBuilder: SendableInstantiator<A>
				    public var marker = ""
				}
				""",
				"A.swift": """
				@Instantiable
				public final class A: Instantiable, Marked {
				    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder }
				    @Instantiated let bBuilder: Instantiator<B>
				    public var marker = ""
				}
				""",
				"B.swift": """
				@Instantiable
				public final class B: Instantiable, Marked {
				    public init(aBuilder: SendableInstantiator<A>) { self.aBuilder = aBuilder }
				    @Instantiated let aBuilder: SendableInstantiator<A>
				    public var marker = ""
				}
				""",
			], probes: [
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: .init({ marked(B(aBuilder: $0), \"a.b\") }), { marked(A(bBuilder: $0), \"a\") }))).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
			],
		)
	}

	/// Approved difference 49 where the walk takes the instance as optional: `A`'s function, on the cycle of `A` and `B`,
	/// takes `tag`, which `Reader` beneath it receives only if available, so the walk's declares `tag: Tag?` and each
	/// call hands `wrapper.instance`, where the records hand the wrapper along the cycle with the places entered and read
	/// `.instance` where `Reader` is built. The values are equal; the `Tag` is created at its first read, after `Log`, as
	/// production creates it, where the walk creates it at each call of `A`'s function.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsInstanceWhereProductionDoes_whenCycleFunctionTakesLazyLabelNodeBeneathReceivesOnlyIfAvailable() async throws {
		var fixtureFiles = [
			"Root.swift": """
			@Instantiable(isRoot: true, generateMock: true)
			public final class Root: Instantiable, Marked {
			    public init(tag: LazilyInstantiated<Tag>, a: A) {
			        self.tag = tag
			        self.a = a
			        creationOrder.append("Root")
			    }
			    @Instantiated let tag: LazilyInstantiated<Tag>
			    @Instantiated let a: A
			    public var marker = ""
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable, Marked {
			    public init(log: Log, reader: Reader, bBuilder: Instantiator<B>) {
			        self.log = log
			        self.reader = reader
			        self.bBuilder = bBuilder
			        creationOrder.append("A")
			    }
			    @Instantiated let log: Log
			    @Instantiated let reader: Reader
			    @Instantiated let bBuilder: Instantiator<B>
			    public var marker = ""
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable, Marked {
			    public init(tag: LazilyInstantiated<Tag>, a: A) {
			        self.tag = tag
			        self.a = a
			        creationOrder.append("B")
			    }
			    @Instantiated let tag: LazilyInstantiated<Tag>
			    @Instantiated let a: A
			    public var marker = ""
			}
			""",
			"Reader.swift": """
			@Instantiable
			public final class Reader: Instantiable, Marked {
			    public init(tag: Tag?) {
			        self.tag = tag
			        creationOrder.append("Reader")
			    }
			    @Received(onlyIfAvailable: true) let tag: Tag?
			    public var marker = ""
			}
			""",
			"Tag.swift": """
			nonisolated(unsafe) public var creationOrder = [String]()

			@Instantiable
			public final class Tag: Instantiable, Marked {
			    public init() { creationOrder.append("Tag") }
			    public var marker = ""
			}

			@Instantiable
			public final class Log: Instantiable, Marked {
			    public init() { creationOrder.append("Log") }
			    public var marker = ""
			}
			""",
		]
		fixtureFiles["Marked.swift"] = Self.markedFile
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		// The order in which building the root, then two laps of the cycle, runs the initializers.
		let path = "root.a.bBuilder.instantiate().a.bBuilder.instantiate().a"
		let overrides = #".init(tag: { marked(Tag(), "tag") }, a: .init(log: { marked(Log(), "a.log") }, reader: { marked(Reader(tag: $0), "a.reader") }, bBuilder: .init(tag: { marked(Tag(), "b.tag") })))"#
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe("Root.mock().a.bBuilder.instantiate().a.bBuilder.instantiate().a"),
				DifferentialValueProbe(name: "overridden root", expression: "Root.mock(safeDIOverrides: \(overrides)).a"),
				DifferentialValueProbe(name: "overridden lap", expression: "Root.mock(safeDIOverrides: \(overrides)).a.bBuilder.instantiate().a.bBuilder.instantiate().a"),
				DifferentialValueProbe(name: "production creation order", expression: Self.creationOrder(of: "Root()", along: path)),
				DifferentialValueProbe(name: "mock creation order", expression: Self.creationOrder(of: "Root.mock()", along: path)),
				DifferentialValueProbe(name: "mock creation order is production's", expression: "\(Self.creationOrder(of: "Root.mock()", along: path)) == \(Self.creationOrder(of: "Root()", along: path))"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		// Each lap reads the root's configuration of `A`, as the walk does: its log and reader are the overrides' on every lap.
		for marker in ["tag", "b.tag", "a.log", "a.reader"] {
			#expect(description.contains("\"\(marker)\""), "No value is marked \(marker):\n\(description)")
		}
	}

	/// Approved difference 35's creation order: where `T3`'s function builds a sibling eagerly before its node, the
	/// type-key layout reads the wrapper's `.instance` in the statement that builds `T3`, after the sibling, as production
	/// does, while the walk reads it where it calls the function, before the sibling. The values are equal; only the order
	/// in which the two initializers run differs, and the layout's order is production's.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsEagerSiblingBeforeReadingNearestLazyWrapperAsProductionDoes_whenFunctionReceivesItsLabelByValue() async throws {
		var fixtureFiles = [
			"Root.swift": """
			@Instantiable(isRoot: true, generateMock: true)
			public final class Root: Instantiable, Marked {
			    public init(session: LazilyInstantiated<Session>, t3Builder: Instantiator<T3>) {
			        self.session = session
			        self.t3Builder = t3Builder
			    }
			    @Instantiated let session: LazilyInstantiated<Session>
			    @Instantiated let t3Builder: Instantiator<T3>
			    public var marker = ""
			}
			""",
			"T3.swift": """
			@Instantiable
			public final class T3: Instantiable, Marked {
			    public init(log: Log, session: Session, t0Builder: Instantiator<T0>) {
			        self.log = log
			        self.session = session
			        self.t0Builder = t0Builder
			    }
			    @Instantiated let log: Log
			    @Received let session: Session
			    @Instantiated let t0Builder: Instantiator<T0>
			    public var marker = ""
			}
			""",
			"T0.swift": """
			@Instantiable
			public final class T0: Instantiable, Marked {
			    public init(session: LazilyInstantiated<Session>, t3Builder: Instantiator<T3>) {
			        self.session = session
			        self.t3Builder = t3Builder
			    }
			    @Instantiated let session: LazilyInstantiated<Session>
			    @Instantiated let t3Builder: Instantiator<T3>
			    public var marker = ""
			}
			""",
			"Session.swift": """
			nonisolated(unsafe) public var creationOrder = [String]()

			@Instantiable
			public final class Session: Instantiable, Marked {
			    public init() { creationOrder.append("Session") }
			    public var marker = ""
			}

			@Instantiable
			public final class Log: Instantiable, Marked {
			    public init() { creationOrder.append("Log") }
			    public var marker = ""
			}
			""",
		]
		fixtureFiles["Marked.swift"] = Self.markedFile
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		// The order in which building each root's first two `T3`s runs the initializers: the first beneath the root's
		// wrapper, the second beneath `T0`'s.
		func creationOrder(of root: String) -> String {
			"""
			{ () -> [String] in
			    let root = \(root)
			    creationOrder = []
			    _ = root.t3Builder.instantiate().t0Builder.instantiate().t3Builder.instantiate()
			    return creationOrder
			}()
			"""
		}
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe("Root.mock().t3Builder.instantiate().t0Builder.instantiate().t3Builder.instantiate()"),
				DifferentialValueProbe(name: "overridden.t3Builder.instantiate().session", expression: #"Root.mock(safeDIOverrides: .init(session: { marked(Session(), "session") })).t3Builder.instantiate().session"#),
				DifferentialValueProbe(name: "overridden lap", expression: #"Root.mock(safeDIOverrides: .init(session: { marked(Session(), "session") }, t3Builder: .init(log: { marked(Log(), "t3.log") }, t0Builder: .init(session: { marked(Session(), "t0.session") })))).t3Builder.instantiate().t0Builder.instantiate().t3Builder.instantiate()"#),
				DifferentialValueProbe(name: "production creation order", expression: creationOrder(of: "Root()")),
				DifferentialValueProbe(name: "mock creation order", expression: creationOrder(of: "Root.mock()")),
				DifferentialValueProbe(name: "mock creation order is production's", expression: "\(creationOrder(of: "Root.mock()")) == \(creationOrder(of: "Root()"))"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		// The lap's `T3` reads the root's configuration of `T3`, as the walk does, and the session of the `T0` it is built beneath.
		for marker in ["session", "t3.log", "t0.session"] {
			#expect(description.contains("\"\(marker)\""), "No value is marked \(marker):\n\(description)")
		}
	}

	/// `A` instantiates `token` only if available, which nothing fulfills, so `mock()` takes an override of it, and `B`
	/// builds `A` again in a `@Sendable` function, which could not capture the override: the records bind `token` to `nil`
	/// in the `@Sendable` function and to the override in the `A` the root builds, as 2.4.5 does.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsNilInsideSendableFunctionAndOverrideOutside_whenTypeOnCycleBuiltInSendableFunctionReadsOverrideOfValueNothingFulfills() async throws {
		let fixture = [
			"Marked.swift": Self.markedFile,
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable, Marked {
			    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
			    @Instantiated let aBuilder: Instantiator<A>
			    public var marker = ""
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable, Marked {
			    public init(bBuilder: Instantiator<B>, token: Token?) {
			        self.bBuilder = bBuilder
			        self.token = token
			    }
			    @Instantiated let bBuilder: Instantiator<B>
			    @Instantiated(onlyIfAvailable: true) let token: Token?
			    public var marker = ""
			}

			public final class Token: Marked {
			    public init() {}
			    public var marker = ""
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable, Marked {
			    public init(aBuilder: SendableInstantiator<A>) { self.aBuilder = aBuilder }
			    @Instantiated let aBuilder: SendableInstantiator<A>
			    public var marker = ""
			}
			""",
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            aBuilder: A.SafeDIMockConfiguration = .init(),
		            token: Token? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                aBuilder: aBuilder
		            )
		            self.token = token
		        }

		        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }
		        let token: Token?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                aBuilder: A.SafeDIMockConfiguration
		            ) {
		                self.aBuilder = aBuilder
		            }

		            let aBuilder: A.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let token: Token? = safeDIOverrides.token
		        let __safeDI_enteredSendable = __safeDI_SendableEntered(configuration: ())
		        func __safeDI_bBuilder(__safeDI_entered: __safeDI_SendableEntered<B.SafeDIMockConfiguration>) -> B {
		            let aBuilder = SendableInstantiator<A> {
		                __safeDI_aBuilder_(__safeDI_entered: __safeDI_entered.entering(1, A.SafeDIMockConfiguration(), nearestOfType: true))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_aBuilder_(__safeDI_entered: __safeDI_SendableEntered<A.SafeDIMockConfiguration>) -> A {
		            let bBuilder = Instantiator<B> {
		                __safeDI_bBuilder_(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.bBuilder))
		            }
		            let token: Token? = nil
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bBuilder, token) } else { A(bBuilder: bBuilder, token: token) }
		        }
		        @Sendable nonisolated func __safeDI_bBuilder_(__safeDI_entered: __safeDI_SendableEntered<B.SafeDIMockConfiguration>) -> B {
		            let aBuilder = SendableInstantiator<A> {
		                __safeDI_aBuilder_(__safeDI_entered: __safeDI_entered.entering(1, A.SafeDIMockConfiguration(), nearestOfType: true))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
		        }
		        func __safeDI_aBuilder(__safeDI_entered: __safeDI_SendableEntered<A.SafeDIMockConfiguration>) -> A {
		            let bBuilder = Instantiator<B> {
		                __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.bBuilder))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bBuilder, token) } else { A(bBuilder: bBuilder, token: token) }
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(__safeDI_entered: __safeDI_enteredSendable.enteringNearest(safeDIOverrides.aBuilder))
		        }
		        return Root(aBuilder: aBuilder)
		    }
		}
		#endif
		""")
	}

	/// `Gauge` instantiates `radio` only if available, which nothing fulfills, and is built both by `A`, on a cycle that
	/// `B` closes in a `@Sendable` function, and by the root outside every `@Sendable` function: the records bind `radio`
	/// to `nil` in each `@Sendable` function and to `mock()`'s override in the `Gauge` the root builds, as 2.4.5 does.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsNilInsideSendableFunctionAndOverrideOutside_whenTypeReadingValueNothingFulfillsIsBuiltOnSendableCycleAndByRoot() async throws {
		let fixture = [
			"Root.swift": """
			public final class Engine: Sendable {}

			public final class Radio: Sendable {}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(aBuilder: Instantiator<A>, gauge: Gauge) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let gauge: Gauge
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable {
			    public init(bBuilder: SendableInstantiator<B>, gauge: Gauge, engine: Engine, radio: Radio?) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let bBuilder: SendableInstantiator<B>
			    @Instantiated let gauge: Gauge
			    @Instantiated let engine: Engine
			    @Instantiated(onlyIfAvailable: true) let radio: Radio?
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let aBuilder: Instantiator<A>
			}
			""",
			"Gauge.swift": """
			@Instantiable
			public final class Gauge: Instantiable {
			    public init(engine: Engine, radio: Radio?) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let engine: Engine
			    @Instantiated(onlyIfAvailable: true) let radio: Radio?
			}
			""",
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            aBuilder: A.SafeDIMockConfiguration = .init(),
		            gauge: ((Engine, Radio?) -> Gauge)? = nil,
		            radio: Radio? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                aBuilder: aBuilder,
		                gauge: gauge
		            )
		            self.radio = radio
		        }

		        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }
		        var gauge: ((Engine, Radio?) -> Gauge)? { __safeDI_storage.gauge }
		        let radio: Radio?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                aBuilder: A.SafeDIMockConfiguration,
		                gauge: ((Engine, Radio?) -> Gauge)?
		            ) {
		                self.aBuilder = aBuilder
		                self.gauge = gauge
		            }

		            let aBuilder: A.SafeDIMockConfiguration
		            let gauge: ((Engine, Radio?) -> Gauge)?
		        }
		    }

		    static func mock(
		        engine: @autoclosure @escaping @Sendable () -> Engine,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_engine = engine
		        let radio: Radio? = safeDIOverrides.radio
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        @Sendable nonisolated func __safeDI_aBuilder(__safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
		            let engine = __safeDI_engine()
		            let bBuilder = SendableInstantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.bBuilder)) }
		            let gauge: Gauge = __safeDI_gauge(safeDIOverrides: __safeDI_entered.configuration.gauge)
		            let radio: Radio? = nil
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bBuilder, gauge, engine, radio) } else { A(bBuilder: bBuilder, gauge: gauge, engine: engine, radio: radio) }
		        }
		        @Sendable nonisolated func __safeDI_bBuilder(__safeDI_entered: __safeDI_Entered<B.SafeDIMockConfiguration>) -> B {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, A.SafeDIMockConfiguration()))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_gauge(safeDIOverrides: ((Engine, Radio?) -> Gauge)?) -> Gauge {
		            let engine = __safeDI_engine()
		            let radio: Radio? = nil
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(engine, radio) } else { Gauge(engine: engine, radio: radio) }
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.aBuilder))
		        }
		        func __safeDI_gauge_(safeDIOverrides: ((Engine, Radio?) -> Gauge)?) -> Gauge {
		            let engine = __safeDI_engine()
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(engine, radio) } else { Gauge(engine: engine, radio: radio) }
		        }
		        let gauge: Gauge = __safeDI_gauge_(safeDIOverrides: safeDIOverrides.gauge)
		        return Root(aBuilder: aBuilder, gauge: gauge)
		    }
		}
		#endif
		""")
	}

	/// The root's body would bind the configuration it hands `A`'s `@Sendable` function to `__safeDI_aBuilder__overrides`,
	/// the name of the function that builds the root's `aBuilder__overrides`: the records name the local apart from every
	/// node's label and function.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutLocalNamedApart_whenFunctionTakesNameOfLocalRootBindsForSendableFunctionOnCycle() async throws {
		let fixture = [
			"Marked.swift": Self.markedFile,
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable, Marked {
			    public init(aBuilder: SendableInstantiator<A>, aBuilder__overrides: Leaf) {
			        self.aBuilder = aBuilder
			        self.aBuilder__overrides = aBuilder__overrides
			    }
			    @Instantiated let aBuilder: SendableInstantiator<A>
			    @Instantiated let aBuilder__overrides: Leaf
			    public var marker = ""
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable, Marked {
			    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder }
			    @Instantiated let bBuilder: Instantiator<B>
			    public var marker = ""
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable, Marked {
			    public init(aBuilder: SendableInstantiator<A>) { self.aBuilder = aBuilder }
			    @Instantiated let aBuilder: SendableInstantiator<A>
			    public var marker = ""
			}
			""",
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable, Marked {
			    public init() {}
			    public var marker = ""
			}
			""",
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            aBuilder: A.SafeDIMockConfiguration = .init(),
		            aBuilder__overrides: (() -> Leaf)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                aBuilder: aBuilder,
		                aBuilder__overrides: aBuilder__overrides
		            )
		        }

		        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }
		        var aBuilder__overrides: (() -> Leaf)? { __safeDI_storage.aBuilder__overrides }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                aBuilder: A.SafeDIMockConfiguration,
		                aBuilder__overrides: (() -> Leaf)?
		            ) {
		                self.aBuilder = aBuilder
		                self.aBuilder__overrides = aBuilder__overrides
		            }

		            let aBuilder: A.SafeDIMockConfiguration
		            let aBuilder__overrides: (() -> Leaf)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_enteredSendable = __safeDI_SendableEntered(configuration: ())
		        @Sendable nonisolated func __safeDI_aBuilder(__safeDI_entered: __safeDI_SendableEntered<A.SafeDIMockConfiguration>) -> A {
		            let bBuilder = Instantiator<B> {
		                __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.bBuilder))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bBuilder) } else { A(bBuilder: bBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_bBuilder(__safeDI_entered: __safeDI_SendableEntered<B.SafeDIMockConfiguration>) -> B {
		            let aBuilder = SendableInstantiator<A> {
		                __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, A.SafeDIMockConfiguration()))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
		        }
		        let __safeDI_aBuilder__overrides = safeDIOverrides.aBuilder
		        let aBuilder = SendableInstantiator<A> {
		            __safeDI_aBuilder(__safeDI_entered: __safeDI_enteredSendable.entering(0, __safeDI_aBuilder__overrides))
		        }
		        let aBuilder__overrides = if let safeDIBuilder = safeDIOverrides.aBuilder__overrides { safeDIBuilder() } else { Leaf() }
		        return Root(aBuilder: aBuilder, aBuilder__overrides: aBuilder__overrides)
		    }
		}
		#endif
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A probe of the order in which building `root`, then the values along `path` from it, runs the fixture's
	/// initializers, each of which appends its type's name to the fixture's `creationOrder`.
	private static func creationOrder(of root: String, along path: String) -> String {
		"""
		{ () -> [String] in
		    creationOrder = []
		    let root = \(root)
		    _ = \(path)
		    return creationOrder
		}()
		"""
	}

	/// Overrides of `Root`'s `session` and `Screen`, the `Detail` and `Step` it builds, and the `session` `Step` builds.
	private static let loopMemberParameterOverrides = #".init(session: { marked(Session(), "session") }, screenBuilder: .init(stepBuilder: .init(session: { marked(Session(), "step.session") }, { marked(Step(session: $0, screenBuilder: $1), "step") }), detail: { marked(Detail(screenBuilder: $0), "detail") }, { marked(Screen(session: $0, stepBuilder: $1, detail: $2), "screen") }))"#

	private static let markedFile = """
	public protocol Marked: AnyObject {
	    var marker: String { get set }
	}

	public func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
	    value.marker = marker
	    return value
	}
	"""

	/// Generates `fixture` with the walk and with the mock roots laid out from node records, expects the mock root to be
	/// laid out from them, and compares what each probe builds in the two.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectRecordedValues(_ expected: RecordedMockValues, fixture: [String: String], probes: [DifferentialValueProbe]) async throws {
		var fixtureFiles = fixture
		fixtureFiles["Marked.swift"] = Self.markedFile
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		try await RecordedMockValues.expect(
			expected,
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			probes: probes,
			filesToDelete: &filesToDelete,
		)
	}
}
