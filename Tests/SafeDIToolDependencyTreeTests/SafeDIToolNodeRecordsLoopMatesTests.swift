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

/// A loop of builders whose members a cycle closes on, laid out from node records: one function per member, which makes
/// its mates again where the tree does, so that every way into the loop hands each member the value the tree hands it.
/// Each test expects the root laid out from its node records, and compares the values, identities and creation order the
/// records' code builds with those the tree's code builds.
struct SafeDIToolNodeRecordsLoopMatesTests: ~Copyable {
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
	mutating func generate_laysOutRootFromRecordsBuildingTheTreesValues_whenLoopMemberMakesAgainLabelBuiltAfterIt() async throws {
		// `T2` and `T3` are built two ways, and `Root`'s `t5Builder` and `anyT3Builder` form a loop of builders: `T5`'s
		// function makes `anyT3Builder` again at its top, which `T1` beneath it receives only if available. `Root` builds
		// `anyT3Builder` after `t5Builder`, so a function of `T5` that took `anyT3Builder` from its caller would hand `T1`
		// `nil` where the tree hands it a builder.
		try await expectRecordsBuildTheTreesValues(of: Self.memberMakingAgainLabelBuiltAfterIt, root: "Root", probes: [DifferentialValueProbe("Root()")])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromRecordsBuildingTheTreesValues_whenLoopOfOneBuiltTwoWaysMakesItselfAgain() async throws {
		// `T0` and `T3` are built two ways, and `T0` receives its own builder only if available, so `t0Builder` is a loop of
		// one: `T0`'s function makes `t0Builder` again at its top. A function of `T0` that took `t0Builder` from its caller
		// would hand `T0` `nil` from `Root`'s `t0Builder`, which is built from that function, where the tree hands it a builder.
		try await expectRecordsBuildTheTreesValues(of: Self.loopOfOneBuiltTwoWays, root: "Root", probes: [DifferentialValueProbe("Root()")])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromRecordsBuildingTheTreesValues_whenTwoLoopMembersTakeEachOtherAsCycleParameter() async throws {
		// `R` declares the builders of two members: `A_i`'s `Detail` receives the other's builder, and `Step_i` declares the
		// other's builder and `A_i`'s, which closes a cycle on `A_i`'s function. Each member's function takes its mate, which
		// every call makes again through the mate's `_received` function. The probe's description of the unrolled loop needs
		// more traversals than the default.
		try await expectRecordsBuildTheTreesValues(of: Self.loopOfMembersWithMates(memberCount: 2), root: "R", probes: [DifferentialValueProbe("R()")], limits: .isolatedFuzzerGraph)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromRecordsBuildingTheTreesValues_whenLoopMembersOffTheCycleOfWorldBuiltTwoWaysMakeEachOtherAgain() async throws {
		// Seed 1005's shape: the cycle through `T0`, `T3` and `T5` builds `Root`'s world two ways, and `T9` declares the
		// builders of a loop off that cycle: `T7` receives `t8Builder`, and `T8` receives `t7Builder` only if available, so
		// each member's function makes its mate again at its top. The mate's place in `T9`'s body is no variant of the
		// cycle, so its function makes the mate again itself, as the tree's does, rather than calling a cycle variant's.
		try await expectRecordsBuildTheTreesValues(of: Self.loopOffTheCycleOfWorldBuiltTwoWays, root: "Root", probes: [DifferentialValueProbe("Root()")])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromRecordsBuildingTheTreesValues_whenLoopMemberReceivesRenameOfItsMate() async throws {
		// `A` receives `renamedBBuilder`, the root's rename of `bBuilder`, and `B` receives `aBuilder`: `A`'s function binds
		// the rename, under its own label and type, to a wrapper of `bBuilder`'s function, which the tree's place of the
		// rename closes on.
		try await expectRecordsBuildTheTreesValues(of: Self.loopMemberReceivingRenameOfItsMate, root: "Root", probes: [
			DifferentialValueProbe("Root().aBuilder.instantiate().renamedBBuilder.instantiate()"),
			DifferentialValueProbe("Root().aBuilder.instantiate().renamedBBuilder.instantiate().aBuilder.instantiate().renamedBBuilder.instantiate()"),
			DifferentialValueProbe("Root().renamedBBuilder.instantiate().aBuilder.instantiate()"),
		])
	}

	@Test(arguments: 2...6)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesFiveFunctionsForEachLoopMember_whenLoopMembersTakeTheirMatesAsCycleParameters(memberCount: Int) async throws {
		// Each member's function, its step's, the root's `_received` function of it, and the step's two: linear in the
		// members, where the tree nests the rest of the loop inside each member's function, once for each member.
		let (report, output) = try await NodeRecordsTreeValueChecks.laidOutReportAndOutput(of: ["R.swift": Self.loopOfMembersWithMates(memberCount: memberCount)], root: "R", filesToDelete: &filesToDelete)
		#expect(report.isLaidOutFromNodeRecords, "R is not laid out from its node records")
		let file = try #require(output.generatedFiles?["R+SafeDI.swift"])
		let extensionText = try #require(file.range(of: "extension ").map { String(file[$0.lowerBound...]) })
		#expect(ConstructionText(extensionText.trimmingCharacters(in: .newlines))?.functionCount == 5 * memberCount)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Generates `fixture`, laying out every root node records accept; expects `root` to be laid out from its node records;
	/// and compares what `probes` build from that code with what they build from the code of a run that keeps the root's
	/// tree (`NodeRecordsTreeValueChecks`).
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectRecordsBuildTheTreesValues(
		of fixture: String,
		root: String,
		probes: [DifferentialValueProbe],
		limits: DifferentialValueLimits = DifferentialValueLimits(),
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		try await NodeRecordsTreeValueChecks.expectRecordsBuildTheTreesValues(of: ["\(root).swift": NodeRecordsTreeValueChecks.stamped(fixture)], root: root, probes: probes, limits: limits, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
	}

	/// `Root` builds `aBuilder` and `bBuilder` and renames `bBuilder`; `A` receives the rename, and `B` receives `aBuilder`.
	private static let loopMemberReceivingRenameOfItsMate = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(renamedBBuilder: Instantiator<B>, aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
	        self.renamedBBuilder = renamedBBuilder
	        self.aBuilder = aBuilder
	        self.bBuilder = bBuilder
	    }

	    @Received(fulfilledByDependencyNamed: "bBuilder", ofType: Instantiator<B>.self) public let renamedBBuilder: Instantiator<B>
	    @Instantiated public let aBuilder: Instantiator<A>
	    @Instantiated public let bBuilder: Instantiator<B>
	}

	@Instantiable
	public final class A: Instantiable {
	    public init(renamedBBuilder: Instantiator<B>) {
	        self.renamedBBuilder = renamedBBuilder
	    }

	    @Received public let renamedBBuilder: Instantiator<B>
	}

	@Instantiable
	public final class B: Instantiable {
	    public init(aBuilder: Instantiator<A>) {
	        self.aBuilder = aBuilder
	    }

	    @Received public let aBuilder: Instantiator<A>
	}
	"""

	/// Seed 114's shape: `Root` builds `t5Builder` before `anyT3Builder`, and `T5`'s function makes `anyT3Builder` again.
	private static let memberMakingAgainLabelBuiltAfterIt = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(t5Builder: Instantiator<T5>, t1: T1, t0: T0, anyT3Builder: ErasedInstantiator<(), AnyT3>) {
	        self.t5Builder = t5Builder
	        self.t1 = t1
	        self.t0 = t0
	        self.anyT3Builder = anyT3Builder
	    }

	    @Instantiated let t5Builder: Instantiator<T5>
	    @Instantiated let t1: T1
	    @Instantiated let t0: T0
	    @Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
	}

	@Instantiable
	public final class T1: Instantiable {
	    public init(anyT5Builder: ErasedInstantiator<(), AnyT5>, anyT3Builder: ErasedInstantiator<(), AnyT3>?) {
	        self.anyT5Builder = anyT5Builder
	        self.anyT3Builder = anyT3Builder
	    }

	    @Instantiated(fulfilledByType: "T5", erasedToConcreteExistential: true) let anyT5Builder: ErasedInstantiator<(), AnyT5>
	    @Received(onlyIfAvailable: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>?
	}

	@Instantiable
	public final class T2: Instantiable {
	    public init(t3Builder: Instantiator<T3>, t5Builder: Instantiator<T5>) {
	        self.t3Builder = t3Builder
	        self.t5Builder = t5Builder
	    }

	    @Instantiated let t3Builder: Instantiator<T3>
	    @Received let t5Builder: Instantiator<T5>
	}

	@Instantiable
	public final class T3: Instantiable {
	    public init(t2Builder: Instantiator<T2>, t5Builder: Instantiator<T5>) {
	        self.t2Builder = t2Builder
	        self.t5Builder = t5Builder
	    }

	    @Instantiated let t2Builder: Instantiator<T2>
	    @Received let t5Builder: Instantiator<T5>
	}

	@Instantiable
	public final class T5: Instantiable {
	    public init(t1Builder: Instantiator<T1>) {
	        self.t1Builder = t1Builder
	    }

	    @Instantiated let t1Builder: Instantiator<T1>
	}

	@Instantiable
	public final class T0: Instantiable {
	    public init(t2: T2) {
	        self.t2 = t2
	    }

	    @Instantiated let t2: T2
	}

	public final class AnyT3 {
	    public init(_ value: T3) {
	        self.value = value
	    }

	    public let value: T3
	}

	public final class AnyT5 {
	    public init(_ value: T5) {
	        self.value = value
	    }

	    public let value: T5
	}

	"""

	/// Seed 4179's shape: `Root` builds `t0Builder` and `T3`, whose `anyT0Builder` builds `T0` again, and `T0` receives
	/// `t0Builder` only if available.
	private static let loopOfOneBuiltTwoWays = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(t0Builder: Instantiator<T0>, t2: T2, anyT3: AnyT3, service: Service) {
	        self.t0Builder = t0Builder
	        self.t2 = t2
	        self.anyT3 = anyT3
	        self.service = service
	    }

	    @Instantiated let t0Builder: Instantiator<T0>
	    @Instantiated let t2: T2
	    @Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3: AnyT3
	    @Instantiated let service: Service
	}

	@Instantiable
	public final class T0: Instantiable {
	    public init(anyT1Builder: ErasedInstantiator<(), AnyT1>, t0Builder: Instantiator<T0>?, service: Service) {
	        self.anyT1Builder = anyT1Builder
	        self.t0Builder = t0Builder
	        self.service = service
	    }

	    @Instantiated(fulfilledByType: "T1", erasedToConcreteExistential: true) let anyT1Builder: ErasedInstantiator<(), AnyT1>
	    @Received(onlyIfAvailable: true) let t0Builder: Instantiator<T0>?
	    @Received let service: Service
	}

	@Instantiable
	public final class T1: Instantiable {
	    public init(t3Builder: Instantiator<T3>, t2: T2?) {
	        self.t3Builder = t3Builder
	        self.t2 = t2
	    }

	    @Instantiated let t3Builder: Instantiator<T3>
	    @Received(onlyIfAvailable: true) let t2: T2?
	}

	@Instantiable
	public final class T2: Instantiable {
	    public init(t2Builder: Instantiator<T2>) {
	        self.t2Builder = t2Builder
	    }

	    @Instantiated let t2Builder: Instantiator<T2>
	}

	@Instantiable
	public final class T3: Instantiable {
	    public init(anyT0Builder: ErasedInstantiator<(), AnyT0>, t2: T2) {
	        self.anyT0Builder = anyT0Builder
	        self.t2 = t2
	    }

	    @Instantiated(fulfilledByType: "T0", erasedToConcreteExistential: true) let anyT0Builder: ErasedInstantiator<(), AnyT0>
	    @Received let t2: T2
	}

	@Instantiable
	public final class Service: Instantiable {
	    public init() {}
	}

	public final class AnyT0 {
	    public init(_ value: T0) {
	        self.value = value
	    }

	    public let value: T0
	}

	public final class AnyT1 {
	    public init(_ value: T1) {
	        self.value = value
	    }

	    public let value: T1
	}

	public final class AnyT3 {
	    public init(_ value: T3) {
	        self.value = value
	    }

	    public let value: T3
	}

	"""

	/// Seed 1005's shape: a loop of two builders declared beside each other, off the cycle that builds the world two ways.
	private static let loopOffTheCycleOfWorldBuiltTwoWays = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(t0: T0, t5Builder: Instantiator<T5>, t3Builder: Instantiator<T3>, t9: T9) {
	        self.t0 = t0
	        self.t5Builder = t5Builder
	        self.t3Builder = t3Builder
	        self.t9 = t9
	    }

	    @Instantiated let t0: T0
	    @Instantiated let t5Builder: Instantiator<T5>
	    @Instantiated let t3Builder: Instantiator<T3>
	    @Instantiated let t9: T9
	}

	@Instantiable
	public final class T0: Instantiable {
	    public init(t3Builder: Instantiator<T3>) {
	        self.t3Builder = t3Builder
	    }

	    @Instantiated let t3Builder: Instantiator<T3>
	}

	@Instantiable
	public final class T3: Instantiable {
	    public init(t5Builder: Instantiator<T5>) {
	        self.t5Builder = t5Builder
	    }

	    @Instantiated let t5Builder: Instantiator<T5>
	}

	@Instantiable
	public final class T5: Instantiable {
	    public init(t0Builder: Instantiator<T0>) {
	        self.t0Builder = t0Builder
	    }

	    @Instantiated let t0Builder: Instantiator<T0>
	}

	@Instantiable
	public final class T9: Instantiable {
	    public init(t7Builder: Instantiator<T7>, t8Builder: Instantiator<T8>) {
	        self.t7Builder = t7Builder
	        self.t8Builder = t8Builder
	    }

	    @Instantiated let t7Builder: Instantiator<T7>
	    @Instantiated let t8Builder: Instantiator<T8>
	}

	@Instantiable
	public final class T7: Instantiable {
	    public init(t8Builder: Instantiator<T8>) {
	        self.t8Builder = t8Builder
	    }

	    @Received let t8Builder: Instantiator<T8>
	}

	@Instantiable
	public final class T8: Instantiable {
	    public init(t7Builder: Instantiator<T7>?) {
	        self.t7Builder = t7Builder
	    }

	    @Received(onlyIfAvailable: true) let t7Builder: Instantiator<T7>?
	}

	"""

	/// Growth shape a7f: `R` declares the builders of `memberCount` members, each with a `Detail` that receives the next
	/// member's builder and a `Step` that declares the next member's builder and its own.
	private static func loopOfMembersWithMates(memberCount: Int) -> String {
		var fixture = ""
		for index in 0..<memberCount {
			let next = (index + 1) % memberCount
			fixture += """
			@Instantiable
			public final class A\(index): Instantiable {
			    public init(detail: Detail\(index), stepBuilder: Instantiator<Step\(index)>) {
			        self.detail = detail
			        self.stepBuilder = stepBuilder
			    }

			    @Instantiated let detail: Detail\(index)
			    @Instantiated let stepBuilder: Instantiator<Step\(index)>
			}

			@Instantiable
			public final class Step\(index): Instantiable {
			    public init(a\(next)Builder: Instantiator<A\(next)>, a\(index)Builder: Instantiator<A\(index)>) {
			        self.a\(next)Builder = a\(next)Builder
			        self.a\(index)Builder = a\(index)Builder
			    }

			    @Instantiated let a\(next)Builder: Instantiator<A\(next)>
			    @Instantiated let a\(index)Builder: Instantiator<A\(index)>
			}

			@Instantiable
			public final class Detail\(index): Instantiable {
			    public init(a\(next)Builder: Instantiator<A\(next)>) {
			        self.a\(next)Builder = a\(next)Builder
			    }

			    @Received let a\(next)Builder: Instantiator<A\(next)>
			}


			"""
		}
		let members = (0..<memberCount).map { "a\($0)Builder" }
		fixture += """
		@Instantiable(isRoot: true)
		public final class R: Instantiable {
		    public init(\(members.enumerated().map { "\($1): Instantiator<A\($0)>" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0) = \($0)" }.joined(separator: "\n"))
		    }

		\(members.enumerated().map { "    @Instantiated let \($1): Instantiator<A\($0)>" }.joined(separator: "\n"))
		}

		"""
		return fixture
	}
}
