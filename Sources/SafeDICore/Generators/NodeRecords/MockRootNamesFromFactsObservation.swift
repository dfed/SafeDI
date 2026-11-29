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

/// What a test observes of a mock root's names read from per-type facts beside the names read today from its whole world
/// (`UnbuiltMockRoot.namedFromWorld(_:flatParameterMockDefaults:declaredTypeNames:foreignPublicMockTypes:)`,
/// `UnbuiltMockRoot.completeNames(of:cycleEdges:sendableConfigurationTypeNames:)`), where it sets `observer`: the oracle
/// that every fact replacing a world read must keep empty.
///
/// The mock worlds' pre-pass (`DependencyTreeGenerator.mockWorldsSharing(unbuiltMockRoots:treeWorldRootsByType:treeMockRootsNamedFromWorld:treeRootRefusals:cycleEdges:sendableConfigurationTypeNames:)`)
/// hands it one report per module, once every root left unbuilt is named and before any root is lowered. Only a test sets
/// it; unset, the pre-pass makes no projection.
public enum MockRootNamesFromFactsObservation {
	/// Handed the report of each module's mock worlds' pre-pass, where set. Only a test sets it.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (MockRootNamesFromFactsReport) -> Void>?
}

/// A mock root's names as plain strings, so that two ways of naming a root are compared for meaning through this
/// projection alone, never through a synthesized `==` of a type that carries diagnostic payload. Every list is in
/// declaration or build order where the names have one, and sorted otherwise, so no order of a `Set` or a `Dictionary`
/// reaches it.
public struct MockRootNamesProjection: Equatable, Sendable {
	/// The parameters of `mock()` before its overrides, in the order `mock()` declares them (`MockLowering.RootSignature.parameters`),
	/// each `<kind> <label>: <type as mock() declares it>`, then ` = <default>` where it has one, then ` named <name>`, the
	/// name `mock()` binds it under.
	public var flatParameters: [String]
	/// The children the root's level builds, in build order, each `<label>: <type>`.
	public var childrenInBuildOrder: [String]
	/// What the root's tree receives from above it (`MockRootParameterInputs.receivedProperties`), sorted.
	public var receivedProperties: [String]
	/// Of those, what some receiver requires, sorted.
	public var requiredReceivedProperties: [String]
	/// Of those, what every receiver receives only if available, unwrapped, sorted.
	public var onlyIfAvailableUnwrappedReceivedProperties: [String]
	/// The receives only if available the mock passes `nil` (`MockReceivesPassedNil`), sorted.
	public var receivesPassedNil: [String]
	/// The names the root's level binds apart from their labels (`MockLowering.RootLevelNames.namesApart`), each
	/// `<label>: <type> as <name>`, sorted.
	public var namesApart: [String]
	/// The names the level's property nodes are bound under, sorted.
	public var propertyNodeBindingNames: [String]
	/// The names apart the level's aliases are bound under, sorted.
	public var aliasBindingNamesApart: [String]
	/// The name a receive of each label and type is handed where `mock()` names its parameter or override apart
	/// (`MockLowering.RootSignature.renamesByLabelAndType`), each `<label>: <type> as <name>`, sorted.
	public var renames: [String]
	/// What the root binds before its nodes (`UnbuiltMockRootNames.rootBindings`), in the order its records read them.
	public var rootBindings: [String]
	/// The names the root's tree declares `@escaping` (`MockLowering.RootSignature.typesDeclaredEscaping`), sorted.
	public var typesDeclaredEscaping: [String]
	/// The members of the root's loops of builders its level binds no wrapper of (`UnbuiltMockRoot.loopMembersBoundNowhere`),
	/// sorted.
	public var loopMembersBoundNowhere: [String]

	/// Each field, named, in the order `differences(from:ofMockedType:)` compares them.
	public var fields: [(name: String, values: [String])] {
		[
			("flatParameters", flatParameters),
			("childrenInBuildOrder", childrenInBuildOrder),
			("receivedProperties", receivedProperties),
			("requiredReceivedProperties", requiredReceivedProperties),
			("onlyIfAvailableUnwrappedReceivedProperties", onlyIfAvailableUnwrappedReceivedProperties),
			("receivesPassedNil", receivesPassedNil),
			("namesApart", namesApart),
			("propertyNodeBindingNames", propertyNodeBindingNames),
			("aliasBindingNamesApart", aliasBindingNamesApart),
			("renames", renames),
			("rootBindings", rootBindings),
			("typesDeclaredEscaping", typesDeclaredEscaping),
			("loopMembersBoundNowhere", loopMembersBoundNowhere),
		]
	}

	/// One line per field in which `fromFacts` differs from these names, today's, in field order, each naming
	/// `mockedType` and the field, with both values: empty where they agree.
	public func differences(from fromFacts: MockRootNamesProjection, ofMockedType mockedType: String) -> [String] {
		zip(fields, fromFacts.fields).compactMap { today, facts in
			today.values == facts.values ? nil : "\(mockedType) \(today.name): today [\(today.values.joined(separator: ", "))], from facts [\(facts.values.joined(separator: ", "))]"
		}
	}
}

/// What the mock worlds' pre-pass of one module hands `MockRootNamesFromFactsObservation`.
public struct MockRootNamesFromFactsReport: Equatable, Sendable {
	/// One mock root of the module.
	public struct Root: Equatable, Sendable {
		/// The mocked type.
		public let mockedType: String
		/// Why the root keeps its generator tree (`UnbuiltMockRoot.Refusal`), or `nil` for a root left unbuilt, and for one
		/// whose run leaves no tree unbuilt (`MockRootTreeSkipObservation.leavesTreesUnbuilt`).
		public let keepsTreeReason: String?
		/// Whether the root keeps its generator tree, which then has no projection.
		public let keepsTree: Bool
		/// The projection of the names the root is named with today, from its whole world; `nil` for a root that keeps its tree.
		public let today: MockRootNamesProjection?
		/// The projection of its names from per-type facts, each field no fact names yet today's; `nil` where no fact names
		/// the root.
		public let fromFacts: MockRootNamesProjection?
		/// Each field in which the two projections differ (`MockRootNamesProjection.differences(from:ofMockedType:)`).
		public let differences: [String]
	}

	/// Each mock root of the module, in mocked type order.
	public let roots: [Root]
}

extension MockRootNamesProjection {
	/// The projection of the names `root`, a mock root left unbuilt, is named with today: its signature and inputs, read
	/// from its world, and `names`, its complete names.
	init(namesOf root: UnbuiltMockRoot, names: UnbuiltMockRootNames) {
		let signature = root.signature
		var flatParameters = [String]()
		for (kind, parameters) in [
			("forwarded", signature.forwardedParameters),
			("default", signature.rootDefaultParameters),
			("received", signature.flatReceivedParameters),
			("uncovered", signature.uncoveredParameters),
		] {
			for parameter in parameters {
				var line = "\(kind) \(parameter.property.label): \(parameter.typeSource ?? parameter.property.typeDescription.asSource)"
				if let defaultExpression = parameter.defaultExpression {
					line += " = \(defaultExpression)"
				}
				line += " named \(parameter.name)"
				flatParameters.append(line)
			}
		}
		let receivesPassedNil = root.worldRoot.receivesPassedNil
		var receivesPassedNilLines = receivesPassedNil.labelsPinnedFromAbove.map { "\($0) pinned from above" }
		for propertiesByType in receivesPassedNil.pinnedWhereverBuilt.values {
			for (type, properties) in propertiesByType {
				receivesPassedNilLines += properties.map { "\($0.asSource) pinned wherever \(type.asSource) is built" }
			}
		}
		self.init(
			flatParameters: flatParameters,
			childrenInBuildOrder: root.childrenInBuildOrder.map(\.asSource),
			receivedProperties: root.inputs.receivedProperties.map(\.asSource).sorted(),
			requiredReceivedProperties: root.inputs.requiredReceivedProperties.map(\.asSource).sorted(),
			onlyIfAvailableUnwrappedReceivedProperties: root.inputs.onlyIfAvailableUnwrappedReceivedProperties.map(\.asSource).sorted(),
			receivesPassedNil: receivesPassedNilLines.sorted(),
			namesApart: Self.lines(of: names.levelNames.namesApart),
			propertyNodeBindingNames: names.levelNames.propertyNodeBindingNames.sorted(),
			aliasBindingNamesApart: names.levelNames.aliasBindingNamesApart.sorted(),
			renames: Self.lines(of: signature.renamesByLabelAndType),
			rootBindings: names.rootBindings.map(\.asSource),
			typesDeclaredEscaping: signature.typesDeclaredEscaping.map(\.asSource).sorted(),
			loopMembersBoundNowhere: root.loopMembersBoundNowhere.map(\.asSource).sorted(),
		)
	}

	/// Each name of `namesByLabelAndType`, `<label>: <type> as <name>`, sorted.
	private static func lines(of namesByLabelAndType: [String: [TypeDescription: String]]) -> [String] {
		namesByLabelAndType.flatMap { label, namesByType in
			namesByType.map { type, name in "\(label): \(type.asSource) as \(name)" }
		}.sorted()
	}
}

extension MockRootNamesFromFactsReport {
	/// The report of `sharing`'s mock roots: each root left unbuilt among `unbuiltMockRoots`, projected from today's names,
	/// and each root that keeps its tree with `treeRootRefusals`' reason for it, in the order of `sharing.worlds`, mocked
	/// type order.
	init(sharing: MockWorldsSharing, unbuiltMockRoots: [(instantiable: Instantiable, unbuilt: UnbuiltMockRoot)], treeRootRefusals: [TypeDescription: UnbuiltMockRoot.Refusal]) {
		var unbuiltByType = [TypeDescription: UnbuiltMockRoot]()
		for (instantiable, unbuilt) in unbuiltMockRoots {
			unbuiltByType[instantiable.concreteInstantiable] = unbuilt
		}
		roots = sharing.worlds.map { world in
			let mockedType = world.mockedType.asSource
			guard let unbuilt = unbuiltByType[world.mockedType], let names = world.names else {
				return Root(mockedType: mockedType, keepsTreeReason: treeRootRefusals[world.mockedType]?.rawValue, keepsTree: true, today: nil, fromFacts: nil, differences: [])
			}
			return Root(mockedType: mockedType, keepsTreeReason: nil, keepsTree: false, today: MockRootNamesProjection(namesOf: unbuilt, names: names), fromFacts: nil, differences: [])
		}
	}
}
