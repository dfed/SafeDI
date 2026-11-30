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

/// The base corpus's draw of a cycle that a plain builder and a `Sendable` one both reach (`addingCycleBothFamiliesReach`),
/// which node records lay out as one `@Sendable` set of the cycle's functions both families call (approved difference 24).
struct SafeDIToolGraphFuzzerSharedFamiliesTests: ~Copyable {
	var filesToDelete = [URL]()

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	@Test
	func baseCorpus_drawsEachShapeOfCycleBothFamiliesReach_inPinnedNumberOfGraphs() {
		// Each shape lands in exactly the pinned number of the corpus's graphs, read from their source, and in at least ten:
		// the draw is deterministic, so a change in a shape's share is a reviewed diff.
		var counts = [GraphFuzzerSharedFamiliesShape: Int]()
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			if let shape = Self.shape(of: GraphFuzzerGenerator.fixture(forSeed: seed)) {
				counts[shape, default: 0] += 1
			}
		}
		for shape in GraphFuzzerSharedFamiliesShape.allCases {
			#expect(counts[shape, default: 0] == Self.drawnShapeCounts[shape], "\(shape.rawValue) drawn in \(counts[shape, default: 0]) graphs")
			#expect(counts[shape, default: 0] >= SafeDIToolGraphFuzzerTests.gatingDrawJudgedGraphFloor, "\(shape.rawValue) drawn in fewer than ten graphs")
		}
	}

	@Test(arguments: Self.acceptedSeedByShape.sorted { $0.key.rawValue < $1.key.rawValue })
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysFamilyRootOutAsOneSendableSet_whenGraphDrawsShape(shape: GraphFuzzerSharedFamiliesShape, seed: UInt64) async throws {
		// A graph of each shape that the tool accepts lays `FamilyRoot` out from its node records, which differ from the
		// tree by approved difference 24 alone: one `@Sendable` set of the cycle's functions, which both families call.
		// With `NodeRecords.VariantSharedAcrossFamilies` refusing the shape, the root keeps its tree and no report is laid
		// out; with the reader's rewrite of entry 24 left out, the records' text matches no approved entry.
		let fixture = GraphFuzzerGenerator.fixture(forSeed: seed)
		#expect(Self.shape(of: fixture) == shape)
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(swiftFileContent: fixture.swiftFileContent, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		continuation.finish()
		var entries = [[Int]?]()
		for await report in stream where report.root == "\(fixture.typeNamePrefix)FamilyRoot" {
			#expect(report.isLaidOutFromNodeRecords, "\(report.refusal as Any)")
			entries.append(report.comparedTexts.flatMap { ApprovedDifferences.normalized(nodeRecordsText: $0.nodeRecords, treeText: $0.tree)?.entries })
		}
		#expect(entries == [[24]])
	}

	// MARK: Private

	/// The drawn graphs of each shape.
	private static let drawnShapeCounts: [GraphFuzzerSharedFamiliesShape: Int] = [
		.holderOpensSelfCycle: 48,
		.holderOpensTwoTypeCycle: 28,
		.rootOpensSelfCycle: 42,
		.rootOpensTwoTypeCycle: 40,
		.openersOfOtherTypes: 49,
	]

	/// A seed of each shape whose graph the tool accepts.
	private static let acceptedSeedByShape: [GraphFuzzerSharedFamiliesShape: UInt64] = [
		.holderOpensSelfCycle: 133,
		.holderOpensTwoTypeCycle: 16,
		.rootOpensSelfCycle: 276,
		.rootOpensTwoTypeCycle: 169,
		.openersOfOtherTypes: 259,
	]

	/// The shape `fixture` draws, read from the types its source declares, or `nil` where it draws none.
	private static func shape(of fixture: GraphFuzzerFixture) -> GraphFuzzerSharedFamiliesShape? {
		let typeNames = Set(fixture.swiftFileContent.flatMap(GraphFuzzerSourceLine.lines(of:)).compactMap { line -> String? in
			guard case let .typeDeclaration(name) = line else { return nil }
			return name.hasPrefix(fixture.typeNamePrefix) ? String(name.dropFirst(fixture.typeNamePrefix.count)) : name
		})
		guard typeNames.contains("FamilyRoot") else { return nil }
		if typeNames.contains("FamilySendableOpener") {
			return .openersOfOtherTypes
		}
		switch (typeNames.contains("FamilyHolder"), typeNames.contains("FamilyPeer")) {
		case (true, true): return .holderOpensTwoTypeCycle
		case (true, false): return .holderOpensSelfCycle
		case (false, true): return .rootOpensTwoTypeCycle
		case (false, false): return .rootOpensSelfCycle
		}
	}
}
