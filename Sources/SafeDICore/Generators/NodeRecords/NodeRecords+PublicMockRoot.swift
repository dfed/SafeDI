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

/// What a public mock's root names that the records of its world read, where an internal mock's root names nothing of
/// the kind (`MockRootNames.publicMock`).
///
/// A public mock's body differs from an internal mock's where its nodes read it: a configured node is built by its type's
/// construction function (`Type.__safeDI_init(…, safeDIBuilder:)`, `MockLowering.PublicConstructionRecord`), handed the
/// builder of its module-level configuration (`__safeDI_<Module>_<Type>_MockConfiguration`), which is the type its
/// function takes its overrides as; and a child the root promotes reads first the value `mock()`'s caller passes for it
/// (`if let x { x } else …`). Every function is handed its overrides as an argument, as an internal mock's records hand
/// them, where the walk's tree captures each node's path from `safeDIOverrides`: numbered difference 48.
struct PublicMockRootNames: Sendable {
	/// The name of each configured type's module-level configuration, by concrete type
	/// (`PublicMockContext.configurationTypeNameByType`).
	let configurationTypeNameByType: [TypeDescription: String]
	/// The children the root promotes, which read the value `mock()` takes for them first (`publicMockPromotedProperties(of:among:)`).
	let promotedProperties: Set<Property>
	/// The parameter `mock()` takes for a promoted child where it is not the child's binding name
	/// (`PublicMockPlan.promotedParameterNames`).
	let promotedParameterNames: [Property: String]
	/// The values the tree receives by value whose wrapper `mock()` takes in their place, which the tree reads as the
	/// wrapper's instance (`MockLowering.RootSignature.instancesReadThroughWrapperParameters`).
	let instancesReadThroughWrapperParameters: Set<Property>

	/// The module-level configuration of `type`, a configured type, as a node's function takes it.
	func configurationType(of type: TypeDescription) -> TypeDescription? {
		configurationTypeNameByType[type].map { .simple(name: $0) }
	}
}

extension NodeRecords {
	/// Throws `publicMockForm` where a node of a public mock's world built in a `@Sendable` function of its own that
	/// captures the local its override is read into (`capturesOverridesLocal(_:in:)`) hands a configured child it shares
	/// with another parent that local's field of it (`mockOverridesOfChildren(of:in:slots:)`), as the argument of the
	/// function both parents call, where a cycle reaches the child or a parent (otherwise each parent hands the child the
	/// locals of its own extraction, `isSharedChildOfSendableFunction(_:in:)`). A public mock binds no such local: its
	/// configurations are not `Sendable`, so the walk reads each field into a local of its own before the function, which
	/// the records do not yet hand that call. A node that reads the configuration the places its world's cycles enter are
	/// handed with (`readsConfigurationOfEnteredPlaces(_:slots:)`) hands the child that configuration's member, as each
	/// parent's body hands its own. A call of another module's public mock that fills nothing is written in each parent's
	/// body, the `@Sendable` function's reading the override closure its extraction binds a local of
	/// (`publicMockOverrideLocalOfNodeBuiltAgain`), so it is no such child.
	static func checkPublicMockSharedChildrenOfSendableFunctions(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots?) throws(NodeRecordRefusal) {
		guard world.mockRootNames.publicMock != nil else { return }
		for parent in 1..<DeclarationID(world.declarationCount) where !readsConfigurationOfEnteredPlaces(parent, slots: slots) && handsSharedConfiguredChildTheLocalItCaptures(parent, in: world) {
			throw .publicMockForm
		}
	}

	/// The members a public mock's root promotes of a loop of builders that a parent other than the root builds together
	/// with another member of the loop that makes it again. The walk builds that parent's copy of the loop apart from the
	/// root's: there the other member makes again the parent's own, where in the root's copy it reads the wrapper `mock()`
	/// takes. The records build every copy with the same functions, which do not yet tell the copies apart, so the places of
	/// such a member keep one view, which the first spells (`MockLoopLevels.promotedMembersBuiltApartWithMates`).
	static func publicMockPromotedLoopMembersBuiltApartWithMates(in world: some NodeRecordVariantFacts & NodeRecordParentFacts & NodeRecordLoopFacts, levels: MockLoopLevels) -> Set<DeclarationID> {
		guard let publicMock = world.mockRootNames.publicMock, let loopsOfBuilders = world.loopsOfBuilders else { return [] }
		var members = Set<DeclarationID>()
		for member in world.edges(from: world.rootDeclaration) where world.property(of: member).map(publicMock.promotedProperties.contains) == true {
			let matesMakingItAgain = (levels.componentByMember[member] ?? []).filter { $0 != member && loopsOfBuilders.madeAgain(from: $0).contains(member) }
			for parent in world.parents(of: member).map(\.parent) where parent != world.rootDeclaration && matesMakingItAgain.contains(where: world.edges(from: parent).contains) {
				members.insert(member)
			}
		}
		return members
	}

	/// The variants of the members a public mock's root promotes, of loops of builders, that a parent other than the root
	/// calls too: a function the root's place and that parent's both call, which builds afresh where it makes its member
	/// again, as the walk's copy in that parent does (`MockLoopLevels.promotedMemberVariantsAnotherParentCalls`).
	static func publicMockPromotedLoopMemberVariantsAnotherParentCalls(in world: some NodeRecordVariantFacts & NodeRecordCallSources & NodeRecordVariantCount) -> Set<VariantID> {
		guard let publicMock = world.mockRootNames.publicMock else { return [] }
		var variants = Set<VariantID>()
		for caller in 0..<VariantID(world.variantCount) where world.declaration(of: caller) != world.rootDeclaration {
			for callee in world.calls(of: caller) where world.edges(from: world.rootDeclaration).contains(world.declaration(of: callee)) && world.property(of: world.declaration(of: callee)).map(publicMock.promotedProperties.contains) == true {
				variants.insert(callee)
			}
		}
		return variants
	}

	/// Whether `parent`, a node other than the root built in a `@Sendable` function of its own that captures the local its
	/// override is read into, builds a configured child that a parent outside every `@Sendable` function builds too, and
	/// that is not built in an extraction of each parent (`isBuiltInExtractionOfEachParent(_:in:)`). A place and a fill read
	/// no field of their parent's configuration: a place is built from the builder of its level, and a fill is built in
	/// the function of the call that takes it, reading no override (`isConfigured(_:in:)`), so the walk binds no local
	/// for either and the records hand it none.
	private static func handsSharedConfiguredChildTheLocalItCaptures(_ parent: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		guard parent != world.rootDeclaration, isBuiltInSendableFunction(parent, in: world), capturesOverridesLocal(parent, in: world) else { return false }
		return world.edges(from: parent).contains { child in
			!isPublicMockCallWrittenInEachParent(child, in: world) && isConfigured(child, in: world) && world.kind(of: child) != .hole && world.construction(of: child) != .fill && !world.hasExactlyOneParent(child) && world.parents(of: child).contains(where: { !isBuiltInSendableFunction($0.parent, in: world) }) && !isBuiltInExtractionOfEachParent(child, in: world)
		}
	}

	/// Whether `declaration` is a call of another module's public mock that fills no place, which each parent's body
	/// writes, reading the called mock's overrides as that body holds them (`callReadingOverrides(of:declaration:placedBy:in:)`).
	private static func isPublicMockCallWrittenInEachParent(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> Bool {
		world.construction(of: declaration) == .publicMockCall && world.scope(of: declaration).holeArguments.isEmpty
	}

	/// `record`, the record of a configured node of a public mock's world, built by its type's construction function
	/// (`MockLowering.PublicConstructionRecord`), `__safeDI_mock` where `usesMockInitializer` says the node is built with
	/// its hand-written mock, else `__safeDI_init`: the function takes the construction's arguments by their inner labels,
	/// then `builderValue`, the builder of its configuration, and itself calls the builder where it is set, so the node
	/// tries no closure first.
	static func publicMockConstruction(of record: BuiltPlaceRecord, instantiable: Instantiable, usesMockInitializer: Bool, builderValue: ValuePath) -> BuiltPlaceRecord {
		var record = record
		let construction = ScopeGenerator.MockConstruction(instantiable: instantiable, useMockInitializer: usesMockInitializer, builderTypesDeclaredEscaping: [])
		record.target = .mock(instantiable.concreteInstantiable, name: usesMockInitializer ? ReservedName.publicMockFunctionName : MockLowering.PublicConstructionRecord.initializerFunctionName)
		record.arguments = zip(record.arguments, construction.callSiteArguments).map { read, argument in
			PlaceRead(argumentLabel: argument.innerLabel, label: read.label, property: read.property, source: read.source, staysOutsideSendableFunctions: read.staysOutsideSendableFunctions)
		}
		let builderName = ReservedName.configurationBuilderPropertyName
		record.argumentValues[record.arguments.count] = builderValue
		record.arguments.append(PlaceRead(argumentLabel: builderName, label: builderName, property: Property(label: builderName, typeDescription: .simple(name: builderName)), source: .binding(label: builderName)))
		record.alternatives = []
		return record
	}

	/// `record`, a public mock's construction (`publicMockConstruction(of:instantiable:usesMockInitializer:builderValue:)`)
	/// of a node whose place may be entered left out, reading, where `isLeftOut` holds, each of `fieldArguments` as a
	/// construction with no configuration reads it (its type's default provider, else `nil`, which the construction
	/// function leaves to the initializer's default) and no builder, else what the configuration holds. Each build
	/// evaluates the defaults again, as 2.4.5's walk does.
	static func publicMockConstruction(of record: BuiltPlaceRecord, readingDefaultsWhere isLeftOut: ValuePath, fieldArguments: [(position: Int, argument: Initializer.Argument)], instantiable: Instantiable, usesMockInitializer: Bool) -> BuiltPlaceRecord {
		var record = record
		let construction = ScopeGenerator.MockConstruction(instantiable: instantiable, useMockInitializer: usesMockInitializer, builderTypesDeclaredEscaping: [])
		func readingDefaultWhereLeftOut(_ value: ValuePath?, default defaultValue: String) -> ValuePath? {
			value.map { .spliced([.value(isLeftOut), .text(" ? \(defaultValue) : "), .value($0)]) }
		}
		for (position, argument) in fieldArguments {
			let hasProvider = construction.defaultParameters.first { $0.label == argument.label }
				.map { MockLowering.DefaultField(of: $0, handWrittenMockDefaultParameters: []).hasPublicProvider } ?? false
			record.argumentValues[position] = readingDefaultWhereLeftOut(record.argumentValues[position], default: hasProvider ? MockLowering.publicProviderRead(of: instantiable.concreteInstantiable, label: argument.label) : "nil")
		}
		let builderPosition = record.arguments.count - 1
		record.argumentValues[builderPosition] = readingDefaultWhereLeftOut(record.argumentValues[builderPosition], default: "nil")
		return record
	}

	/// The alternative a child a public mock's root promotes tries before every other: the value `mock()` takes for it,
	/// under `name`, of `type`'s optional form.
	static func publicMockPromotedAlternative(named name: String, of type: TypeDescription) -> ConstructionAlternative {
		ConstructionAlternative(
			closure: .read(PlaceRead(argumentLabel: name, label: name, property: Property(label: name, typeDescription: .optional(type)), source: .binding(label: name))),
			bindingName: name,
			requiresAbsent: [],
			use: .boundValue,
			resultWrapper: nil,
		)
	}

	/// The locals the `@Sendable` function of `declaration`, a configured node of a public mock's world built as the
	/// property labeled `label`, reads in place of its configuration, each with the
	/// member of the configuration its parent's body binds it to before the function, as the walk names and binds them:
	/// each field its construction takes, `<function>__<label>_<field>`, then the configuration's builder,
	/// `<function>__safeDIBuilder`.
	static func publicMockSendableLocals(of declaration: DeclarationID, labeled label: String, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> [(local: PlaceRead, member: String)] {
		let functionName = ScopeGenerator.functionName(toBuildPropertyNamed: label)
		// Each local is typed as the `Sendable` form of the configuration holds its member, which a function that reads it
		// declares where the layout hands it the local as a parameter (`publicMockActorLocals(of:startedBy:in:)`).
		var locals = mockConfigurationFieldArguments(of: declaration, in: world).map { _, argument in
			let name = "\(functionName)__\(label)_\(argument.label)".spelledAsJoinedIdentifier
			let type = MockLowering.closureTaken(forAutoclosureReturning: publicSendableMemberValueType(of: argument.typeDescription.strippingEscaping), isSendable: true)
			return (PlaceRead(argumentLabel: name, label: name, property: Property(label: name, typeDescription: type), source: .binding(label: name)), argument.label)
		}
		let builderName = ReservedName.configurationBuilderPropertyName
		let builderLocalName = "\(functionName)__\(builderName)".spelledAsJoinedIdentifier
		let instantiable = world.scope(of: declaration).instantiable
		let builderParameters = MockLowering.BuilderParameters(of: instantiable, usesMockInitializer: usesHandWrittenMock(declaration, in: world))
		let builderType = TypeDescription.unknown(text: "(@Sendable \(builderParameters.closureType(returning: instantiable.concreteInstantiable.asSource)))?")
		locals.append((PlaceRead(argumentLabel: builderLocalName, label: builderLocalName, property: Property(label: builderLocalName, typeDescription: builderType), source: .binding(label: builderLocalName)), builderName))
		return locals
	}

	/// The places that bind the locals of `declaration`'s `@Sendable` function (`publicMockSendableLocals(of:labeled:in:)`)
	/// before it, where `declaration` is a configured node of a public mock's world built in one, and `nil` for any other
	/// node: each bound to its member of the field of its parent's overrides under its label, built in place.
	/// - Parameter sendableAutoclosureExtractionStartByDeclaration: By declaration, the node that starts the extraction whose
	///   locals it reads (`checkSendableAutoclosureExtractions(in:slots:)`).
	static func publicMockSendableBindingPlaces(of declaration: DeclarationID, record: PlaceRecord, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots?, sendableAutoclosureExtractionStartByDeclaration: [DeclarationID?]?, callsNothingConfigures: Set<DeclarationID> = []) -> [BuiltPlaceRecord]? {
		// A node of an extraction for an actor's argument reads locals its starting node's parent binds before it, as does an
		// internal mock's node that passes a field to a `@Sendable` `@autoclosure` (`startsSendableAutoclosureExtraction(_:in:)`),
		// unless it keeps no extraction and is handed its fields as arguments instead, so reads no local.
		if startsSendableAutoclosureExtraction(declaration, in: world) {
			guard sendableAutoclosureExtractionStartByDeclaration?[Int(declaration)] == declaration else { return [] }
			return publicMockActorExtractionLocals(startedBy: declaration, in: world, slots: slots).map { mockOverridesBinding(of: $0.local, to: $0.value) }
		}
		if let start = publicMockActorExtractionStart(of: declaration, in: world) {
			return start == declaration ? publicMockActorExtractionLocals(startedBy: start, in: world, slots: slots, callsNothingConfigures: callsNothingConfigures).map { mockOverridesBinding(of: $0.local, to: $0.value) } : []
		}
		// A call through which the root passes a place up has no member (`isCallNothingConfigures(_:in:)`), so no local. Nor
		// does any call of another module's public mock read a member of its field: it reads the field whole, the called
		// mock's `SafeDIOverrides` or a closure that builds the called type (`publicMockCallClaim(of:in:filledCalls:)`).
		guard world.mockRootNames.publicMock != nil, case let .built(built) = record, built.isSendable, world.scope(of: declaration).publicMockCall == nil, isOverriddenByConfiguration(declaration, in: world), !publicMockRootPassesPlaceUp(through: declaration, in: world) else { return nil }
		let field = mockConfigurationField(named: built.property.label)
		return publicMockSendableLocals(of: declaration, labeled: built.property.label, in: world).map { local, member in
			mockOverridesBinding(of: local, to: .member(member, of: field))
		}
	}

	/// The value of the field `argument` of a public mock's configuration that `local` holds (`publicMockSendableLocals(of:labeled:in:)`),
	/// read as `mockConfigurationFieldValue(of:readFrom:storesFieldsAsClosures:)` reads the field: called where the
	/// configuration stores it as a closure (`mockConfigurationStoresAsClosure(_:storesFieldsAsClosures:)`).
	static func publicMockSendableFieldValue(of argument: Initializer.Argument, readFrom local: PlaceRead, storesFieldsAsClosures: Bool) -> ValuePath {
		mockConfigurationStoresAsClosure(argument, storesFieldsAsClosures: storesFieldsAsClosures) ? .spliced([.value(.read(local)), .text("()")]) : .read(local)
	}

	/// The construction `declaration`, a configured node of a public mock's world, builds its type with, whose configuration
	/// holds a member for each of `children`, as the walk records it (`MockLowering.PublicConstructionRecord.init(of:children:)`).
	static func publicMockConstructionRecord(
		of declaration: DeclarationID,
		children: [MockConfigurationChild],
		requiresSendable: Bool,
		childrenAreBuiltForActorArgument: Bool,
		defaultFields: [MockLowering.DefaultField],
		in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts,
	) -> MockLowering.PublicConstructionRecord {
		MockLowering.PublicConstructionRecord(
			building: world.scope(of: declaration).instantiable,
			usesMockInitializer: usesHandWrittenMock(declaration, in: world),
			childMembers: publicMockChildMembers(of: children, requiresSendable: requiresSendable, childrenAreBuiltForActorArgument: childrenAreBuiltForActorArgument, in: world),
			defaultFields: defaultFields,
		)
	}

	/// The member of a public configuration, or of a public mock's `SafeDIOverrides`, for each of `children`, the places a
	/// body of a public mock's world holds, in order, as the walk spells it (`MockLowering.PublicConstructionRecord.ChildMember.init(of:)`):
	/// a node it builds has its configuration where it is overridden by one, else the closure that overrides it, `@Sendable`
	/// as an internal mock's member is (`mockChildFieldSources(of:requiresSendable:childrenAreBuiltForActorArgument:in:childrenNamedApartInOverrides:)`);
	/// a call of another module's public mock has the member an internal mock's configuration has
	/// (`mockPublicMockCallChildField(of:in:)`), as the walk spells it (`ChildMember.init(of:)`'s `.publicMockCall`); a
	/// place that closes a cycle has the configuration of the type it repeats; a rename and a property nothing fulfills
	/// have none.
	static func publicMockChildMembers(
		of children: [MockConfigurationChild],
		requiresSendable: Bool,
		childrenAreBuiltForActorArgument: Bool,
		in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts,
	) -> [MockLowering.PublicConstructionRecord.ChildMember] {
		var members = [MockLowering.PublicConstructionRecord.ChildMember]()
		for child in children {
			// A place that closes a cycle on a place of its type is configured by that type's configuration, as the walk's
			// member of a cycle-closing node is (`ChildMember.init(of:)`).
			if case let .closer(building: closedOn) = child, let property = world.property(of: closedOn) {
				members.append(MockLowering.PublicConstructionRecord.ChildMember(
					name: property.label,
					concreteType: world.scope(of: closedOn).instantiable.concreteInstantiable,
					source: .built(isConfigured: true, builderClosureType: "", requiresSendable: false, accessTypes: []),
				))
			}
			guard case let .place(childDeclaration, record, isOverriddenByConfiguration) = child else { continue }
			// A call that fills places of the mock it calls is written where its place is, with no built record
			// (`isCallSpelledInPlace(_:)`), and has the member any other call has.
			guard let record, !record.target.isPublicMockCall else {
				if world.scope(of: childDeclaration).publicMockCall != nil, let field = mockPublicMockCallChildField(of: childDeclaration, in: world) {
					members.append(MockLowering.PublicConstructionRecord.ChildMember(
						name: field.name,
						concreteType: world.scope(of: childDeclaration).instantiable.concreteInstantiable,
						source: .calledMockOverrides(typeSource: field.typeSource, defaultValue: field.defaultValue, sendableForm: field.sendableForm),
					))
				}
				continue
			}
			let childInstantiable = world.scope(of: childDeclaration).instantiable
			let propertyType = (world.property(of: childDeclaration) ?? record.property).typeDescription
			let builderParameters = MockLowering.BuilderParameters(of: childInstantiable, usesMockInitializer: usesHandWrittenMock(childDeclaration, in: world))
			members.append(MockLowering.PublicConstructionRecord.ChildMember(
				name: record.property.label,
				concreteType: childInstantiable.concreteInstantiable,
				source: .built(
					isConfigured: isOverriddenByConfiguration,
					builderClosureType: builderParameters.closureType(returning: propertyType.asInstantiatedTypeSpelledAsDeclared.asSource),
					requiresSendable: requiresSendable || record.isSendable || childrenAreBuiltForActorArgument,
					accessTypes: (childInstantiable.initializer?.arguments ?? []).map(\.typeDescription) + [propertyType.asInstantiatedType],
				),
			))
		}
		return members
	}
}
