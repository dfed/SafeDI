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

/// A kind of difference from the older release that release acceptance accepts by what the finished app does, without a list
/// that names the graph. Where one explains every difference of a graph, the graph is judged as equal and notes the rule
/// (`GraphFuzzerReleaseAnnotation`).
enum GraphFuzzerReleaseRule: String, CaseIterable, Comparable, Sendable {
	/// A mock builds other values than the older release’s, and they are those of the finished app
	/// (`GraphFuzzerReleaseAcceptance.mocksMatchFinishedApps(of:graph:probes:corpus:older:current:filesToDelete:)`).
	case mockMatchesFinishedApp = "mock-matches-finished-app"

	/// The rules in force.
	static let inForce = Set(allCases)

	static func < (lhs: Self, rhs: Self) -> Bool {
		lhs.rawValue < rhs.rawValue
	}

	/// The graph of `fixture` with the properties SafeDI reads of each type in reverse order. Each stands on a line of its own.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func fixture(reversingPropertiesOf fixture: GraphFuzzerFixture) -> GraphFuzzerFixture {
		GraphFuzzerFixture(seed: fixture.seed, swiftFileContent: fixture.swiftFileContent.map { content in
			var lines = content.components(separatedBy: "\n")
			var propertyIndices = [Int]()
			for (index, line) in lines.enumerated() {
				if line.hasPrefix("}") {
					let properties = propertyIndices.map { lines[$0] }
					for (propertyIndex, property) in zip(propertyIndices, properties.reversed()) {
						lines[propertyIndex] = property
					}
					propertyIndices = []
				} else if line.contains(#/^\s+@(Instantiated|Received|Forwarded)\b.*\b(let|var) /#) {
					propertyIndices.append(index)
				}
			}
			return lines.joined(separator: "\n")
		})
	}

	/// The graph of `fixture` in which every type that a declaration instantiates by name, and no declaration builds, is
	/// `@Instantiable` and takes nothing, unless it declares an initializer: the drawn classes `Unbuildable0` and
	/// `Unbuildable1`, which a mock takes as parameters and no app can hold until something builds them.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func fixture(completing fixture: GraphFuzzerFixture) -> GraphFuzzerFixture {
		let model = GraphFuzzerMockMirrorModel(fixture: fixture)
		let instantiatedTypeNames = Set(model.types.values.flatMap(\.dependencies).filter { dependency in
			switch dependency.source {
			case .instantiated:
				true
			case .received, .aliased, .forwarded:
				false
			}
		}.map { GraphFuzzerMirrorTypes.instantiatedType(of: $0.property.type) })
		let undeclaredTypeNames = instantiatedTypeNames.filter { model.scopeTypeName(of: $0) == nil }
		return GraphFuzzerFixture(seed: fixture.seed, swiftFileContent: fixture.swiftFileContent.map { content in
			let lines = content.components(separatedBy: "\n")
			return lines.indices.flatMap { index -> [String] in
				let line = lines[index]
				guard let match = line.wholeMatch(of: #/public final class (\w+)(?:: (.+?))? \{(\})?/#),
				      undeclaredTypeNames.contains(String(match.1)),
				      match.3 != nil || !lines[index...].prefix(while: { $0 != "}" }).contains(where: { $0.contains("init(") })
				else { return [line] }
				let conformances = ["Instantiable"] + [match.2].compactMap { $0.map(String.init) }
				return ["@Instantiable", "public final class \(match.1): \(conformances.joined(separator: ", ")) {", "\tpublic init() {}"] + (match.3 == nil ? [] : ["}"])
			}.joined(separator: "\n")
		})
	}

	/// The type whose mock a person calls in `probe`, or `nil` where the probe calls anything else: a root, or a mock that only
	/// generated code calls.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func mockedType(ofProbe probe: String) -> String? {
		probe.prefixMatch(of: #/(\w+)\.mock\(/#).map { String($0.1) }
	}

	/// Whether `difference` is a value of the older release’s that this tree’s mock leaves out, which no rule accepts: a value a
	/// test sets may not get lost, even where the finished app has none.
	static func leavesOutAValue(_ difference: DifferentialValueDifference) -> Bool {
		func isMissing(_ line: String) -> Bool {
			line == "(absent)" || line == "nil" || line.hasSuffix(": nil")
		}
		return isMissing(difference.feature) && !isMissing(difference.knownRight)
	}
}
