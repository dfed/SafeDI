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

/// What makes a graph whose values differ from the older release’s no break. Where one rule or more explains every difference
/// of a graph, release acceptance judges the graph as equal and notes the rules (`GraphFuzzerReleaseAnnotation`), without a
/// list that names it.
enum GraphFuzzerReleaseRule: String, CaseIterable, Comparable, Sendable {
	/// An app that holds the graph has, at every place and in both orders of its properties, the values that the same app has
	/// in one module, or, where the difference is a generated mock’s, the values that the finished app has; and nothing else
	/// that a person could notice changed (`GraphFuzzerReleaseTruth`). Whether the older release was right too is only
	/// counted.
	///
	/// The rule is blind where this tree and one module are wrong alike: both are this tree’s own code. Only the older
	/// release’s app in one module stands beside them, so a fault that it shares, or one in the finished app’s production
	/// build, passes. What a value has to be is judged by the value oracle’s tests, which hold trees written by hand.
	case appHasTheSameValuesInOneModule = "app-has-the-same-values-in-one-module"

	/// The rules in force: none until the maintainer has confirmed them. A graph that only a rule not in force would explain
	/// stays class F.
	static let inForce = Set<GraphFuzzerReleaseRule>()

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
}
