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
	///   - uncoveredAutoclosureBindings: The binding of each dependency `mock()` takes as a `@Sendable` autoclosure, from the
	///     local `mock()` reads it into, by the dependency's property (`MockLowering.RootSignature.uncoveredAutoclosureBindings`).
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
	///   - flatReceivedParameterNames: The name an internal mock takes each value its tree receives that it cannot build
	///     under, as a flat parameter of `mock()`, by the parameter's property unwrapped
	///     (`MockLowering.RootSignature.flatReceivedParameters`), which a call of another module's public mock at the root's
	///     level that receives the label only if available is passed where nothing above the call declares the label.
	///   - publicMock: What a public mock's root names beside these (`PublicMockRootNames`); `nil` for an internal mock's.
	///   - onlyIfAvailableOverrideNames: The name an internal mock binds each override of what its tree receives only if
	///     available under before its nodes, by the label of the property it overrides
	///     (`MockLowering.RootSignature.onlyIfAvailableOverrides`), which a call of another module's public mock at the
	///     root's level is passed where nothing above the call declares the label.
	init(namesApart: [String: [TypeDescription: String]] = [:], unavailableDependencyOverrides: [(property: Property, name: String)] = [], onlyIfAvailableOverrideNames: [String: String] = [:], flatReceivedParameterNames: [Property: String] = [:], passedUpBuilderNames: [Property: String] = [:], uncoveredParameterNames: [Property: String] = [:], edgesConfigurationsLeaveOut: Set<ScopeGenerator.CycleEdge> = [], placeBuilderBindings: [Property: MockPlaceBuilderBinding] = [:], uncoveredAutoclosureBindings: [Property: MockPlaceBuilderBinding] = [:], wrapperBindingNames: [String: [TypeDescription: String]] = [:], loopMembersBoundNowhere: Set<Property> = [], filledCallBuilders: [MockFilledCallBuilder.Family: MockFilledCallBuilder] = [:], receivesPassedNil: MockReceivesPassedNil = MockReceivesPassedNil(), publicMock: PublicMockRootNames? = nil) {
		self.publicMock = publicMock
		self.onlyIfAvailableOverrideNames = onlyIfAvailableOverrideNames
		self.flatReceivedParameterNames = flatReceivedParameterNames
		self.receivesPassedNil = receivesPassedNil
		self.loopMembersBoundNowhere = loopMembersBoundNowhere
		self.filledCallBuilders = filledCallBuilders
		self.namesApart = namesApart
		self.edgesConfigurationsLeaveOut = edgesConfigurationsLeaveOut
		self.placeBuilderBindings = placeBuilderBindings
		self.uncoveredAutoclosureBindings = uncoveredAutoclosureBindings
		self.wrapperBindingNames = wrapperBindingNames
		self.passedUpBuilderNames = passedUpBuilderNames
		self.uncoveredParameterNames = uncoveredParameterNames
		unavailableDependencyOverrideNames = Dictionary(unavailableDependencyOverrides.map { ($0.property, $0.name) }) { first, _ in first }
	}

	/// The name of each override of what an internal mock's tree receives only if available that it binds before its nodes,
	/// by label (`init`'s `onlyIfAvailableOverrideNames`).
	let onlyIfAvailableOverrideNames: [String: String]

	/// The labels an internal mock takes no override or parameter of, though only calls of other modules' public mocks
	/// receive them, since a call reads each inside a `@Sendable` function, so every call passes `nil`
	/// (`MockLowering.RootSignature.labelsPassedNilByPublicMockCalls`).
	var labelsPassedNilByPublicMockCalls = Set<String>()

	/// The name of each flat parameter an internal mock takes, by its property unwrapped (`init`'s
	/// `flatReceivedParameterNames`).
	let flatReceivedParameterNames: [Property: String]

	/// The members of the root's loops of builders whose wrapper the root binds nowhere (`init`'s `loopMembersBoundNowhere`).
	let loopMembersBoundNowhere: Set<Property>

	/// What a public mock's root names that an internal mock's does not (`PublicMockRootNames`); `nil` for an internal
	/// mock's root.
	var publicMock: PublicMockRootNames?

	/// The builder `mock()` takes for the places of a hole type and family its calls fill (`init`'s `filledCallBuilders`).
	var filledCallBuilders: [MockFilledCallBuilder.Family: MockFilledCallBuilder]

	/// The builder `mock()` takes for each place of another module's public mock its world builds inline, by declaration
	/// (`MockLowering.inlinePlaceBuilders(in:filledCallBuilders:foreignPublicMocks:)`); empty for every other world.
	var inlinePlaceBuilders = [DeclarationID: MockFilledCallBuilder]()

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
	/// builder the leaf receives so. A call inside a fill passes its builder up as a flat received parameter of `mock()`,
	/// which `mock()` takes under the leaf's label (`flatReceivedParameterNames`).
	func passedUpBuilderName(of property: Property) -> String? {
		passedUpBuilderNames[property] ?? flatReceivedParameterNames[property.asUnwrappedProperty].flatMap { $0 == property.label ? $0 : nil }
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

	/// What the mock's body is declared inside, the nearest declarations of their labels where no declaration of the world
	/// is (`MockLowering.nodeRecordsMockStatements`): `mock()`'s parameters and what the root binds before its nodes. A fill
	/// of a call of another module's public mock, declared in the body, captures one it reads, as the walk's fill does
	/// (`FillCallerSources`). A fact of the root's lowering, which its world does not hold.
	var outerDeclarations: [Property] = []

	/// The name of the parameter `mock()` takes as a plain value for `property`, a dependency a type of the tree instantiates
	/// that the mock cannot build, and `nil` where it takes none so.
	func uncoveredParameterName(of property: Property) -> String? {
		uncoveredParameterNames[property]
	}

	/// Whether a node's construction reads a dependency `mock()` takes under a name apart from its label
	/// (`labelsOfUncoveredParametersNamedApart`).
	var namesUncoveredParameterApart: Bool {
		!labelsOfUncoveredParametersNamedApart.isEmpty
	}

	/// The labels of the dependencies `mock()` takes that a node's construction reads under names apart from their labels:
	/// a parameter taken as a plain value, or the local a node binds of a `@Sendable` autoclosure parameter
	/// (`NodeRecords.uncoveredArgumentNames(of:in:)`).
	var labelsOfUncoveredParametersNamedApart: Set<String> {
		Set(uncoveredParameterNames.filter { $0.key.label != $0.value }.map(\.key.label))
			.union(uncoveredAutoclosureBindings.filter { $0.key.label != $0.value.property.label }.map(\.key.label))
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

	/// The binding of `property`, a dependency `mock()` takes as a `@Sendable` autoclosure, from the local `mock()` reads it
	/// into, and `nil` where `mock()` takes no such parameter for it.
	func uncoveredAutoclosureBinding(of property: Property) -> MockPlaceBuilderBinding? {
		uncoveredAutoclosureBindings[property]
	}

	private let uncoveredAutoclosureBindings: [Property: MockPlaceBuilderBinding]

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
	/// walk: two children of one label under any other node, or under a root that was handed no name for one. A rename of the label reads
	/// the name where its scope sees it (`mockNamesReadApart(in:)`). A receive of the label only if available reads the name, bound
	/// again, where it is available, and `nil` otherwise (`mockNamesReadApart(in:)`); where a required receive of another
	/// form pins the label from above (`MockRootNames.pinsFromAbove(label:)`), `OnlyIfAvailableAnswers` judge each call, and
	/// a function called both beneath the pin and away from it takes the name as a parameter
	/// (`MockNamesReadApart.bindNamesToNil(beneathPinsFoundBy:in:)`). The root's children are built in the walk's order, a
	/// child named apart under a pinned label included, since the world orders the root's level with the mock root's pins
	/// applied (`TypeFactsGraph.rootLevelReceives(of:…)`), so a receive the mock passes `nil` orders no sibling.
	static func refusalOfNamingApart(_ declaration: DeclarationID, in world: some NodeRecordSources) -> NodeRecordRefusal? {
		let rootLevelNames = world.rootLevelNames
		var labels = Set<String>()
		for child in world.edges(from: declaration) {
			guard let property = world.property(of: child) else { continue }
			// A record binds and overrides a child the root names apart under that name wherever the child is built. Another
			// parent that builds the same declaration in line, as a cycle's function does, reads its override from that
			// parent's configuration, which holds the bare label: the walk names the child apart only in the root's own body.
			// A cycle that closes on the child calls the root's function, which reads the root's name. Only a whole world
			// holds the root, so only its edges are read: a row of the mock worlds' shared graph holds none (`MockWorldsTable`).
			guard declaration != world.rootDeclaration || rootLevelNames.nameApart(of: property) == nil || world.parents(of: child).allSatisfy({ parent in
				parent.parent == world.rootDeclaration || world.wholeWorld?.edgeFacts(from: parent.parent).contains { $0.child == child && $0.isCallEdge } == true
			}) else { return refusal(at: .childNamedApartBuiltByAnotherParent, in: world) }
			guard !labels.insert(property.label).inserted else { continue }
			// Both children of the label are named apart, or neither is.
			guard declaration == world.rootDeclaration, rootLevelNames.namesApart(label: property.label) else { return .mockOverrideNotParentField }
		}
		guard declaration != world.rootDeclaration else { return nil }
		for dependency in world.scope(of: declaration).instantiable.dependencies {
			switch dependency.source {
			case .received:
				// A receive only if available reads the name or `nil`, as `OnlyIfAvailableAnswers` find it for every call.
				break
			case .aliased, .instantiated, .forwarded:
				// A declaration of the label hides the name from what the node builds, and a rename reads its fulfilling label by
				// the name where its scope sees it (`mockNamesReadApart(in:)`).
				break
			}
		}
		return nil
	}

	/// The refusal of `site`, handed to a test that observes the sites (`NodeRecordRefusalSiteObservation`).
	private static func refusal(at site: NodeRecordRefusalSite, in world: some NodeRecordVariantFacts) -> NodeRecordRefusal {
		NodeRecordRefusalSiteObservation.observe(in: world, sites: [site])
		return site.refusal
	}
}
