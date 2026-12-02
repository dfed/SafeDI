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

/// Deleted with the tree: what the calls of a seam's tree that pass places up present, walked from the seam's facts
/// (`SeamSiteWalk.callsPassingUpPlaces`), must equal what the tree's walk presents, place for place and site for site, in
/// the tree's order. `SeamPlacesOracle.mismatches(of:)` reports what this finds beside its own.
public enum SeamPassedUpWalkChecks {
	public static func mismatches(of observation: SeamSignature.Places.Observation) -> [String] {
		guard let walk = observation.passedUpWalk else { return [] }
		guard let facts = walk.facts else {
			return walk.tree.passedUpPlaces.isEmpty && walk.tree.placesByCall.isEmpty
				? []
				: ["The facts of `\(observation.seamType.asSource)` walk no route to a call that passes places up, which the tree presents"]
		}
		var differing = [String]()
		differing += mismatches(named: "passed-up place", tree: walk.tree.passedUpPlaces, facts: facts.passedUpPlaces)
		differing += mismatches(named: "own site's additions", tree: walk.tree.siteAdditions, facts: facts.siteAdditions)
		differing += mismatches(named: "places of a call", tree: walk.tree.placesByCall, facts: facts.placesByCall)
		differing += mismatches(named: "presented place", tree: walk.tree.presentedPlaces, facts: facts.presentedPlaces)
		guard !differing.isEmpty else { return [] }
		return ["The facts of `\(observation.seamType.asSource)` present the places its calls pass up otherwise than its tree: " + differing.joined(separator: "; ")]
	}

	/// The first element of `tree` and `facts` whose encodings differ, or a difference in their counts.
	private static func mismatches<Element: Encodable>(named name: String, tree: [Element], facts: [Element]) -> [String] {
		let treeEncodings = tree.map(encoded)
		let factsEncodings = facts.map(encoded)
		guard let index = zip(treeEncodings, factsEncodings).enumerated().first(where: { $0.element.0 != $0.element.1 })?.offset else {
			return treeEncodings.count == factsEncodings.count ? [] : ["\(tree.count) \(name)s in the tree, \(facts.count) from facts"]
		}
		return ["\(name) \(index): tree \(treeEncodings[index]), facts \(factsEncodings[index])"]
	}

	private static func encoded(_ value: some Encodable) -> String {
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.sortedKeys]
		return (try? encoder.encode(value)).map { String(decoding: $0, as: UTF8.self) } ?? "unencodable"
	}
}
