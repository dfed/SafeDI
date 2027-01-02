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
			levelsThatOpenAFill = Set(parts.dropFirst().enumerated().filter { Self.opensAFill($0.element) }.map(\.offset))
		}

		/// The parameter that took the builder.
		let parameter: String
		/// The labels that lead from the entry to the place it was supplied for, the place’s own last; empty where one builder
		/// stands for every place.
		let levels: [String]
		/// The positions in `levels` of those that go on in what fills a place of the level. The place’s own label, which comes
		/// next on the way to an object, isn’t named.
		let levelsThatOpenAFill: Set<Int>

		/// Whether the builder is for the places that only `Sendable` code reaches.
		var isForSendableCode: Bool {
			parameter.contains("Sendable")
		}

		/// The label of a level, whose case adds what fills the place the level opens and whether its builder is `Sendable`.
		static func label(ofLevel level: String) -> String {
			let label = level.hasSuffix("_Sendable") ? String(level.dropLast("_Sendable".count)) : level
			return label.firstMatch(of: #/_s\d+_/#).map { String(label[..<$0.range.lowerBound]) } ?? label
		}

		/// Whether the way goes on in what fills a place of `level`.
		static func opensAFill(_ level: String) -> Bool {
			level.contains(#/_s\d+_Fill_/#)
		}
	}

	/// Where an object stands: the labels that lead to it from the probe’s value, and whether a `Sendable` builder or wrapper
	/// is among the levels above it.
	struct Standing: Equatable {
		/// What stands for a label that a description doesn’t name. It matches every label.
		static let unknownLabel = "?"

		let levels: [String]
		let isInSendableCode: Bool
	}

	/// Whether the builder that this tree calls at a place was supplied for it, and the one that the older release calls wasn’t,
	/// or `nil` where the notes don’t tell.
	///
	/// Only a builder whose levels are on the way to the object can be right. Of two such, for one kind of code each, the one
	/// for the object’s code is, and of two for one kind, the one that shares more of the end of the way, or else the longer:
	/// in a loop, which goes on past the places that a caller can supply builders for, that is the one of the nearest round.
	static func isOnlyRightInThisTree(_ difference: DifferentialValueDifference, standing: Standing) -> Bool? {
		guard let current = Supplied(line: difference.feature), let older = Supplied(line: difference.knownRight), current != older else { return nil }
		// Of builders for two labels, an object that doesn’t name its own can’t tell which is right.
		guard standing.levels.last != Standing.unknownLabel || (current.parameter == older.parameter && current.levels.last == older.levels.last) else { return nil }
		func canBeRight(_ supplied: Supplied) -> Bool {
			isOnTheWay(supplied, to: standing.levels)
				&& (current.parameter == older.parameter || supplied.isForSendableCode == standing.isInSendableCode)
		}
		guard current.parameter == older.parameter || current.isForSendableCode != older.isForSendableCode else { return nil }
		switch (canBeRight(current), canBeRight(older)) {
		case (true, false):
			return true
		case (false, true):
			return false
		case (true, true):
			let levelsOfCurrent = levelsInCommon(current, standing.levels)
			let levelsOfOlder = levelsInCommon(older, standing.levels)
			guard levelsOfCurrent == levelsOfOlder else { return levelsOfCurrent > levelsOfOlder }
			return current.levels.count == older.levels.count ? nil : current.levels.count > older.levels.count
		case (false, false):
			return nil
		}
	}

	/// Whether this tree hands on, of two values that the caller of a mock hands it, the one that the nearest type above the
	/// receiver holds, and the older release another, or `nil` where the descriptions don’t tell.
	///
	/// A receiver takes its value from the nearest declaration of its label above it. So where a type on the way to it makes
	/// or forwards a value of that label and type, the one that stands there is right. A declaration of the label with another
	/// type, or a rename, says nothing.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func isOnlyOfTheNearestDeclarationInThisTree(_ difference: DifferentialValueDifference, in descriptions: Descriptions, of fixture: GraphFuzzerFixture) -> Bool? {
		guard let current = Supplied(line: difference.feature), let older = Supplied(line: difference.knownRight), current.levels.isEmpty, older.levels.isEmpty, current != older else { return nil }
		let description = descriptions.description(naming: difference)
		guard let label = difference.path.last, let pathOfDeclaration = description.pathOfNearestDeclaration(ofLabel: label, above: difference.path, of: fixture), !pathOfDeclaration[0].contains(".instance") else { return nil }
		let isOfDeclaration = [(descriptions.feature, difference.feature), (descriptions.knownRight, difference.knownRight)].map { description, line in
			description.isOfObject(at: pathOfDeclaration, line: line)
		}
		guard let isCurrent = isOfDeclaration[0], let isOlder = isOfDeclaration[1], isCurrent != isOlder else { return nil }
		return isCurrent
	}

	/// Whether this tree calls a builder that the caller supplied for the very place, where the older release calls none that a
	/// caller supplied but makes an object of its own. An object that the older release’s probe has met before can be one that
	/// a caller supplied, which its line doesn’t say.
	///
	/// Nothing but the builder’s note says here that this tree is right. So the builder has to be for the object’s label, its
	/// holder’s and each one above that the note names, where only the rounds of a loop can lie between, and for the kind of
	/// code that the object stands in. And the caller, whose places are `places`, can have supplied none that is nearer.
	static func isOnlyCalledInThisTree(_ difference: DifferentialValueDifference, standing: Standing, places: SuppliedPlaces) -> Bool {
		guard let current = Supplied(line: difference.feature), difference.knownRight != DifferentialValueDifference.absent, !difference.knownRight.contains("(seen"), Supplied(line: difference.knownRight) == nil else { return false }
		return current.isForSendableCode == standing.isInSendableCode
			&& isForTheVeryPlace(current, at: standing.levels, among: places)
			&& places.mostLevelsInCommon(ofParameter: current.parameter, with: standing.levels) <= levelsInCommon(current, standing.levels)
	}

	/// The places that the caller of a probe supplies a builder for, read from the probe’s expression: it makes the builders of
	/// each type with a local function, which names the members and calls the function of what lies beneath one
	/// (`GraphFuzzerLoopMatrixSource`).
	struct SuppliedPlaces {
		/// - Parameter fixtureContents: The files that declare the types, whose properties say what a label holds.
		init(probeExpression: String, fixtureContents: [String] = []) {
			let declaredTypes = fixtureContents.flatMap { contents in
				contents.matches(of: #/@(?:Instantiated|Received|Forwarded)\b[^\n]* let (\w+): ([^\n]+)/#).map { (label: String($0.output.1), type: String($0.output.2)) }
			}
			typeNameByLabel = Dictionary(grouping: declaredTypes, by: \.label).compactMapValues { declarations in
				let names = Set(declarations.map { $0.type.matches(of: #/\w+/#).map { String($0.output) }.filter { $0 != "any" && !$0.hasSuffix("Instantiated") && !$0.hasSuffix("Instantiator") } })
				return names.count == 1 ? names.first.flatMap { $0.count == 1 ? $0[0] : nil } : nil
			}
			var membersByFunction = [String: [(level: String, function: String?)]]()
			for function in probeExpression.matches(of: #/func (builder\d+)\(_ place: String\) -> .*?(?=; (?:@Sendable func builder|return ))/#.dotMatchesNewlines()) {
				membersByFunction[String(function.output.1)] = function.output.0.matches(of: #/(?:(builder\d+)\()?place \+ " > (\w+)"/#).map { (String($0.output.2), $0.output.1.map(String.init)) }
			}
			self.membersByFunction = membersByFunction
			functionsByParameter = Dictionary(probeExpression.matches(of: #/(builder\d+)\("(\w+)"\)/#).map { (String($0.output.2), String($0.output.1)) }) { first, _ in first }
			parameters = Set(functionsByParameter.keys).union(probeExpression.matches(of: #/named: "(\w+)"/#).map { String($0.output.1) })
		}

		/// Whether `parameter` takes a builder for every place of `label`: named like it, or like the one type that it always
		/// holds, as where places of several labels share a builder and the caller supplies none for this label.
		func isForEveryPlace(ofLabel label: String, parameter: String) -> Bool {
			func names(_ parameter: String, for name: String) -> Bool {
				[name, name + "Builder", name + "SendableBuilder"].contains(parameter)
			}
			guard !names(parameter, for: label) else { return true }
			guard let typeName = typeNameByLabel[label], !parameters.contains(where: { names($0, for: label) }) else { return false }
			return names(parameter, for: typeName.prefix(1).lowercased() + typeName.dropFirst())
		}

		/// How many levels at the end of the way `levels` the nearest place names that `parameter` takes a builder for, or zero.
		func mostLevelsInCommon(ofParameter parameter: String, with levels: [String]) -> Int {
			guard let function = functionsByParameter[parameter] else { return 0 }
			return levels.indices.first { start in leads(from: function, along: levels[start...]) }.map { levels.count - $0 } ?? 0
		}

		private let membersByFunction: [String: [(level: String, function: String?)]]
		private let functionsByParameter: [String: String]
		/// Those that the caller supplies a builder or a value for.
		private let parameters: Set<String>
		private let typeNameByLabel: [String: String]

		/// Whether the members of `function`, and of the functions beneath, name each of `levels`.
		private func leads(from function: String, along levels: ArraySlice<String>) -> Bool {
			guard let label = levels.first, let members = membersByFunction[function] else { return false }
			return members.contains { level, nextFunction in
				guard matches(label, Supplied.label(ofLevel: level)) else { return false }
				guard let nextFunction else { return levels.count == 1 }
				// What fills a place of a level stands under a label of the place’s own, which isn’t named.
				return leads(from: nextFunction, along: levels.dropFirst())
					|| (Supplied.opensAFill(level) && leads(from: nextFunction, along: levels.dropFirst(2)))
			}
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
		guard let standing = description.standing(of: difference.path) else { return nil }
		var levels = standing.levels
		// The object that a place’s sample names itself by lies beneath the place.
		if levels.last == "place" || levels.last == "route" {
			levels.removeLast()
		}
		return Standing(levels: levels.map { labelsOfReceivedBuilders[$0] ?? $0 }, isInSendableCode: standing.isInSendableCode)
	}

	/// What a probe builds on either path. Each numbers its objects on its own, so the way to a difference is looked up in the
	/// description that it’s written in.
	struct Descriptions {
		init(ofProbe probe: String, in comparison: DifferentialValueComparison) {
			feature = Description(ofProbe: probe, in: comparison.featureDescription)
			knownRight = Description(ofProbe: probe, in: comparison.knownRightDescription)
		}

		let feature: Description
		let knownRight: Description

		/// Whether both paths hold the same of a caller’s values where `difference` stands, and one met it before, at another of
		/// `differences`: there they hand it to different types, so that one path alone sees it here for the first time.
		func holdOneSample(at difference: DifferentialValueDifference, metBeforeAtOneOf differences: [DifferentialValueDifference]) -> Bool {
			let firstSights = [difference.feature, difference.knownRight].map { line in
				line.firstMatch(of: #/ \(seen, first at (.+)\)$/#).map { $0.output.1.components(separatedBy: " > ") }
			}
			guard firstSights.contains(where: { firstSight in
				firstSight.map { path in differences.contains { $0.probe == difference.probe && $0.path == path } } ?? false
			}) else { return false }
			let samples = zip([(feature, difference.feature), (knownRight, difference.knownRight)], firstSights).map { side, firstSight in
				Supplied(line: firstSight.map { side.0.line(at: $0) ?? "" } ?? side.1)
			}
			guard let sample = samples[0] else { return false }
			return sample == samples[1]
		}

		/// The description whose objects the path of `difference` names.
		func description(naming difference: DifferentialValueDifference) -> Description {
			difference.knownRight == DifferentialValueDifference.absent ? feature : knownRight
		}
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

		/// What stands at `path`, or `nil` where nothing does.
		func line(at path: [String]) -> String? {
			typesByPath[path]
		}

		/// Whether `line` names the object that stands at `path`, or that the wrapper there holds: the same object, or for a wrapper
		/// that is a sample, which is described without what it holds, a sample of the same name. `nil` where the description
		/// doesn’t say.
		func isOfObject(at path: [String], line: String) -> Bool? {
			guard let standing = typesByPath[path] else { return nil }
			if let wrapper = standing.prefixMatch(of: #/<(\d+)> (?:Sendable)?LazilyInstantiated</#)?.output.1 {
				guard let instance = typesByPath[["<\(wrapper)>.instance"]] else {
					guard let sample = Supplied(line: standing) else { return nil }
					return sample == Supplied(line: line)
				}
				return Self.objectNumber(in: instance).map { $0 == Self.objectNumber(in: line) }
			}
			return Self.objectNumber(in: standing).map { $0 == Self.objectNumber(in: line) }
		}

		/// The number of the object that `line` names, if it names one.
		private static func objectNumber(in line: String) -> Substring? {
			line.firstMatch(of: #/^(?:\w+: )?<(\d+)> /#)?.output.1
		}

		/// The path of the value of `label` that the nearest type above the holder of `path` makes or forwards, where the holder
		/// receives it under its own label and type and no type between them declares the label otherwise.
		func pathOfNearestDeclaration(ofLabel label: String, above path: [String], of fixture: GraphFuzzerFixture) -> [String]? {
			var propertyByTypeName = [String: (attribute: String, type: String)]()
			var typeNames = Set<String>()
			var typeName = ""
			for line in fixture.swiftFileContent.flatMap(GraphFuzzerSourceLine.lines(of:)) {
				if case let .typeDeclaration(name) = line {
					typeName = name
					typeNames.insert(name)
				} else if case let .property(attribute, label, type) = line, label == path.last {
					propertyByTypeName[typeName] = (attribute, type)
				}
			}
			/// The type that a property asks for, without the wrapper or the question mark around it.
			func instanceType(_ type: String) -> Substring {
				let type = type.hasSuffix("?") ? type.dropLast() : type[...]
				return type.firstMatch(of: #/^(?:Sendable)?LazilyInstantiated<(.+)>$/#)?.output.1 ?? type
			}
			var receivedType: Substring?
			for end in path.indices.dropFirst().reversed() {
				// A way goes through builders too, which hold no property.
				let pathOfHolder = Array(path[..<end])
				guard let name = (end == 1 ? path[0] : typesByPath[pathOfHolder])?.firstMatch(of: #/^<\d+> (\w+)/#).map({ String($0.output.1) }), typeNames.contains(name) else { continue }
				guard let property = propertyByTypeName[name] else {
					guard receivedType != nil else { return nil }
					continue
				}
				guard !property.attribute.contains("fulfilledByDependencyNamed") else { return nil }
				let isReceived = property.attribute.hasPrefix("@Received")
				guard let type = receivedType else {
					guard isReceived else { return nil }
					receivedType = instanceType(property.type)
					continue
				}
				guard instanceType(property.type) == type else { return nil }
				guard isReceived else { return pathOfHolder + [label] }
			}
			return nil
		}

		/// Whether the way to something that isn’t `nil` ends with `levels`.
		func holds(at levels: [String]) -> Bool {
			guard let label = levels.last else { return false }
			return typesByPath.contains { path, type in
				path.last == label && type != "nil" && standing(of: path)?.levels.suffix(levels.count).elementsEqual(levels) == true
			}
		}

		/// The labels that lead to `path`, and whether a `Sendable` builder or wrapper lies on the way, or `nil` where the way to
		/// the wrapper whose instance `path` starts at isn’t described.
		func standing(of path: [String]) -> Standing? {
			var levels = [String]()
			var isInSendableCode = false
			var path = path
			var visitedWrappers = Set<String>()
			while let first = path.first {
				let (pathLevels, pathIsInSendableCode) = self.levels(along: path)
				levels = pathLevels + levels
				isInSendableCode = isInSendableCode || pathIsInSendableCode
				guard let wrapper = first.wholeMatch(of: #/<(\d+)>\.instance/#)?.output.1 else { break }
				guard visitedWrappers.insert(String(wrapper)).inserted, let pathOfWrapper = self.path(ofWrapper: String(wrapper)) else { return nil }
				path = pathOfWrapper
			}
			return Standing(levels: levels, isInSendableCode: isInSendableCode)
		}

		/// The labels of the properties along `path`, and whether one of them is a `Sendable` builder or wrapper.
		func levels(along path: [String]) -> (levels: [String], isInSendableCode: Bool) {
			var levels = [String]()
			var isInSendableCode = false
			for index in path.indices.dropFirst() {
				let label = path[index]
				// An erased type holds the value it erases as `value`.
				// What a builder is handed is held, in an app, by what the builder makes.
				if Int(label) != nil, levels.last == "handed" {
					// An object that holds what its builder was handed doesn’t name it. It was at hand where the object stands.
					levels = levels.dropLast(2) + [Standing.unknownLabel]
				} else {
					guard !label.hasPrefix("instantiate("), label != "value", label.wholeMatch(of: #/handed\d+/#) == nil else { continue }
					levels.append(label)
				}
				let type = typesByPath[Array(path[...index])] ?? ""
				if type.contains(#/^(<\d+> )?Sendable(Erased)?(Instantiator|LazilyInstantiated)</#) {
					isInSendableCode = true
				}
			}
			return (levels, isInSendableCode)
		}
	}

	/// Whether `supplied` was supplied for a place on the way to an object that `levels` lead to: it stands for every place,
	/// or for the very place, or for the same label of the same holder with the rounds of a loop, or other levels between,
	/// left out.
	private static func isOnTheWay(_ supplied: Supplied, to levels: [String]) -> Bool {
		guard !supplied.levels.isEmpty, supplied.levels != levels else { return true }
		guard levelsInCommon(supplied, levels) >= 2 else { return false }
		var remaining = supplied.levels[...]
		for level in levels where !remaining.isEmpty && matches(level, remaining.first) {
			remaining.removeFirst()
		}
		return remaining.isEmpty
	}

	/// Whether `supplied` was supplied for the place that `levels` lead to: its levels end the way, or end it once rounds of a
	/// loop are left out, each of which leads from a label back to the same one. A builder that stands for every place is for
	/// those that its parameter names.
	private static func isForTheVeryPlace(_ supplied: Supplied, at levels: [String], among places: SuppliedPlaces) -> Bool {
		guard let label = levels.last, label != Standing.unknownLabel else { return false }
		guard let suppliedLabel = supplied.levels.last else {
			return places.isForEveryPlace(ofLabel: label, parameter: supplied.parameter)
		}
		guard suppliedLabel == label, supplied.levels.count > 1 || levels.count == 1 else { return false }
		/// Whether the levels up to `suppliedIndex` end the way up to `index`.
		func ends(_ suppliedIndex: Int, _ index: Int) -> Bool {
			guard suppliedIndex >= 0 else { return true }
			guard index >= 0 else { return false }
			if supplied.levelsThatOpenAFill.contains(suppliedIndex), !matches(levels[index], supplied.levels[suppliedIndex]) {
				return index > 0 && matches(levels[index - 1], supplied.levels[suppliedIndex]) && ends(suppliedIndex - 1, index - 2)
			}
			guard matches(levels[index], supplied.levels[suppliedIndex]) else { return false }
			return ends(suppliedIndex - 1, index - 1)
				|| levels[..<index].indices.contains { levels[$0] == levels[index] && ends(suppliedIndex - 1, $0 - 1) }
		}
		return ends(supplied.levels.count - 2, levels.count - 2)
	}

	private static func matches(_ level: String?, _ suppliedLevel: String?) -> Bool {
		level == suppliedLevel || level == Standing.unknownLabel
	}

	/// How many levels of `supplied` end the way of `levels` alike, one label left out for each that opens a fill.
	private static func levelsInCommon(_ supplied: Supplied, _ levels: [String]) -> Int {
		var remaining = levels[...]
		var count = 0
		for index in supplied.levels.indices.reversed() {
			if supplied.levelsThatOpenAFill.contains(index), !matches(remaining.last, supplied.levels[index]) {
				remaining = remaining.dropLast()
			}
			guard matches(remaining.last, supplied.levels[index]) else { return count }
			remaining = remaining.dropLast()
			count += 1
		}
		return count
	}
}
