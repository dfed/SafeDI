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
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenCycleMemberIsBuiltWhereItClosesOnAnotherPlace() async throws {
		try await expectWalksValues(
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
		)
	}

	/// `Root` enters the ring of `Parent` and `Child` at each of them: each entry's places read the overrides they were
	/// entered with, around every lap.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenRootEntersCycleAtTwoPlaces() async throws {
		try await expectWalksValues(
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
		)
	}

	/// `Root` enters the dense cycle of `T0`, `T1` and `T2` at `T0`, and the `Entry` it builds enters it at `T2`, so a
	/// member met again off the path is built two ways in the mock's world, as in production's: each is laid out from
	/// the per-type plan, its function handed the places entered above it, and each lap reads the override of the
	/// place it entered by.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenRootEntersDenseCycleAtItsRootAndBeneathIt() async throws {
		try await expectWalksValues(
			fixture: [
				"Root.swift": """
				@Instantiable(generateMock: true)
				public final class Root: Instantiable, Marked {
				    public init(t0Builder: Instantiator<T0>, entry: Entry) {
				        self.t0Builder = t0Builder
				        self.entry = entry
				    }
				    @Instantiated let t0Builder: Instantiator<T0>
				    @Instantiated let entry: Entry
				    public var marker = ""
				}
				""",
				"Entry.swift": """
				@Instantiable
				public final class Entry: Instantiable, Marked {
				    public init(t2Builder: Instantiator<T2>) { self.t2Builder = t2Builder }
				    @Instantiated let t2Builder: Instantiator<T2>
				    public var marker = ""
				}
				""",
				"T0.swift": """
				@Instantiable
				public final class T0: Instantiable, Marked {
				    public init(t1Builder: Instantiator<T1>, t2Builder: Instantiator<T2>) {
				        self.t1Builder = t1Builder
				        self.t2Builder = t2Builder
				    }
				    @Instantiated let t1Builder: Instantiator<T1>
				    @Instantiated let t2Builder: Instantiator<T2>
				    public var marker = ""
				}
				""",
				"T1.swift": """
				@Instantiable
				public final class T1: Instantiable, Marked {
				    public init(t2Builder: Instantiator<T2>, t0Builder: Instantiator<T0>) {
				        self.t2Builder = t2Builder
				        self.t0Builder = t0Builder
				    }
				    @Instantiated let t2Builder: Instantiator<T2>
				    @Instantiated let t0Builder: Instantiator<T0>
				    public var marker = ""
				}
				""",
				"T2.swift": """
				@Instantiable
				public final class T2: Instantiable, Marked {
				    public init(t0Builder: Instantiator<T0>, t1Builder: Instantiator<T1>) {
				        self.t0Builder = t0Builder
				        self.t1Builder = t1Builder
				    }
				    @Instantiated let t0Builder: Instantiator<T0>
				    @Instantiated let t1Builder: Instantiator<T1>
				    public var marker = ""
				}
				""",
			],
			probes: [
				DifferentialValueProbe("Root.mock().t0Builder.instantiate().t1Builder.instantiate().t2Builder.instantiate().t0Builder.instantiate()"),
				DifferentialValueProbe(name: "overridden.t0Builder.instantiate().t1Builder.instantiate().t2Builder.instantiate().t0Builder.instantiate()", expression: "Root.mock(safeDIOverrides: \(Self.denseCycleOverrides)).t0Builder.instantiate().t1Builder.instantiate().t2Builder.instantiate().t0Builder.instantiate()"),
				DifferentialValueProbe("Root.mock().t0Builder.instantiate().t2Builder.instantiate().t1Builder.instantiate().t0Builder.instantiate().t2Builder.instantiate()"),
				DifferentialValueProbe(name: "overridden.t0Builder.instantiate().t2Builder.instantiate().t1Builder.instantiate().t0Builder.instantiate().t2Builder.instantiate()", expression: "Root.mock(safeDIOverrides: \(Self.denseCycleOverrides)).t0Builder.instantiate().t2Builder.instantiate().t1Builder.instantiate().t0Builder.instantiate().t2Builder.instantiate()"),
				DifferentialValueProbe("Root.mock().entry.t2Builder.instantiate().t0Builder.instantiate().t1Builder.instantiate().t2Builder.instantiate()"),
				DifferentialValueProbe(name: "overridden.entry.t2Builder.instantiate().t0Builder.instantiate().t1Builder.instantiate().t2Builder.instantiate()", expression: "Root.mock(safeDIOverrides: \(Self.denseCycleOverrides)).entry.t2Builder.instantiate().t0Builder.instantiate().t1Builder.instantiate().t2Builder.instantiate()"),
				DifferentialValueProbe("Root.mock().entry.t2Builder.instantiate().t1Builder.instantiate().t0Builder.instantiate().t2Builder.instantiate().t1Builder.instantiate()"),
				DifferentialValueProbe(name: "overridden.entry.t2Builder.instantiate().t1Builder.instantiate().t0Builder.instantiate().t2Builder.instantiate().t1Builder.instantiate()", expression: "Root.mock(safeDIOverrides: \(Self.denseCycleOverrides)).entry.t2Builder.instantiate().t1Builder.instantiate().t0Builder.instantiate().t2Builder.instantiate().t1Builder.instantiate()"),
			],
			markers: ["t0", "entry.t2"],
		)
	}

	/// `Step`, between `Screen`'s place and the call that closes the cycle on it, declares `session`, which `Screen`
	/// receives (`cycleTakesParameters`): each lap's `Screen` holds the `session` its own `Step` built.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenTypeBetweenCycleMemberAndCloserDeclaresLabelTheCycleReceives() async throws {
		try await expectWalksValues(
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
		)
	}

	/// `A`'s body names `Leaf`'s `aBuilder` apart from the root's, which `bBuilder`'s tree closes on, and `Other`'s body
	/// keeps the name of the same variant's function (`cycleBuilderNameShared`).
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenTwoBodiesNameOneVariantsFunctionApart() async throws {
		try await expectWalksValues(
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
		)
	}

	/// The root builds `Other` before `aBuilder`, so the body that names `Leaf`’s `aBuilder` apart is read before the body
	/// that keeps its name: the function takes the name apart in both, in whichever order the bodies are read.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenTheBodyThatNamesAVariantsFunctionApartIsReadBeforeTheOneThatKeepsItsName() async throws {
		try await expectWalksValues(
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
		)
	}

	/// `A`’s body names `Leaf`’s `aBuilder` apart, `__safeDI_aBuilder_Leaf`, which is the name of the function `Other`’s body,
	/// which keeps `Leaf`’s under its label, declares for its `aBuilder_Leaf`: one place cannot take the name apart in
	/// both, so it takes one no body gives any function (approved mock difference 54), and builds the walk’s values.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValues_whenANameApartMeetsAnotherFunctionOfTheBodyThatKeepsTheVariantsName() async throws {
		try await expectWalksValues(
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
		)
	}

	/// `A`'s body names `Leaf`'s `aBuilder` apart as `__safeDI_aBuilder_Leaf`, and `Other`'s body, inside `A`'s function,
	/// names the same variant's function apart again, past its own `aBuilder_Leaf`: no call closes a cycle on that
	/// function, so its one place takes a name apart that meets nothing in either body, and the mock builds the walk's
	/// values.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenTwoBodiesNameOneVariantsFunctionApartDifferently() async throws {
		try await expectWalksValues(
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
				    public init(bBuilder: Instantiator<B>, other: Other, aBuilder: Instantiator<Leaf>) {
				        self.bBuilder = bBuilder
				        self.other = other
				        self.aBuilder = aBuilder
				    }
				    @Instantiated let bBuilder: Instantiator<B>
				    @Instantiated let other: Other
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
				"C.swift": """
				@Instantiable
				public final class C: Instantiable, Marked {
				    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
				    @Instantiated let aBuilder: Instantiator<A>
				    public var marker = ""
				}
				""",
				"Other.swift": """
				@Instantiable
				public final class Other: Instantiable, Marked {
				    public init(cBuilder: Instantiator<C>, aBuilder: Instantiator<Leaf>, aBuilder_Leaf: Instantiator<Leaf>) {
				        self.cBuilder = cBuilder
				        self.aBuilder = aBuilder
				        self.aBuilder_Leaf = aBuilder_Leaf
				    }
				    @Instantiated let cBuilder: Instantiator<C>
				    @Instantiated let aBuilder: Instantiator<Leaf>
				    @Instantiated let aBuilder_Leaf: Instantiator<Leaf>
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
				DifferentialValueProbe(name: "defaults.aBuilder.instantiate().other.aBuilder.instantiate()", expression: "Root.mock().aBuilder.instantiate().other.aBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.aBuilder.instantiate().aBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(other: .init(aBuilder: { marked(Leaf(), \"other.leaf\") }, aBuilder_Leaf: { marked(Leaf(), \"other.leafAgain\") }), aBuilder: { marked(Leaf(), \"a.leaf\") }))).aBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.aBuilder.instantiate().other.aBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(other: .init(aBuilder: { marked(Leaf(), \"other.leaf\") }, aBuilder_Leaf: { marked(Leaf(), \"other.leafAgain\") }), aBuilder: { marked(Leaf(), \"a.leaf\") }))).aBuilder.instantiate().other.aBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden.aBuilder.instantiate().other.aBuilder_Leaf.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(other: .init(aBuilder: { marked(Leaf(), \"other.leaf\") }, aBuilder_Leaf: { marked(Leaf(), \"other.leafAgain\") }), aBuilder: { marked(Leaf(), \"a.leaf\") }))).aBuilder.instantiate().other.aBuilder_Leaf.instantiate()"),
				DifferentialValueProbe(name: "overridden.aBuilder.instantiate().other.cBuilder.instantiate().aBuilder.instantiate().aBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(other: .init(aBuilder: { marked(Leaf(), \"other.leaf\") }, aBuilder_Leaf: { marked(Leaf(), \"other.leafAgain\") }), aBuilder: { marked(Leaf(), \"a.leaf\") }))).aBuilder.instantiate().other.cBuilder.instantiate().aBuilder.instantiate().aBuilder.instantiate()"),
			],
			markers: ["a.leaf", "other.leaf", "other.leafAgain"],
		)
	}

	/// `A`'s body names `Leaf`'s `aBuilder` apart as `__safeDI_aBuilder_Leaf`, and `Other`'s body names the same variant's
	/// function apart again, as `__safeDI_aBuilder_Leaf_`, while `Leaf`'s own `aBuilder` closes a cycle on that function by
	/// the name its body gives it: the two bodies hand the one place two names for the function a call beneath refers to,
	/// so the records refuse the root (`cycleBuilderNameShared`), and the walk builds it.
	@Test
	mutating func mock_refusesRoot_whenTwoBodiesNameApartDifferentlyAFunctionItsOwnBodyClosesOn() async throws {
		let fixture = [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
			    @Instantiated let aBuilder: Instantiator<A>
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable {
			    public init(bBuilder: Instantiator<B>, other: Other, aBuilder: Instantiator<Leaf>) {
			        self.bBuilder = bBuilder
			        self.other = other
			        self.aBuilder = aBuilder
			    }
			    @Instantiated let bBuilder: Instantiator<B>
			    @Instantiated let other: Other
			    @Instantiated let aBuilder: Instantiator<Leaf>
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
			    @Instantiated let aBuilder: Instantiator<A>
			}
			""",
			"C.swift": """
			@Instantiable
			public final class C: Instantiable {
			    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
			    @Instantiated let aBuilder: Instantiator<A>
			}
			""",
			"Other.swift": """
			@Instantiable
			public final class Other: Instantiable {
			    public init(cBuilder: Instantiator<C>, aBuilder: Instantiator<Leaf>, aBuilder_Leaf: Instantiator<Leaf>) {
			        self.cBuilder = cBuilder
			        self.aBuilder = aBuilder
			        self.aBuilder_Leaf = aBuilder_Leaf
			    }
			    @Instantiated let cBuilder: Instantiator<C>
			    @Instantiated let aBuilder: Instantiator<Leaf>
			    @Instantiated let aBuilder_Leaf: Instantiator<Leaf>
			}
			""",
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(aBuilder: Instantiator<Leaf>) { self.aBuilder = aBuilder }
			    @Instantiated let aBuilder: Instantiator<Leaf>
			}
			""",
		]
		var messages = [String]()
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		do {
			_ = try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
				try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
			}
		} catch {
			messages = "\(error)".split(separator: "\n").map { line in
				line.components(separatedBy: ": error: ").last ?? String(line)
			}
		}
		#expect(messages == ["SafeDI cannot yet generate code for `Root`: mock built after records refused (cycleBuilderNameShared). Please file an issue with this graph."])
	}

	/// `Screen`'s function, a member of the loop of `screenBuilder` and `Detail`'s received `screenBuilder`, takes `session`,
	/// which `Step` declares again before the call that closes the cycle: where the mock enters the cycle's places, `Root`
	/// calls the function in a closure that hands them, where the walk binds a `_received` function, and `Step`'s call hands
	/// its own `session` with the place `Root` entered, whose configuration every lap reads. The initializers run in the
	/// walk's order.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenLoopMemberOnCycleTakesParameterStepDeclaresAgain() async throws {
		try await expectWalksValues(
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
			],
			probes: [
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
			markers: ["session", "screen", "detail", "step", "step.session"],
		)
	}

	/// `Screen`'s function takes `session`, which `Step` declares again before the call that closes the cycle: `Root` and
	/// `Hub`, which takes no places, each enter the cycle handing their own, and `Mid`, between `Screen` and `Step`, reads
	/// the one its `Screen` took, on every lap from either entry.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenCycleTakesParameterFromEachEntryAndTypeBetweenReadsIt() async throws {
		try await expectWalksValues(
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
		)
	}

	/// `B`, on the cycle of `A` and `B`, receives `session` only if available, so its variants key it as an optional
	/// parameter (`cycleVariantsPartitionApart`): every lap's `B` holds the root's `session`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenCycleMemberReceivesValueOnlyIfAvailable() async throws {
		try await expectWalksValues(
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
		)
	}

	/// `B`, on the cycle of `B` and `C`, receives `session` only if available, and is built beneath `Root`, where the mock
	/// binds its override of the receive, an optional, and beneath `A`, which instantiates `session`. An optional or its
	/// value is a difference one optional parameter carries, so `B` has one variant, whose function takes `session` as that
	/// parameter and hands it on around the cycle.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenCycleMemberReceivesValueOnlyIfAvailableWhereOnlySomePathsDeclareIt() async throws {
		try await expectWalksValues(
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
		)
	}

	/// `Root` builds `b` by value, and `A`, on the cycle `b` closes, builds it again as a `LazilyInstantiated`: one cycle
	/// identity built both ways, whose lazy call closes the cycle on the place by value above it, as today’s tree closes it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenCycleIdentityIsBuiltLazilyAndByValue() async throws {
		try await expectWalksValues(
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
		)
	}

	/// `Hub`, `Spoke` and `Rim` are mock roots around a loop of instantiators. `Spoke` receives `mark`, which `Rim` declares,
	/// so in `Hub`'s mock the `Spoke` that the `Hub` built beneath `Rim` builds reads `Rim`'s `mark` and cannot close its
	/// cycle on the mock root's `Spoke`: the walk enters the place of `Hub`'s `spokeBuilder` again beneath its own place,
	/// as today's tree does, and lays it out as a variant of its own (base corpus seeds 2234, 2316, 3439, 4227, 4420, 4447
	/// and 851 kept the walk).
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenLoopMemberReadingLabelAnotherMemberDeclaresIsBuiltAgainBeneathItsOwnPlace() async throws {
		try await expectWalksValues(
			fixture: [
				"Hub.swift": """
				@Instantiable(generateMock: true)
				public final class Hub: Instantiable, Marked {
				    public init(spokeBuilder: Instantiator<Spoke>) { self.spokeBuilder = spokeBuilder }
				    @Instantiated let spokeBuilder: Instantiator<Spoke>
				    public var marker = ""
				}
				public final class Mark {}
				public final class Token {}
				""",
				"Rim.swift": """
				@Instantiable(generateMock: true)
				public final class Rim: Instantiable, Marked {
				    public init(hubBuilder: Instantiator<Hub>, mark: Mark, token: Token) {
				        self.hubBuilder = hubBuilder
				        self.mark = mark
				        self.token = token
				    }
				    @Instantiated let hubBuilder: Instantiator<Hub>
				    @Instantiated let mark: Mark
				    @Received let token: Token
				    public var marker = ""
				}
				""",
				"Spoke.swift": """
				@Instantiable(generateMock: true)
				public final class Spoke: Instantiable, Marked {
				    public init(rimBuilder: Instantiator<Rim>, mark: Mark) {
				        self.rimBuilder = rimBuilder
				        self.mark = mark
				    }
				    @Instantiated let rimBuilder: Instantiator<Rim>
				    @Received let mark: Mark
				    public var marker = ""
				}
				""",
			],
			probes: [
				DifferentialValueProbe("Hub.mock(mark: Mark(), token: Token(), mark_Mark: Mark()).spokeBuilder.instantiate().rimBuilder.instantiate()"),
				DifferentialValueProbe("Hub.mock(mark: Mark(), token: Token(), mark_Mark: Mark()).spokeBuilder.instantiate().rimBuilder.instantiate().hubBuilder.instantiate().spokeBuilder.instantiate()"),
				DifferentialValueProbe("Hub.mock(mark: Mark(), token: Token(), mark_Mark: Mark()).spokeBuilder.instantiate().rimBuilder.instantiate().hubBuilder.instantiate().spokeBuilder.instantiate().rimBuilder.instantiate().hubBuilder.instantiate().spokeBuilder.instantiate()"),
			],
			markers: [],
			mockRootCount: 3,
		)
	}

	/// `B` is built in a `@Sendable` function, from which the call that closes the cycle refers to `A`'s function, so the
	/// places a lap enters are handed through a `@Sendable` function.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenCycleClosesInsideSendableFunction() async throws {
		try await expectWalksValues(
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
		)
	}

	/// The root's own child is built in a `@Sendable` function, which is handed the places `mock()` holds with none entered,
	/// and the call that closes the cycle is made from a function that function calls.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenRootEntersCycleAtSendableFunction() async throws {
		try await expectWalksValues(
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
		)
	}

	/// Every function on the cycle is `@Sendable`, and each hands the places on.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenEveryFunctionOnCycleIsSendable() async throws {
		try await expectWalksValues(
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
		)
	}

	/// `B`, built in a `@Sendable` function on the cycle, builds `Mid` in a function of its own and a `Leaf` in place, and `A`,
	/// whose function that one calls, builds a `Leaf` through a builder and a `Mid` by value: each is handed its override of
	/// the configuration its parent was handed with the places. `Mid` builds a `Leaf` too, so that node has a parent that
	/// takes the places and one that takes none. The places hold `A`'s configuration, which holds `Mid`'s: both are of the
	/// `Sendable` form, since a `@Sendable` function builds `A` where the cycle closes.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenFunctionsOnCycleThatClosesInsideSendableFunctionBuildChildrenOffIt() async throws {
		try await expectWalksValues(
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
		)
	}

	/// `S`, on no cycle, is built in a `@Sendable` function, which reads its override of a local and hands `A`, on the cycle,
	/// the places `mock()` holds with none entered and a field of that local. `A` builds `Mid` off the cycle, in a function
	/// of its own.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenSendableFunctionOnNoCycleBuildsCycle() async throws {
		try await expectWalksValues(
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
		)
	}

	/// `A` is built in a plain function beneath `Root` and again, on its cycle, in a `@Sendable` one, and each `A` builds
	/// `Leaf`, on a cycle of its own: the mock's body holds a function of `Leaf` for the plain `A` and one for the
	/// `@Sendable` `A`, which calls it, so that one is `@Sendable nonisolated` (approved difference 24) and named apart from
	/// the other (approved difference 11), both on one function, as in the graph fuzzer's seed 78 beneath layers.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenTypeOnCycleIsBuiltBeneathPlainFunctionAndBeneathSendableFunction() async throws {
		try await expectWalksValues(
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
		)
	}

	/// `First`'s `A` is on no cycle and is built in a `@Sendable` function, which enters the nearest place of its type for
	/// the `A` the cycle beneath it builds: it takes the places, so it reads its configuration of them and no local.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenSendableFunctionOnNoCycleEntersNearestPlaceOfItsType() async throws {
		try await expectWalksValues(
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
		)
	}

	/// `P` is on no cycle and built in a function that is not `@Sendable`, and it enters the cycle at `A`, which a
	/// `@Sendable` function builds: that function cannot capture `P`'s configuration, which is not of the `Sendable` form,
	/// so `P`'s body binds `A`'s configuration to a local before it and hands the places that local.
	///
	/// It is also the value cell of approved difference 24 in a mock: `B`'s function, which the walk nests in `A`'s
	/// `@Sendable nonisolated` function, is declared once beside it and marked `@Sendable nonisolated`, and `A`'s function
	/// calls it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenFunctionOnNoCycleEntersCycleAtSendableFunction() async throws {
		try await expectWalksValues(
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
		)
	}

	/// The value cell of approved difference 35: `T3` receives by value the `session` that `Root` and `T0` each declare
	/// as a `LazilyInstantiated` wrapper. The walk reads the wrapper's `.instance` where it calls `T3`'s function; the
	/// type-key layout hands that function the wrapper and reads `.instance` in the statements that build `T3`, as
	/// production does. The counting probe shows each wrapper's builder runs exactly as often and as late as the walk's:
	/// not when `T3`'s function is handed the wrapper, only when a `T3` is built, and once per wrapper.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenFunctionReadsInstanceOfNearestLazyWrapperOfLabelItReceivesByValue() async throws {
		try await expectWalksValues(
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
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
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
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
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

	/// `ShareService` builds `ShareTicker`, whose `shareApi` its hand-written mock fulfills: by type a cycle, whose edge
	/// from `ShareTicker` to `ShareService` the module's configurations leave out, so `ShareTicker`'s configuration has no
	/// field for `shareApi`; by declaration none, since the hand-written mock builds nothing. The laid-out mock builds
	/// `shareApi` with no override, as the walk does, and reads no field the configuration lacks.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenHandWrittenMockFulfillsPropertyAlongEdgeConfigurationsLeaveOutInWorldWithNoCycle() async throws {
		try await expectWalksValues(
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
		)
	}

	/// The mock's own overrides are not `Sendable`, since they hold a value it receives only if available, and the root's
	/// body enters the cycle at `A`, which a `@Sendable` function builds: the body binds `A`'s configuration to a local
	/// before that function, which captures the local and not the overrides.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenRootWhoseOverridesAreNotSendableEntersCycleAtSendableFunction() async throws {
		try await expectWalksValues(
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
		)
	}

	/// `X` and `Y` are on a cycle of their own that no `@Sendable` function builds, so their configurations are not of the
	/// `Sendable` form: their functions are handed plain places, declared beside the `Sendable` places `A` and `B`'s cycle
	/// is handed, and each cycle reads its own overrides.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenAnotherCycleOfTheMockIsBuiltOutsideEverySendableFunction() async throws {
		try await expectWalksValues(
			fixture: [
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
			],
			probes: [
				DifferentialValueProbe("Root.mock().xBuilder.instantiate().yBuilder.instantiate().xBuilder.instantiate().yBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden x.y.x", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: .init({ marked(B(aBuilder: $0), \"a.b\") }), { marked(A(bBuilder: $0), \"a\") }), xBuilder: .init(yBuilder: .init({ marked(Y(xBuilder: $0), \"x.y\") }), { marked(X(yBuilder: $0), \"x\") }))).xBuilder.instantiate().yBuilder.instantiate().xBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden a.b.a", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: .init({ marked(B(aBuilder: $0), \"a.b\") }), { marked(A(bBuilder: $0), \"a\") }), xBuilder: .init(yBuilder: .init({ marked(Y(xBuilder: $0), \"x.y\") }), { marked(X(yBuilder: $0), \"x\") }))).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()"),
			],
			markers: ["a", "a.b", "x", "x.y"],
		)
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
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { [fixture] filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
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
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
		                .init(configuration: handed, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(configuration: handed), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        @Sendable nonisolated func __safeDI_bBuilder(__safeDI_entered: __safeDI_Entered<B.SafeDIMockConfiguration>) -> B {
		            let aBuilder = SendableInstantiator<A> { __safeDI_aBuilder_(__safeDI_entered: __safeDI_entered.entering(1, A.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_aBuilder_(__safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
		            let bBuilder = Instantiator<B> {
		                __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.bBuilder))
		            }
		            let token: Token? = nil
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bBuilder, token) } else { A(bBuilder: bBuilder, token: token) }
		        }
		        func __safeDI_aBuilder(__safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
		            let bBuilder = Instantiator<B> {
		                __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.bBuilder))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bBuilder, token) } else { A(bBuilder: bBuilder, token: token) }
		        }
		        let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.aBuilder)) }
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
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { [fixture] filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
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
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { [fixture] filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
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
		        let __safeDI_aBuilder__overrides_ = safeDIOverrides.aBuilder
		        @Sendable nonisolated func __safeDI_aBuilder(__safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
		            let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.bBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bBuilder) } else { A(bBuilder: bBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_bBuilder(__safeDI_entered: __safeDI_Entered<B.SafeDIMockConfiguration>) -> B {
		            let aBuilder = SendableInstantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, A.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
		        }
		        let aBuilder = SendableInstantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_aBuilder__overrides_)) }
		        let aBuilder__overrides = if let safeDIBuilder = safeDIOverrides.aBuilder__overrides { safeDIBuilder() } else { Leaf() }
		        return Root(aBuilder: aBuilder, aBuilder__overrides: aBuilder__overrides)
		    }
		}
		#endif
		""")
	}

	/// `Node`, closed on through its own `Instantiator`, is a child of `Host`'s level named apart from the `node` its
	/// sibling `Peer` receives, so its function is `__safeDI_node_Node`, which the call that closes the cycle names; it
	/// takes no parameter for `node`, its own label. `Node` also declares `token`, which nothing fulfills.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenCycleClosesOnRootChildNamedApart() async throws {
		try await expectWalksValues(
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
		)
	}

	/// `Root` and `Mid` each build `A` through an `ErasedInstantiator`, and `Mid`, between `A` and the call that closes the
	/// cycle on it, declares the `token` `A` receives: `A`’s function takes `token` and returns the erased type, as its
	/// override does, so no call wraps what it returns again.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenErasedInstantiatorClosesCycleOnFunctionThatTakesParameter() async throws {
		try await expectWalksValues(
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
		)
	}

	/// `Root` builds `editor` by value, and `Preview`, which `Editor` builds, builds it again as a `LazilyInstantiated`:
	/// the lazy call closes the cycle on the place by value above it. `Preview` also declares the `theme` the editor’s
	/// `Toolbar` receives, which the walk hands the editor’s function at each call.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenLazyTwinClosesCycleOnPlaceByValueAndTypeBetweenDeclaresLabelTheCycleReceives() async throws {
		try await expectWalksValues(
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
		)
	}

	/// `Preview` builds `Root`’s `editor` again as a `LazilyInstantiated`, closing the cycle on the place by value, and
	/// declares the `theme` the editor’s `Toolbar` receives only if available: nothing above `Root`’s `editor` declares
	/// it but the mock’s own override, so the root’s call hands that optional where the closing call hands the preview’s
	/// `theme`, and the function the two calls share takes `theme` as one optional parameter.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenLazyTwinClosesCycleOnPlaceByValueAndOnlyTheTwinsViewHasLabelTheCycleReceives() async throws {
		try await expectWalksValues(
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
		)
	}

	/// `Logger` receives `t3Builder` only if available, so `Home` and `T0` each build `logger` after `t3Builder`, whose
	/// function today’s mock hands `logger` as a parameter that every call passes `nil`: a function that takes no such
	/// parameter and builds each `T3` with `nil` builds the same values.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenEveryCallPassesNilForLabelBuiltAfterTheCycle() async throws {
		try await expectWalksValues(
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
		)
	}

	/// `First` holds `token` as a `LazilyInstantiated` and `Second` by value, and each builds, through an `Instantiator`,
	/// the `Reader` that receives it: one node of one label and type is built beneath both forms in one `mock()`, by two
	/// functions of one name that the mock names apart, and each `Reader` holds the token of the type that built it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenOneNodeIsBuiltByBuildersBeneathItsLabelHeldLazilyAndByValue() async throws {
		try await expectWalksValues(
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
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenTypeBuiltAlongEdgeConfigurationsLeaveOutTakesDefaultValuedParameter() async throws {
		// `Parent`’s configuration has no field for its child, so the walk builds each `Child` of the ring with its
		// initializer’s own default, a new `State` each time, and no override reaches one.
		try await expectWalksValues(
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
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenTypesBeneathEdgeConfigurationsLeaveOutTakeDefaultValuedParameters() async throws {
		// `Leaf`, `Bud` and `Twig` are off the cycle and built only beneath `Child`, which the configurations leave out: the
		// walk builds each with its initializer’s own default, a new `State` for each one an instantiator builds.
		try await expectWalksValues(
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
		)
	}

	/// The value cell of approved difference 27: `Child`’s one function serves the root’s call, which hands it a
	/// configuration, and `Parent`’s along an edge the configurations leave out, which the walk hands none and the records
	/// hand an empty one, whose fields hold the initializer’s defaults.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenTypeBuiltAlongEdgeConfigurationsLeaveOutAndByRootTakesDefaultValuedParameter() async throws {
		// `Root` and `Parent` build one `childBuilder`. The root’s is built of the root’s configuration, whose one `State` every
		// `Child` a path from it closes on shares; the one `Parent` builds beneath the root’s `parentBuilder` is left out, and
		// takes a `State` of its own.
		try await expectWalksValues(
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
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenCycleClosesOnTypeBuiltAlongEdgeConfigurationsLeaveOut() async throws {
		// `Child` and `Bridge` build each other beneath `Parent`, whose configuration has no field for its child, and
		// `Child`’s has none for its bridge. The `Child` a `Bridge` builds closes the cycle on the place of the `Child` above
		// it, which was entered with no configuration: the walk builds it with a new `State` too.
		try await expectWalksValues(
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
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenRootBuildsTypeEdgeConfigurationsLeaveOutClosesOn() async throws {
		// `Root` builds the `Child` that `Parent`’s configuration has no field for, so the edge the configurations leave out
		// only ever closes the cycle on the root’s place: every `Child` reads the root’s configuration, and its one `State`.
		try await expectWalksValues(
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
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenTypeBeneathEdgeConfigurationsLeaveOutBuildsCyclesTypeThroughAnotherProperty() async throws {
		// `Child`, which the configurations leave out, builds `Parent` through `spareBuilder` too, a second property of the
		// type `Root`’s `parentBuilder` builds: the walk’s function for the spare `Parent` reads the overrides of the
		// `Parent` above it, so both hold that configuration’s `state` and its override builds both.
		try await expectWalksValues(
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
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenTypeBeneathEdgeConfigurationsLeaveOutHoldsCyclesTypeByValue() async throws {
		// `Holder`, beneath the `Child` the configurations leave out, holds a `Parent` by value, of the type `Root`’s
		// `parentBuilder` builds: the walk builds `Holder` with no override, and its `Parent` and that `Parent`’s `Twig`s
		// with the overrides of the `Parent` above, so every `Twig` holds that configuration’s one `State`.
		try await expectWalksValues(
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
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenTypeBeneathEdgeConfigurationsLeaveOutEntersAnotherCycle() async throws {
		// `Child`, which the configurations leave out, holds a `Ring` by value, and `Ring` and `Link` are a cycle of their
		// own beneath it: no `Ring` above was entered with a configuration, so the walk builds each `Ring` a `Link`
		// instantiates with its initializer’s own default, a new `State` each time.
		try await expectWalksValues(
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
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Overrides of each of the three places of the ring two entries give `Root`'s mock.
	private static let ringOverrides = ".init(parentBuilder: .init({ marked(Parent(childBuilder: $0), \"parent\") }), childBuilder: .init(parentBuilder: .init({ marked(Parent(childBuilder: $0), \"child.parent\") }), { marked(Child(parentBuilder: $0), \"child\") }))"

	/// Overrides of the `session` `Root`, `Hub` and the first lap's `Step` each declare.
	private static let parameterOverrides = #".init(session: { marked(Session(), "session") }, screenBuilder: .init(midBuilder: .init(stepBuilder: .init(session: { marked(Session(), "step.session") }))), hubBuilder: .init(session: { marked(Session(), "hub.session") }))"#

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

	/// Overrides of `Host`'s `node`, which every lap's `Node` reads, its `Loop`, the `Other` `Peer` receives, and `token`.
	private static let namedApartOverrides = #".init(node_Node: .init(loopBuilder: .init({ marked(Loop(node: $0), "loop") }), { marked(Node(loopBuilder: $0, token: $1), "node") }), node_Other: { marked(Other(), "other") }, token: marked(Token(), "token"))"#

	/// The value cell of approved difference 11 nested (corpus seed 3207): `Root` builds `T2` under the label `t0Builder`, and
	/// `T2` builds `T0` under the same label, so the records declare `T2`'s function of `T0` at `mock()`'s level named
	/// apart, `__safeDI_t0Builder_`, where the walk nests it, named `__safeDI_t0Builder`, in the function of `T2` that
	/// calls it. `T1` builds `T2` again beneath its own path. Every class is stamped when it is built, so the probes
	/// compare each value, which values are one instance, and the order they are built in; the override of `T2`'s
	/// `T0` reaches the nested place only, and `T1`'s path reads its own.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenFunctionNamedApartAtRootIsCalledOnlyByFunctionOfItsOwnLabel() async throws {
		let stamp = DifferentialValueCreationStamp.property(counterNamed: "ApartStamp")
		try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
			try await MockBuilderHomesObservation.$writesHomes.withValue(true) {
				try await expectWalksValues(
					fixture: [
						"Stamp.swift": DifferentialValueCreationStamp.counterDeclaration(named: "ApartStamp"),
						"Root.swift": """
						@Instantiable(generateMock: true)
						public final class Root: Instantiable, Marked {
						    public init(t1: LazilyInstantiated<T1>, t0Builder: Instantiator<T2>) { self.t1 = t1; self.t0Builder = t0Builder }
						    @Instantiated let t1: LazilyInstantiated<T1>
						    @Instantiated let t0Builder: Instantiator<T2>
						    public var marker = ""
						    \(stamp)
						}
						""",
						"T1.swift": """
						@Instantiable
						public final class T1: Instantiable, Marked {
						    public init(t2Builder: Instantiator<T2>) { self.t2Builder = t2Builder }
						    @Instantiated let t2Builder: Instantiator<T2>
						    public var marker = ""
						    \(stamp)
						}
						""",
						"T2.swift": """
						@Instantiable(generateMock: true)
						public final class T2: Instantiable, Marked {
						    public init(t0Builder: Instantiator<T0>) { self.t0Builder = t0Builder }
						    @Instantiated let t0Builder: Instantiator<T0>
						    public var marker = ""
						    \(stamp)
						}
						""",
						"T0.swift": """
						@Instantiable
						public final class T0: Instantiable, Marked {
						    public init() {}
						    public var marker = ""
						    \(stamp)
						}
						""",
					],
					probes: [
						DifferentialValueProbe(name: "plain", expression: "{ let root = Root.mock(); let t2 = root.t0Builder.instantiate(); return (root, t2, t2.t0Builder.instantiate(), root.t1.instance.t2Builder.instantiate().t0Builder.instantiate(), root.t0Builder.instantiate()) }()"),
						DifferentialValueProbe(name: "overridden", expression: "{ let root = Root.mock(safeDIOverrides: .init(t0Builder: .init(t0Builder: { marked(T0(), \"t0Builder.t0Builder\") }, { marked(T2(t0Builder: $0), \"t0Builder\") }))); return (root.t0Builder.instantiate(), root.t0Builder.instantiate().t0Builder.instantiate(), root.t1.instance.t2Builder.instantiate(), root.t1.instance.t2Builder.instantiate().t0Builder.instantiate()) }()"),
					],
					markers: ["t0Builder", "t0Builder.t0Builder"],
					mockRootCount: 2,
				)
			}
		}
	}

	private static let denseCycleOverrides = ".init(t0Builder: .init({ marked(T0(t1Builder: $0, t2Builder: $1), \"t0\") }), entry: .init(t2Builder: .init({ marked(T2(t0Builder: $0, t1Builder: $1), \"entry.t2\") })))"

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
	private mutating func expectWalksValues(fixture: [String: String], probes: [DifferentialValueProbe], markers: [String], mockRootCount: Int = 1) async throws {
		var fixtureFiles = fixture
		fixtureFiles["Marked.swift"] = Self.markedFile
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == Array(repeating: [], count: mockRootCount))
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == Array(repeating: true, count: mockRootCount))
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: probes,
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
		// Every override was read: each marks a value its closure built.
		for marker in markers {
			#expect(comparison.featureDescription.contains("\"\(marker)\""), "No value is marked \(marker):\n\(comparison.featureDescription)")
		}
	}

	private static func layingOutMockRoots<Output>(
		filesToDelete: inout [URL],
		_ body: (inout [URL]) async throws -> Output,
	) async throws -> (Output, [NodeRecordsReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await body(&filesMade)
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream {
			reports.append(report)
		}
		return (output, reports.sorted { $0.root < $1.root })
	}
}
