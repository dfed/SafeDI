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
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// What a mock builds for thirteen graphs whose mocks SafeDI’s former generator and its present one were once compared on:
/// loops, erased places, lazy wrappers and public mocks, without overrides and with one set where the graph has a place for it.
/// Each test compiles its types with their generated code, walks what the mocks build, and compares the print with the one
/// the code of published SafeDI 2.4.6 gave for the same types (`expectReleasedValues`). Under `SAFEDI_SKIP_COMPILE_CHECK`
/// nothing is compiled and these tests judge nothing.
struct SafeDIToolMockComparedGraphReleasedValueTests: ~Copyable {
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

	/// Each round of the loop builds a new parent, and the override of the root’s builder makes every one of them.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsOverrideInEveryRound_whenTwoTypesBuildEachOther() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "generateMock: true", declarations: ["@Instantiated let parentBuilder: Instantiator<Parent>"]),
				releasedValueType(named: "Parent", declarations: ["@Instantiated let childBuilder: Instantiator<Child>"]),
				releasedValueType(named: "Child", declarations: ["@Instantiated let parentBuilder: Instantiator<Parent>"]),
			],
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			walk.show("the parent overridden", Root.mock(safeDIOverrides: .init(parentBuilder: .init({ walk.passed(Parent(childBuilder: $0)) }))))
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: parentBuilder=builder
			Root#1.parentBuilder() = Parent#1
			Parent#1: childBuilder=builder
			Parent#1.childBuilder() = Child#1
			Child#1: parentBuilder=builder
			Child#1.parentBuilder() = Parent#2
			Parent#2: childBuilder=builder
			Parent#2.childBuilder() = Child#2
			Child#2: parentBuilder=builder
			Child#2.parentBuilder() = Parent#3
			Parent#3: childBuilder=builder
			the parent overridden = Root#2
			Root#2: parentBuilder=builder
			Root#2.parentBuilder() = Parent passed
			Parent passed: childBuilder=builder
			Parent passed.childBuilder() = Child#3
			Child#3: parentBuilder=builder
			Child#3.parentBuilder() = Parent passed
			Parent passed: childBuilder=builder
			Parent passed.childBuilder() = Child#4
			Child#4: parentBuilder=builder
			Child#4.parentBuilder() = Parent passed
			Parent passed: childBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// The mocked type is built again beneath its own child, where the override of that place makes it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsOverridesOfItsChildAndOfItselfBuiltAgain_whenMockedTypeIsInTheLoop() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Parent", attribute: "generateMock: true", declarations: ["@Instantiated let childBuilder: Instantiator<Child>"]),
				releasedValueType(named: "Child", declarations: ["@Instantiated let parentBuilder: Instantiator<Parent>"]),
			],
			showing: #"""
			walk.show("Parent.mock()", Parent.mock())
			walk.show("both overridden", Parent.mock(safeDIOverrides: .init(childBuilder: .init(parentBuilder: .init({ walk.passed(Parent(childBuilder: $0)) }), { walk.passed(Child(parentBuilder: $0)) }))))
			"""#,
			printed: #"""
			Parent.mock() = Parent#1
			Parent#1: childBuilder=builder
			Parent#1.childBuilder() = Child#1
			Child#1: parentBuilder=builder
			Child#1.parentBuilder() = Parent#2
			Parent#2: childBuilder=builder
			Parent#2.childBuilder() = Child#2
			Child#2: parentBuilder=builder
			Child#2.parentBuilder() = Parent#3
			Parent#3: childBuilder=builder
			both overridden = Parent#4
			Parent#4: childBuilder=builder
			Parent#4.childBuilder() = Child passed
			Child passed: parentBuilder=builder
			Child passed.parentBuilder() = Parent passed
			Parent passed: childBuilder=builder
			Parent passed.childBuilder() = Child passed
			Child passed: parentBuilder=builder
			Child passed.parentBuilder() = Parent passed
			Parent passed: childBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Parent` holds the child of its loop lazily, so the child exists only once it is read.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsOverrideInEveryRound_whenLoopRunsThroughLazyValue() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "generateMock: true", declarations: ["@Instantiated let parentBuilder: Instantiator<Parent>"]),
				releasedValueType(named: "Parent", declarations: ["@Instantiated let child: LazilyInstantiated<Child>"]),
				releasedValueType(named: "Child", declarations: ["@Instantiated let parentBuilder: Instantiator<Parent>"]),
			],
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			walk.show("the parent overridden", Root.mock(safeDIOverrides: .init(parentBuilder: .init({ walk.passed(Parent(child: $0)) }))))
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: parentBuilder=builder
			Root#1.parentBuilder() = Parent#1
			Parent#1: child=lazy#1
			lazy#1.instance = Child#1
			Child#1: parentBuilder=builder
			Child#1.parentBuilder() = Parent#2
			Parent#2: child=lazy#2
			lazy#2.instance = Child#2
			Child#2: parentBuilder=builder
			Child#2.parentBuilder() = Parent#3
			Parent#3: child=lazy#3
			lazy#3.instance = Child#3
			Child#3: parentBuilder=builder
			the parent overridden = Root#2
			Root#2: parentBuilder=builder
			Root#2.parentBuilder() = Parent passed
			Parent passed: child=lazy#4
			lazy#4.instance = Child#4
			Child#4: parentBuilder=builder
			Child#4.parentBuilder() = Parent passed
			Parent passed: child=lazy#5
			lazy#5.instance = Child#5
			Child#5: parentBuilder=builder
			Child#5.parentBuilder() = Parent passed
			Parent passed: child=lazy#6
			lazy#6.instance = Child#6
			Child#6: parentBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Root` enters the loop at its first type, and `Entry` beneath it at its third.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsEveryRound_whenLoopIsEnteredFromRootAndFromBeneathIt() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "generateMock: true", declarations: ["@Instantiated let t0Builder: Instantiator<T0>", "@Instantiated let entry: Entry"]),
				releasedValueType(named: "T0", declarations: ["@Instantiated let t1Builder: Instantiator<T1>"]),
				releasedValueType(named: "T1", declarations: ["@Instantiated let t2Builder: Instantiator<T2>"]),
				releasedValueType(named: "T2", declarations: ["@Instantiated let t0Builder: Instantiator<T0>"]),
				releasedValueType(named: "Entry", declarations: ["@Instantiated let t2Builder: Instantiator<T2>"]),
			],
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: t0Builder=builder entry=Entry#1
			Root#1.t0Builder() = T0#1
			T0#1: t1Builder=builder
			T0#1.t1Builder() = T1#1
			T1#1: t2Builder=builder
			T1#1.t2Builder() = T2#1
			T2#1: t0Builder=builder
			T2#1.t0Builder() = T0#2
			T0#2: t1Builder=builder
			T0#2.t1Builder() = T1#2
			T1#2: t2Builder=builder
			T1#2.t2Builder() = T2#2
			T2#2: t0Builder=builder
			T2#2.t0Builder() = T0#3
			T0#3: t1Builder=builder
			Entry#1: t2Builder=builder
			Entry#1.t2Builder() = T2#3
			T2#3: t0Builder=builder
			T2#3.t0Builder() = T0#4
			T0#4: t1Builder=builder
			T0#4.t1Builder() = T1#3
			T1#3: t2Builder=builder
			T1#3.t2Builder() = T2#4
			T2#4: t0Builder=builder
			T2#4.t0Builder() = T0#5
			T0#5: t1Builder=builder
			T0#5.t1Builder() = T1#4
			T1#4: t2Builder=builder
			T1#4.t2Builder() = T2#5
			T2#5: t0Builder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// Each of the root’s erased places, and each place beneath them, takes its own override; the shared value reaches every reader.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsOverrideOfEachErasedPlace_whenTypesAreErasedAtTwoDepths() async throws {
		try await expectReleasedValues(
			of: [
				"""
				public protocol Service: AnyObject {}

				public final class AnyService {
				    public init(_ base: any Service) {
				        self.base = base
				    }

				    public let base: any Service
				}
				""",
				releasedValueType(named: "Root", attribute: "generateMock: true", declarations: ["@Instantiated let shared: Shared", "@Instantiated(fulfilledByType: \"Concrete\", erasedToConcreteExistential: true) let service: AnyService", "@Instantiated(fulfilledByType: \"Holder\", erasedToConcreteExistential: true) let holder: AnyService", "@Instantiated(fulfilledByType: \"Named\", erasedToConcreteExistential: true) let serviceBuilder: ErasedInstantiator<String, AnyService>", "@Instantiated(fulfilledByType: \"Holder\", erasedToConcreteExistential: true) let holderBuilder: ErasedInstantiator<(), AnyService>", "@Instantiated(fulfilledByType: \"Concrete\") let plainBuilder: ErasedInstantiator<(), any Service>"]),
				releasedValueType(named: "Shared"),
				releasedValueType(named: "Concrete", conformances: ", Service", declarations: ["@Received let shared: Shared"]),
				releasedValueType(named: "Named", conformances: ", Service", declarations: ["@Forwarded let name: String", "@Received let shared: Shared"]),
				releasedValueType(named: "Holder", conformances: ", Service", declarations: ["@Instantiated let leaf: Leaf", "@Instantiated(fulfilledByType: \"Concrete\", erasedToConcreteExistential: true) let innerService: AnyService"]),
				releasedValueType(named: "Leaf", declarations: ["@Received let shared: Shared"]),
			],
			showing: #"""
			@MainActor func show(_ title: String, _ root: Root) {
				walk.show(title, root)
				walk.show("\(title).serviceBuilder", root.serviceBuilder.instantiate("first"))
				walk.show("\(title).holderBuilder", root.holderBuilder.instantiate())
				walk.show("\(title).plainBuilder", root.plainBuilder.instantiate())
			}
			show("Root.mock()", Root.mock())
			let shared = walk.passed(Shared())
			show("shared overridden", Root.mock(safeDIOverrides: .init(shared: { shared })))
			show("service overridden", Root.mock(safeDIOverrides: .init(service: { AnyService(walk.passed(Concrete(shared: $0))) })))
			show("holder overridden", Root.mock(safeDIOverrides: .init(holder: .init(leaf: { walk.passed(Leaf(shared: $0)) }, innerService: { AnyService(walk.passed(Concrete(shared: $0))) }, { walk.passed(Holder(leaf: $0, innerService: $1)) }))))
			show("serviceBuilder overridden", Root.mock(safeDIOverrides: .init(serviceBuilder: { AnyService(walk.passed(Named(name: $0, shared: $1))) })))
			show("holderBuilder overridden", Root.mock(safeDIOverrides: .init(holderBuilder: .init(leaf: { walk.passed(Leaf(shared: $0)) }, innerService: { AnyService(walk.passed(Concrete(shared: $0))) }, { walk.passed(Holder(leaf: $0, innerService: $1)) }))))
			show("plainBuilder overridden", Root.mock(safeDIOverrides: .init(plainBuilder: { walk.passed(Concrete(shared: $0)) })))
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: shared=Shared#1 service=AnyService#1 holder=AnyService#2 serviceBuilder=ErasedInstantiator<String, AnyService>#1 holderBuilder=ErasedInstantiator<(), AnyService>#1 plainBuilder=ErasedInstantiator<(), Service>#1
			AnyService#1: base=Concrete#1
			Concrete#1: shared=Shared#1
			AnyService#2: base=Holder#1
			Holder#1: leaf=Leaf#1 innerService=AnyService#3
			Leaf#1: shared=Shared#1
			AnyService#3: base=Concrete#2
			Concrete#2: shared=Shared#1
			ErasedInstantiator<String, AnyService>#1: instantiator=(Function)
			ErasedInstantiator<(), AnyService>#1: instantiator=(Function)
			ErasedInstantiator<(), Service>#1: instantiator=(Function)
			Root.mock().serviceBuilder = AnyService#4
			AnyService#4: base=Named#1
			Named#1: name=first shared=Shared#1
			Root.mock().holderBuilder = AnyService#5
			AnyService#5: base=Holder#2
			Holder#2: leaf=Leaf#2 innerService=AnyService#6
			Leaf#2: shared=Shared#1
			AnyService#6: base=Concrete#3
			Concrete#3: shared=Shared#1
			Root.mock().plainBuilder = Concrete#4
			Concrete#4: shared=Shared#1
			shared overridden = Root#2
			Root#2: shared=Shared passed service=AnyService#7 holder=AnyService#8 serviceBuilder=ErasedInstantiator<String, AnyService>#2 holderBuilder=ErasedInstantiator<(), AnyService>#2 plainBuilder=ErasedInstantiator<(), Service>#2
			AnyService#7: base=Concrete#5
			Concrete#5: shared=Shared passed
			AnyService#8: base=Holder#3
			Holder#3: leaf=Leaf#3 innerService=AnyService#9
			Leaf#3: shared=Shared passed
			AnyService#9: base=Concrete#6
			Concrete#6: shared=Shared passed
			ErasedInstantiator<String, AnyService>#2: instantiator=(Function)
			ErasedInstantiator<(), AnyService>#2: instantiator=(Function)
			ErasedInstantiator<(), Service>#2: instantiator=(Function)
			shared overridden.serviceBuilder = AnyService#10
			AnyService#10: base=Named#2
			Named#2: name=first shared=Shared passed
			shared overridden.holderBuilder = AnyService#11
			AnyService#11: base=Holder#4
			Holder#4: leaf=Leaf#4 innerService=AnyService#12
			Leaf#4: shared=Shared passed
			AnyService#12: base=Concrete#7
			Concrete#7: shared=Shared passed
			shared overridden.plainBuilder = Concrete#8
			Concrete#8: shared=Shared passed
			service overridden = Root#3
			Root#3: shared=Shared#2 service=AnyService#13 holder=AnyService#14 serviceBuilder=ErasedInstantiator<String, AnyService>#3 holderBuilder=ErasedInstantiator<(), AnyService>#3 plainBuilder=ErasedInstantiator<(), Service>#3
			AnyService#13: base=Concrete passed
			Concrete passed: shared=Shared#2
			AnyService#14: base=Holder#5
			Holder#5: leaf=Leaf#5 innerService=AnyService#15
			Leaf#5: shared=Shared#2
			AnyService#15: base=Concrete#9
			Concrete#9: shared=Shared#2
			ErasedInstantiator<String, AnyService>#3: instantiator=(Function)
			ErasedInstantiator<(), AnyService>#3: instantiator=(Function)
			ErasedInstantiator<(), Service>#3: instantiator=(Function)
			service overridden.serviceBuilder = AnyService#16
			AnyService#16: base=Named#3
			Named#3: name=first shared=Shared#2
			service overridden.holderBuilder = AnyService#17
			AnyService#17: base=Holder#6
			Holder#6: leaf=Leaf#6 innerService=AnyService#18
			Leaf#6: shared=Shared#2
			AnyService#18: base=Concrete#10
			Concrete#10: shared=Shared#2
			service overridden.plainBuilder = Concrete#11
			Concrete#11: shared=Shared#2
			holder overridden = Root#4
			Root#4: shared=Shared#3 service=AnyService#19 holder=AnyService#20 serviceBuilder=ErasedInstantiator<String, AnyService>#4 holderBuilder=ErasedInstantiator<(), AnyService>#4 plainBuilder=ErasedInstantiator<(), Service>#4
			AnyService#19: base=Concrete#12
			Concrete#12: shared=Shared#3
			AnyService#20: base=Holder passed
			Holder passed: leaf=Leaf passed innerService=AnyService#21
			Leaf passed: shared=Shared#3
			AnyService#21: base=Concrete passed
			Concrete passed: shared=Shared#3
			ErasedInstantiator<String, AnyService>#4: instantiator=(Function)
			ErasedInstantiator<(), AnyService>#4: instantiator=(Function)
			ErasedInstantiator<(), Service>#4: instantiator=(Function)
			holder overridden.serviceBuilder = AnyService#22
			AnyService#22: base=Named#4
			Named#4: name=first shared=Shared#3
			holder overridden.holderBuilder = AnyService#23
			AnyService#23: base=Holder#7
			Holder#7: leaf=Leaf#7 innerService=AnyService#24
			Leaf#7: shared=Shared#3
			AnyService#24: base=Concrete#13
			Concrete#13: shared=Shared#3
			holder overridden.plainBuilder = Concrete#14
			Concrete#14: shared=Shared#3
			serviceBuilder overridden = Root#5
			Root#5: shared=Shared#4 service=AnyService#25 holder=AnyService#26 serviceBuilder=ErasedInstantiator<String, AnyService>#5 holderBuilder=ErasedInstantiator<(), AnyService>#5 plainBuilder=ErasedInstantiator<(), Service>#5
			AnyService#25: base=Concrete#15
			Concrete#15: shared=Shared#4
			AnyService#26: base=Holder#8
			Holder#8: leaf=Leaf#8 innerService=AnyService#27
			Leaf#8: shared=Shared#4
			AnyService#27: base=Concrete#16
			Concrete#16: shared=Shared#4
			ErasedInstantiator<String, AnyService>#5: instantiator=(Function)
			ErasedInstantiator<(), AnyService>#5: instantiator=(Function)
			ErasedInstantiator<(), Service>#5: instantiator=(Function)
			serviceBuilder overridden.serviceBuilder = AnyService#28
			AnyService#28: base=Named passed
			Named passed: name=first shared=Shared#4
			serviceBuilder overridden.holderBuilder = AnyService#29
			AnyService#29: base=Holder#9
			Holder#9: leaf=Leaf#9 innerService=AnyService#30
			Leaf#9: shared=Shared#4
			AnyService#30: base=Concrete#17
			Concrete#17: shared=Shared#4
			serviceBuilder overridden.plainBuilder = Concrete#18
			Concrete#18: shared=Shared#4
			holderBuilder overridden = Root#6
			Root#6: shared=Shared#5 service=AnyService#31 holder=AnyService#32 serviceBuilder=ErasedInstantiator<String, AnyService>#6 holderBuilder=ErasedInstantiator<(), AnyService>#6 plainBuilder=ErasedInstantiator<(), Service>#6
			AnyService#31: base=Concrete#19
			Concrete#19: shared=Shared#5
			AnyService#32: base=Holder#10
			Holder#10: leaf=Leaf#10 innerService=AnyService#33
			Leaf#10: shared=Shared#5
			AnyService#33: base=Concrete#20
			Concrete#20: shared=Shared#5
			ErasedInstantiator<String, AnyService>#6: instantiator=(Function)
			ErasedInstantiator<(), AnyService>#6: instantiator=(Function)
			ErasedInstantiator<(), Service>#6: instantiator=(Function)
			holderBuilder overridden.serviceBuilder = AnyService#34
			AnyService#34: base=Named#5
			Named#5: name=first shared=Shared#5
			holderBuilder overridden.holderBuilder = AnyService#35
			AnyService#35: base=Holder passed
			Holder passed: leaf=Leaf passed innerService=AnyService#36
			Leaf passed: shared=Shared#5
			AnyService#36: base=Concrete passed
			Concrete passed: shared=Shared#5
			holderBuilder overridden.plainBuilder = Concrete#21
			Concrete#21: shared=Shared#5
			plainBuilder overridden = Root#7
			Root#7: shared=Shared#6 service=AnyService#37 holder=AnyService#38 serviceBuilder=ErasedInstantiator<String, AnyService>#7 holderBuilder=ErasedInstantiator<(), AnyService>#7 plainBuilder=ErasedInstantiator<(), Service>#7
			AnyService#37: base=Concrete#22
			Concrete#22: shared=Shared#6
			AnyService#38: base=Holder#11
			Holder#11: leaf=Leaf#11 innerService=AnyService#39
			Leaf#11: shared=Shared#6
			AnyService#39: base=Concrete#23
			Concrete#23: shared=Shared#6
			ErasedInstantiator<String, AnyService>#7: instantiator=(Function)
			ErasedInstantiator<(), AnyService>#7: instantiator=(Function)
			ErasedInstantiator<(), Service>#7: instantiator=(Function)
			plainBuilder overridden.serviceBuilder = AnyService#40
			AnyService#40: base=Named#6
			Named#6: name=first shared=Shared#6
			plainBuilder overridden.holderBuilder = AnyService#41
			AnyService#41: base=Holder#12
			Holder#12: leaf=Leaf#12 innerService=AnyService#42
			Leaf#12: shared=Shared#6
			AnyService#42: base=Concrete#24
			Concrete#24: shared=Shared#6
			plainBuilder overridden.plainBuilder = Concrete passed
			Concrete passed: shared=Shared#6
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// The root’s own `Sendable` builder and the one of the root it builds again each read the override of their own place.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsOverrideOfEachPlace_whenRootAndRootBuiltAgainHoldSendableBuilder() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "generateMock: true", conformances: ", @unchecked Sendable", declarations: ["@Instantiated let rootBuilder: Instantiator<Root>", "@Instantiated let childBuilder: SendableInstantiator<Child>"]),
				releasedValueType(named: "Child", conformances: ", @unchecked Sendable"),
			],
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			let child = walk.passed(Child())
			walk.show("the root’s child overridden", Root.mock(safeDIOverrides: .init(childBuilder: { child })))
			walk.show("the child of the root built again overridden", Root.mock(safeDIOverrides: .init(rootBuilder: .init(childBuilder: { child }))))
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: rootBuilder=builder childBuilder=builder
			Root#1.rootBuilder() = Root#2
			Root#2: rootBuilder=builder childBuilder=builder
			Root#2.rootBuilder() = Root#3
			Root#3: rootBuilder=builder childBuilder=builder
			Root#3.childBuilder() = Child#1
			Root#2.childBuilder() = Child#2
			Root#1.childBuilder() = Child#3
			the root’s child overridden = Root#4
			Root#4: rootBuilder=builder childBuilder=builder
			Root#4.rootBuilder() = Root#5
			Root#5: rootBuilder=builder childBuilder=builder
			Root#5.rootBuilder() = Root#6
			Root#6: rootBuilder=builder childBuilder=builder
			Root#6.childBuilder() = Child#4
			Root#5.childBuilder() = Child#5
			Root#4.childBuilder() = Child passed
			the child of the root built again overridden = Root#7
			Root#7: rootBuilder=builder childBuilder=builder
			Root#7.rootBuilder() = Root#8
			Root#8: rootBuilder=builder childBuilder=builder
			Root#8.rootBuilder() = Root#9
			Root#9: rootBuilder=builder childBuilder=builder
			Root#9.childBuilder() = Child passed
			Root#8.childBuilder() = Child passed
			Root#7.childBuilder() = Child#6
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// The root holds a builder of each type of a loop, whose types receive one another’s.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsEveryRound_whenRootHoldsBothBuildersOfALoop() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "generateMock: true", declarations: ["@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"]),
				releasedValueType(named: "A", declarations: ["@Received let bBuilder: Instantiator<B>"]),
				releasedValueType(named: "B", declarations: ["@Received let aBuilder: Instantiator<A>"]),
			],
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			walk.show("A overridden", Root.mock(safeDIOverrides: .init(aBuilder: { walk.passed(A(bBuilder: $0)) })))
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: aBuilder=builder bBuilder=builder
			Root#1.aBuilder() = A#1
			A#1: bBuilder=builder
			A#1.bBuilder() = B#1
			B#1: aBuilder=builder
			B#1.aBuilder() = A#2
			A#2: bBuilder=builder
			A#2.bBuilder() = B#2
			B#2: aBuilder=builder
			B#2.aBuilder() = A#3
			A#3: bBuilder=builder
			Root#1.bBuilder() = B#3
			B#3: aBuilder=builder
			B#3.aBuilder() = A#4
			A#4: bBuilder=builder
			A#4.bBuilder() = B#4
			B#4: aBuilder=builder
			B#4.aBuilder() = A#5
			A#5: bBuilder=builder
			A#5.bBuilder() = B#5
			B#5: aBuilder=builder
			A overridden = Root#2
			Root#2: aBuilder=builder bBuilder=builder
			Root#2.aBuilder() = A passed
			A passed: bBuilder=builder
			A passed.bBuilder() = B#6
			B#6: aBuilder=builder
			B#6.aBuilder() = A passed
			A passed: bBuilder=builder
			A passed.bBuilder() = B#7
			B#7: aBuilder=builder
			B#7.aBuilder() = A passed
			A passed: bBuilder=builder
			Root#2.bBuilder() = B#8
			B#8: aBuilder=builder
			B#8.aBuilder() = A passed
			A passed: bBuilder=builder
			A passed.bBuilder() = B#9
			B#9: aBuilder=builder
			B#9.aBuilder() = A passed
			A passed: bBuilder=builder
			A passed.bBuilder() = B#10
			B#10: aBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// The root holds both `Sendable` builders of the loop, and each builds its own rounds.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsEveryRound_whenRootHoldsBothSendableBuildersOfALoop() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "generateMock: true", declarations: ["@Instantiated let aBuilder: SendableInstantiator<A>", "@Instantiated let bBuilder: SendableInstantiator<B>"]),
				releasedValueType(named: "A", declarations: ["@Received let bBuilder: SendableInstantiator<B>"]),
				releasedValueType(named: "B", declarations: ["@Received let aBuilder: SendableInstantiator<A>"]),
			],
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: aBuilder=builder bBuilder=builder
			Root#1.aBuilder() = A#1
			A#1: bBuilder=builder
			A#1.bBuilder() = B#1
			B#1: aBuilder=builder
			B#1.aBuilder() = A#2
			A#2: bBuilder=builder
			A#2.bBuilder() = B#2
			B#2: aBuilder=builder
			B#2.aBuilder() = A#3
			A#3: bBuilder=builder
			Root#1.bBuilder() = B#3
			B#3: aBuilder=builder
			B#3.aBuilder() = A#4
			A#4: bBuilder=builder
			A#4.bBuilder() = B#4
			B#4: aBuilder=builder
			B#4.aBuilder() = A#5
			A#5: bBuilder=builder
			A#5.bBuilder() = B#5
			B#5: aBuilder=builder
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Screen` receives a value that `Home`, which it builds, receives as a lazy wrapper: both hold the one instance.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsOneAnalytics_whenMockedTypeReceivesValueAndItsChildTheLazyWrapper() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Screen", attribute: "generateMock: true", declarations: ["@Received let analytics: Analytics", "@Instantiated let home: Home"]),
				releasedValueType(named: "Home", declarations: ["@Received let analytics: LazilyInstantiated<Analytics>"]),
				releasedValueType(named: "Analytics"),
			],
			showing: #"""
			walk.show("Screen.mock()", Screen.mock())
			let analytics = walk.passed(Analytics())
			walk.show("analytics overridden", Screen.mock(safeDIOverrides: .init(analytics: { analytics })))
			"""#,
			printed: #"""
			Screen.mock() = Screen#1
			Screen#1: analytics=Analytics#1 home=Home#1
			Home#1: analytics=lazy#1
			lazy#1.instance = Analytics#1
			analytics overridden = Screen#2
			Screen#2: analytics=Analytics passed home=Home#2
			Home#2: analytics=lazy#2
			lazy#2.instance = Analytics passed
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// A public mock builds the session its child receives as a lazy wrapper, or takes the wrapper a test passes.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsSessionOrHoldsOverride_whenPublicMocksChildReceivesLazyWrapper() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Screen", attribute: "generateMock: .public", declarations: ["@Instantiated let feed: Feed"]),
				releasedValueType(named: "Feed", declarations: ["@Received let session: LazilyInstantiated<Session>"]),
				releasedValueType(named: "Session"),
			],
			showing: #"""
			walk.show("Screen.mock()", Screen.mock())
			let session = walk.passed(Session())
			walk.show("the session passed", Screen.mock(session: LazilyInstantiated { session }))
			"""#,
			printed: #"""
			Screen.mock() = Screen#1
			Screen#1: feed=Feed#1
			Feed#1: session=lazy#1
			lazy#1.instance = Session#1
			the session passed = Screen#2
			Screen#2: feed=Feed#2
			Feed#2: session=lazy#2
			lazy#2.instance = Session passed
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// The hand-written mock of `ConcreteService` returns the protocol, and makes what the public mock holds by value and by builder.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWhatHandWrittenMockReturns_whenItReturnsTheProtocolPublicMocksPlacesHold() async throws {
		try await expectReleasedValues(
			of: [
				"""
				public protocol ServiceProtocol {}

				@Instantiable(fulfillingAdditionalTypes: [ServiceProtocol.self])
				public final class ConcreteService: ServiceProtocol, Instantiable {
				    public init() {
				        name = "built"
				    }

				    init(name: String) {
				        self.name = name
				    }

				    let name: String
				}

				@Instantiable(fulfillingAdditionalTypes: [ServiceProtocol.self], mockOnly: true)
				extension ConcreteService {
				    public static func mock(name: String = "mock") -> ServiceProtocol {
				        ConcreteService(name: name)
				    }
				}
				""",
				releasedValueType(named: "Screen", attribute: "generateMock: .public", declarations: ["@Instantiated let service: ServiceProtocol", "@Instantiated(fulfilledByType: \"ConcreteService\") let serviceBuilder: ErasedInstantiator<(), ServiceProtocol>"]),
			],
			showing: #"""
			let screen = Screen.mock()
			walk.show("Screen.mock()", screen)
			walk.show("Screen.mock().serviceBuilder", screen.serviceBuilder.instantiate())
			"""#,
			printed: #"""
			Screen.mock() = Screen#1
			Screen#1: service=ConcreteService#1 serviceBuilder=ErasedInstantiator<(), ServiceProtocol>#1
			ConcreteService#1: name=mock
			ErasedInstantiator<(), ServiceProtocol>#1: instantiator=(Function)
			Screen.mock().serviceBuilder = ConcreteService#2
			ConcreteService#2: name=mock
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// Nothing in the module builds `Service`, so the public mock takes a builder of it and holds what that makes.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsWhatPassedBuilderMakes_whenPublicMockHoldsPlaceByValue() async throws {
		try await expectReleasedValues(
			of: [
				"""
				public protocol Service {}

				public final class LiveService: Service {
				    public init() {}
				}
				""",
				releasedValueType(named: "Panel", attribute: "generateMock: .public", declarations: ["@Instantiated let service: any Service"]),
			],
			showing: #"""
			let service = walk.passed(LiveService())
			walk.show("the service passed", Panel.mock(serviceBuilder: { service }))
			"""#,
			printed: #"""
			the service passed = Panel#1
			Panel#1: service=LiveService passed
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// The child of a public mock’s `Sendable` builder builds a value of its own on every call, or holds the override of it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsOverrideBeneathSendableBuilder_whenMockIsPublic() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Holder", attribute: "generateMock: .public", declarations: ["@Instantiated let childBuilder: SendableInstantiator<Child>"]),
				releasedValueType(named: "Child", conformances: ", @unchecked Sendable", declarations: ["@Instantiated let grand: Grand"]),
				releasedValueType(named: "Grand", conformances: ", @unchecked Sendable"),
			],
			showing: #"""
			walk.show("Holder.mock()", Holder.mock())
			let grand = walk.passed(Grand())
			walk.show("grand overridden", Holder.mock(safeDIOverrides: .init(childBuilder: .init(grand: { grand }))))
			"""#,
			printed: #"""
			Holder.mock() = Holder#1
			Holder#1: childBuilder=builder
			Holder#1.childBuilder() = Child#1
			Child#1: grand=Grand#1
			grand overridden = Holder#2
			Holder#2: childBuilder=builder
			Holder#2.childBuilder() = Child#2
			Child#2: grand=Grand passed
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `X` reads `v2` only if available. It is built by `v2`’s own builder, which is made before `v2` is, and beneath `C`, where
	/// no type declares `v2`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNothing_whenTypeReadingAValueOnlyIfAvailableIsBuiltByTheValuesOwnBuilderAndWhereNoTypeDeclaresIt() async throws {
		try await expectReleasedValues(
			of: [
				releasedValueType(named: "Root", attribute: "isRoot: true, generateMock: true", declarations: ["@Instantiated let h: H", "@Instantiated let c: C"]),
				releasedValueType(named: "C", declarations: ["@Instantiated let v1: T1"]),
				releasedValueType(named: "H", declarations: ["@Instantiated let v2: T2"]),
				releasedValueType(named: "T1", declarations: ["@Instantiated let x: X", "@Instantiated let v5Builder: Instantiator<T5>"]),
				releasedValueType(named: "T5", declarations: ["@Instantiated let v1: LazilyInstantiated<T1>"]),
				releasedValueType(named: "T2", declarations: ["@Instantiated let v5Builder: Instantiator<T5>"]),
				releasedValueType(named: "X", declarations: ["@Received(onlyIfAvailable: true) let v2: T2?"]),
			],
			showing: #"""
			walk.show("Root.mock()", Root.mock())
			walk.show("Root()", Root())
			"""#,
			printed: #"""
			Root.mock() = Root#1
			Root#1: h=H#1 c=C#1
			H#1: v2=T2#1
			T2#1: v5Builder=builder
			T2#1.v5Builder() = T5#1
			T5#1: v1=lazy#1
			C#1: v1=T1#1
			T1#1: x=X#1 v5Builder=builder
			X#1: v2=nil
			T1#1.v5Builder() = T5#2
			T5#2: v1=lazy#2
			lazy#1.instance = T1#2
			T1#2: x=X#2 v5Builder=builder
			X#2: v2=nil
			T1#2.v5Builder() = T5#3
			T5#3: v1=lazy#3
			lazy#2.instance = T1#3
			T1#3: x=X#3 v5Builder=builder
			X#3: v2=nil
			T1#3.v5Builder() = T5#4
			T5#4: v1=lazy#4
			lazy#3.instance = T1#4
			T1#4: x=X#4 v5Builder=builder
			X#4: v2=nil
			T1#4.v5Builder() = T5#5
			T5#5: v1=lazy#5
			lazy#4.instance = T1#5
			T1#5: x=X#5 v5Builder=builder
			X#5: v2=nil
			lazy#5.instance = T1#6
			T1#6: x=X#6 v5Builder=builder
			X#6: v2=nil
			Root() = Root#2
			Root#2: h=H#2 c=C#2
			H#2: v2=T2#2
			T2#2: v5Builder=builder
			T2#2.v5Builder() = T5#6
			T5#6: v1=lazy#6
			C#2: v1=T1#7
			T1#7: x=X#7 v5Builder=builder
			X#7: v2=nil
			T1#7.v5Builder() = T5#7
			T5#7: v1=lazy#7
			lazy#6.instance = T1#8
			T1#8: x=X#8 v5Builder=builder
			X#8: v2=nil
			T1#8.v5Builder() = T5#8
			T5#8: v1=lazy#8
			lazy#7.instance = T1#9
			T1#9: x=X#9 v5Builder=builder
			X#9: v2=nil
			T1#9.v5Builder() = T5#9
			T5#9: v1=lazy#9
			lazy#8.instance = T1#10
			T1#10: x=X#10 v5Builder=builder
			X#10: v2=nil
			T1#10.v5Builder() = T5#10
			T5#10: v1=lazy#10
			lazy#9.instance = T1#11
			T1#11: x=X#11 v5Builder=builder
			X#11: v2=nil
			lazy#10.instance = T1#12
			T1#12: x=X#12 v5Builder=builder
			X#12: v2=nil
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
