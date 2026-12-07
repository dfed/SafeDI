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
	/// Why the records of `world`, a public mock root's, leave its body to the walk, or `nil` where they lay out every node.
	/// A place a fill of a call builds is one of the root's own sites, which a call's records hand the struct of its level
	/// (`FillInnerScopes.ofPublicMockCall(_:in:mockRootHoles:)`).
	static func publicMockRootRefusal(in world: TypeFactsGraph) -> NodeRecordRefusal? {
		guard world.mockRootNames.publicMock != nil else { return nil }
		// A call that fills places of the mock it calls is written where its place is (`isCallSpelledInPlace(_:)`); beneath
		// a node other than the root, the records hand that node its configuration through a struct the root's body does
		// not declare, so the root keeps the walk's body.
		for declaration in 0..<DeclarationID(world.declarationCount) where world.construction(of: declaration) == .fill && isFillOfCallBeneathNode(declaration, in: world) {
			return .publicMockForm
		}
		// A place inside a fill built in a `@Sendable` function is handed the builder of that function's own family, which
		// the records do not yet name there: they read the plain family's, which the function does not take.
		for call in 0..<DeclarationID(world.declarationCount) {
			let edges = world.edges(from: call)
			for index in world.fillIndices(ofEdgesIn: edges.indices) where world.fill(index).buildsInSendableFunction && buildsPlace(beneath: edges[Int(world.fill(index).edge)], in: world) {
				return .publicMockForm
			}
		}
		// A node built in a `@Sendable` function of its own that captures the local its override is read into
		// (`capturesOverridesLocal(_:in:)`) hands a configured child it shares with another parent that local's field of it
		// (`mockOverridesOfChildren(of:in:slots:)`), as the argument of the function both parents call, where a cycle reaches
		// the child or a parent (otherwise each parent hands the child the locals of its own extraction,
		// `isSharedChildOfSendableFunction(_:in:)`). A public mock binds no such local: its configurations are not
		// `Sendable`, so the walk reads each field into a local of its own before the function, which the records do not yet
		// hand that call.
		for parent in 1..<DeclarationID(world.declarationCount) where parent != world.rootDeclaration && isBuiltInSendableFunction(parent, in: world) && capturesOverridesLocal(parent, in: world) {
			for child in world.edges(from: parent) where isConfigured(child, in: world) && !world.hasExactlyOneParent(child) && world.parents(of: child).contains(where: { !isBuiltInSendableFunction($0.parent, in: world) }) {
				return .publicMockForm
			}
		}
		return nil
	}

	/// Whether `fill` fills a place of a call built beneath a node other than the root. A call `fill`'s own tree builds,
	/// which builds the called type again, re-enters the functions the enclosing call declares (`PublicMockEnclosingCalls`)
	/// and is handed no configuration of its own, so it does not count.
	private static func isFillOfCallBeneathNode(_ fill: DeclarationID, in world: some NodeRecordSources) -> Bool {
		world.parents(of: fill).contains { call in
			call.parent != world.rootDeclaration && world.parents(of: call.parent).contains { $0.parent != world.rootDeclaration } && !isBuiltInTree(of: fill, call.parent, in: world)
		}
	}

	/// Whether `fill`'s tree builds `declaration`: `fill` is above it on some path from the root.
	private static func isBuiltInTree(of fill: DeclarationID, _ declaration: DeclarationID, in world: some NodeRecordSources) -> Bool {
		var visited: Set<DeclarationID> = [declaration]
		var pending = [declaration]
		while let current = pending.popLast() {
			for parent in world.parents(of: current) where visited.insert(parent.parent).inserted {
				guard parent.parent != fill else { return true }
				pending.append(parent.parent)
			}
		}
		return false
	}

	/// Whether `declaration`, or a node beneath it, is a place.
	private static func buildsPlace(beneath declaration: DeclarationID, in world: TypeFactsGraph) -> Bool {
		var visited: Set<DeclarationID> = [declaration]
		var reached = [declaration]
		var next = 0
		while next < reached.count {
			for child in world.edges(from: reached[next]) where visited.insert(child).inserted {
				reached.append(child)
			}
			next += 1
		}
		return reached.contains { world.kind(of: $0) == .hole }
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
	static func publicMockSendableBindingPlaces(of declaration: DeclarationID, record: PlaceRecord, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> [BuiltPlaceRecord]? {
		// A node of an extraction for an actor's argument reads locals its starting node's parent binds before it, as does an
		// internal mock's node that passes a field to a `@Sendable` `@autoclosure` (`startsSendableAutoclosureExtraction(_:in:)`).
		if startsSendableAutoclosureExtraction(declaration, in: world) {
			return publicMockActorExtractionLocals(startedBy: declaration, in: world).map { mockOverridesBinding(of: $0.local, to: $0.value) }
		}
		if let start = publicMockActorExtractionStart(of: declaration, in: world) {
			return start == declaration ? publicMockActorExtractionLocals(startedBy: start, in: world).map { mockOverridesBinding(of: $0.local, to: $0.value) } : []
		}
		// A call through which the root passes a place up has no member (`isCallNothingConfigures(_:in:)`), so no local.
		guard world.mockRootNames.publicMock != nil, case let .built(built) = record, built.isSendable, isOverriddenByConfiguration(declaration, in: world), !publicMockRootPassesPlaceUp(through: declaration, in: world) else { return nil }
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
	/// as an internal mock's member is (`mockChildFieldSources(of:requiresSendable:childrenAreBuiltForActorArgument:in:)`);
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
