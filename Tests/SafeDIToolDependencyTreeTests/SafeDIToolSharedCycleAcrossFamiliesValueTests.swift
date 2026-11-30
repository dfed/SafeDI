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

/// The roots whose cycle both families reach, laid out from node records as one `@Sendable` set of the cycle's functions
/// (approved difference 24 across families, `SharedCycleFunctionsAcrossFamiliesRewrite`), build the values the tree's
/// per-family functions build, in the order the tree builds them. Each cell compiles the records' code and the tree's
/// beside one fixture, walks both families around the cycle, and compares what they build (`Root()`, every instance by
/// identity and creation stamp) and the order each type's initializer ran in (`Log.creationOrder()`).
struct SafeDIToolSharedCycleAcrossFamiliesValueTests: ~Copyable {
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
	mutating func generate_buildsTreesValuesInTreesOrder_whenTypeBelowTheRootHoldsPlainAndSendableBuildersOfOneTypeOnCycle() async throws {
		try await expectRecordsBuildTreesValues(of: """
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		    @Instantiated let mid: Mid
		    public init(mid: Mid) { self.mid = mid; Log.entries.append("Root") }
		    let differentialValueCreationStamp = Stamp.next()
		}

		@Instantiable public final class Mid: Instantiable {
		    @Instantiated let plainBuilder: Instantiator<T3>
		    @Instantiated let sendableBuilder: SendableInstantiator<T3>
		    public init(plainBuilder: Instantiator<T3>, sendableBuilder: SendableInstantiator<T3>) { self.plainBuilder = plainBuilder; self.sendableBuilder = sendableBuilder; Log.entries.append("Mid") }
		    let differentialValueCreationStamp = Stamp.next()
		}

		@Instantiable public final class T3: Instantiable, @unchecked Sendable {
		    @Instantiated let againBuilder: Instantiator<T3>
		    public init(againBuilder: Instantiator<T3>) { self.againBuilder = againBuilder; Log.entries.append("T3") }
		    let differentialValueCreationStamp = Stamp.next()
		}

		\(Self.log(walking: """
		        let root = Root()
		        let plain = root.mid.plainBuilder.instantiate()
		        entries.append("plain")
		        let plainAgain = plain.againBuilder.instantiate()
		        entries.append("plain again")
		        let sendable = root.mid.sendableBuilder.instantiate()
		        entries.append("sendable")
		        let sendableAgain = sendable.againBuilder.instantiate()
		        entries.append("sendable again")
		        _ = sendableAgain.againBuilder.instantiate()
		        entries.append(plainAgain !== plain && sendableAgain !== sendable ? "each call builds anew" : "a call reused an instance")
		"""))
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsTreesValuesInTreesOrder_whenPlainAndSendableBuildersReachOneCycleThroughOtherTypes() async throws {
		try await expectRecordsBuildTreesValues(of: """
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		    @Instantiated let aBuilder: SendableInstantiator<A>
		    @Instantiated let bBuilder: Instantiator<B>
		    public init(aBuilder: SendableInstantiator<A>, bBuilder: Instantiator<B>) { self.aBuilder = aBuilder; self.bBuilder = bBuilder; Log.entries.append("Root") }
		    let differentialValueCreationStamp = Stamp.next()
		}

		@Instantiable public final class A: Instantiable {
		    @Instantiated let cBuilder: Instantiator<C>
		    public init(cBuilder: Instantiator<C>) { self.cBuilder = cBuilder; Log.entries.append("A") }
		    let differentialValueCreationStamp = Stamp.next()
		}

		@Instantiable public final class B: Instantiable {
		    @Instantiated let cBuilder: Instantiator<C>
		    public init(cBuilder: Instantiator<C>) { self.cBuilder = cBuilder; Log.entries.append("B") }
		    let differentialValueCreationStamp = Stamp.next()
		}

		@Instantiable public final class C: Instantiable {
		    @Instantiated let dBuilder: Instantiator<D>
		    public init(dBuilder: Instantiator<D>) { self.dBuilder = dBuilder; Log.entries.append("C") }
		    let differentialValueCreationStamp = Stamp.next()
		}

		@Instantiable public final class D: Instantiable {
		    @Instantiated let cBuilder: Instantiator<C>
		    public init(cBuilder: Instantiator<C>) { self.cBuilder = cBuilder; Log.entries.append("D") }
		    let differentialValueCreationStamp = Stamp.next()
		}

		\(Self.log(walking: """
		        let root = Root()
		        let b = root.bBuilder.instantiate()
		        entries.append("b")
		        let c = b.cBuilder.instantiate()
		        entries.append("c through b")
		        _ = c.dBuilder.instantiate().cBuilder.instantiate()
		        entries.append("c again through b")
		        let a = root.aBuilder.instantiate()
		        entries.append("a")
		        _ = a.cBuilder.instantiate().dBuilder.instantiate()
		        entries.append("d through a")
		"""))
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsTreesValuesInTreesOrder_whenRootHoldsPlainAndSendableBuildersOfTwoTypeCycle() async throws {
		try await expectRecordsBuildTreesValues(of: """
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		    @Instantiated let plainBuilder: Instantiator<A>
		    @Instantiated let sendableBuilder: SendableInstantiator<A>
		    public init(plainBuilder: Instantiator<A>, sendableBuilder: SendableInstantiator<A>) { self.plainBuilder = plainBuilder; self.sendableBuilder = sendableBuilder; Log.entries.append("Root") }
		    let differentialValueCreationStamp = Stamp.next()
		}

		\(Self.twoTypeCycle)

		\(Self.log(walking: Self.twoTypeCycleWalk(holder: "root")))
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsTreesValuesInTreesOrder_whenTypeBelowTheRootHoldsPlainAndSendableBuildersOfTwoTypeCycle() async throws {
		try await expectRecordsBuildTreesValues(of: """
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		    @Instantiated let mid: Mid
		    public init(mid: Mid) { self.mid = mid; Log.entries.append("Root") }
		    let differentialValueCreationStamp = Stamp.next()
		}

		@Instantiable public final class Mid: Instantiable {
		    @Instantiated let plainBuilder: Instantiator<A>
		    @Instantiated let sendableBuilder: SendableInstantiator<A>
		    public init(plainBuilder: Instantiator<A>, sendableBuilder: SendableInstantiator<A>) { self.plainBuilder = plainBuilder; self.sendableBuilder = sendableBuilder; Log.entries.append("Mid") }
		    let differentialValueCreationStamp = Stamp.next()
		}

		\(Self.twoTypeCycle)

		\(Self.log(walking: Self.twoTypeCycleWalk(holder: "root.mid")))
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let twoTypeCycle = """
	@Instantiable public final class A: Instantiable, @unchecked Sendable {
	    @Instantiated let bBuilder: Instantiator<B>
	    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder; Log.entries.append("A") }
	    let differentialValueCreationStamp = Stamp.next()
	}

	@Instantiable public final class B: Instantiable, @unchecked Sendable {
	    @Instantiated let aBuilder: Instantiator<A>
	    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder; Log.entries.append("B") }
	    let differentialValueCreationStamp = Stamp.next()
	}
	"""

	private static func twoTypeCycleWalk(holder: String) -> String {
		"""
		        let root = Root()
		        let plain = \(holder).plainBuilder.instantiate()
		        entries.append("plain")
		        _ = plain.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()
		        entries.append("plain around the cycle")
		        let sendable = \(holder).sendableBuilder.instantiate()
		        entries.append("sendable")
		        _ = sendable.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()
		        entries.append("sendable around the cycle")
		"""
	}

	/// The fixture's stamp counter and log, whose `creationOrder()` runs `walk` and returns each initializer's entry
	/// between the walk's own.
	private static func log(walking walk: String) -> String {
		"""
		public enum Stamp {
		    nonisolated(unsafe) private static var lastStamp = 0

		    public static func next() -> Int {
		        lastStamp += 1
		        return lastStamp
		    }
		}

		public enum Log {
		    nonisolated(unsafe) public static var entries = [String]()

		    public static func creationOrder() -> [String] {
		        entries = []
		\(walk)
		        return entries
		    }
		}
		"""
	}

	/// Generates `source` with node records laying its root out, and expects the root laid out, its text to differ from
	/// the tree's by approved difference 24 alone, and the records' code to build the tree's values in the tree's order.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectRecordsBuildTreesValues(of source: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let (reportStream, reportContinuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		let output = try await RootTreeChoiceObservation.$scopeGeneratorLimitOverride.withValue(0) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { report in
				reportContinuation.yield(report)
			}) {
				try await executeSafeDIToolTest(swiftFileContent: [source], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			}
		}
		reportContinuation.finish()
		var texts = [NodeRecordsComparedTexts]()
		for await report in reportStream where report.isLaidOutFromNodeRecords {
			if let comparedTexts = report.comparedTexts {
				texts.append(comparedTexts)
			}
		}
		let compared = try #require(texts.first, sourceLocation: sourceLocation)
		#expect(texts.count == 1, sourceLocation: sourceLocation)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: compared.nodeRecords, treeText: compared.tree)?.entries == [24], sourceLocation: sourceLocation)
		let recordsFile = try #require(output.dependencyTreeFiles["Root+SafeDI.swift"], sourceLocation: sourceLocation)
		let treeFile = recordsFile.replacingOccurrences(of: compared.nodeRecords, with: compared.tree)
		#expect(treeFile != recordsFile, sourceLocation: sourceLocation)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: ["Fixture.swift": source], generatedFiles: ["Root+SafeDI.swift": recordsFile]),
			knownRight: DifferentialValuePath(fixtureFiles: ["Fixture.swift": source], generatedFiles: ["Root+SafeDI.swift": treeFile]),
			probes: [
				DifferentialValueProbe("Root()"),
				DifferentialValueProbe("Log.creationOrder()"),
			],
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}
}
