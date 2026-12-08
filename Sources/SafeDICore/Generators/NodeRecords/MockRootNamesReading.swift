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

/// What a world's records read of the names a mock root's lowering decides (`MockRootNames`): every question a row's
/// record can ask of them. A world's own names answer them (`MockRootNames`); the rows of the mock worlds' shared graph
/// answer them from a world's names and log each answer (`LoggedMockRootNames`), so that a later world that answers the
/// logged questions alike takes the row (`MockWorldsRows`). What only the root's level reads is asked of the world's
/// root-level names, unlogged (`NodeRecordVariantFacts.rootLevelNames`).
protocol MockRootNamesReading {
	func unavailableDependencyOverrideName(of property: Property) -> String?
	func uncoveredParameterName(of property: Property) -> String?
	func placeBuilderBinding(of property: Property) -> MockPlaceBuilderBinding?
	func fillPlaceBuilderBinding(of property: Property) -> MockPlaceBuilderBinding?
	func uncoveredAutoclosureBinding(of property: Property) -> MockPlaceBuilderBinding?
	var namesBoundAgain: [String: [TypeDescription: String]] { get }
	var labelsOfUncoveredParametersNamedApart: Set<String> { get }
	var wrapperBindingNames: [String: [TypeDescription: String]] { get }
	var edgesConfigurationsLeaveOut: Set<ScopeGenerator.CycleEdge> { get }
	var sendableConfigurationTypeNames: Set<String> { get }
	/// A public mock's names, `nil` for any other root, whose configured nodes then record no public constructions. Asked
	/// of every configured node, and logged by no row: a public mock's world is in no pre-pass of the mock worlds
	/// (`generateMockCode` leaves it out), so every row answers `nil`.
	var publicMock: PublicMockRootNames? { get }
}

extension MockRootNames: MockRootNamesReading {}

/// One question a record asks of a mock root's names (`MockRootNamesReading`), with its argument.
enum MockRootNamesQuestion: Hashable, Sendable {
	case unavailableDependencyOverrideName(Property)
	case uncoveredParameterName(Property)
	case placeBuilderBinding(Property)
	case fillPlaceBuilderBinding(Property)
	case uncoveredAutoclosureBinding(Property)
	case namesBoundAgain
	case labelsOfUncoveredParametersNamedApart
	case wrapperBindingNames
	case edgesConfigurationsLeaveOut
	case sendableConfigurationTypeNames

	/// The question's name, as a report spells it.
	var name: String {
		switch self {
		case .unavailableDependencyOverrideName: "unavailableDependencyOverrideName"
		case .uncoveredParameterName: "uncoveredParameterName"
		case .placeBuilderBinding: "placeBuilderBinding"
		case .fillPlaceBuilderBinding: "fillPlaceBuilderBinding"
		case .uncoveredAutoclosureBinding: "uncoveredAutoclosureBinding"
		case .namesBoundAgain: "namesBoundAgain"
		case .labelsOfUncoveredParametersNamedApart: "labelsOfUncoveredParametersNamedApart"
		case .wrapperBindingNames: "wrapperBindingNames"
		case .edgesConfigurationsLeaveOut: "edgesConfigurationsLeaveOut"
		case .sendableConfigurationTypeNames: "sendableConfigurationTypeNames"
		}
	}

	/// The question's argument, as a report spells it: empty for a question of the names as a whole.
	var argument: String {
		switch self {
		case let .unavailableDependencyOverrideName(property), let .uncoveredParameterName(property), let .placeBuilderBinding(property), let .fillPlaceBuilderBinding(property), let .uncoveredAutoclosureBinding(property):
			property.asSource
		case .namesBoundAgain, .labelsOfUncoveredParametersNamedApart, .wrapperBindingNames, .edgesConfigurationsLeaveOut, .sendableConfigurationTypeNames:
			""
		}
	}

	/// The answer `names` give the question, as text that two answers equal as values give alike: a dictionary's or a
	/// set's entries sorted.
	func answer(in names: some MockRootNamesReading) -> String {
		switch self {
		case let .unavailableDependencyOverrideName(property):
			Self.spelled(names.unavailableDependencyOverrideName(of: property))
		case let .uncoveredParameterName(property):
			Self.spelled(names.uncoveredParameterName(of: property))
		case let .placeBuilderBinding(property):
			Self.spelled(names.placeBuilderBinding(of: property)?.text)
		case let .fillPlaceBuilderBinding(property):
			Self.spelled(names.fillPlaceBuilderBinding(of: property)?.text)
		case let .uncoveredAutoclosureBinding(property):
			Self.spelled(names.uncoveredAutoclosureBinding(of: property)?.text)
		case .namesBoundAgain:
			Self.spelled(names.namesBoundAgain)
		case .labelsOfUncoveredParametersNamedApart:
			"[\(names.labelsOfUncoveredParametersNamedApart.sorted().joined(separator: ", "))]"
		case .wrapperBindingNames:
			Self.spelled(names.wrapperBindingNames)
		case .edgesConfigurationsLeaveOut:
			"[\(names.edgesConfigurationsLeaveOut.map { "\($0.parent) → \($0.child)" }.sorted().joined(separator: ", "))]"
		case .sendableConfigurationTypeNames:
			"[\(names.sendableConfigurationTypeNames.sorted().joined(separator: ", "))]"
		}
	}

	private static func spelled(_ name: String?) -> String {
		name ?? "nil"
	}

	private static func spelled(_ names: [String: [TypeDescription: String]]) -> String {
		"[\(names.flatMap { label, names in names.map { "\(label): \($0.key.asSource) = \($0.value)" } }.sorted().joined(separator: ", "))]"
	}
}

/// The questions a record's making asked of a mock root's names and of its declaration's parents in the world
/// (`MockWorldQuestion`), each with the answer it read, in the order it asked them, each question once. Made for one
/// row's record and read once it is made, on the task that makes it: never shared, so it is a reference only to be
/// filled through the names and the world a record reads by value.
final class MockRootNamesLog {
	private(set) var entries = [(question: MockWorldQuestion, answer: String)]()
	private var asked = Set<MockWorldQuestion>()

	/// Records `answer` to `question`, the first time it is asked.
	func record(_ question: MockWorldQuestion, answer: String) {
		guard asked.insert(question).inserted else { return }
		entries.append((question, answer))
	}
}

/// A world's names, which log every answer they give (`MockRootNamesLog`).
struct LoggedMockRootNames: MockRootNamesReading {
	let names: MockRootNames
	let log: MockRootNamesLog

	private func logged<Answer>(_ question: MockRootNamesQuestion, _ answer: Answer) -> Answer {
		log.record(.names(question), answer: question.answer(in: names))
		return answer
	}

	func unavailableDependencyOverrideName(of property: Property) -> String? {
		logged(.unavailableDependencyOverrideName(property), names.unavailableDependencyOverrideName(of: property))
	}

	func uncoveredParameterName(of property: Property) -> String? {
		logged(.uncoveredParameterName(property), names.uncoveredParameterName(of: property))
	}

	func placeBuilderBinding(of property: Property) -> MockPlaceBuilderBinding? {
		logged(.placeBuilderBinding(property), names.placeBuilderBinding(of: property))
	}

	func fillPlaceBuilderBinding(of property: Property) -> MockPlaceBuilderBinding? {
		logged(.fillPlaceBuilderBinding(property), names.fillPlaceBuilderBinding(of: property))
	}

	func uncoveredAutoclosureBinding(of property: Property) -> MockPlaceBuilderBinding? {
		logged(.uncoveredAutoclosureBinding(property), names.uncoveredAutoclosureBinding(of: property))
	}

	var namesBoundAgain: [String: [TypeDescription: String]] {
		logged(.namesBoundAgain, names.namesBoundAgain)
	}

	var labelsOfUncoveredParametersNamedApart: Set<String> {
		logged(.labelsOfUncoveredParametersNamedApart, names.labelsOfUncoveredParametersNamedApart)
	}

	var wrapperBindingNames: [String: [TypeDescription: String]] {
		logged(.wrapperBindingNames, names.wrapperBindingNames)
	}

	var edgesConfigurationsLeaveOut: Set<ScopeGenerator.CycleEdge> {
		logged(.edgesConfigurationsLeaveOut, names.edgesConfigurationsLeaveOut)
	}

	var sendableConfigurationTypeNames: Set<String> {
		logged(.sendableConfigurationTypeNames, names.sendableConfigurationTypeNames)
	}

	var publicMock: PublicMockRootNames? {
		names.publicMock
	}
}
