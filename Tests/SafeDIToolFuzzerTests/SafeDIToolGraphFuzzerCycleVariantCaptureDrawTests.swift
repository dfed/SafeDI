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
@testable import SafeDIToolTestSupport

/// The base corpus's draw of a lazy cycle whose variant reads a value only the root declares
/// (`addingCycleVariantCapturingRootValue`).
struct SafeDIToolGraphFuzzerCycleVariantCaptureDrawTests {
	@Test
	func baseCorpus_drawsEachShapeOfCycleVariantCapturingRootValue_inPinnedNumberOfGraphs() {
		// Each shape lands in exactly the pinned number of the corpus's graphs, read from their source, and in at least ten:
		// the draw is deterministic, so a change in a shape's share is a reviewed diff.
		var counts = [Shape: Int]()
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			for shape in Self.shapes(of: GraphFuzzerGenerator.fixture(forSeed: seed)) {
				counts[shape, default: 0] += 1
			}
		}
		for shape in Shape.allCases {
			#expect(counts[shape, default: 0] == Self.drawnShapeCounts[shape], "\(shape.rawValue) drawn in \(counts[shape, default: 0]) graphs")
			#expect(counts[shape, default: 0] >= SafeDIToolGraphFuzzerTests.gatingDrawJudgedGraphFloor, "\(shape.rawValue) drawn in fewer than ten graphs")
		}
	}

	@Test
	func toolRuns_layOutCaptureHomeFromNodeRecordsAlone_inEveryAcceptedGraphOfTheFirstDrawnSeeds() async throws {
		// The draw stands for a cycle variant that captures a root's value only while the tool lays `CaptureHome` out from
		// its node records, building no tree: with the capture refused, the records refuse the root's world and it keeps
		// today's tree, which the corpus's other oracles judge as before.
		let drawnSeeds = (0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount)).lazy
			.filter { Self.shapes(of: GraphFuzzerGenerator.fixture(forSeed: $0)).contains(.drawn) }
			.prefix(Self.admissionSeedCount)
		var acceptedSeeds = [UInt64]()
		for seed in drawnSeeds {
			let fixture = GraphFuzzerGenerator.fixture(forSeed: seed)
			let (stream, continuation) = AsyncStream.makeStream(of: (String, [TreeForcer]).self)
			let outcome = try await NodeRecordsObservation.$treeForcersObserver.withValue(TaskLocalFunction { root, treeForcers in
				continuation.yield((root, treeForcers))
			}) {
				try await GraphFuzzerOracle.toolOutcome(of: fixture)
			}
			continuation.finish()
			var homeForcers = [[TreeForcer]]()
			for await (root, treeForcers) in stream where root.hasSuffix("CaptureHome") {
				homeForcers.append(treeForcers)
			}
			switch outcome {
			case let .rejected(diagnostics):
				// Another draw of the graph has the tool reject it, never this one, which holds no shape the tool rejects.
				#expect(!diagnostics.contains(GraphFuzzerFixture.typeNamePrefix(forSeed: seed) + "Capture"), "seed \(seed) is rejected over the draw's types: \(diagnostics)")
				continue
			case .accepted:
				break
			}
			acceptedSeeds.append(seed)
			#expect(homeForcers.count == 1, "seed \(seed) decided \(homeForcers.count) times whether CaptureHome builds a tree")
			for treeForcers in homeForcers {
				#expect(treeForcers.isEmpty, "seed \(seed) builds CaptureHome's tree: \(treeForcers.map(\.description))")
			}
		}
		#expect(acceptedSeeds.count >= SafeDIToolGraphFuzzerTests.gatingDrawJudgedGraphFloor, "accepted seeds: \(acceptedSeeds)")
	}

	// MARK: Private

	/// A shape of the draw, read from a graph's source.
	private enum Shape: String, CaseIterable {
		/// Every graph that draws the tree.
		case drawn
		/// `CaptureHome` also builds `CaptureSecond`, so the cycle is built two ways.
		case buildsCycleTwoWays
		/// `CaptureFirst` builds more than one screen, so the variant is called from more than one place.
		case closesCycleFromSeveralScreens
		/// `CaptureFirst`, the type the cycle closes on, receives the token itself.
		case closedOnTypeReadsToken
	}

	private static let drawnShapeCounts: [Shape: Int] = [
		.drawn: 202,
		.buildsCycleTwoWays: 118,
		.closesCycleFromSeveralScreens: 128,
		.closedOnTypeReadsToken: 56,
	]

	/// How many of the first drawn seeds the tool runs over, more than the floor, since another draw of the graph can have
	/// the tool reject it.
	private static let admissionSeedCount = 20

	private static func shapes(of fixture: GraphFuzzerFixture) -> Set<Shape> {
		let prefix = GraphFuzzerFixture.typeNamePrefix(forSeed: fixture.seed)
		var shapes = Set<Shape>()
		var currentTypeName = ""
		var screensOfFirst = 0
		for line in fixture.swiftFileContent.flatMap(GraphFuzzerSourceLine.lines(of:)) {
			switch line {
			case let .typeDeclaration(name):
				currentTypeName = name
				if name == "\(prefix)CaptureHome" {
					shapes.insert(.drawn)
				} else if name == "\(prefix)CaptureSecond" {
					shapes.insert(.buildsCycleTwoWays)
				}
			case let .property(attribute, label, _):
				guard currentTypeName == "\(prefix)CaptureFirst" else { continue }
				if attribute == "@Instantiated", label.hasPrefix("captureScreen") {
					screensOfFirst += 1
				} else if attribute == "@Received", label == "captureToken" {
					shapes.insert(.closedOnTypeReadsToken)
				}
			case .instantiableAttribute, .instantiateMethod, .other:
				break
			}
		}
		if screensOfFirst > 1 {
			shapes.insert(.closesCycleFromSeveralScreens)
		}
		return shapes
	}
}
