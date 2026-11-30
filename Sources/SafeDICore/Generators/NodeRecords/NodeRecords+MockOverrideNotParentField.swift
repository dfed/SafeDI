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

/// How the type that instantiates a place of a seam's own mock binds it from the builder `mock()` takes for the place, as
/// the walk binds it at the top of the type's function (`ScopeGenerator.SendableAutoclosureParameter.binding`).
struct MockPlaceBuilderBinding: Sendable {
	/// The place's property, as the type that instantiates it declares it.
	let dependency: Property
	/// The place, under the name the binding declares.
	let property: Property
	/// The builder, under the name `mock()` binds it.
	let builder: Property
	/// The binding's statement.
	let text: String

	/// The place of the binding in a node's function, read as a rename of the builder is, so that what the node builds
	/// reads the place as any value the node declares.
	var place: GeneratedCode {
		.indented(
			.place(PlacePlan(code: .text(text), record: .alias(AliasPlaceRecord(property: property, fulfillingProperty: builder, text: text)))),
			by: ScopeGenerator.standardIndent,
		)
	}
}

/// The builder `mock()` takes for the places of one hole type and family a mock root's calls of other modules' public
/// mocks fill, which each call hands the called builder in place of its fills where it is set (`MockRootNames.filledCallBuilders`).
struct MockFilledCallBuilder: Sendable {
	/// A hole type and family of the places a call fills.
	struct Family: Hashable, Sendable {
		let holeType: SeamSignature.HoleType
		let isSendable: Bool
	}

	/// The name the body calls the builder by.
	let name: String
	/// Whether `mock()` takes it optional, the call's fills building the places where it is `nil`.
	let isOptional: Bool

	/// What the call passes the called builder, given `fillsStruct`, the struct its fills make: the struct of this builder,
	/// or of the fills where an optional builder is `nil`.
	func structValue(fillsStruct: String) -> String {
		// No call of a builder that takes a value fills a place the builder of a plain place fills too: a place whose
		// builder takes a value is an instantiator of a type that conforms to `Instantiable` by hand, which no type a
		// caller declares can fulfill, since it would declare that conformance again, so no adapter is needed.
		isOptional
			? "\(name).map { .init(\(ReservedName.noScopeArgumentLabel): $0) } ?? \(fillsStruct)"
			: ".init(\(ReservedName.noScopeArgumentLabel): \(name))"
	}
}

/// What a mock root's lowering names that the records of its world read: values of the root's level, which no fact of
/// the world holds, so the world is made with them (`TypeFactsGraph.mockRootNames`). Empty for every production root's world.
struct MockRootNames: Sendable {
	/// - Parameters:
	///   - namesApart: The name the root's level gives each child it names apart, by the child's label and then its
	///     property's type (`MockLowering.Walk.rootRenames`).
	///   - unavailableDependencyOverrides: Each property instantiated only if available that nothing fulfills and that
	///     `mock()` takes an override of, with the override's name
	///     (`MockLowering.RootSignature.unavailableDependencyOverrideNames`).
	///   - passedUpBuilderNames: The name `mock()` binds each builder under that a call of another module's public mock passes
	///     up, by the property the call's leaf receives it as (`MockLowering.RootSignature.passedUpBuilderNames`).
	///   - uncoveredParameterNames: The name of the parameter `mock()` takes as a plain value for each dependency a type of the
	///     tree instantiates that the mock cannot build, by the dependency's property, its label where it is not named apart
	///     (`MockLowering.RootSignature.uncoveredParameters`); a `@Sendable` autoclosure parameter is none.
	///   - edgesConfigurationsLeaveOut: The edges between two types of a cycle that the module's configurations leave out,
	///     so that no configuration holds itself (`ScopeGenerator.MockContext.cycleEdges`): the parent's configuration has
	///     no field for the child. A fact of the module's types together, which no root's world holds.
	///   - placeBuilderBindings: The binding of each place of a seam's own mock from the builder `mock()` takes for it, by the
	///     place's property (`MockLowering.RootSignature.PassedUpBuilder.places`).
	///   - wrapperBindingNames: The name `mock()` binds each lazy wrapper under that it makes of an instance it takes, by the
	///     wrapper's label and then type (`MockLowering.RootSignature.lazilyInstantiatedBindingNamesByLabelAndType`), which
	///     every receive of the wrapper is passed by name.
	///   - loopMembersBoundNowhere: The members of the root's loops of builders that nothing outside their loop reads,
	///     whose function the root declares and whose wrapper it binds nowhere, as the walk writes them
	///     (`ScopeGenerator.loopMembersReadOnlyInsideTheirLoop`).
	///   - filledCallBuilders: The builder `mock()` takes for the places of each hole type and family the root's calls of other
	///     modules' public mocks fill, which each call hands the called builder in place of its fills where it is set
	///     (`MockRootParameters.SeamMockBuilder.filledCallBuilders`).
	///   - receivesPassedNil: The receives only if available in the mock's trees that production passes `nil`, as the mock
	///     root's promotion found them (`DependencyTreeGenerator.receivesPassedNilInMockTree`), which the walk reads from
	///     the mock root's bindings (`NearestDeclarations.binding(_:passingNilTo:)`).
	///   - publicMock: What a public mock's root names beside these (`PublicMockRootNames`); `nil` for an internal mock's.
	init(namesApart: [String: [TypeDescription: String]] = [:], unavailableDependencyOverrides: [(property: Property, name: String)] = [], passedUpBuilderNames: [Property: String] = [:], uncoveredParameterNames: [Property: String] = [:], edgesConfigurationsLeaveOut: Set<ScopeGenerator.CycleEdge> = [], placeBuilderBindings: [Property: MockPlaceBuilderBinding] = [:], wrapperBindingNames: [String: [TypeDescription: String]] = [:], loopMembersBoundNowhere: Set<Property> = [], filledCallBuilders: [MockFilledCallBuilder.Family: MockFilledCallBuilder] = [:], receivesPassedNil: MockReceivesPassedNil = MockReceivesPassedNil(), publicMock: PublicMockRootNames? = nil) {
		self.publicMock = publicMock
		self.receivesPassedNil = receivesPassedNil
		self.loopMembersBoundNowhere = loopMembersBoundNowhere
		self.filledCallBuilders = filledCallBuilders
		self.namesApart = namesApart
		self.edgesConfigurationsLeaveOut = edgesConfigurationsLeaveOut
		self.placeBuilderBindings = placeBuilderBindings
		self.wrapperBindingNames = wrapperBindingNames
		self.passedUpBuilderNames = passedUpBuilderNames
		self.uncoveredParameterNames = uncoveredParameterNames
		unavailableDependencyOverrideNames = Dictionary(unavailableDependencyOverrides.map { ($0.property, $0.name) }) { first, _ in first }
	}

	/// The members of the root's loops of builders whose wrapper the root binds nowhere (`init`'s `loopMembersBoundNowhere`).
	let loopMembersBoundNowhere: Set<Property>

	/// What a public mock's root names that an internal mock's does not (`PublicMockRootNames`); `nil` for an internal
	/// mock's root.
	var publicMock: PublicMockRootNames?

	/// The builder `mock()` takes for the places of a hole type and family its calls fill (`init`'s `filledCallBuilders`).
	let filledCallBuilders: [MockFilledCallBuilder.Family: MockFilledCallBuilder]

	/// The builder `mock()` takes for the places of `family` its calls fill, `nil` where it takes none.
	func filledCallBuilder(of family: MockFilledCallBuilder.Family) -> MockFilledCallBuilder? {
		filledCallBuilders[family]
	}

	/// The name the mock root binds `property` under where it names it apart from a sibling of its label, and `nil`
	/// where the root binds the property under its label or does not bind it.
	func nameApart(of property: Property) -> String? {
		namesApart[property.label]?[property.typeDescription]
	}

	/// Whether production passes `nil` to the receive of `property` only if available that `type` declares wherever `type`
	/// is built beneath the mock root's bindings of the label: a required receive on `type`, or beneath it, pins the
	/// declaration the receive reads to a form it cannot read (`MockReceivesPassedNil.pinnedWhereverBuilt`).
	func passesNilWhereverBuilt(toReceiveOf property: Property, on type: TypeDescription) -> Bool {
		receivesPassedNil.pinnedWhereverBuilt[property.label]?[type]?.contains(property) ?? false
	}

	/// Whether a required receive of `label` above some receive of it only if available pins that receive in the places
	/// beneath it and in no other (`MockReceivesPassedNil.labelsPinnedFromAbove`).
	func pinsFromAbove(label: String) -> Bool {
		receivesPassedNil.labelsPinnedFromAbove.contains(label)
	}

	/// Whether `property` is that of a child the mock root promotes, whose tree production builds above the mocked type,
	/// so that the mocked type's own required receives pin nothing in it (`MockReceivesPassedNil.promotedProperties`).
	func promotes(_ property: Property) -> Bool {
		receivesPassedNil.promotedProperties.contains(property)
	}

	private let receivesPassedNil: MockReceivesPassedNil

	/// Whether the root names apart a child labeled `label`.
	func namesApart(label: String) -> Bool {
		namesApart[label].map { !$0.isEmpty } ?? false
	}

	/// The name of the override `mock()` takes of `property`, one instantiated only if available that nothing fulfills,
	/// and `nil` where it takes none.
	func unavailableDependencyOverrideName(of property: Property) -> String? {
		unavailableDependencyOverrideNames[property]
	}

	/// The edges between two types of a cycle that the module's configurations leave out (`NodeRecords+MockCycle.swift`).
	let edgesConfigurationsLeaveOut: Set<ScopeGenerator.CycleEdge>

	/// The name `mock()` binds the builder under that a call's leaf receives as `property`, and `nil` where `mock()` takes no
	/// builder the leaf receives so.
	func passedUpBuilderName(of property: Property) -> String? {
		passedUpBuilderNames[property]
	}

	/// The name of each value of the root's level a node binds again under its label where it receives it, by label and
	/// then type: each value the root names apart, and each builder a call passes up that `mock()` binds under another name
	/// (`NodeRecords.mockNamesReadApart(in:)`).
	var namesBoundAgain: [String: [TypeDescription: String]] {
		var names = namesApart
		for (property, name) in passedUpBuilderNames where name != property.label {
			names[property.label, default: [:]][property.typeDescription] = name
		}
		return names
	}

	/// The name the root gives each value of its level it names apart, by label and then type.
	var namesApart: [String: [TypeDescription: String]]

	/// The types whose configurations take the `Sendable` form, which stores each field that is no function as a
	/// `@Sendable` closure a construction calls (`ScopeGenerator.MockContext.sendableConfigurationTypeNames`). A fact of
	/// every mock root of the module together, which no root's world holds.
	var sendableConfigurationTypeNames: Set<String> = []

	/// The name of the parameter `mock()` takes as a plain value for `property`, a dependency a type of the tree instantiates
	/// that the mock cannot build, and `nil` where it takes none so.
	func uncoveredParameterName(of property: Property) -> String? {
		uncoveredParameterNames[property]
	}

	/// Whether `mock()` names a parameter it takes for an uncovered dependency apart from the dependency's label.
	var namesUncoveredParameterApart: Bool {
		uncoveredParameterNames.contains { $0.key.label != $0.value }
	}

	/// The labels of the dependencies `mock()` takes as plain values under names apart from their labels.
	var labelsOfUncoveredParametersNamedApart: Set<String> {
		Set(uncoveredParameterNames.filter { $0.key.label != $0.value }.map(\.key.label))
	}

	private let uncoveredParameterNames: [Property: String]

	/// The name `mock()` binds each lazy wrapper under that it makes of an instance it takes, by label and then type, which
	/// a node passes every receive of the wrapper (`NodeRecords.mockNamesReadApart(in:)`).
	let wrapperBindingNames: [String: [TypeDescription: String]]

	/// The binding of `property`, a place of a seam's own mock, from the builder `mock()` takes for it, and `nil` where
	/// `mock()` takes no builder that builds it.
	func placeBuilderBinding(of property: Property) -> MockPlaceBuilderBinding? {
		placeBuilderBindings[property]
	}

	private let placeBuilderBindings: [Property: MockPlaceBuilderBinding]

	private let passedUpBuilderNames: [Property: String]
	private let unavailableDependencyOverrideNames: [Property: String]
}

extension NodeRecords {
	/// The refusal `declaration`, a node of a mock root's world, holds for a label the root names apart, or none.
	///
	/// A mock root promotes each form of a label its tree receives and names the forms apart
	/// (`ScopeGenerator.disambiguatePropertyLabels(forProperties:besideParametersKeepingTheirLabels:reservedNames:)`), and
	/// names apart a parameter of `mock()` or an override beside another form of its label, so the override of such a child
	/// is the root's field under the name, and each type that receives the label where no declaration between hides it binds
	/// the name again under the label at the top of its function (`mockNamesReadApart(in:)`). Refused, and left to the
	/// walk: two children of one label under any other node, or under a root that was handed no name for one. A child of the
	/// root named apart that another parent builds, as a cycle's function does, is bound under its label in that parent's
	/// body, and its override read from that parent's configuration under the label (`mockPlacedRecord(_:of:builtBy:in:)`). A rename beneath the root reads the nearest declaration of its
	/// fulfilling label, a required receive bound again above it included (`OnlyIfAvailableAnswers`), and a receive of that
	/// label beside it is handed to the construction by name (`MockNamesReadApart.passReceivesByName(readByRenamesFoundBy:)`). A child of the root named apart whose property is optional is bound under the name with that property's
	/// type, as the walk binds it. A receive of the label only if available reads the name, bound
	/// again, where it is available, and `nil` otherwise (`mockNamesReadApart(in:)`); where a required receive of another
	/// form pins the label from above (`MockRootNames.pinsFromAbove(label:)`), `OnlyIfAvailableAnswers` judge each call, and
	/// a function called both beneath the pin and away from it takes the name as a parameter
	/// (`MockNamesReadApart.bindNamesToNil(beneathPinsFoundBy:in:)`).
	static func refusalOfNamingApart(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> NodeRecordRefusal? {
		let mockRootNames = world.mockRootNames
		var labels = Set<String>()
		for child in world.edges(from: declaration) {
			guard let property = world.property(of: child), !labels.insert(property.label).inserted else { continue }
			// Both children of the label are named apart, or neither is.
			guard declaration == world.rootDeclaration, mockRootNames.namesApart(label: property.label) else { return .mockOverrideNotParentField }
		}
		// Beneath the root, a receive only if available reads the name or `nil`, as `OnlyIfAvailableAnswers` find it for every
		// call; a rename reads its fulfilling label by name, so a receive of that label beside it is handed to the
		// construction by name, not bound again, unless the rename is bound to `nil`
		// (`MockNamesReadApart.passReceivesByName(readByRenamesFoundBy:)`); a declaration of the label hides the name from
		// what the node builds (`mockNamesReadApart(in:)`).
		return declaration == world.rootDeclaration ? refusalOfOrderingRootChildren(in: world) : nil
	}

	/// The refusal a mock root's world holds where its children's order, and with it the order of `mock()`'s overrides,
	/// may not be the walk's, or none. The walk orders the root's children by what their trees read, and a receive the mock
	/// passes `nil` reads nothing, while the world orders them by every receive. So where a child the root names apart under
	/// a label pinned from above is built before an earlier child, and neither that child's tree nor an earlier one's
	/// requires it, the world may have moved it ahead for a receive of the label only if available, which the walk passes
	/// `nil`.
	private static func refusalOfOrderingRootChildren(in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> NodeRecordRefusal? {
		let mockRootNames = world.mockRootNames
		let children = Array(world.edges(from: world.rootDeclaration))
		let edgeFacts = world.edgeFacts(from: world.rootDeclaration)
		var requiredReceivesByChild = [Set<Property>?](repeating: nil, count: children.count)
		for (laterIndex, later) in children.enumerated() {
			guard let property = world.property(of: later), mockRootNames.nameApart(of: property) != nil, mockRootNames.pinsFromAbove(label: property.label) else { continue }
			var isRequiredAbove = false
			for earlierIndex in 0..<laterIndex {
				let required = requiredReceivesByChild[earlierIndex] ?? requiredReceives(beneath: children[earlierIndex], in: world)
				requiredReceivesByChild[earlierIndex] = required
				isRequiredAbove = isRequiredAbove || required.contains(property)
				guard isRequiredAbove || edgeFacts[edgeFacts.startIndex + laterIndex].buildPosition > edgeFacts[edgeFacts.startIndex + earlierIndex].buildPosition else {
					return .mockOverrideNotParentField
				}
			}
		}
		return nil
	}

	/// The properties the types of `declaration`'s tree, its own included, receive and require.
	private static func requiredReceives(beneath declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> Set<Property> {
		var received = Set<Property>()
		var visited: Set<DeclarationID> = [declaration]
		var declarationsToVisit = [declaration]
		while let next = declarationsToVisit.popLast() {
			for dependency in world.scope(of: next).instantiable.dependencies where dependency.source == .received(onlyIfAvailable: false) {
				received.insert(dependency.property)
			}
			for child in world.edges(from: next) where visited.insert(child).inserted {
				declarationsToVisit.append(child)
			}
		}
		return received
	}
}

extension NodeRecords {
	/// The name the mock root binds and overrides `declaration`, a child of its level, under, where it names the child apart
	/// (`MockRootNames.nameApart(of:)`); `nil` for any other declaration. The name is the root's: another body that builds
	/// the same declaration, as a cycle's function does, binds it under its label and reads it from that body's
	/// configuration, which holds the label (`mockRecord(_:boundUnderLabelOf:)`), as the walk does.
	static func mockRootChildNameApart(of declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> String? {
		guard world.edges(from: world.rootDeclaration).contains(declaration) else { return nil }
		return world.property(of: declaration).flatMap(world.mockRootNames.nameApart(of:))
	}

	/// The name `declaration` is bound, and overridden, under in the body of `parent`'s place: the name apart the mock root
	/// gives it in the root's own body, and its label in any other (`mockRootChildNameApart(of:in:)`).
	static func mockBindingName(of declaration: DeclarationID, record: BuiltPlaceRecord, inBodyOf parent: DeclarationID, in world: some NodeRecordVariantFacts) -> String {
		guard parent != world.rootDeclaration, mockRootChildNameApart(of: declaration, in: world) != nil, let property = world.property(of: declaration) else { return record.property.label }
		return property.label
	}

	/// `built`, the record of `declaration` placed in the body of `parent`'s place, as that body holds it: a child the mock
	/// root names apart is bound under its label beneath any other parent (`mockBindingName(of:record:inBodyOf:in:)`), and a
	/// call of another module's public mock reads its overrides as `parent`'s configuration holds them
	/// (`mockPublicMockCall(_:of:builtBy:in:)`).
	static func mockPlacedRecord(_ built: BuiltPlaceRecord, of declaration: DeclarationID, builtBy parent: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> BuiltPlaceRecord {
		let placed = mockPublicMockCall(built, of: declaration, builtBy: parent, in: world)
		let label = mockBindingName(of: declaration, record: placed, inBodyOf: parent, in: world)
		return label == placed.property.label ? placed : mockRecord(placed, boundUnder: label)
	}

	/// Whether the bodies of `parent`'s and `otherParent`'s places hold `built`, the record of `declaration`, alike
	/// (`mockPlacedRecord(_:of:builtBy:in:)`), where both hand its function the same overrides.
	static func mockPlacesRecordAlike(_ built: BuiltPlaceRecord, of declaration: DeclarationID, builtBy parent: DeclarationID, as otherParent: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> Bool {
		let placesNameApartAlike = mockRootChildNameApart(of: declaration, in: world) == nil || (parent == world.rootDeclaration) == (otherParent == world.rootDeclaration)
		let readsOverridesAlike = !built.target.isPublicMockCall || parentHoldsOverridesOfSendableForm(parent, in: world) == parentHoldsOverridesOfSendableForm(otherParent, in: world)
		return placesNameApartAlike && readsOverridesAlike
	}

	/// `record`, bound under `label` in place of the name apart it was made under, as the walk binds it in a body other than
	/// the root's: built in a function named after the label, reading the field of its configuration the label names. It is
	/// a node of its own, since the layout spells a node's binding and function once for every place that shares it.
	private static func mockRecord(_ record: BuiltPlaceRecord, boundUnder label: String) -> BuiltPlaceRecord {
		let nameApart = record.property.label
		func renamed(_ value: ValuePath) -> ValuePath {
			guard case let .memberRead(name, base) = value, name == nameApart else { return value }
			return .member(label, of: base.value)
		}
		var renamedRecord = record
		renamedRecord.property = Property(label: label, typeDescription: record.property.typeDescription)
		renamedRecord.functionName = ScopeGenerator.functionName(toBuildPropertyNamed: label)
		renamedRecord.node = PlanNode()
		if let sharingFields = record.sharingFields {
			renamedRecord.sharingFields = PlaceSharingFields(
				passedArguments: sharingFields.passedArguments.map { argument in
					var handed = PassedArgument(parameterName: argument.parameterName, type: argument.type, value: renamed(argument.value), staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions)
					handed.bindsBeforeCall = argument.bindsBeforeCall
					return handed
				},
				constructionValue: sharingFields.constructionValue.map { ConstructionValue(value: renamed($0.value), resultWrapper: $0.resultWrapper) },
				alternatives: sharingFields.alternatives.map { alternative in
					ConstructionAlternative(closure: renamed(alternative.closure), bindingName: alternative.bindingName, requiresAbsent: alternative.requiresAbsent.map(renamed), use: alternative.use, resultWrapper: alternative.resultWrapper)
				},
				argumentValues: sharingFields.argumentValues.mapValues(renamed),
				functionReturnType: sharingFields.functionReturnType,
			)
		}
		return renamedRecord
	}
}

extension NodeRecords {
	/// `receivesBoundAgain`, a node's receives the mock root names apart, less those its function takes as
	/// `cycleParameters`, and `callCycleArguments`, what its place's own call hands those parameters, with each such receive
	/// handed the name apart it would have been bound from: the walk's function takes the label where a place between it
	/// and a call that closes a cycle on it declares the label again, so that call hands that place's value, and the place's
	/// own call hands the value the root binds apart (`MockLowering.Walk`'s cycle parameters).
	static func mockReceivesTakenByCycleParameters(
		_ receivesBoundAgain: [MockReceiveBoundAgain],
		cycleParameters: [Property],
		callCycleArguments: [PlaceRead],
	) -> (receivesBoundAgain: [MockReceiveBoundAgain], callCycleArguments: [PlaceRead]) {
		guard !cycleParameters.isEmpty, !receivesBoundAgain.isEmpty else { return (receivesBoundAgain, callCycleArguments) }
		var nameApartByLabel = [String: Property]()
		for receive in receivesBoundAgain where cycleParameters.contains(where: { $0.label == receive.property.label }) {
			guard let nameApart = receive.nameApart else { continue }
			nameApartByLabel[receive.property.label] = nameApart
		}
		guard !nameApartByLabel.isEmpty else { return (receivesBoundAgain, callCycleArguments) }
		return (
			receivesBoundAgain.filter { nameApartByLabel[$0.property.label] == nil },
			callCycleArguments.map { argument in
				guard let nameApart = nameApartByLabel[argument.argumentLabel] else { return argument }
				return PlaceRead(argumentLabel: argument.argumentLabel, label: nameApart.label, property: Property(label: nameApart.label, typeDescription: argument.property.typeDescription), source: .binding(label: nameApart.label))
			},
		)
	}
}
