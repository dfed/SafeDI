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

extension NodeRecords {
	/// What a mock root whose world is `world` declares of its nodes beside their statements (`MockLowering.RootSurface`),
	/// from its records: `nil` where a record does not say it yet.
	func mockRootSurface(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordRootBody, handWrittenMockDefaultParameters: [TypeDescription: [ScopeGenerator.DefaultParameter]]) -> MockLowering.RootSurface? {
		// `mock()`'s overrides hold a member for each child of the root as a configuration holds one for each child of its
		// node, outside any `@Sendable` function, the mocked type's own initializer taking an actor's arguments.
		let rootEntries = inlineOrdered(bodyEntries[Int(world.rootVariant)], of: world.rootDeclaration, in: world)
		guard let fieldSources = Self.mockChildFieldSources(of: mockConfigurationChildren(of: rootEntries, in: world, frontier: nil), requiresSendable: false, childrenAreBuiltForActorArgument: Self.childrenAreBuiltForActorArgument(of: world.rootDeclaration, isBuiltForActorArgument: false, in: world), in: world, childrenNamedApartInOverrides: Self.rootChildrenBoundUnderLabelBesideNameApart(in: world)),
		      let configurations = mockConfigurationRecords(in: world, handWrittenMockDefaultParameters: handWrittenMockDefaultParameters)
		else { return nil }
		var surface = mockRootSurface(in: world, overridesFields: fieldSources.map(\.overridesField), configurations: configurations)
		// A public mock's overrides hold a public member for each, as a public configuration does.
		if world.mockRootNames.publicMock != nil {
			surface.publicOverridesMembers = Self.publicMockChildMembers(
				of: mockConfigurationChildren(of: rootEntries, in: world, frontier: nil),
				requiresSendable: false,
				childrenAreBuiltForActorArgument: Self.childrenAreBuiltForActorArgument(of: world.rootDeclaration, isBuiltForActorArgument: false, in: world),
				in: world,
			)
		}
		return surface
	}

	/// What a mock root whose world the pre-pass decided clean declares of its nodes beside their statements, from the
	/// records of `topGraph`, the clean world's top graph read with the root's names, with no configuration record: its
	/// walk of its configured nodes (`mockConfigurationWalk(in:frontier:handWrittenMockDefaultParameters:)`), whose frontier
	/// positions name rows and pairs, which the module takes the entries of once every root is lowered, serially and in
	/// mocked type order, and expands once for the module (`MockWorldsConfigurationRecords`): `nil` where a record does not
	/// say it yet.
	func mockRootSurface(inCleanWorld topGraph: TypeFactsGraph, _ cleanWorld: MockWorldsSharing.CleanWorld, handWrittenMockDefaultParameters: [TypeDescription: [ScopeGenerator.DefaultParameter]]) -> MockLowering.RootSurface? {
		guard let walk = mockConfigurationWalk(in: topGraph, frontier: cleanWorld.configurations.frontier(rowByVariant: cleanWorld.rowByVariant), handWrittenMockDefaultParameters: handWrittenMockDefaultParameters) else { return nil }
		var surface = mockRootSurface(in: topGraph, overridesFields: walk.overridesFields, configurations: [])
		surface.cleanConfigurationWalk = walk
		return surface
	}

	/// The surface of a mock root whose world is `world`, its `SafeDIOverrides` members `overridesFields` and its
	/// configuration records `configurations`: whether its root's body builds anything, and whether a place of it builds a
	/// property.
	private func mockRootSurface(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordRootBody, overridesFields: [MockLowering.OverridesField], configurations: [MockLowering.ConfigurationRecord]) -> MockLowering.RootSurface {
		MockLowering.RootSurface(
			hasNodes: !bodyEntries[Int(world.rootVariant)].isEmpty,
			buildsPropertyNode: bodyEntries[Int(world.rootVariant)].contains { entry in
				switch entry {
				// A call written where its place is builds its property too (`InPlaceCall`), whose record is no built one.
				case let .place(variant): mockBuiltRecord(of: variant) != nil || isCallSpelledInPlace(variant)
				case .closer: true
				}
			},
			overridesFields: overridesFields,
			configurations: configurations,
		)
	}

	/// The record of `variant`'s place where it builds a property, the call of another module's public mock included; `nil`
	/// for a rename and a property nothing fulfills, which build none.
	func mockBuiltRecord(of variant: VariantID) -> BuiltPlaceRecord? {
		switch records[Int(variant)] {
		case let .built(record): record
		case .alias, .closer, nil: nil
		}
	}

	/// Whether the place of `variant` is a call written where its place is (`InPlaceCall`).
	func isCallSpelledInPlace(_ variant: VariantID) -> Bool {
		switch records[Int(variant)] {
		case let .alias(alias): alias.call != nil
		case .built, .closer, nil: false
		}
	}

	/// Whether the place of `variant` is a call of another module's public mock, written where its place is, that nothing
	/// configures: the called mock takes no overrides of its own, and the call's record holds no override closure, since
	/// the call cannot hand a builder it fills as a function a person could write
	/// (`PublicMockFilledCallRecords.overrideFillsByLabel`).
	func isCallNothingConfigures(_ variant: VariantID, in world: some NodeRecordVariantFacts) -> Bool {
		Self.isCallNothingConfigures(declarationByVariant[Int(variant)], record: records[Int(variant)], in: world)
	}

	/// Whether `declaration`, whose place `record` builds, is a call of another module's public mock that nothing
	/// configures (`isCallNothingConfigures(_:in:)`). A configuration holds no member for it, so no body reads one: the
	/// configuration's fields (`mockConfigurationChildren(of:in:frontier:)`) and the local a `@Sendable` function reads its
	/// override into (`mockOverridesBindingPlace(of:record:in:slots:hasConfigurationByDeclaration:)`) both ask this.
	static func isCallNothingConfigures(_ declaration: DeclarationID, record: PlaceRecord?, in world: some NodeRecordVariantFacts) -> Bool {
		guard let call = world.scope(of: declaration).publicMockCall else { return false }
		if publicMockRootPassesPlaceUp(through: declaration, in: world) {
			return true
		}
		guard case let .alias(alias) = record, let record = alias.call?.record else { return false }
		// The value `mock()` takes for a call its root promotes is tried first (`publicMockPromotedAlternative(named:of:)`), and
		// configures nothing: only an override closure is a member of the configuration.
		return !call.takesOverrides && !record.alternatives.contains { $0.bindingName == ReservedName.configurationBuilderPropertyName }
	}

	/// Whether `declaration` is a call, made in a public mock root's world, of another module's public mock that takes no
	/// overrides and through which the root passes a place up: the root's body holds only the struct its caller built, from
	/// which no builder a person writes can be made, so the call has no override closure, as the walk generates none
	/// (`ScopeGenerator.publicMockOverrideBuilders`).
	static func publicMockRootPassesPlaceUp(through declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> Bool {
		let scope = world.scope(of: declaration)
		guard world.mockRootNames.publicMock != nil, let call = scope.publicMockCall, !call.takesOverrides else { return false }
		return scope.holeArguments.contains { argument in
			switch argument {
			case .passUp: true
			case .fill: false
			}
		}
	}

	/// The member of the configuration of a node of a mock root's world, or of `mock()`'s overrides, for each of
	/// `children`, the places its body holds read as a configuration reads them (`MockConfigurationChild`), in order, as the
	/// walk spells it (`MockLowering.ConfigurationRecord.init(of:children:)`): a node it builds has its configuration where
	/// it is overridden by one (`isOverriddenByConfiguration(_:in:)`), else the closure that overrides it, `@Sendable` where
	/// the node is built in a `@Sendable` function, beneath one (`requiresSendable`), or for an actor's argument
	/// (`childrenAreBuiltForActorArgument`); a call of another module's public mock has its member
	/// (`mockPublicMockCallChildField(of:record:in:)`); a place that closes a cycle has the configuration of the type it
	/// repeats; a rename and a property nothing fulfills have none.
	static func mockChildFieldSources(
		of children: [MockConfigurationChild],
		requiresSendable: Bool,
		childrenAreBuiltForActorArgument: Bool,
		in world: some NodeRecordVariantFacts,
		childrenNamedApartInOverrides: Set<DeclarationID> = [],
	) -> [MockLowering.ConfigurationRecord.ChildFieldSource]? {
		var sources = [MockLowering.ConfigurationRecord.ChildFieldSource]()
		for child in children {
			switch child {
			case let .place(childDeclaration, record, isOverriddenByConfiguration):
				guard let record else {
					// A call of another module's public mock that fills a builder of the mock it calls is spelled in place
					// (`publicMockFilledCallRecord`), whose record is no built one; it has its member as any call does.
					if world.scope(of: childDeclaration).publicMockCall != nil {
						guard let field = mockPublicMockCallChildField(of: childDeclaration, in: world) else { return nil }
						sources.append(.spelled(field))
					}
					continue
				}
				if case .publicMockCall = record.target {
					guard let field = mockPublicMockCallChildField(of: childDeclaration, in: world) else { return nil }
					sources.append(.spelled(field))
				} else {
					sources.append(mockBuiltChildFieldSource(of: childDeclaration, record: record, isOverriddenByConfiguration: isOverriddenByConfiguration, requiresSendable: requiresSendable, childrenAreBuiltForActorArgument: childrenAreBuiltForActorArgument, in: world, isNamedApartInOverrides: childrenNamedApartInOverrides.contains(childDeclaration)))
				}
			case .callNothingConfigures:
				continue
			case let .closer(building: closedOn):
				guard let property = world.property(of: closedOn) else { return nil }
				let concreteType = world.scope(of: closedOn).instantiable.concreteInstantiable
				let field = MockLowering.cycleClosingOverridesField(boundAs: property.label, concreteType: concreteType)
				sources.append(.spelled(.init(name: field.name, typeSource: field.typeSource, defaultValue: field.defaultValue, sendableForm: .init(typeSource: field.typeSource, defaultValue: field.defaultValue, configuredTypeName: concreteType.asSource))))
			}
		}
		return sources
	}

	/// The member of a configuration for `childDeclaration`, a place built by `record` that is no call of another module's
	/// public mock (`mockChildFieldSources(of:requiresSendable:childrenAreBuiltForActorArgument:in:childrenNamedApartInOverrides:)`): its configuration
	/// where it is overridden by one, else the closure that overrides it.
	/// The children of the mock root's level whose override the root's overrides hold under their name apart
	/// (`bindsUnderLabelBesideNameApart(_:in:)`).
	static func rootChildrenBoundUnderLabelBesideNameApart(in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> Set<DeclarationID> {
		Set(world.edges(from: world.rootDeclaration).filter { bindsUnderLabelBesideNameApart($0, in: world) })
	}

	static func mockBuiltChildFieldSource(
		of childDeclaration: DeclarationID,
		record: BuiltPlaceRecord,
		isOverriddenByConfiguration: Bool,
		requiresSendable: Bool,
		childrenAreBuiltForActorArgument: Bool,
		in world: some NodeRecordVariantFacts,
		isNamedApartInOverrides: Bool = false,
	) -> MockLowering.ConfigurationRecord.ChildFieldSource {
		let childInstantiable = world.scope(of: childDeclaration).instantiable
		// The root's overrides hold a child it names apart that another parent builds too under the name apart
		// (`bindsUnderLabelBesideNameApart(_:in:)`), which the node's record does not read.
		let nameApart = isNamedApartInOverrides ? world.property(of: childDeclaration).flatMap(world.rootLevelNames.nameApart(of:)) : nil
		return .built(
			bindingName: nameApart ?? record.property.label,
			hasConfiguration: isOverriddenByConfiguration,
			requiresSendable: requiresSendable || record.isSendable || childrenAreBuiltForActorArgument,
			concreteType: childInstantiable.concreteInstantiable,
			builderParameters: MockLowering.BuilderParameters(of: childInstantiable, usesMockInitializer: usesHandWrittenMock(childDeclaration, in: world)),
			propertyType: (world.property(of: childDeclaration) ?? record.property).typeDescription,
		)
	}

	/// Whether a mock builds `declaration`'s node with its type's hand-written mock (`TypeFactsConstruction.handWrittenMock`).
	static func usesHandWrittenMock(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> Bool {
		world.construction(of: declaration) == .handWrittenMock && world.scope(of: declaration).instantiable.mockInitializer != nil
	}

	/// The member that configures `declaration`, a call of another module's public mock in a mock root's world, under its
	/// label: the called mock's own overrides where it takes them, else the closure that builds the called type
	/// (`publicMockCallOverrideType(of:calledType:instantiable:calledFunction:builtAs:isSendable:)`), as its own record reads it;
	/// in a configuration `@Sendable`-typed, always a `@Sendable` closure (as 2.4.6's tree walk did),
	/// as it is in every configuration where a `@Sendable` function of the call's own builds it, which captures its override
	/// (`publicMockCallSendableOverrideType(of:in:)`).
	static func mockPublicMockCallChildField(of declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> MockLowering.ConfigurationRecord.ChildField? {
		let scope = world.scope(of: declaration)
		guard let property = world.property(of: declaration), let call = scope.publicMockCall, let calledFunction = calledMockFunction(of: scope.instantiable, builtAs: property) else { return nil }
		let calledType = scope.instantiable.concreteInstantiable
		let isSendable = isBuiltInSendableFunction(declaration, in: world)
		let type = publicMockCallOverrideType(of: call, calledType: calledType, instantiable: scope.instantiable, calledFunction: calledFunction, builtAs: property, isSendable: isSendable)
		let sendableTypeSource = call.takesOverrides
			? "(@Sendable () -> \(calledType.asSource).\(ReservedName.mockOverridesTypeName))?"
			: "(@Sendable \(publicMockCallOverrideClosureType(of: call, instantiable: scope.instantiable, calledFunction: calledFunction, builtAs: property)))?"
		return .init(
			name: property.label,
			typeSource: type.asSource,
			defaultValue: call.takesOverrides && !isSendable ? ".init()" : "nil",
			sendableForm: .init(typeSource: sendableTypeSource, defaultValue: "nil", configuredTypeName: nil),
			isSendable: isSendable,
		)
	}

	/// Whether the children of `declaration`, a node of a mock root's world built for an actor's argument where
	/// `isBuiltForActorArgument`, are built for one: an actor's initializer is sent each of its arguments, and a node built
	/// for one that is no wrapper builds its children for it too, where a wrapper's builder function does not. A child
	/// built for an argument an actor is sent reads its override inside the actor's isolation, as a `@Sendable` builder
	/// function does, so it is a `@Sendable` closure, as the walk spells it. A node two parents build is built for an
	/// actor's argument under one and not the other, so this follows the path, never a node's first parent.
	static func childrenAreBuiltForActorArgument(of declaration: DeclarationID, isBuiltForActorArgument: Bool, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		guard declaration != world.rootDeclaration else { return world.scope(of: world.rootDeclaration).instantiable.declarationType == .actorType }
		guard !isActorBuiltWithInitializer(declaration, in: world) else { return true }
		switch world.kind(of: declaration) {
		case .constant, .alias, .hole:
			return isBuiltForActorArgument
		case .instantiator, .sendableInstantiator, .erasedInstantiator, .sendableErasedInstantiator, .lazy, .sendableLazy:
			return false
		}
	}
}

extension MockLowering.ConfigurationRecord.ChildFieldSource {
	/// The member of `mock()`'s `SafeDIOverrides` the field is at the root: its name, type and default, proven `Sendable`
	/// where it is a `@Sendable` closure or the configuration of a type whose configuration is `@Sendable`-typed.
	var overridesField: MockLowering.OverridesField {
		let field = childField
		let sendability: MockLowering.OverridesField.Sendability = switch self {
		case let .built(_, hasConfiguration, requiresSendable, concreteType, _, _):
			hasConfiguration ? .whenConfigurationIsTypedSendable(concreteType.asSource) : requiresSendable ? .always : .never
		case let .spelled(childField):
			childField.isSendable ? .always : childField.sendableForm?.configuredTypeName.map { .whenConfigurationIsTypedSendable($0) } ?? .never
		}
		return MockLowering.OverridesField(name: field.name, typeSource: field.typeSource, defaultValue: field.defaultValue, sendability: sendability)
	}
}
