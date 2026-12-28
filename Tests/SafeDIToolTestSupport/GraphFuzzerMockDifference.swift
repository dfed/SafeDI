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
import SwiftParser
import SwiftSyntax

/// Reads the generated mock code of two outcomes of the tool, each read with SwiftParser, to say which of the two known
/// reasons a difference in one of their files shows. Each reason states what the generator does and accepts only what
/// that can produce; where the two files cannot show it exactly, the difference is reported. The first outcome is in the
/// graph's own naming, and the other's names are restored from the renaming that separates the two.
///
/// - The order of a mock's parameters and fields: `Property.precedesInMockOrder` sorts a mock's received parameters and
///   its overrides of what it receives only if available by label, then by kind, then by type; a mock's forwarded
///   parameters and the wrappers it makes of lazily instantiated instances are sorted too, and a public mock sorts its
///   optional parameters by name. So a renaming that reverses labels reorders those lists, and one that changes the
///   order of type names reorders elements of one label and kind. Only they move, each element whole, among the places
///   they hold: the rest of a list follows declarations, so a value that moved to another scope or to another label still
///   differs, as does a child, a default or the builder that always comes last. A list that moved must be in that order
///   in each outcome's own naming, which rules out a permutation no reversal makes and labels the renaming leaves alone.
///   A mock's own parameters are its forwarded ones, its received ones and the ones it cannot build, in that order, each
///   group sorted on its own but for the last, and their code does not tell the groups apart, so such a list is held to
///   that order within each stretch that holds the same elements in both outcomes.
/// - Which configuration fields exist: `DependencyTreeGenerator.computeCycleEdges` finds the back-edges of the graph's
///   lazy cycles by a search from each concrete type in the order of their names, and a back-edge's field is left out of
///   its owner's configuration struct. A field present in one outcome and absent from the other is such a field when its
///   owner on the other side has neither its label nor its type, when the search's path back from its type to its owner
///   is among the fields of the outcome that lacks it, and when the renaming changes the order of two of the types that
///   decide where the search enters the cycle: its owner, its type, every type a configuration shows to reach them, and
///   every type no generated configuration names, since one of those can reach them unseen. A reversal renames only
///   `<prefix>Root|AnyT|T|Missing|Cycle<digit>`, and a move gives each of a graph's names one of two letters, so two names of
///   one letter keep their order. The reads of a dropped field go with it, each only as the path of the node at its place
///   in the tree. A mock laid out from node records writes one function per node, which is handed its configuration with
///   the places entered, so no node’s place in the tree shows there: the one read of a dropped field is the field of the
///   handed configuration a function hands on as it enters a child’s place (`__safeDI_entered.configuration.<label>`,
///   handed to `__safeDI_entered.entering`), where the outcome that lacks the field hands a new configuration of the
///   field’s type (`NodeRecords.mockArgumentsHanded(to:labeled:by:in:slots:)`), and it reads as that. Where the other
///   outcome's mock may leave a place out, that call enters the place left out (`__safeDI_entered.leavingOut.entering`),
///   whether or not this outcome's mock leaves any out, since which edge the configurations leave out follows type names
///   (`Rendering.leavesPlacesOut(_:)`); the outcome with the field hands it only where the places are not left out, or
///   hands the field of the overrides a function without places entered takes, and that call reads as the other's
///   (`leftOutEntryOfDroppedField(_:)`). A construction in a function no configuration able to set an override reaches
///   (`functionsEnteredOnlyWithNewConfigurations(in:)`) passes its default-valued fields, which the other outcome, with
///   no field through which one could, leaves to their defaults, so those arguments go with the field too. A function
///   of a mock that may leave a place out builds its node first, where its place is left out, with what its construction
///   passes but the default-valued fields it reads (`if __safeDI_entered.isLeftOut { <construction> } else …`), since a
///   place left out is handed a new configuration; that alternative goes with the dropped fields, as the entry left out
///   does, where it builds exactly that (`restOfLeftOutAlternative(_:)`). A dropped field
///   is the field of an edge that closes a cycle, so the child it configures is on that cycle and its place is entered
///   by name: a call that enters the nearest place of a type hands no dropped field, and such a read there is not
///   forgiven. A function that a mock's two ways into a cycle share hands the places on
///   (`__safeDI_entered.passing(__safeDI_entered.configuration.<label>)`) to one that enters its own place, where the
///   outcome that lacks the field passes the places left out with a new configuration (`droppedFieldPassedOn(by:)`); and
///   where the other way in hands such a function a dropped field as its overrides, that outcome hands it the places left
///   out (`configurationHandedWithPlacesInOtherFile(_:)`).
struct GraphFuzzerMockDifference: Sendable {
	enum Reason: Equatable, Sendable {
		case orderOfParametersAndFields
		case presenceOfConfigurationFields
	}

	/// - Parameters:
	///   - renaming: The renaming that separates the two outcomes, or `nil` when none does.
	///   - instantiableTypeNames: The concrete types the graph declares, which the generated code does not all name.
	init(generatedFiles: [String: String], otherGeneratedFiles: [String: String], renaming: GraphFuzzerRenaming?, instantiableTypeNames: Set<String>) {
		fields = Self.configurationFields(in: generatedFiles)
		otherFields = Self.configurationFields(in: otherGeneratedFiles)
		self.renaming = renaming
		if let renaming, renaming.changesOrderOfTypeNames {
			let typesReachingType = Self.typesReachingEachType(through: [fields, otherFields])
			let configuredTypes = Set([fields, otherFields].flatMap(\.keys).compactMap(Self.concreteTypeName(ofConfigurationNamed:)))
			let typesNoFieldNames = instantiableTypeNames.subtracting(configuredTypes)
			droppedFields = Self.droppedFields(of: fields, absentFrom: otherFields, under: renaming, typesReachingType: typesReachingType, typesNoFieldNames: typesNoFieldNames)
			otherDroppedFields = Self.droppedFields(of: otherFields, absentFrom: fields, under: renaming, typesReachingType: typesReachingType, typesNoFieldNames: typesNoFieldNames)
		} else {
			droppedFields = []
			otherDroppedFields = []
		}
	}

	/// The reasons the difference between `code` and `otherCode`, a file of the first and of the other outcome, shows:
	/// each one it shows when applying exactly those explains every difference, or nothing when anything else differs too
	/// (the two then differ by more than the known reasons), when the two differ in nothing these read, or when either
	/// does not parse. A file's extensions may also have moved among their places, which these reasons do not name.
	func reasons(forDifferenceBetween code: String, and otherCode: String) -> [Reason] {
		let file = Parser.parse(source: Self.readingHandedFieldsInPlace(code))
		let otherFile = Parser.parse(source: Self.readingHandedFieldsInPlace(otherCode))
		guard !file.hasError, !otherFile.hasError else { return [] }

		// Either outcome's dropped fields decide which places its mock leaves out, so an override read only where the
		// places entered are not left out goes with the fields dropped on either side.
		let dropsFields = !droppedFields.isEmpty || !otherDroppedFields.isEmpty
		func rendering(of file: SourceFileSyntax, in fields: Fields, dropping droppedFields: Set<ConfigurationField>, sorted: Bool = false, besideFileThatLeavesPlacesOut otherFileLeavesPlacesOut: Bool, recordingTo movableLists: MovableLists = MovableLists()) -> Rendering {
			let collector = MockMethodCollector(viewMode: .sourceAccurate)
			collector.walk(file)
			return Rendering(fields: fields, droppedFields: droppedFields, mockMethods: collector, sortsParametersAndFields: sorted, breaksLabelTiesByText: renaming?.changesOrderOfTypeNames == true, movableLists: movableLists, otherFileLeavesPlacesOut: otherFileLeavesPlacesOut)
		}
		// A function a dropped field reaches in one outcome, handed only new configurations in the other too, reads no
		// override in either: the other outcome's reads of it go with the field as this one's do, where the node records
		// write them in both.
		let fileLeavesPlacesOut = Rendering.leavesPlacesOut(file)
		let otherFileLeavesPlacesOut = Rendering.leavesPlacesOut(otherFile)
		let reachedByDroppedFields = rendering(of: file, in: fields, dropping: droppedFields, besideFileThatLeavesPlacesOut: otherFileLeavesPlacesOut).functionsEnteredOnlyWithNewConfigurations(in: file).reached
		let otherReachedByDroppedFields = rendering(of: otherFile, in: otherFields, dropping: otherDroppedFields, besideFileThatLeavesPlacesOut: fileLeavesPlacesOut).functionsEnteredOnlyWithNewConfigurations(in: otherFile).reached
		func form(of file: SourceFileSyntax, in fields: Fields, dropping droppedFields: Set<ConfigurationField>, sorted: Bool, besideFileThatLeavesPlacesOut otherFileLeavesPlacesOut: Bool, reachedInOtherOutcome: Set<String>, recordingTo movableLists: MovableLists = MovableLists(), readingOverridesOfPlacesLeftOut: Bool = false) -> [UInt8] {
			var rendering = rendering(of: file, in: fields, dropping: droppedFields, sorted: sorted, besideFileThatLeavesPlacesOut: otherFileLeavesPlacesOut, recordingTo: movableLists)
			rendering.readsOverridesOfPlacesLeftOut = readingOverridesOfPlacesLeftOut
			let entered = rendering.functionsEnteredOnlyWithNewConfigurations(in: file)
			rendering.functionsEnteredOnlyWithNewConfigurations = entered.reached.union(entered.candidates.intersection(reachedInOtherOutcome))
			rendering.functionsTakingOverridesInOtherFile = Rendering.functionsTakingOverrides(in: otherFile)
			rendering.functionsHandedOnlyDroppedFields = rendering.functionsHandedOnlyDroppedFields(in: file).subtracting(rendering.functionsTakingOverridesInOtherFile)
			rendering.configurationsOfFunctionsTakingOnlyEnteredPlacesInOtherFile = Rendering.configurationsOfFunctionsTakingOnlyEnteredPlaces(in: otherFile)
			return GraphFuzzerExtensionOrder.sortingExtensionsWithinTheirPlaces(in: rendering.text(of: Syntax(file), in: Rendering.Scope()))
		}
		let sortsParametersAndFields = renaming.map { $0.reversesLabels || $0.changesOrderOfTypeNames } ?? false
		// The entry of a dropped field reads as the other outcome's, which enters it left out where that outcome's mock
		// leaves places out.
		let unchanged = form(of: file, in: fields, dropping: [], sorted: false, besideFileThatLeavesPlacesOut: otherFileLeavesPlacesOut, reachedInOtherOutcome: [])
		let otherUnchanged = form(of: otherFile, in: otherFields, dropping: [], sorted: false, besideFileThatLeavesPlacesOut: fileLeavesPlacesOut, reachedInOtherOutcome: [])
		let withoutFields = form(of: file, in: fields, dropping: droppedFields, sorted: false, besideFileThatLeavesPlacesOut: otherFileLeavesPlacesOut, reachedInOtherOutcome: otherReachedByDroppedFields, readingOverridesOfPlacesLeftOut: dropsFields)
		let otherWithoutFields = form(of: otherFile, in: otherFields, dropping: otherDroppedFields, sorted: false, besideFileThatLeavesPlacesOut: fileLeavesPlacesOut, reachedInOtherOutcome: reachedByDroppedFields, readingOverridesOfPlacesLeftOut: dropsFields)
		let movableLists = MovableLists()
		let otherMovableLists = MovableLists()
		let withoutFieldsSorted = form(of: file, in: fields, dropping: droppedFields, sorted: sortsParametersAndFields, besideFileThatLeavesPlacesOut: otherFileLeavesPlacesOut, reachedInOtherOutcome: otherReachedByDroppedFields, recordingTo: movableLists, readingOverridesOfPlacesLeftOut: dropsFields)
		let otherWithoutFieldsSorted = form(of: otherFile, in: otherFields, dropping: otherDroppedFields, sorted: sortsParametersAndFields, besideFileThatLeavesPlacesOut: fileLeavesPlacesOut, reachedInOtherOutcome: reachedByDroppedFields, recordingTo: otherMovableLists, readingOverridesOfPlacesLeftOut: dropsFields)

		guard withoutFieldsSorted == otherWithoutFieldsSorted, listsThatMovedAreInLabelOrder(movableLists, otherMovableLists) else { return [] }
		var reasons = [Reason]()
		if withoutFields != otherWithoutFields {
			reasons.append(.orderOfParametersAndFields)
		}
		if unchanged != withoutFields || otherUnchanged != otherWithoutFields {
			reasons.append(.presenceOfConfigurationFields)
		}
		return reasons
	}

	/// A stored field of a configuration struct, which holds the overrides of a child of a mock's tree.
	fileprivate struct ConfigurationField: Hashable, Sendable {
		let owner: String
		let label: String
		let type: String
	}

	/// Each configuration struct's fields by label, by the struct's name as a field's type spells it.
	fileprivate typealias Fields = [String: [String: ConfigurationField]]

	private let fields: Fields
	private let otherFields: Fields
	private let droppedFields: Set<ConfigurationField>
	private let otherDroppedFields: Set<ConfigurationField>
	private let renaming: GraphFuzzerRenaming?

	/// `code` with each field of its handed configuration that a function reads into a local first
	/// (`let __safeDI_t8Builder__overrides = __safeDI_entered.configuration.t8Builder`) read where the function uses the
	/// local. A function that may be left out reads the field only where it isn’t
	/// (`__safeDI_entered.isLeftOut ? C() : __safeDI_entered.configuration.t8Builder`). A mock written from its types' bodies
	/// reads so what a `@Sendable` closure uses, and the outcome that lacks the field has nothing to read.
	///
	/// A function nested in the one that reads the field, such as the `__safeDI_make_…` functions of a loop of `@Sendable`
	/// builders, uses the outer one's local, so a local lasts until its own function ends. A nested function handed places
	/// of its own (`__safeDI_entered:`) would read another field in the local's place, so the local stays there, and the
	/// line that binds it stays too, as does one whose local nothing uses: a read never leaves the text without standing
	/// where it is used.
	static func readingHandedFieldsInPlace(_ code: String) -> String {
		// A local that a function has bound to its read of a field.
		struct Binding {
			let local: String
			let read: String
			let line: String
			// The line's number in `code`, and where it stood in the output.
			let number: Int
			let position: Int
			var isReadInPlace = false
			var isUsedByName = false
		}
		// A function being read: the line that ends it, whether it is handed places of its own, and what it has bound.
		struct Function {
			let end: String
			let takesPlaces: Bool
			var bindings = [Binding]()
		}
		var output = [String]()
		var functions = [Function]()
		var bindingsKept = [Binding]()
		func endInnermostFunction() {
			bindingsKept += functions.removeLast().bindings.filter { $0.isUsedByName || !$0.isReadInPlace }
		}
		for (number, line) in code.components(separatedBy: "\n").enumerated() {
			if line == functions.last?.end {
				endInnermostFunction()
				output.append(line)
				continue
			}
			let words = line.trimmingCharacters(in: .whitespaces).components(separatedBy: " ")
			let isReadWhereNotLeftOut = words.dropFirst(3).starts(with: ["__safeDI_entered.isLeftOut", "?"]) && words.dropLast().last == ":"
			if !functions.isEmpty, words.count == 4 || isReadWhereNotLeftOut, words[0] == "let", words[1].hasPrefix("__safeDI_"), words[2] == "=", words[words.count - 1].hasPrefix("__safeDI_entered.configuration.") {
				functions[functions.count - 1].bindings.append(Binding(local: words[1], read: words[3...].joined(separator: " "), line: line, number: number, position: output.count))
				continue
			}
			if line.contains("func "), !line.hasSuffix("}") {
				functions.append(Function(end: "\(line.prefix(while: \.isWhitespace))}", takesPlaces: line.contains("__safeDI_entered:")))
			}
			var line = line
			var readsAnothersPlaces = false
			for functionIndex in functions.indices.reversed() {
				for bindingIndex in functions[functionIndex].bindings.indices.reversed() {
					let binding = functions[functionIndex].bindings[bindingIndex]
					let use = #"\b\#(binding.local)\b"#
					guard line.range(of: use, options: .regularExpression) != nil else { continue }
					if readsAnothersPlaces {
						functions[functionIndex].bindings[bindingIndex].isUsedByName = true
					} else {
						functions[functionIndex].bindings[bindingIndex].isReadInPlace = true
						line = line.replacingOccurrences(of: use, with: binding.read, options: .regularExpression)
					}
				}
				readsAnothersPlaces = readsAnothersPlaces || functions[functionIndex].takesPlaces
			}
			output.append(line)
		}
		while !functions.isEmpty {
			endInnermostFunction()
		}
		for kept in bindingsKept.sorted(by: { $0.number > $1.number }) {
			output.insert(kept.line, at: kept.position)
		}
		return output.joined(separator: "\n")
	}

	/// Whether every list that holds its movable elements in another order in the two outcomes is in label order in each
	/// outcome's own naming. A mock's own parameters are forwarded ones, received ones and the ones it cannot build, in that
	/// order, which their code does not tell apart: such a list is held to that within each stretch that holds the same
	/// elements in both outcomes.
	private func listsThatMovedAreInLabelOrder(_ lists: MovableLists, _ otherLists: MovableLists) -> Bool {
		guard Set(lists.namesByList.keys) == Set(otherLists.namesByList.keys) else { return false }
		return lists.namesByList.allSatisfy { list, listsOfNames in
			let otherListsOfNames = otherLists.namesByList[list, default: []]
			guard listsOfNames.count == otherListsOfNames.count else { return false }
			return zip(listsOfNames, otherListsOfNames).allSatisfy { names, otherNames in
				guard names != otherNames else { return true }
				guard names.count == otherNames.count else { return false }
				let stretches = list.kind == .mockParameters ? Self.stretchesHoldingTheSameElements(names, otherNames) : [names.indices]
				return stretches.allSatisfy { stretch in
					names[stretch] == otherNames[stretch] || (isInLabelOrder(names[stretch], renamed: false) && isInLabelOrder(otherNames[stretch], renamed: true))
				}
			}
		}
	}

	/// The shortest consecutive stretches of `names` and `otherNames` that each hold the same elements in both.
	private static func stretchesHoldingTheSameElements(_ names: [String], _ otherNames: [String]) -> [Range<Int>] {
		var stretches = [Range<Int>]()
		var start = 0
		for end in names.indices where Set(names[start...end]) == Set(otherNames[start...end]) {
			stretches.append(start..<(end + 1))
			start = end + 1
		}
		return stretches
	}

	/// Whether `names`, restored from the renaming when `renamed` is true, are in the order `Property.precedesInMockOrder`
	/// gives them in their own naming: by label, which a name given apart from another's with that label starts with up to
	/// its first underscore, and among those of one label and kind by the type the rest of the name spells.
	private func isInLabelOrder(_ names: ArraySlice<String>, renamed: Bool) -> Bool {
		zip(names, names.dropFirst()).allSatisfy { name, nextName in
			let spelled = renamed ? spellingInItsOwnNaming(name) : name
			let nextSpelled = renamed ? spellingInItsOwnNaming(nextName) : nextName
			let label = labelStarting(spelled)
			let nextLabel = labelStarting(nextSpelled)
			return label == nextLabel ? (kindOfName(name) != kindOfName(nextName) || spelled <= nextSpelled) : label < nextLabel
		}
	}

	private func spellingInItsOwnNaming(_ name: String) -> String {
		guard let renaming else { return name }
		return GraphFuzzerRenaming.typeNamePrefix(in: name).map { renaming.rename(name, typeNamePrefix: String(name[$0])) } ?? renaming.renamingLabel(name)
	}

	/// The fields of `fields` that a lazy cycle's back-edge explains `otherFields` not having. A field whose owner on the
	/// other side has its label or its type is the same field changed, since a back-edge takes every field of an owner
	/// that holds the configuration of a type.
	private static func droppedFields(of fields: Fields, absentFrom otherFields: Fields, under renaming: GraphFuzzerRenaming, typesReachingType: [String: Set<String>], typesNoFieldNames: Set<String>) -> Set<ConfigurationField> {
		Set(fields.values.flatMap(\.values).filter { field in
			let otherFieldsOfOwner = otherFields[field.owner, default: [:]]
			return otherFieldsOfOwner[field.label] == nil
				&& !otherFieldsOfOwner.values.contains { $0.type == field.type }
				&& closesCycle(field, in: otherFields)
				&& renaming.changesOrder(ofTypeNames: typesDecidingTheBackEdge(of: field, typesReachingType: typesReachingType).union(typesNoFieldNames))
		})
	}

	/// Whether `field`'s struct is reached from the struct it holds, through `fields`: the fields of the outcome that lacks
	/// `field`, where the search that found the back-edge reached its owner from its type. A field whose type is no
	/// configuration names no struct, so it closes no cycle.
	private static func closesCycle(_ field: ConfigurationField, in fields: Fields) -> Bool {
		var visitedTypes = Set<String>()
		var typesToVisit = [field.type]
		while let type = typesToVisit.popLast() {
			guard type != field.owner else { return true }
			guard visitedTypes.insert(type).inserted else { continue }
			typesToVisit += fields[type, default: [:]].values.map(\.type)
		}
		return false
	}

	/// The names of the concrete types a configuration shows can decide whether `field` is a back-edge: its owner's, its
	/// type's, and that of every type that reaches them, since a search enters a cycle by those. A search from any other type
	/// never reaches the cycle.
	private static func typesDecidingTheBackEdge(of field: ConfigurationField, typesReachingType: [String: Set<String>]) -> Set<String> {
		guard let owner = concreteTypeName(ofConfigurationNamed: field.owner), let child = concreteTypeName(ofConfigurationNamed: field.type) else { return [] }
		var types: Set = [owner, child]
		var typesToVisit = [owner, child]
		while let type = typesToVisit.popLast() {
			for reachingType in typesReachingType[type, default: []] where types.insert(reachingType).inserted {
				typesToVisit.append(reachingType)
			}
		}
		return types
	}

	/// For each concrete type, the types with a field that holds its configuration, in any of `outcomes`.
	private static func typesReachingEachType(through outcomes: [Fields]) -> [String: Set<String>] {
		var typesReachingType = [String: Set<String>]()
		for field in outcomes.flatMap(\.values).flatMap(\.values) {
			if let owner = concreteTypeName(ofConfigurationNamed: field.owner), let child = concreteTypeName(ofConfigurationNamed: field.type) {
				typesReachingType[child, default: []].insert(owner)
			}
		}
		return typesReachingType
	}

	/// The name of the concrete type a configuration struct named `name` configures, as `computeCycleEdges` reads it, or
	/// `nil` when `name` names no configuration struct.
	private static func concreteTypeName(ofConfigurationNamed name: String) -> String? {
		if let suffix = ["SafeDIMockConfiguration", "SafeDIOverrides"].first(where: { name.hasSuffix(".\($0)") }) {
			return String(name.dropLast(suffix.count + 1))
		} else if name.hasPrefix(moduleLevelConfigurationPrefix), name.hasSuffix(moduleLevelConfigurationSuffix) {
			let moduleAndType = String(name.dropFirst(moduleLevelConfigurationPrefix.count).dropLast(moduleLevelConfigurationSuffix.count))
			return GraphFuzzerRenaming.typeNamePrefix(in: moduleAndType).map { String(moduleAndType[$0.lowerBound...]) }
		} else {
			return nil
		}
	}

	private static let moduleLevelConfigurationPrefix = "__safeDI_"
	private static let moduleLevelConfigurationSuffix = "_MockConfiguration"

	private static func configurationFields(in generatedFiles: [String: String]) -> Fields {
		var fields = Fields()
		for fileName in generatedFiles.keys.sorted() where fileName.hasSuffix("+SafeDIMock.swift") || fileName.hasSuffix("SafeDIMockConfiguration.swift") {
			let file = Parser.parse(source: generatedFiles[fileName, default: ""])
			guard !file.hasError else { continue }
			let collector = ConfigurationFieldCollector(viewMode: .sourceAccurate)
			collector.walk(file)
			fields.merge(collector.fields) { first, second in first.merging(second) { field, _ in field } }
		}
		return fields
	}
}

/// The names of the functions of a file that take overrides, as `safeDIOverrides`.
private final class FunctionsTakingOverridesCollector: SyntaxVisitor {
	private(set) var names = Set<String>()

	override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
		if node.signature.parameterClause.parameters.contains(where: { ($0.secondName ?? $0.firstName).text == mockOverridesParameterName }) {
			names.insert(node.name.text)
		}
		return .visitChildren
	}
}

/// Whether `name` names a struct that holds the overrides of a mock's tree: a mock's `SafeDIOverrides`, a type's
/// `SafeDIMockConfiguration`, or a public mock's module-level configuration, spelled `__safeDI_<Module>_<Type>_MockConfiguration`.
private func isConfigurationStruct(named name: String) -> Bool {
	name == mockOverridesStructName || name == "SafeDIMockConfiguration" || name.hasSuffix("_MockConfiguration")
}

/// The name a field's type spells a configuration struct by: the extended type's, then the struct's, or the struct's own at
/// the top level.
private func configurationOwner(named name: String, extendedType: String?) -> String {
	extendedType.map { "\($0).\(name)" } ?? name
}

/// The label and type of `member` when it declares one field, or `nil` otherwise: a property a configuration stores, or
/// one that reads its field from the configuration's storage, as a property of the storage's class that holds it. The
/// property that holds the storage is no field.
private func storedField(of member: MemberBlockItemSyntax) -> (label: String, type: String)? {
	guard let variable = member.decl.as(VariableDeclSyntax.self),
	      variable.bindings.count == 1,
	      let binding = variable.bindings.first,
	      let identifier = binding.pattern.as(IdentifierPatternSyntax.self),
	      identifier.identifier.text != configurationStoragePropertyName,
	      let type = binding.typeAnnotation?.type.trimmedDescription
	else { return nil }
	return (identifier.identifier.text, type)
}

/// The name and value of `statement` when it binds one name.
private func binding(of statement: CodeBlockItemSyntax) -> (name: String, value: ExprSyntax)? {
	guard let variable = VariableDeclSyntax(statement.item),
	      variable.bindings.count == 1,
	      let binding = variable.bindings.first,
	      let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text,
	      let value = binding.initializer?.value
	else { return nil }
	return (name, value)
}

/// Whether `statement` copies a mock's parameter out of its overrides: `let <label>: <type> = safeDIOverrides.<label>`.
private func isBindingOfReceiveOverride(_ statement: CodeBlockItemSyntax) -> Bool {
	guard let (name, value) = binding(of: statement), let access = value.as(MemberAccessExprSyntax.self) else { return false }
	return access.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == mockOverridesParameterName && access.declName.baseName.text == name
}

/// `name` up to its first underscore: the label a name given apart from another's with the same label starts with.
private func labelStarting(_ name: String) -> String {
	String(name.prefix { $0 != "_" })
}

/// `name` without the type names it spells, which is what names of one label and kind have in common.
private func kindOfName(_ name: String) -> String {
	name.replacingOccurrences(of: "S[0-9]+_[A-Za-z]+[0-9]?", with: "", options: .regularExpression)
}

private let mockOverridesParameterName = "safeDIOverrides"
private let mockOverridesStructName = "SafeDIOverrides"
/// The property through which a configuration holds the class it keeps its fields in, and that class's name.
private let configurationStoragePropertyName = "__safeDI_storage"
private let configurationStorageTypeName = "__safeDI_Storage"

private final class ConfigurationFieldCollector: SyntaxVisitor {
	var fields = GraphFuzzerMockDifference.Fields()

	override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
		guard isConfigurationStruct(named: node.name.text) else { return .visitChildren }
		var extendedType: String?
		var ancestor = node.parent
		while let current = ancestor, extendedType == nil {
			extendedType = current.as(ExtensionDeclSyntax.self)?.extendedType.trimmedDescription
			ancestor = current.parent
		}
		let owner = configurationOwner(named: node.name.text, extendedType: extendedType)
		for member in node.memberBlock.members {
			guard let field = storedField(of: member) else { continue }
			fields[owner, default: [:]][field.label] = GraphFuzzerMockDifference.ConfigurationField(owner: owner, label: field.label, type: field.type)
		}
		return .skipChildren
	}
}

/// What the `mock` methods of a file show about the lists the generator sorts.
private final class MockMethodCollector: SyntaxVisitor {
	/// The labels of the fields of each `SafeDIOverrides` that override what its mock receives only if available: those
	/// the mock binds to a name of their own, which it does with no child of its tree.
	var overridesOfReceives = [String: Set<String>]()
	/// The types with a public mock, each of whose tiers sorts the parameters it takes as `T? = nil`.
	var typesWithPublicMock = Set<String>()

	/// Whether `declaration` is a tier of a mock: `mock()`, or the function only generated code calls, which a tier that
	/// takes a builder struct declares beside it with the same parameters (`__safeDI_mock` without the construction
	/// function's `safeDIBuilder` parameter).
	static func isMockMethod(_ declaration: FunctionDeclSyntax) -> Bool {
		switch declaration.name.text {
		case "mock":
			true
		case "__safeDI_mock":
			!declaration.signature.parameterClause.parameters.contains { $0.firstName.text == "safeDIBuilder" }
		default:
			false
		}
	}

	override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
		guard Self.isMockMethod(node) else { return .skipChildren }
		var extendedType: String?
		var ancestor = node.parent
		while let current = ancestor, extendedType == nil {
			extendedType = current.as(ExtensionDeclSyntax.self)?.extendedType.trimmedDescription
			ancestor = current.parent
		}
		if let extendedType, node.modifiers.contains(where: { $0.name.tokenKind == .keyword(.public) }) {
			typesWithPublicMock.insert(extendedType)
		}
		for statement in node.body?.statements ?? [] where isBindingOfReceiveOverride(statement) {
			if let name = binding(of: statement)?.name {
				overridesOfReceives[configurationOwner(named: mockOverridesStructName, extendedType: extendedType), default: []].insert(name)
			}
		}
		return .skipChildren
	}
}

/// The configuration a function is handed with the places entered, as a field's type spells it: the generic argument of
/// `type`, the type of its `__safeDI_entered` parameter in the plain or the `Sendable` form.
private func configurationHanded(byParameterOfType type: TypeSyntax) -> String? {
	guard let type = type.as(IdentifierTypeSyntax.self),
	      ["__safeDI_Entered", "__safeDI_SendableEntered"].contains(type.name.text),
	      let arguments = type.genericArgumentClause?.arguments,
	      arguments.count == 1
	else { return nil }
	return arguments.first?.argument.trimmedDescription
}

/// The functions of a file that take the places entered, with the configurations they are handed, and every call of a
/// function by name, which a mock laid out from node records calls its functions by.
private final class EnteredFunctionCollector: SyntaxVisitor {
	var configurationsByFunction = [String: Set<String>]()
	var calls = [FunctionCallExprSyntax]()
	/// The names referred to other than as what a call calls, as a function is when handed on to be called later.
	var namesReferredToUncalled = Set<String>()

	override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
		if let parameter = node.signature.parameterClause.parameters.first(where: { ($0.secondName ?? $0.firstName).text == "__safeDI_entered" }) {
			// A configuration no field can spell is no configuration to compare.
			configurationsByFunction[node.name.text, default: []].insert(configurationHanded(byParameterOfType: parameter.type) ?? parameter.type.trimmedDescription)
		}
		return .visitChildren
	}

	override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
		if node.calledExpression.is(DeclReferenceExprSyntax.self) {
			calls.append(node)
		}
		return .visitChildren
	}

	override func visit(_ node: DeclReferenceExprSyntax) -> SyntaxVisitorContinueKind {
		if node.parent?.as(FunctionCallExprSyntax.self)?.calledExpression.id != node.id {
			namesReferredToUncalled.insert(node.baseName.text)
		}
		return .visitChildren
	}
}

/// The names of each list's movable elements, in the order a file holds them, by what the list is.
private final class MovableLists {
	struct List: Hashable {
		enum Kind: Hashable, CaseIterable {
			case mockParameters
			case parameters
			case members
			case statements
			case lazilyInstantiatedWrappers
			case argumentsOfNarrowerTier
		}

		let extendedType: String?
		let configurationOwner: String?
		let kind: Kind
	}

	var namesByList = [List: [[String]]]()
}

/// Renders a file as source text, with its lists of parameters, members and statements normalized so that dropping or
/// moving an element leaves no trace of whitespace or commas, and the elements a known reason reorders or removes
/// sorted or gone. The text stays valid source, which `GraphFuzzerExtensionOrder` reads.
private struct Rendering {
	struct Scope {
		var extendedType: String?
		/// The configuration struct the node is in.
		var configurationOwner: String?
		var isInFunctionBody = false
		/// Whether the node is in a mock method or a configuration struct's initializer, directly and not in a function nested in it.
		var isMockMethod = false
		/// Whether the mock method is a tier of a public mock, and the labels of the parameters it takes as `T? = nil`.
		var isPublicMockMethod = false
		var optionalParametersOfPublicMock = Set<String>()
		var isConfigurationInitializer = false
		/// The names of the builder functions the node is in, outermost first, each with the construction it builds by
		/// (`Self.construction(builtBy:)`).
		var enclosingBuilderFunctions = [(name: String, returnType: String?, construction: String?)]()
	}

	let fields: GraphFuzzerMockDifference.Fields
	let droppedFields: Set<GraphFuzzerMockDifference.ConfigurationField>
	let mockMethods: MockMethodCollector
	let sortsParametersAndFields: Bool
	/// Whether elements of one label may have moved: a mock orders those by type, which a renaming that changes the
	/// order of type names reorders.
	let breaksLabelTiesByText: Bool
	let movableLists: MovableLists
	/// Whether the other outcome's file leaves a place out (`leavesPlacesOut(_:)`), which decides how it enters the
	/// place of a field this file has and it lacks.
	let otherFileLeavesPlacesOut: Bool
	/// The functions of a mock laid out from node records that no configuration able to set an override reaches once
	/// each dropped field reads as a new configuration, and that a dropped field reaches in this outcome or the other
	/// (`functionsEnteredOnlyWithNewConfigurations(in:)`).
	var functionsEnteredOnlyWithNewConfigurations = Set<String>()
	/// Whether an override read only where the places entered are not left out reads as the override itself, which it is
	/// beside a file that leaves no place out (`overrideReadWhereNotLeftOut(_:)`).
	var readsOverridesOfPlacesLeftOut = false
	/// The builder functions of a mock laid out as sibling functions, each taking its node's configuration as
	/// `safeDIOverrides`, that every call hands a dropped field (`functionsHandedOnlyDroppedFields(in:)`): the other outcome,
	/// with no such field, declares the function without the parameter and builds the node with no override.
	var functionsHandedOnlyDroppedFields = Set<String>()
	/// The functions of the other outcome's file that take a configuration as their overrides. A mock written from its
	/// types' bodies hands such a function a new configuration where the calling type's configuration has no field for it.
	var functionsTakingOverridesInOtherFile = Set<String>()
	/// The configuration that each function of the other outcome's file is handed with the places entered, where those are
	/// all it takes. Such a function that this file declares in `functionsHandedOnlyDroppedFields` is one both outcomes
	/// share between a mock's two ways into a lazy cycle: with no field for it, the other outcome hands it the places
	/// entered left out, with a new configuration, and reads its builder where they are not left out
	/// (`configurationHandedWithPlacesInOtherFile(_:)`).
	var configurationsOfFunctionsTakingOnlyEnteredPlacesInOtherFile = [String: String]()

	/// The configuration the other outcome hands `function` with the places entered, where this one hands it a dropped field
	/// as its overrides, or `nil` where the other outcome declares it otherwise.
	private func configurationHandedWithPlacesInOtherFile(_ function: String?) -> String? {
		guard let function, functionsHandedOnlyDroppedFields.contains(function) else { return nil }
		return configurationsOfFunctionsTakingOnlyEnteredPlacesInOtherFile[function]
	}

	func text(of node: Syntax, in outerScope: Scope) -> String {
		let scope = innerScope(of: node, in: outerScope)
		if let token = node.as(TokenSyntax.self) {
			return token.description
		} else if let clause = node.as(FunctionParameterClauseSyntax.self), let function = clause.parent?.parent?.as(FunctionDeclSyntax.self), let configuration = configurationHandedWithPlacesInOtherFile(function.name.text) {
			return "\(clause.leftParen.leadingTrivia)(\(Self.enteredPlacesParameterName): \(Self.enteredTypeName)<\(configuration)>)\(clause.rightParen.trailingTrivia)"
		} else if let clause = node.as(FunctionParameterClauseSyntax.self), let function = clause.parent?.parent?.as(FunctionDeclSyntax.self), functionsHandedOnlyDroppedFields.contains(function.name.text) {
			// The other outcome hands the function no configuration.
			return "\(clause.leftParen.leadingTrivia)()\(clause.rightParen.trailingTrivia)"
		} else if let call = node.as(FunctionCallExprSyntax.self), let function = Self.functionCalledAlone(byClosureOf: call), functionsHandedOnlyDroppedFields.contains(function), configurationHandedWithPlacesInOtherFile(function) == nil {
			// With no configuration to hand, the other outcome passes the function itself to the wrapper.
			return "\(call.leadingTrivia)\(text(of: Syntax(call.calledExpression), in: scope).trimmingCharacters(in: .whitespacesAndNewlines))(\(function))\(call.trailingTrivia)"
		} else if let clause = node.as(FunctionParameterClauseSyntax.self), scope.isMockMethod || scope.isConfigurationInitializer {
			return "\(clause.leftParen.leadingTrivia)(\(parametersText(of: clause.parameters, in: scope)))\(clause.rightParen.trailingTrivia)"
		} else if let list = node.as(MemberBlockItemListSyntax.self), scope.configurationOwner != nil {
			return membersText(of: list, in: scope)
		} else if let list = node.as(CodeBlockItemListSyntax.self), scope.isInFunctionBody {
			return statementsText(of: list, in: scope)
		} else if let call = node.as(FunctionCallExprSyntax.self), scope.isInFunctionBody, let entry = leftOutEntryOfDroppedField(call) {
			// The other outcome has no field to hand, so its call enters the place left out with a new configuration of the
			// field's type.
			let enteredPlaces = otherFileLeavesPlacesOut ? "\(entry.places).\(Self.leavingOutMemberName)" : entry.places
			let trailingArgument = entry.entersFieldFirst ? ", \(Self.ownFieldLeftOutArgumentLabel): true" : entry.entersNearestOfType ? ", \(Self.nearestOfTypeArgumentLabel): true" : ""
			return "\(call.leadingTrivia)\(enteredPlaces).\(entry.entersFieldFirst ? Self.enteringFieldFirstFunctionName : Self.enteringFunctionName)(\(entry.slot), \(entry.field.type)()\(trailingArgument)\(Self.sharedWalkKeyText(of: call, handingFieldOf: entry.field.type)))\(call.trailingTrivia)"
		} else if let call = node.as(FunctionCallExprSyntax.self), scope.isInFunctionBody, let (places, field) = droppedFieldPassedOn(by: call) {
			// The other outcome has no field to hand a function that enters its own place, so it passes the places left out.
			return "\(call.leadingTrivia)\(places).\(Self.leavingOutMemberName).\(Self.passingFunctionName)(\(field.type)())\(call.trailingTrivia)"
		} else if let list = node.as(LabeledExprListSyntax.self), scope.isInFunctionBody {
			return argumentsText(of: list, in: scope)
		} else if let expression = node.as(IfExprSyntax.self), !droppedFields.isEmpty, let rest = Self.restOfLeftOutAlternative(expression) {
			// Which places the configurations leave out follows type names, so the other outcome may build the node with no
			// first alternative for a place left out.
			return expression.leadingTrivia.description + String(text(of: Syntax(rest), in: scope).drop(while: \.isWhitespace)) + expression.trailingTrivia.description
		} else if let expression = node.as(SequenceExprSyntax.self), readsOverridesOfPlacesLeftOut, !otherFileLeavesPlacesOut, let read = Self.overrideReadWhereNotLeftOut(expression) {
			// A place left out reads no override of the children it builds in place, and which places the configurations
			// leave out follows type names, so the other outcome may read the override with no place left out.
			// The read is the sequence's last element, so it carries the sequence's trailing trivia.
			return expression.leadingTrivia.description + String(text(of: Syntax(read), in: scope).drop(while: \.isWhitespace))
		} else if let expression = node.as(IfExprSyntax.self), let elseStatements = elseStatementsOfDroppedOverride(expression, in: scope) ?? elseStatementsOfOverrideNoConfigurationReaches(expression) {
			return expression.leadingTrivia.description + statementsText(of: elseStatements, in: scope) + expression.trailingTrivia.description
		} else if let conditions = node.as(ConditionElementListSyntax.self), readsOverridesOfPlacesLeftOut, !otherFileLeavesPlacesOut, let expression = conditions.parent?.as(IfExprSyntax.self), let binding = Self.bindingWhereNotLeftOut(of: expression) {
			// Which places the configurations leave out follows type names, so the other outcome may read the override with no
			// place left out.
			return text(of: Syntax(binding), in: scope)
		} else {
			return node.children(viewMode: .sourceAccurate).map { text(of: $0, in: scope) }.joined()
		}
	}

	/// `outerScope`, narrowed by `node` when `node` is a declaration that opens a scope.
	private func innerScope(of node: Syntax, in outerScope: Scope) -> Scope {
		var scope = outerScope
		if let declaration = node.as(ExtensionDeclSyntax.self) {
			scope.extendedType = declaration.extendedType.trimmedDescription
		} else if let declaration = node.as(StructDeclSyntax.self) {
			scope.configurationOwner = isConfigurationStruct(named: declaration.name.text) ? configurationOwner(named: declaration.name.text, extendedType: scope.extendedType) : nil
		} else if let declaration = node.as(FunctionDeclSyntax.self) {
			scope.isMockMethod = !scope.isInFunctionBody && MockMethodCollector.isMockMethod(declaration)
			scope.isPublicMockMethod = scope.isMockMethod && scope.extendedType.map(mockMethods.typesWithPublicMock.contains) == true
			scope.optionalParametersOfPublicMock = scope.isPublicMockMethod ? Set(declaration.signature.parameterClause.parameters.filter { $0.defaultValue?.value.is(NilLiteralExprSyntax.self) == true }.map { ($0.secondName ?? $0.firstName).text }) : []
			scope.isConfigurationInitializer = false
			if scope.isInFunctionBody, declaration.name.text.hasPrefix(Self.builderFunctionPrefix) {
				scope.enclosingBuilderFunctions.append((name: declaration.name.text, returnType: declaration.signature.returnClause?.type.trimmedDescription, construction: Self.construction(builtBy: declaration)))
			}
			scope.isInFunctionBody = true
		} else if node.is(InitializerDeclSyntax.self) {
			scope.isConfigurationInitializer = scope.configurationOwner != nil
			scope.isMockMethod = false
			scope.isInFunctionBody = true
		}
		return scope
	}

	/// An element of a list, in the place it holds.
	private struct Place {
		let text: String
		/// The name the generator sorts the element by and the list it sorts it in, or `nil` when the element keeps its
		/// place whatever the labels.
		let sortedAs: (name: String, kind: MovableLists.List.Kind)?
	}

	/// `places`, the ones the generator sorts by label in order of those labels, list by list, when this rendering sorts,
	/// joined.
	private func joined(_ places: [Place], separator: String, in scope: Scope) -> String {
		var texts = places.map(\.text)
		for kind in MovableLists.List.Kind.allCases {
			let indices = places.indices.filter { places[$0].sortedAs?.kind == kind }
			guard !indices.isEmpty else { continue }
			let movable = indices.map { (text: places[$0].text, name: places[$0].sortedAs?.name ?? "") }
			movableLists.namesByList[MovableLists.List(extendedType: scope.extendedType, configurationOwner: scope.configurationOwner, kind: kind), default: []].append(movable.map(\.name))
			if sortsParametersAndFields {
				for (index, text) in zip(indices, textsInLabelOrder(movable)) {
					texts[index] = text
				}
			}
		}
		return texts.joined(separator: separator)
	}

	/// The texts of `movable` by label. Among those of one label, kinds stay in the order they come in, and elements of one
	/// kind are in order of their text when the renaming can have reordered them.
	private func textsInLabelOrder(_ movable: [(text: String, name: String)]) -> [String] {
		var rankOfKind = [String: Int]()
		for element in movable where rankOfKind[kindOfName(element.name)] == nil {
			rankOfKind[kindOfName(element.name)] = rankOfKind.count
		}
		return movable.enumerated().sorted { first, second in
			let firstLabel = labelStarting(first.element.name)
			let secondLabel = labelStarting(second.element.name)
			let firstRank = rankOfKind[kindOfName(first.element.name), default: 0]
			let secondRank = rankOfKind[kindOfName(second.element.name), default: 0]
			if firstLabel != secondLabel {
				return firstLabel < secondLabel
			} else if firstRank != secondRank {
				return firstRank < secondRank
			} else if breaksLabelTiesByText, first.element.text != second.element.text {
				return first.element.text < second.element.text
			} else {
				return first.offset < second.offset
			}
		}.map(\.element.text)
	}

	private func elementText(of node: some SyntaxProtocol, in scope: Scope, omittingTrailingComma trailingComma: TokenSyntax? = nil) -> String {
		node.children(viewMode: .sourceAccurate)
			.filter { $0.id != trailingComma?.id }
			.map { text(of: $0, in: scope) }
			.joined()
			.trimmingCharacters(in: .whitespacesAndNewlines)
	}

	private func parametersText(of list: FunctionParameterListSyntax, in scope: Scope) -> String {
		joined(list.filter { !isDroppedField(labeled: $0.firstName.text, in: scope) }.map {
			Place(text: elementText(of: $0, in: scope, omittingTrailingComma: $0.trailingComma), sortedAs: nameSortedBy(parameter: $0, in: scope).map { name in (name, scope.isMockMethod && !scope.isPublicMockMethod ? .mockParameters : .parameters) })
		}, separator: ", ", in: scope)
	}

	/// The name `parameter` is sorted by. A configuration's initializer sorts only the overrides of what its mock receives.
	/// A public mock sorts the parameters it takes as `T? = nil`. Any other mock sorts its required parameters, and neither
	/// mock sorts its overrides, which come last.
	private func nameSortedBy(parameter: FunctionParameterSyntax, in scope: Scope) -> String? {
		let name = (parameter.secondName ?? parameter.firstName).text
		if scope.isConfigurationInitializer {
			return isOverrideOfReceive(labeled: name, in: scope) ? name : nil
		} else if name == mockOverridesParameterName {
			return nil
		} else if scope.isPublicMockMethod {
			return parameter.defaultValue?.value.is(NilLiteralExprSyntax.self) == true ? name : nil
		} else {
			return parameter.defaultValue == nil ? name : nil
		}
	}

	private func membersText(of list: MemberBlockItemListSyntax, in scope: Scope) -> String {
		joined(list.compactMap { member in
			let field = storedField(of: member)
			if let field, isDroppedField(labeled: field.label, in: scope) {
				return nil
			} else {
				return Place(text: elementText(of: member, in: scope), sortedAs: field.flatMap { isOverrideOfReceive(labeled: $0.label, in: scope) ? ($0.label, .members) : nil })
			}
		}, separator: "\n", in: scope)
	}

	private func statementsText(of list: CodeBlockItemListSyntax, in scope: Scope) -> String {
		joined(list.compactMap { statement in
			let assignedField = assignedFieldLabel(of: statement, in: scope)
			if let assignedField, isDroppedField(labeled: assignedField, in: scope) {
				return nil
			} else if isBindingOfDroppedOverride(statement, in: scope) {
				return nil
			} else {
				return Place(text: elementText(of: statement, in: scope), sortedAs: sortedAs(statement: statement, assigningField: assignedField, in: scope))
			}
		}, separator: "\n", in: scope)
	}

	/// How `statement` is sorted, when it assigns or copies the override of what a mock receives, or wraps the instance of a
	/// lazily instantiated dependency the mock is passed: the mock sorts both by label, each list on its own.
	private func sortedAs(statement: CodeBlockItemSyntax, assigningField assignedField: String?, in scope: Scope) -> (name: String, kind: MovableLists.List.Kind)? {
		if let assignedField {
			isOverrideOfReceive(labeled: assignedField, in: scope) ? (assignedField, .statements) : nil
		} else if scope.isMockMethod, let (name, value) = binding(of: statement) {
			if isBindingOfReceiveOverride(statement) {
				(name, .statements)
			} else if name.hasSuffix(Self.lazilyInstantiatedWrapperSuffix) || name.hasSuffix(Self.sendableLazilyInstantiatedWrapperSuffix), value.trimmedDescription.contains("LazilyInstantiated<") {
				(name, .lazilyInstantiatedWrappers)
			} else {
				nil
			}
		} else {
			nil
		}
	}

	private func isOverrideOfReceive(labeled label: String, in scope: Scope) -> Bool {
		scope.configurationOwner.map { mockMethods.overridesOfReceives[$0, default: []].contains(label) } ?? false
	}

	/// The arguments of a call, without those a default-valued parameter's override passes through a dropped field: the
	/// other outcome, which has no field to read, leaves the parameter its default. A public mock's builder passed along
	/// the other outcome passes as `nil`.
	private func argumentsText(of list: LabeledExprListSyntax, in scope: Scope) -> String {
		joined(list.compactMap { argument -> Place? in
			if let configuration = configurationHandedWithPlacesInOtherFile(list.parent?.as(FunctionCallExprSyntax.self)?.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text), argument.label?.text == mockOverridesParameterName {
				// The dropped field the function is handed, where the other outcome hands the places left out.
				Place(text: "\(Self.enteredPlacesParameterName): \(Self.enteredPlacesParameterName).\(Self.leavingOutMemberName).\(Self.passingFunctionName)(\(configuration)())", sortedAs: nil)
			} else if let label = argument.label?.text, let read = argument.expression.as(MemberAccessExprSyntax.self), read.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == mockOverridesParameterName, configurationHandedWithPlacesInOtherFile(Self.nameOfFunction(around: Syntax(list))) != nil {
				// A field of the dropped configuration the function is handed, which the other outcome reads of the
				// configuration handed with the places, the builder only where they are not left out.
				Place(text: "\(label): \(label == Self.overrideBuilderName ? "\(Self.enteredPlacesParameterName).\(Self.isLeftOutMemberName) ? nil : " : "")\(Self.enteredPlacesParameterName).\(Self.enteredConfigurationMemberName).\(read.declName.baseName.text)", sortedAs: nil)
			} else if let call = list.parent?.as(FunctionCallExprSyntax.self), let function = call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text, functionsHandedOnlyDroppedFields.contains(function), argument.label?.text == mockOverridesParameterName {
				// The dropped field the function is handed, which the other outcome lacks.
				nil
			} else if let call = list.parent?.as(FunctionCallExprSyntax.self), let function = call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text, functionsTakingOverridesInOtherFile.contains(function), let label = argument.label?.text, label == mockOverridesParameterName, let field = droppedFieldOfOverrides(readBy: argument.expression) {
				// The other outcome's configuration has no such field, so it hands the function a new configuration.
				Place(text: "\(label): \(field.type)()", sortedAs: nil)
			} else if let label = argument.label?.text, let read = argument.expression.as(MemberAccessExprSyntax.self), read.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == mockOverridesParameterName, let function = Self.nameOfFunction(around: Syntax(list)), functionsHandedOnlyDroppedFields.contains(function) {
				// A field of the dropped configuration the function is handed: the other outcome builds the node with no
				// override, so its builder is `nil` and any other field's parameter keeps its default.
				label == Self.overrideBuilderName && read.declName.baseName.text == Self.overrideBuilderName ? Place(text: "\(label): nil", sortedAs: nil) : nil
			} else if scope.isConfigurationInitializer, isStorageInitialization(list), let label = argument.label?.text, isDroppedField(labeled: label, in: scope) {
				// The other outcome's configuration has no such field, so its initializer hands the storage none.
				nil
			} else if let label = argument.label?.text,
			          let read = droppedRead(of: overridesRead(by: argument.expression), byNodeAt: Syntax(argument), in: scope),
			          read.endsIn(label == mockOverridesParameterName ? nil : label)
			{
				label == Self.overrideBuilderName ? Place(text: "\(label): nil", sortedAs: nil) : nil
			} else if let label = argument.label?.text, readsDefaultOfNewConfiguration(argument.expression, labeled: label, in: list) {
				// No configuration that could set an override reaches the function, so the other outcome, which has no field
				// through which one could, leaves the parameter its default, which the new configuration's field holds. A
				// public mock's construction function takes the override itself, which a new configuration holds as `nil`,
				// and the other outcome passes `nil`.
				label == Self.overrideBuilderName ? Place(text: "\(label): nil", sortedAs: nil) : nil
			} else if let label = argument.label?.text, label == mockOverridesParameterName, readsOverrideOfLeafFromNewConfiguration(argument.expression, in: list) {
				// A leaf's function takes its override as its overrides, which a new configuration holds as `nil`, and the
				// other outcome, with no configuration to read it from, passes `nil`.
				Place(text: "\(label): nil", sortedAs: nil)
			} else if argument.label == nil, handsConfigurationToEnteredPlaces(list), let field = droppedFieldOfHandedConfiguration(readBy: argument.expression) {
				// The other outcome's configuration has no such field, so its function hands the places a new configuration
				// of the field's type.
				Place(text: "\(field.type)()", sortedAs: nil)
			} else if argument.label == nil, handsConfigurationToEnteredPlaces(list), let type = typeOfFieldOfNewConfiguration(readBy: argument.expression) {
				// No configuration that could set an override reaches the function, so the field it hands on is a new
				// configuration of the field's type, which the other outcome hands outright.
				Place(text: "\(type)()", sortedAs: nil)
			} else {
				Place(text: elementText(of: argument, in: scope, omittingTrailingComma: argument.trailingComma), sortedAs: nameSortedBy(argument: argument, of: list, in: scope).map { ($0, .argumentsOfNarrowerTier) })
			}
		}, separator: ", ", in: scope)
	}

	/// The label `argument` is sorted by, when a wider tier of a public mock passes it to the narrowest tier, which sorts
	/// the parameters it takes as `T? = nil`: those of the wider tier, and those it passes `nil` for lacking them.
	private func nameSortedBy(argument: LabeledExprSyntax, of list: LabeledExprListSyntax, in scope: Scope) -> String? {
		guard scope.isPublicMockMethod,
		      let label = argument.label?.text,
		      let call = list.parent?.as(FunctionCallExprSyntax.self),
		      let callee = call.calledExpression.as(MemberAccessExprSyntax.self),
		      ["mock", "__safeDI_mock"].contains(callee.declName.baseName.text),
		      callee.base?.trimmedDescription == scope.extendedType
		else { return nil }
		return scope.optionalParametersOfPublicMock.contains(label) || argument.expression.is(NilLiteralExprSyntax.self) ? label : nil
	}

	/// Whether `expression`, passed as the argument labeled `label` in `list`, reads the default-valued field of that label
	/// from the configuration handed to a function of a mock laid out from node records that is handed only new
	/// configurations once each dropped field reads as one (`functionsEnteredOnlyWithNewConfigurations`):
	/// `__safeDI_entered.configuration.<label>`, or `…<label>()` where the field is a `@Sendable` autoclosure. The other
	/// outcome builds that function's node with no configuration to read, so its construction leaves the parameter its
	/// default, and a new configuration's field holds the same default, since the generator passes a field the node's
	/// construction would leave out only where a hand-written mock declares its own default for it
	/// (`MockLowering.OneWayConstruction`), which the other outcome then passes too.
	private func readsDefaultOfNewConfiguration(_ expression: ExprSyntax, labeled label: String, in list: LabeledExprListSyntax) -> Bool {
		guard let call = list.parent?.as(FunctionCallExprSyntax.self), !isBuilderCall(call) else { return false }
		let read: MemberAccessExprSyntax? = if let readCall = expression.as(FunctionCallExprSyntax.self), readCall.arguments.isEmpty, readCall.trailingClosure == nil {
			readCall.calledExpression.as(MemberAccessExprSyntax.self)
		} else {
			expression.as(MemberAccessExprSyntax.self)
		}
		guard let read, read.declName.baseName.text == label, Self.isHandedConfiguration(read.base) else { return false }
		var ancestor = Syntax(list).parent
		while let current = ancestor, !current.is(FunctionDeclSyntax.self) {
			ancestor = current.parent
		}
		guard let function = ancestor?.as(FunctionDeclSyntax.self) else { return false }
		return functionsEnteredOnlyWithNewConfigurations.contains(function.name.text)
	}

	/// Whether `expression` is `__safeDI_entered.configuration.<label>`, a leaf's override handed to the function that
	/// builds the leaf, in a function handed only new configurations (`functionsEnteredOnlyWithNewConfigurations`), as
	/// `readsDefaultOfNewConfiguration(_:labeled:in:)` reads a default.
	private func readsOverrideOfLeafFromNewConfiguration(_ expression: ExprSyntax, in list: LabeledExprListSyntax) -> Bool {
		guard let call = list.parent?.as(FunctionCallExprSyntax.self), !isBuilderCall(call),
		      let read = expression.as(MemberAccessExprSyntax.self), Self.isHandedConfiguration(read.base)
		else { return false }
		var ancestor = Syntax(list).parent
		while let current = ancestor, !current.is(FunctionDeclSyntax.self) {
			ancestor = current.parent
		}
		guard let function = ancestor?.as(FunctionDeclSyntax.self) else { return false }
		return functionsEnteredOnlyWithNewConfigurations.contains(function.name.text)
	}

	/// The type of the field `expression` reads, when it is `__safeDI_entered.configuration.<label>` in a function handed
	/// only new configurations (`functionsEnteredOnlyWithNewConfigurations`): a new configuration's field of a child's
	/// configuration is a new configuration of that type, as `readsDefaultOfNewConfiguration(_:labeled:in:)` reads a default.
	private func typeOfFieldOfNewConfiguration(readBy expression: ExprSyntax) -> String? {
		guard let read = expression.as(MemberAccessExprSyntax.self), Self.isHandedConfiguration(read.base),
		      let function = Self.nameOfFunction(around: Syntax(expression)), functionsEnteredOnlyWithNewConfigurations.contains(function),
		      let owner = configurationHandedToFunction(around: Syntax(expression)),
		      let field = fields[owner]?[read.declName.baseName.text]
		else { return nil }
		return field.type
	}

	/// Whether `list` is the arguments of the call that creates a configuration's storage, one for each of its fields.
	private func isStorageInitialization(_ list: LabeledExprListSyntax) -> Bool {
		list.parent?.as(FunctionCallExprSyntax.self)?.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text == configurationStorageTypeName
	}

	/// Whether `list` is the arguments of a call that enters a place by name with the configuration it hands on, in a
	/// mock laid out from node records: `__safeDI_entered.entering(…)`.
	private func handsConfigurationToEnteredPlaces(_ list: LabeledExprListSyntax) -> Bool {
		guard let callee = list.parent?.as(FunctionCallExprSyntax.self)?.calledExpression.as(MemberAccessExprSyntax.self) else { return false }
		return Self.nameOfEnteredPlaces(callee.base) != nil && Self.isEnteringFunctionName(callee.declName.baseName.text)
	}

	/// The dropped field `expression` reads, when it is `__safeDI_entered.configuration.<label>` in a function that is
	/// handed the places entered with the configuration that holds the field: a function of a mock laid out from node
	/// records is handed its configuration so, and reads a child's as a field of it.
	private func droppedFieldOfHandedConfiguration(readBy expression: ExprSyntax) -> GraphFuzzerMockDifference.ConfigurationField? {
		guard let read = expression.as(MemberAccessExprSyntax.self),
		      let configuration = read.base?.as(MemberAccessExprSyntax.self),
		      configuration.declName.baseName.text == Self.enteredConfigurationMemberName,
		      configuration.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == Self.enteredPlacesParameterName,
		      let owner = configurationHandedToFunction(around: Syntax(expression)),
		      let field = fields[owner]?[read.declName.baseName.text],
		      droppedFields.contains(field)
		else { return nil }
		return field
	}

	/// The slot and the dropped field of `call`, when it enters a place by name with a dropped field
	/// (`__safeDI_entered.entering(<slot>, <read>[, nearestOfType: true])`): the field the handed configuration holds
	/// (`__safeDI_entered.configuration.<label>`), in a mock that may leave a place out read only where the places entered
	/// are not left out (`__safeDI_entered.isLeftOut ? C() : __safeDI_entered.configuration.<label>`), or a field of the
	/// configuration a function that takes no places entered is handed as its overrides (`safeDIOverrides.<label>`). The
	/// other outcome, whose configuration has no such field, hands a new configuration of the field's type, and where its
	/// mock may leave a place out enters the place left out (`__safeDI_entered.leavingOut.entering(<slot>, C())`), as its
	/// edge is one the configurations leave out. A place entered by a function that reads its field first
	/// (`__safeDI_entered.enteringFieldFirst(<slot>, <read>)`) is entered alike in the other outcome, which says its own
	/// field is left out (`__safeDI_entered[.leavingOut].enteringFieldFirst(<slot>, C(), ownFieldLeftOut: true)`). Both
	/// outcomes hand such a call the same number of the walk key its slot shares (`sharedWalkKey: <number>`), which the
	/// configurations' fields do not decide, so they are read past and kept (`argumentsBeforeSharedWalkKey(of:)`).
	func leftOutEntryOfDroppedField(_ call: FunctionCallExprSyntax) -> (places: String, slot: String, field: GraphFuzzerMockDifference.ConfigurationField, entersNearestOfType: Bool, entersFieldFirst: Bool)? {
		let arguments = Self.argumentsBeforeSharedWalkKey(of: call)
		guard let callee = call.calledExpression.as(MemberAccessExprSyntax.self) else { return nil }
		let entersFieldFirst = callee.declName.baseName.text == Self.enteringFieldFirstFunctionName
		// A call may also enter the nearest place of its type, `nearestOfType: true`, which both outcomes pass.
		let entersNearestOfType = !entersFieldFirst && arguments.count == 3 && arguments[2].label?.text == Self.nearestOfTypeArgumentLabel && arguments[2].expression.trimmedDescription == "true"
		guard let places = Self.nameOfEnteredPlaces(callee.base),
		      Self.isEnteringFunctionName(callee.declName.baseName.text),
		      call.trailingClosure == nil,
		      arguments.count == 2 || entersNearestOfType,
		      arguments[0].label == nil,
		      arguments[1].label == nil,
		      let field = droppedFieldHandedWhereNotLeftOut(by: arguments[1].expression)
		else { return nil }
		return (places, arguments[0].expression.trimmedDescription, field, entersNearestOfType, entersFieldFirst)
	}

	/// Whether a mock method of `file` may leave a place out (`mayLeavePlacesOut(around:)`). Which edge of a lazy cycle the
	/// configurations leave out follows type names, so under a renaming one outcome's mock may leave a place out where the
	/// other's leaves none, and the outcome that lacks a field enters its place left out exactly where its own mock leaves
	/// places out.
	static func leavesPlacesOut(_ file: SourceFileSyntax) -> Bool {
		file.tokens(viewMode: .sourceAccurate).contains { token in
			guard token.tokenKind == .identifier(isLeftOutMemberName) || token.tokenKind == .identifier(leavingOutMemberName) else { return false }
			return mayLeavePlacesOut(around: Syntax(token))
		}
	}

	/// Whether the mock method around `position` may leave a place out: its own places entered declare `leavingOut`
	/// (`MockEnteredPlacesDeclaration`, the `@Sendable` form a mock declares in its body), or, where the mock enters its
	/// places with the module's one declaration at file scope, which declares `leavingOut` when any mock of the module
	/// may leave a place out, the mock itself reads whether a place is left out or enters one left out. A mock that leaves
	/// none out enters every place with `entering`.
	private static func mayLeavePlacesOut(around position: Syntax) -> Bool {
		var outermostFunction: FunctionDeclSyntax?
		var ancestor = position.parent
		while let current = ancestor {
			if let function = current.as(FunctionDeclSyntax.self) {
				outermostFunction = function
			}
			ancestor = current.parent
		}
		guard let body = outermostFunction?.body else {
			return false
		}
		let declaresLeavingOut = body.statements.contains { item in
			item.item.as(StructDeclSyntax.self).map { declaration in
				declaration.name.text == enteredTypeName && declaration.memberBlock.members.contains { member in
					member.decl.as(VariableDeclSyntax.self)?.bindings.contains { $0.pattern.trimmedDescription == leavingOutMemberName } ?? false
				}
			} ?? false
		}
		return declaresLeavingOut || body.tokens(viewMode: .sourceAccurate).contains { token in
			guard token.tokenKind == .identifier(isLeftOutMemberName) || token.tokenKind == .identifier(leavingOutMemberName),
			      let access = token.parent?.parent?.as(MemberAccessExprSyntax.self)
			else {
				return false
			}
			return access.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == enteredPlacesParameterName
		}
	}

	/// The dropped field `expression` hands a place entered by name, as `leftOutEntryOfDroppedField(_:)` describes.
	private func droppedFieldHandedWhereNotLeftOut(by expression: ExprSyntax) -> GraphFuzzerMockDifference.ConfigurationField? {
		// The parser leaves a ternary unfolded: its condition, the `? then :`, and its else expression in sequence.
		if let sequence = expression.as(SequenceExprSyntax.self) {
			let elements = Array(sequence.elements)
			guard elements.count == 3,
			      let condition = elements[0].as(MemberAccessExprSyntax.self),
			      let choice = elements[1].as(UnresolvedTernaryExprSyntax.self),
			      condition.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == Self.enteredPlacesParameterName,
			      condition.declName.baseName.text == Self.isLeftOutMemberName,
			      let new = choice.thenExpression.as(FunctionCallExprSyntax.self), new.arguments.isEmpty, new.trailingClosure == nil,
			      let field = droppedFieldOfHandedConfiguration(readBy: elements[2]),
			      new.calledExpression.trimmedDescription == field.type
			else { return nil }
			return field
		} else if let field = droppedFieldOfHandedConfiguration(readBy: expression) {
			// Where the places entered are never left out, the field itself.
			return field
		} else {
			return droppedFieldOfOverrides(readBy: expression)
		}
	}

	/// The dropped field `expression` reads, when it is `safeDIOverrides.<label>` in a function that takes the configuration
	/// that holds the field as its overrides, and no places entered.
	private func droppedFieldOfOverrides(readBy expression: ExprSyntax) -> GraphFuzzerMockDifference.ConfigurationField? {
		guard let read = expression.as(MemberAccessExprSyntax.self),
		      read.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == mockOverridesParameterName,
		      let owner = overridesParameterType(ofFunctionAround: Syntax(expression)),
		      let field = fields[owner]?[read.declName.baseName.text],
		      droppedFields.contains(field)
		else { return nil }
		return field
	}

	/// The places entered and the dropped field `call` passes on, when it is
	/// `__safeDI_entered.passing(__safeDI_entered.configuration.<label>)`: a function shared by a mock's two ways into a lazy
	/// cycle hands the places on to one that enters its own place. The other outcome, whose configuration has no such field,
	/// passes the places left out with a new configuration (`__safeDI_entered.leavingOut.passing(C())`).
	private func droppedFieldPassedOn(by call: FunctionCallExprSyntax) -> (places: String, field: GraphFuzzerMockDifference.ConfigurationField)? {
		guard let callee = call.calledExpression.as(MemberAccessExprSyntax.self),
		      callee.declName.baseName.text == Self.passingFunctionName,
		      let places = Self.nameOfEnteredPlaces(callee.base),
		      call.trailingClosure == nil,
		      call.arguments.count == 1,
		      let argument = call.arguments.first,
		      argument.label == nil,
		      let field = droppedFieldOfHandedConfiguration(readBy: argument.expression)
		else { return nil }
		return (places, field)
	}

	/// The configuration each function of `file` is handed with the places entered, by the function's name, where the places
	/// are its only parameter and every function of the name is handed the same.
	static func configurationsOfFunctionsTakingOnlyEnteredPlaces(in file: SourceFileSyntax) -> [String: String] {
		final class Collector: SyntaxVisitor {
			var configurationsByFunction = [String: Set<String?>]()

			override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
				let parameters = node.signature.parameterClause.parameters
				let parameter = parameters.count == 1 ? parameters.first : nil
				let configuration = parameter?.firstName.text == "__safeDI_entered" ? parameter.flatMap { configurationHanded(byParameterOfType: $0.type) } : nil
				configurationsByFunction[node.name.text, default: []].insert(configuration)
				return .visitChildren
			}
		}
		let collector = Collector(viewMode: .sourceAccurate)
		collector.walk(file)
		return collector.configurationsByFunction.compactMapValues { configurations in
			configurations.count == 1 ? configurations.first.flatMap(\.self) : nil
		}
	}

	/// The names of the functions of `file` that take overrides (`safeDIOverrides`).
	static func functionsTakingOverrides(in file: SourceFileSyntax) -> Set<String> {
		let collector = FunctionsTakingOverridesCollector(viewMode: .sourceAccurate)
		collector.walk(file)
		return collector.names
	}

	/// The type of the overrides the nearest function around `position` takes, when it takes them as `safeDIOverrides`
	/// and no places entered.
	private func overridesParameterType(ofFunctionAround position: Syntax) -> String? {
		var ancestor = position.parent
		while let current = ancestor {
			if let function = current.as(FunctionDeclSyntax.self) {
				let parameters = function.signature.parameterClause.parameters
				guard !parameters.contains(where: { ($0.secondName ?? $0.firstName).text == Self.enteredPlacesParameterName }),
				      let overrides = parameters.first(where: { ($0.secondName ?? $0.firstName).text == mockOverridesParameterName })
				else { return nil }
				return overrides.type.trimmedDescription
			}
			ancestor = current.parent
		}
		return nil
	}

	/// The configuration the nearest function around `position` that takes the places entered is handed with them, as a
	/// field's type spells it: the generic argument of its `__safeDI_entered` parameter's type.
	private func configurationHandedToFunction(around position: Syntax) -> String? {
		var ancestor = position.parent
		while let current = ancestor {
			if let function = current.as(FunctionDeclSyntax.self),
			   let parameter = function.signature.parameterClause.parameters.first(where: { ($0.secondName ?? $0.firstName).text == Self.enteredPlacesParameterName })
			{
				return configurationHanded(byParameterOfType: parameter.type)
			}
			ancestor = current.parent
		}
		return nil
	}

	private func isDroppedField(labeled label: String, in scope: Scope) -> Bool {
		guard let owner = scope.configurationOwner, let field = fields[owner]?[label] else { return false }
		return droppedFields.contains(field)
	}

	/// The label of the field `statement` assigns, for `self.<label> = <label>` in a configuration struct's initializer.
	private func assignedFieldLabel(of statement: CodeBlockItemSyntax, in scope: Scope) -> String? {
		guard scope.isConfigurationInitializer,
		      let sequence = SequenceExprSyntax(statement.item),
		      sequence.elements.count == 3,
		      let target = sequence.elements.first?.as(MemberAccessExprSyntax.self),
		      target.base?.as(DeclReferenceExprSyntax.self)?.baseName.tokenKind == .keyword(.`self`),
		      sequence.elements.dropFirst().first?.is(AssignmentExprSyntax.self) == true,
		      sequence.elements.last?.as(DeclReferenceExprSyntax.self)?.baseName.text == target.declName.baseName.text
		else { return nil }
		return target.declName.baseName.text
	}

	/// Whether `statement` binds the local a `@Sendable` function reads an override through, when that override lies past a
	/// dropped field. Its read is checked where the local is used.
	private func isBindingOfDroppedOverride(_ statement: CodeBlockItemSyntax, in scope: Scope) -> Bool {
		guard let (name, value) = binding(of: statement), name.hasPrefix(Self.builderFunctionPrefix), let labels = labelsRead(by: value) else { return false }
		return passesDroppedField(labels, in: scope)
	}

	/// The statements of the `else` of `if let safeDIBuilder = <read> { … } else { … }` when `<read>`, directly or through
	/// a local binding, is the override of the node at the `if`'s place through a dropped field, which the mock's code had
	/// no field to read in the other outcome, and the `if` hands the builder what the `else` constructs with: what the `if`
	/// discards is then only the override.
	private func elseStatementsOfDroppedOverride(_ expression: IfExprSyntax, in scope: Scope) -> CodeBlockItemListSyntax? {
		guard let condition = Self.overrideBinding(of: expression),
		      condition.pattern.as(IdentifierPatternSyntax.self)?.identifier.text == Self.overrideBuilderName,
		      let value = condition.initializer?.value,
		      case let .codeBlock(elseBody) = expression.elseBody,
		      let read = droppedRead(of: boundValue(of: value) ?? value, byNodeAt: Syntax(expression), in: scope),
		      read.endsIn(nil) || read.endsIn(Self.overrideBuilderName),
		      let call = onlyCall(in: expression.body.statements),
		      let construction = onlyCall(in: elseBody.statements),
		      callsBuilderAs(call, construction: construction, namedByAStructNode: read.endsIn(Self.overrideBuilderName))
		else { return nil }
		return elseBody.statements
	}

	/// The statements of the `else` of `if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { … } else { … }`
	/// when the `if` is what a function of a mock laid out from node records returns, or of
	/// `let <label> = if let safeDIBuilder = __safeDI_entered.configuration.<label> { … } else { … }` when the function binds
	/// a leaf child with it, as a public mock's function does, no configuration that could set an
	/// override reaches that function once each dropped field reads as a new configuration, a dropped field does
	/// (`functionsEnteredOnlyWithNewConfigurations(in:)`), and the `if` hands the builder what the `else` constructs with. The other outcome has no field through which any
	/// configuration reaches that function's node, so its function builds the node with no override to read
	/// (`MockEnteredSlots.hasConfigurationByDeclaration`); here every configuration it is handed is a new one, whose
	/// builder is `nil`, so what the `if` discards is only an override that is never set, and both build the same value.
	/// This goes, with the rest of a dropped field's forgiveness, once `computeCycleEdges` no longer follows names.
	private func elseStatementsOfOverrideNoConfigurationReaches(_ expression: IfExprSyntax) -> CodeBlockItemListSyntax? {
		guard let condition = Self.overrideBinding(of: expression),
		      condition.pattern.as(IdentifierPatternSyntax.self)?.identifier.text == Self.overrideBuilderName,
		      let value = condition.initializer?.value,
		      // A mock that may leave a place out reads the override only where its place is not left out, `nil` elsewhere.
		      let read = (value.as(SequenceExprSyntax.self).flatMap(Self.overrideReadWhereNotLeftOut) ?? value).as(MemberAccessExprSyntax.self),
		      Self.isHandedConfiguration(read.base),
		      case let .codeBlock(elseBody) = expression.elseBody
		else { return nil }
		// The node's own override is what its function returns; a leaf child's is the override of the child's label, which
		// the function binds as it builds the child, and whose builder returns what the child's construction does.
		let readsOwnOverride = read.declName.baseName.text == Self.overrideBuilderName
		guard let function = readsOwnOverride ? Self.functionReturning(expression) : Self.functionBinding(expression, as: read.declName.baseName.text),
		      functionsEnteredOnlyWithNewConfigurations.contains(function.name.text),
		      let call = onlyCall(in: expression.body.statements),
		      let construction = onlyCall(in: elseBody.statements),
		      callsBuilderAs(call, construction: construction, namedByAStructNode: readsOwnOverride)
		else { return nil }
		return elseBody.statements
	}

	/// Whether `expression` is `__safeDI_entered.configuration`, the configuration a function is handed with the places
	/// entered.
	/// Whether `expression` is the places entered, or the places entered left out: `__safeDI_entered` or
	/// `__safeDI_entered.leavingOut`.
	private static func isEnteredPlaces(_ expression: ExprSyntax?) -> Bool {
		if let leavingOut = expression?.as(MemberAccessExprSyntax.self) {
			leavingOut.declName.baseName.text == leavingOutMemberName && nameOfEnteredPlaces(leavingOut.base) != nil
		} else {
			nameOfEnteredPlaces(expression) != nil
		}
	}

	/// The name `expression` is of the places entered: those a function is handed, or, in a mock written from its types'
	/// bodies, the `Sendable` form of no place entered that its `mock()` starts from.
	private static func nameOfEnteredPlaces(_ expression: ExprSyntax?) -> String? {
		guard let name = expression?.as(DeclReferenceExprSyntax.self)?.baseName.text, [enteredPlacesParameterName, enteredSendablePlacesName].contains(name) else { return nil }
		return name
	}

	private static func isHandedConfiguration(_ expression: ExprSyntax?) -> Bool {
		guard let configuration = expression?.as(MemberAccessExprSyntax.self) else { return false }
		return configuration.declName.baseName.text == enteredConfigurationMemberName && configuration.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == enteredPlacesParameterName
	}

	/// The `if` after the first alternative of `expression` when `expression` is a construction's alternative for a place
	/// left out, `if __safeDI_entered.isLeftOut { <construction> } else if let safeDIBuilder =
	/// __safeDI_entered.configuration.safeDIBuilder { … } else { <construction> }`, whose first construction passes what
	/// the last passes, in order, but the default-valued fields the last reads from the handed configuration
	/// (`__safeDI_entered.configuration.<label>`, or `…<label>()` where the field is a `@Sendable` autoclosure). A place
	/// left out is handed a new configuration, whose builder is `nil` and whose default-valued fields hold the defaults the
	/// first construction leaves the parameters, so the first alternative builds what the rest builds there.
	/// The read of the handed configuration's override `expression` makes only where the places entered are not left out
	/// (`__safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.<label>`, the `nil` typed beside an override of the
	/// `Sendable` form), as a function of a mock that may
	/// leave a place out reads the override of a child it builds in place.
	fileprivate static func overrideReadWhereNotLeftOut(_ expression: SequenceExprSyntax) -> ExprSyntax? {
		// The parser leaves a ternary unfolded: its condition, the `? then :`, and its else expression in sequence.
		let elements = Array(expression.elements)
		guard elements.count == 3,
		      let condition = elements[0].as(MemberAccessExprSyntax.self),
		      condition.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == enteredPlacesParameterName,
		      condition.declName.baseName.text == isLeftOutMemberName,
		      let choice = elements[1].as(UnresolvedTernaryExprSyntax.self),
		      isNil(choice.thenExpression),
		      let read = elements[2].as(MemberAccessExprSyntax.self),
		      isHandedConfiguration(read.base)
		else { return nil }
		return elements[2]
	}

	/// The read of the handed configuration's field `expression` makes only where the places entered are not left out
	/// (`__safeDI_entered.isLeftOut ? C() : __safeDI_entered.configuration.<label>`, with `C` the field's type), as a
	/// function that reads its configuration's field before the nearest place of its type enters a place with it.
	private static func handedFieldReadWhereNotLeftOut(_ expression: ExprSyntax, newConfiguration: String) -> ExprSyntax? {
		// The parser leaves a ternary unfolded: its condition, the `? then :`, and its else expression in sequence.
		guard let sequence = expression.as(SequenceExprSyntax.self) else { return nil }
		let elements = Array(sequence.elements)
		guard elements.count == 3,
		      let condition = elements[0].as(MemberAccessExprSyntax.self),
		      condition.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == enteredPlacesParameterName,
		      condition.declName.baseName.text == isLeftOutMemberName,
		      let choice = elements[1].as(UnresolvedTernaryExprSyntax.self),
		      let new = choice.thenExpression.as(FunctionCallExprSyntax.self), new.arguments.isEmpty, new.trailingClosure == nil,
		      new.calledExpression.trimmedDescription == newConfiguration
		else { return nil }
		return elements[2]
	}

	/// `nil`, or `nil` typed as the parameter it is handed, `(nil as T?)`, which a choice beside an override of the
	/// `Sendable` form spells (Swift 6.2 finds a bare `nil` there ambiguous).
	private static func isNil(_ expression: ExprSyntax) -> Bool {
		guard !expression.is(NilLiteralExprSyntax.self) else { return true }
		guard let tuple = expression.as(TupleExprSyntax.self), tuple.elements.count == 1, let element = tuple.elements.first, element.label == nil else { return false }
		if let cast = element.expression.as(AsExprSyntax.self) {
			return cast.expression.is(NilLiteralExprSyntax.self)
		} else if let sequence = element.expression.as(SequenceExprSyntax.self) {
			let parts = Array(sequence.elements)
			return parts.count == 3 && parts[0].is(NilLiteralExprSyntax.self) && parts[1].is(UnresolvedAsExprSyntax.self)
		} else {
			return false
		}
	}

	/// The binding of the override `expression` reads: its only condition, or the one after `!__safeDI_entered.isLeftOut`
	/// (`bindingWhereNotLeftOut(of:)`).
	private static func overrideBinding(of expression: IfExprSyntax) -> OptionalBindingConditionSyntax? {
		guard expression.conditions.count == 1 else { return bindingWhereNotLeftOut(of: expression) }
		guard case let .optionalBinding(binding) = expression.conditions.first?.condition else { return nil }
		return binding
	}

	/// The second condition of `if !__safeDI_entered.isLeftOut, let safeDIBuilder =
	/// __safeDI_entered.configuration.safeDIBuilder { … } else { <construction> }`, whose one construction serves a place
	/// left out and a place without an override. A place left out is handed a new configuration, whose builder is `nil`, so
	/// the `if` builds the same without its first condition.
	fileprivate static func bindingWhereNotLeftOut(of expression: IfExprSyntax) -> OptionalBindingConditionSyntax? {
		let conditions = Array(expression.conditions)
		guard conditions.count == 2,
		      case let .expression(first) = conditions[0].condition,
		      let negation = first.as(PrefixOperatorExprSyntax.self),
		      negation.operator.text == "!",
		      let isLeftOut = negation.expression.as(MemberAccessExprSyntax.self),
		      isLeftOut.declName.baseName.text == isLeftOutMemberName,
		      isLeftOut.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == enteredPlacesParameterName,
		      case let .optionalBinding(binding) = conditions[1].condition,
		      binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text == overrideBuilderName,
		      let read = binding.initializer?.value.as(MemberAccessExprSyntax.self),
		      read.declName.baseName.text == overrideBuilderName,
		      isHandedConfiguration(read.base)
		else { return nil }
		return binding
	}

	fileprivate static func restOfLeftOutAlternative(_ expression: IfExprSyntax) -> IfExprSyntax? {
		guard expression.conditions.count == 1,
		      case let .expression(condition) = expression.conditions.first?.condition,
		      let isLeftOut = condition.as(MemberAccessExprSyntax.self),
		      isLeftOut.declName.baseName.text == isLeftOutMemberName,
		      isLeftOut.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == enteredPlacesParameterName,
		      case let .ifExpr(rest) = expression.elseBody,
		      rest.conditions.count == 1,
		      case let .optionalBinding(binding) = rest.conditions.first?.condition,
		      binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text == overrideBuilderName,
		      let read = binding.initializer?.value.as(MemberAccessExprSyntax.self),
		      read.declName.baseName.text == overrideBuilderName,
		      isHandedConfiguration(read.base),
		      case let .codeBlock(restElse) = rest.elseBody,
		      expression.body.statements.count == 1, let leftOut = expression.body.statements.first.flatMap({ FunctionCallExprSyntax($0.item) }),
		      restElse.statements.count == 1, let construction = restElse.statements.first.flatMap({ FunctionCallExprSyntax($0.item) }),
		      leftOut.trailingClosure == nil, construction.trailingClosure == nil,
		      leftOut.calledExpression.trimmedDescription == construction.calledExpression.trimmedDescription
		else { return nil }
		let keptArguments = Array(construction.arguments).filter { argument in
			guard let label = argument.label?.text else { return true }
			let value = argument.expression
			let read: MemberAccessExprSyntax? = if let readCall = value.as(FunctionCallExprSyntax.self), readCall.arguments.isEmpty, readCall.trailingClosure == nil {
				readCall.calledExpression.as(MemberAccessExprSyntax.self)
			} else {
				value.as(MemberAccessExprSyntax.self)
			}
			return !(read?.declName.baseName.text == label && isHandedConfiguration(read?.base))
		}
		let passed = { (arguments: [LabeledExprSyntax]) in arguments.map { "\($0.label?.text ?? "_"): \($0.expression.trimmedDescription)" } }
		return passed(Array(leftOut.arguments)) == passed(keptArguments) ? rest : nil
	}

	/// The function whose last statement returns `expression`, directly, or returns the construction's alternative for a
	/// place left out whose rest `expression` is (`restOfLeftOutAlternative(_:)`).
	private static func functionReturning(_ expression: IfExprSyntax) -> FunctionDeclSyntax? {
		if let outer = expression.parent?.as(IfExprSyntax.self), restOfLeftOutAlternative(outer)?.id == expression.id {
			return functionReturning(outer)
		}
		let statement = expression.parent?.as(ReturnStmtSyntax.self).map(Syntax.init) ?? expression.parent?.as(ExpressionStmtSyntax.self).map(Syntax.init) ?? Syntax(expression)
		guard let item = statement.parent?.as(CodeBlockItemSyntax.self),
		      let statements = item.parent?.as(CodeBlockItemListSyntax.self),
		      statements.last?.id == item.id,
		      let function = statements.parent?.as(CodeBlockSyntax.self)?.parent?.as(FunctionDeclSyntax.self)
		else { return nil }
		return function
	}

	/// The function whose body binds `expression` as the value of a local `let <name> = if let safeDIBuilder = …`, or `nil`
	/// when `expression` is no such value: a leaf's override is the field of its label.
	private static func functionBinding(_ expression: IfExprSyntax, as name: String) -> FunctionDeclSyntax? {
		guard let binding = expression.parent?.as(InitializerClauseSyntax.self)?.parent?.as(PatternBindingSyntax.self),
		      binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text == name,
		      let declaration = binding.parent?.as(PatternBindingListSyntax.self)?.parent?.as(VariableDeclSyntax.self),
		      let item = declaration.parent?.as(CodeBlockItemSyntax.self),
		      let function = item.parent?.as(CodeBlockItemListSyntax.self)?.parent?.as(CodeBlockSyntax.self)?.parent?.as(FunctionDeclSyntax.self)
		else { return nil }
		return function
	}

	/// The functions of `file` that take the places entered with a configuration and are handed no configuration that
	/// could set an override, once each dropped field reads as a new configuration: every call hands
	/// `__safeDI_entered.entering` a new configuration of the function's type, a dropped field of that type, or a field
	/// of the configuration handed to a function that is itself one of these; and a dropped field reaches the function,
	/// directly or through such a function. A call that enters the nearest place of its type (`nearestOfType: true`)
	/// counts only where every function taking that type's configuration is one, since the nearest place's configuration
	/// was handed to one of them. A call that enters a place with its own field left out
	/// (`enteringFieldFirst(<slot>, C(), ownFieldLeftOut: true)`) hands a new configuration but also takes the nearest
	/// place's configuration of its type, so a dropped field reaches it where it reaches every other function taking that
	/// type's configuration. In the other outcome no field reaches its node, and so no configuration.
	/// A function declared twice with different configurations, called any other way, or referred to uncalled is not one.
	/// The builder functions of `file` that take their node's configuration as `safeDIOverrides`, a dropped field's type,
	/// beside no places entered, and that are only ever called, each call handing them that dropped field of the
	/// configuration the calling function takes (`<function>(safeDIOverrides: safeDIOverrides.<label>)`). A mock laid out from
	/// node records declares one such function per node, siblings in the mock's body; the other outcome, whose configuration
	/// lacks the field, declares it taking nothing and passes it to its wrapper itself.
	func functionsHandedOnlyDroppedFields(in file: SourceFileSyntax) -> Set<String> {
		guard !droppedFields.isEmpty else { return [] }
		let droppedTypes = Set(droppedFields.map(\.type))
		final class Collector: SyntaxVisitor {
			var overridesTypeByFunction = [String: String]()
			var references = [DeclReferenceExprSyntax]()

			override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
				let parameters = node.signature.parameterClause.parameters
				if node.name.text.hasPrefix("__safeDI_"),
				   parameters.count == 1,
				   let parameter = parameters.first,
				   (parameter.secondName ?? parameter.firstName).text == mockOverridesParameterName
				{
					overridesTypeByFunction[node.name.text] = parameter.type.trimmedDescription
				}
				return .visitChildren
			}

			override func visit(_ node: DeclReferenceExprSyntax) -> SyntaxVisitorContinueKind {
				references.append(node)
				return .visitChildren
			}
		}
		let collector = Collector(viewMode: .sourceAccurate)
		collector.walk(file)
		var candidates = Set(collector.overridesTypeByFunction.filter { droppedTypes.contains($0.value) }.keys)
		var called = Set<String>()
		for reference in collector.references where candidates.contains(reference.baseName.text) {
			let name = reference.baseName.text
			guard let call = reference.parent?.as(FunctionCallExprSyntax.self),
			      call.calledExpression.as(DeclReferenceExprSyntax.self)?.id == reference.id,
			      call.trailingClosure == nil,
			      call.arguments.count == 1,
			      let argument = call.arguments.first,
			      argument.label?.text == mockOverridesParameterName,
			      let read = argument.expression.as(MemberAccessExprSyntax.self),
			      read.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == mockOverridesParameterName,
			      let owner = overridesParameterType(ofFunctionAround: Syntax(call)),
			      let field = fields[owner]?[read.declName.baseName.text],
			      droppedFields.contains(field),
			      field.type == collector.overridesTypeByFunction[name]
			else {
				candidates.remove(name)
				continue
			}
			called.insert(name)
		}
		return candidates.intersection(called)
	}

	/// The name of the function `call`'s trailing closure does nothing but call, where `call` passes nothing else:
	/// `Wrapper<T> { f(…) }`. A function of `functionsHandedOnlyDroppedFields` is called with its dropped field alone.
	private static func functionCalledAlone(byClosureOf call: FunctionCallExprSyntax) -> String? {
		guard call.arguments.isEmpty,
		      call.leftParen == nil,
		      call.additionalTrailingClosures.isEmpty,
		      let closure = call.trailingClosure,
		      closure.signature == nil,
		      closure.statements.count == 1,
		      let inner = closure.statements.first?.item.as(FunctionCallExprSyntax.self),
		      inner.trailingClosure == nil,
		      let name = inner.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text
		else { return nil }
		return name
	}

	/// The name of the nearest function declaration around `position`.
	private static func nameOfFunction(around position: Syntax) -> String? {
		var ancestor = position.parent
		while let current = ancestor {
			if let function = current.as(FunctionDeclSyntax.self) {
				return function.name.text
			}
			ancestor = current.parent
		}
		return nil
	}

	/// `candidates` also holds those no dropped field reaches.
	func functionsEnteredOnlyWithNewConfigurations(in file: SourceFileSyntax) -> (reached: Set<String>, candidates: Set<String>) {
		let collector = EnteredFunctionCollector(viewMode: .sourceAccurate)
		collector.walk(file)
		var candidates = Set(collector.configurationsByFunction.keys)
		candidates.subtract(collector.namesReferredToUncalled)
		for (name, configurations) in collector.configurationsByFunction where configurations.count > 1 {
			candidates.remove(name)
		}
		var handsDroppedField = Set<String>()
		var configurationsEnteredAtNearestPlace = [String: String]()
		var configurationsEnteredWithOwnFieldLeftOut = [String: String]()
		// The functions whose handed configuration each candidate is handed a field of.
		var handedFieldsOfFunctions = [String: Set<String>]()
		for call in collector.calls {
			guard let name = call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text,
			      let configuration = collector.configurationsByFunction[name]?.first
			else { continue }
			guard let handed = call.arguments.first(where: { $0.label?.text == Self.enteredPlacesParameterName })?.expression.as(FunctionCallExprSyntax.self),
			      let callee = handed.calledExpression.as(MemberAccessExprSyntax.self),
			      Self.isEnteredPlaces(callee.base),
			      // A leaf's function is handed the places as they are entered with the leaf's configuration, and no slot.
			      let handedConfiguration = Self.passesPlaces(handed) ? handed.arguments.first : handed.arguments.dropFirst().first, handedConfiguration.label == nil,
			      Self.passesPlaces(handed) || Self.isEnteringFunctionName(callee.declName.baseName.text),
			      Self.passesPlaces(handed) || Self.argumentsBeforeSharedWalkKey(of: handed).count == 2 || Self.entersNearestPlaceOfType(handed) || Self.entersWithOwnFieldLeftOut(handed)
			else {
				candidates.remove(name)
				continue
			}
			if Self.entersNearestPlaceOfType(handed) {
				// A call that enters the nearest place of its type takes that place's configuration where there is one,
				// which a call of a function taking a configuration of that type handed: one of these only when every
				// such function is one.
				configurationsEnteredAtNearestPlace[name] = configuration
			} else if Self.entersWithOwnFieldLeftOut(handed) {
				// A call that enters a place with its own field left out hands a new configuration, as the other outcome
				// hands where its configuration holds no field, and takes the nearest place's configuration of its type
				// where there is one: a dropped field reaches it as it reaches a call that enters the nearest place.
				configurationsEnteredWithOwnFieldLeftOut[name] = configuration
			}
			if let field = droppedFieldOfHandedConfiguration(readBy: handedConfiguration.expression) ?? leftOutEntryOfDroppedField(handed)?.field, field.type == configuration {
				handsDroppedField.insert(name)
			} else if let new = handedConfiguration.expression.as(FunctionCallExprSyntax.self), new.arguments.isEmpty, new.trailingClosure == nil, new.calledExpression.trimmedDescription == configuration {
				// A new configuration, as the other outcome hands.
			} else if let read = (Self.handedFieldReadWhereNotLeftOut(handedConfiguration.expression, newConfiguration: configuration) ?? handedConfiguration.expression).as(MemberAccessExprSyntax.self), Self.isHandedConfiguration(read.base), let caller = Self.functionTakingEnteredPlaces(around: Syntax(call)) {
				// A field of the handed configuration, read only where the places entered are not left out or always.
				handedFieldsOfFunctions[name, default: []].insert(caller)
			} else {
				candidates.remove(name)
			}
		}
		// A candidate handed a field of a function that is not one is not one either.
		var changed = true
		while changed {
			changed = false
			for name in candidates where !(handedFieldsOfFunctions[name] ?? []).isSubset(of: candidates) {
				candidates.remove(name)
				changed = true
			}
			for (name, configuration) in configurationsEnteredAtNearestPlace where candidates.contains(name) {
				guard collector.configurationsByFunction.contains(where: { $0.value.contains(configuration) && !candidates.contains($0.key) }) else { continue }
				candidates.remove(name)
				changed = true
			}
		}
		// Of those, the ones a dropped field reaches.
		var reached = handsDroppedField.intersection(candidates)
		changed = true
		while changed {
			changed = false
			for name in candidates.subtracting(reached) where !(handedFieldsOfFunctions[name] ?? []).isDisjoint(with: reached) {
				reached.insert(name)
				changed = true
			}
			// A call that enters the nearest place of its type with a new configuration takes the configuration of the
			// nearest place of that type, which a dropped field reaches where every other function taking a configuration
			// of that type is reached.
			for (name, configuration) in configurationsEnteredAtNearestPlace.merging(configurationsEnteredWithOwnFieldLeftOut, uniquingKeysWith: { first, _ in first }) where candidates.contains(name) && !reached.contains(name) && (handedFieldsOfFunctions[name] ?? []).isEmpty {
				let othersTakingConfiguration = collector.configurationsByFunction.filter { $0.key != name && $0.value.contains(configuration) }.keys
				guard !othersTakingConfiguration.isEmpty, othersTakingConfiguration.allSatisfy(reached.contains) else { continue }
				reached.insert(name)
				changed = true
			}
		}
		return (reached, candidates)
	}

	/// Whether `entering` is `__safeDI_entered.enteringFieldFirst(slot, C(), ownFieldLeftOut: true)`, which enters a place
	/// with a new configuration, as the other outcome hands where its configuration holds no field.
	private static func entersWithOwnFieldLeftOut(_ entering: FunctionCallExprSyntax) -> Bool {
		let arguments = argumentsBeforeSharedWalkKey(of: entering)
		guard entering.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == enteringFieldFirstFunctionName,
		      arguments.count == 3,
		      let last = arguments.last
		else { return false }
		return last.label?.text == ownFieldLeftOutArgumentLabel && last.expression.as(BooleanLiteralExprSyntax.self)?.literal.tokenKind == .keyword(.true)
	}

	/// The arguments of `call` before those that `enteringFieldFirst` takes last where they apply: the number of the walk
	/// key its slot shares (`sharedWalkKey: <number>`), a configuration without overrides (`withoutOverrides: C()`) and the
	/// way it builds the type (`builtAlike: <number>`).
	private static func argumentsBeforeSharedWalkKey(of call: FunctionCallExprSyntax) -> [LabeledExprSyntax] {
		Array(call.arguments.prefix { ![sharedWalkKeyArgumentLabel, withoutOverridesArgumentLabel, builtAlikeArgumentLabel].contains($0.label?.text) })
	}

	/// The arguments of `call` after `argumentsBeforeSharedWalkKey(of:)`, spelled with their leading comma, without the
	/// new configuration of `type` it hands for a repeated place no override reaches: a call whose own field is left out
	/// hands none.
	private static func sharedWalkKeyText(of call: FunctionCallExprSyntax, handingFieldOf type: String) -> String {
		call.arguments.dropFirst(argumentsBeforeSharedWalkKey(of: call).count)
			.filter { !($0.label?.text == withoutOverridesArgumentLabel && $0.expression.trimmedDescription == "\(type)()") }
			.map { ", \($0.label.map { "\($0.text): " } ?? "")\($0.expression.trimmedDescription)" }
			.joined()
	}

	/// Whether `name` is a function that enters a place by name: `entering`, or `enteringFieldFirst`, which a function
	/// that reads its configuration's field before the nearest place of its type calls.
	private static func isEnteringFunctionName(_ name: String) -> Bool {
		name == enteringFunctionName || name == enteringFieldFirstFunctionName
	}

	/// Whether `call` is `<places>.passing(configuration)`, which hands a function the places entered with a configuration of
	/// the function's own type.
	private static func passesPlaces(_ call: FunctionCallExprSyntax) -> Bool {
		call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == passingFunctionName && call.arguments.count == 1
	}

	/// Whether `entering` is `__safeDI_entered.entering(slot, configuration, nearestOfType: true)`.
	private static func entersNearestPlaceOfType(_ entering: FunctionCallExprSyntax) -> Bool {
		guard entering.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == enteringFunctionName,
		      entering.arguments.count == 3,
		      let last = entering.arguments.last
		else { return false }
		return last.label?.text == nearestOfTypeArgumentLabel && last.expression.as(BooleanLiteralExprSyntax.self)?.literal.tokenKind == .keyword(.true)
	}

	/// The name of the nearest function around `position` that takes the places entered.
	private static func functionTakingEnteredPlaces(around position: Syntax) -> String? {
		var ancestor = position.parent
		while let current = ancestor {
			if let function = current.as(FunctionDeclSyntax.self), function.signature.parameterClause.parameters.contains(where: { ($0.secondName ?? $0.firstName).text == enteredPlacesParameterName }) {
				return function.name.text
			}
			ancestor = current.parent
		}
		return nil
	}

	/// The one call `statements` hold, or `nil` when they hold anything else.
	private func onlyCall(in statements: CodeBlockItemListSyntax) -> FunctionCallExprSyntax? {
		guard statements.count == 1, let statement = statements.first else { return nil }
		return FunctionCallExprSyntax(statement.item)
	}

	/// Whether `call` is an override's call of its builder that passes what `construction` passes, in order. A node with a
	/// configuration struct builds the concrete type, so when its construction erases, its override erases too; a leaf's
	/// builder returns the erased type, so only its construction erases.
	private func callsBuilderAs(_ call: FunctionCallExprSyntax, construction: FunctionCallExprSyntax, namedByAStructNode isStructNode: Bool) -> Bool {
		let erasedConstruction = wrappedCall(of: construction)
		if isStructNode, let erasedConstruction {
			guard let builderCall = wrappedCall(of: call), isBuilderCall(builderCall) else { return false }
			return call.calledExpression.trimmedDescription == construction.calledExpression.trimmedDescription && arguments(of: builderCall) == arguments(of: erasedConstruction)
		} else {
			return isBuilderCall(call) && arguments(of: call) == arguments(of: erasedConstruction ?? construction)
		}
	}

	private func isBuilderCall(_ call: FunctionCallExprSyntax) -> Bool {
		call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text == Self.overrideBuilderName
	}

	/// The call `call` takes as its only, unlabeled argument, as an eraser takes what it erases.
	private func wrappedCall(of call: FunctionCallExprSyntax) -> FunctionCallExprSyntax? {
		guard call.arguments.count == 1, let argument = call.arguments.first, argument.label == nil else { return nil }
		return argument.expression.as(FunctionCallExprSyntax.self)
	}

	/// What `call` passes, without its labels: a builder takes no labels where a construction does.
	private func arguments(of call: FunctionCallExprSyntax) -> [String] {
		call.arguments.map(\.expression.trimmedDescription)
	}

	/// The value a local `let` in an enclosing block gives the name `expression` refers to, or `nil` when it is no such name.
	private func boundValue(of expression: ExprSyntax) -> ExprSyntax? {
		guard let name = expression.as(DeclReferenceExprSyntax.self)?.baseName.text else { return nil }
		var ancestor = expression.parent
		while let current = ancestor {
			if let statements = current.as(CodeBlockItemListSyntax.self),
			   let value = statements.lazy.compactMap({ binding(of: $0) }).first(where: { $0.name == name })?.value
			{
				return value
			}
			ancestor = current.parent
		}
		return nil
	}

	/// What `expression` reads of the overrides, past the call of a value a struct stores as a closure and the local a
	/// `@Sendable` function reads it through.
	private func overridesRead(by expression: ExprSyntax) -> ExprSyntax {
		var read = expression
		if let call = read.as(FunctionCallExprSyntax.self), call.arguments.isEmpty, call.trailingClosure == nil {
			read = call.calledExpression
		}
		return boundValue(of: read) ?? read
	}

	/// The labels `expression` names in turn, when it is `safeDIOverrides.<label>.<label>…`, or such a read's members
	/// read through the local a `@Sendable` function binds a whole configuration to.
	private func labelsRead(by expression: ExprSyntax) -> [String]? {
		var labels = [String]()
		var current = expression
		while true {
			while let access = current.as(MemberAccessExprSyntax.self), let base = access.base {
				labels.append(access.declName.baseName.text)
				current = base
			}
			guard let reference = current.as(DeclReferenceExprSyntax.self) else { return nil }
			if reference.baseName.text == mockOverridesParameterName {
				return labels.reversed()
			} else if let value = boundValue(of: current) {
				current = value
			} else {
				return nil
			}
		}
	}

	/// Whether every one of `labels` names a field of the struct the one before it holds, and one of those fields is dropped.
	private func passesDroppedField(_ labels: [String], in scope: Scope) -> Bool {
		guard let extendedType = scope.extendedType else { return false }
		var owner = configurationOwner(named: mockOverridesStructName, extendedType: extendedType)
		var passesDroppedField = false
		for label in labels {
			guard let field = fields[owner]?[label] else { return false }
			passesDroppedField = passesDroppedField || droppedFields.contains(field)
			owner = field.type
		}
		return passesDroppedField
	}

	/// What a read of the overrides adds to the path of the node it belongs to.
	private struct DroppedRead {
		let labelsPastNode: [String]

		/// Whether the read is the node's own entry when `label` is `nil`, and that entry's field `label` otherwise.
		func endsIn(_ label: String?) -> Bool {
			labelsPastNode == (label.map { [$0] } ?? [])
		}
	}

	/// The read `read` makes, when it passes a dropped field and begins with the path of the node built at `position`.
	private func droppedRead(of read: ExprSyntax, byNodeAt position: Syntax, in scope: Scope) -> DroppedRead? {
		guard let labels = labelsRead(by: read), passesDroppedField(labels, in: scope), let path = pathOfNode(at: position, in: scope), labels.starts(with: path) else { return nil }
		return DroppedRead(labelsPastNode: Array(labels.dropFirst(path.count)))
	}

	/// The labels of the path of the node built at `position`, which its place in the tree implies: one for each builder
	/// function around it, and the name it is bound to when it builds in a binding rather than in a function's return.
	private func pathOfNode(at position: Syntax, in scope: Scope) -> [String]? {
		guard let extendedType = scope.extendedType else { return nil }
		// The path and owner the builder functions around the node imply, or `nil` beneath an edge whose function reads no
		// overrides: a cycle edge, which leaves its field out of its owner's configuration.
		var current: (path: [String], owner: String)? = ([], configurationOwner(named: mockOverridesStructName, extendedType: extendedType))
		// Each builder function whose path resolved, with the path and owner it leaves.
		var resolved = [(construction: String?, path: [String], owner: String)]()
		for (index, function) in scope.enclosingBuilderFunctions.enumerated() {
			// A function that builds again what an enclosing function builds, as the same type built the same way, is a
			// lap of a cycle, which reads no field of its own even where its owner has one (`MockLowering.cycleNodeKey`).
			let isLap = function.construction != nil && scope.enclosingBuilderFunctions[..<index].contains { $0.returnType == function.returnType && $0.construction == function.construction }
			if !isLap, let (path, owner) = current, let label = labelBuilt(byFunctionNamed: function.name, amongFieldsOf: owner), let field = fields[owner]?[label] {
				current = (path + [label], field.type)
			} else if let construction = function.construction, let ancestor = resolved.last(where: { $0.construction == construction }) {
				// A function beneath a cycle edge that builds again a type an enclosing function built the same way reads
				// the overrides of that nearest ancestor, so its path is the ancestor's. An erased place builds its type
				// as a plain one does, so the construction, not the type the function returns, decides.
				current = (ancestor.path, ancestor.owner)
			} else {
				current = nil
			}
			if let (path, owner) = current {
				resolved.append((construction: function.construction, path: path, owner: owner))
			}
		}
		guard var path = current?.path else { return nil }
		if let bindingName = nameBound(aroundNodeAt: position) {
			path.append(bindingName)
		}
		return path
	}

	/// The label of the field of `owner` that the builder function named `function` builds: the function is named
	/// `__safeDI_<label>`, or that followed by the type it builds when a cycle-closing scope would otherwise refer to it.
	private func labelBuilt(byFunctionNamed function: String, amongFieldsOf owner: String) -> String? {
		let name = String(function.dropFirst(Self.builderFunctionPrefix.count))
		guard let labels = fields[owner]?.keys else { return nil }
		return labels.contains(name) ? name : labels.filter { name.hasPrefix("\($0)_") }.max { $0.count < $1.count }
	}

	/// The name the statement holding `position` binds, when the statement is directly in the function around `position`.
	private func nameBound(aroundNodeAt position: Syntax) -> String? {
		var statement: CodeBlockItemSyntax?
		var ancestor: Syntax? = position
		while let current = ancestor, !current.is(FunctionDeclSyntax.self) {
			statement = current.as(CodeBlockItemSyntax.self) ?? statement
			ancestor = current.parent
		}
		return statement.flatMap { binding(of: $0)?.name }
	}

	/// The construction a builder function builds its node by, the call its default branch returns once any erasure
	/// around it is unwrapped: `T` for `T(…)`, `T.<method>` for a static method such as a hand-written mock or
	/// `instantiate(…)`; else the type the function returns.
	static func construction(builtBy declaration: FunctionDeclSyntax) -> String? {
		var expression: ExprSyntax? = declaration.body?.statements.last.flatMap(Self.valueExpression(of:))
		while let ifExpression = expression?.as(IfExprSyntax.self) {
			expression = ifExpression.elseBody.flatMap { $0.as(CodeBlockSyntax.self) }?.statements.last.flatMap(Self.valueExpression(of:))
		}
		while let call = expression?.as(FunctionCallExprSyntax.self) {
			if let reference = call.calledExpression.as(DeclReferenceExprSyntax.self), reference.baseName.text.first?.isUppercase == true {
				// An erasure wraps the construction as its one unlabeled argument.
				guard call.arguments.count == 1, let argument = call.arguments.first, argument.label == nil, argument.expression.is(FunctionCallExprSyntax.self) else {
					return reference.baseName.text
				}
				expression = argument.expression
			} else if let member = call.calledExpression.as(MemberAccessExprSyntax.self), let base = member.base?.as(DeclReferenceExprSyntax.self), base.baseName.text.first?.isUppercase == true {
				return "\(base.baseName.text).\(member.declName.baseName.text)"
			} else {
				break
			}
		}
		return declaration.signature.returnClause?.type.trimmedDescription
	}

	private static func valueExpression(of item: CodeBlockItemSyntax) -> ExprSyntax? {
		if let statement = item.item.as(ReturnStmtSyntax.self) {
			statement.expression
		} else if let statement = item.item.as(ExpressionStmtSyntax.self) {
			statement.expression
		} else {
			item.item.as(ExprSyntax.self)
		}
	}

	private static let builderFunctionPrefix = "__safeDI_"
	private static let lazilyInstantiatedWrapperSuffix = "_lazilyInstantiated"
	private static let sendableLazilyInstantiatedWrapperSuffix = "_sendableLazilyInstantiated"
	private static let overrideBuilderName = "safeDIBuilder"
	private static let enteredPlacesParameterName = "__safeDI_entered"
	private static let enteredSendablePlacesName = "__safeDI_enteredSendable"
	private static let enteredTypeName = "__safeDI_Entered"
	private static let enteredConfigurationMemberName = "configuration"
	private static let enteringFunctionName = "entering"
	private static let passingFunctionName = "passing"
	private static let enteringFieldFirstFunctionName = "enteringFieldFirst"
	private static let ownFieldLeftOutArgumentLabel = "ownFieldLeftOut"
	private static let sharedWalkKeyArgumentLabel = "sharedWalkKey"
	private static let withoutOverridesArgumentLabel = "withoutOverrides"
	private static let builtAlikeArgumentLabel = "builtAlike"
	private static let leavingOutMemberName = "leavingOut"
	private static let nearestOfTypeArgumentLabel = "nearestOfType"
	private static let isLeftOutMemberName = "isLeftOut"
}
