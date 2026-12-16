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

extension NodeRecords {
	/// The order a body of a public mock's loop places its entries in, by their indices, where a call that hands a builder
	/// this body's values follows the siblings those values are, also one built after it; `nil` where two entries would
	/// each follow the other. The order is the entries' own where no call reads a later sibling.
	/// - Parameters:
	///   - labels: The label each entry binds.
	///   - labelsReadByValues: The labels of this body each entry's builder values read.
	///   - reads: Whether the places of the entry at an index read a label.
	static func orderFollowingValuesRead(labels: [String?], labelsReadByValues: [Set<String>], reads: (_ label: String, _ index: Int) -> Bool) -> [Int]? {
		let indexByLabel = Dictionary(labels.enumerated().compactMap { index, label in label.map { ($0, index) } }) { first, _ in first }
		let isInOrder = labelsReadByValues.enumerated().allSatisfy { index, labels in
			labels.allSatisfy { indexByLabel[$0].map { $0 <= index } ?? true }
		}
		guard !isInOrder else { return Array(labels.indices) }
		// Each entry is placed after those it reads, from a stack rather than by recursion.
		var order = [Int]()
		var isOpen = [Bool](repeating: false, count: labels.count)
		var isPlaced = isOpen
		for first in labels.indices where !isPlaced[first] {
			var open = [(index: Int, next: Int)]()
			isOpen[first] = true
			open.append((first, 0))
			while let (index, next) = open.popLast() {
				guard next < labels.count else {
					isPlaced[index] = true
					order.append(index)
					continue
				}
				open.append((index, next + 1))
				GenerationWork.record(1, by: .readingLoopReentries)
				guard next != index, !isPlaced[next], let label = labels[next], labelsReadByValues[index].contains(label) || next < index && reads(label, index) else { continue }
				guard !isOpen[next] else { return nil }
				isOpen[next] = true
				open.append((next, 0))
			}
		}
		return order
	}

	/// Whether `code`, a place of a body, reads the local `label`: a place written as text lists its reads.
	static func placeReads(_ label: String, _ code: GeneratedCode) -> Bool {
		if case let .alias(record) = code.placeRecord, record.function == nil, let reads = record.reads {
			reads.contains { $0.label == label }
		} else {
			codeReads(localNamed: label, in: [code])
		}
	}

	/// The place of a call that is `reentry`, which the body always holds: `property` bound to what the re-entry builds.
	static func reentryPlace(of property: Property, building reentry: ReentryUse.Reentry) -> GeneratedCode {
		let handed = reentry.labelsHanded.map { $0.read?.label ?? "nil" }
		var record = AliasPlaceRecord(
			property: property,
			fulfillingProperty: nil,
			text: "let \(property.label) = \(reentry.name)\(handed.isEmpty ? "" : "(\(handed.joined(separator: ", ")))")\(property.propertyType.isConstant ? ".instantiate()" : "")",
			reads: reentry.reads,
		)
		record.reentryHeld = reentry
		return .place(PlacePlan(code: .empty, record: .alias(record)))
	}
}
