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

/// An internal mock root whose world holds a cycle of instantiators, in each shape the records walk refuses in a
/// production root's world (`NodeRecordRefusal`'s `cycle…` cases), laid out from the node records of its world in the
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

	/// `C` is built beneath `B`, where it closes on `B`'s place, and beneath `A`, where it builds `B` again
	/// (`cycleMemberBuiltTwoWays`): in the mock, one function of `C` serves both, and the lap decides which.
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenCycleMemberIsBuiltWhereItClosesOnAnotherPlace() async throws {
		try await expectValues(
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
				    public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>) {
				        self.bBuilder = bBuilder
				        self.cBuilder = cBuilder
				    }
				    @Instantiated let bBuilder: Instantiator<B>
				    @Instantiated let cBuilder: Instantiator<C>
				    public var marker = ""
				}
				""",
				"B.swift": """
				@Instantiable
				public final class B: Instantiable, Marked {
				    public init(cBuilder: Instantiator<C>) { self.cBuilder = cBuilder }
				    @Instantiated let cBuilder: Instantiator<C>
				    public var marker = ""
				}
				""",
				"C.swift": """
				@Instantiable
				public final class C: Instantiable, Marked {
				    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {
				        self.bBuilder = bBuilder
				        self.aBuilder = aBuilder
				    }
				    @Instantiated let bBuilder: Instantiator<B>
				    @Instantiated let aBuilder: Instantiator<A>
				    public var marker = ""
				}
				""",
			],
			probes: [
				DifferentialValueProbe("Root.mock().aBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: .init(cBuilder: .init({ marked(C(bBuilder: $0, aBuilder: $1), \"a.b.c\") }), { marked(B(cBuilder: $0), \"a.b\") }), cBuilder: .init({ marked(C(bBuilder: $0, aBuilder: $1), \"a.c\") }), { marked(A(bBuilder: $0, cBuilder: $1), \"a\") })))"),
				DifferentialValueProbe(name: "overridden.aBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: .init(cBuilder: .init({ marked(C(bBuilder: $0, aBuilder: $1), \"a.b.c\") }), { marked(B(cBuilder: $0), \"a.b\") }), cBuilder: .init({ marked(C(bBuilder: $0, aBuilder: $1), \"a.c\") }), { marked(A(bBuilder: $0, cBuilder: $1), \"a\") }))).aBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().cBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: .init(cBuilder: .init({ marked(C(bBuilder: $0, aBuilder: $1), \"a.b.c\") }), { marked(B(cBuilder: $0), \"a.b\") }), cBuilder: .init({ marked(C(bBuilder: $0, aBuilder: $1), \"a.c\") }), { marked(A(bBuilder: $0, cBuilder: $1), \"a\") }))).aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.aBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: .init(cBuilder: .init({ marked(C(bBuilder: $0, aBuilder: $1), \"a.b.c\") }), { marked(B(cBuilder: $0), \"a.b\") }), cBuilder: .init({ marked(C(bBuilder: $0, aBuilder: $1), \"a.c\") }), { marked(A(bBuilder: $0, cBuilder: $1), \"a\") }))).aBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()"),
			],
			markers: ["a", "a.b", "a.b.c", "a.c"],
			// The values run to 14125 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
			values: "sha256 d24905a6b328fae6de23342d4e5286f031bc6796673f7a0f64ce40221e7a5a29, 14125 lines",
		)
	}

	/// `Root` enters the ring of `Parent` and `Child` at each of them: each entry's places read the overrides they were
	/// entered with, around every lap.
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenRootEntersCycleAtTwoPlaces() async throws {
		try await expectValues(
			fixture: [
				"Root.swift": """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable, Marked {
				    public init(parentBuilder: Instantiator<Parent>, childBuilder: Instantiator<Child>) {
				        self.parentBuilder = parentBuilder
				        self.childBuilder = childBuilder
				    }
				    @Instantiated let parentBuilder: Instantiator<Parent>
				    @Instantiated let childBuilder: Instantiator<Child>
				    public var marker = ""
				}
				""",
				"Parent.swift": """
				@Instantiable
				public final class Parent: Instantiable, Marked {
				    public init(childBuilder: Instantiator<Child>) { self.childBuilder = childBuilder }
				    @Instantiated let childBuilder: Instantiator<Child>
				    public var marker = ""
				}
				""",
				"Child.swift": """
				@Instantiable
				public final class Child: Instantiable, Marked {
				    public init(parentBuilder: Instantiator<Parent>) { self.parentBuilder = parentBuilder }
				    @Instantiated let parentBuilder: Instantiator<Parent>
				    public var marker = ""
				}
				""",
			],
			probes: [
				DifferentialValueProbe("Root.mock().parentBuilder.instantiate().childBuilder.instantiate().parentBuilder.instantiate().childBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().childBuilder.instantiate().parentBuilder.instantiate().childBuilder.instantiate().parentBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.parentBuilder.instantiate().childBuilder.instantiate().parentBuilder.instantiate().childBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: \(Self.ringOverrides)).parentBuilder.instantiate().childBuilder.instantiate().parentBuilder.instantiate().childBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.childBuilder.instantiate().parentBuilder.instantiate().childBuilder.instantiate().parentBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: \(Self.ringOverrides)).childBuilder.instantiate().parentBuilder.instantiate().childBuilder.instantiate().parentBuilder.instantiate()"),
			],
			markers: ["parent", "child", "child.parent"],
			values: """
			probe Root.mock().parentBuilder.instantiate().childBuilder.instantiate().parentBuilder.instantiate().childBuilder.instantiate()
			<1> Child
			  parentBuilder: <2> Instantiator<Parent>
			    instantiate(): <3> Parent
			      childBuilder: <4> Instantiator<Child>
			        instantiate(): <5> Child
			          parentBuilder: <6> Instantiator<Parent>
			            instantiate(): <7> Parent
			              childBuilder: <8> Instantiator<Child>
			                instantiate(): <9> Child
			                  parentBuilder: <10> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <11> Child
			                  parentBuilder: <12> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <13> Parent
			              childBuilder: <14> Instantiator<Child>
			                instantiate(): <15> Child
			                  parentBuilder: <16> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <17> Child
			          parentBuilder: <18> Instantiator<Parent>
			            instantiate(): <19> Parent
			              childBuilder: <20> Instantiator<Child>
			                instantiate(): <21> Child
			                  parentBuilder: <22> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <23> Parent
			      childBuilder: <24> Instantiator<Child>
			        instantiate(): <25> Child
			          parentBuilder: <26> Instantiator<Parent>
			            instantiate(): <27> Parent
			              childBuilder: <28> Instantiator<Child>
			                instantiate(): <29> Child
			                  parentBuilder: <30> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe Root.mock().childBuilder.instantiate().parentBuilder.instantiate().childBuilder.instantiate().parentBuilder.instantiate()
			<1> Parent
			  childBuilder: <2> Instantiator<Child>
			    instantiate(): <3> Child
			      parentBuilder: <4> Instantiator<Parent>
			        instantiate(): <5> Parent
			          childBuilder: <6> Instantiator<Child>
			            instantiate(): <7> Child
			              parentBuilder: <8> Instantiator<Parent>
			                instantiate(): <9> Parent
			                  childBuilder: <10> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <11> Parent
			                  childBuilder: <12> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <13> Child
			              parentBuilder: <14> Instantiator<Parent>
			                instantiate(): <15> Parent
			                  childBuilder: <16> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <17> Parent
			          childBuilder: <18> Instantiator<Child>
			            instantiate(): <19> Child
			              parentBuilder: <20> Instantiator<Parent>
			                instantiate(): <21> Parent
			                  childBuilder: <22> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <23> Child
			      parentBuilder: <24> Instantiator<Parent>
			        instantiate(): <25> Parent
			          childBuilder: <26> Instantiator<Child>
			            instantiate(): <27> Child
			              parentBuilder: <28> Instantiator<Parent>
			                instantiate(): <29> Parent
			                  childBuilder: <30> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe overridden.parentBuilder.instantiate().childBuilder.instantiate().parentBuilder.instantiate().childBuilder.instantiate()
			<1> Child
			  parentBuilder: <2> Instantiator<Parent>
			    instantiate(): <3> Parent
			      childBuilder: <4> Instantiator<Child>
			        instantiate(): <5> Child
			          parentBuilder: <6> Instantiator<Parent>
			            instantiate(): <7> Parent
			              childBuilder: <8> Instantiator<Child>
			                instantiate(): <9> Child
			                  parentBuilder: <10> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <11> Child
			                  parentBuilder: <12> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String "parent"
			            instantiate() again: <13> Parent
			              childBuilder: <14> Instantiator<Child>
			                instantiate(): <15> Child
			                  parentBuilder: <16> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String "parent"
			          marker: String ""
			        instantiate() again: <17> Child
			          parentBuilder: <18> Instantiator<Parent>
			            instantiate(): <19> Parent
			              childBuilder: <20> Instantiator<Child>
			                instantiate(): <21> Child
			                  parentBuilder: <22> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String "parent"
			          marker: String ""
			      marker: String "parent"
			    instantiate() again: <23> Parent
			      childBuilder: <24> Instantiator<Child>
			        instantiate(): <25> Child
			          parentBuilder: <26> Instantiator<Parent>
			            instantiate(): <27> Parent
			              childBuilder: <28> Instantiator<Child>
			                instantiate(): <29> Child
			                  parentBuilder: <30> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String "parent"
			          marker: String ""
			      marker: String "parent"
			  marker: String ""
			probe overridden.childBuilder.instantiate().parentBuilder.instantiate().childBuilder.instantiate().parentBuilder.instantiate()
			<1> Parent
			  childBuilder: <2> Instantiator<Child>
			    instantiate(): <3> Child
			      parentBuilder: <4> Instantiator<Parent>
			        instantiate(): <5> Parent
			          childBuilder: <6> Instantiator<Child>
			            instantiate(): <7> Child
			              parentBuilder: <8> Instantiator<Parent>
			                instantiate(): <9> Parent
			                  childBuilder: <10> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                  marker: String "child.parent"
			                instantiate() again: <11> Parent
			                  childBuilder: <12> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                  marker: String "child.parent"
			              marker: String "child"
			            instantiate() again: <13> Child
			              parentBuilder: <14> Instantiator<Parent>
			                instantiate(): <15> Parent
			                  childBuilder: <16> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                  marker: String "child.parent"
			              marker: String "child"
			          marker: String "child.parent"
			        instantiate() again: <17> Parent
			          childBuilder: <18> Instantiator<Child>
			            instantiate(): <19> Child
			              parentBuilder: <20> Instantiator<Parent>
			                instantiate(): <21> Parent
			                  childBuilder: <22> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                  marker: String "child.parent"
			              marker: String "child"
			          marker: String "child.parent"
			      marker: String "child"
			    instantiate() again: <23> Child
			      parentBuilder: <24> Instantiator<Parent>
			        instantiate(): <25> Parent
			          childBuilder: <26> Instantiator<Child>
			            instantiate(): <27> Child
			              parentBuilder: <28> Instantiator<Parent>
			                instantiate(): <29> Parent
			                  childBuilder: <30> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                  marker: String "child.parent"
			              marker: String "child"
			          marker: String "child.parent"
			      marker: String "child"
			  marker: String "child.parent"

			""",
		)
	}

	/// `Step`, between `Screen`'s place and the call that closes the cycle on it, declares `session`, which `Screen`
	/// receives (`cycleTakesParameters`): each lap's `Screen` holds the `session` its own `Step` built.
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenTypeBetweenCycleMemberAndCloserDeclaresLabelTheCycleReceives() async throws {
		try await expectValues(
			fixture: [
				"Root.swift": """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable, Marked {
				    public init(session: Session, screenBuilder: Instantiator<Screen>) {
				        self.session = session
				        self.screenBuilder = screenBuilder
				    }
				    @Instantiated let session: Session
				    @Instantiated let screenBuilder: Instantiator<Screen>
				    public var marker = ""
				}
				""",
				"Session.swift": """
				@Instantiable
				public final class Session: Instantiable, Marked {
				    public init() {}
				    public var marker = ""
				}
				""",
				"Screen.swift": """
				@Instantiable
				public final class Screen: Instantiable, Marked {
				    public init(session: Session, stepBuilder: Instantiator<Step>) {
				        self.session = session
				        self.stepBuilder = stepBuilder
				    }
				    @Received let session: Session
				    @Instantiated let stepBuilder: Instantiator<Step>
				    public var marker = ""
				}
				""",
				"Step.swift": """
				@Instantiable
				public final class Step: Instantiable, Marked {
				    public init(session: Session, screenBuilder: Instantiator<Screen>) {
				        self.session = session
				        self.screenBuilder = screenBuilder
				    }
				    @Instantiated let session: Session
				    @Instantiated let screenBuilder: Instantiator<Screen>
				    public var marker = ""
				}
				""",
			],
			probes: [
				DifferentialValueProbe("Root.mock().screenBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden", expression: "Root.mock(safeDIOverrides: .init(session: { marked(Session(), \"session\") }, screenBuilder: .init(stepBuilder: .init(session: { marked(Session(), \"step.session\") }, { marked(Step(session: $0, screenBuilder: $1), \"step\") }), { marked(Screen(session: $0, stepBuilder: $1), \"screen\") })))"),
				DifferentialValueProbe(name: "overridden.screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(session: { marked(Session(), \"session\") }, screenBuilder: .init(stepBuilder: .init(session: { marked(Session(), \"step.session\") }, { marked(Step(session: $0, screenBuilder: $1), \"step\") }), { marked(Screen(session: $0, stepBuilder: $1), \"screen\") }))).screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(session: { marked(Session(), \"session\") }, screenBuilder: .init(stepBuilder: .init(session: { marked(Session(), \"step.session\") }, { marked(Step(session: $0, screenBuilder: $1), \"step\") }), { marked(Screen(session: $0, stepBuilder: $1), \"screen\") }))).screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate()"),
			],
			markers: ["session", "step.session", "step", "screen"],
			values: """
			probe Root.mock().screenBuilder.instantiate()
			<1> Screen
			  session: <2> Session
			    marker: String ""
			  stepBuilder: <3> Instantiator<Step>
			    instantiate(): <4> Step
			      session: <5> Session
			        marker: String ""
			      screenBuilder: <6> Instantiator<Screen>
			        instantiate(): <7> Screen
			          session: <5> Session (seen)
			          stepBuilder: <8> Instantiator<Step>
			            instantiate(): <9> Step
			              session: <10> Session
			                marker: String ""
			              screenBuilder: <11> Instantiator<Screen>
			                instantiate(): <12> Screen
			                  session: <10> Session (seen)
			                  stepBuilder: <13> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <14> Screen
			                  session: <10> Session (seen)
			                  stepBuilder: <15> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <16> Step
			              session: <17> Session
			                marker: String ""
			              screenBuilder: <18> Instantiator<Screen>
			                instantiate(): <19> Screen
			                  session: <17> Session (seen)
			                  stepBuilder: <20> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <21> Screen
			          session: <5> Session (seen)
			          stepBuilder: <22> Instantiator<Step>
			            instantiate(): <23> Step
			              session: <24> Session
			                marker: String ""
			              screenBuilder: <25> Instantiator<Screen>
			                instantiate(): <26> Screen
			                  session: <24> Session (seen)
			                  stepBuilder: <27> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <28> Step
			      session: <29> Session
			        marker: String ""
			      screenBuilder: <30> Instantiator<Screen>
			        instantiate(): <31> Screen
			          session: <29> Session (seen)
			          stepBuilder: <32> Instantiator<Step>
			            instantiate(): <33> Step
			              session: <34> Session
			                marker: String ""
			              screenBuilder: <35> Instantiator<Screen>
			                instantiate(): <36> Screen
			                  session: <34> Session (seen)
			                  stepBuilder: <37> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe Root.mock().screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate()
			<1> Screen
			  session: <2> Session
			    marker: String ""
			  stepBuilder: <3> Instantiator<Step>
			    instantiate(): <4> Step
			      session: <5> Session
			        marker: String ""
			      screenBuilder: <6> Instantiator<Screen>
			        instantiate(): <7> Screen
			          session: <5> Session (seen)
			          stepBuilder: <8> Instantiator<Step>
			            instantiate(): <9> Step
			              session: <10> Session
			                marker: String ""
			              screenBuilder: <11> Instantiator<Screen>
			                instantiate(): <12> Screen
			                  session: <10> Session (seen)
			                  stepBuilder: <13> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <14> Screen
			                  session: <10> Session (seen)
			                  stepBuilder: <15> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <16> Step
			              session: <17> Session
			                marker: String ""
			              screenBuilder: <18> Instantiator<Screen>
			                instantiate(): <19> Screen
			                  session: <17> Session (seen)
			                  stepBuilder: <20> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <21> Screen
			          session: <5> Session (seen)
			          stepBuilder: <22> Instantiator<Step>
			            instantiate(): <23> Step
			              session: <24> Session
			                marker: String ""
			              screenBuilder: <25> Instantiator<Screen>
			                instantiate(): <26> Screen
			                  session: <24> Session (seen)
			                  stepBuilder: <27> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <28> Step
			      session: <29> Session
			        marker: String ""
			      screenBuilder: <30> Instantiator<Screen>
			        instantiate(): <31> Screen
			          session: <29> Session (seen)
			          stepBuilder: <32> Instantiator<Step>
			            instantiate(): <33> Step
			              session: <34> Session
			                marker: String ""
			              screenBuilder: <35> Instantiator<Screen>
			                instantiate(): <36> Screen
			                  session: <34> Session (seen)
			                  stepBuilder: <37> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe Root.mock().screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate()
			<1> Screen
			  session: <2> Session
			    marker: String ""
			  stepBuilder: <3> Instantiator<Step>
			    instantiate(): <4> Step
			      session: <5> Session
			        marker: String ""
			      screenBuilder: <6> Instantiator<Screen>
			        instantiate(): <7> Screen
			          session: <5> Session (seen)
			          stepBuilder: <8> Instantiator<Step>
			            instantiate(): <9> Step
			              session: <10> Session
			                marker: String ""
			              screenBuilder: <11> Instantiator<Screen>
			                instantiate(): <12> Screen
			                  session: <10> Session (seen)
			                  stepBuilder: <13> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <14> Screen
			                  session: <10> Session (seen)
			                  stepBuilder: <15> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <16> Step
			              session: <17> Session
			                marker: String ""
			              screenBuilder: <18> Instantiator<Screen>
			                instantiate(): <19> Screen
			                  session: <17> Session (seen)
			                  stepBuilder: <20> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <21> Screen
			          session: <5> Session (seen)
			          stepBuilder: <22> Instantiator<Step>
			            instantiate(): <23> Step
			              session: <24> Session
			                marker: String ""
			              screenBuilder: <25> Instantiator<Screen>
			                instantiate(): <26> Screen
			                  session: <24> Session (seen)
			                  stepBuilder: <27> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <28> Step
			      session: <29> Session
			        marker: String ""
			      screenBuilder: <30> Instantiator<Screen>
			        instantiate(): <31> Screen
			          session: <29> Session (seen)
			          stepBuilder: <32> Instantiator<Step>
			            instantiate(): <33> Step
			              session: <34> Session
			                marker: String ""
			              screenBuilder: <35> Instantiator<Screen>
			                instantiate(): <36> Screen
			                  session: <34> Session (seen)
			                  stepBuilder: <37> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe overridden
			<1> Root
			  session: <2> Session
			    marker: String "session"
			  screenBuilder: <3> Instantiator<Screen>
			    instantiate(): <4> Screen
			      session: <2> Session (seen)
			      stepBuilder: <5> Instantiator<Step>
			        instantiate(): <6> Step
			          session: <7> Session
			            marker: String "step.session"
			          screenBuilder: <8> Instantiator<Screen>
			            instantiate(): <9> Screen
			              session: <7> Session (seen)
			              stepBuilder: <10> Instantiator<Step>
			                instantiate(): <11> Step
			                  session: <12> Session
			                    marker: String "step.session"
			                  screenBuilder: <13> Instantiator<Screen>
			                    instantiate(): <14> Screen
			                      session: <12> Session (seen)
			                      stepBuilder: <15> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                      marker: String "screen"
			                    instantiate() again: <16> Screen
			                      session: <12> Session (seen)
			                      stepBuilder: <17> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                      marker: String "screen"
			                  marker: String "step"
			                instantiate() again: <18> Step
			                  session: <19> Session
			                    marker: String "step.session"
			                  screenBuilder: <20> Instantiator<Screen>
			                    instantiate(): <21> Screen
			                      session: <19> Session (seen)
			                      stepBuilder: <22> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                      marker: String "screen"
			                  marker: String "step"
			              marker: String "screen"
			            instantiate() again: <23> Screen
			              session: <7> Session (seen)
			              stepBuilder: <24> Instantiator<Step>
			                instantiate(): <25> Step
			                  session: <26> Session
			                    marker: String "step.session"
			                  screenBuilder: <27> Instantiator<Screen>
			                    instantiate(): <28> Screen
			                      session: <26> Session (seen)
			                      stepBuilder: <29> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                      marker: String "screen"
			                  marker: String "step"
			              marker: String "screen"
			          marker: String "step"
			        instantiate() again: <30> Step
			          session: <31> Session
			            marker: String "step.session"
			          screenBuilder: <32> Instantiator<Screen>
			            instantiate(): <33> Screen
			              session: <31> Session (seen)
			              stepBuilder: <34> Instantiator<Step>
			                instantiate(): <35> Step
			                  session: <36> Session
			                    marker: String "step.session"
			                  screenBuilder: <37> Instantiator<Screen>
			                    instantiate(): <38> Screen
			                      session: <36> Session (seen)
			                      stepBuilder: <39> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                      marker: String "screen"
			                  marker: String "step"
			              marker: String "screen"
			          marker: String "step"
			      marker: String "screen"
			    instantiate() again: <40> Screen
			      session: <2> Session (seen)
			      stepBuilder: <41> Instantiator<Step>
			        instantiate(): <42> Step
			          session: <43> Session
			            marker: String "step.session"
			          screenBuilder: <44> Instantiator<Screen>
			            instantiate(): <45> Screen
			              session: <43> Session (seen)
			              stepBuilder: <46> Instantiator<Step>
			                instantiate(): <47> Step
			                  session: <48> Session
			                    marker: String "step.session"
			                  screenBuilder: <49> Instantiator<Screen>
			                    instantiate(): <50> Screen
			                      session: <48> Session (seen)
			                      stepBuilder: <51> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                      marker: String "screen"
			                  marker: String "step"
			              marker: String "screen"
			          marker: String "step"
			      marker: String "screen"
			  marker: String ""
			probe overridden.screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate()
			<1> Screen
			  session: <2> Session
			    marker: String "step.session"
			  stepBuilder: <3> Instantiator<Step>
			    instantiate(): <4> Step
			      session: <5> Session
			        marker: String "step.session"
			      screenBuilder: <6> Instantiator<Screen>
			        instantiate(): <7> Screen
			          session: <5> Session (seen)
			          stepBuilder: <8> Instantiator<Step>
			            instantiate(): <9> Step
			              session: <10> Session
			                marker: String "step.session"
			              screenBuilder: <11> Instantiator<Screen>
			                instantiate(): <12> Screen
			                  session: <10> Session (seen)
			                  stepBuilder: <13> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                  marker: String "screen"
			                instantiate() again: <14> Screen
			                  session: <10> Session (seen)
			                  stepBuilder: <15> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                  marker: String "screen"
			              marker: String "step"
			            instantiate() again: <16> Step
			              session: <17> Session
			                marker: String "step.session"
			              screenBuilder: <18> Instantiator<Screen>
			                instantiate(): <19> Screen
			                  session: <17> Session (seen)
			                  stepBuilder: <20> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                  marker: String "screen"
			              marker: String "step"
			          marker: String "screen"
			        instantiate() again: <21> Screen
			          session: <5> Session (seen)
			          stepBuilder: <22> Instantiator<Step>
			            instantiate(): <23> Step
			              session: <24> Session
			                marker: String "step.session"
			              screenBuilder: <25> Instantiator<Screen>
			                instantiate(): <26> Screen
			                  session: <24> Session (seen)
			                  stepBuilder: <27> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                  marker: String "screen"
			              marker: String "step"
			          marker: String "screen"
			      marker: String "step"
			    instantiate() again: <28> Step
			      session: <29> Session
			        marker: String "step.session"
			      screenBuilder: <30> Instantiator<Screen>
			        instantiate(): <31> Screen
			          session: <29> Session (seen)
			          stepBuilder: <32> Instantiator<Step>
			            instantiate(): <33> Step
			              session: <34> Session
			                marker: String "step.session"
			              screenBuilder: <35> Instantiator<Screen>
			                instantiate(): <36> Screen
			                  session: <34> Session (seen)
			                  stepBuilder: <37> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                  marker: String "screen"
			              marker: String "step"
			          marker: String "screen"
			      marker: String "step"
			  marker: String "screen"
			probe overridden.screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate()
			<1> Screen
			  session: <2> Session
			    marker: String "step.session"
			  stepBuilder: <3> Instantiator<Step>
			    instantiate(): <4> Step
			      session: <5> Session
			        marker: String "step.session"
			      screenBuilder: <6> Instantiator<Screen>
			        instantiate(): <7> Screen
			          session: <5> Session (seen)
			          stepBuilder: <8> Instantiator<Step>
			            instantiate(): <9> Step
			              session: <10> Session
			                marker: String "step.session"
			              screenBuilder: <11> Instantiator<Screen>
			                instantiate(): <12> Screen
			                  session: <10> Session (seen)
			                  stepBuilder: <13> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                  marker: String "screen"
			                instantiate() again: <14> Screen
			                  session: <10> Session (seen)
			                  stepBuilder: <15> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                  marker: String "screen"
			              marker: String "step"
			            instantiate() again: <16> Step
			              session: <17> Session
			                marker: String "step.session"
			              screenBuilder: <18> Instantiator<Screen>
			                instantiate(): <19> Screen
			                  session: <17> Session (seen)
			                  stepBuilder: <20> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                  marker: String "screen"
			              marker: String "step"
			          marker: String "screen"
			        instantiate() again: <21> Screen
			          session: <5> Session (seen)
			          stepBuilder: <22> Instantiator<Step>
			            instantiate(): <23> Step
			              session: <24> Session
			                marker: String "step.session"
			              screenBuilder: <25> Instantiator<Screen>
			                instantiate(): <26> Screen
			                  session: <24> Session (seen)
			                  stepBuilder: <27> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                  marker: String "screen"
			              marker: String "step"
			          marker: String "screen"
			      marker: String "step"
			    instantiate() again: <28> Step
			      session: <29> Session
			        marker: String "step.session"
			      screenBuilder: <30> Instantiator<Screen>
			        instantiate(): <31> Screen
			          session: <29> Session (seen)
			          stepBuilder: <32> Instantiator<Step>
			            instantiate(): <33> Step
			              session: <34> Session
			                marker: String "step.session"
			              screenBuilder: <35> Instantiator<Screen>
			                instantiate(): <36> Screen
			                  session: <34> Session (seen)
			                  stepBuilder: <37> Instantiator<Step> (not called: Screen.stepBuilder is being called twice on this path)
			                  marker: String "screen"
			              marker: String "step"
			          marker: String "screen"
			      marker: String "step"
			  marker: String "screen"

			""",
		)
	}

	/// `A`'s body names `Leaf`'s `aBuilder` apart from the root's, which `bBuilder`'s tree closes on, and `Other`'s body
	/// keeps the name of the same variant's function (`cycleBuilderNameShared`).
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenTwoBodiesNameOneVariantsFunctionApart() async throws {
		try await expectValues(
			fixture: [
				"Root.swift": """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable, Marked {
				    public init(aBuilder: Instantiator<A>, other: Other) {
				        self.aBuilder = aBuilder
				        self.other = other
				    }
				    @Instantiated let aBuilder: Instantiator<A>
				    @Instantiated let other: Other
				    public var marker = ""
				}
				""",
				"A.swift": """
				@Instantiable
				public final class A: Instantiable, Marked {
				    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<Leaf>) {
				        self.bBuilder = bBuilder
				        self.aBuilder = aBuilder
				    }
				    @Instantiated let bBuilder: Instantiator<B>
				    @Instantiated let aBuilder: Instantiator<Leaf>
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
				"Other.swift": """
				@Instantiable
				public final class Other: Instantiable, Marked {
				    public init(aBuilder: Instantiator<Leaf>) { self.aBuilder = aBuilder }
				    @Instantiated let aBuilder: Instantiator<Leaf>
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
			],
			probes: [
				DifferentialValueProbe("Root.mock().other.aBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.other", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: .init({ marked(B(aBuilder: $0), \"a.b\") }), aBuilder: { marked(Leaf(), \"a.leaf\") }, { marked(A(bBuilder: $0, aBuilder: $1), \"a\") }), other: .init(aBuilder: { marked(Leaf(), \"other.leaf\") }, { marked(Other(aBuilder: $0), \"other\") }))).other"),
				DifferentialValueProbe(name: "overridden.other.aBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: .init({ marked(B(aBuilder: $0), \"a.b\") }), aBuilder: { marked(Leaf(), \"a.leaf\") }, { marked(A(bBuilder: $0, aBuilder: $1), \"a\") }), other: .init(aBuilder: { marked(Leaf(), \"other.leaf\") }, { marked(Other(aBuilder: $0), \"other\") }))).other.aBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().aBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: .init({ marked(B(aBuilder: $0), \"a.b\") }), aBuilder: { marked(Leaf(), \"a.leaf\") }, { marked(A(bBuilder: $0, aBuilder: $1), \"a\") }), other: .init(aBuilder: { marked(Leaf(), \"other.leaf\") }, { marked(Other(aBuilder: $0), \"other\") }))).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: .init({ marked(B(aBuilder: $0), \"a.b\") }), aBuilder: { marked(Leaf(), \"a.leaf\") }, { marked(A(bBuilder: $0, aBuilder: $1), \"a\") }), other: .init(aBuilder: { marked(Leaf(), \"other.leaf\") }, { marked(Other(aBuilder: $0), \"other\") }))).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()"),
			],
			markers: ["a", "a.b", "a.leaf", "other", "other.leaf"],
			values: """
			probe Root.mock().other.aBuilder.instantiate()
			<1> Leaf
			  marker: String ""
			probe Root.mock().aBuilder.instantiate().aBuilder.instantiate()
			<1> Leaf
			  marker: String ""
			probe Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().aBuilder.instantiate()
			<1> Leaf
			  marker: String ""
			probe Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()
			<1> A
			  bBuilder: <2> Instantiator<B>
			    instantiate(): <3> B
			      aBuilder: <4> Instantiator<A>
			        instantiate(): <5> A
			          bBuilder: <6> Instantiator<B>
			            instantiate(): <7> B
			              aBuilder: <8> Instantiator<A>
			                instantiate(): <9> A
			                  bBuilder: <10> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  aBuilder: <11> Instantiator<Leaf>
			                    instantiate(): <12> Leaf
			                      marker: String ""
			                    instantiate() again: <13> Leaf
			                      marker: String ""
			                  marker: String ""
			                instantiate() again: <14> A
			                  bBuilder: <15> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  aBuilder: <16> Instantiator<Leaf>
			                    instantiate(): <17> Leaf
			                      marker: String ""
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <18> B
			              aBuilder: <19> Instantiator<A>
			                instantiate(): <20> A
			                  bBuilder: <21> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  aBuilder: <22> Instantiator<Leaf>
			                    instantiate(): <23> Leaf
			                      marker: String ""
			                  marker: String ""
			              marker: String ""
			          aBuilder: <24> Instantiator<Leaf>
			            instantiate(): <25> Leaf
			              marker: String ""
			            instantiate() again: <26> Leaf
			              marker: String ""
			          marker: String ""
			        instantiate() again: <27> A
			          bBuilder: <28> Instantiator<B>
			            instantiate(): <29> B
			              aBuilder: <30> Instantiator<A>
			                instantiate(): <31> A
			                  bBuilder: <32> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  aBuilder: <33> Instantiator<Leaf>
			                    instantiate(): <34> Leaf
			                      marker: String ""
			                  marker: String ""
			              marker: String ""
			          aBuilder: <35> Instantiator<Leaf>
			            instantiate(): <36> Leaf
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <37> B
			      aBuilder: <38> Instantiator<A>
			        instantiate(): <39> A
			          bBuilder: <40> Instantiator<B>
			            instantiate(): <41> B
			              aBuilder: <42> Instantiator<A>
			                instantiate(): <43> A
			                  bBuilder: <44> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  aBuilder: <45> Instantiator<Leaf>
			                    instantiate(): <46> Leaf
			                      marker: String ""
			                  marker: String ""
			              marker: String ""
			          aBuilder: <47> Instantiator<Leaf>
			            instantiate(): <48> Leaf
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  aBuilder: <49> Instantiator<Leaf>
			    instantiate(): <50> Leaf
			      marker: String ""
			    instantiate() again: <51> Leaf
			      marker: String ""
			  marker: String ""
			probe overridden.other
			<1> Other
			  aBuilder: <2> Instantiator<Leaf>
			    instantiate(): <3> Leaf
			      marker: String "other.leaf"
			    instantiate() again: <4> Leaf
			      marker: String "other.leaf"
			  marker: String "other"
			probe overridden.other.aBuilder.instantiate()
			<1> Leaf
			  marker: String "other.leaf"
			probe overridden.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().aBuilder.instantiate()
			<1> Leaf
			  marker: String "a.leaf"
			probe overridden.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()
			<1> A
			  bBuilder: <2> Instantiator<B>
			    instantiate(): <3> B
			      aBuilder: <4> Instantiator<A>
			        instantiate(): <5> A
			          bBuilder: <6> Instantiator<B>
			            instantiate(): <7> B
			              aBuilder: <8> Instantiator<A>
			                instantiate(): <9> A
			                  bBuilder: <10> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  aBuilder: <11> Instantiator<Leaf>
			                    instantiate(): <12> Leaf
			                      marker: String "a.leaf"
			                    instantiate() again: <13> Leaf
			                      marker: String "a.leaf"
			                  marker: String "a"
			                instantiate() again: <14> A
			                  bBuilder: <15> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  aBuilder: <16> Instantiator<Leaf>
			                    instantiate(): <17> Leaf
			                      marker: String "a.leaf"
			                  marker: String "a"
			              marker: String "a.b"
			            instantiate() again: <18> B
			              aBuilder: <19> Instantiator<A>
			                instantiate(): <20> A
			                  bBuilder: <21> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  aBuilder: <22> Instantiator<Leaf>
			                    instantiate(): <23> Leaf
			                      marker: String "a.leaf"
			                  marker: String "a"
			              marker: String "a.b"
			          aBuilder: <24> Instantiator<Leaf>
			            instantiate(): <25> Leaf
			              marker: String "a.leaf"
			            instantiate() again: <26> Leaf
			              marker: String "a.leaf"
			          marker: String "a"
			        instantiate() again: <27> A
			          bBuilder: <28> Instantiator<B>
			            instantiate(): <29> B
			              aBuilder: <30> Instantiator<A>
			                instantiate(): <31> A
			                  bBuilder: <32> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  aBuilder: <33> Instantiator<Leaf>
			                    instantiate(): <34> Leaf
			                      marker: String "a.leaf"
			                  marker: String "a"
			              marker: String "a.b"
			          aBuilder: <35> Instantiator<Leaf>
			            instantiate(): <36> Leaf
			              marker: String "a.leaf"
			          marker: String "a"
			      marker: String "a.b"
			    instantiate() again: <37> B
			      aBuilder: <38> Instantiator<A>
			        instantiate(): <39> A
			          bBuilder: <40> Instantiator<B>
			            instantiate(): <41> B
			              aBuilder: <42> Instantiator<A>
			                instantiate(): <43> A
			                  bBuilder: <44> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  aBuilder: <45> Instantiator<Leaf>
			                    instantiate(): <46> Leaf
			                      marker: String "a.leaf"
			                  marker: String "a"
			              marker: String "a.b"
			          aBuilder: <47> Instantiator<Leaf>
			            instantiate(): <48> Leaf
			              marker: String "a.leaf"
			          marker: String "a"
			      marker: String "a.b"
			  aBuilder: <49> Instantiator<Leaf>
			    instantiate(): <50> Leaf
			      marker: String "a.leaf"
			    instantiate() again: <51> Leaf
			      marker: String "a.leaf"
			  marker: String "a"

			""",
		)
	}

	/// The root builds `Other` before `aBuilder`, so the body that names `Leaf`’s `aBuilder` apart is read before the body
	/// that keeps its name: the function takes the name apart in both, in whichever order the bodies are read.
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenTheBodyThatNamesAVariantsFunctionApartIsReadBeforeTheOneThatKeepsItsName() async throws {
		try await expectValues(
			fixture: [
				"Root.swift": """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable, Marked {
				    public init(other: Other, aBuilder: Instantiator<A>) {
				        self.other = other
				        self.aBuilder = aBuilder
				    }
				    @Instantiated let other: Other
				    @Instantiated let aBuilder: Instantiator<A>
				    public var marker = ""
				}
				""",
				"A.swift": """
				@Instantiable
				public final class A: Instantiable, Marked {
				    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<Leaf>) {
				        self.bBuilder = bBuilder
				        self.aBuilder = aBuilder
				    }
				    @Instantiated let bBuilder: Instantiator<B>
				    @Instantiated let aBuilder: Instantiator<Leaf>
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
				"Other.swift": """
				@Instantiable
				public final class Other: Instantiable, Marked {
				    public init(aBuilder: Instantiator<Leaf>) { self.aBuilder = aBuilder }
				    @Instantiated let aBuilder: Instantiator<Leaf>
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
			],
			probes: [
				DifferentialValueProbe("Root.mock().other.aBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.other", expression: "Root.mock(safeDIOverrides: .init(other: .init(aBuilder: { marked(Leaf(), \"other.leaf\") }, { marked(Other(aBuilder: $0), \"other\") }), aBuilder: .init(bBuilder: .init({ marked(B(aBuilder: $0), \"a.b\") }), aBuilder: { marked(Leaf(), \"a.leaf\") }, { marked(A(bBuilder: $0, aBuilder: $1), \"a\") }))).other"),
				DifferentialValueProbe(name: "overridden.other.aBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(other: .init(aBuilder: { marked(Leaf(), \"other.leaf\") }, { marked(Other(aBuilder: $0), \"other\") }), aBuilder: .init(bBuilder: .init({ marked(B(aBuilder: $0), \"a.b\") }), aBuilder: { marked(Leaf(), \"a.leaf\") }, { marked(A(bBuilder: $0, aBuilder: $1), \"a\") }))).other.aBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().aBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(other: .init(aBuilder: { marked(Leaf(), \"other.leaf\") }, { marked(Other(aBuilder: $0), \"other\") }), aBuilder: .init(bBuilder: .init({ marked(B(aBuilder: $0), \"a.b\") }), aBuilder: { marked(Leaf(), \"a.leaf\") }, { marked(A(bBuilder: $0, aBuilder: $1), \"a\") }))).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(other: .init(aBuilder: { marked(Leaf(), \"other.leaf\") }, { marked(Other(aBuilder: $0), \"other\") }), aBuilder: .init(bBuilder: .init({ marked(B(aBuilder: $0), \"a.b\") }), aBuilder: { marked(Leaf(), \"a.leaf\") }, { marked(A(bBuilder: $0, aBuilder: $1), \"a\") }))).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()"),
			],
			markers: ["a", "a.b", "a.leaf", "other", "other.leaf"],
			values: """
			probe Root.mock().other.aBuilder.instantiate()
			<1> Leaf
			  marker: String ""
			probe Root.mock().aBuilder.instantiate().aBuilder.instantiate()
			<1> Leaf
			  marker: String ""
			probe Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().aBuilder.instantiate()
			<1> Leaf
			  marker: String ""
			probe Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()
			<1> A
			  bBuilder: <2> Instantiator<B>
			    instantiate(): <3> B
			      aBuilder: <4> Instantiator<A>
			        instantiate(): <5> A
			          bBuilder: <6> Instantiator<B>
			            instantiate(): <7> B
			              aBuilder: <8> Instantiator<A>
			                instantiate(): <9> A
			                  bBuilder: <10> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  aBuilder: <11> Instantiator<Leaf>
			                    instantiate(): <12> Leaf
			                      marker: String ""
			                    instantiate() again: <13> Leaf
			                      marker: String ""
			                  marker: String ""
			                instantiate() again: <14> A
			                  bBuilder: <15> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  aBuilder: <16> Instantiator<Leaf>
			                    instantiate(): <17> Leaf
			                      marker: String ""
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <18> B
			              aBuilder: <19> Instantiator<A>
			                instantiate(): <20> A
			                  bBuilder: <21> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  aBuilder: <22> Instantiator<Leaf>
			                    instantiate(): <23> Leaf
			                      marker: String ""
			                  marker: String ""
			              marker: String ""
			          aBuilder: <24> Instantiator<Leaf>
			            instantiate(): <25> Leaf
			              marker: String ""
			            instantiate() again: <26> Leaf
			              marker: String ""
			          marker: String ""
			        instantiate() again: <27> A
			          bBuilder: <28> Instantiator<B>
			            instantiate(): <29> B
			              aBuilder: <30> Instantiator<A>
			                instantiate(): <31> A
			                  bBuilder: <32> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  aBuilder: <33> Instantiator<Leaf>
			                    instantiate(): <34> Leaf
			                      marker: String ""
			                  marker: String ""
			              marker: String ""
			          aBuilder: <35> Instantiator<Leaf>
			            instantiate(): <36> Leaf
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <37> B
			      aBuilder: <38> Instantiator<A>
			        instantiate(): <39> A
			          bBuilder: <40> Instantiator<B>
			            instantiate(): <41> B
			              aBuilder: <42> Instantiator<A>
			                instantiate(): <43> A
			                  bBuilder: <44> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  aBuilder: <45> Instantiator<Leaf>
			                    instantiate(): <46> Leaf
			                      marker: String ""
			                  marker: String ""
			              marker: String ""
			          aBuilder: <47> Instantiator<Leaf>
			            instantiate(): <48> Leaf
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  aBuilder: <49> Instantiator<Leaf>
			    instantiate(): <50> Leaf
			      marker: String ""
			    instantiate() again: <51> Leaf
			      marker: String ""
			  marker: String ""
			probe overridden.other
			<1> Other
			  aBuilder: <2> Instantiator<Leaf>
			    instantiate(): <3> Leaf
			      marker: String "other.leaf"
			    instantiate() again: <4> Leaf
			      marker: String "other.leaf"
			  marker: String "other"
			probe overridden.other.aBuilder.instantiate()
			<1> Leaf
			  marker: String "other.leaf"
			probe overridden.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().aBuilder.instantiate()
			<1> Leaf
			  marker: String "a.leaf"
			probe overridden.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()
			<1> A
			  bBuilder: <2> Instantiator<B>
			    instantiate(): <3> B
			      aBuilder: <4> Instantiator<A>
			        instantiate(): <5> A
			          bBuilder: <6> Instantiator<B>
			            instantiate(): <7> B
			              aBuilder: <8> Instantiator<A>
			                instantiate(): <9> A
			                  bBuilder: <10> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  aBuilder: <11> Instantiator<Leaf>
			                    instantiate(): <12> Leaf
			                      marker: String "a.leaf"
			                    instantiate() again: <13> Leaf
			                      marker: String "a.leaf"
			                  marker: String "a"
			                instantiate() again: <14> A
			                  bBuilder: <15> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  aBuilder: <16> Instantiator<Leaf>
			                    instantiate(): <17> Leaf
			                      marker: String "a.leaf"
			                  marker: String "a"
			              marker: String "a.b"
			            instantiate() again: <18> B
			              aBuilder: <19> Instantiator<A>
			                instantiate(): <20> A
			                  bBuilder: <21> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  aBuilder: <22> Instantiator<Leaf>
			                    instantiate(): <23> Leaf
			                      marker: String "a.leaf"
			                  marker: String "a"
			              marker: String "a.b"
			          aBuilder: <24> Instantiator<Leaf>
			            instantiate(): <25> Leaf
			              marker: String "a.leaf"
			            instantiate() again: <26> Leaf
			              marker: String "a.leaf"
			          marker: String "a"
			        instantiate() again: <27> A
			          bBuilder: <28> Instantiator<B>
			            instantiate(): <29> B
			              aBuilder: <30> Instantiator<A>
			                instantiate(): <31> A
			                  bBuilder: <32> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  aBuilder: <33> Instantiator<Leaf>
			                    instantiate(): <34> Leaf
			                      marker: String "a.leaf"
			                  marker: String "a"
			              marker: String "a.b"
			          aBuilder: <35> Instantiator<Leaf>
			            instantiate(): <36> Leaf
			              marker: String "a.leaf"
			          marker: String "a"
			      marker: String "a.b"
			    instantiate() again: <37> B
			      aBuilder: <38> Instantiator<A>
			        instantiate(): <39> A
			          bBuilder: <40> Instantiator<B>
			            instantiate(): <41> B
			              aBuilder: <42> Instantiator<A>
			                instantiate(): <43> A
			                  bBuilder: <44> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  aBuilder: <45> Instantiator<Leaf>
			                    instantiate(): <46> Leaf
			                      marker: String "a.leaf"
			                  marker: String "a"
			              marker: String "a.b"
			          aBuilder: <47> Instantiator<Leaf>
			            instantiate(): <48> Leaf
			              marker: String "a.leaf"
			          marker: String "a"
			      marker: String "a.b"
			  aBuilder: <49> Instantiator<Leaf>
			    instantiate(): <50> Leaf
			      marker: String "a.leaf"
			    instantiate() again: <51> Leaf
			      marker: String "a.leaf"
			  marker: String "a"

			""",
		)
	}

	/// `A`’s body names `Leaf`’s `aBuilder` apart, `__safeDI_aBuilder_Leaf`, which is the name of the function `Other`’s body,
	/// which keeps `Leaf`’s under its label, declares for its `aBuilder_Leaf`: one place cannot take the name apart in
	/// both, so it takes one no body gives any function (approved mock difference 54), and builds the walk’s values.
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValues_whenANameApartMeetsAnotherFunctionOfTheBodyThatKeepsTheVariantsName() async throws {
		try await expectValues(
			fixture: [
				"Root.swift": """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable, Marked {
				    public init(aBuilder: Instantiator<A>, other: Other) {
				        self.aBuilder = aBuilder
				        self.other = other
				    }
				    @Instantiated let aBuilder: Instantiator<A>
				    @Instantiated let other: Other
				    public var marker = ""
				}
				""",
				"A.swift": """
				@Instantiable
				public final class A: Instantiable, Marked {
				    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<Leaf>) {
				        self.bBuilder = bBuilder
				        self.aBuilder = aBuilder
				    }
				    @Instantiated let bBuilder: Instantiator<B>
				    @Instantiated let aBuilder: Instantiator<Leaf>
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
				"Other.swift": """
				@Instantiable
				public final class Other: Instantiable, Marked {
				    public init(aBuilder: Instantiator<Leaf>, aBuilder_Leaf: Instantiator<Twig>) {
				        self.aBuilder = aBuilder
				        self.aBuilder_Leaf = aBuilder_Leaf
				    }
				    @Instantiated let aBuilder: Instantiator<Leaf>
				    @Instantiated let aBuilder_Leaf: Instantiator<Twig>
				    public var marker = ""
				}
				""",
				"Twig.swift": """
				@Instantiable
				public final class Twig: Instantiable, Marked {
				    public init() {}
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
			],
			probes: [
				DifferentialValueProbe(name: "defaults.aBuilder.instantiate().aBuilder.instantiate()", expression: "Root.mock().aBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.aBuilder.instantiate().aBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(aBuilder: { marked(Leaf(), \"a.leaf\") }), other: .init(aBuilder: { marked(Leaf(), \"other.leaf\") }, aBuilder_Leaf: { marked(Twig(), \"other.twig\") }))).aBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().aBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(aBuilder: { marked(Leaf(), \"a.leaf\") }), other: .init(aBuilder: { marked(Leaf(), \"other.leaf\") }, aBuilder_Leaf: { marked(Twig(), \"other.twig\") }))).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.other.aBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(aBuilder: { marked(Leaf(), \"a.leaf\") }), other: .init(aBuilder: { marked(Leaf(), \"other.leaf\") }, aBuilder_Leaf: { marked(Twig(), \"other.twig\") }))).other.aBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.other.aBuilder_Leaf.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(aBuilder: { marked(Leaf(), \"a.leaf\") }), other: .init(aBuilder: { marked(Leaf(), \"other.leaf\") }, aBuilder_Leaf: { marked(Twig(), \"other.twig\") }))).other.aBuilder_Leaf.instantiate()"),
			],
			markers: ["a.leaf", "other.leaf", "other.twig"],
			values: """
			probe defaults.aBuilder.instantiate().aBuilder.instantiate()
			<1> Leaf
			  marker: String ""
			probe overridden.aBuilder.instantiate().aBuilder.instantiate()
			<1> Leaf
			  marker: String "a.leaf"
			probe overridden.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().aBuilder.instantiate()
			<1> Leaf
			  marker: String "a.leaf"
			probe overridden.other.aBuilder.instantiate()
			<1> Leaf
			  marker: String "other.leaf"
			probe overridden.other.aBuilder_Leaf.instantiate()
			<1> Twig
			  marker: String "other.twig"

			""",
		)
	}

	/// `Screen`'s function takes `session`, which `Step` declares again before the call that closes the cycle: `Root` and
	/// `Hub`, which takes no places, each enter the cycle handing their own, and `Mid`, between `Screen` and `Step`, reads
	/// the one its `Screen` took, on every lap from either entry.
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenCycleTakesParameterFromEachEntryAndTypeBetweenReadsIt() async throws {
		try await expectValues(
			fixture: [
				"Root.swift": """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable, Marked {
				    public init(session: Session, screenBuilder: Instantiator<Screen>, hubBuilder: Instantiator<Hub>) {
				        self.session = session
				        self.screenBuilder = screenBuilder
				        self.hubBuilder = hubBuilder
				    }
				    @Instantiated let session: Session
				    @Instantiated let screenBuilder: Instantiator<Screen>
				    @Instantiated let hubBuilder: Instantiator<Hub>
				    public var marker = ""
				}
				""",
				"Session.swift": """
				@Instantiable
				public final class Session: Instantiable, Marked {
				    public init() {}
				    public var marker = ""
				}
				""",
				"Hub.swift": """
				@Instantiable
				public final class Hub: Instantiable, Marked {
				    public init(session: Session, screenBuilder: Instantiator<Screen>) {
				        self.session = session
				        self.screenBuilder = screenBuilder
				    }
				    @Instantiated let session: Session
				    @Instantiated let screenBuilder: Instantiator<Screen>
				    public var marker = ""
				}
				""",
				"Screen.swift": """
				@Instantiable
				public final class Screen: Instantiable, Marked {
				    public init(session: Session, midBuilder: Instantiator<Mid>) {
				        self.session = session
				        self.midBuilder = midBuilder
				    }
				    @Received let session: Session
				    @Instantiated let midBuilder: Instantiator<Mid>
				    public var marker = ""
				}
				""",
				"Mid.swift": """
				@Instantiable
				public final class Mid: Instantiable, Marked {
				    public init(session: Session, stepBuilder: Instantiator<Step>) {
				        self.session = session
				        self.stepBuilder = stepBuilder
				    }
				    @Received let session: Session
				    @Instantiated let stepBuilder: Instantiator<Step>
				    public var marker = ""
				}
				""",
				"Step.swift": """
				@Instantiable
				public final class Step: Instantiable, Marked {
				    public init(session: Session, screenBuilder: Instantiator<Screen>) {
				        self.session = session
				        self.screenBuilder = screenBuilder
				    }
				    @Instantiated let session: Session
				    @Instantiated let screenBuilder: Instantiator<Screen>
				    public var marker = ""
				}
				""",
			],
			probes: [
				DifferentialValueProbe("Root.mock().screenBuilder.instantiate().midBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().midBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().hubBuilder.instantiate().screenBuilder.instantiate().midBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().midBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.screenBuilder.instantiate().midBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: \(Self.parameterOverrides)).screenBuilder.instantiate().midBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.hubBuilder.instantiate().screenBuilder.instantiate().midBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: \(Self.parameterOverrides)).hubBuilder.instantiate().screenBuilder.instantiate().midBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.screenBuilder.instantiate().midBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().midBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: \(Self.parameterOverrides)).screenBuilder.instantiate().midBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().midBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.hubBuilder.instantiate().screenBuilder.instantiate().midBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().midBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: \(Self.parameterOverrides)).hubBuilder.instantiate().screenBuilder.instantiate().midBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().midBuilder.instantiate()"),
			],
			markers: ["session", "hub.session", "step.session"],
			// The values run to 731 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
			values: "sha256 ddbfac3e3ad5ad50ba126911617f61ae5b8c32248e5bd7ad624a3ee736dba2dc, 731 lines",
		)
	}

	/// `B`, on the cycle of `A` and `B`, receives `session` only if available, so its variants key it as an optional
	/// parameter (`cycleVariantsPartitionApart`): every lap's `B` holds the root's `session`.
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenCycleMemberReceivesValueOnlyIfAvailable() async throws {
		try await expectValues(
			fixture: [
				"Root.swift": """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable, Marked {
				    public init(session: Session, aBuilder: Instantiator<A>) {
				        self.session = session
				        self.aBuilder = aBuilder
				    }
				    @Instantiated let session: Session
				    @Instantiated let aBuilder: Instantiator<A>
				    public var marker = ""
				}
				""",
				"Session.swift": """
				@Instantiable
				public final class Session: Instantiable, Marked {
				    public init() {}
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
				    public init(session: Session?, aBuilder: Instantiator<A>) {
				        self.session = session
				        self.aBuilder = aBuilder
				    }
				    @Received(onlyIfAvailable: true) let session: Session?
				    @Instantiated let aBuilder: Instantiator<A>
				    public var marker = ""
				}
				""",
			],
			probes: [
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(session: { marked(Session(), \"session\") }, aBuilder: .init(bBuilder: .init({ marked(B(session: $0, aBuilder: $1), \"a.b\") }), { marked(A(bBuilder: $0), \"a\") }))).aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(session: { marked(Session(), \"session\") }, aBuilder: .init(bBuilder: .init({ marked(B(session: $0, aBuilder: $1), \"a.b\") }), { marked(A(bBuilder: $0), \"a\") }))).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
			],
			markers: ["session", "a", "a.b"],
			values: """
			probe Root.mock().aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  session: <2> Session
			    marker: String ""
			  aBuilder: <3> Instantiator<A>
			    instantiate(): <4> A
			      bBuilder: <5> Instantiator<B>
			        instantiate(): <6> B
			          session: <2> Session (seen)
			          aBuilder: <7> Instantiator<A>
			            instantiate(): <8> A
			              bBuilder: <9> Instantiator<B>
			                instantiate(): <10> B
			                  session: <2> Session (seen)
			                  aBuilder: <11> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <12> B
			                  session: <2> Session (seen)
			                  aBuilder: <13> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <14> A
			              bBuilder: <15> Instantiator<B>
			                instantiate(): <16> B
			                  session: <2> Session (seen)
			                  aBuilder: <17> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <18> B
			          session: <2> Session (seen)
			          aBuilder: <19> Instantiator<A>
			            instantiate(): <20> A
			              bBuilder: <21> Instantiator<B>
			                instantiate(): <22> B
			                  session: <2> Session (seen)
			                  aBuilder: <23> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <24> A
			      bBuilder: <25> Instantiator<B>
			        instantiate(): <26> B
			          session: <2> Session (seen)
			          aBuilder: <27> Instantiator<A>
			            instantiate(): <28> A
			              bBuilder: <29> Instantiator<B>
			                instantiate(): <30> B
			                  session: <2> Session (seen)
			                  aBuilder: <31> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  session: <2> Session
			    marker: String ""
			  aBuilder: <3> Instantiator<A>
			    instantiate(): <4> A
			      bBuilder: <5> Instantiator<B>
			        instantiate(): <6> B
			          session: <2> Session (seen)
			          aBuilder: <7> Instantiator<A>
			            instantiate(): <8> A
			              bBuilder: <9> Instantiator<B>
			                instantiate(): <10> B
			                  session: <2> Session (seen)
			                  aBuilder: <11> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <12> B
			                  session: <2> Session (seen)
			                  aBuilder: <13> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <14> A
			              bBuilder: <15> Instantiator<B>
			                instantiate(): <16> B
			                  session: <2> Session (seen)
			                  aBuilder: <17> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <18> B
			          session: <2> Session (seen)
			          aBuilder: <19> Instantiator<A>
			            instantiate(): <20> A
			              bBuilder: <21> Instantiator<B>
			                instantiate(): <22> B
			                  session: <2> Session (seen)
			                  aBuilder: <23> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <24> A
			      bBuilder: <25> Instantiator<B>
			        instantiate(): <26> B
			          session: <2> Session (seen)
			          aBuilder: <27> Instantiator<A>
			            instantiate(): <28> A
			              bBuilder: <29> Instantiator<B>
			                instantiate(): <30> B
			                  session: <2> Session (seen)
			                  aBuilder: <31> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  session: <2> Session
			    marker: String ""
			  aBuilder: <3> Instantiator<A>
			    instantiate(): <4> A
			      bBuilder: <5> Instantiator<B>
			        instantiate(): <6> B
			          session: <2> Session (seen)
			          aBuilder: <7> Instantiator<A>
			            instantiate(): <8> A
			              bBuilder: <9> Instantiator<B>
			                instantiate(): <10> B
			                  session: <2> Session (seen)
			                  aBuilder: <11> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <12> B
			                  session: <2> Session (seen)
			                  aBuilder: <13> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <14> A
			              bBuilder: <15> Instantiator<B>
			                instantiate(): <16> B
			                  session: <2> Session (seen)
			                  aBuilder: <17> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <18> B
			          session: <2> Session (seen)
			          aBuilder: <19> Instantiator<A>
			            instantiate(): <20> A
			              bBuilder: <21> Instantiator<B>
			                instantiate(): <22> B
			                  session: <2> Session (seen)
			                  aBuilder: <23> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <24> A
			      bBuilder: <25> Instantiator<B>
			        instantiate(): <26> B
			          session: <2> Session (seen)
			          aBuilder: <27> Instantiator<A>
			            instantiate(): <28> A
			              bBuilder: <29> Instantiator<B>
			                instantiate(): <30> B
			                  session: <2> Session (seen)
			                  aBuilder: <31> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe overridden.aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  session: <2> Session
			    marker: String "session"
			  aBuilder: <3> Instantiator<A>
			    instantiate(): <4> A
			      bBuilder: <5> Instantiator<B>
			        instantiate(): <6> B
			          session: <2> Session (seen)
			          aBuilder: <7> Instantiator<A>
			            instantiate(): <8> A
			              bBuilder: <9> Instantiator<B>
			                instantiate(): <10> B
			                  session: <2> Session (seen)
			                  aBuilder: <11> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			                instantiate() again: <12> B
			                  session: <2> Session (seen)
			                  aBuilder: <13> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			            instantiate() again: <14> A
			              bBuilder: <15> Instantiator<B>
			                instantiate(): <16> B
			                  session: <2> Session (seen)
			                  aBuilder: <17> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			          marker: String "a.b"
			        instantiate() again: <18> B
			          session: <2> Session (seen)
			          aBuilder: <19> Instantiator<A>
			            instantiate(): <20> A
			              bBuilder: <21> Instantiator<B>
			                instantiate(): <22> B
			                  session: <2> Session (seen)
			                  aBuilder: <23> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			          marker: String "a.b"
			      marker: String "a"
			    instantiate() again: <24> A
			      bBuilder: <25> Instantiator<B>
			        instantiate(): <26> B
			          session: <2> Session (seen)
			          aBuilder: <27> Instantiator<A>
			            instantiate(): <28> A
			              bBuilder: <29> Instantiator<B>
			                instantiate(): <30> B
			                  session: <2> Session (seen)
			                  aBuilder: <31> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			          marker: String "a.b"
			      marker: String "a"
			  marker: String "a.b"
			probe overridden.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  session: <2> Session
			    marker: String "session"
			  aBuilder: <3> Instantiator<A>
			    instantiate(): <4> A
			      bBuilder: <5> Instantiator<B>
			        instantiate(): <6> B
			          session: <2> Session (seen)
			          aBuilder: <7> Instantiator<A>
			            instantiate(): <8> A
			              bBuilder: <9> Instantiator<B>
			                instantiate(): <10> B
			                  session: <2> Session (seen)
			                  aBuilder: <11> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			                instantiate() again: <12> B
			                  session: <2> Session (seen)
			                  aBuilder: <13> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			            instantiate() again: <14> A
			              bBuilder: <15> Instantiator<B>
			                instantiate(): <16> B
			                  session: <2> Session (seen)
			                  aBuilder: <17> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			          marker: String "a.b"
			        instantiate() again: <18> B
			          session: <2> Session (seen)
			          aBuilder: <19> Instantiator<A>
			            instantiate(): <20> A
			              bBuilder: <21> Instantiator<B>
			                instantiate(): <22> B
			                  session: <2> Session (seen)
			                  aBuilder: <23> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			          marker: String "a.b"
			      marker: String "a"
			    instantiate() again: <24> A
			      bBuilder: <25> Instantiator<B>
			        instantiate(): <26> B
			          session: <2> Session (seen)
			          aBuilder: <27> Instantiator<A>
			            instantiate(): <28> A
			              bBuilder: <29> Instantiator<B>
			                instantiate(): <30> B
			                  session: <2> Session (seen)
			                  aBuilder: <31> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			          marker: String "a.b"
			      marker: String "a"
			  marker: String "a.b"

			""",
		)
	}

	/// `B`, on the cycle of `B` and `C`, receives `session` only if available, and is built beneath `Root`, where the mock
	/// binds its override of the receive, an optional, and beneath `A`, which instantiates `session`. An optional or its
	/// value is a difference one optional parameter carries, so `B` has one variant, whose function takes `session` as that
	/// parameter and hands it on around the cycle.
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenCycleMemberReceivesValueOnlyIfAvailableWhereOnlySomePathsDeclareIt() async throws {
		try await expectValues(
			fixture: [
				"Root.swift": """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable, Marked {
				    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {
				        self.bBuilder = bBuilder
				        self.aBuilder = aBuilder
				    }
				    @Instantiated let bBuilder: Instantiator<B>
				    @Instantiated let aBuilder: Instantiator<A>
				    public var marker = ""
				}
				""",
				"Session.swift": """
				@Instantiable
				public final class Session: Instantiable, Marked {
				    public init() {}
				    public var marker = ""
				}
				""",
				"A.swift": """
				@Instantiable
				public final class A: Instantiable, Marked {
				    public init(session: Session, bBuilder: Instantiator<B>) {
				        self.session = session
				        self.bBuilder = bBuilder
				    }
				    @Instantiated let session: Session
				    @Instantiated let bBuilder: Instantiator<B>
				    public var marker = ""
				}
				""",
				"B.swift": """
				@Instantiable
				public final class B: Instantiable, Marked {
				    public init(session: Session?, cBuilder: Instantiator<C>) {
				        self.session = session
				        self.cBuilder = cBuilder
				    }
				    @Received(onlyIfAvailable: true) let session: Session?
				    @Instantiated let cBuilder: Instantiator<C>
				    public var marker = ""
				}
				""",
				"C.swift": """
				@Instantiable
				public final class C: Instantiable, Marked {
				    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder }
				    @Instantiated let bBuilder: Instantiator<B>
				    public var marker = ""
				}
				""",
			],
			probes: [
				DifferentialValueProbe("Root.mock().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(session: { marked(Session(), \"a.session\") }), session: marked(Session(), \"session\"))).bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(session: { marked(Session(), \"a.session\") }), session: marked(Session(), \"session\"))).aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()"),
			],
			markers: ["session", "a.session"],
			values: """
			probe Root.mock().bBuilder.instantiate()
			<1> B
			  session: nil
			  cBuilder: <2> Instantiator<C>
			    instantiate(): <3> C
			      bBuilder: <4> Instantiator<B>
			        instantiate(): <5> B
			          session: nil
			          cBuilder: <6> Instantiator<C>
			            instantiate(): <7> C
			              bBuilder: <8> Instantiator<B>
			                instantiate(): <9> B
			                  session: nil
			                  cBuilder: <10> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <11> B
			                  session: nil
			                  cBuilder: <12> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <13> C
			              bBuilder: <14> Instantiator<B>
			                instantiate(): <15> B
			                  session: nil
			                  cBuilder: <16> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <17> B
			          session: nil
			          cBuilder: <18> Instantiator<C>
			            instantiate(): <19> C
			              bBuilder: <20> Instantiator<B>
			                instantiate(): <21> B
			                  session: nil
			                  cBuilder: <22> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <23> C
			      bBuilder: <24> Instantiator<B>
			        instantiate(): <25> B
			          session: nil
			          cBuilder: <26> Instantiator<C>
			            instantiate(): <27> C
			              bBuilder: <28> Instantiator<B>
			                instantiate(): <29> B
			                  session: nil
			                  cBuilder: <30> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe Root.mock().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  session: nil
			  cBuilder: <2> Instantiator<C>
			    instantiate(): <3> C
			      bBuilder: <4> Instantiator<B>
			        instantiate(): <5> B
			          session: nil
			          cBuilder: <6> Instantiator<C>
			            instantiate(): <7> C
			              bBuilder: <8> Instantiator<B>
			                instantiate(): <9> B
			                  session: nil
			                  cBuilder: <10> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <11> B
			                  session: nil
			                  cBuilder: <12> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <13> C
			              bBuilder: <14> Instantiator<B>
			                instantiate(): <15> B
			                  session: nil
			                  cBuilder: <16> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <17> B
			          session: nil
			          cBuilder: <18> Instantiator<C>
			            instantiate(): <19> C
			              bBuilder: <20> Instantiator<B>
			                instantiate(): <21> B
			                  session: nil
			                  cBuilder: <22> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <23> C
			      bBuilder: <24> Instantiator<B>
			        instantiate(): <25> B
			          session: nil
			          cBuilder: <26> Instantiator<C>
			            instantiate(): <27> C
			              bBuilder: <28> Instantiator<B>
			                instantiate(): <29> B
			                  session: nil
			                  cBuilder: <30> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe Root.mock().aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  session: <2> Session
			    marker: String ""
			  cBuilder: <3> Instantiator<C>
			    instantiate(): <4> C
			      bBuilder: <5> Instantiator<B>
			        instantiate(): <6> B
			          session: <2> Session (seen)
			          cBuilder: <7> Instantiator<C>
			            instantiate(): <8> C
			              bBuilder: <9> Instantiator<B>
			                instantiate(): <10> B
			                  session: <2> Session (seen)
			                  cBuilder: <11> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <12> B
			                  session: <2> Session (seen)
			                  cBuilder: <13> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <14> C
			              bBuilder: <15> Instantiator<B>
			                instantiate(): <16> B
			                  session: <2> Session (seen)
			                  cBuilder: <17> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <18> B
			          session: <2> Session (seen)
			          cBuilder: <19> Instantiator<C>
			            instantiate(): <20> C
			              bBuilder: <21> Instantiator<B>
			                instantiate(): <22> B
			                  session: <2> Session (seen)
			                  cBuilder: <23> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <24> C
			      bBuilder: <25> Instantiator<B>
			        instantiate(): <26> B
			          session: <2> Session (seen)
			          cBuilder: <27> Instantiator<C>
			            instantiate(): <28> C
			              bBuilder: <29> Instantiator<B>
			                instantiate(): <30> B
			                  session: <2> Session (seen)
			                  cBuilder: <31> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe Root.mock().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  session: <2> Session
			    marker: String ""
			  cBuilder: <3> Instantiator<C>
			    instantiate(): <4> C
			      bBuilder: <5> Instantiator<B>
			        instantiate(): <6> B
			          session: <2> Session (seen)
			          cBuilder: <7> Instantiator<C>
			            instantiate(): <8> C
			              bBuilder: <9> Instantiator<B>
			                instantiate(): <10> B
			                  session: <2> Session (seen)
			                  cBuilder: <11> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <12> B
			                  session: <2> Session (seen)
			                  cBuilder: <13> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <14> C
			              bBuilder: <15> Instantiator<B>
			                instantiate(): <16> B
			                  session: <2> Session (seen)
			                  cBuilder: <17> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <18> B
			          session: <2> Session (seen)
			          cBuilder: <19> Instantiator<C>
			            instantiate(): <20> C
			              bBuilder: <21> Instantiator<B>
			                instantiate(): <22> B
			                  session: <2> Session (seen)
			                  cBuilder: <23> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <24> C
			      bBuilder: <25> Instantiator<B>
			        instantiate(): <26> B
			          session: <2> Session (seen)
			          cBuilder: <27> Instantiator<C>
			            instantiate(): <28> C
			              bBuilder: <29> Instantiator<B>
			                instantiate(): <30> B
			                  session: <2> Session (seen)
			                  cBuilder: <31> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe overridden.bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  session: <2> Session
			    marker: String "session"
			  cBuilder: <3> Instantiator<C>
			    instantiate(): <4> C
			      bBuilder: <5> Instantiator<B>
			        instantiate(): <6> B
			          session: <2> Session (seen)
			          cBuilder: <7> Instantiator<C>
			            instantiate(): <8> C
			              bBuilder: <9> Instantiator<B>
			                instantiate(): <10> B
			                  session: <2> Session (seen)
			                  cBuilder: <11> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <12> B
			                  session: <2> Session (seen)
			                  cBuilder: <13> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <14> C
			              bBuilder: <15> Instantiator<B>
			                instantiate(): <16> B
			                  session: <2> Session (seen)
			                  cBuilder: <17> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <18> B
			          session: <2> Session (seen)
			          cBuilder: <19> Instantiator<C>
			            instantiate(): <20> C
			              bBuilder: <21> Instantiator<B>
			                instantiate(): <22> B
			                  session: <2> Session (seen)
			                  cBuilder: <23> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <24> C
			      bBuilder: <25> Instantiator<B>
			        instantiate(): <26> B
			          session: <2> Session (seen)
			          cBuilder: <27> Instantiator<C>
			            instantiate(): <28> C
			              bBuilder: <29> Instantiator<B>
			                instantiate(): <30> B
			                  session: <2> Session (seen)
			                  cBuilder: <31> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe overridden.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  session: <2> Session
			    marker: String "a.session"
			  cBuilder: <3> Instantiator<C>
			    instantiate(): <4> C
			      bBuilder: <5> Instantiator<B>
			        instantiate(): <6> B
			          session: <2> Session (seen)
			          cBuilder: <7> Instantiator<C>
			            instantiate(): <8> C
			              bBuilder: <9> Instantiator<B>
			                instantiate(): <10> B
			                  session: <2> Session (seen)
			                  cBuilder: <11> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <12> B
			                  session: <2> Session (seen)
			                  cBuilder: <13> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <14> C
			              bBuilder: <15> Instantiator<B>
			                instantiate(): <16> B
			                  session: <2> Session (seen)
			                  cBuilder: <17> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <18> B
			          session: <2> Session (seen)
			          cBuilder: <19> Instantiator<C>
			            instantiate(): <20> C
			              bBuilder: <21> Instantiator<B>
			                instantiate(): <22> B
			                  session: <2> Session (seen)
			                  cBuilder: <23> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <24> C
			      bBuilder: <25> Instantiator<B>
			        instantiate(): <26> B
			          session: <2> Session (seen)
			          cBuilder: <27> Instantiator<C>
			            instantiate(): <28> C
			              bBuilder: <29> Instantiator<B>
			                instantiate(): <30> B
			                  session: <2> Session (seen)
			                  cBuilder: <31> Instantiator<C> (not called: B.cBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""

			""",
		)
	}

	/// `Root` builds `b` by value, and `A`, on the cycle `b` closes, builds it again as a `LazilyInstantiated`: one cycle
	/// identity built both ways, whose lazy call closes the cycle on the place by value above it, as today’s tree closes it.
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenCycleIdentityIsBuiltLazilyAndByValue() async throws {
		try await expectValues(
			fixture: [
				"Root.swift": """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable, Marked {
				    public init(b: B) { self.b = b }
				    @Instantiated let b: B
				    public var marker = ""
				}
				""",
				"A.swift": """
				@Instantiable
				public final class A: Instantiable, Marked {
				    public init(b: LazilyInstantiated<B>) { self.b = b }
				    @Instantiated let b: LazilyInstantiated<B>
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
			],
			probes: [
				DifferentialValueProbe("Root.mock().b.aBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().b.aBuilder.instantiate().b.instance.aBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().b.aBuilder.instantiate().b.instance.aBuilder.instantiate().b.instance.aBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.b.aBuilder.instantiate().b.instance.aBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(b: .init({ marked(B(aBuilder: $0), \"b\") }))).b.aBuilder.instantiate().b.instance.aBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.b.aBuilder.instantiate().b.instance.aBuilder.instantiate().b.instance.aBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(b: .init({ marked(B(aBuilder: $0), \"b\") }))).b.aBuilder.instantiate().b.instance.aBuilder.instantiate().b.instance.aBuilder.instantiate()"),
			],
			markers: ["b"],
			values: """
			probe Root.mock().b.aBuilder.instantiate()
			<1> A
			  b: <2> LazilyInstantiated<B> (instance read last)
			  marker: String ""
			<2>.instance: <3> B
			  aBuilder: <4> Instantiator<A>
			    instantiate(): <5> A
			      b: <6> LazilyInstantiated<B> (instance read last)
			      marker: String ""
			    instantiate() again: <7> A
			      b: <8> LazilyInstantiated<B> (instance read last)
			      marker: String ""
			  marker: String ""
			<6>.instance: <9> B
			  aBuilder: <10> Instantiator<A>
			    instantiate(): <11> A
			      b: <12> LazilyInstantiated<B> (instance not read: A.b is being read twice on this path)
			      marker: String ""
			    instantiate() again: <13> A
			      b: <14> LazilyInstantiated<B> (instance not read: A.b is being read twice on this path)
			      marker: String ""
			  marker: String ""
			<8>.instance: <15> B
			  aBuilder: <16> Instantiator<A>
			    instantiate(): <17> A
			      b: <18> LazilyInstantiated<B> (instance not read: A.b is being read twice on this path)
			      marker: String ""
			  marker: String ""
			probe Root.mock().b.aBuilder.instantiate().b.instance.aBuilder.instantiate()
			<1> A
			  b: <2> LazilyInstantiated<B> (instance read last)
			  marker: String ""
			<2>.instance: <3> B
			  aBuilder: <4> Instantiator<A>
			    instantiate(): <5> A
			      b: <6> LazilyInstantiated<B> (instance read last)
			      marker: String ""
			    instantiate() again: <7> A
			      b: <8> LazilyInstantiated<B> (instance read last)
			      marker: String ""
			  marker: String ""
			<6>.instance: <9> B
			  aBuilder: <10> Instantiator<A>
			    instantiate(): <11> A
			      b: <12> LazilyInstantiated<B> (instance not read: A.b is being read twice on this path)
			      marker: String ""
			    instantiate() again: <13> A
			      b: <14> LazilyInstantiated<B> (instance not read: A.b is being read twice on this path)
			      marker: String ""
			  marker: String ""
			<8>.instance: <15> B
			  aBuilder: <16> Instantiator<A>
			    instantiate(): <17> A
			      b: <18> LazilyInstantiated<B> (instance not read: A.b is being read twice on this path)
			      marker: String ""
			  marker: String ""
			probe Root.mock().b.aBuilder.instantiate().b.instance.aBuilder.instantiate().b.instance.aBuilder.instantiate()
			<1> A
			  b: <2> LazilyInstantiated<B> (instance read last)
			  marker: String ""
			<2>.instance: <3> B
			  aBuilder: <4> Instantiator<A>
			    instantiate(): <5> A
			      b: <6> LazilyInstantiated<B> (instance read last)
			      marker: String ""
			    instantiate() again: <7> A
			      b: <8> LazilyInstantiated<B> (instance read last)
			      marker: String ""
			  marker: String ""
			<6>.instance: <9> B
			  aBuilder: <10> Instantiator<A>
			    instantiate(): <11> A
			      b: <12> LazilyInstantiated<B> (instance not read: A.b is being read twice on this path)
			      marker: String ""
			    instantiate() again: <13> A
			      b: <14> LazilyInstantiated<B> (instance not read: A.b is being read twice on this path)
			      marker: String ""
			  marker: String ""
			<8>.instance: <15> B
			  aBuilder: <16> Instantiator<A>
			    instantiate(): <17> A
			      b: <18> LazilyInstantiated<B> (instance not read: A.b is being read twice on this path)
			      marker: String ""
			  marker: String ""
			probe overridden.b.aBuilder.instantiate().b.instance.aBuilder.instantiate()
			<1> A
			  b: <2> LazilyInstantiated<B> (instance read last)
			  marker: String ""
			<2>.instance: <3> B
			  aBuilder: <4> Instantiator<A>
			    instantiate(): <5> A
			      b: <6> LazilyInstantiated<B> (instance read last)
			      marker: String ""
			    instantiate() again: <7> A
			      b: <8> LazilyInstantiated<B> (instance read last)
			      marker: String ""
			  marker: String "b"
			<6>.instance: <9> B
			  aBuilder: <10> Instantiator<A>
			    instantiate(): <11> A
			      b: <12> LazilyInstantiated<B> (instance not read: A.b is being read twice on this path)
			      marker: String ""
			    instantiate() again: <13> A
			      b: <14> LazilyInstantiated<B> (instance not read: A.b is being read twice on this path)
			      marker: String ""
			  marker: String "b"
			<8>.instance: <15> B
			  aBuilder: <16> Instantiator<A>
			    instantiate(): <17> A
			      b: <18> LazilyInstantiated<B> (instance not read: A.b is being read twice on this path)
			      marker: String ""
			  marker: String "b"
			probe overridden.b.aBuilder.instantiate().b.instance.aBuilder.instantiate().b.instance.aBuilder.instantiate()
			<1> A
			  b: <2> LazilyInstantiated<B> (instance read last)
			  marker: String ""
			<2>.instance: <3> B
			  aBuilder: <4> Instantiator<A>
			    instantiate(): <5> A
			      b: <6> LazilyInstantiated<B> (instance read last)
			      marker: String ""
			    instantiate() again: <7> A
			      b: <8> LazilyInstantiated<B> (instance read last)
			      marker: String ""
			  marker: String "b"
			<6>.instance: <9> B
			  aBuilder: <10> Instantiator<A>
			    instantiate(): <11> A
			      b: <12> LazilyInstantiated<B> (instance not read: A.b is being read twice on this path)
			      marker: String ""
			    instantiate() again: <13> A
			      b: <14> LazilyInstantiated<B> (instance not read: A.b is being read twice on this path)
			      marker: String ""
			  marker: String "b"
			<8>.instance: <15> B
			  aBuilder: <16> Instantiator<A>
			    instantiate(): <17> A
			      b: <18> LazilyInstantiated<B> (instance not read: A.b is being read twice on this path)
			      marker: String ""
			  marker: String "b"

			""",
		)
	}

	/// `B` is built in a `@Sendable` function, from which the call that closes the cycle refers to `A`'s function, so the
	/// places a lap enters are handed through a `@Sendable` function.
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenCycleClosesInsideSendableFunction() async throws {
		try await expectValues(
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
			],
			probes: [
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: .init({ marked(B(aBuilder: $0), \"a.b\") }), { marked(A(bBuilder: $0), \"a\") }))).aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: .init({ marked(B(aBuilder: $0), \"a.b\") }), { marked(A(bBuilder: $0), \"a\") }))).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()"),
			],
			markers: ["a", "a.b"],
			values: """
			probe Root.mock().aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  aBuilder: <2> Instantiator<A>
			    instantiate(): <3> A
			      bBuilder: <4> SendableInstantiator<B>
			        instantiate(): <5> B
			          aBuilder: <6> Instantiator<A>
			            instantiate(): <7> A
			              bBuilder: <8> SendableInstantiator<B>
			                instantiate(): <9> B
			                  aBuilder: <10> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <11> B
			                  aBuilder: <12> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <13> A
			              bBuilder: <14> SendableInstantiator<B>
			                instantiate(): <15> B
			                  aBuilder: <16> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <17> B
			          aBuilder: <18> Instantiator<A>
			            instantiate(): <19> A
			              bBuilder: <20> SendableInstantiator<B>
			                instantiate(): <21> B
			                  aBuilder: <22> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <23> A
			      bBuilder: <24> SendableInstantiator<B>
			        instantiate(): <25> B
			          aBuilder: <26> Instantiator<A>
			            instantiate(): <27> A
			              bBuilder: <28> SendableInstantiator<B>
			                instantiate(): <29> B
			                  aBuilder: <30> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  aBuilder: <2> Instantiator<A>
			    instantiate(): <3> A
			      bBuilder: <4> SendableInstantiator<B>
			        instantiate(): <5> B
			          aBuilder: <6> Instantiator<A>
			            instantiate(): <7> A
			              bBuilder: <8> SendableInstantiator<B>
			                instantiate(): <9> B
			                  aBuilder: <10> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <11> B
			                  aBuilder: <12> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <13> A
			              bBuilder: <14> SendableInstantiator<B>
			                instantiate(): <15> B
			                  aBuilder: <16> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <17> B
			          aBuilder: <18> Instantiator<A>
			            instantiate(): <19> A
			              bBuilder: <20> SendableInstantiator<B>
			                instantiate(): <21> B
			                  aBuilder: <22> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <23> A
			      bBuilder: <24> SendableInstantiator<B>
			        instantiate(): <25> B
			          aBuilder: <26> Instantiator<A>
			            instantiate(): <27> A
			              bBuilder: <28> SendableInstantiator<B>
			                instantiate(): <29> B
			                  aBuilder: <30> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()
			<1> A
			  bBuilder: <2> SendableInstantiator<B>
			    instantiate(): <3> B
			      aBuilder: <4> Instantiator<A>
			        instantiate(): <5> A
			          bBuilder: <6> SendableInstantiator<B>
			            instantiate(): <7> B
			              aBuilder: <8> Instantiator<A>
			                instantiate(): <9> A
			                  bBuilder: <10> SendableInstantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <11> A
			                  bBuilder: <12> SendableInstantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <13> B
			              aBuilder: <14> Instantiator<A>
			                instantiate(): <15> A
			                  bBuilder: <16> SendableInstantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <17> A
			          bBuilder: <18> SendableInstantiator<B>
			            instantiate(): <19> B
			              aBuilder: <20> Instantiator<A>
			                instantiate(): <21> A
			                  bBuilder: <22> SendableInstantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <23> B
			      aBuilder: <24> Instantiator<A>
			        instantiate(): <25> A
			          bBuilder: <26> SendableInstantiator<B>
			            instantiate(): <27> B
			              aBuilder: <28> Instantiator<A>
			                instantiate(): <29> A
			                  bBuilder: <30> SendableInstantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe overridden.aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  aBuilder: <2> Instantiator<A>
			    instantiate(): <3> A
			      bBuilder: <4> SendableInstantiator<B>
			        instantiate(): <5> B
			          aBuilder: <6> Instantiator<A>
			            instantiate(): <7> A
			              bBuilder: <8> SendableInstantiator<B>
			                instantiate(): <9> B
			                  aBuilder: <10> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			                instantiate() again: <11> B
			                  aBuilder: <12> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			            instantiate() again: <13> A
			              bBuilder: <14> SendableInstantiator<B>
			                instantiate(): <15> B
			                  aBuilder: <16> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			          marker: String "a.b"
			        instantiate() again: <17> B
			          aBuilder: <18> Instantiator<A>
			            instantiate(): <19> A
			              bBuilder: <20> SendableInstantiator<B>
			                instantiate(): <21> B
			                  aBuilder: <22> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			          marker: String "a.b"
			      marker: String "a"
			    instantiate() again: <23> A
			      bBuilder: <24> SendableInstantiator<B>
			        instantiate(): <25> B
			          aBuilder: <26> Instantiator<A>
			            instantiate(): <27> A
			              bBuilder: <28> SendableInstantiator<B>
			                instantiate(): <29> B
			                  aBuilder: <30> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			          marker: String "a.b"
			      marker: String "a"
			  marker: String "a.b"
			probe overridden.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()
			<1> A
			  bBuilder: <2> SendableInstantiator<B>
			    instantiate(): <3> B
			      aBuilder: <4> Instantiator<A>
			        instantiate(): <5> A
			          bBuilder: <6> SendableInstantiator<B>
			            instantiate(): <7> B
			              aBuilder: <8> Instantiator<A>
			                instantiate(): <9> A
			                  bBuilder: <10> SendableInstantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String "a"
			                instantiate() again: <11> A
			                  bBuilder: <12> SendableInstantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String "a"
			              marker: String "a.b"
			            instantiate() again: <13> B
			              aBuilder: <14> Instantiator<A>
			                instantiate(): <15> A
			                  bBuilder: <16> SendableInstantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String "a"
			              marker: String "a.b"
			          marker: String "a"
			        instantiate() again: <17> A
			          bBuilder: <18> SendableInstantiator<B>
			            instantiate(): <19> B
			              aBuilder: <20> Instantiator<A>
			                instantiate(): <21> A
			                  bBuilder: <22> SendableInstantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String "a"
			              marker: String "a.b"
			          marker: String "a"
			      marker: String "a.b"
			    instantiate() again: <23> B
			      aBuilder: <24> Instantiator<A>
			        instantiate(): <25> A
			          bBuilder: <26> SendableInstantiator<B>
			            instantiate(): <27> B
			              aBuilder: <28> Instantiator<A>
			                instantiate(): <29> A
			                  bBuilder: <30> SendableInstantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String "a"
			              marker: String "a.b"
			          marker: String "a"
			      marker: String "a.b"
			  marker: String "a"

			""",
		)
	}

	/// The root's own child is built in a `@Sendable` function, which is handed the places `mock()` holds with none entered,
	/// and the call that closes the cycle is made from a function that function calls.
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenRootEntersCycleAtSendableFunction() async throws {
		try await expectValues(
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
			],
			probes: [
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: .init({ marked(B(aBuilder: $0), \"a.b\") }), { marked(A(bBuilder: $0), \"a\") }))).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
			],
			markers: ["a", "a.b"],
			values: """
			probe Root.mock().aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  aBuilder: <2> SendableInstantiator<A>
			    instantiate(): <3> A
			      bBuilder: <4> Instantiator<B>
			        instantiate(): <5> B
			          aBuilder: <6> SendableInstantiator<A>
			            instantiate(): <7> A
			              bBuilder: <8> Instantiator<B>
			                instantiate(): <9> B
			                  aBuilder: <10> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <11> B
			                  aBuilder: <12> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <13> A
			              bBuilder: <14> Instantiator<B>
			                instantiate(): <15> B
			                  aBuilder: <16> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <17> B
			          aBuilder: <18> SendableInstantiator<A>
			            instantiate(): <19> A
			              bBuilder: <20> Instantiator<B>
			                instantiate(): <21> B
			                  aBuilder: <22> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <23> A
			      bBuilder: <24> Instantiator<B>
			        instantiate(): <25> B
			          aBuilder: <26> SendableInstantiator<A>
			            instantiate(): <27> A
			              bBuilder: <28> Instantiator<B>
			                instantiate(): <29> B
			                  aBuilder: <30> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  aBuilder: <2> SendableInstantiator<A>
			    instantiate(): <3> A
			      bBuilder: <4> Instantiator<B>
			        instantiate(): <5> B
			          aBuilder: <6> SendableInstantiator<A>
			            instantiate(): <7> A
			              bBuilder: <8> Instantiator<B>
			                instantiate(): <9> B
			                  aBuilder: <10> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <11> B
			                  aBuilder: <12> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <13> A
			              bBuilder: <14> Instantiator<B>
			                instantiate(): <15> B
			                  aBuilder: <16> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <17> B
			          aBuilder: <18> SendableInstantiator<A>
			            instantiate(): <19> A
			              bBuilder: <20> Instantiator<B>
			                instantiate(): <21> B
			                  aBuilder: <22> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <23> A
			      bBuilder: <24> Instantiator<B>
			        instantiate(): <25> B
			          aBuilder: <26> SendableInstantiator<A>
			            instantiate(): <27> A
			              bBuilder: <28> Instantiator<B>
			                instantiate(): <29> B
			                  aBuilder: <30> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe overridden.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  aBuilder: <2> SendableInstantiator<A>
			    instantiate(): <3> A
			      bBuilder: <4> Instantiator<B>
			        instantiate(): <5> B
			          aBuilder: <6> SendableInstantiator<A>
			            instantiate(): <7> A
			              bBuilder: <8> Instantiator<B>
			                instantiate(): <9> B
			                  aBuilder: <10> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			                instantiate() again: <11> B
			                  aBuilder: <12> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			            instantiate() again: <13> A
			              bBuilder: <14> Instantiator<B>
			                instantiate(): <15> B
			                  aBuilder: <16> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			          marker: String "a.b"
			        instantiate() again: <17> B
			          aBuilder: <18> SendableInstantiator<A>
			            instantiate(): <19> A
			              bBuilder: <20> Instantiator<B>
			                instantiate(): <21> B
			                  aBuilder: <22> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			          marker: String "a.b"
			      marker: String "a"
			    instantiate() again: <23> A
			      bBuilder: <24> Instantiator<B>
			        instantiate(): <25> B
			          aBuilder: <26> SendableInstantiator<A>
			            instantiate(): <27> A
			              bBuilder: <28> Instantiator<B>
			                instantiate(): <29> B
			                  aBuilder: <30> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			          marker: String "a.b"
			      marker: String "a"
			  marker: String "a.b"

			""",
		)
	}

	/// Every function on the cycle is `@Sendable`, and each hands the places on.
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenEveryFunctionOnCycleIsSendable() async throws {
		try await expectValues(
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
				    public init(bBuilder: SendableInstantiator<B>) { self.bBuilder = bBuilder }
				    @Instantiated let bBuilder: SendableInstantiator<B>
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
			],
			probes: [
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: .init({ marked(B(aBuilder: $0), \"a.b\") }), { marked(A(bBuilder: $0), \"a\") }))).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
			],
			markers: ["a", "a.b"],
			values: """
			probe Root.mock().aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  aBuilder: <2> SendableInstantiator<A>
			    instantiate(): <3> A
			      bBuilder: <4> SendableInstantiator<B>
			        instantiate(): <5> B
			          aBuilder: <6> SendableInstantiator<A>
			            instantiate(): <7> A
			              bBuilder: <8> SendableInstantiator<B>
			                instantiate(): <9> B
			                  aBuilder: <10> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <11> B
			                  aBuilder: <12> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <13> A
			              bBuilder: <14> SendableInstantiator<B>
			                instantiate(): <15> B
			                  aBuilder: <16> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <17> B
			          aBuilder: <18> SendableInstantiator<A>
			            instantiate(): <19> A
			              bBuilder: <20> SendableInstantiator<B>
			                instantiate(): <21> B
			                  aBuilder: <22> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <23> A
			      bBuilder: <24> SendableInstantiator<B>
			        instantiate(): <25> B
			          aBuilder: <26> SendableInstantiator<A>
			            instantiate(): <27> A
			              bBuilder: <28> SendableInstantiator<B>
			                instantiate(): <29> B
			                  aBuilder: <30> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  aBuilder: <2> SendableInstantiator<A>
			    instantiate(): <3> A
			      bBuilder: <4> SendableInstantiator<B>
			        instantiate(): <5> B
			          aBuilder: <6> SendableInstantiator<A>
			            instantiate(): <7> A
			              bBuilder: <8> SendableInstantiator<B>
			                instantiate(): <9> B
			                  aBuilder: <10> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <11> B
			                  aBuilder: <12> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <13> A
			              bBuilder: <14> SendableInstantiator<B>
			                instantiate(): <15> B
			                  aBuilder: <16> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <17> B
			          aBuilder: <18> SendableInstantiator<A>
			            instantiate(): <19> A
			              bBuilder: <20> SendableInstantiator<B>
			                instantiate(): <21> B
			                  aBuilder: <22> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <23> A
			      bBuilder: <24> SendableInstantiator<B>
			        instantiate(): <25> B
			          aBuilder: <26> SendableInstantiator<A>
			            instantiate(): <27> A
			              bBuilder: <28> SendableInstantiator<B>
			                instantiate(): <29> B
			                  aBuilder: <30> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe overridden.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  aBuilder: <2> SendableInstantiator<A>
			    instantiate(): <3> A
			      bBuilder: <4> SendableInstantiator<B>
			        instantiate(): <5> B
			          aBuilder: <6> SendableInstantiator<A>
			            instantiate(): <7> A
			              bBuilder: <8> SendableInstantiator<B>
			                instantiate(): <9> B
			                  aBuilder: <10> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			                instantiate() again: <11> B
			                  aBuilder: <12> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			            instantiate() again: <13> A
			              bBuilder: <14> SendableInstantiator<B>
			                instantiate(): <15> B
			                  aBuilder: <16> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			          marker: String "a.b"
			        instantiate() again: <17> B
			          aBuilder: <18> SendableInstantiator<A>
			            instantiate(): <19> A
			              bBuilder: <20> SendableInstantiator<B>
			                instantiate(): <21> B
			                  aBuilder: <22> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			          marker: String "a.b"
			      marker: String "a"
			    instantiate() again: <23> A
			      bBuilder: <24> SendableInstantiator<B>
			        instantiate(): <25> B
			          aBuilder: <26> SendableInstantiator<A>
			            instantiate(): <27> A
			              bBuilder: <28> SendableInstantiator<B>
			                instantiate(): <29> B
			                  aBuilder: <30> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "a.b"
			              marker: String "a"
			          marker: String "a.b"
			      marker: String "a"
			  marker: String "a.b"

			""",
		)
	}

	/// `B`, built in a `@Sendable` function on the cycle, builds `Mid` in a function of its own and a `Leaf` in place, and `A`,
	/// whose function that one calls, builds a `Leaf` through a builder and a `Mid` by value: each is handed its override of
	/// the configuration its parent was handed with the places. `Mid` builds a `Leaf` too, so that node has a parent that
	/// takes the places and one that takes none. The places hold `A`'s configuration, which holds `Mid`'s: both are of the
	/// `Sendable` form, since a `@Sendable` function builds `A` where the cycle closes.
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenFunctionsOnCycleThatClosesInsideSendableFunctionBuildChildrenOffIt() async throws {
		try await expectValues(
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
				    public init(bBuilder: SendableInstantiator<B>, leafBuilder: Instantiator<Leaf>, mid: Mid) {
				        self.bBuilder = bBuilder
				        self.leafBuilder = leafBuilder
				        self.mid = mid
				    }
				    @Instantiated let bBuilder: SendableInstantiator<B>
				    @Instantiated let leafBuilder: Instantiator<Leaf>
				    @Instantiated let mid: Mid
				    public var marker = ""
				}
				""",
				"B.swift": """
				@Instantiable
				public final class B: Instantiable, Marked {
				    public init(aBuilder: Instantiator<A>, midBuilder: Instantiator<Mid>, leaf: Leaf) {
				        self.aBuilder = aBuilder
				        self.midBuilder = midBuilder
				        self.leaf = leaf
				    }
				    @Instantiated let aBuilder: Instantiator<A>
				    @Instantiated let midBuilder: Instantiator<Mid>
				    @Instantiated let leaf: Leaf
				    public var marker = ""
				}
				""",
				"Mid.swift": """
				@Instantiable
				public final class Mid: Instantiable, Marked {
				    public init(leaf: Leaf) { self.leaf = leaf }
				    @Instantiated let leaf: Leaf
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
			],
			probes: [
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.aBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: .init(midBuilder: .init(leaf: { marked(Leaf(), \"a.b.mid.leaf\") }, { marked(Mid(leaf: $0), \"a.b.mid\") }), leaf: { marked(Leaf(), \"a.b.leaf\") }, { marked(B(aBuilder: $0, midBuilder: $1, leaf: $2), \"a.b\") }), leafBuilder: { marked(Leaf(), \"a.leaf\") }, mid: .init(leaf: { marked(Leaf(), \"a.mid.leaf\") }, { marked(Mid(leaf: $0), \"a.mid\") }), { marked(A(bBuilder: $0, leafBuilder: $1, mid: $2), \"a\") }))).aBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: .init(midBuilder: .init(leaf: { marked(Leaf(), \"a.b.mid.leaf\") }, { marked(Mid(leaf: $0), \"a.b.mid\") }), leaf: { marked(Leaf(), \"a.b.leaf\") }, { marked(B(aBuilder: $0, midBuilder: $1, leaf: $2), \"a.b\") }), leafBuilder: { marked(Leaf(), \"a.leaf\") }, mid: .init(leaf: { marked(Leaf(), \"a.mid.leaf\") }, { marked(Mid(leaf: $0), \"a.mid\") }), { marked(A(bBuilder: $0, leafBuilder: $1, mid: $2), \"a\") }))).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
			],
			markers: ["a", "a.b", "a.b.mid", "a.b.mid.leaf", "a.b.leaf", "a.leaf", "a.mid", "a.mid.leaf"],
			// The values run to 667 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
			values: "sha256 98450ead6273535cda4ce17c00e659f987ef37271297f6b08ed3c24ec22a2392, 667 lines",
		)
	}

	/// `S`, on no cycle, is built in a `@Sendable` function, which reads its override of a local and hands `A`, on the cycle,
	/// the places `mock()` holds with none entered and a field of that local. `A` builds `Mid` off the cycle, in a function
	/// of its own.
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenSendableFunctionOnNoCycleBuildsCycle() async throws {
		try await expectValues(
			fixture: [
				"Root.swift": """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable, Marked {
				    public init(sBuilder: SendableInstantiator<S>) { self.sBuilder = sBuilder }
				    @Instantiated let sBuilder: SendableInstantiator<S>
				    public var marker = ""
				}
				""",
				"S.swift": """
				@Instantiable
				public final class S: Instantiable, Marked {
				    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
				    @Instantiated let aBuilder: Instantiator<A>
				    public var marker = ""
				}
				""",
				"A.swift": """
				@Instantiable
				public final class A: Instantiable, Marked {
				    public init(bBuilder: Instantiator<B>, mid: Mid) {
				        self.bBuilder = bBuilder
				        self.mid = mid
				    }
				    @Instantiated let bBuilder: Instantiator<B>
				    @Instantiated let mid: Mid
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
				"Mid.swift": """
				@Instantiable
				public final class Mid: Instantiable, Marked {
				    public init(leaf: Leaf) { self.leaf = leaf }
				    @Instantiated let leaf: Leaf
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
			],
			probes: [
				DifferentialValueProbe("Root.mock().sBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().sBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.sBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(sBuilder: .init(aBuilder: .init(bBuilder: .init({ marked(B(aBuilder: $0), \"s.a.b\") }), mid: .init(leaf: { marked(Leaf(), \"s.a.mid.leaf\") }, { marked(Mid(leaf: $0), \"s.a.mid\") }), { marked(A(bBuilder: $0, mid: $1), \"s.a\") }), { marked(S(aBuilder: $0), \"s\") }))).sBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.sBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(sBuilder: .init(aBuilder: .init(bBuilder: .init({ marked(B(aBuilder: $0), \"s.a.b\") }), mid: .init(leaf: { marked(Leaf(), \"s.a.mid.leaf\") }, { marked(Mid(leaf: $0), \"s.a.mid\") }), { marked(A(bBuilder: $0, mid: $1), \"s.a\") }), { marked(S(aBuilder: $0), \"s\") }))).sBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
			],
			markers: ["s", "s.a", "s.a.b", "s.a.mid", "s.a.mid.leaf"],
			values: """
			probe Root.mock().sBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  aBuilder: <2> Instantiator<A>
			    instantiate(): <3> A
			      bBuilder: <4> Instantiator<B>
			        instantiate(): <5> B
			          aBuilder: <6> Instantiator<A>
			            instantiate(): <7> A
			              bBuilder: <8> Instantiator<B>
			                instantiate(): <9> B
			                  aBuilder: <10> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <11> B
			                  aBuilder: <12> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              mid: <13> Mid
			                leaf: <14> Leaf
			                  marker: String ""
			                marker: String ""
			              marker: String ""
			            instantiate() again: <15> A
			              bBuilder: <16> Instantiator<B>
			                instantiate(): <17> B
			                  aBuilder: <18> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              mid: <19> Mid
			                leaf: <20> Leaf
			                  marker: String ""
			                marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <21> B
			          aBuilder: <22> Instantiator<A>
			            instantiate(): <23> A
			              bBuilder: <24> Instantiator<B>
			                instantiate(): <25> B
			                  aBuilder: <26> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              mid: <27> Mid
			                leaf: <28> Leaf
			                  marker: String ""
			                marker: String ""
			              marker: String ""
			          marker: String ""
			      mid: <29> Mid
			        leaf: <30> Leaf
			          marker: String ""
			        marker: String ""
			      marker: String ""
			    instantiate() again: <31> A
			      bBuilder: <32> Instantiator<B>
			        instantiate(): <33> B
			          aBuilder: <34> Instantiator<A>
			            instantiate(): <35> A
			              bBuilder: <36> Instantiator<B>
			                instantiate(): <37> B
			                  aBuilder: <38> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              mid: <39> Mid
			                leaf: <40> Leaf
			                  marker: String ""
			                marker: String ""
			              marker: String ""
			          marker: String ""
			      mid: <41> Mid
			        leaf: <42> Leaf
			          marker: String ""
			        marker: String ""
			      marker: String ""
			  marker: String ""
			probe Root.mock().sBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  aBuilder: <2> Instantiator<A>
			    instantiate(): <3> A
			      bBuilder: <4> Instantiator<B>
			        instantiate(): <5> B
			          aBuilder: <6> Instantiator<A>
			            instantiate(): <7> A
			              bBuilder: <8> Instantiator<B>
			                instantiate(): <9> B
			                  aBuilder: <10> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <11> B
			                  aBuilder: <12> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              mid: <13> Mid
			                leaf: <14> Leaf
			                  marker: String ""
			                marker: String ""
			              marker: String ""
			            instantiate() again: <15> A
			              bBuilder: <16> Instantiator<B>
			                instantiate(): <17> B
			                  aBuilder: <18> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              mid: <19> Mid
			                leaf: <20> Leaf
			                  marker: String ""
			                marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <21> B
			          aBuilder: <22> Instantiator<A>
			            instantiate(): <23> A
			              bBuilder: <24> Instantiator<B>
			                instantiate(): <25> B
			                  aBuilder: <26> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              mid: <27> Mid
			                leaf: <28> Leaf
			                  marker: String ""
			                marker: String ""
			              marker: String ""
			          marker: String ""
			      mid: <29> Mid
			        leaf: <30> Leaf
			          marker: String ""
			        marker: String ""
			      marker: String ""
			    instantiate() again: <31> A
			      bBuilder: <32> Instantiator<B>
			        instantiate(): <33> B
			          aBuilder: <34> Instantiator<A>
			            instantiate(): <35> A
			              bBuilder: <36> Instantiator<B>
			                instantiate(): <37> B
			                  aBuilder: <38> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              mid: <39> Mid
			                leaf: <40> Leaf
			                  marker: String ""
			                marker: String ""
			              marker: String ""
			          marker: String ""
			      mid: <41> Mid
			        leaf: <42> Leaf
			          marker: String ""
			        marker: String ""
			      marker: String ""
			  marker: String ""
			probe overridden.sBuilder.instantiate()
			<1> S
			  aBuilder: <2> Instantiator<A>
			    instantiate(): <3> A
			      bBuilder: <4> Instantiator<B>
			        instantiate(): <5> B
			          aBuilder: <6> Instantiator<A>
			            instantiate(): <7> A
			              bBuilder: <8> Instantiator<B>
			                instantiate(): <9> B
			                  aBuilder: <10> Instantiator<A>
			                    instantiate(): <11> A
			                      bBuilder: <12> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                      mid: <13> Mid
			                        leaf: <14> Leaf
			                          marker: String "s.a.mid.leaf"
			                        marker: String "s.a.mid"
			                      marker: String "s.a"
			                    instantiate() again: <15> A
			                      bBuilder: <16> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                      mid: <17> Mid
			                        leaf: <18> Leaf
			                          marker: String "s.a.mid.leaf"
			                        marker: String "s.a.mid"
			                      marker: String "s.a"
			                  marker: String "s.a.b"
			                instantiate() again: <19> B
			                  aBuilder: <20> Instantiator<A>
			                    instantiate(): <21> A
			                      bBuilder: <22> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                      mid: <23> Mid
			                        leaf: <24> Leaf
			                          marker: String "s.a.mid.leaf"
			                        marker: String "s.a.mid"
			                      marker: String "s.a"
			                  marker: String "s.a.b"
			              mid: <25> Mid
			                leaf: <26> Leaf
			                  marker: String "s.a.mid.leaf"
			                marker: String "s.a.mid"
			              marker: String "s.a"
			            instantiate() again: <27> A
			              bBuilder: <28> Instantiator<B>
			                instantiate(): <29> B
			                  aBuilder: <30> Instantiator<A>
			                    instantiate(): <31> A
			                      bBuilder: <32> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                      mid: <33> Mid
			                        leaf: <34> Leaf
			                          marker: String "s.a.mid.leaf"
			                        marker: String "s.a.mid"
			                      marker: String "s.a"
			                  marker: String "s.a.b"
			              mid: <35> Mid
			                leaf: <36> Leaf
			                  marker: String "s.a.mid.leaf"
			                marker: String "s.a.mid"
			              marker: String "s.a"
			          marker: String "s.a.b"
			        instantiate() again: <37> B
			          aBuilder: <38> Instantiator<A>
			            instantiate(): <39> A
			              bBuilder: <40> Instantiator<B>
			                instantiate(): <41> B
			                  aBuilder: <42> Instantiator<A>
			                    instantiate(): <43> A
			                      bBuilder: <44> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                      mid: <45> Mid
			                        leaf: <46> Leaf
			                          marker: String "s.a.mid.leaf"
			                        marker: String "s.a.mid"
			                      marker: String "s.a"
			                  marker: String "s.a.b"
			              mid: <47> Mid
			                leaf: <48> Leaf
			                  marker: String "s.a.mid.leaf"
			                marker: String "s.a.mid"
			              marker: String "s.a"
			          marker: String "s.a.b"
			      mid: <49> Mid
			        leaf: <50> Leaf
			          marker: String "s.a.mid.leaf"
			        marker: String "s.a.mid"
			      marker: String "s.a"
			    instantiate() again: <51> A
			      bBuilder: <52> Instantiator<B>
			        instantiate(): <53> B
			          aBuilder: <54> Instantiator<A>
			            instantiate(): <55> A
			              bBuilder: <56> Instantiator<B>
			                instantiate(): <57> B
			                  aBuilder: <58> Instantiator<A>
			                    instantiate(): <59> A
			                      bBuilder: <60> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                      mid: <61> Mid
			                        leaf: <62> Leaf
			                          marker: String "s.a.mid.leaf"
			                        marker: String "s.a.mid"
			                      marker: String "s.a"
			                  marker: String "s.a.b"
			              mid: <63> Mid
			                leaf: <64> Leaf
			                  marker: String "s.a.mid.leaf"
			                marker: String "s.a.mid"
			              marker: String "s.a"
			          marker: String "s.a.b"
			      mid: <65> Mid
			        leaf: <66> Leaf
			          marker: String "s.a.mid.leaf"
			        marker: String "s.a.mid"
			      marker: String "s.a"
			  marker: String "s"
			probe overridden.sBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  aBuilder: <2> Instantiator<A>
			    instantiate(): <3> A
			      bBuilder: <4> Instantiator<B>
			        instantiate(): <5> B
			          aBuilder: <6> Instantiator<A>
			            instantiate(): <7> A
			              bBuilder: <8> Instantiator<B>
			                instantiate(): <9> B
			                  aBuilder: <10> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "s.a.b"
			                instantiate() again: <11> B
			                  aBuilder: <12> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "s.a.b"
			              mid: <13> Mid
			                leaf: <14> Leaf
			                  marker: String "s.a.mid.leaf"
			                marker: String "s.a.mid"
			              marker: String "s.a"
			            instantiate() again: <15> A
			              bBuilder: <16> Instantiator<B>
			                instantiate(): <17> B
			                  aBuilder: <18> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "s.a.b"
			              mid: <19> Mid
			                leaf: <20> Leaf
			                  marker: String "s.a.mid.leaf"
			                marker: String "s.a.mid"
			              marker: String "s.a"
			          marker: String "s.a.b"
			        instantiate() again: <21> B
			          aBuilder: <22> Instantiator<A>
			            instantiate(): <23> A
			              bBuilder: <24> Instantiator<B>
			                instantiate(): <25> B
			                  aBuilder: <26> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "s.a.b"
			              mid: <27> Mid
			                leaf: <28> Leaf
			                  marker: String "s.a.mid.leaf"
			                marker: String "s.a.mid"
			              marker: String "s.a"
			          marker: String "s.a.b"
			      mid: <29> Mid
			        leaf: <30> Leaf
			          marker: String "s.a.mid.leaf"
			        marker: String "s.a.mid"
			      marker: String "s.a"
			    instantiate() again: <31> A
			      bBuilder: <32> Instantiator<B>
			        instantiate(): <33> B
			          aBuilder: <34> Instantiator<A>
			            instantiate(): <35> A
			              bBuilder: <36> Instantiator<B>
			                instantiate(): <37> B
			                  aBuilder: <38> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "s.a.b"
			              mid: <39> Mid
			                leaf: <40> Leaf
			                  marker: String "s.a.mid.leaf"
			                marker: String "s.a.mid"
			              marker: String "s.a"
			          marker: String "s.a.b"
			      mid: <41> Mid
			        leaf: <42> Leaf
			          marker: String "s.a.mid.leaf"
			        marker: String "s.a.mid"
			      marker: String "s.a"
			  marker: String "s.a.b"

			""",
		)
	}

	/// `A` is built in a plain function beneath `Root` and again, on its cycle, in a `@Sendable` one, and each `A` builds
	/// `Leaf`, on a cycle of its own: the mock's body holds a function of `Leaf` for the plain `A` and one for the
	/// `@Sendable` `A`, which calls it, so that one is `@Sendable nonisolated` (approved difference 24) and named apart from
	/// the other (approved difference 11), both on one function, as in the graph fuzzer's seed 78 beneath layers.
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenTypeOnCycleIsBuiltBeneathPlainFunctionAndBeneathSendableFunction() async throws {
		try await expectValues(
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
				public final class A: Instantiable, Marked, @unchecked Sendable {
				    public init(aBuilder: SendableInstantiator<A>, leafBuilder: Instantiator<Leaf>) {
				        self.aBuilder = aBuilder
				        self.leafBuilder = leafBuilder
				    }
				    @Instantiated let aBuilder: SendableInstantiator<A>
				    @Instantiated let leafBuilder: Instantiator<Leaf>
				    public var marker = ""
				}
				""",
				"Leaf.swift": """
				@Instantiable
				public final class Leaf: Instantiable, Marked, @unchecked Sendable {
				    public init(leafBuilder: SendableInstantiator<Leaf>) { self.leafBuilder = leafBuilder }
				    @Instantiated let leafBuilder: SendableInstantiator<Leaf>
				    public var marker = ""
				}
				""",
			],
			probes: [
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().leafBuilder.instantiate().leafBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().aBuilder.instantiate().leafBuilder.instantiate().leafBuilder.instantiate()"),
			],
			markers: [],
			values: """
			probe Root.mock().aBuilder.instantiate().leafBuilder.instantiate().leafBuilder.instantiate()
			<1> Leaf
			  leafBuilder: <2> SendableInstantiator<Leaf>
			    instantiate(): <3> Leaf
			      leafBuilder: <4> SendableInstantiator<Leaf>
			        instantiate(): <5> Leaf
			          leafBuilder: <6> SendableInstantiator<Leaf> (not called: Leaf.leafBuilder is being called twice on this path)
			          marker: String ""
			        instantiate() again: <7> Leaf
			          leafBuilder: <8> SendableInstantiator<Leaf> (not called: Leaf.leafBuilder is being called twice on this path)
			          marker: String ""
			      marker: String ""
			    instantiate() again: <9> Leaf
			      leafBuilder: <10> SendableInstantiator<Leaf>
			        instantiate(): <11> Leaf
			          leafBuilder: <12> SendableInstantiator<Leaf> (not called: Leaf.leafBuilder is being called twice on this path)
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe Root.mock().aBuilder.instantiate().aBuilder.instantiate().leafBuilder.instantiate().leafBuilder.instantiate()
			<1> Leaf
			  leafBuilder: <2> SendableInstantiator<Leaf>
			    instantiate(): <3> Leaf
			      leafBuilder: <4> SendableInstantiator<Leaf>
			        instantiate(): <5> Leaf
			          leafBuilder: <6> SendableInstantiator<Leaf> (not called: Leaf.leafBuilder is being called twice on this path)
			          marker: String ""
			        instantiate() again: <7> Leaf
			          leafBuilder: <8> SendableInstantiator<Leaf> (not called: Leaf.leafBuilder is being called twice on this path)
			          marker: String ""
			      marker: String ""
			    instantiate() again: <9> Leaf
			      leafBuilder: <10> SendableInstantiator<Leaf>
			        instantiate(): <11> Leaf
			          leafBuilder: <12> SendableInstantiator<Leaf> (not called: Leaf.leafBuilder is being called twice on this path)
			          marker: String ""
			      marker: String ""
			  marker: String ""

			""",
		)
	}

	/// `First`'s `A` is on no cycle and is built in a `@Sendable` function, which enters the nearest place of its type for
	/// the `A` the cycle beneath it builds: it takes the places, so it reads its configuration of them and no local.
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenSendableFunctionOnNoCycleEntersNearestPlaceOfItsType() async throws {
		try await expectValues(
			fixture: [
				"Root.swift": """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable, Marked {
				    public init(first: SendableInstantiator<A>) { self.first = first }
				    @Instantiated let first: SendableInstantiator<A>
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
				    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
				    @Instantiated let aBuilder: Instantiator<A>
				    public var marker = ""
				}
				""",
			],
			probes: [
				DifferentialValueProbe("Root.mock().first.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.first.instantiate()", expression: "Root.mock(safeDIOverrides: .init(first: .init(bBuilder: .init({ marked(B(aBuilder: $0), \"first.b\") }), { marked(A(bBuilder: $0), \"first\") }))).first.instantiate()"),
				DifferentialValueProbe(name: "overridden.first.instantiate().bBuilder.instantiate().aBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(first: .init(bBuilder: .init({ marked(B(aBuilder: $0), \"first.b\") }), { marked(A(bBuilder: $0), \"first\") }))).first.instantiate().bBuilder.instantiate().aBuilder.instantiate()"),
			],
			markers: ["first", "first.b"],
			values: """
			probe Root.mock().first.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  aBuilder: <2> Instantiator<A>
			    instantiate(): <3> A
			      bBuilder: <4> Instantiator<B>
			        instantiate(): <5> B
			          aBuilder: <6> Instantiator<A>
			            instantiate(): <7> A
			              bBuilder: <8> Instantiator<B>
			                instantiate(): <9> B
			                  aBuilder: <10> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <11> B
			                  aBuilder: <12> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <13> A
			              bBuilder: <14> Instantiator<B>
			                instantiate(): <15> B
			                  aBuilder: <16> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <17> B
			          aBuilder: <18> Instantiator<A>
			            instantiate(): <19> A
			              bBuilder: <20> Instantiator<B>
			                instantiate(): <21> B
			                  aBuilder: <22> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <23> A
			      bBuilder: <24> Instantiator<B>
			        instantiate(): <25> B
			          aBuilder: <26> Instantiator<A>
			            instantiate(): <27> A
			              bBuilder: <28> Instantiator<B>
			                instantiate(): <29> B
			                  aBuilder: <30> Instantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe overridden.first.instantiate()
			<1> A
			  bBuilder: <2> Instantiator<B>
			    instantiate(): <3> B
			      aBuilder: <4> Instantiator<A>
			        instantiate(): <5> A
			          bBuilder: <6> Instantiator<B>
			            instantiate(): <7> B
			              aBuilder: <8> Instantiator<A>
			                instantiate(): <9> A
			                  bBuilder: <10> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String "first"
			                instantiate() again: <11> A
			                  bBuilder: <12> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String "first"
			              marker: String "first.b"
			            instantiate() again: <13> B
			              aBuilder: <14> Instantiator<A>
			                instantiate(): <15> A
			                  bBuilder: <16> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String "first"
			              marker: String "first.b"
			          marker: String "first"
			        instantiate() again: <17> A
			          bBuilder: <18> Instantiator<B>
			            instantiate(): <19> B
			              aBuilder: <20> Instantiator<A>
			                instantiate(): <21> A
			                  bBuilder: <22> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String "first"
			              marker: String "first.b"
			          marker: String "first"
			      marker: String "first.b"
			    instantiate() again: <23> B
			      aBuilder: <24> Instantiator<A>
			        instantiate(): <25> A
			          bBuilder: <26> Instantiator<B>
			            instantiate(): <27> B
			              aBuilder: <28> Instantiator<A>
			                instantiate(): <29> A
			                  bBuilder: <30> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String "first"
			              marker: String "first.b"
			          marker: String "first"
			      marker: String "first.b"
			  marker: String "first"
			probe overridden.first.instantiate().bBuilder.instantiate().aBuilder.instantiate()
			<1> A
			  bBuilder: <2> Instantiator<B>
			    instantiate(): <3> B
			      aBuilder: <4> Instantiator<A>
			        instantiate(): <5> A
			          bBuilder: <6> Instantiator<B>
			            instantiate(): <7> B
			              aBuilder: <8> Instantiator<A>
			                instantiate(): <9> A
			                  bBuilder: <10> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String "first"
			                instantiate() again: <11> A
			                  bBuilder: <12> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String "first"
			              marker: String "first.b"
			            instantiate() again: <13> B
			              aBuilder: <14> Instantiator<A>
			                instantiate(): <15> A
			                  bBuilder: <16> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String "first"
			              marker: String "first.b"
			          marker: String "first"
			        instantiate() again: <17> A
			          bBuilder: <18> Instantiator<B>
			            instantiate(): <19> B
			              aBuilder: <20> Instantiator<A>
			                instantiate(): <21> A
			                  bBuilder: <22> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String "first"
			              marker: String "first.b"
			          marker: String "first"
			      marker: String "first.b"
			    instantiate() again: <23> B
			      aBuilder: <24> Instantiator<A>
			        instantiate(): <25> A
			          bBuilder: <26> Instantiator<B>
			            instantiate(): <27> B
			              aBuilder: <28> Instantiator<A>
			                instantiate(): <29> A
			                  bBuilder: <30> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String "first"
			              marker: String "first.b"
			          marker: String "first"
			      marker: String "first.b"
			  marker: String "first"

			""",
		)
	}

	/// `P` is on no cycle and built in a function that is not `@Sendable`, and it enters the cycle at `A`, which a
	/// `@Sendable` function builds: that function cannot capture `P`'s configuration, which is not of the `Sendable` form,
	/// so `P`'s body binds `A`'s configuration to a local before it and hands the places that local.
	///
	/// It is also the value cell of approved difference 24 in a mock: `B`'s function, which the walk nests in `A`'s
	/// `@Sendable nonisolated` function, is declared once beside it and marked `@Sendable nonisolated`, and `A`'s function
	/// calls it.
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenFunctionOnNoCycleEntersCycleAtSendableFunction() async throws {
		try await expectValues(
			fixture: [
				"Root.swift": """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable, Marked {
				    public init(p: P) { self.p = p }
				    @Instantiated let p: P
				    public var marker = ""
				}
				""",
				"P.swift": """
				@Instantiable
				public final class P: Instantiable, Marked {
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
			],
			probes: [
				DifferentialValueProbe("Root.mock().p.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.p", expression: "Root.mock(safeDIOverrides: .init(p: .init(aBuilder: .init(bBuilder: .init({ marked(B(aBuilder: $0), \"p.a.b\") }), { marked(A(bBuilder: $0), \"p.a\") }), { marked(P(aBuilder: $0), \"p\") }))).p"),
				DifferentialValueProbe(name: "overridden.p.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(p: .init(aBuilder: .init(bBuilder: .init({ marked(B(aBuilder: $0), \"p.a.b\") }), { marked(A(bBuilder: $0), \"p.a\") }), { marked(P(aBuilder: $0), \"p\") }))).p.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
			],
			markers: ["p", "p.a", "p.a.b"],
			values: """
			probe Root.mock().p.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  aBuilder: <2> SendableInstantiator<A>
			    instantiate(): <3> A
			      bBuilder: <4> Instantiator<B>
			        instantiate(): <5> B
			          aBuilder: <6> SendableInstantiator<A>
			            instantiate(): <7> A
			              bBuilder: <8> Instantiator<B>
			                instantiate(): <9> B
			                  aBuilder: <10> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <11> B
			                  aBuilder: <12> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <13> A
			              bBuilder: <14> Instantiator<B>
			                instantiate(): <15> B
			                  aBuilder: <16> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <17> B
			          aBuilder: <18> SendableInstantiator<A>
			            instantiate(): <19> A
			              bBuilder: <20> Instantiator<B>
			                instantiate(): <21> B
			                  aBuilder: <22> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <23> A
			      bBuilder: <24> Instantiator<B>
			        instantiate(): <25> B
			          aBuilder: <26> SendableInstantiator<A>
			            instantiate(): <27> A
			              bBuilder: <28> Instantiator<B>
			                instantiate(): <29> B
			                  aBuilder: <30> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe overridden.p
			<1> P
			  aBuilder: <2> SendableInstantiator<A>
			    instantiate(): <3> A
			      bBuilder: <4> Instantiator<B>
			        instantiate(): <5> B
			          aBuilder: <6> SendableInstantiator<A>
			            instantiate(): <7> A
			              bBuilder: <8> Instantiator<B>
			                instantiate(): <9> B
			                  aBuilder: <10> SendableInstantiator<A>
			                    instantiate(): <11> A
			                      bBuilder: <12> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                      marker: String "p.a"
			                    instantiate() again: <13> A
			                      bBuilder: <14> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                      marker: String "p.a"
			                  marker: String "p.a.b"
			                instantiate() again: <15> B
			                  aBuilder: <16> SendableInstantiator<A>
			                    instantiate(): <17> A
			                      bBuilder: <18> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                      marker: String "p.a"
			                  marker: String "p.a.b"
			              marker: String "p.a"
			            instantiate() again: <19> A
			              bBuilder: <20> Instantiator<B>
			                instantiate(): <21> B
			                  aBuilder: <22> SendableInstantiator<A>
			                    instantiate(): <23> A
			                      bBuilder: <24> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                      marker: String "p.a"
			                  marker: String "p.a.b"
			              marker: String "p.a"
			          marker: String "p.a.b"
			        instantiate() again: <25> B
			          aBuilder: <26> SendableInstantiator<A>
			            instantiate(): <27> A
			              bBuilder: <28> Instantiator<B>
			                instantiate(): <29> B
			                  aBuilder: <30> SendableInstantiator<A>
			                    instantiate(): <31> A
			                      bBuilder: <32> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                      marker: String "p.a"
			                  marker: String "p.a.b"
			              marker: String "p.a"
			          marker: String "p.a.b"
			      marker: String "p.a"
			    instantiate() again: <33> A
			      bBuilder: <34> Instantiator<B>
			        instantiate(): <35> B
			          aBuilder: <36> SendableInstantiator<A>
			            instantiate(): <37> A
			              bBuilder: <38> Instantiator<B>
			                instantiate(): <39> B
			                  aBuilder: <40> SendableInstantiator<A>
			                    instantiate(): <41> A
			                      bBuilder: <42> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                      marker: String "p.a"
			                  marker: String "p.a.b"
			              marker: String "p.a"
			          marker: String "p.a.b"
			      marker: String "p.a"
			  marker: String "p"
			probe overridden.p.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  aBuilder: <2> SendableInstantiator<A>
			    instantiate(): <3> A
			      bBuilder: <4> Instantiator<B>
			        instantiate(): <5> B
			          aBuilder: <6> SendableInstantiator<A>
			            instantiate(): <7> A
			              bBuilder: <8> Instantiator<B>
			                instantiate(): <9> B
			                  aBuilder: <10> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "p.a.b"
			                instantiate() again: <11> B
			                  aBuilder: <12> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "p.a.b"
			              marker: String "p.a"
			            instantiate() again: <13> A
			              bBuilder: <14> Instantiator<B>
			                instantiate(): <15> B
			                  aBuilder: <16> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "p.a.b"
			              marker: String "p.a"
			          marker: String "p.a.b"
			        instantiate() again: <17> B
			          aBuilder: <18> SendableInstantiator<A>
			            instantiate(): <19> A
			              bBuilder: <20> Instantiator<B>
			                instantiate(): <21> B
			                  aBuilder: <22> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "p.a.b"
			              marker: String "p.a"
			          marker: String "p.a.b"
			      marker: String "p.a"
			    instantiate() again: <23> A
			      bBuilder: <24> Instantiator<B>
			        instantiate(): <25> B
			          aBuilder: <26> SendableInstantiator<A>
			            instantiate(): <27> A
			              bBuilder: <28> Instantiator<B>
			                instantiate(): <29> B
			                  aBuilder: <30> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String "p.a.b"
			              marker: String "p.a"
			          marker: String "p.a.b"
			      marker: String "p.a"
			  marker: String "p.a.b"

			""",
		)
	}

	/// The value cell of approved difference 35: `T3` receives by value the `session` that `Root` and `T0` each declare
	/// as a `LazilyInstantiated` wrapper. The walk reads the wrapper's `.instance` where it calls `T3`'s function; the
	/// type-key layout hands that function the wrapper and reads `.instance` in the statements that build `T3`, as
	/// production does. The counting probe shows each wrapper's builder runs exactly as often and as late as the walk's:
	/// not when `T3`'s function is handed the wrapper, only when a `T3` is built, and once per wrapper.
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenFunctionReadsInstanceOfNearestLazyWrapperOfLabelItReceivesByValue() async throws {
		try await expectValues(
			fixture: [
				"Root.swift": """
				@Instantiable(generateMock: true)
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
				    public init(session: Session, t0Builder: Instantiator<T0>) {
				        self.session = session
				        self.t0Builder = t0Builder
				    }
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
				nonisolated(unsafe) public var sessionsBuilt = 0

				@Instantiable
				public final class Session: Instantiable, Marked {
				    public init() { sessionsBuilt += 1 }
				    public var marker = ""
				}
				""",
			],
			probes: [
				DifferentialValueProbe("Root.mock().t3Builder.instantiate().t0Builder.instantiate().t3Builder.instantiate()"),
				// How many sessions are built after each step: making the mock and its `T0` builds none, each wrapper's first
				// `T3` builds one, and a second `T3` beneath the same wrapper builds none.
				DifferentialValueProbe(name: "sessions built", expression: """
				{ () -> [Int] in
				    let start = sessionsBuilt
				    let root = Root.mock()
				    let afterMock = sessionsBuilt - start
				    let t3 = root.t3Builder.instantiate()
				    let afterT3 = sessionsBuilt - start
				    let t0 = t3.t0Builder.instantiate()
				    let afterT0 = sessionsBuilt - start
				    _ = t0.t3Builder.instantiate()
				    let afterInnerT3 = sessionsBuilt - start
				    _ = t0.t3Builder.instantiate()
				    let afterSecondInnerT3 = sessionsBuilt - start
				    _ = root.t3Builder.instantiate()
				    let afterSecondT3 = sessionsBuilt - start
				    return [afterMock, afterT3, afterT0, afterInnerT3, afterSecondInnerT3, afterSecondT3]
				}()
				"""),
				DifferentialValueProbe(name: "overridden.t3Builder.instantiate().session", expression: #"Root.mock(safeDIOverrides: .init(session: { marked(Session(), "session") })).t3Builder.instantiate().session"#),
				DifferentialValueProbe(name: "overridden.t3Builder.instantiate().t0Builder.instantiate().t3Builder.instantiate().session", expression: #"Root.mock(safeDIOverrides: .init(t3Builder: .init(t0Builder: .init(session: { marked(Session(), "t3.t0.session") })))).t3Builder.instantiate().t0Builder.instantiate().t3Builder.instantiate().session"#),
			],
			markers: ["session", "t3.t0.session"],
			values: """
			probe Root.mock().t3Builder.instantiate().t0Builder.instantiate().t3Builder.instantiate()
			<1> T3
			  session: <2> Session
			    marker: String ""
			  t0Builder: <3> Instantiator<T0>
			    instantiate(): <4> T0
			      session: <5> LazilyInstantiated<Session> (instance read last)
			      t3Builder: <6> Instantiator<T3>
			        instantiate(): <7> T3
			          session: <8> Session
			            marker: String ""
			          t0Builder: <9> Instantiator<T0>
			            instantiate(): <10> T0
			              session: <11> LazilyInstantiated<Session> (instance read last)
			              t3Builder: <12> Instantiator<T3>
			                instantiate(): <13> T3
			                  session: <14> Session
			                    marker: String ""
			                  t0Builder: <15> Instantiator<T0> (not called: T3.t0Builder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <16> T3
			                  session: <14> Session (seen)
			                  t0Builder: <17> Instantiator<T0> (not called: T3.t0Builder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <18> T0
			              session: <19> LazilyInstantiated<Session> (instance read last)
			              t3Builder: <20> Instantiator<T3>
			                instantiate(): <21> T3
			                  session: <22> Session
			                    marker: String ""
			                  t0Builder: <23> Instantiator<T0> (not called: T3.t0Builder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <24> T3
			          session: <8> Session (seen)
			          t0Builder: <25> Instantiator<T0>
			            instantiate(): <26> T0
			              session: <27> LazilyInstantiated<Session> (instance read last)
			              t3Builder: <28> Instantiator<T3>
			                instantiate(): <29> T3
			                  session: <30> Session
			                    marker: String ""
			                  t0Builder: <31> Instantiator<T0> (not called: T3.t0Builder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <32> T0
			      session: <33> LazilyInstantiated<Session> (instance read last)
			      t3Builder: <34> Instantiator<T3>
			        instantiate(): <35> T3
			          session: <36> Session
			            marker: String ""
			          t0Builder: <37> Instantiator<T0>
			            instantiate(): <38> T0
			              session: <39> LazilyInstantiated<Session> (instance read last)
			              t3Builder: <40> Instantiator<T3>
			                instantiate(): <41> T3
			                  session: <42> Session
			                    marker: String ""
			                  t0Builder: <43> Instantiator<T0> (not called: T3.t0Builder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			<5>.instance: <8> Session (seen)
			<11>.instance: <14> Session (seen)
			<19>.instance: <22> Session (seen)
			<27>.instance: <30> Session (seen)
			<33>.instance: <36> Session (seen)
			<39>.instance: <42> Session (seen)
			probe sessions built
			Array<Int>
			  0: Int 0
			  1: Int 1
			  2: Int 1
			  3: Int 2
			  4: Int 2
			  5: Int 2
			probe overridden.t3Builder.instantiate().session
			<1> Session
			  marker: String "session"
			probe overridden.t3Builder.instantiate().t0Builder.instantiate().t3Builder.instantiate().session
			<1> Session
			  marker: String "t3.t0.session"

			""",
		)
	}

	/// Approved difference 35's creation order: where `T3`'s function builds a sibling eagerly before its node, the
	/// type-key layout reads the wrapper's `.instance` in the statement that builds `T3`, after the sibling, as production
	/// does, while the walk reads it where it calls the function, before the sibling. The values are equal; only the order
	/// in which the two initializers run differs, and the layout's order is production's.
	@Test(.mockEndState)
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
				DifferentialValueProbe(name: "production creation order", expression: creationOrder(of: "Root()")),
				DifferentialValueProbe(name: "mock creation order", expression: creationOrder(of: "Root.mock()")),
				DifferentialValueProbe(name: "mock creation order is production's", expression: "\(creationOrder(of: "Root.mock()")) == \(creationOrder(of: "Root()"))"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		// Production builds `Log` before reading the wrapper, and so does the mock (the walk read the wrapper first), so
		// the mock's creation order is production's.
		MockEndState.expectValues(description, """
		probe Root.mock().t3Builder.instantiate().t0Builder.instantiate().t3Builder.instantiate()
		<1> T3
		  log: <2> Log
		    marker: String ""
		  session: <3> Session
		    marker: String ""
		  t0Builder: <4> Instantiator<T0>
		    instantiate(): <5> T0
		      session: <6> LazilyInstantiated<Session> (instance read last)
		      t3Builder: <7> Instantiator<T3>
		        instantiate(): <8> T3
		          log: <9> Log
		            marker: String ""
		          session: <10> Session
		            marker: String ""
		          t0Builder: <11> Instantiator<T0>
		            instantiate(): <12> T0
		              session: <13> LazilyInstantiated<Session> (instance read last)
		              t3Builder: <14> Instantiator<T3>
		                instantiate(): <15> T3
		                  log: <16> Log
		                    marker: String ""
		                  session: <17> Session
		                    marker: String ""
		                  t0Builder: <18> Instantiator<T0> (not called: T3.t0Builder is being called twice on this path)
		                  marker: String ""
		                instantiate() again: <19> T3
		                  log: <20> Log
		                    marker: String ""
		                  session: <17> Session (seen)
		                  t0Builder: <21> Instantiator<T0> (not called: T3.t0Builder is being called twice on this path)
		                  marker: String ""
		              marker: String ""
		            instantiate() again: <22> T0
		              session: <23> LazilyInstantiated<Session> (instance read last)
		              t3Builder: <24> Instantiator<T3>
		                instantiate(): <25> T3
		                  log: <26> Log
		                    marker: String ""
		                  session: <27> Session
		                    marker: String ""
		                  t0Builder: <28> Instantiator<T0> (not called: T3.t0Builder is being called twice on this path)
		                  marker: String ""
		              marker: String ""
		          marker: String ""
		        instantiate() again: <29> T3
		          log: <30> Log
		            marker: String ""
		          session: <10> Session (seen)
		          t0Builder: <31> Instantiator<T0>
		            instantiate(): <32> T0
		              session: <33> LazilyInstantiated<Session> (instance read last)
		              t3Builder: <34> Instantiator<T3>
		                instantiate(): <35> T3
		                  log: <36> Log
		                    marker: String ""
		                  session: <37> Session
		                    marker: String ""
		                  t0Builder: <38> Instantiator<T0> (not called: T3.t0Builder is being called twice on this path)
		                  marker: String ""
		              marker: String ""
		          marker: String ""
		      marker: String ""
		    instantiate() again: <39> T0
		      session: <40> LazilyInstantiated<Session> (instance read last)
		      t3Builder: <41> Instantiator<T3>
		        instantiate(): <42> T3
		          log: <43> Log
		            marker: String ""
		          session: <44> Session
		            marker: String ""
		          t0Builder: <45> Instantiator<T0>
		            instantiate(): <46> T0
		              session: <47> LazilyInstantiated<Session> (instance read last)
		              t3Builder: <48> Instantiator<T3>
		                instantiate(): <49> T3
		                  log: <50> Log
		                    marker: String ""
		                  session: <51> Session
		                    marker: String ""
		                  t0Builder: <52> Instantiator<T0> (not called: T3.t0Builder is being called twice on this path)
		                  marker: String ""
		              marker: String ""
		          marker: String ""
		      marker: String ""
		  marker: String ""
		<6>.instance: <10> Session (seen)
		<13>.instance: <17> Session (seen)
		<23>.instance: <27> Session (seen)
		<33>.instance: <37> Session (seen)
		<40>.instance: <44> Session (seen)
		<47>.instance: <51> Session (seen)
		probe overridden.t3Builder.instantiate().session
		<1> Session
		  marker: String "session"
		probe production creation order
		Array<String>
		  0: String "Log"
		  1: String "Session"
		  2: String "Log"
		  3: String "Session"
		probe mock creation order
		Array<String>
		  0: String "Log"
		  1: String "Session"
		  2: String "Log"
		  3: String "Session"
		probe mock creation order is production's
		Bool true

		""")
		#expect(description.contains("\"session\""), "\(description)")
	}

	/// `ShareService` builds `ShareTicker`, whose `shareApi` its hand-written mock fulfills: by type a cycle, whose edge
	/// from `ShareTicker` to `ShareService` the module's configurations leave out, so `ShareTicker`'s configuration has no
	/// field for `shareApi`; by declaration none, since the hand-written mock builds nothing. The laid-out mock builds
	/// `shareApi` with no override, as the walk does, and reads no field the configuration lacks.
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenHandWrittenMockFulfillsPropertyAlongEdgeConfigurationsLeaveOutInWorldWithNoCycle() async throws {
		try await expectValues(
			fixture: [
				"ShareHolder.swift": """
				@Instantiable(generateMock: true)
				public final class ShareHolder: Instantiable, Marked {
				    public init(anyShareApi: AnyShareApi) {
				        self.anyShareApi = anyShareApi
				    }
				    @Instantiated(fulfilledByType: "ShareService", erasedToConcreteExistential: true) let anyShareApi: AnyShareApi
				    public var marker = ""
				}
				""",
				"ShareService.swift": """
				public protocol ShareApi {}

				@Instantiable(fulfillingAdditionalTypes: [ShareApi.self])
				public final class ShareService: Instantiable, ShareApi, Marked {
				    public init(shareTickerBuilder: Instantiator<ShareTicker>, shareName: String = "share") {
				        self.shareTickerBuilder = shareTickerBuilder
				        self.shareName = shareName
				    }
				    @Instantiated let shareTickerBuilder: Instantiator<ShareTicker>
				    let shareName: String
				    public var marker = ""
				}

				@Instantiable(fulfillingAdditionalTypes: [ShareApi.self], mockOnly: true)
				extension ShareService {
				    public static func mock(shareName: String = "share", shareMood: String? = "calm") -> ShareApi {
				        ShareStub(shareName: shareName, shareMood: shareMood)
				    }
				}

				public struct ShareStub: ShareApi {
				    let shareName: String
				    let shareMood: String?
				}

				public struct AnyShareApi: ShareApi {
				    public init(_ value: any ShareApi) {
				        self.value = value
				    }
				    public let value: any ShareApi
				}
				""",
				"ShareTicker.swift": """
				@Instantiable
				public final class ShareTicker: Instantiable, Marked {
				    public init(shareApi: ShareApi) {
				        self.shareApi = shareApi
				    }
				    @Instantiated let shareApi: ShareApi
				    public var marker = ""
				}
				""",
			],
			probes: [
				DifferentialValueProbe("(ShareHolder.mock().anyShareApi.value as! ShareService).shareTickerBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden service", expression: #"(ShareHolder.mock(safeDIOverrides: .init(anyShareApi: .init(shareName: "named", { marked(ShareService(shareTickerBuilder: $0, shareName: $1), "service") }))).anyShareApi.value as! ShareService)"#),
			],
			markers: ["service"],
			values: """
			probe (ShareHolder.mock().anyShareApi.value as! ShareService).shareTickerBuilder.instantiate()
			<1> ShareTicker
			  shareApi: ShareStub
			    shareName: String "share"
			    shareMood: String "calm"
			  marker: String ""
			probe overridden service
			<1> ShareService
			  shareTickerBuilder: <2> Instantiator<ShareTicker>
			    instantiate(): <3> ShareTicker
			      shareApi: ShareStub
			        shareName: String "share"
			        shareMood: String "calm"
			      marker: String ""
			    instantiate() again: <4> ShareTicker
			      shareApi: ShareStub
			        shareName: String "share"
			        shareMood: String "calm"
			      marker: String ""
			  shareName: String "named"
			  marker: String "service"

			""",
		)
	}

	/// The mock's own overrides are not `Sendable`, since they hold a value it receives only if available, and the root's
	/// body enters the cycle at `A`, which a `@Sendable` function builds: the body binds `A`'s configuration to a local
	/// before that function, which captures the local and not the overrides.
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenRootWhoseOverridesAreNotSendableEntersCycleAtSendableFunction() async throws {
		try await expectValues(
			fixture: [
				"Root.swift": """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable, Marked {
				    public init(aBuilder: SendableInstantiator<A>, thing: Thing?) {
				        self.aBuilder = aBuilder
				        self.thing = thing
				    }
				    @Instantiated let aBuilder: SendableInstantiator<A>
				    @Received(onlyIfAvailable: true) let thing: Thing?
				    public var marker = ""
				}
				""",
				"Thing.swift": """
				public final class Thing {
				    public init() {}
				    public var count = 0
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
			],
			probes: [
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: .init({ marked(B(aBuilder: $0), \"a.b\") }), { marked(A(bBuilder: $0), \"a\") }), thing: Thing())).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()"),
			],
			markers: ["a", "a.b"],
			values: """
			probe Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()
			<1> B
			  aBuilder: <2> SendableInstantiator<A>
			    instantiate(): <3> A
			      bBuilder: <4> Instantiator<B>
			        instantiate(): <5> B
			          aBuilder: <6> SendableInstantiator<A>
			            instantiate(): <7> A
			              bBuilder: <8> Instantiator<B>
			                instantiate(): <9> B
			                  aBuilder: <10> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <11> B
			                  aBuilder: <12> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <13> A
			              bBuilder: <14> Instantiator<B>
			                instantiate(): <15> B
			                  aBuilder: <16> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			        instantiate() again: <17> B
			          aBuilder: <18> SendableInstantiator<A>
			            instantiate(): <19> A
			              bBuilder: <20> Instantiator<B>
			                instantiate(): <21> B
			                  aBuilder: <22> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <23> A
			      bBuilder: <24> Instantiator<B>
			        instantiate(): <25> B
			          aBuilder: <26> SendableInstantiator<A>
			            instantiate(): <27> A
			              bBuilder: <28> Instantiator<B>
			                instantiate(): <29> B
			                  aBuilder: <30> SendableInstantiator<A> (not called: B.aBuilder is being called twice on this path)
			                  marker: String ""
			              marker: String ""
			          marker: String ""
			      marker: String ""
			  marker: String ""
			probe overridden.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()
			<1> A
			  bBuilder: <2> Instantiator<B>
			    instantiate(): <3> B
			      aBuilder: <4> SendableInstantiator<A>
			        instantiate(): <5> A
			          bBuilder: <6> Instantiator<B>
			            instantiate(): <7> B
			              aBuilder: <8> SendableInstantiator<A>
			                instantiate(): <9> A
			                  bBuilder: <10> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String "a"
			                instantiate() again: <11> A
			                  bBuilder: <12> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String "a"
			              marker: String "a.b"
			            instantiate() again: <13> B
			              aBuilder: <14> SendableInstantiator<A>
			                instantiate(): <15> A
			                  bBuilder: <16> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String "a"
			              marker: String "a.b"
			          marker: String "a"
			        instantiate() again: <17> A
			          bBuilder: <18> Instantiator<B>
			            instantiate(): <19> B
			              aBuilder: <20> SendableInstantiator<A>
			                instantiate(): <21> A
			                  bBuilder: <22> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String "a"
			              marker: String "a.b"
			          marker: String "a"
			      marker: String "a.b"
			    instantiate() again: <23> B
			      aBuilder: <24> SendableInstantiator<A>
			        instantiate(): <25> A
			          bBuilder: <26> Instantiator<B>
			            instantiate(): <27> B
			              aBuilder: <28> SendableInstantiator<A>
			                instantiate(): <29> A
			                  bBuilder: <30> Instantiator<B> (not called: A.bBuilder is being called twice on this path)
			                  marker: String "a"
			              marker: String "a.b"
			          marker: String "a"
			      marker: String "a.b"
			  marker: String "a"

			""",
		)
	}

	/// `X` and `Y` are on a cycle of their own that no `@Sendable` function builds, so their configurations are not of the
	/// `Sendable` form, which the places `A` and `B`'s cycle makes `Sendable` could not hold: the walk writes the mock.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_isWrittenByTheWalk_whenAnotherCycleOfTheMockIsBuiltOutsideEverySendableFunction() async throws {
		let fixture = [
			"Marked.swift": Self.markedFile,
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable, Marked {
			    public init(aBuilder: Instantiator<A>, xBuilder: Instantiator<X>) {
			        self.aBuilder = aBuilder
			        self.xBuilder = xBuilder
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let xBuilder: Instantiator<X>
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
			"X.swift": """
			@Instantiable
			public final class X: Instantiable, Marked {
			    public init(yBuilder: Instantiator<Y>) { self.yBuilder = yBuilder }
			    @Instantiated let yBuilder: Instantiator<Y>
			    public var marker = ""
			}
			""",
			"Y.swift": """
			@Instantiable
			public final class Y: Instantiable, Marked {
			    public init(xBuilder: Instantiator<X>) { self.xBuilder = xBuilder }
			    @Instantiated let xBuilder: Instantiator<X>
			    public var marker = ""
			}
			""",
		]
		let walkOutput = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { [fixture] filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [["sendable"]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [false])
		#expect(output.generatedFiles == walkOutput.generatedFiles)
	}

	/// `A` instantiates `token` only if available, which nothing fulfills, so `mock()` takes an override of it, and `B`
	/// builds `A` again in a `@Sendable` function, which could not capture the override: the walk, which binds `token` to
	/// `nil` there and to the override in the `A` the root builds, writes the mock.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_isWrittenByTheWalk_whenTypeOnCycleBuiltInSendableFunctionReadsOverrideOfValueNothingFulfills() async throws {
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
		let walkOutput = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { [fixture] filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [["sendable"]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [false])
		#expect(output.generatedFiles == walkOutput.generatedFiles)
	}

	/// The root's body would bind the configuration it hands `A`'s `@Sendable` function to `__safeDI_aBuilder__overrides`,
	/// the name of the function that builds the root's `aBuilder__overrides`: the walk, which names its local apart,
	/// writes the mock.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_isWrittenByTheWalk_whenFunctionTakesNameOfLocalRootBindsForSendableFunctionOnCycle() async throws {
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
		let walkOutput = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { [fixture] filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [["sendable"]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [false])
		#expect(output.generatedFiles == walkOutput.generatedFiles)
	}

	/// `Node`, closed on through its own `Instantiator`, is a child of `Host`'s level named apart from the `node` its
	/// sibling `Peer` receives, so its function is `__safeDI_node_Node`, which the call that closes the cycle names; it
	/// takes no parameter for `node`, its own label. `Node` also declares `token`, which nothing fulfills.
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenCycleClosesOnRootChildNamedApart() async throws {
		try await expectValues(
			fixture: [
				"Host.swift": """
				@Instantiable(generateMock: true)
				public final class Host: Instantiable, Marked {
				    public init(node: Node, peer: Peer) {
				        self.node = node
				        self.peer = peer
				    }
				    @Instantiated let node: Node
				    @Received let peer: Peer
				    public var marker = ""
				}
				""",
				"Node.swift": """
				@Instantiable
				public final class Node: Instantiable, Marked {
				    public init(loopBuilder: Instantiator<Loop>, token: Token?) {
				        self.loopBuilder = loopBuilder
				        self.token = token
				    }
				    @Instantiated let loopBuilder: Instantiator<Loop>
				    @Instantiated(onlyIfAvailable: true) let token: Token?
				    public var marker = ""
				}
				""",
				"Loop.swift": """
				@Instantiable
				public final class Loop: Instantiable, Marked {
				    public init(node: Node) {
				        self.node = node
				    }
				    @Instantiated let node: Node
				    public var marker = ""
				}
				""",
				"Peer.swift": """
				@Instantiable
				public final class Peer: Instantiable, Marked {
				    public init(node: Other) {
				        self.node = node
				    }
				    @Received let node: Other
				    public var marker = ""
				}
				""",
				"Other.swift": """
				@Instantiable
				public final class Other: Instantiable, Marked {
				    public init() {}
				    public var marker = ""
				}

				public final class Token: Marked {
				    public init() {}
				    public var marker = ""
				}
				""",
			],
			probes: [
				DifferentialValueProbe("Host.mock().node.loopBuilder.instantiate().node.loopBuilder.instantiate().node"),
				DifferentialValueProbe("Host.mock().peer"),
				DifferentialValueProbe(name: "overridden.node.loopBuilder.instantiate().node.loopBuilder.instantiate().node", expression: "Host.mock(safeDIOverrides: \(Self.namedApartOverrides)).node.loopBuilder.instantiate().node.loopBuilder.instantiate().node"),
				DifferentialValueProbe(name: "overridden.peer", expression: "Host.mock(safeDIOverrides: \(Self.namedApartOverrides)).peer"),
			],
			markers: ["node", "loop", "other", "token"],
			values: """
			probe Host.mock().node.loopBuilder.instantiate().node.loopBuilder.instantiate().node
			<1> Node
			  loopBuilder: <2> Instantiator<Loop>
			    instantiate(): <3> Loop
			      node: <4> Node
			        loopBuilder: <5> Instantiator<Loop>
			          instantiate(): <6> Loop
			            node: <7> Node
			              loopBuilder: <8> Instantiator<Loop> (not called: Node.loopBuilder is being called twice on this path)
			              token: nil
			              marker: String ""
			            marker: String ""
			          instantiate() again: <9> Loop
			            node: <10> Node
			              loopBuilder: <11> Instantiator<Loop> (not called: Node.loopBuilder is being called twice on this path)
			              token: nil
			              marker: String ""
			            marker: String ""
			        token: nil
			        marker: String ""
			      marker: String ""
			    instantiate() again: <12> Loop
			      node: <13> Node
			        loopBuilder: <14> Instantiator<Loop>
			          instantiate(): <15> Loop
			            node: <16> Node
			              loopBuilder: <17> Instantiator<Loop> (not called: Node.loopBuilder is being called twice on this path)
			              token: nil
			              marker: String ""
			            marker: String ""
			        token: nil
			        marker: String ""
			      marker: String ""
			  token: nil
			  marker: String ""
			probe Host.mock().peer
			<1> Peer
			  node: <2> Other
			    marker: String ""
			  marker: String ""
			probe overridden.node.loopBuilder.instantiate().node.loopBuilder.instantiate().node
			<1> Node
			  loopBuilder: <2> Instantiator<Loop>
			    instantiate(): <3> Loop
			      node: <4> Node
			        loopBuilder: <5> Instantiator<Loop>
			          instantiate(): <6> Loop
			            node: <7> Node
			              loopBuilder: <8> Instantiator<Loop> (not called: Node.loopBuilder is being called twice on this path)
			              token: <9> Token
			                marker: String "token"
			              marker: String "node"
			            marker: String "loop"
			          instantiate() again: <10> Loop
			            node: <11> Node
			              loopBuilder: <12> Instantiator<Loop> (not called: Node.loopBuilder is being called twice on this path)
			              token: <9> Token (seen)
			              marker: String "node"
			            marker: String "loop"
			        token: <9> Token (seen)
			        marker: String "node"
			      marker: String "loop"
			    instantiate() again: <13> Loop
			      node: <14> Node
			        loopBuilder: <15> Instantiator<Loop>
			          instantiate(): <16> Loop
			            node: <17> Node
			              loopBuilder: <18> Instantiator<Loop> (not called: Node.loopBuilder is being called twice on this path)
			              token: <9> Token (seen)
			              marker: String "node"
			            marker: String "loop"
			        token: <9> Token (seen)
			        marker: String "node"
			      marker: String "loop"
			  token: <9> Token (seen)
			  marker: String "node"
			probe overridden.peer
			<1> Peer
			  node: <2> Other
			    marker: String "other"
			  marker: String ""

			""",
		)
	}

	/// `Root` and `Mid` each build `A` through an `ErasedInstantiator`, and `Mid`, between `A` and the call that closes the
	/// cycle on it, declares the `token` `A` receives: `A`’s function takes `token` and returns the erased type, as its
	/// override does, so no call wraps what it returns again.
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenErasedInstantiatorClosesCycleOnFunctionThatTakesParameter() async throws {
		try await expectValues(
			fixture: [
				"Root.swift": """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable, Marked {
				    public init(token: Token, aBuilder: ErasedInstantiator<(), AnyA>) {
				        self.token = token
				        self.aBuilder = aBuilder
				    }
				    @Instantiated let token: Token
				    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) let aBuilder: ErasedInstantiator<(), AnyA>
				    public var marker = ""
				}

				public final class AnyA {
				    public init(_ a: A) { self.a = a }
				    public let a: A
				}
				""",
				"A.swift": """
				@Instantiable
				public final class A: Instantiable, Marked {
				    public init(token: Token, midBuilder: Instantiator<Mid>) {
				        self.token = token
				        self.midBuilder = midBuilder
				    }
				    @Received let token: Token
				    @Instantiated let midBuilder: Instantiator<Mid>
				    public var marker = ""
				}
				""",
				"Mid.swift": """
				@Instantiable
				public final class Mid: Instantiable, Marked {
				    public init(token: Token, aBuilder: ErasedInstantiator<(), AnyA>) {
				        self.token = token
				        self.aBuilder = aBuilder
				    }
				    @Instantiated let token: Token
				    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) let aBuilder: ErasedInstantiator<(), AnyA>
				    public var marker = ""
				}
				""",
				"Token.swift": """
				@Instantiable
				public final class Token: Instantiable, Marked {
				    public init() {}
				    public var marker = ""
				}
				""",
			],
			probes: [
				// An `ErasedInstantiator` is not traversed, so each probe calls the builders itself.
				DifferentialValueProbe("Root.mock().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "the second lap’s token is its mid’s", expression: "{ () -> Bool in let mid = Root.mock().aBuilder.instantiate().a.midBuilder.instantiate(); return mid.aBuilder.instantiate().a.token === mid.token }()"),
				DifferentialValueProbe(name: "overridden", expression: #"{ () -> (Token, Mid, AnyA) in let root = Root.mock(safeDIOverrides: .init(token: { marked(Token(), "token") }, aBuilder: .init(midBuilder: .init(token: { marked(Token(), "mid.token") }), { marked(A(token: $0, midBuilder: $1), "a") }))); let mid = root.aBuilder.instantiate().a.midBuilder.instantiate(); return (root.token, mid, mid.aBuilder.instantiate()) }()"#),
			],
			markers: ["token", "mid.token", "a"],
			values: """
			probe Root.mock().aBuilder.instantiate()
			<1> AnyA
			  a: <2> A
			    token: <3> Token
			      marker: String ""
			    midBuilder: <4> Instantiator<Mid>
			      instantiate(): <5> Mid
			        token: <6> Token
			          marker: String ""
			        aBuilder: <7> ErasedInstantiator<(), AnyA> (not traversed)
			        marker: String ""
			      instantiate() again: <8> Mid
			        token: <9> Token
			          marker: String ""
			        aBuilder: <10> ErasedInstantiator<(), AnyA> (not traversed)
			        marker: String ""
			    marker: String ""
			probe the second lap’s token is its mid’s
			Bool true
			probe overridden
			(Token, Mid, AnyA)
			  .0: <1> Token
			    marker: String "token"
			  .1: <2> Mid
			    token: <3> Token
			      marker: String "mid.token"
			    aBuilder: <4> ErasedInstantiator<(), AnyA> (not traversed)
			    marker: String ""
			  .2: <5> AnyA
			    a: <6> A
			      token: <3> Token (seen)
			      midBuilder: <7> Instantiator<Mid>
			        instantiate(): <8> Mid
			          token: <9> Token
			            marker: String "mid.token"
			          aBuilder: <10> ErasedInstantiator<(), AnyA> (not traversed)
			          marker: String ""
			        instantiate() again: <11> Mid
			          token: <12> Token
			            marker: String "mid.token"
			          aBuilder: <13> ErasedInstantiator<(), AnyA> (not traversed)
			          marker: String ""
			      marker: String "a"

			""",
		)
	}

	/// `Root` builds `editor` by value, and `Preview`, which `Editor` builds, builds it again as a `LazilyInstantiated`:
	/// the lazy call closes the cycle on the place by value above it. `Preview` also declares the `theme` the editor’s
	/// `Toolbar` receives, which the walk hands the editor’s function at each call.
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenLazyTwinClosesCycleOnPlaceByValueAndTypeBetweenDeclaresLabelTheCycleReceives() async throws {
		try await expectValues(
			fixture: [
				"Root.swift": """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable, Marked {
				    public init(theme: Theme, editor: Editor) {
				        self.theme = theme
				        self.editor = editor
				    }
				    @Instantiated let theme: Theme
				    @Instantiated let editor: Editor
				    public var marker = ""
				}
				""",
				"Editor.swift": """
				@Instantiable
				public final class Editor: Instantiable, Marked {
				    public init(previewBuilder: Instantiator<Preview>, toolbar: Toolbar) {
				        self.previewBuilder = previewBuilder
				        self.toolbar = toolbar
				    }
				    @Instantiated let previewBuilder: Instantiator<Preview>
				    @Instantiated let toolbar: Toolbar
				    public var marker = ""
				}
				""",
				"Preview.swift": """
				@Instantiable
				public final class Preview: Instantiable, Marked {
				    public init(theme: Theme, editor: LazilyInstantiated<Editor>) {
				        self.theme = theme
				        self.editor = editor
				    }
				    @Instantiated let theme: Theme
				    @Instantiated let editor: LazilyInstantiated<Editor>
				    public var marker = ""
				}
				""",
				"Toolbar.swift": """
				@Instantiable
				public final class Toolbar: Instantiable, Marked {
				    public init(theme: Theme) { self.theme = theme }
				    @Received let theme: Theme
				    public var marker = ""
				}
				""",
				"Theme.swift": """
				@Instantiable
				public final class Theme: Instantiable, Marked {
				    public init() {}
				    public var marker = ""
				}
				""",
			],
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe(name: "the preview’s editor’s toolbar holds the preview’s theme", expression: "{ () -> Bool in let preview = Root.mock().editor.previewBuilder.instantiate(); return preview.editor.instance.toolbar.theme === preview.theme }()"),
				DifferentialValueProbe(name: "overridden", expression: #"{ () -> (Root, Preview, Editor) in let root = Root.mock(safeDIOverrides: .init(theme: { marked(Theme(), "theme") }, editor: .init(previewBuilder: .init(theme: { marked(Theme(), "preview.theme") }, { marked(Preview(theme: $0, editor: $1), "preview") }), toolbar: { marked(Toolbar(theme: $0), "toolbar") }, { marked(Editor(previewBuilder: $0, toolbar: $1), "editor") }))); let preview = root.editor.previewBuilder.instantiate(); return (root, preview, preview.editor.instance) }()"#),
			],
			markers: ["theme", "preview.theme", "preview", "toolbar", "editor"],
			values: """
			probe Root.mock()
			<1> Root
			  theme: <2> Theme
			    marker: String ""
			  editor: <3> Editor
			    previewBuilder: <4> Instantiator<Preview>
			      instantiate(): <5> Preview
			        theme: <6> Theme
			          marker: String ""
			        editor: <7> LazilyInstantiated<Editor> (instance read last)
			        marker: String ""
			      instantiate() again: <8> Preview
			        theme: <9> Theme
			          marker: String ""
			        editor: <10> LazilyInstantiated<Editor> (instance read last)
			        marker: String ""
			    toolbar: <11> Toolbar
			      theme: <2> Theme (seen)
			      marker: String ""
			    marker: String ""
			  marker: String ""
			<7>.instance: <12> Editor
			  previewBuilder: <13> Instantiator<Preview>
			    instantiate(): <14> Preview
			      theme: <15> Theme
			        marker: String ""
			      editor: <16> LazilyInstantiated<Editor> (instance read last)
			      marker: String ""
			    instantiate() again: <17> Preview
			      theme: <18> Theme
			        marker: String ""
			      editor: <19> LazilyInstantiated<Editor> (instance read last)
			      marker: String ""
			  toolbar: <20> Toolbar
			    theme: <6> Theme (seen)
			    marker: String ""
			  marker: String ""
			<10>.instance: <21> Editor
			  previewBuilder: <22> Instantiator<Preview>
			    instantiate(): <23> Preview
			      theme: <24> Theme
			        marker: String ""
			      editor: <25> LazilyInstantiated<Editor> (instance read last)
			      marker: String ""
			  toolbar: <26> Toolbar
			    theme: <9> Theme (seen)
			    marker: String ""
			  marker: String ""
			<16>.instance: <27> Editor
			  previewBuilder: <28> Instantiator<Preview> (not called: Editor.previewBuilder is being called twice on this path)
			  toolbar: <29> Toolbar
			    theme: <15> Theme (seen)
			    marker: String ""
			  marker: String ""
			<19>.instance: <30> Editor
			  previewBuilder: <31> Instantiator<Preview> (not called: Editor.previewBuilder is being called twice on this path)
			  toolbar: <32> Toolbar
			    theme: <18> Theme (seen)
			    marker: String ""
			  marker: String ""
			<25>.instance: <33> Editor
			  previewBuilder: <34> Instantiator<Preview> (not called: Editor.previewBuilder is being called twice on this path)
			  toolbar: <35> Toolbar
			    theme: <24> Theme (seen)
			    marker: String ""
			  marker: String ""
			probe the preview’s editor’s toolbar holds the preview’s theme
			Bool true
			probe overridden
			(Root, Preview, Editor)
			  .0: <1> Root
			    theme: <2> Theme
			      marker: String "theme"
			    editor: <3> Editor
			      previewBuilder: <4> Instantiator<Preview>
			        instantiate(): <5> Preview
			          theme: <6> Theme
			            marker: String "preview.theme"
			          editor: <7> LazilyInstantiated<Editor> (instance read last)
			          marker: String "preview"
			        instantiate() again: <8> Preview
			          theme: <9> Theme
			            marker: String "preview.theme"
			          editor: <10> LazilyInstantiated<Editor> (instance read last)
			          marker: String "preview"
			      toolbar: <11> Toolbar
			        theme: <2> Theme (seen)
			        marker: String "toolbar"
			      marker: String "editor"
			    marker: String ""
			  .1: <12> Preview
			    theme: <13> Theme
			      marker: String "preview.theme"
			    editor: <14> LazilyInstantiated<Editor> (already instantiated, instance read last)
			    marker: String "preview"
			  .2: <15> Editor
			    previewBuilder: <16> Instantiator<Preview>
			      instantiate(): <17> Preview
			        theme: <18> Theme
			          marker: String "preview.theme"
			        editor: <19> LazilyInstantiated<Editor> (instance read last)
			        marker: String "preview"
			      instantiate() again: <20> Preview
			        theme: <21> Theme
			          marker: String "preview.theme"
			        editor: <22> LazilyInstantiated<Editor> (instance read last)
			        marker: String "preview"
			    toolbar: <23> Toolbar
			      theme: <13> Theme (seen)
			      marker: String "toolbar"
			    marker: String "editor"
			<7>.instance: <24> Editor
			  previewBuilder: <25> Instantiator<Preview>
			    instantiate(): <26> Preview
			      theme: <27> Theme
			        marker: String "preview.theme"
			      editor: <28> LazilyInstantiated<Editor> (instance read last)
			      marker: String "preview"
			    instantiate() again: <29> Preview
			      theme: <30> Theme
			        marker: String "preview.theme"
			      editor: <31> LazilyInstantiated<Editor> (instance read last)
			      marker: String "preview"
			  toolbar: <32> Toolbar
			    theme: <6> Theme (seen)
			    marker: String "toolbar"
			  marker: String "editor"
			<10>.instance: <33> Editor
			  previewBuilder: <34> Instantiator<Preview>
			    instantiate(): <35> Preview
			      theme: <36> Theme
			        marker: String "preview.theme"
			      editor: <37> LazilyInstantiated<Editor> (instance read last)
			      marker: String "preview"
			  toolbar: <38> Toolbar
			    theme: <9> Theme (seen)
			    marker: String "toolbar"
			  marker: String "editor"
			<14>.instance: <15> Editor (seen)
			<19>.instance: <39> Editor
			  previewBuilder: <40> Instantiator<Preview>
			    instantiate(): <41> Preview
			      theme: <42> Theme
			        marker: String "preview.theme"
			      editor: <43> LazilyInstantiated<Editor> (instance read last)
			      marker: String "preview"
			    instantiate() again: <44> Preview
			      theme: <45> Theme
			        marker: String "preview.theme"
			      editor: <46> LazilyInstantiated<Editor> (instance read last)
			      marker: String "preview"
			  toolbar: <47> Toolbar
			    theme: <18> Theme (seen)
			    marker: String "toolbar"
			  marker: String "editor"
			<22>.instance: <48> Editor
			  previewBuilder: <49> Instantiator<Preview>
			    instantiate(): <50> Preview
			      theme: <51> Theme
			        marker: String "preview.theme"
			      editor: <52> LazilyInstantiated<Editor> (instance read last)
			      marker: String "preview"
			  toolbar: <53> Toolbar
			    theme: <21> Theme (seen)
			    marker: String "toolbar"
			  marker: String "editor"
			<28>.instance: <54> Editor
			  previewBuilder: <55> Instantiator<Preview> (not called: Editor.previewBuilder is being called twice on this path)
			  toolbar: <56> Toolbar
			    theme: <27> Theme (seen)
			    marker: String "toolbar"
			  marker: String "editor"
			<31>.instance: <57> Editor
			  previewBuilder: <58> Instantiator<Preview> (not called: Editor.previewBuilder is being called twice on this path)
			  toolbar: <59> Toolbar
			    theme: <30> Theme (seen)
			    marker: String "toolbar"
			  marker: String "editor"
			<37>.instance: <60> Editor
			  previewBuilder: <61> Instantiator<Preview> (not called: Editor.previewBuilder is being called twice on this path)
			  toolbar: <62> Toolbar
			    theme: <36> Theme (seen)
			    marker: String "toolbar"
			  marker: String "editor"
			<43>.instance: <63> Editor
			  previewBuilder: <64> Instantiator<Preview> (not called: Editor.previewBuilder is being called twice on this path)
			  toolbar: <65> Toolbar
			    theme: <42> Theme (seen)
			    marker: String "toolbar"
			  marker: String "editor"
			<46>.instance: <66> Editor
			  previewBuilder: <67> Instantiator<Preview> (not called: Editor.previewBuilder is being called twice on this path)
			  toolbar: <68> Toolbar
			    theme: <45> Theme (seen)
			    marker: String "toolbar"
			  marker: String "editor"
			<52>.instance: <69> Editor
			  previewBuilder: <70> Instantiator<Preview> (not called: Editor.previewBuilder is being called twice on this path)
			  toolbar: <71> Toolbar
			    theme: <51> Theme (seen)
			    marker: String "toolbar"
			  marker: String "editor"

			""",
		)
	}

	/// `Preview` builds `Root`’s `editor` again as a `LazilyInstantiated`, closing the cycle on the place by value, and
	/// declares the `theme` the editor’s `Toolbar` receives only if available: nothing above `Root`’s `editor` declares
	/// it but the mock’s own override, so the root’s call hands that optional where the closing call hands the preview’s
	/// `theme`, and the function the two calls share takes `theme` as one optional parameter.
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenLazyTwinClosesCycleOnPlaceByValueAndOnlyTheTwinsViewHasLabelTheCycleReceives() async throws {
		try await expectValues(
			fixture: [
				"Root.swift": """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable, Marked {
				    public init(editor: Editor) { self.editor = editor }
				    @Instantiated let editor: Editor
				    public var marker = ""
				}
				""",
				"Editor.swift": """
				@Instantiable
				public final class Editor: Instantiable, Marked {
				    public init(previewBuilder: Instantiator<Preview>, toolbar: Toolbar) {
				        self.previewBuilder = previewBuilder
				        self.toolbar = toolbar
				    }
				    @Instantiated let previewBuilder: Instantiator<Preview>
				    @Instantiated let toolbar: Toolbar
				    public var marker = ""
				}
				""",
				"Preview.swift": """
				@Instantiable
				public final class Preview: Instantiable, Marked {
				    public init(theme: Theme, editor: LazilyInstantiated<Editor>) {
				        self.theme = theme
				        self.editor = editor
				    }
				    @Instantiated let theme: Theme
				    @Instantiated let editor: LazilyInstantiated<Editor>
				    public var marker = ""
				}
				""",
				"Toolbar.swift": """
				@Instantiable
				public final class Toolbar: Instantiable, Marked {
				    public init(theme: Theme?) { self.theme = theme }
				    @Received(onlyIfAvailable: true) let theme: Theme?
				    public var marker = ""
				}
				""",
				"Theme.swift": """
				@Instantiable
				public final class Theme: Instantiable, Marked {
				    public init() {}
				    public var marker = ""
				}
				""",
			],
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe(name: "the root’s editor’s toolbar holds no theme", expression: "Root.mock().editor.toolbar.theme == nil"),
				DifferentialValueProbe(name: "the preview’s editor’s toolbar holds the preview’s theme", expression: "{ () -> Bool in let preview = Root.mock().editor.previewBuilder.instantiate(); return preview.editor.instance.toolbar.theme === preview.theme }()"),
				DifferentialValueProbe(name: "overridden", expression: #"{ () -> (Root, Preview, Editor) in let root = Root.mock(safeDIOverrides: .init(theme: marked(Theme(), "theme"))); let preview = root.editor.previewBuilder.instantiate(); return (root, preview, preview.editor.instance) }()"#),
			],
			markers: ["theme"],
			values: """
			probe Root.mock()
			<1> Root
			  editor: <2> Editor
			    previewBuilder: <3> Instantiator<Preview>
			      instantiate(): <4> Preview
			        theme: <5> Theme
			          marker: String ""
			        editor: <6> LazilyInstantiated<Editor> (instance read last)
			        marker: String ""
			      instantiate() again: <7> Preview
			        theme: <8> Theme
			          marker: String ""
			        editor: <9> LazilyInstantiated<Editor> (instance read last)
			        marker: String ""
			    toolbar: <10> Toolbar
			      theme: nil
			      marker: String ""
			    marker: String ""
			  marker: String ""
			<6>.instance: <11> Editor
			  previewBuilder: <12> Instantiator<Preview>
			    instantiate(): <13> Preview
			      theme: <14> Theme
			        marker: String ""
			      editor: <15> LazilyInstantiated<Editor> (instance read last)
			      marker: String ""
			    instantiate() again: <16> Preview
			      theme: <17> Theme
			        marker: String ""
			      editor: <18> LazilyInstantiated<Editor> (instance read last)
			      marker: String ""
			  toolbar: <19> Toolbar
			    theme: <5> Theme (seen)
			    marker: String ""
			  marker: String ""
			<9>.instance: <20> Editor
			  previewBuilder: <21> Instantiator<Preview>
			    instantiate(): <22> Preview
			      theme: <23> Theme
			        marker: String ""
			      editor: <24> LazilyInstantiated<Editor> (instance read last)
			      marker: String ""
			  toolbar: <25> Toolbar
			    theme: <8> Theme (seen)
			    marker: String ""
			  marker: String ""
			<15>.instance: <26> Editor
			  previewBuilder: <27> Instantiator<Preview> (not called: Editor.previewBuilder is being called twice on this path)
			  toolbar: <28> Toolbar
			    theme: <14> Theme (seen)
			    marker: String ""
			  marker: String ""
			<18>.instance: <29> Editor
			  previewBuilder: <30> Instantiator<Preview> (not called: Editor.previewBuilder is being called twice on this path)
			  toolbar: <31> Toolbar
			    theme: <17> Theme (seen)
			    marker: String ""
			  marker: String ""
			<24>.instance: <32> Editor
			  previewBuilder: <33> Instantiator<Preview> (not called: Editor.previewBuilder is being called twice on this path)
			  toolbar: <34> Toolbar
			    theme: <23> Theme (seen)
			    marker: String ""
			  marker: String ""
			probe the root’s editor’s toolbar holds no theme
			Bool true
			probe the preview’s editor’s toolbar holds the preview’s theme
			Bool true
			probe overridden
			(Root, Preview, Editor)
			  .0: <1> Root
			    editor: <2> Editor
			      previewBuilder: <3> Instantiator<Preview>
			        instantiate(): <4> Preview
			          theme: <5> Theme
			            marker: String ""
			          editor: <6> LazilyInstantiated<Editor> (instance read last)
			          marker: String ""
			        instantiate() again: <7> Preview
			          theme: <8> Theme
			            marker: String ""
			          editor: <9> LazilyInstantiated<Editor> (instance read last)
			          marker: String ""
			      toolbar: <10> Toolbar
			        theme: <11> Theme
			          marker: String "theme"
			        marker: String ""
			      marker: String ""
			    marker: String ""
			  .1: <12> Preview
			    theme: <13> Theme
			      marker: String ""
			    editor: <14> LazilyInstantiated<Editor> (already instantiated, instance read last)
			    marker: String ""
			  .2: <15> Editor
			    previewBuilder: <16> Instantiator<Preview>
			      instantiate(): <17> Preview
			        theme: <18> Theme
			          marker: String ""
			        editor: <19> LazilyInstantiated<Editor> (instance read last)
			        marker: String ""
			      instantiate() again: <20> Preview
			        theme: <21> Theme
			          marker: String ""
			        editor: <22> LazilyInstantiated<Editor> (instance read last)
			        marker: String ""
			    toolbar: <23> Toolbar
			      theme: <13> Theme (seen)
			      marker: String ""
			    marker: String ""
			<6>.instance: <24> Editor
			  previewBuilder: <25> Instantiator<Preview>
			    instantiate(): <26> Preview
			      theme: <27> Theme
			        marker: String ""
			      editor: <28> LazilyInstantiated<Editor> (instance read last)
			      marker: String ""
			    instantiate() again: <29> Preview
			      theme: <30> Theme
			        marker: String ""
			      editor: <31> LazilyInstantiated<Editor> (instance read last)
			      marker: String ""
			  toolbar: <32> Toolbar
			    theme: <5> Theme (seen)
			    marker: String ""
			  marker: String ""
			<9>.instance: <33> Editor
			  previewBuilder: <34> Instantiator<Preview>
			    instantiate(): <35> Preview
			      theme: <36> Theme
			        marker: String ""
			      editor: <37> LazilyInstantiated<Editor> (instance read last)
			      marker: String ""
			  toolbar: <38> Toolbar
			    theme: <8> Theme (seen)
			    marker: String ""
			  marker: String ""
			<14>.instance: <15> Editor (seen)
			<19>.instance: <39> Editor
			  previewBuilder: <40> Instantiator<Preview>
			    instantiate(): <41> Preview
			      theme: <42> Theme
			        marker: String ""
			      editor: <43> LazilyInstantiated<Editor> (instance read last)
			      marker: String ""
			    instantiate() again: <44> Preview
			      theme: <45> Theme
			        marker: String ""
			      editor: <46> LazilyInstantiated<Editor> (instance read last)
			      marker: String ""
			  toolbar: <47> Toolbar
			    theme: <18> Theme (seen)
			    marker: String ""
			  marker: String ""
			<22>.instance: <48> Editor
			  previewBuilder: <49> Instantiator<Preview>
			    instantiate(): <50> Preview
			      theme: <51> Theme
			        marker: String ""
			      editor: <52> LazilyInstantiated<Editor> (instance read last)
			      marker: String ""
			  toolbar: <53> Toolbar
			    theme: <21> Theme (seen)
			    marker: String ""
			  marker: String ""
			<28>.instance: <54> Editor
			  previewBuilder: <55> Instantiator<Preview> (not called: Editor.previewBuilder is being called twice on this path)
			  toolbar: <56> Toolbar
			    theme: <27> Theme (seen)
			    marker: String ""
			  marker: String ""
			<31>.instance: <57> Editor
			  previewBuilder: <58> Instantiator<Preview> (not called: Editor.previewBuilder is being called twice on this path)
			  toolbar: <59> Toolbar
			    theme: <30> Theme (seen)
			    marker: String ""
			  marker: String ""
			<37>.instance: <60> Editor
			  previewBuilder: <61> Instantiator<Preview> (not called: Editor.previewBuilder is being called twice on this path)
			  toolbar: <62> Toolbar
			    theme: <36> Theme (seen)
			    marker: String ""
			  marker: String ""
			<43>.instance: <63> Editor
			  previewBuilder: <64> Instantiator<Preview> (not called: Editor.previewBuilder is being called twice on this path)
			  toolbar: <65> Toolbar
			    theme: <42> Theme (seen)
			    marker: String ""
			  marker: String ""
			<46>.instance: <66> Editor
			  previewBuilder: <67> Instantiator<Preview> (not called: Editor.previewBuilder is being called twice on this path)
			  toolbar: <68> Toolbar
			    theme: <45> Theme (seen)
			    marker: String ""
			  marker: String ""
			<52>.instance: <69> Editor
			  previewBuilder: <70> Instantiator<Preview> (not called: Editor.previewBuilder is being called twice on this path)
			  toolbar: <71> Toolbar
			    theme: <51> Theme (seen)
			    marker: String ""
			  marker: String ""

			""",
		)
	}

	/// `Logger` receives `t3Builder` only if available, so `Home` and `T0` each build `logger` after `t3Builder`, whose
	/// function today’s mock hands `logger` as a parameter that every call passes `nil`: a function that takes no such
	/// parameter and builds each `T3` with `nil` builds the same values.
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenEveryCallPassesNilForLabelBuiltAfterTheCycle() async throws {
		try await expectValues(
			fixture: [
				"Home.swift": """
				@Instantiable(generateMock: true)
				public final class Home: Instantiable, Marked {
				    public init(session: Session, logger: Logger, t3Builder: Instantiator<T3>) {
				        self.session = session
				        self.logger = logger
				        self.t3Builder = t3Builder
				    }
				    @Instantiated let session: Session
				    @Instantiated let logger: Logger
				    @Instantiated let t3Builder: Instantiator<T3>
				    public var marker = ""
				}
				""",
				"T3.swift": """
				@Instantiable
				public final class T3: Instantiable, Marked {
				    public init(session: Session?, logger: Logger?, t0Builder: Instantiator<T0>, t4Builder: Instantiator<T4>) {
				        self.session = session
				        self.logger = logger
				        self.t0Builder = t0Builder
				        self.t4Builder = t4Builder
				    }
				    @Received(onlyIfAvailable: true) let session: Session?
				    @Received(onlyIfAvailable: true) let logger: Logger?
				    @Instantiated let t0Builder: Instantiator<T0>
				    @Instantiated let t4Builder: Instantiator<T4>
				    public var marker = ""
				}
				""",
				"T0.swift": """
				@Instantiable
				public final class T0: Instantiable, Marked {
				    public init(session: Session, logger: Logger, t3Builder: Instantiator<T3>) {
				        self.session = session
				        self.logger = logger
				        self.t3Builder = t3Builder
				    }
				    @Instantiated let session: Session
				    @Instantiated let logger: Logger
				    @Instantiated let t3Builder: Instantiator<T3>
				    public var marker = ""
				}
				""",
				"T4.swift": """
				@Instantiable
				public final class T4: Instantiable, Marked {
				    public init(t3Builder: Instantiator<T3>) { self.t3Builder = t3Builder }
				    @Instantiated let t3Builder: Instantiator<T3>
				    public var marker = ""
				}
				""",
				"Session.swift": """
				@Instantiable
				public final class Session: Instantiable, Marked {
				    public init() {}
				    public var marker = ""
				}
				""",
				"Logger.swift": """
				@Instantiable
				public final class Logger: Instantiable, Marked {
				    public init(t3Builder: Instantiator<T3>?) { self.t3Builder = t3Builder }
				    @Received(onlyIfAvailable: true) let t3Builder: Instantiator<T3>?
				    public var marker = ""
				}
				""",
			],
			probes: [
				DifferentialValueProbe("Home.mock()"),
				DifferentialValueProbe("Home.mock().t3Builder.instantiate()"),
				DifferentialValueProbe("Home.mock().t3Builder.instantiate().t0Builder.instantiate().t3Builder.instantiate()"),
				DifferentialValueProbe("Home.mock().t3Builder.instantiate().t4Builder.instantiate().t3Builder.instantiate()"),
				DifferentialValueProbe(name: "no lap’s T3 holds a logger", expression: "{ () -> [Bool] in let first = Home.mock().t3Builder.instantiate(); return [first.logger == nil, first.t0Builder.instantiate().t3Builder.instantiate().logger == nil, first.t4Builder.instantiate().t3Builder.instantiate().logger == nil] }()"),
			],
			markers: [],
			// The values run to 4832 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
			values: "sha256 b96d2d4f24003e726d03444332ea9fbed479f76fba7018ca7c42faa49df8fa9d, 4832 lines",
		)
	}

	/// `First` holds `token` as a `LazilyInstantiated` and `Second` by value, and each builds, through an `Instantiator`,
	/// the `Reader` that receives it: one node of one label and type is built beneath both forms in one `mock()`, by two
	/// functions of one name that the mock names apart, and each `Reader` holds the token of the type that built it.
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenOneNodeIsBuiltByBuildersBeneathItsLabelHeldLazilyAndByValue() async throws {
		try await expectValues(
			fixture: [
				"Root.swift": """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable, Marked {
				    public init(first: First, second: Second) {
				        self.first = first
				        self.second = second
				    }
				    @Instantiated let first: First
				    @Instantiated let second: Second
				    public var marker = ""
				}
				""",
				"First.swift": """
				@Instantiable
				public final class First: Instantiable, Marked {
				    public init(token: LazilyInstantiated<Token>, readerBuilder: Instantiator<Reader>) {
				        self.token = token
				        self.readerBuilder = readerBuilder
				    }
				    @Instantiated let token: LazilyInstantiated<Token>
				    @Instantiated let readerBuilder: Instantiator<Reader>
				    public var marker = ""
				}
				""",
				"Second.swift": """
				@Instantiable
				public final class Second: Instantiable, Marked {
				    public init(token: Token, readerBuilder: Instantiator<Reader>) {
				        self.token = token
				        self.readerBuilder = readerBuilder
				    }
				    @Instantiated let token: Token
				    @Instantiated let readerBuilder: Instantiator<Reader>
				    public var marker = ""
				}
				""",
				"Reader.swift": """
				@Instantiable
				public final class Reader: Instantiable, Marked {
				    public init(token: Token) { self.token = token }
				    @Received let token: Token
				    public var marker = ""
				}
				""",
				"Token.swift": """
				@Instantiable
				public final class Token: Instantiable, Marked {
				    public init() {}
				    public var marker = ""
				}
				""",
			],
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe(name: "each reader holds the token of the type that built it", expression: "{ () -> [Bool] in let root = Root.mock(); return [root.first.readerBuilder.instantiate().token === root.first.token.instance, root.second.readerBuilder.instantiate().token === root.second.token, root.first.readerBuilder.instantiate().token !== root.second.readerBuilder.instantiate().token] }()"),
				DifferentialValueProbe(name: "overridden", expression: #"Root.mock(safeDIOverrides: .init(first: .init(token: { marked(Token(), "first.token") }, readerBuilder: { marked(Reader(token: $0), "first.reader") }), second: .init(token: { marked(Token(), "second.token") }, readerBuilder: { marked(Reader(token: $0), "second.reader") })))"#),
			],
			markers: ["first.token", "first.reader", "second.token", "second.reader"],
			values: """
			probe Root.mock()
			<1> Root
			  first: <2> First
			    token: <3> LazilyInstantiated<Token> (instance read last)
			    readerBuilder: <4> Instantiator<Reader>
			      instantiate(): <5> Reader
			        token: <6> Token
			          marker: String ""
			        marker: String ""
			      instantiate() again: <7> Reader
			        token: <6> Token (seen)
			        marker: String ""
			    marker: String ""
			  second: <8> Second
			    token: <9> Token
			      marker: String ""
			    readerBuilder: <10> Instantiator<Reader>
			      instantiate(): <11> Reader
			        token: <9> Token (seen)
			        marker: String ""
			      instantiate() again: <12> Reader
			        token: <9> Token (seen)
			        marker: String ""
			    marker: String ""
			  marker: String ""
			<3>.instance: <6> Token (seen)
			probe each reader holds the token of the type that built it
			Array<Bool>
			  0: Bool true
			  1: Bool true
			  2: Bool true
			probe overridden
			<1> Root
			  first: <2> First
			    token: <3> LazilyInstantiated<Token> (instance read last)
			    readerBuilder: <4> Instantiator<Reader>
			      instantiate(): <5> Reader
			        token: <6> Token
			          marker: String "first.token"
			        marker: String "first.reader"
			      instantiate() again: <7> Reader
			        token: <6> Token (seen)
			        marker: String "first.reader"
			    marker: String ""
			  second: <8> Second
			    token: <9> Token
			      marker: String "second.token"
			    readerBuilder: <10> Instantiator<Reader>
			      instantiate(): <11> Reader
			        token: <9> Token (seen)
			        marker: String "second.reader"
			      instantiate() again: <12> Reader
			        token: <9> Token (seen)
			        marker: String "second.reader"
			    marker: String ""
			  marker: String ""
			<3>.instance: <6> Token (seen)

			""",
		)
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenTypeBuiltAlongEdgeConfigurationsLeaveOutTakesDefaultValuedParameter() async throws {
		// `Parent`’s configuration has no field for its child, so the walk builds each `Child` of the ring with its
		// initializer’s own default, a new `State` each time, and no override reaches one.
		try await expectValues(
			fixture: [
				"Root.swift": """
				public final class State {
				    public init() {}
				}

				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(parentBuilder: Instantiator<Parent>) {
				        self.parentBuilder = parentBuilder
				    }

				    @Instantiated let parentBuilder: Instantiator<Parent>
				}
				""",
				"Parent.swift": """
				@Instantiable
				public final class Parent: Instantiable, Marked {
				    public init(childBuilder: Instantiator<Child>) {
				        self.childBuilder = childBuilder
				    }

				    @Instantiated let childBuilder: Instantiator<Child>
				    public var marker = ""
				}
				""",
				"Child.swift": """
				@Instantiable
				public final class Child: Instantiable, Marked {
				    public init(parentBuilder: Instantiator<Parent>, state: State = State()) {
				        self.parentBuilder = parentBuilder
				        self.state = state
				    }

				    @Instantiated let parentBuilder: Instantiator<Parent>
				    let state: State
				    public var marker = ""
				}
				""",
			],
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe(name: "each child takes a state of its own", expression: "[Root.mock().parentBuilder.instantiate()].map { $0.childBuilder.instantiate().state === $0.childBuilder.instantiate().state }"),
				DifferentialValueProbe(name: "each lap takes a state of its own", expression: "[Root.mock().parentBuilder.instantiate().childBuilder.instantiate()].map { $0.state === $0.parentBuilder.instantiate().childBuilder.instantiate().state }"),
				DifferentialValueProbe(name: "overridden", expression: #"Root.mock(safeDIOverrides: .init(parentBuilder: .init({ marked(Parent(childBuilder: $0), "parent") })))"#),
			],
			markers: ["parent"],
			values: """
			probe Root.mock()
			<1> Root
			  parentBuilder: <2> Instantiator<Parent>
			    instantiate(): <3> Parent
			      childBuilder: <4> Instantiator<Child>
			        instantiate(): <5> Child
			          parentBuilder: <6> Instantiator<Parent>
			            instantiate(): <7> Parent
			              childBuilder: <8> Instantiator<Child>
			                instantiate(): <9> Child
			                  parentBuilder: <10> Instantiator<Parent>
			                    instantiate(): <11> Parent
			                      childBuilder: <12> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String ""
			                    instantiate() again: <13> Parent
			                      childBuilder: <14> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String ""
			                  state: <15> State
			                  marker: String ""
			                instantiate() again: <16> Child
			                  parentBuilder: <17> Instantiator<Parent>
			                    instantiate(): <18> Parent
			                      childBuilder: <19> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String ""
			                  state: <20> State
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <21> Parent
			              childBuilder: <22> Instantiator<Child>
			                instantiate(): <23> Child
			                  parentBuilder: <24> Instantiator<Parent>
			                    instantiate(): <25> Parent
			                      childBuilder: <26> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String ""
			                  state: <27> State
			                  marker: String ""
			              marker: String ""
			          state: <28> State
			          marker: String ""
			        instantiate() again: <29> Child
			          parentBuilder: <30> Instantiator<Parent>
			            instantiate(): <31> Parent
			              childBuilder: <32> Instantiator<Child>
			                instantiate(): <33> Child
			                  parentBuilder: <34> Instantiator<Parent>
			                    instantiate(): <35> Parent
			                      childBuilder: <36> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String ""
			                  state: <37> State
			                  marker: String ""
			              marker: String ""
			          state: <38> State
			          marker: String ""
			      marker: String ""
			    instantiate() again: <39> Parent
			      childBuilder: <40> Instantiator<Child>
			        instantiate(): <41> Child
			          parentBuilder: <42> Instantiator<Parent>
			            instantiate(): <43> Parent
			              childBuilder: <44> Instantiator<Child>
			                instantiate(): <45> Child
			                  parentBuilder: <46> Instantiator<Parent>
			                    instantiate(): <47> Parent
			                      childBuilder: <48> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String ""
			                  state: <49> State
			                  marker: String ""
			              marker: String ""
			          state: <50> State
			          marker: String ""
			      marker: String ""
			probe each child takes a state of its own
			Array<Bool>
			  0: Bool false
			probe each lap takes a state of its own
			Array<Bool>
			  0: Bool false
			probe overridden
			<1> Root
			  parentBuilder: <2> Instantiator<Parent>
			    instantiate(): <3> Parent
			      childBuilder: <4> Instantiator<Child>
			        instantiate(): <5> Child
			          parentBuilder: <6> Instantiator<Parent>
			            instantiate(): <7> Parent
			              childBuilder: <8> Instantiator<Child>
			                instantiate(): <9> Child
			                  parentBuilder: <10> Instantiator<Parent>
			                    instantiate(): <11> Parent
			                      childBuilder: <12> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String "parent"
			                    instantiate() again: <13> Parent
			                      childBuilder: <14> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String "parent"
			                  state: <15> State
			                  marker: String ""
			                instantiate() again: <16> Child
			                  parentBuilder: <17> Instantiator<Parent>
			                    instantiate(): <18> Parent
			                      childBuilder: <19> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String "parent"
			                  state: <20> State
			                  marker: String ""
			              marker: String "parent"
			            instantiate() again: <21> Parent
			              childBuilder: <22> Instantiator<Child>
			                instantiate(): <23> Child
			                  parentBuilder: <24> Instantiator<Parent>
			                    instantiate(): <25> Parent
			                      childBuilder: <26> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String "parent"
			                  state: <27> State
			                  marker: String ""
			              marker: String "parent"
			          state: <28> State
			          marker: String ""
			        instantiate() again: <29> Child
			          parentBuilder: <30> Instantiator<Parent>
			            instantiate(): <31> Parent
			              childBuilder: <32> Instantiator<Child>
			                instantiate(): <33> Child
			                  parentBuilder: <34> Instantiator<Parent>
			                    instantiate(): <35> Parent
			                      childBuilder: <36> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String "parent"
			                  state: <37> State
			                  marker: String ""
			              marker: String "parent"
			          state: <38> State
			          marker: String ""
			      marker: String "parent"
			    instantiate() again: <39> Parent
			      childBuilder: <40> Instantiator<Child>
			        instantiate(): <41> Child
			          parentBuilder: <42> Instantiator<Parent>
			            instantiate(): <43> Parent
			              childBuilder: <44> Instantiator<Child>
			                instantiate(): <45> Child
			                  parentBuilder: <46> Instantiator<Parent>
			                    instantiate(): <47> Parent
			                      childBuilder: <48> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String "parent"
			                  state: <49> State
			                  marker: String ""
			              marker: String "parent"
			          state: <50> State
			          marker: String ""
			      marker: String "parent"

			""",
		)
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenTypesBeneathEdgeConfigurationsLeaveOutTakeDefaultValuedParameters() async throws {
		// `Leaf`, `Bud` and `Twig` are off the cycle and built only beneath `Child`, which the configurations leave out: the
		// walk builds each with its initializer’s own default, a new `State` for each one an instantiator builds.
		try await expectValues(
			fixture: [
				"Root.swift": """
				public final class State {
				    public init() {}
				}

				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(parentBuilder: Instantiator<Parent>) {
				        self.parentBuilder = parentBuilder
				    }

				    @Instantiated let parentBuilder: Instantiator<Parent>
				}
				""",
				"Parent.swift": """
				@Instantiable
				public final class Parent: Instantiable, Marked {
				    public init(childBuilder: Instantiator<Child>) {
				        self.childBuilder = childBuilder
				    }

				    @Instantiated let childBuilder: Instantiator<Child>
				    public var marker = ""
				}
				""",
				"Child.swift": """
				@Instantiable
				public final class Child: Instantiable, Marked {
				    public init(parentBuilder: Instantiator<Parent>, leafBuilder: Instantiator<Leaf>, twig: Twig) {
				        self.parentBuilder = parentBuilder
				        self.leafBuilder = leafBuilder
				        self.twig = twig
				    }

				    @Instantiated let parentBuilder: Instantiator<Parent>
				    @Instantiated let leafBuilder: Instantiator<Leaf>
				    @Instantiated let twig: Twig
				    public var marker = ""
				}
				""",
				"Leaf.swift": """
				@Instantiable
				public final class Leaf: Instantiable, Marked {
				    public init(budBuilder: Instantiator<Bud>, state: State = State()) {
				        self.budBuilder = budBuilder
				        self.state = state
				    }

				    @Instantiated let budBuilder: Instantiator<Bud>
				    let state: State
				    public var marker = ""
				}

				@Instantiable
				public final class Bud: Instantiable, Marked {
				    public init(state: State = State()) {
				        self.state = state
				    }

				    let state: State
				    public var marker = ""
				}

				@Instantiable
				public final class Twig: Instantiable, Marked {
				    public init(state: State = State()) {
				        self.state = state
				    }

				    let state: State
				    public var marker = ""
				}
				""",
			],
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe(name: "each leaf takes a state of its own", expression: "[Root.mock().parentBuilder.instantiate().childBuilder.instantiate()].map { $0.leafBuilder.instantiate().state === $0.leafBuilder.instantiate().state }"),
				DifferentialValueProbe(name: "each bud takes a state of its own", expression: "[Root.mock().parentBuilder.instantiate().childBuilder.instantiate().leafBuilder.instantiate()].map { $0.budBuilder.instantiate().state === $0.budBuilder.instantiate().state }"),
				DifferentialValueProbe(name: "overridden", expression: #"Root.mock(safeDIOverrides: .init(parentBuilder: .init({ marked(Parent(childBuilder: $0), "parent") })))"#),
			],
			markers: ["parent"],
			values: """
			probe Root.mock()
			<1> Root
			  parentBuilder: <2> Instantiator<Parent>
			    instantiate(): <3> Parent
			      childBuilder: <4> Instantiator<Child>
			        instantiate(): <5> Child
			          parentBuilder: <6> Instantiator<Parent>
			            instantiate(): <7> Parent
			              childBuilder: <8> Instantiator<Child>
			                instantiate(): <9> Child
			                  parentBuilder: <10> Instantiator<Parent>
			                    instantiate(): <11> Parent
			                      childBuilder: <12> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String ""
			                    instantiate() again: <13> Parent
			                      childBuilder: <14> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String ""
			                  leafBuilder: <15> Instantiator<Leaf>
			                    instantiate(): <16> Leaf
			                      budBuilder: <17> Instantiator<Bud>
			                        instantiate(): <18> Bud
			                          state: <19> State
			                          marker: String ""
			                        instantiate() again: <20> Bud
			                          state: <21> State
			                          marker: String ""
			                      state: <22> State
			                      marker: String ""
			                    instantiate() again: <23> Leaf
			                      budBuilder: <24> Instantiator<Bud>
			                        instantiate(): <25> Bud
			                          state: <26> State
			                          marker: String ""
			                      state: <27> State
			                      marker: String ""
			                  twig: <28> Twig
			                    state: <29> State
			                    marker: String ""
			                  marker: String ""
			                instantiate() again: <30> Child
			                  parentBuilder: <31> Instantiator<Parent>
			                    instantiate(): <32> Parent
			                      childBuilder: <33> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String ""
			                  leafBuilder: <34> Instantiator<Leaf>
			                    instantiate(): <35> Leaf
			                      budBuilder: <36> Instantiator<Bud>
			                        instantiate(): <37> Bud
			                          state: <38> State
			                          marker: String ""
			                      state: <39> State
			                      marker: String ""
			                  twig: <40> Twig
			                    state: <41> State
			                    marker: String ""
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <42> Parent
			              childBuilder: <43> Instantiator<Child>
			                instantiate(): <44> Child
			                  parentBuilder: <45> Instantiator<Parent>
			                    instantiate(): <46> Parent
			                      childBuilder: <47> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String ""
			                  leafBuilder: <48> Instantiator<Leaf>
			                    instantiate(): <49> Leaf
			                      budBuilder: <50> Instantiator<Bud>
			                        instantiate(): <51> Bud
			                          state: <52> State
			                          marker: String ""
			                      state: <53> State
			                      marker: String ""
			                  twig: <54> Twig
			                    state: <55> State
			                    marker: String ""
			                  marker: String ""
			              marker: String ""
			          leafBuilder: <56> Instantiator<Leaf>
			            instantiate(): <57> Leaf
			              budBuilder: <58> Instantiator<Bud>
			                instantiate(): <59> Bud
			                  state: <60> State
			                  marker: String ""
			                instantiate() again: <61> Bud
			                  state: <62> State
			                  marker: String ""
			              state: <63> State
			              marker: String ""
			            instantiate() again: <64> Leaf
			              budBuilder: <65> Instantiator<Bud>
			                instantiate(): <66> Bud
			                  state: <67> State
			                  marker: String ""
			              state: <68> State
			              marker: String ""
			          twig: <69> Twig
			            state: <70> State
			            marker: String ""
			          marker: String ""
			        instantiate() again: <71> Child
			          parentBuilder: <72> Instantiator<Parent>
			            instantiate(): <73> Parent
			              childBuilder: <74> Instantiator<Child>
			                instantiate(): <75> Child
			                  parentBuilder: <76> Instantiator<Parent>
			                    instantiate(): <77> Parent
			                      childBuilder: <78> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String ""
			                  leafBuilder: <79> Instantiator<Leaf>
			                    instantiate(): <80> Leaf
			                      budBuilder: <81> Instantiator<Bud>
			                        instantiate(): <82> Bud
			                          state: <83> State
			                          marker: String ""
			                      state: <84> State
			                      marker: String ""
			                  twig: <85> Twig
			                    state: <86> State
			                    marker: String ""
			                  marker: String ""
			              marker: String ""
			          leafBuilder: <87> Instantiator<Leaf>
			            instantiate(): <88> Leaf
			              budBuilder: <89> Instantiator<Bud>
			                instantiate(): <90> Bud
			                  state: <91> State
			                  marker: String ""
			              state: <92> State
			              marker: String ""
			          twig: <93> Twig
			            state: <94> State
			            marker: String ""
			          marker: String ""
			      marker: String ""
			    instantiate() again: <95> Parent
			      childBuilder: <96> Instantiator<Child>
			        instantiate(): <97> Child
			          parentBuilder: <98> Instantiator<Parent>
			            instantiate(): <99> Parent
			              childBuilder: <100> Instantiator<Child>
			                instantiate(): <101> Child
			                  parentBuilder: <102> Instantiator<Parent>
			                    instantiate(): <103> Parent
			                      childBuilder: <104> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String ""
			                  leafBuilder: <105> Instantiator<Leaf>
			                    instantiate(): <106> Leaf
			                      budBuilder: <107> Instantiator<Bud>
			                        instantiate(): <108> Bud
			                          state: <109> State
			                          marker: String ""
			                      state: <110> State
			                      marker: String ""
			                  twig: <111> Twig
			                    state: <112> State
			                    marker: String ""
			                  marker: String ""
			              marker: String ""
			          leafBuilder: <113> Instantiator<Leaf>
			            instantiate(): <114> Leaf
			              budBuilder: <115> Instantiator<Bud>
			                instantiate(): <116> Bud
			                  state: <117> State
			                  marker: String ""
			              state: <118> State
			              marker: String ""
			          twig: <119> Twig
			            state: <120> State
			            marker: String ""
			          marker: String ""
			      marker: String ""
			probe each leaf takes a state of its own
			Array<Bool>
			  0: Bool false
			probe each bud takes a state of its own
			Array<Bool>
			  0: Bool false
			probe overridden
			<1> Root
			  parentBuilder: <2> Instantiator<Parent>
			    instantiate(): <3> Parent
			      childBuilder: <4> Instantiator<Child>
			        instantiate(): <5> Child
			          parentBuilder: <6> Instantiator<Parent>
			            instantiate(): <7> Parent
			              childBuilder: <8> Instantiator<Child>
			                instantiate(): <9> Child
			                  parentBuilder: <10> Instantiator<Parent>
			                    instantiate(): <11> Parent
			                      childBuilder: <12> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String "parent"
			                    instantiate() again: <13> Parent
			                      childBuilder: <14> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String "parent"
			                  leafBuilder: <15> Instantiator<Leaf>
			                    instantiate(): <16> Leaf
			                      budBuilder: <17> Instantiator<Bud>
			                        instantiate(): <18> Bud
			                          state: <19> State
			                          marker: String ""
			                        instantiate() again: <20> Bud
			                          state: <21> State
			                          marker: String ""
			                      state: <22> State
			                      marker: String ""
			                    instantiate() again: <23> Leaf
			                      budBuilder: <24> Instantiator<Bud>
			                        instantiate(): <25> Bud
			                          state: <26> State
			                          marker: String ""
			                      state: <27> State
			                      marker: String ""
			                  twig: <28> Twig
			                    state: <29> State
			                    marker: String ""
			                  marker: String ""
			                instantiate() again: <30> Child
			                  parentBuilder: <31> Instantiator<Parent>
			                    instantiate(): <32> Parent
			                      childBuilder: <33> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String "parent"
			                  leafBuilder: <34> Instantiator<Leaf>
			                    instantiate(): <35> Leaf
			                      budBuilder: <36> Instantiator<Bud>
			                        instantiate(): <37> Bud
			                          state: <38> State
			                          marker: String ""
			                      state: <39> State
			                      marker: String ""
			                  twig: <40> Twig
			                    state: <41> State
			                    marker: String ""
			                  marker: String ""
			              marker: String "parent"
			            instantiate() again: <42> Parent
			              childBuilder: <43> Instantiator<Child>
			                instantiate(): <44> Child
			                  parentBuilder: <45> Instantiator<Parent>
			                    instantiate(): <46> Parent
			                      childBuilder: <47> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String "parent"
			                  leafBuilder: <48> Instantiator<Leaf>
			                    instantiate(): <49> Leaf
			                      budBuilder: <50> Instantiator<Bud>
			                        instantiate(): <51> Bud
			                          state: <52> State
			                          marker: String ""
			                      state: <53> State
			                      marker: String ""
			                  twig: <54> Twig
			                    state: <55> State
			                    marker: String ""
			                  marker: String ""
			              marker: String "parent"
			          leafBuilder: <56> Instantiator<Leaf>
			            instantiate(): <57> Leaf
			              budBuilder: <58> Instantiator<Bud>
			                instantiate(): <59> Bud
			                  state: <60> State
			                  marker: String ""
			                instantiate() again: <61> Bud
			                  state: <62> State
			                  marker: String ""
			              state: <63> State
			              marker: String ""
			            instantiate() again: <64> Leaf
			              budBuilder: <65> Instantiator<Bud>
			                instantiate(): <66> Bud
			                  state: <67> State
			                  marker: String ""
			              state: <68> State
			              marker: String ""
			          twig: <69> Twig
			            state: <70> State
			            marker: String ""
			          marker: String ""
			        instantiate() again: <71> Child
			          parentBuilder: <72> Instantiator<Parent>
			            instantiate(): <73> Parent
			              childBuilder: <74> Instantiator<Child>
			                instantiate(): <75> Child
			                  parentBuilder: <76> Instantiator<Parent>
			                    instantiate(): <77> Parent
			                      childBuilder: <78> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String "parent"
			                  leafBuilder: <79> Instantiator<Leaf>
			                    instantiate(): <80> Leaf
			                      budBuilder: <81> Instantiator<Bud>
			                        instantiate(): <82> Bud
			                          state: <83> State
			                          marker: String ""
			                      state: <84> State
			                      marker: String ""
			                  twig: <85> Twig
			                    state: <86> State
			                    marker: String ""
			                  marker: String ""
			              marker: String "parent"
			          leafBuilder: <87> Instantiator<Leaf>
			            instantiate(): <88> Leaf
			              budBuilder: <89> Instantiator<Bud>
			                instantiate(): <90> Bud
			                  state: <91> State
			                  marker: String ""
			              state: <92> State
			              marker: String ""
			          twig: <93> Twig
			            state: <94> State
			            marker: String ""
			          marker: String ""
			      marker: String "parent"
			    instantiate() again: <95> Parent
			      childBuilder: <96> Instantiator<Child>
			        instantiate(): <97> Child
			          parentBuilder: <98> Instantiator<Parent>
			            instantiate(): <99> Parent
			              childBuilder: <100> Instantiator<Child>
			                instantiate(): <101> Child
			                  parentBuilder: <102> Instantiator<Parent>
			                    instantiate(): <103> Parent
			                      childBuilder: <104> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String "parent"
			                  leafBuilder: <105> Instantiator<Leaf>
			                    instantiate(): <106> Leaf
			                      budBuilder: <107> Instantiator<Bud>
			                        instantiate(): <108> Bud
			                          state: <109> State
			                          marker: String ""
			                      state: <110> State
			                      marker: String ""
			                  twig: <111> Twig
			                    state: <112> State
			                    marker: String ""
			                  marker: String ""
			              marker: String "parent"
			          leafBuilder: <113> Instantiator<Leaf>
			            instantiate(): <114> Leaf
			              budBuilder: <115> Instantiator<Bud>
			                instantiate(): <116> Bud
			                  state: <117> State
			                  marker: String ""
			              state: <118> State
			              marker: String ""
			          twig: <119> Twig
			            state: <120> State
			            marker: String ""
			          marker: String ""
			      marker: String "parent"

			""",
		)
	}

	/// The value cell of approved difference 27: `Child`’s one function serves the root’s call, which hands it a
	/// configuration, and `Parent`’s along an edge the configurations leave out, which the walk hands none and the records
	/// hand an empty one, whose fields hold the initializer’s defaults.
	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenTypeBuiltAlongEdgeConfigurationsLeaveOutAndByRootTakesDefaultValuedParameter() async throws {
		// `Root` and `Parent` build one `childBuilder`. The root’s is built of the root’s configuration, whose one `State` every
		// `Child` a path from it closes on shares; the one `Parent` builds beneath the root’s `parentBuilder` is left out, and
		// takes a `State` of its own.
		try await expectValues(
			fixture: [
				"Root.swift": """
				public final class State {
				    public init() {}
				}

				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(parentBuilder: Instantiator<Parent>, childBuilder: Instantiator<Child>) {
				        self.parentBuilder = parentBuilder
				        self.childBuilder = childBuilder
				    }

				    @Instantiated let parentBuilder: Instantiator<Parent>
				    @Instantiated let childBuilder: Instantiator<Child>
				}
				""",
				"Parent.swift": """
				@Instantiable
				public final class Parent: Instantiable, Marked {
				    public init(childBuilder: Instantiator<Child>) {
				        self.childBuilder = childBuilder
				    }

				    @Instantiated let childBuilder: Instantiator<Child>
				    public var marker = ""
				}
				""",
				"Child.swift": """
				@Instantiable
				public final class Child: Instantiable, Marked {
				    public init(parentBuilder: Instantiator<Parent>, state: State = State()) {
				        self.parentBuilder = parentBuilder
				        self.state = state
				    }

				    @Instantiated let parentBuilder: Instantiator<Parent>
				    let state: State
				    public var marker = ""
				}
				""",
			],
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe(name: "the root’s state", expression: "{ let state = State(); let root = Root.mock(safeDIOverrides: .init(childBuilder: .init(state: state))); return [root.childBuilder.instantiate().state === state, root.childBuilder.instantiate().parentBuilder.instantiate().childBuilder.instantiate().state === state, root.parentBuilder.instantiate().childBuilder.instantiate().state === state] }()"),
				DifferentialValueProbe(name: "overridden", expression: #"Root.mock(safeDIOverrides: .init(parentBuilder: .init({ marked(Parent(childBuilder: $0), "parent") }), childBuilder: .init(parentBuilder: .init({ marked(Parent(childBuilder: $0), "child.parent") }))))"#),
			],
			markers: ["parent", "child.parent"],
			values: """
			probe Root.mock()
			<1> Root
			  parentBuilder: <2> Instantiator<Parent>
			    instantiate(): <3> Parent
			      childBuilder: <4> Instantiator<Child>
			        instantiate(): <5> Child
			          parentBuilder: <6> Instantiator<Parent>
			            instantiate(): <7> Parent
			              childBuilder: <8> Instantiator<Child>
			                instantiate(): <9> Child
			                  parentBuilder: <10> Instantiator<Parent>
			                    instantiate(): <11> Parent
			                      childBuilder: <12> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String ""
			                    instantiate() again: <13> Parent
			                      childBuilder: <14> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String ""
			                  state: <15> State
			                  marker: String ""
			                instantiate() again: <16> Child
			                  parentBuilder: <17> Instantiator<Parent>
			                    instantiate(): <18> Parent
			                      childBuilder: <19> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String ""
			                  state: <20> State
			                  marker: String ""
			              marker: String ""
			            instantiate() again: <21> Parent
			              childBuilder: <22> Instantiator<Child>
			                instantiate(): <23> Child
			                  parentBuilder: <24> Instantiator<Parent>
			                    instantiate(): <25> Parent
			                      childBuilder: <26> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String ""
			                  state: <27> State
			                  marker: String ""
			              marker: String ""
			          state: <28> State
			          marker: String ""
			        instantiate() again: <29> Child
			          parentBuilder: <30> Instantiator<Parent>
			            instantiate(): <31> Parent
			              childBuilder: <32> Instantiator<Child>
			                instantiate(): <33> Child
			                  parentBuilder: <34> Instantiator<Parent>
			                    instantiate(): <35> Parent
			                      childBuilder: <36> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String ""
			                  state: <37> State
			                  marker: String ""
			              marker: String ""
			          state: <38> State
			          marker: String ""
			      marker: String ""
			    instantiate() again: <39> Parent
			      childBuilder: <40> Instantiator<Child>
			        instantiate(): <41> Child
			          parentBuilder: <42> Instantiator<Parent>
			            instantiate(): <43> Parent
			              childBuilder: <44> Instantiator<Child>
			                instantiate(): <45> Child
			                  parentBuilder: <46> Instantiator<Parent>
			                    instantiate(): <47> Parent
			                      childBuilder: <48> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String ""
			                  state: <49> State
			                  marker: String ""
			              marker: String ""
			          state: <50> State
			          marker: String ""
			      marker: String ""
			  childBuilder: <51> Instantiator<Child>
			    instantiate(): <52> Child
			      parentBuilder: <53> Instantiator<Parent>
			        instantiate(): <54> Parent
			          childBuilder: <55> Instantiator<Child>
			            instantiate(): <56> Child
			              parentBuilder: <57> Instantiator<Parent>
			                instantiate(): <58> Parent
			                  childBuilder: <59> Instantiator<Child>
			                    instantiate(): <60> Child
			                      parentBuilder: <61> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                      state: <62> State
			                      marker: String ""
			                    instantiate() again: <63> Child
			                      parentBuilder: <64> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                      state: <62> State (seen)
			                      marker: String ""
			                  marker: String ""
			                instantiate() again: <65> Parent
			                  childBuilder: <66> Instantiator<Child>
			                    instantiate(): <67> Child
			                      parentBuilder: <68> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                      state: <62> State (seen)
			                      marker: String ""
			                  marker: String ""
			              state: <62> State (seen)
			              marker: String ""
			            instantiate() again: <69> Child
			              parentBuilder: <70> Instantiator<Parent>
			                instantiate(): <71> Parent
			                  childBuilder: <72> Instantiator<Child>
			                    instantiate(): <73> Child
			                      parentBuilder: <74> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                      state: <62> State (seen)
			                      marker: String ""
			                  marker: String ""
			              state: <62> State (seen)
			              marker: String ""
			          marker: String ""
			        instantiate() again: <75> Parent
			          childBuilder: <76> Instantiator<Child>
			            instantiate(): <77> Child
			              parentBuilder: <78> Instantiator<Parent>
			                instantiate(): <79> Parent
			                  childBuilder: <80> Instantiator<Child>
			                    instantiate(): <81> Child
			                      parentBuilder: <82> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                      state: <62> State (seen)
			                      marker: String ""
			                  marker: String ""
			              state: <62> State (seen)
			              marker: String ""
			          marker: String ""
			      state: <62> State (seen)
			      marker: String ""
			    instantiate() again: <83> Child
			      parentBuilder: <84> Instantiator<Parent>
			        instantiate(): <85> Parent
			          childBuilder: <86> Instantiator<Child>
			            instantiate(): <87> Child
			              parentBuilder: <88> Instantiator<Parent>
			                instantiate(): <89> Parent
			                  childBuilder: <90> Instantiator<Child>
			                    instantiate(): <91> Child
			                      parentBuilder: <92> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                      state: <62> State (seen)
			                      marker: String ""
			                  marker: String ""
			              state: <62> State (seen)
			              marker: String ""
			          marker: String ""
			      state: <62> State (seen)
			      marker: String ""
			probe the root’s state
			Array<Bool>
			  0: Bool true
			  1: Bool true
			  2: Bool false
			probe overridden
			<1> Root
			  parentBuilder: <2> Instantiator<Parent>
			    instantiate(): <3> Parent
			      childBuilder: <4> Instantiator<Child>
			        instantiate(): <5> Child
			          parentBuilder: <6> Instantiator<Parent>
			            instantiate(): <7> Parent
			              childBuilder: <8> Instantiator<Child>
			                instantiate(): <9> Child
			                  parentBuilder: <10> Instantiator<Parent>
			                    instantiate(): <11> Parent
			                      childBuilder: <12> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String "parent"
			                    instantiate() again: <13> Parent
			                      childBuilder: <14> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String "parent"
			                  state: <15> State
			                  marker: String ""
			                instantiate() again: <16> Child
			                  parentBuilder: <17> Instantiator<Parent>
			                    instantiate(): <18> Parent
			                      childBuilder: <19> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String "parent"
			                  state: <20> State
			                  marker: String ""
			              marker: String "parent"
			            instantiate() again: <21> Parent
			              childBuilder: <22> Instantiator<Child>
			                instantiate(): <23> Child
			                  parentBuilder: <24> Instantiator<Parent>
			                    instantiate(): <25> Parent
			                      childBuilder: <26> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String "parent"
			                  state: <27> State
			                  marker: String ""
			              marker: String "parent"
			          state: <28> State
			          marker: String ""
			        instantiate() again: <29> Child
			          parentBuilder: <30> Instantiator<Parent>
			            instantiate(): <31> Parent
			              childBuilder: <32> Instantiator<Child>
			                instantiate(): <33> Child
			                  parentBuilder: <34> Instantiator<Parent>
			                    instantiate(): <35> Parent
			                      childBuilder: <36> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String "parent"
			                  state: <37> State
			                  marker: String ""
			              marker: String "parent"
			          state: <38> State
			          marker: String ""
			      marker: String "parent"
			    instantiate() again: <39> Parent
			      childBuilder: <40> Instantiator<Child>
			        instantiate(): <41> Child
			          parentBuilder: <42> Instantiator<Parent>
			            instantiate(): <43> Parent
			              childBuilder: <44> Instantiator<Child>
			                instantiate(): <45> Child
			                  parentBuilder: <46> Instantiator<Parent>
			                    instantiate(): <47> Parent
			                      childBuilder: <48> Instantiator<Child> (not called: Parent.childBuilder is being called twice on this path)
			                      marker: String "parent"
			                  state: <49> State
			                  marker: String ""
			              marker: String "parent"
			          state: <50> State
			          marker: String ""
			      marker: String "parent"
			  childBuilder: <51> Instantiator<Child>
			    instantiate(): <52> Child
			      parentBuilder: <53> Instantiator<Parent>
			        instantiate(): <54> Parent
			          childBuilder: <55> Instantiator<Child>
			            instantiate(): <56> Child
			              parentBuilder: <57> Instantiator<Parent>
			                instantiate(): <58> Parent
			                  childBuilder: <59> Instantiator<Child>
			                    instantiate(): <60> Child
			                      parentBuilder: <61> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                      state: <62> State
			                      marker: String ""
			                    instantiate() again: <63> Child
			                      parentBuilder: <64> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                      state: <62> State (seen)
			                      marker: String ""
			                  marker: String "child.parent"
			                instantiate() again: <65> Parent
			                  childBuilder: <66> Instantiator<Child>
			                    instantiate(): <67> Child
			                      parentBuilder: <68> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                      state: <62> State (seen)
			                      marker: String ""
			                  marker: String "child.parent"
			              state: <62> State (seen)
			              marker: String ""
			            instantiate() again: <69> Child
			              parentBuilder: <70> Instantiator<Parent>
			                instantiate(): <71> Parent
			                  childBuilder: <72> Instantiator<Child>
			                    instantiate(): <73> Child
			                      parentBuilder: <74> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                      state: <62> State (seen)
			                      marker: String ""
			                  marker: String "child.parent"
			              state: <62> State (seen)
			              marker: String ""
			          marker: String "child.parent"
			        instantiate() again: <75> Parent
			          childBuilder: <76> Instantiator<Child>
			            instantiate(): <77> Child
			              parentBuilder: <78> Instantiator<Parent>
			                instantiate(): <79> Parent
			                  childBuilder: <80> Instantiator<Child>
			                    instantiate(): <81> Child
			                      parentBuilder: <82> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                      state: <62> State (seen)
			                      marker: String ""
			                  marker: String "child.parent"
			              state: <62> State (seen)
			              marker: String ""
			          marker: String "child.parent"
			      state: <62> State (seen)
			      marker: String ""
			    instantiate() again: <83> Child
			      parentBuilder: <84> Instantiator<Parent>
			        instantiate(): <85> Parent
			          childBuilder: <86> Instantiator<Child>
			            instantiate(): <87> Child
			              parentBuilder: <88> Instantiator<Parent>
			                instantiate(): <89> Parent
			                  childBuilder: <90> Instantiator<Child>
			                    instantiate(): <91> Child
			                      parentBuilder: <92> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                      state: <62> State (seen)
			                      marker: String ""
			                  marker: String "child.parent"
			              state: <62> State (seen)
			              marker: String ""
			          marker: String "child.parent"
			      state: <62> State (seen)
			      marker: String ""

			""",
		)
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenCycleClosesOnTypeBuiltAlongEdgeConfigurationsLeaveOut() async throws {
		// `Child` and `Bridge` build each other beneath `Parent`, whose configuration has no field for its child, and
		// `Child`’s has none for its bridge. The `Child` a `Bridge` builds closes the cycle on the place of the `Child` above
		// it, which was entered with no configuration: the walk builds it with a new `State` too.
		try await expectValues(
			fixture: [
				"Root.swift": """
				public final class State {
				    public init() {}
				}

				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(parentBuilder: Instantiator<Parent>) {
				        self.parentBuilder = parentBuilder
				    }

				    @Instantiated let parentBuilder: Instantiator<Parent>
				}
				""",
				"Parent.swift": """
				@Instantiable
				public final class Parent: Instantiable, Marked {
				    public init(childBuilder: Instantiator<Child>) {
				        self.childBuilder = childBuilder
				    }

				    @Instantiated let childBuilder: Instantiator<Child>
				    public var marker = ""
				}
				""",
				"Child.swift": """
				@Instantiable
				public final class Child: Instantiable, Marked {
				    public init(parentBuilder: Instantiator<Parent>, bridgeBuilder: Instantiator<Bridge>, state: State = State()) {
				        self.parentBuilder = parentBuilder
				        self.bridgeBuilder = bridgeBuilder
				        self.state = state
				    }

				    @Instantiated let parentBuilder: Instantiator<Parent>
				    @Instantiated let bridgeBuilder: Instantiator<Bridge>
				    let state: State
				    public var marker = ""
				}
				""",
				"Bridge.swift": """
				@Instantiable
				public final class Bridge: Instantiable, Marked {
				    public init(childBuilder: Instantiator<Child>) {
				        self.childBuilder = childBuilder
				    }

				    @Instantiated let childBuilder: Instantiator<Child>
				    public var marker = ""
				}
				""",
			],
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe(name: "the child a bridge builds takes a state of its own", expression: "[Root.mock().parentBuilder.instantiate().childBuilder.instantiate()].map { $0.state === $0.bridgeBuilder.instantiate().childBuilder.instantiate().state }"),
				DifferentialValueProbe(name: "overridden", expression: #"Root.mock(safeDIOverrides: .init(parentBuilder: .init({ marked(Parent(childBuilder: $0), "parent") })))"#),
			],
			markers: ["parent"],
			// The values run to 1244 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
			values: "sha256 a065aeead55fa3188f92bfb9491d8a03313ea665536e4e2c9804387d34c2d60b, 1244 lines",
		)
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenRootBuildsTypeEdgeConfigurationsLeaveOutClosesOn() async throws {
		// `Root` builds the `Child` that `Parent`’s configuration has no field for, so the edge the configurations leave out
		// only ever closes the cycle on the root’s place: every `Child` reads the root’s configuration, and its one `State`.
		try await expectValues(
			fixture: [
				"Root.swift": """
				public final class State {
				    public init() {}
				}

				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(childBuilder: Instantiator<Child>) {
				        self.childBuilder = childBuilder
				    }

				    @Instantiated let childBuilder: Instantiator<Child>
				}
				""",
				"Parent.swift": """
				@Instantiable
				public final class Parent: Instantiable, Marked {
				    public init(childBuilder: Instantiator<Child>) {
				        self.childBuilder = childBuilder
				    }

				    @Instantiated let childBuilder: Instantiator<Child>
				    public var marker = ""
				}
				""",
				"Child.swift": """
				@Instantiable
				public final class Child: Instantiable, Marked {
				    public init(parentBuilder: Instantiator<Parent>, state: State = State()) {
				        self.parentBuilder = parentBuilder
				        self.state = state
				    }

				    @Instantiated let parentBuilder: Instantiator<Parent>
				    let state: State
				    public var marker = ""
				}
				""",
			],
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe(name: "the root’s state", expression: "{ let state = State(); let child = Root.mock(safeDIOverrides: .init(childBuilder: .init(state: state))).childBuilder.instantiate(); return [child.state === state, child.parentBuilder.instantiate().childBuilder.instantiate().state === state] }()"),
				DifferentialValueProbe(name: "overridden", expression: #"Root.mock(safeDIOverrides: .init(childBuilder: .init(parentBuilder: .init({ marked(Parent(childBuilder: $0), "child.parent") }))))"#),
			],
			markers: ["child.parent"],
			values: """
			probe Root.mock()
			<1> Root
			  childBuilder: <2> Instantiator<Child>
			    instantiate(): <3> Child
			      parentBuilder: <4> Instantiator<Parent>
			        instantiate(): <5> Parent
			          childBuilder: <6> Instantiator<Child>
			            instantiate(): <7> Child
			              parentBuilder: <8> Instantiator<Parent>
			                instantiate(): <9> Parent
			                  childBuilder: <10> Instantiator<Child>
			                    instantiate(): <11> Child
			                      parentBuilder: <12> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                      state: <13> State
			                      marker: String ""
			                    instantiate() again: <14> Child
			                      parentBuilder: <15> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                      state: <13> State (seen)
			                      marker: String ""
			                  marker: String ""
			                instantiate() again: <16> Parent
			                  childBuilder: <17> Instantiator<Child>
			                    instantiate(): <18> Child
			                      parentBuilder: <19> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                      state: <13> State (seen)
			                      marker: String ""
			                  marker: String ""
			              state: <13> State (seen)
			              marker: String ""
			            instantiate() again: <20> Child
			              parentBuilder: <21> Instantiator<Parent>
			                instantiate(): <22> Parent
			                  childBuilder: <23> Instantiator<Child>
			                    instantiate(): <24> Child
			                      parentBuilder: <25> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                      state: <13> State (seen)
			                      marker: String ""
			                  marker: String ""
			              state: <13> State (seen)
			              marker: String ""
			          marker: String ""
			        instantiate() again: <26> Parent
			          childBuilder: <27> Instantiator<Child>
			            instantiate(): <28> Child
			              parentBuilder: <29> Instantiator<Parent>
			                instantiate(): <30> Parent
			                  childBuilder: <31> Instantiator<Child>
			                    instantiate(): <32> Child
			                      parentBuilder: <33> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                      state: <13> State (seen)
			                      marker: String ""
			                  marker: String ""
			              state: <13> State (seen)
			              marker: String ""
			          marker: String ""
			      state: <13> State (seen)
			      marker: String ""
			    instantiate() again: <34> Child
			      parentBuilder: <35> Instantiator<Parent>
			        instantiate(): <36> Parent
			          childBuilder: <37> Instantiator<Child>
			            instantiate(): <38> Child
			              parentBuilder: <39> Instantiator<Parent>
			                instantiate(): <40> Parent
			                  childBuilder: <41> Instantiator<Child>
			                    instantiate(): <42> Child
			                      parentBuilder: <43> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                      state: <13> State (seen)
			                      marker: String ""
			                  marker: String ""
			              state: <13> State (seen)
			              marker: String ""
			          marker: String ""
			      state: <13> State (seen)
			      marker: String ""
			probe the root’s state
			Array<Bool>
			  0: Bool true
			  1: Bool true
			probe overridden
			<1> Root
			  childBuilder: <2> Instantiator<Child>
			    instantiate(): <3> Child
			      parentBuilder: <4> Instantiator<Parent>
			        instantiate(): <5> Parent
			          childBuilder: <6> Instantiator<Child>
			            instantiate(): <7> Child
			              parentBuilder: <8> Instantiator<Parent>
			                instantiate(): <9> Parent
			                  childBuilder: <10> Instantiator<Child>
			                    instantiate(): <11> Child
			                      parentBuilder: <12> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                      state: <13> State
			                      marker: String ""
			                    instantiate() again: <14> Child
			                      parentBuilder: <15> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                      state: <13> State (seen)
			                      marker: String ""
			                  marker: String "child.parent"
			                instantiate() again: <16> Parent
			                  childBuilder: <17> Instantiator<Child>
			                    instantiate(): <18> Child
			                      parentBuilder: <19> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                      state: <13> State (seen)
			                      marker: String ""
			                  marker: String "child.parent"
			              state: <13> State (seen)
			              marker: String ""
			            instantiate() again: <20> Child
			              parentBuilder: <21> Instantiator<Parent>
			                instantiate(): <22> Parent
			                  childBuilder: <23> Instantiator<Child>
			                    instantiate(): <24> Child
			                      parentBuilder: <25> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                      state: <13> State (seen)
			                      marker: String ""
			                  marker: String "child.parent"
			              state: <13> State (seen)
			              marker: String ""
			          marker: String "child.parent"
			        instantiate() again: <26> Parent
			          childBuilder: <27> Instantiator<Child>
			            instantiate(): <28> Child
			              parentBuilder: <29> Instantiator<Parent>
			                instantiate(): <30> Parent
			                  childBuilder: <31> Instantiator<Child>
			                    instantiate(): <32> Child
			                      parentBuilder: <33> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                      state: <13> State (seen)
			                      marker: String ""
			                  marker: String "child.parent"
			              state: <13> State (seen)
			              marker: String ""
			          marker: String "child.parent"
			      state: <13> State (seen)
			      marker: String ""
			    instantiate() again: <34> Child
			      parentBuilder: <35> Instantiator<Parent>
			        instantiate(): <36> Parent
			          childBuilder: <37> Instantiator<Child>
			            instantiate(): <38> Child
			              parentBuilder: <39> Instantiator<Parent>
			                instantiate(): <40> Parent
			                  childBuilder: <41> Instantiator<Child>
			                    instantiate(): <42> Child
			                      parentBuilder: <43> Instantiator<Parent> (not called: Child.parentBuilder is being called twice on this path)
			                      state: <13> State (seen)
			                      marker: String ""
			                  marker: String "child.parent"
			              state: <13> State (seen)
			              marker: String ""
			          marker: String "child.parent"
			      state: <13> State (seen)
			      marker: String ""

			""",
		)
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenTypeBeneathEdgeConfigurationsLeaveOutBuildsCyclesTypeThroughAnotherProperty() async throws {
		// `Child`, which the configurations leave out, builds `Parent` through `spareBuilder` too, a second property of the
		// type `Root`’s `parentBuilder` builds: the walk’s function for the spare `Parent` reads the overrides of the
		// `Parent` above it, so both hold that configuration’s `state` and its override builds both.
		try await expectValues(
			fixture: [
				"Root.swift": """
				public final class State {
				    public init() {}
				}

				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(parentBuilder: Instantiator<Parent>) {
				        self.parentBuilder = parentBuilder
				    }

				    @Instantiated let parentBuilder: Instantiator<Parent>
				}
				""",
				"Parent.swift": """
				@Instantiable
				public final class Parent: Instantiable, Marked {
				    public init(childBuilder: Instantiator<Child>, state: State = State()) {
				        self.childBuilder = childBuilder
				        self.state = state
				    }

				    @Instantiated let childBuilder: Instantiator<Child>
				    let state: State
				    public var marker = ""
				}
				""",
				"Child.swift": """
				@Instantiable
				public final class Child: Instantiable, Marked {
				    public init(parentBuilder: Instantiator<Parent>, spareBuilder: Instantiator<Parent>) {
				        self.parentBuilder = parentBuilder
				        self.spareBuilder = spareBuilder
				    }

				    @Instantiated let parentBuilder: Instantiator<Parent>
				    @Instantiated let spareBuilder: Instantiator<Parent>
				    public var marker = ""
				}
				""",
			],
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe(name: "the spare parent holds the state of the parent above it", expression: "[Root.mock().parentBuilder.instantiate()].map { parent in parent.childBuilder.instantiate().spareBuilder.instantiate().state === parent.state }"),
				DifferentialValueProbe(name: "overridden", expression: #"Root.mock(safeDIOverrides: .init(parentBuilder: .init({ marked(Parent(childBuilder: $0, state: $1), "parent") })))"#),
				DifferentialValueProbe(name: "the spare parent is the overridden one too", expression: #"Root.mock(safeDIOverrides: .init(parentBuilder: .init({ marked(Parent(childBuilder: $0, state: $1), "parent") }))).parentBuilder.instantiate().childBuilder.instantiate().spareBuilder.instantiate()"#),
			],
			markers: ["parent"],
			// The values run to 535 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
			values: "sha256 c33b629988133de0e74b4f83748646764b999d615403c09d67c174f31f3fac9e, 535 lines",
		)
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenTypeBeneathEdgeConfigurationsLeaveOutHoldsCyclesTypeByValue() async throws {
		// `Holder`, beneath the `Child` the configurations leave out, holds a `Parent` by value, of the type `Root`’s
		// `parentBuilder` builds: the walk builds `Holder` with no override, and its `Parent` and that `Parent`’s `Twig`s
		// with the overrides of the `Parent` above, so every `Twig` holds that configuration’s one `State`.
		try await expectValues(
			fixture: [
				"Root.swift": """
				public final class State {
				    public init() {}
				}

				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(parentBuilder: Instantiator<Parent>) {
				        self.parentBuilder = parentBuilder
				    }

				    @Instantiated let parentBuilder: Instantiator<Parent>
				}
				""",
				"Parent.swift": """
				@Instantiable
				public final class Parent: Instantiable, Marked {
				    public init(childBuilder: Instantiator<Child>, twigBuilder: Instantiator<Twig>) {
				        self.childBuilder = childBuilder
				        self.twigBuilder = twigBuilder
				    }

				    @Instantiated let childBuilder: Instantiator<Child>
				    @Instantiated let twigBuilder: Instantiator<Twig>
				    public var marker = ""
				}
				""",
				"Child.swift": """
				@Instantiable
				public final class Child: Instantiable, Marked {
				    public init(parentBuilder: Instantiator<Parent>, holder: Holder) {
				        self.parentBuilder = parentBuilder
				        self.holder = holder
				    }

				    @Instantiated let parentBuilder: Instantiator<Parent>
				    @Instantiated let holder: Holder
				    public var marker = ""
				}

				@Instantiable
				public final class Holder: Instantiable, Marked {
				    public init(parent: Parent) {
				        self.parent = parent
				    }

				    @Instantiated let parent: Parent
				    public var marker = ""
				}

				@Instantiable
				public final class Twig: Instantiable, Marked {
				    public init(state: State = State()) {
				        self.state = state
				    }

				    let state: State
				    public var marker = ""
				}
				""",
			],
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe(name: "the twigs of the held parent hold one state", expression: "[Root.mock().parentBuilder.instantiate().childBuilder.instantiate().holder.parent].map { $0.twigBuilder.instantiate().state === $0.twigBuilder.instantiate().state }"),
				DifferentialValueProbe(name: "overridden", expression: #"Root.mock(safeDIOverrides: .init(parentBuilder: .init(twigBuilder: .init({ marked(Twig(state: $0), "twig") }), { marked(Parent(childBuilder: $0, twigBuilder: $1), "parent") })))"#),
				DifferentialValueProbe(name: "the held parent is the overridden one too", expression: #"Root.mock(safeDIOverrides: .init(parentBuilder: .init(twigBuilder: .init({ marked(Twig(state: $0), "twig") }), { marked(Parent(childBuilder: $0, twigBuilder: $1), "parent") }))).parentBuilder.instantiate().childBuilder.instantiate().holder"#),
			],
			markers: ["parent", "twig"],
			// The values run to 801 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
			values: "sha256 f9dde5f3351aa6fe36e152f22822eb01b1bf281e8f0644760566c0d7ddcb562b, 801 lines",
		)
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenTypeBeneathEdgeConfigurationsLeaveOutEntersAnotherCycle() async throws {
		// `Child`, which the configurations leave out, holds a `Ring` by value, and `Ring` and `Link` are a cycle of their
		// own beneath it: no `Ring` above was entered with a configuration, so the walk builds each `Ring` a `Link`
		// instantiates with its initializer’s own default, a new `State` each time.
		try await expectValues(
			fixture: [
				"Root.swift": """
				public final class State {
				    public init() {}
				}

				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(parentBuilder: Instantiator<Parent>) {
				        self.parentBuilder = parentBuilder
				    }

				    @Instantiated let parentBuilder: Instantiator<Parent>
				}
				""",
				"Parent.swift": """
				@Instantiable
				public final class Parent: Instantiable, Marked {
				    public init(childBuilder: Instantiator<Child>) {
				        self.childBuilder = childBuilder
				    }

				    @Instantiated let childBuilder: Instantiator<Child>
				    public var marker = ""
				}
				""",
				"Child.swift": """
				@Instantiable
				public final class Child: Instantiable, Marked {
				    public init(parentBuilder: Instantiator<Parent>, ring: Ring) {
				        self.parentBuilder = parentBuilder
				        self.ring = ring
				    }

				    @Instantiated let parentBuilder: Instantiator<Parent>
				    @Instantiated let ring: Ring
				    public var marker = ""
				}
				""",
				"Ring.swift": """
				@Instantiable
				public final class Ring: Instantiable, Marked {
				    public init(linkBuilder: Instantiator<Link>, state: State = State()) {
				        self.linkBuilder = linkBuilder
				        self.state = state
				    }

				    @Instantiated let linkBuilder: Instantiator<Link>
				    let state: State
				    public var marker = ""
				}

				@Instantiable
				public final class Link: Instantiable, Marked {
				    public init(ringBuilder: Instantiator<Ring>) {
				        self.ringBuilder = ringBuilder
				    }

				    @Instantiated let ringBuilder: Instantiator<Ring>
				    public var marker = ""
				}
				""",
			],
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe(name: "each ring a link builds takes a state of its own", expression: "[Root.mock().parentBuilder.instantiate().childBuilder.instantiate().ring].map { ring in [ring.linkBuilder.instantiate()].map { [$0.ringBuilder.instantiate().state === ring.state, $0.ringBuilder.instantiate().state === $0.ringBuilder.instantiate().state] } }"),
				DifferentialValueProbe(name: "overridden", expression: #"Root.mock(safeDIOverrides: .init(parentBuilder: .init({ marked(Parent(childBuilder: $0), "parent") })))"#),
			],
			markers: ["parent"],
			// The values run to 565 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
			values: "sha256 cd7023ec8a1c2f07f02f50d318ff84e2c1b49a3774460d30d01ad8f0ddb2f38b, 565 lines",
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Overrides of each of the three places of the ring two entries give `Root`'s mock.
	private static let ringOverrides = ".init(parentBuilder: .init({ marked(Parent(childBuilder: $0), \"parent\") }), childBuilder: .init(parentBuilder: .init({ marked(Parent(childBuilder: $0), \"child.parent\") }), { marked(Child(parentBuilder: $0), \"child\") }))"

	/// Overrides of the `session` `Root`, `Hub` and the first lap's `Step` each declare.
	private static let parameterOverrides = #".init(session: { marked(Session(), "session") }, screenBuilder: .init(midBuilder: .init(stepBuilder: .init(session: { marked(Session(), "step.session") }))), hubBuilder: .init(session: { marked(Session(), "hub.session") }))"#

	/// Overrides of `Host`'s `node`, which every lap's `Node` reads, its `Loop`, the `Other` `Peer` receives, and `token`.
	private static let namedApartOverrides = #".init(node_Node: .init(loopBuilder: .init({ marked(Loop(node: $0), "loop") }), { marked(Node(loopBuilder: $0, token: $1), "node") }), node_Other: { marked(Other(), "other") }, token: marked(Token(), "token"))"#

	private static let markedFile = """
	public protocol Marked: AnyObject {
	    var marker: String { get set }
	}

	public func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
	    value.marker = marker
	    return value
	}
	"""

	/// Generates `fixture` as the end state does (each caller's `.mockEndState` trait) and expects what each probe builds to
	/// be `values`: the walk's values, recorded where the walk and the mock laid out from node records agreed.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectValues(fixture: [String: String], probes: [DifferentialValueProbe], markers: [String], values: String) async throws {
		var fixtureFiles = fixture
		fixtureFiles["Marked.swift"] = Self.markedFile
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			probes: probes,
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		MockEndState.expectValues(description, values)
		// Every override was read: each marks a value its closure built.
		for marker in markers {
			#expect(description.contains("\"\(marker)\""), "No value is marked \(marker):\n\(description)")
		}
	}

	private static func layingOutMockRoots<Output>(
		filesToDelete: inout [URL],
		_ body: (inout [URL]) async throws -> Output,
	) async throws -> (Output, [NodeRecordsReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await body(&filesMade)
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream {
			reports.append(report)
		}
		return (output, reports.sorted { $0.root < $1.root })
	}
}
