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

/// The base corpus's draw of a type that keeps the label it renames only if available, `ofType:` the optional of a type
/// one parent declares by value (`addingRenameKeepingLabelOfPlainValue`), and the value oracle's root pair that judges it
/// where roots are laid out from node records.
struct SafeDIToolGraphFuzzerRenameKeepingLabelTests {
	@Test
	func baseCorpus_drawsEachShapeOfRenameKeepingLabelOfPlainValue_inPinnedNumberOfGraphs() {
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

	@Test(arguments: Self.judgedSeeds)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func results_passEveryOracle_whenRootsAreLaidOutFromNodeRecordsAndRenameKeepsLabelOfPlainValue(seed: UInt64) async throws {
		// With roots laid out from node records, the value oracle compares `RenameKeepRoot.mock()`, which the tree builds,
		// with `RenameKeepRoot()`, laid out from the records. A layout that let `RenameKeepOwner`'s own binding of
		// `renameKeepValue` hide the reader's read of it from above, or answered the rename once for every build of the
		// reader, passed the reader beneath the owner `nil`, which the pair reports as a value difference.
		let fixture = GraphFuzzerGenerator.fixture(forSeed: seed)
		#expect(Self.shapes(of: fixture).contains(.drawn))
		let results = try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
			let runs = try await GraphFuzzerOracle.toolRuns(of: fixture, renamings: [])
			return try await GraphFuzzerOracle.results(of: [runs])
		}
		#expect(results.map { $0.failure.map { "\($0.kind): \($0.details)" } } == [nil])
		#expect(results.flatMap { $0.laterFailures.map { "\($0.kind): \($0.details)" } } == [])
	}

	// MARK: Private

	/// Seeds that together draw the reader beneath the owner by value, through the holder, through an instantiator and
	/// through a lazily instantiated wrapper, in graphs whose wrappers are not `Sendable` and in one whose are.
	private static let judgedSeeds: [UInt64] = [1, 123, 146, 409, 619]

	/// A shape of the draw, read from a graph's source.
	private enum Shape: String, CaseIterable {
		/// Every graph that draws the tree.
		case drawn
		/// `RenameKeepRoot` declares the owner before the bare parent.
		case ownerComesFirst
		/// The owner builds the reader by value.
		case ownerBuildsReaderByValue
		/// The owner builds the reader through `RenameKeepHolder`.
		case ownerBuildsReaderThroughHolder
		/// The owner builds the reader through an instantiator.
		case ownerBuildsReaderThroughInstantiator
		/// The owner builds the reader through a lazily instantiated wrapper.
		case ownerBuildsReaderThroughLazilyInstantiated
		/// The owner builds the reader through a `Sendable` wrapper, so inside a `@Sendable` function.
		case ownerBuildsReaderInsideSendableFunction
		/// The bare parent builds the reader by value.
		case bareBuildsReaderByValue
		/// The bare parent builds the reader through a wrapper or the holder.
		case bareBuildsReaderOtherwise
	}

	private static let drawnShapeCounts: [Shape: Int] = [
		.drawn: 214,
		.ownerComesFirst: 107,
		.ownerBuildsReaderByValue: 57,
		.ownerBuildsReaderThroughHolder: 57,
		.ownerBuildsReaderThroughInstantiator: 45,
		.ownerBuildsReaderThroughLazilyInstantiated: 55,
		.ownerBuildsReaderInsideSendableFunction: 15,
		.bareBuildsReaderByValue: 64,
		.bareBuildsReaderOtherwise: 150,
	]

	/// The properties each type of `fixture` declares, by type name, each as `<attribute> let <label>: <type>`.
	private static func propertyDeclarationsByTypeName(in fixture: GraphFuzzerFixture) -> [String: [String]] {
		var currentTypeName = ""
		var declarations = [String: [String]]()
		for line in fixture.swiftFileContent.flatMap(GraphFuzzerSourceLine.lines(of:)) {
			switch line {
			case let .typeDeclaration(name):
				currentTypeName = name
			case let .property(attribute, label, type):
				declarations[currentTypeName, default: []].append("\(attribute) let \(label): \(type)")
			case .instantiableAttribute, .instantiateMethod, .other:
				break
			}
		}
		return declarations
	}

	private static func shapes(of fixture: GraphFuzzerFixture) -> Set<Shape> {
		let prefix = fixture.typeNamePrefix
		let declarations = propertyDeclarationsByTypeName(in: fixture)
		guard let root = declarations["\(prefix)RenameKeepRoot"],
		      let owner = declarations["\(prefix)RenameKeepOwner"],
		      let bare = declarations["\(prefix)RenameKeepBare"],
		      let ownerReach = owner.last,
		      let bareReach = bare.last
		else { return [] }
		var shapes: Set<Shape> = [.drawn]
		if root.first?.hasSuffix(": \(prefix)RenameKeepOwner") == true {
			shapes.insert(.ownerComesFirst)
		}
		if ownerReach.hasSuffix(": \(prefix)RenameKeepReader") {
			shapes.insert(.ownerBuildsReaderByValue)
		} else if ownerReach.hasSuffix(": \(prefix)RenameKeepHolder") {
			shapes.insert(.ownerBuildsReaderThroughHolder)
		} else if ownerReach.contains("Instantiator<") {
			shapes.insert(.ownerBuildsReaderThroughInstantiator)
		} else {
			shapes.insert(.ownerBuildsReaderThroughLazilyInstantiated)
		}
		if ownerReach.contains(": Sendable") {
			shapes.insert(.ownerBuildsReaderInsideSendableFunction)
		}
		if bareReach.hasSuffix(": \(prefix)RenameKeepReader") {
			shapes.insert(.bareBuildsReaderByValue)
		} else {
			shapes.insert(.bareBuildsReaderOtherwise)
		}
		return shapes
	}
}
