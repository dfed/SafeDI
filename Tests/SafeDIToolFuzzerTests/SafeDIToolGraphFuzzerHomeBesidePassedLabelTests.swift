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
import Testing
@testable import SafeDIToolTestSupport

/// The base corpus's draw of a mock home beside a label its module's pass hands as a parameter
/// (`addingHomeBesidePassedLabel`).
struct SafeDIToolGraphFuzzerHomeBesidePassedLabelTests {
	@Test
	func baseCorpus_drawsEachShapeOfHomeBesidePassedLabel_inPinnedNumberOfGraphs() {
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

	// MARK: Private

	private enum Shape: String, CaseIterable {
		/// The graph holds `HomeScreen`'s tree.
		case drawn
		/// `HomeScreen` declares `HomeWidget`, which instantiates the token, before `HomeSection`.
		case widgetDeclaredFirst
		/// `HomeScreen` declares `HomeSection` before `HomeWidget`.
		case sectionDeclaredFirst
		/// `HomePanel` instantiates `any HomeApi`, which `HomeImpl` fulfills.
		case panelInstantiatesProtocol
		/// `HomePanel` instantiates `HomeImpl` itself.
		case panelInstantiatesImpl
		/// `HomeImpl` takes a default-valued parameter, so the mock builds it in a home.
		case implTakesDefault
		/// `HomeHub`'s mock calls `HomeScreen`'s homes too.
		case hubCallsScreen
	}

	private static let drawnShapeCounts: [Shape: Int] = [
		.drawn: 191,
		.widgetDeclaredFirst: 111,
		.sectionDeclaredFirst: 80,
		.panelInstantiatesProtocol: 128,
		.panelInstantiatesImpl: 63,
		.implTakesDefault: 160,
		.hubCallsScreen: 89,
	]

	/// The shapes of the draw `fixture` holds, read from its source.
	private static func shapes(of fixture: GraphFuzzerFixture) -> Set<Shape> {
		let prefix = fixture.typeNamePrefix
		var currentTypeName = ""
		var propertyLinesByTypeName = [String: [String]]()
		for line in fixture.swiftFileContent.flatMap(GraphFuzzerSourceLine.lines(of:)) {
			switch line {
			case let .typeDeclaration(name):
				currentTypeName = name
			case let .property(attribute, label, type):
				propertyLinesByTypeName[currentTypeName, default: []].append("\(attribute) let \(label): \(type)")
			case .instantiableAttribute, .instantiateMethod, .other:
				break
			}
		}
		guard let screenLines = propertyLinesByTypeName["\(prefix)HomeScreen"] else { return [] }
		var shapes: Set<Shape> = [.drawn]
		shapes.insert(screenLines.first?.contains("let homeWidget: ") == true ? .widgetDeclaredFirst : .sectionDeclaredFirst)
		shapes.insert(propertyLinesByTypeName["\(prefix)HomePanel"]?.contains(where: { $0.contains("let homeApi: ") }) == true ? .panelInstantiatesProtocol : .panelInstantiatesImpl)
		let implSource = fixture.swiftFileContent.first(where: { $0.contains("final class \(prefix)HomeImpl:") }) ?? ""
		if implSource.contains("homeName: String = \"\"") {
			shapes.insert(.implTakesDefault)
		}
		if propertyLinesByTypeName["\(prefix)HomeHub"] != nil {
			shapes.insert(.hubCallsScreen)
		}
		return shapes
	}
}
