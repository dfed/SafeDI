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

/// From which declarations of a library's own tree a way leads to an open place where a label is still the one that a type
/// above the way gives.
///
/// A type may hold a place beside builders that lead, through what fills another library's place, only to types that declare
/// the place's label themselves. Nothing that an app builds there can read the place's value, so the builders are built
/// before the place (`SiblingOrder.Start.afterSiblings`), and what fills the place can read them in every property order.
/// SafeDI 2.4.6 hands them to the place in some orders only. Where one way leads past no such type, the builders keep their
/// declared order beside the place: an app may read the place's value at the end of that way.
///
/// The labels are followed together, 64 at a time, back from the places. The work grows with the ways between the
/// declarations, and a way is followed again only for a label that hadn't come through it yet.
struct PlacesReadingFromAbove {
	/// - Parameters:
	///   - labels: The labels to follow, each once.
	///   - places: The open places.
	///   - sources: For each declaration, those a way leads from.
	///   - labelsDeclared: The labels that the type a declaration builds declares itself.
	init(labels: [String], places: [Int], sources: [[Int]], labelsDeclared: (Int) -> [String]) {
		positions = Dictionary(labels.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
		let wordCount = (labels.count + 63) / 64
		self.wordCount = wordCount
		var words = [UInt64](repeating: 0, count: sources.count * wordCount)
		var declared = words
		for declaration in sources.indices {
			for label in labelsDeclared(declaration) {
				if let position = positions[label] {
					declared[declaration * wordCount + position / 64] |= 1 << UInt64(position % 64)
				}
			}
		}
		for place in places {
			for position in labels.indices {
				words[place * wordCount + position / 64] |= 1 << UInt64(position % 64)
			}
		}
		var toVisit = places
		var visitedWays = 0
		while let declaration = toVisit.popLast() {
			for source in sources[declaration] {
				visitedWays += 1
				var isNew = false
				for word in 0..<wordCount {
					let added = words[declaration * wordCount + word] & ~declared[source * wordCount + word] & ~words[source * wordCount + word]
					if added != 0 {
						words[source * wordCount + word] |= added
						isNew = true
					}
				}
				if isNew {
					toVisit.append(source)
				}
			}
		}
		GenerationWork.record(sources.count + visitedWays * wordCount, by: .findingBuildsOnEveryWayToPlaces)
		self.words = words
	}

	/// Whether no place that one of `declarations` leads to can read one of `labels` from above it.
	func readNone(of labels: [String], beneath declarations: [Int]) -> Bool {
		var asked = [UInt64](repeating: 0, count: wordCount)
		for label in labels {
			guard let position = positions[label] else { return false }
			asked[position / 64] |= 1 << UInt64(position % 64)
		}
		return declarations.allSatisfy { declaration in
			(0..<wordCount).allSatisfy { words[declaration * wordCount + $0] & asked[$0] == 0 }
		}
	}

	private let positions: [String: Int]
	private let wordCount: Int
	/// For each declaration, a bit for each label.
	private let words: [UInt64]
}
