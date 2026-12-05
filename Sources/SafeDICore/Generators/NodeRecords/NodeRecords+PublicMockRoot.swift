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
	/// Why the records of `world`, a public mock root's, leave its body to the walk, or `nil` where they lay out every
	/// node: a node is built by its type's initializer, by its hand-written mock, whatever type that returns, by a call of
	/// another module's public mock, or by a fill of such a call, which tries the builder `mock()` takes for its places first
	/// (`MockRootNames.filledCallBuilders`), as a constant, an `Instantiator` or a `LazilyInstantiated`, erased or not, or is a
	/// rename, and is neither built in a `@Sendable` function, unless it builds no child and no name its locals take is
	/// taken (`isPublicMockSendableLeaf(_:in:takenNames:)`), built for an actor's argument where the records make no extraction of
	/// it (`NodeRecords+PublicMockActor.swift`), nor a property nothing fulfills, and is no place the records write other
	/// than as the walk does (`isPlaceLaidOutAsWalkWritesIt(_:in:)`)
	/// (a default-valued parameter is read from the node's configuration, as its construction function takes it); a child
	/// the root promotes is a constant built by its initializer or its hand-written mock and overridden by a closure, in place and by no other
	/// parent, since its record reads the value `mock()` takes wherever it is built. A wrapper `mock()` takes in place of a
	/// value its tree receives is read as its instance wherever the tree reads the value
	/// (`PublicMockRootNames.instancesReadThroughWrapperParameters`). Each form the records do not yet lay out keeps the
	/// walk's body.
	///
	/// A root that takes an override of what its tree receives only if available (`takesOnlyIfAvailableOverrides`) in a
	/// module whose configurations leave an edge of a cycle out keeps the walk's body too: which edges they leave out
	/// follows the order of type names (`DependencyTreeGenerator.computeCycleEdges(in:)`), and which nodes beneath such an edge the records hand a
	/// configuration with members follows those edges, where the walk's body does not, so the records' layout would change
	/// with names.
	static func publicMockRootRefusal(in world: some NodeRecordSources, takesOnlyIfAvailableOverrides: Bool) -> NodeRecordRefusal? {
		guard let publicMock = world.mockRootNames.publicMock else { return nil }
		guard !takesOnlyIfAvailableOverrides || world.mockRootNames.edgesConfigurationsLeaveOut.isEmpty else { return .publicMockOverrideBesideLeftOutCycleEdge }
		let rootChildren = Set(world.edges(from: world.rootDeclaration))
		// The names the world's nodes take, found once, the first time a node built in a `@Sendable` function asks.
		var takenNames: Set<String>?
		for declaration in 0..<DeclarationID(world.declarationCount) where declaration != world.rootDeclaration {
			let kind = world.kind(of: declaration)
			let scope = world.scope(of: declaration)
			let isPromoted = rootChildren.contains(declaration) && world.property(of: declaration).map(publicMock.promotedProperties.contains) == true
			let isLaidOut = switch kind {
			case .alias:
				true
			case .constant, .instantiator, .sendableInstantiator, .erasedInstantiator, .sendableErasedInstantiator, .lazy, .sendableLazy:
				isBuiltByInitializerMockOrPublicMockCall(declaration, in: world)
					&& (!isBuiltInSendableFunction(declaration, in: world) || isPublicMockSendableLeaf(declaration, in: world, takenNames: &takenNames))
					&& !scope.isUnavailableDependency
					&& !isSharedBesidePublicMockActorArgument(declaration, in: world)
					&& (publicMockActorExtractionStart(of: declaration, in: world).map { $0 != declaration || publicMockActorExtractionRefusal(startedBy: $0, in: world) == nil } ?? true)
					&& (!isPromoted || ((kind == .constant || isPromotedLazyWrapperBoundUnderItsLabel(declaration, in: world)) && !isOverriddenByConfiguration(declaration, in: world) && world.parents(of: declaration).allSatisfy { $0.parent == world.rootDeclaration }))
			case .hole:
				isPlaceLaidOutAsWalkWritesIt(declaration, in: world) && !isBuiltBeneathFill(declaration, in: world)
			}
			guard isLaidOut else { return .publicMockForm }
		}
		return nil
	}

	/// Whether `declaration`, a lazy wrapper a public mock's root promotes, is bound under its label: `mock()` takes it under
	/// that label (`BuiltPlaceRecord.promotedWrapperParameterName`), which a wrapper the root names apart from a sibling of
	/// its label would leave to the parameter, where a rename beneath reads the label.
	private static func isPromotedLazyWrapperBoundUnderItsLabel(_ declaration: DeclarationID, in world: some NodeRecordSources) -> Bool {
		switch world.kind(of: declaration) {
		case .lazy, .sendableLazy:
			world.property(of: declaration).map { world.rootLevelNames.nameApart(of: $0) == nil } ?? false
		case .alias, .hole, .constant, .instantiator, .sendableInstantiator, .erasedInstantiator, .sendableErasedInstantiator:
			false
		}
	}

	/// Whether a fill of a call builds `declaration`, a place, or a node above it: the walk hands that fill the builder
	/// of the place and gives the call no override of its own, which the records do not yet write.
	private static func isBuiltBeneathFill(_ declaration: DeclarationID, in world: some NodeRecordSources) -> Bool {
		var visited: Set<DeclarationID> = [declaration]
		var pending = [declaration]
		while let current = pending.popLast() {
			for parent in world.parents(of: current) where parent.parent != world.rootDeclaration && visited.insert(parent.parent).inserted {
				guard case .fill = world.construction(of: parent.parent) else {
					pending.append(parent.parent)
					continue
				}
				return true
			}
		}
		return false
	}

	/// Whether the records write `declaration`, a place, as the walk writes it: built by value, where the site's text
	/// declares no wrapper's function (`HoleSitePlaces.buildSiteCode`), and beneath parents each of which is the root or
	/// is overridden by its configuration for a reason other than the place. The walk counts a place as no child with an
	/// override of its own (`mockLoweringBuiltProperty`), while `isOverriddenByConfiguration(_:in:)` counts it as one, so
	/// a parent configured only because it builds a place keeps the walk, whose override of it is a closure. A parent that
	/// also builds a lazy wrapper keeps the walk too: the records bind the wrapper's function in the root's body, where
	/// the walk declares it in the parent's.
	private static func isPlaceLaidOutAsWalkWritesIt(_ declaration: DeclarationID, in world: some NodeRecordSources) -> Bool {
		guard world.property(of: declaration)?.propertyType.isConstant == true else { return false }
		return world.parents(of: declaration).allSatisfy { parent in
			guard parent.parent != world.rootDeclaration else { return true }
			let siblings = world.edges(from: parent.parent)
			guard siblings.allSatisfy({ world.property(of: $0)?.propertyType.isConstant == true }) else { return false }
			return siblings.contains { world.kind(of: $0) != .hole && isChildWithOverride(kind: world.kind(of: $0), scope: world.scope(of: $0)) }
				|| !mockConfigurationFieldArguments(of: parent.parent, in: world).isEmpty
		}
	}

	/// Whether `declaration` is built by its type's initializer, by its hand-written mock, whose construction function returns
	/// what the mock returns, the concrete type or another, for each place to take as its property's type, by a call of
	/// another module's public mock, whose member of the configuration that holds it is the walk's
	/// (`publicMockChildMembers(of:requiresSendable:childrenAreBuiltForActorArgument:in:)`), or by a fill of such a call.
	private static func isBuiltByInitializerMockOrPublicMockCall(_ declaration: DeclarationID, in world: some NodeRecordSources) -> Bool {
		switch world.construction(of: declaration) {
		case .initializer, .publicMockCall, .handWrittenMock, .fill:
			true
		case .seamCall, .constructionFunction:
			false
		}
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

	/// Whether `declaration`, a node of a public mock's world built in a `@Sendable` function of its own, builds no child,
	/// and no node's label or function takes the name of a local its function reads (`publicMockSendableLocals(of:labeled:in:)`):
	/// its function then reads only those locals, which its parent's body binds before it, where a function beneath it
	/// would be handed a configuration, which a `@Sendable` function cannot capture, since a public mock's configurations
	/// are never `Sendable`. A configured node is built by the root alone, whose body declares the function beside the
	/// locals it captures; a node overridden by a closure is handed the one local, its override, by any parent, as an
	/// internal mock's node is handed its configuration's (`mockSendableOverrideSlot(of:labeled:typed:in:)`).
	/// - Parameter takenNames: The world's `takenNames(in:)`, found the first time a node asks and kept for the next.
	static func isPublicMockSendableLeaf(_ declaration: DeclarationID, in world: some NodeRecordSources, takenNames: inout Set<String>?) -> Bool {
		guard world.edges(from: declaration).isEmpty, capturesOverridesLocal(declaration, in: world) || !isOverriddenByConfiguration(declaration, in: world), let label = world.property(of: declaration)?.label else { return false }
		let names = takenNames ?? Self.takenNames(in: world)
		takenNames = names
		return publicMockSendableLocals(of: declaration, labeled: label, in: world).allSatisfy { !names.contains($0.local.label) }
	}

	/// The locals the `@Sendable` function of `declaration`, a configured node of a public mock's world built as the
	/// property labeled `label` (`isPublicMockSendableLeaf(_:in:takenNames:)`), reads in place of its configuration, each with the
	/// member of the configuration its parent's body binds it to before the function, as the walk names and binds them:
	/// each field its construction takes, `<function>__<label>_<field>`, then the configuration's builder,
	/// `<function>__safeDIBuilder`.
	static func publicMockSendableLocals(of declaration: DeclarationID, labeled label: String, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> [(local: PlaceRead, member: String)] {
		let functionName = ScopeGenerator.functionName(toBuildPropertyNamed: label)
		var locals = mockConfigurationFieldArguments(of: declaration, in: world).map { _, argument in
			let name = "\(functionName)__\(label)_\(argument.label)".spelledAsJoinedIdentifier
			return (PlaceRead(argumentLabel: name, label: name, property: Property(label: name, typeDescription: argument.typeDescription.strippingEscaping), source: .binding(label: name)), argument.label)
		}
		let builderName = ReservedName.configurationBuilderPropertyName
		let builderLocalName = "\(functionName)__\(builderName)".spelledAsJoinedIdentifier
		locals.append((PlaceRead(argumentLabel: builderLocalName, label: builderLocalName, property: Property(label: builderLocalName, typeDescription: .simple(name: builderName)), source: .binding(label: builderLocalName)), builderName))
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
		guard world.mockRootNames.publicMock != nil, case let .built(built) = record, built.isSendable, isOverriddenByConfiguration(declaration, in: world) else { return nil }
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
	/// have none. A call that fills a builder of the mock it calls is written where its place is, with no built record, and
	/// has a call's member too.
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
						source: .calledMockOverrides(typeSource: field.typeSource, defaultValue: field.defaultValue),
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
