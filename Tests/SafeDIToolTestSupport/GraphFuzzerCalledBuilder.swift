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

/// Which of the builders that a caller supplies the generated code calls for a place, read from the note that the object of
/// each leaves in a description: the builder’s parameter, and the levels that lead to the place it was supplied for.
///
/// A person who supplies a builder for a place expects that one to build what stands there. So of two releases that call
/// another one, the release is right whose builder was supplied for the place that the object stands in.
enum GraphFuzzerCalledBuilder {
	/// A builder that a caller supplied.
	struct Supplied: Equatable {
		/// The builder in the note of `line`, or `nil` where the line has none.
		init?(line: String) {
			let note: String
			if let match = line.firstMatch(of: #/\(sample ([^()]+)\)/#) {
				note = String(match.output.1)
			} else if let match = line.firstMatch(of: #/^(?:place|route): String "([^"]+)"/#) {
				note = String(match.output.1)
			} else {
				return nil
			}
			let parts = note.components(separatedBy: " > ")
			parameter = parts[0]
			levels = parts.dropFirst().map(Self.label(ofLevel:))
		}

		/// The parameter that took the builder.
		let parameter: String
		/// The labels that lead from the entry to the place it was supplied for, the place’s own last; empty where one builder
		/// stands for every place.
		let levels: [String]

		/// Whether the builder is for the places that only `Sendable` code reaches.
		var isForSendableCode: Bool {
			parameter.contains("Sendable")
		}

		/// The label of a level, whose case adds what fills the place the level opens and whether its builder is `Sendable`.
		private static func label(ofLevel level: String) -> String {
			let label = level.hasSuffix("_Sendable") ? String(level.dropLast("_Sendable".count)) : level
			return label.firstMatch(of: #/_s\d+_/#).map { String(label[..<$0.range.lowerBound]) } ?? label
		}
	}

	/// Where an object stands: the labels that lead to it from the probe’s value, and whether a `Sendable` builder or wrapper
	/// is among the levels above it.
	struct Standing: Equatable {
		let levels: [String]
		let isInSendableCode: Bool
	}

	/// Whether the builder that this tree calls at a place was supplied for it, and the one that the older release calls wasn’t,
	/// or `nil` where the notes don’t tell.
	static func isOnlyRightInThisTree(_ difference: DifferentialValueDifference, standing: Standing) -> Bool? {
		guard let current = Supplied(line: difference.feature), let older = Supplied(line: difference.knownRight), current != older else { return nil }
		guard current.parameter == older.parameter else {
			// Two builders of one place, one for each kind of code.
			guard current.isForSendableCode != older.isForSendableCode else { return nil }
			return current.isForSendableCode == standing.isInSendableCode
		}
		let levelsOfCurrent = levelsInCommon(current.levels, standing.levels)
		let levelsOfOlder = levelsInCommon(older.levels, standing.levels)
		guard levelsOfCurrent == levelsOfOlder else { return levelsOfCurrent > levelsOfOlder }
		// Both are for the same place. In a loop, which goes on past the places that a caller can supply builders for, they are
		// for another round of it, or for the place on another way. The right one’s way is part of the way to the object: where
		// both are, the longer, which is the nearest round’s.
		switch (isOnTheWay(current.levels, to: standing.levels), isOnTheWay(older.levels, to: standing.levels)) {
		case (true, false):
			return true
		case (false, true):
			return false
		case (true, true):
			return current.levels.count == older.levels.count ? nil : current.levels.count > older.levels.count
		case (false, false):
			return nil
		}
	}

	/// The label of the builder that a type of `fixture` receives under another one, by the label it receives it under, where
	/// that label always means the same one.
	static func labelsOfReceivedBuilders(in fixture: GraphFuzzerFixture) -> [String: String] {
		let renamed = fixture.swiftFileContent.flatMap { contents in
			contents.matches(of: #/fulfilledByDependencyNamed: "(\w+)"[^\n]*? let (\w+): \w*Instantiator</#).map { (String($0.output.2), String($0.output.1)) }
		}
		return Dictionary(grouping: renamed, by: \.0).compactMapValues { pairs in
			Set(pairs.map(\.1)).count == 1 ? pairs[0].1 : nil
		}
	}

	/// Where the object of `difference` stands in `description`, the probe’s lines, or `nil` where a wrapper on the way to it
	/// stands nowhere. A builder that a type receives under another label stands under its own (`labelsOfReceivedBuilders`).
	static func standing(of difference: DifferentialValueDifference, in description: Description, labelsOfReceivedBuilders: [String: String] = [:]) -> Standing? {
		var levels = [String]()
		var isInSendableCode = false
		var path = difference.path
		var visitedWrappers = Set<String>()
		while let first = path.first {
			let (pathLevels, pathIsInSendableCode) = description.levels(along: path)
			levels = pathLevels + levels
			isInSendableCode = isInSendableCode || pathIsInSendableCode
			guard let wrapper = first.wholeMatch(of: #/<(\d+)>\.instance/#)?.output.1 else { break }
			guard visitedWrappers.insert(String(wrapper)).inserted, let pathOfWrapper = description.path(ofWrapper: String(wrapper)) else { return nil }
			path = pathOfWrapper
		}
		// The object that a place’s sample names itself by lies beneath the place.
		if levels.last == "place" || levels.last == "route" {
			levels.removeLast()
		}
		return Standing(levels: levels.map { labelsOfReceivedBuilders[$0] ?? $0 }, isInSendableCode: isInSendableCode)
	}

	/// What one path builds for one probe, as the comparator describes it.
	struct Description {
		/// - Parameter text: The lines of every probe, as `DifferentialValueComparison.featureDescription` holds them.
		init(ofProbe probe: String, in text: String) {
			var typesByPath = [[String]: String]()
			var pathsByWrapper = [String: [String]]()
			var path = [String]()
			var isInProbe = false
			for line in text.split(separator: "\n") {
				guard !line.hasPrefix("probe ") else {
					isInProbe = line == "probe \(probe)"
					path = []
					continue
				}
				guard isInProbe else { continue }
				let indentation = line.prefix { $0 == " " }.count / 2
				let content = line.dropFirst(indentation * 2)
				let label: String
				let value: Substring
				if let separator = content.range(of: ": "), !(indentation == 0 && content.wholeMatch(of: #/<\d+> .*/#) != nil && !content[..<separator.lowerBound].hasSuffix(".instance")) {
					label = String(content[..<separator.lowerBound])
					value = content[separator.upperBound...]
				} else {
					label = String(content)
					value = content
				}
				path = Array(path.prefix(indentation)) + [label]
				if typesByPath[path] == nil {
					typesByPath[path] = String(value)
				}
				if let match = value.prefixMatch(of: #/<(\d+)> (Sendable)?LazilyInstantiated</#), pathsByWrapper[String(match.output.1)] == nil {
					pathsByWrapper[String(match.output.1)] = path
				}
			}
			self.typesByPath = typesByPath
			self.pathsByWrapper = pathsByWrapper
		}

		private let typesByPath: [[String]: String]
		private let pathsByWrapper: [String: [String]]

		func path(ofWrapper wrapper: String) -> [String]? {
			pathsByWrapper[wrapper]
		}

		/// The labels of the properties along `path`, and whether one of them is a `Sendable` builder or wrapper.
		func levels(along path: [String]) -> (levels: [String], isInSendableCode: Bool) {
			var levels = [String]()
			var isInSendableCode = false
			for index in path.indices.dropFirst() {
				let label = path[index]
				// An erased type holds the value it erases as `value`.
				guard !label.hasPrefix("instantiate("), label != "value" else { continue }
				levels.append(label)
				let type = typesByPath[Array(path[...index])] ?? ""
				if type.contains(#/^(<\d+> )?Sendable(Erased)?(Instantiator|LazilyInstantiated)</#) {
					isInSendableCode = true
				}
			}
			return (levels, isInSendableCode)
		}
	}

	/// Whether `way` names levels of `levels` alone, in their order.
	private static func isOnTheWay(_ way: [String], to levels: [String]) -> Bool {
		var remaining = way[...]
		for level in levels where level == remaining.first {
			remaining.removeFirst()
		}
		return remaining.isEmpty
	}

	/// How many labels `levels` and `otherLevels` end with alike.
	private static func levelsInCommon(_ levels: [String], _ otherLevels: [String]) -> Int {
		zip(levels.reversed(), otherLevels.reversed()).prefix { $0 == $1 }.count
	}
}
