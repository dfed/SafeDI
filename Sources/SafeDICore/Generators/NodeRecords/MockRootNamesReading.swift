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

/// What a world's records read of the names a mock root's lowering decides (`MockRootNames`): every question a record
/// can ask of them. A world's own names answer them (`MockRootNames`); the rows of the mock worlds' shared graph answer
/// them from a world's names and log each answer (`LoggedMockRootNames`), so that a later world that answers the logged
/// questions alike takes the row (`MockWorldsRows`).
protocol MockRootNamesReading {
	func nameApart(of property: Property) -> String?
	func passesNilWhereverBuilt(toReceiveOf property: Property, on type: TypeDescription) -> Bool
	func pinsFromAbove(label: String) -> Bool
	func promotes(_ property: Property) -> Bool
	func namesApart(label: String) -> Bool
	func unavailableDependencyOverrideName(of property: Property) -> String?
	func passedUpBuilderName(of property: Property) -> String?
	/// Whether what the mock's body is declared inside (`MockRootNames.outerDeclarations`) declares `property`'s label with
	/// its type, `@escaping` aside.
	func hasOuterDeclaration(of property: Property) -> Bool
	func uncoveredParameterName(of property: Property) -> String?
	func placeBuilderBinding(of property: Property) -> MockPlaceBuilderBinding?
	func filledCallBuilder(of family: MockFilledCallBuilder.Family) -> MockFilledCallBuilder?
	var namesBoundAgain: [String: [TypeDescription: String]] { get }
	var namesApart: [String: [TypeDescription: String]] { get }
	var namesUncoveredParameterApart: Bool { get }
	var labelsOfUncoveredParametersNamedApart: Set<String> { get }
	var wrapperBindingNames: [String: [TypeDescription: String]] { get }
	var edgesConfigurationsLeaveOut: Set<ScopeGenerator.CycleEdge> { get }
	var loopMembersBoundNowhere: Set<Property> { get }
	var sendableConfigurationTypeNames: Set<String> { get }
	/// A public mock's names, `nil` for any other root, whose configured nodes then record no public constructions. Asked
	/// of every configured node, and logged by no row: a public mock's world is in no pre-pass of the mock worlds
	/// (`generateMockCode` leaves it out), so every row answers `nil`.
	var publicMock: PublicMockRootNames? { get }
}

extension MockRootNames: MockRootNamesReading {}

/// One question a record asks of a mock root's names (`MockRootNamesReading`), with its argument.
enum MockRootNamesQuestion: Hashable, Sendable {
	case nameApart(Property)
	case passesNilWhereverBuilt(Property, on: TypeDescription)
	case pinsFromAbove(label: String)
	case promotes(Property)
	case namesApartOfLabel(String)
	case unavailableDependencyOverrideName(Property)
	case passedUpBuilderName(Property)
	case hasOuterDeclaration(Property)
	case uncoveredParameterName(Property)
	case placeBuilderBinding(Property)
	case filledCallBuilder(MockFilledCallBuilder.Family)
	case namesBoundAgain
	case namesApart
	case namesUncoveredParameterApart
	case labelsOfUncoveredParametersNamedApart
	case wrapperBindingNames
	case edgesConfigurationsLeaveOut
	case loopMembersBoundNowhere
	case sendableConfigurationTypeNames

	/// The question's name, as a report spells it.
	var name: String {
		switch self {
		case .nameApart: "nameApart"
		case .passesNilWhereverBuilt: "passesNilWhereverBuilt"
		case .pinsFromAbove: "pinsFromAbove"
		case .promotes: "promotes"
		case .namesApartOfLabel: "namesApartOfLabel"
		case .unavailableDependencyOverrideName: "unavailableDependencyOverrideName"
		case .passedUpBuilderName: "passedUpBuilderName"
		case .hasOuterDeclaration: "hasOuterDeclaration"
		case .uncoveredParameterName: "uncoveredParameterName"
		case .placeBuilderBinding: "placeBuilderBinding"
		case .filledCallBuilder: "filledCallBuilder"
		case .namesBoundAgain: "namesBoundAgain"
		case .namesApart: "namesApart"
		case .namesUncoveredParameterApart: "namesUncoveredParameterApart"
		case .labelsOfUncoveredParametersNamedApart: "labelsOfUncoveredParametersNamedApart"
		case .wrapperBindingNames: "wrapperBindingNames"
		case .edgesConfigurationsLeaveOut: "edgesConfigurationsLeaveOut"
		case .loopMembersBoundNowhere: "loopMembersBoundNowhere"
		case .sendableConfigurationTypeNames: "sendableConfigurationTypeNames"
		}
	}

	/// The question's argument, as a report spells it: empty for a question of the names as a whole.
	var argument: String {
		switch self {
		case let .nameApart(property), let .promotes(property), let .unavailableDependencyOverrideName(property), let .passedUpBuilderName(property), let .hasOuterDeclaration(property), let .uncoveredParameterName(property), let .placeBuilderBinding(property):
			property.asSource
		case let .passesNilWhereverBuilt(property, type):
			"\(property.asSource) on \(type.asSource)"
		case let .pinsFromAbove(label), let .namesApartOfLabel(label):
			label
		case let .filledCallBuilder(family):
			"\(family.holeType.instantiatedType.asSource) → \(family.holeType.builtType.asSource)\(family.isSendable ? " @Sendable" : "")"
		case .namesBoundAgain, .namesApart, .namesUncoveredParameterApart, .labelsOfUncoveredParametersNamedApart, .wrapperBindingNames, .edgesConfigurationsLeaveOut, .loopMembersBoundNowhere, .sendableConfigurationTypeNames:
			""
		}
	}

	/// The answer `names` give the question, as text that two answers equal as values give alike: a dictionary's or a
	/// set's entries sorted.
	func answer(in names: some MockRootNamesReading) -> String {
		switch self {
		case let .nameApart(property):
			Self.spelled(names.nameApart(of: property))
		case let .passesNilWhereverBuilt(property, type):
			"\(names.passesNilWhereverBuilt(toReceiveOf: property, on: type))"
		case let .pinsFromAbove(label):
			"\(names.pinsFromAbove(label: label))"
		case let .promotes(property):
			"\(names.promotes(property))"
		case let .namesApartOfLabel(label):
			"\(names.namesApart(label: label))"
		case let .unavailableDependencyOverrideName(property):
			Self.spelled(names.unavailableDependencyOverrideName(of: property))
		case let .passedUpBuilderName(property):
			Self.spelled(names.passedUpBuilderName(of: property))
		case let .hasOuterDeclaration(property):
			"\(names.hasOuterDeclaration(of: property))"
		case let .uncoveredParameterName(property):
			Self.spelled(names.uncoveredParameterName(of: property))
		case let .placeBuilderBinding(property):
			Self.spelled(names.placeBuilderBinding(of: property)?.text)
		case let .filledCallBuilder(family):
			Self.spelled(names.filledCallBuilder(of: family).map { "\($0.name)\($0.isOptional ? "?" : "")" })
		case .namesBoundAgain:
			Self.spelled(names.namesBoundAgain)
		case .namesApart:
			Self.spelled(names.namesApart)
		case .namesUncoveredParameterApart:
			"\(names.namesUncoveredParameterApart)"
		case .labelsOfUncoveredParametersNamedApart:
			"[\(names.labelsOfUncoveredParametersNamedApart.sorted().joined(separator: ", "))]"
		case .wrapperBindingNames:
			Self.spelled(names.wrapperBindingNames)
		case .edgesConfigurationsLeaveOut:
			"[\(names.edgesConfigurationsLeaveOut.map { "\($0.parent) → \($0.child)" }.sorted().joined(separator: ", "))]"
		case .loopMembersBoundNowhere:
			"[\(names.loopMembersBoundNowhere.map(\.asSource).sorted().joined(separator: ", "))]"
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

	func nameApart(of property: Property) -> String? {
		logged(.nameApart(property), names.nameApart(of: property))
	}

	func passesNilWhereverBuilt(toReceiveOf property: Property, on type: TypeDescription) -> Bool {
		logged(.passesNilWhereverBuilt(property, on: type), names.passesNilWhereverBuilt(toReceiveOf: property, on: type))
	}

	func pinsFromAbove(label: String) -> Bool {
		logged(.pinsFromAbove(label: label), names.pinsFromAbove(label: label))
	}

	func promotes(_ property: Property) -> Bool {
		logged(.promotes(property), names.promotes(property))
	}

	func namesApart(label: String) -> Bool {
		logged(.namesApartOfLabel(label), names.namesApart(label: label))
	}

	func unavailableDependencyOverrideName(of property: Property) -> String? {
		logged(.unavailableDependencyOverrideName(property), names.unavailableDependencyOverrideName(of: property))
	}

	func passedUpBuilderName(of property: Property) -> String? {
		logged(.passedUpBuilderName(property), names.passedUpBuilderName(of: property))
	}

	func hasOuterDeclaration(of property: Property) -> Bool {
		logged(.hasOuterDeclaration(property), names.hasOuterDeclaration(of: property))
	}

	func uncoveredParameterName(of property: Property) -> String? {
		logged(.uncoveredParameterName(property), names.uncoveredParameterName(of: property))
	}

	func placeBuilderBinding(of property: Property) -> MockPlaceBuilderBinding? {
		logged(.placeBuilderBinding(property), names.placeBuilderBinding(of: property))
	}

	func filledCallBuilder(of family: MockFilledCallBuilder.Family) -> MockFilledCallBuilder? {
		logged(.filledCallBuilder(family), names.filledCallBuilder(of: family))
	}

	var namesBoundAgain: [String: [TypeDescription: String]] {
		logged(.namesBoundAgain, names.namesBoundAgain)
	}

	var namesApart: [String: [TypeDescription: String]] {
		logged(.namesApart, names.namesApart)
	}

	var namesUncoveredParameterApart: Bool {
		logged(.namesUncoveredParameterApart, names.namesUncoveredParameterApart)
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

	var loopMembersBoundNowhere: Set<Property> {
		logged(.loopMembersBoundNowhere, names.loopMembersBoundNowhere)
	}

	var sendableConfigurationTypeNames: Set<String> {
		logged(.sendableConfigurationTypeNames, names.sendableConfigurationTypeNames)
	}

	var publicMock: PublicMockRootNames? {
		names.publicMock
	}
}
