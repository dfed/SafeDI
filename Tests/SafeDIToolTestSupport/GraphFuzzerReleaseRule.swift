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

/// A kind of difference from the older release that no code a person writes can see, since it lies in code only SafeDI
/// writes. Where one rule or more explains every difference of a graph, release acceptance judges the graph as equal and
/// notes the rules (`GraphFuzzerReleaseAnnotation`), without a list that names it.
///
/// Every rule asks the same of the graph besides what it explains, each time the graph is judged:
/// - Each difference is one of a probe that calls what only generated code calls, `__safeDI_mock` or an initializer whose
///   labels begin with `__safeDI_`. One of a probe that calls what a person calls, or of the order in which the objects
///   are created, is explained by no rule. A lazily instantiated wrapper’s instance that is only created later is no
///   difference here, as in every graph (`DifferentialValueComparison.differencesBeyondLaterLazyInstances`).
/// - Each type such a probe calls also has a probe that calls it as a person does, and that one builds the same.
/// - The older release offers no parameter to a person that this tree doesn’t (`GraphFuzzerReleaseVerdict.lostParameters`).
/// - All of it holds for the graph with the properties of each type in reverse order too (`fixture(reversingPropertiesOf:)`).
///
/// A difference is explained at each place where the values differ, so a graph is refused whose first round meets a rule
/// and whose second doesn’t.
enum GraphFuzzerReleaseRule: String, CaseIterable, Comparable, Sendable {
	/// Generated code hands a place’s builder a value more than the older release’s does. A value less, or another one, isn’t
	/// explained. The rule doesn’t say that the added value is the right one.
	case builderIsHandedAnotherValueToo = "builder-is-handed-another-value-too"

	/// The rules in force: none until the maintainer has confirmed them. A graph that only a rule not in force would explain
	/// stays class F.
	static let inForce = Set<GraphFuzzerReleaseRule>()

	static func < (lhs: Self, rhs: Self) -> Bool {
		lhs.rawValue < rhs.rawValue
	}

	/// The rules among `rules` that together explain every one of `differences`, or `nil` where a difference is left that none
	/// of them explains or the graph’s other probes don’t vouch for it.
	/// - Parameters:
	///   - differences: The comparison's, with those it leaves out beside samples of different places.
	///   - probes: Every probe the comparison ran.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func explaining(
		_ differences: [DifferentialValueDifference],
		among rules: Set<GraphFuzzerReleaseRule>,
		probes: [DifferentialValueProbe],
	) -> Set<GraphFuzzerReleaseRule>? {
		let typesAPersonCalls = Set(probes.map(\.name).filter { !isCalledByGeneratedCodeAlone(probe: $0) }.map(calledType(ofProbe:)))
		var explaining = Set<GraphFuzzerReleaseRule>()
		for difference in differences {
			guard isCalledByGeneratedCodeAlone(probe: difference.probe),
			      typesAPersonCalls.contains(calledType(ofProbe: difference.probe)),
			      let rule = rules.sorted().first(where: { $0.explains(difference) })
			else {
				return nil
			}
			explaining.insert(rule)
		}
		return explaining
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

	// MARK: Private

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private func explains(_ difference: DifferentialValueDifference) -> Bool {
		switch self {
		case .builderIsHandedAnotherValueToo:
			// The builder's first argument is `handed0`, and the values it holds stand beneath it, one line for each.
			guard difference.knownRight == Self.absent, difference.feature != Self.absent else { return false }
			return difference.path.suffix(2).contains { $0.wholeMatch(of: #/handed\d+/#) != nil }
		}
	}

	/// What a difference says of a path that has no such node.
	private static let absent = "(absent)"

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func isCalledByGeneratedCodeAlone(probe: String) -> Bool {
		probe.contains(#/^[\w.]+?(\.__safeDI_mock\(|\(__safeDI_)/#)
	}

	/// The type whose initializer or mock the probe calls: `Screen` of `Screen(badge: …)` and of `Screen.mock()`.
	private static func calledType(ofProbe probe: String) -> Substring {
		probe.prefix { $0 != "(" && $0 != "." }
	}
}
