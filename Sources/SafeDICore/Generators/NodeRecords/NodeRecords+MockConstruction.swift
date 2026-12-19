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
	/// The claim of `declaration` in a mock root's world, and `nil` in a production root's: of kind `mockConstruction`, the
	/// record production makes of the node decorated with its override (`mockDecoratedRecord`), for every node no term
	/// before it claims (`NodeRecords.claim(of:in:)`), discharging what the override makes and what production's marks of
	/// the node discharge (`joiningProductionMarks(_:to:of:in:)`). A refusal neither discharges is the node's.
	static func mockConstructionClaim(of declaration: DeclarationID, in world: some NodeRecordSources, filledCalls: inout FilledCallRecordsMemo) -> NodeRecordClaim? {
		guard world.isMockWorld else { return nil }
		// A property nothing fulfills builds nothing, so it is no construction (`NodeRecords+MockUnavailableDependency.swift`).
		guard !world.scope(of: declaration).isUnavailableDependency else { return mockUnavailableDependencyClaim(of: declaration, in: world) }
		let override = mockOverrideDischargesAndRefusals(of: declaration, in: world, filledCalls: &filledCalls)
		return joiningProductionMarks([.erased, .lazy], to: NodeRecordClaim(kind: .mockConstruction, discharges: override.discharges, refusals: override.refusals), of: declaration, in: world)
	}

	/// The function that builds `declaration`'s node in a mock: its type's hand-written mock where the world says so
	/// (`TypeFactsConstruction.handWrittenMock`), else its initializer or `instantiate(…)`.
	static func mockConstructionFunction(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> Initializer? {
		mockConstructionFunction(of: world.scope(of: declaration).instantiable, builtBy: world.construction(of: declaration))
	}

	/// The function that builds a node of `instantiable` built by `construction` in a mock, as
	/// `mockConstructionFunction(of:in:)` finds it.
	static func mockConstructionFunction(of instantiable: Instantiable, builtBy construction: TypeFactsConstruction) -> Initializer? {
		(construction == .handWrittenMock ? instantiable.mockInitializer : nil) ?? instantiable.initializer
	}

	/// Whether `declaration`, a node of a mock root's world, is handed its overrides for its children: it builds a child
	/// other than a rename, which reads its override from what the node's function is handed. A rename reads no override,
	/// so children that are all renames hand nothing on.
	static func isConfiguredMockNode(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> Bool {
		world.edges(from: declaration).contains { world.kind(of: $0) != .alias }
	}

	/// Whether `declaration`, a node of a mock root's world, builds a child with an override of its own, which neither a
	/// rename nor a property nothing fulfills has. Such a child makes the node's override a configuration, as a field its
	/// construction takes does (`mockConfigurationFieldArguments(of:in:)`); a node with neither is overridden by a
	/// closure. Each record, and each local that names a node's override, asks here, so that they agree.
	/// A frontier of a mock world's top graph, a leaf there, answers as the mock worlds' shared graph does
	/// (`NodeRecordSources.buildsMockChildWithOverride(_:)`).
	static func buildsMockChildWithOverride(_ declaration: DeclarationID, in world: some NodeRecordParentFacts) -> Bool {
		world.buildsMockChildWithOverride(declaration)
	}

	/// Whether one of the children `world`'s edges give `declaration` has an override of its own.
	static func buildsMockChildWithOverride(amongEdgesOf declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> Bool {
		world.edges(from: declaration).contains { isChildWithOverride(kind: world.kind(of: $0), scope: world.scope(of: $0)) }
	}

	/// Whether a child of `kind`, built for `scope`, has an override of its own: neither a rename, nor a property nothing
	/// fulfills, nor a public mock's place, which its builder builds.
	static func isChildWithOverride(kind: TypeFactsKind, scope: ConstructionScope) -> Bool {
		kind != .alias && kind != .hole && !scope.isUnavailableDependency
	}

	/// Whether `declaration`, a node of a mock root's world, is overridden by its configuration rather than by a closure:
	/// it builds a child with an override of its own (`buildsMockChildWithOverride(_:in:)`), or its construction takes a
	/// field of its configuration (`mockConfigurationFieldArguments(of:in:)`). A property nothing fulfills is a child with
	/// no override of its own, as a rename is, so neither makes its type a configuration; its function is still handed the
	/// overrides. The record of the node and the field of its parent's configuration both ask here, so that they agree.
	static func isOverriddenByConfiguration(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		buildsMockChildWithOverride(declaration, in: world) || !mockConfigurationFieldArguments(of: declaration, in: world).isEmpty
	}

	/// The record of `declaration`'s place in a mock root's world, before an erased node's decoration
	/// (`mockDecoratedRecord`): the record `builtByInitializer` makes of it, built with its type's hand-written mock where
	/// the world says so (`TypeFactsConstruction.handWrittenMock`), which first tries
	/// the closure that overrides it (`mockOverrideSlot(of:labeled:typed:in:hasFunction:handsOverridesToChildren:isSendable:)`),
	/// called with its construction's arguments. A node that builds a child with an override of its own (neither a rename
	/// nor a property nothing fulfills), or whose construction takes a field of its configuration
	/// (`mockConfigurationFieldArguments(of:in:)`), is configured: its override is the builder of the configuration its
	/// function is handed, whose fields its children and its own construction read, a field of an `@autoclosure` parameter
	/// called once where the node is built. A rename reads no override, and a property nothing fulfills reads one `mock()`
	/// binds before its nodes, so a node whose children are all of those two kinds and whose construction takes no
	/// field is not configured. The closure of a node that is not configured returns the property's type, so every node's
	/// function does, as the walk's does.
	/// - Parameter enteredSlots: The slots of the places the world's cycles enter, and which nodes take them; `nil` for a
	///   world with no cycle.
	/// - Parameter hasConfigurationByDeclaration: By declaration, whether it has a configuration to read its overrides
	///   from; `nil` where every declaration has one.
	/// - Parameter sendableAutoclosureExtractionStartByDeclaration: By declaration, the node that starts the extraction whose
	///   locals it reads (`checkSendableAutoclosureExtractions(in:slots:)`); `nil` where no node starts one.
	static func mockConstructionRecord(
		of declaration: DeclarationID,
		variant: VariantID,
		in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts,
		unavailableProperties: Set<Property>,
		lazilyInstantiatedInstanceProperties: Set<Property>,
		receivesBoundAgain: [MockReceiveBoundAgain],
		enteredSlots: MockEnteredSlots?,
		hasConfigurationByDeclaration: [Bool]?,
		sendableAutoclosureExtractionStartByDeclaration: [DeclarationID?]?,
		wrapperArgumentNames: [Property: String],
		instanceArgumentNames: [Property: String] = [:],
		typesDeclaredEscaping: Set<TypeDescription>,
		children: [GeneratedCode],
	) throws(NodeRecordRefusal) -> BuiltPlaceRecord {
		let instantiable = world.scope(of: declaration).instantiable
		// A child of the root's level the mock root names apart is bound, and overridden, under that name, and a type that
		// receives a value named apart binds it again under its label before its own children (`mockNamesReadApart(in:)`).
		let nameApart = world.edges(from: world.rootDeclaration).contains(declaration) && !bindsUnderLabelBesideNameApart(declaration, in: world) ? world.property(of: declaration).flatMap(world.rootLevelNames.nameApart(of:)) : nil
		let handWrittenMock: (function: Initializer, target: ConstructionTarget)? = if world.construction(of: declaration) == .handWrittenMock, let mockInitializer = instantiable.mockInitializer {
			(mockInitializer, .mock(instantiable.concreteInstantiable, name: instantiable.customMockName ?? InstantiableVisitor.mockMethodName))
		} else {
			nil
		}
		let fieldArguments = mockConfigurationFieldArguments(of: declaration, in: world)
		// A node reached only beneath an edge the configurations leave out has no configuration: the walk builds it with
		// no override, and passes only the defaults it reads from a configuration built afresh
		// (`mockFieldArgumentsReadAfresh(of:among:in:)`); the others it leaves to the initializer's own.
		let hasConfiguration = hasConfigurationByDeclaration?[Int(declaration)] ?? true
		// A public mock builds a configured type's node with its construction function wherever it is, so a node with no
		// configuration passes the function every argument, as the walk does (`MockLowering.publicConstructionArguments`).
		let isPublicConstructionWithoutConfiguration = !hasConfiguration && world.mockRootNames.publicMock != nil && isOverriddenByConfiguration(declaration, in: world)
		let fieldArgumentsPassed = hasConfiguration || isPublicConstructionWithoutConfiguration ? fieldArguments : mockFieldArgumentsReadAfresh(of: declaration, among: fieldArguments, in: world)
		// A node the mock builds for an optional property it promotes, a constant or an instantiator, is bound as the unwrapped
		// type it makes, as every node the mock builds is bound non-optional; the optional receiver takes it through optional
		// promotion.
		let boundProperty = world.property(of: declaration).map { property in
			property.typeDescription.isOptional ? Property(label: property.label, typeDescription: property.typeDescription.unwrapped) : property
		}
		.map { property in
			nameApart.map { Property(label: $0, typeDescription: property.typeDescription) } ?? property
		}
		let record = try builtByInitializerRecord(
			of: declaration,
			variant: variant,
			in: world,
			unavailableProperties: unavailableProperties,
			lazilyInstantiatedInstanceProperties: lazilyInstantiatedInstanceProperties,
			construction: handWrittenMock,
			typeFunctionReturns: boundProperty?.typeDescription.asInstantiatedTypeSpelledAsDeclared,
			boundProperty: boundProperty,
			// An argument without a default nothing names is passed the value of its own name (`argumentsPassedTheirOwnName(of:given:)`).
			argumentsOfOtherValues: fieldArgumentsPassed + argumentsPassedTheirOwnName(of: mockConstructionFunction(of: declaration, in: world), given: instantiable.dependencies),
			// An argument a dependency's label names without fulfilling it is passed that dependency, as the walk passes it.
			argumentsPassedDependencyOfTheirLabel: argumentsPassedDependencyOfTheirLabel(of: mockConstructionFunction(of: declaration, in: world), given: instantiable.dependencies),
			// A dependency `mock()` takes is read by the name it takes it under, and a wrapper `mock()` binds around a value it
			// takes by the name it binds it under (`mockNamesReadApart(in:)`).
			argumentNamesApart: uncoveredArgumentNames(of: declaration, in: world).merging(wrapperArgumentNames) { uncovered, _ in uncovered },
			instanceArgumentNames: instanceArgumentNames,
			alwaysDeclaresFunction: !fieldArguments.isEmpty,
			typesDeclaredEscaping: typesDeclaredEscaping,
			children: childrenAfterReceivesBoundAgain(receivesBoundAgain, children: children),
		)
		return mockConstructionRecord(
			finishing: record,
			of: declaration,
			variant: variant,
			in: world,
			instantiable: instantiable,
			handWrittenMock: handWrittenMock,
			fieldArguments: fieldArguments,
			fieldArgumentsPassed: fieldArgumentsPassed,
			hasConfiguration: hasConfiguration,
			isPublicConstructionWithoutConfiguration: isPublicConstructionWithoutConfiguration,
			enteredSlots: enteredSlots,
			sendableAutoclosureExtractionStartByDeclaration: sendableAutoclosureExtractionStartByDeclaration,
		)
	}

	/// What `mockConstructionRecord(of:variant:in:unavailableProperties:lazilyInstantiatedInstanceProperties:receivesBoundAgain:enteredSlots:hasConfigurationByDeclaration:sendableAutoclosureExtractionStartByDeclaration:wrapperArgumentNames:instanceArgumentNames:typesDeclaredEscaping:children:)`
	/// makes of the record of its node's construction: in a function of its own, so that none of its locals is on the stack
	/// while the construction's record is made.
	private static func mockConstructionRecord(
		finishing madeRecord: BuiltPlaceRecord,
		of declaration: DeclarationID,
		variant: VariantID,
		in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts,
		instantiable: Instantiable,
		handWrittenMock: (function: Initializer, target: ConstructionTarget)?,
		fieldArguments: [(position: Int, argument: Initializer.Argument)],
		fieldArgumentsPassed: [(position: Int, argument: Initializer.Argument)],
		hasConfiguration: Bool,
		isPublicConstructionWithoutConfiguration: Bool,
		enteredSlots: MockEnteredSlots?,
		sendableAutoclosureExtractionStartByDeclaration: [DeclarationID?]?,
	) -> BuiltPlaceRecord {
		var record = madeRecord
		// A constant built in a function for its configuration's fields writes `return`, as the walk writes it.
		record.functionAlwaysWritesReturn = !fieldArguments.isEmpty && record.property.propertyType.isConstant
		let isConfiguredForChildren = isConfiguredMockNode(declaration, in: world)
		let isConfigured = isOverriddenByConfiguration(declaration, in: world)
		// A public mock's configured node takes its type's module-level configuration (`NodeRecords+PublicMockRoot.swift`).
		let publicMock = world.mockRootNames.publicMock
		let slotType = publicMock.flatMap { isConfigured ? $0.configurationType(of: instantiable.concreteInstantiable) : nil }
			?? mockOverrideType(of: record, usesHandWrittenMock: handWrittenMock != nil, isConfigured: isConfigured, isSendable: record.isSendable, instantiable: instantiable)
		// A function that takes the places its world's cycles enter is handed its configuration with them, in one argument,
		// by every call, a call that closes a cycle on it included (`NodeRecords+MockCycle.swift`).
		let slot: (value: ValuePath, passedArguments: [PassedArgument])? = if let enteredSlots, takesMockEnteredPlaces(declaration, in: enteredSlots) {
			(
				mockEnteredConfiguration,
				mockCallArguments(to: declaration, labeled: record.property.label, from: .body(of: world.parents(of: declaration).first?.parent ?? world.rootDeclaration, slots: enteredSlots), bodyValues: record.callCycleArguments, in: world).passed,
			)
		} else if hasConfiguration {
			mockOverrideSlot(
				of: declaration,
				labeled: record.property.label,
				typed: slotType,
				in: world,
				hasFunction: record.hasFunction,
				handsOverridesToChildren: isConfiguredForChildren,
				isSendable: record.isSendable,
				slots: enteredSlots,
			)
		} else {
			nil
		}
		record.passedArguments = slot?.passedArguments ?? []
		// A wrapper around a call that hands the places entered spells its closure on one line, so a function on a cycle
		// is no longer than the walk's, whose wrapper is handed the function itself.
		let takesEnteredPlaces = enteredSlots.map { takesMockEnteredPlaces(declaration, in: $0) } ?? false
		record.wrapsCallOnOneLine = takesEnteredPlaces
		let storesFieldsAsClosures = world.mockRootNames.sendableConfigurationTypeNames.contains(instantiable.concreteInstantiable.asSource)
		guard !isPublicConstructionWithoutConfiguration else {
			let construction = ScopeGenerator.MockConstruction(instantiable: instantiable, useMockInitializer: handWrittenMock != nil, builderTypesDeclaredEscaping: [])
			for (position, argument) in fieldArguments {
				let hasProvider = construction.defaultParameters.first { $0.label == argument.label }
					.map { MockLowering.DefaultField(of: $0, handWrittenMockDefaultParameters: []).hasPublicProvider } ?? false
				record.argumentValues[position] = .spliced([.text(hasProvider ? MockLowering.publicProviderRead(of: instantiable.concreteInstantiable, label: argument.label) : "nil")])
			}
			return publicMockConstruction(of: record, instantiable: instantiable, usesMockInitializer: handWrittenMock != nil, builderValue: .spliced([.text("nil")]))
		}
		guard hasConfiguration, let slot else {
			// A node with no configuration of its own that builds a node reading whether its place was entered so as a plain
			// argument is handed it too, so its calls can hand it on (`mockIsLeftOutRead(of:builtBy:in:slots:)`).
			if let enteredSlots, enteredSlots.readsLeftOutAsParameterByDeclaration[Int(declaration)] {
				record.passedArguments.append(PassedArgument(
					parameterName: ReservedName.mockIsLeftOutParameterName,
					type: .simple(name: "Bool", generics: []),
					value: mockIsLeftOutRead(of: declaration, builtBy: world.parents(of: declaration).first?.parent ?? world.rootDeclaration, in: world, slots: enteredSlots),
					staysOutsideSendableFunctions: false,
				))
			}
			let configuredAfresh = ValuePath.emptyInitialization(mockConfigurationType(of: instantiable, in: world))
			for (position, argument) in fieldArgumentsPassed {
				record.argumentValues[position] = mockConfigurationFieldValue(of: argument, readFrom: configuredAfresh, storesFieldsAsClosures: storesFieldsAsClosures)
			}
			return readingInlinePlaceBuilder(record, of: declaration, variant: variant, in: world)
		}
		for (position, argument) in fieldArguments {
			record.argumentValues[position] = mockConfigurationFieldValue(
				of: argument,
				readFrom: slot.value,
				storesFieldsAsClosures: storesFieldsAsClosures,
				isReadByPublicConstructionFunction: publicMock != nil && isConfigured,
			)
		}
		record.alternatives = [ConstructionAlternative(
			closure: isConfigured ? .member(ReservedName.configurationBuilderPropertyName, of: slot.value) : slot.value,
			bindingName: ReservedName.configurationBuilderPropertyName,
			requiresAbsent: [],
			use: .calledWithConstructionArguments,
			resultWrapper: nil,
		)]
		// A place entered along an edge the configurations leave out, or beneath one, is built as the walk builds it there,
		// with no override: its construction reads none of its empty configuration, which is then never made, and leaves each
		// default-valued argument to its own default, but those it reads from a configuration built afresh.
		// A node that reads whether its place was entered so as a plain argument (`MockEnteredSlots.readsLeftOutAsParameterByDeclaration`)
		// is handed it beside its configuration where it has a function, by each call as the body that calls it says
		// (`mockIsLeftOutRead(of:builtBy:in:slots:)`), and reads its parent's where it is built in place.
		var leftOutRead: ValuePath?
		if let enteredSlots, enteredSlots.mayBeEnteredLeftOutByDeclaration[Int(declaration)] || enteredSlots.readsLeftOutAsParameterByDeclaration[Int(declaration)] {
			let readAfresh = mockFieldArgumentsReadAfresh(of: declaration, among: fieldArguments, in: world)
			let leftToDefaults = Set(fieldArguments.map(\.position)).subtracting(readAfresh.map(\.position))
			let isLeftOut: ValuePath
			if !enteredSlots.readsLeftOutAsParameterByDeclaration[Int(declaration)] {
				isLeftOut = .member(ReservedName.mockEnteredIsLeftOutMemberName, of: .passedArgument(ReservedName.mockEnteredPlacesParameterName))
			} else {
				// Such a node has a function of its own: it reads a field of its configuration, or builds a node that does
				// (`MockEnteredSlots.readsLeftOutAsParameterByDeclaration`), so it declares one (`alwaysDeclaresFunction`, or
				// its children).
				isLeftOut = .passedArgument(ReservedName.mockIsLeftOutParameterName)
				record.passedArguments.append(PassedArgument(
					parameterName: ReservedName.mockIsLeftOutParameterName,
					type: .simple(name: "Bool", generics: []),
					value: mockIsLeftOutRead(of: declaration, builtBy: world.parents(of: declaration).first?.parent ?? world.rootDeclaration, in: world, slots: enteredSlots),
					staysOutsideSendableFunctions: false,
				))
			}
			var leftOut = ConstructionAlternative(
				closure: isLeftOut,
				bindingName: nil,
				requiresAbsent: [],
				use: .constructionWhenSet(keepingArgumentsAt: record.arguments.indices.filter { !leftToDefaults.contains($0) }),
				resultWrapper: nil,
			)
			let configuredAfresh = mockConfigurationType(of: instantiable, in: world).asSource
			for (position, argument) in readAfresh {
				let call = mockConfigurationStoresAsClosure(argument, storesFieldsAsClosures: storesFieldsAsClosures) ? "()" : ""
				leftOut.argumentsMadeOfOtherArguments[position] = [.text("\(configuredAfresh)().\(argument.label.spelledAsMemberReference)\(call)")]
			}
			record.alternatives.insert(leftOut, at: 0)
			leftOutRead = isLeftOut
		}
		guard publicMock != nil else {
			// An internal mock's node that passes a field to a `@Sendable` `@autoclosure` reads the locals its parent's body
			// binds before its function, which captures them, and is handed nothing (`startsSendableAutoclosureExtraction(_:in:)`), as does
			// each node beneath it, reading its own locals of that extraction.
			guard let start = sendableAutoclosureExtractionStartByDeclaration?[Int(declaration)] ?? nil, let locals = publicMockActorLocals(of: declaration, startedBy: start, in: world) else {
				if takesSendableAutoclosureFieldsAsArguments(declaration, in: world) {
					// Each call hands the function the fields it passes to a `@Sendable` `@autoclosure`, read of the overrides it
					// hands, so the autoclosure captures the parameter, never the overrides
					// (`takesSendableAutoclosureFieldsAsArguments(_:in:)`): a function handed its overrides takes them after
					// those, and one that takes the places its world's cycles enter is handed them with the places, by every call
					// (`mockArgumentsHanded(to:labeled:by:in:slots:)`).
					// Every other node is handed its overrides (`mockOverrideSlot(of:labeled:typed:in:hasFunction:handsOverridesToChildren:isSendable:slots:)`):
					// it has a function, since its construction reads a field (`alwaysDeclaresFunction`); it is built in no
					// `@Sendable` function and sent to no actor (`takesSendableAutoclosureFieldsAsArguments(_:in:)`); and, not
					// starting an extraction, it has more than one parent, so the root alone does not build it, and a `@Sendable`
					// function that captures its local and is its first parent makes it a shared child of that function
					// (`isSharedChildOfSendableFunction(_:in:)`), or, in a world that takes rows, is refused itself
					// (`mockSendableRefusals(of:in:filledCalls:)`). Its fields are then read where its override is.
					let takesEnteredPlaces = enteredSlots.map { takesMockEnteredPlaces(declaration, in: $0) } ?? false
					let handedOverrides = record.passedArguments.first(where: { $0.parameterName == ReservedName.mockOverridesParameterName })
					let fieldArguments = sendableAutoclosureFieldArguments(of: declaration, readOf: takesEnteredPlaces ? Self.mockEnteredConfiguration : handedOverrides?.value ?? slot.value, hasConfiguration: hasConfiguration, staysOutsideSendableFunctions: !takesEnteredPlaces && handedOverrides?.staysOutsideSendableFunctions == true, in: world)
					record.passedArguments += takesEnteredPlaces ? [] : fieldArguments.map(\.argument)
					for (position, argument) in fieldArguments {
						record.argumentValues[position] = .spliced([.value(.passedArgument(argument.parameterName)), .text("()")])
					}
				}
				return readingInlinePlaceBuilder(record, of: declaration, variant: variant, in: world)
			}
			record.passedArguments = []
			for ((position, argument), field) in zip(fieldArguments, locals.fields) {
				record.argumentValues[position] = publicMockSendableFieldValue(of: argument, readFrom: field.local, storesFieldsAsClosures: storesFieldsAsClosures)
			}
			// The local holds the configuration's builder, which returns the concrete type, so an erased node wraps its result
			// in the property's type, as `mockErasedDecoration(of:)` wraps a builder read from the configuration itself.
			record.alternatives = [ConstructionAlternative(
				closure: .read(locals.builder.local),
				bindingName: ReservedName.configurationBuilderPropertyName,
				requiresAbsent: [],
				use: .calledWithConstructionArguments,
				resultWrapper: isConfigured && record.isErased ? record.property.typeDescription.asInstantiatedTypeSpelledAsDeclared : nil,
			)]
			return readingInlinePlaceBuilder(record, of: declaration, variant: variant, in: world)
		}
		if let start = publicMockActorExtractionStart(of: declaration, in: world), !readsConfigurationOfEnteredPlaces(declaration, inExtractionStartedBy: start, in: world, slots: enteredSlots), let locals = publicMockActorLocals(of: declaration, startedBy: start, in: world) {
			// A node built for an actor's argument reads the locals of its extraction (`NodeRecords+PublicMockActor.swift`),
			// which its function captures, and is handed nothing but the places its world's cycles enter, where its function
			// takes them: a call inside it that closes a cycle hands them on (`mockArgumentsHanded(to:labeled:by:in:slots:)`).
			// A node that takes the `Sendable` places its world's cycles enter, or is built beneath one, reads its
			// configuration of them instead, which every call hands it: no parent's body binds the extraction's locals for it.
			// A public configuration's local holds every field behind a closure, a function's too
			// (`publicSendableMemberValueType(of:)`).
			record.passedArguments = record.passedArguments.filter { takesEnteredPlaces && $0.parameterName == ReservedName.mockEnteredPlacesParameterName || $0.parameterName == ReservedName.mockIsLeftOutParameterName }
			for ((position, argument), field) in zip(fieldArguments, locals.fields) {
				record.argumentValues[position] = world.mockRootNames.publicMock == nil
					? publicMockSendableFieldValue(of: argument, readFrom: field.local, storesFieldsAsClosures: storesFieldsAsClosures)
					: .spliced([.value(.read(field.local)), .text("()")])
			}
			if isConfigured {
				record = publicMockConstruction(of: record, instantiable: instantiable, usesMockInitializer: handWrittenMock != nil, builderValue: .read(locals.builder.local))
			} else {
				record.alternatives = [ConstructionAlternative(
					closure: .read(locals.builder.local),
					bindingName: ReservedName.configurationBuilderPropertyName,
					requiresAbsent: [],
					use: .calledWithConstructionArguments,
					resultWrapper: nil,
				)]
			}
		} else if let locals = world.parents(of: declaration).lazy.compactMap({ publicMockExtractionLocals(handedBy: $0.parent, to: declaration, in: world, slots: enteredSlots) }).first {
			// A configured node each parent builds in an extraction of its own takes the locals its builder and fields are
			// read into as its arguments, which each parent hands from its own extraction (`mockPlace(_:record:of:builtBy:in:slots:)`).
			let builderName = ReservedName.configurationBuilderPropertyName
			record.passedArguments = [PassedArgument(parameterName: builderName, type: locals.builder.local.property.typeDescription, value: .read(locals.builder.local), staysOutsideSendableFunctions: false)]
			for ((position, argument), field) in zip(fieldArguments, locals.fields) {
				record.passedArguments.append(PassedArgument(parameterName: argument.label, type: field.local.property.typeDescription, value: .read(field.local), staysOutsideSendableFunctions: false))
				// A public configuration's local holds every field behind a closure, a function's too
				// (`publicSendableMemberValueType(of:)`).
				record.argumentValues[position] = .spliced([.value(.passedArgument(argument.label)), .text("()")])
			}
			// Then the builder and fields, or the override closure, of each leaf it builds in place, which the leaf's
			// construction reads.
			record.passedArguments += locals.leaves.flatMap(\.arguments).map { argument in
				PassedArgument(parameterName: argument.parameterName, type: argument.local.local.property.typeDescription, value: .read(argument.local.local), staysOutsideSendableFunctions: false)
			}
			record = publicMockConstruction(of: record, instantiable: instantiable, usesMockInitializer: handWrittenMock != nil, builderValue: .passedArgument(builderName))
		} else if let parameters = publicMockLeafParameters(of: declaration, in: world, slots: enteredSlots), let builder = parameters.first {
			// A leaf of such a node reads what its parent's function takes for it (`publicMockExtractionLocals(handedBy:to:in:slots:)`):
			// a configured leaf's function takes its builder and fields from those parameters, and any other leaf calls its
			// override closure.
			if isConfigured {
				let builderName = ReservedName.configurationBuilderPropertyName
				record.passedArguments = [PassedArgument(parameterName: builderName, type: builder.type, value: .passedArgument(builder.name), staysOutsideSendableFunctions: false)]
				for ((position, argument), field) in zip(fieldArguments, parameters.dropFirst()) {
					record.passedArguments.append(PassedArgument(parameterName: argument.label, type: field.type, value: .passedArgument(field.name), staysOutsideSendableFunctions: false))
					record.argumentValues[position] = mockConfigurationStoresAsClosure(argument, storesFieldsAsClosures: storesFieldsAsClosures)
						? .spliced([.value(.passedArgument(argument.label)), .text("()")])
						: .passedArgument(argument.label)
				}
				record = publicMockConstruction(of: record, instantiable: instantiable, usesMockInitializer: handWrittenMock != nil, builderValue: .passedArgument(builderName))
			} else {
				record.passedArguments = []
				record.alternatives = [ConstructionAlternative(
					closure: .passedArgument(builder.name),
					bindingName: ReservedName.configurationBuilderPropertyName,
					requiresAbsent: [],
					use: .calledWithConstructionArguments,
					resultWrapper: nil,
				)]
			}
		} else if isConfigured {
			// A public mock's `SafeDIOverrides` is not `Sendable`, so a `@Sendable` function reads a local of each member it
			// reads, which its parent's body binds before it (`publicMockSendableBindingPlaces(of:record:in:slots:)`). A function that
			// takes the places its world's cycles enter reads its configuration there instead, which is `Sendable` where the
			// places must be.
			let sendableLocals = record.isSendable && !takesEnteredPlaces ? publicMockSendableLocals(of: declaration, labeled: record.property.label, in: world) : []
			// Each local holds its field behind a closure, a function's too (`publicSendableMemberValueType(of:)`).
			for ((position, _), (local, _)) in zip(fieldArguments, sendableLocals) {
				record.argumentValues[position] = .spliced([.value(.read(local)), .text("()")])
			}
			// The function reads those locals alone where no child reads its overrides, so it is handed no configuration, which
			// its parent holds no local of.
			if !sendableLocals.isEmpty, !isConfiguredForChildren {
				record.passedArguments = []
			}
			let builderValue = sendableLocals.last.map { ValuePath.read($0.local) } ?? .member(ReservedName.configurationBuilderPropertyName, of: slot.value)
			record = publicMockConstruction(of: record, instantiable: instantiable, usesMockInitializer: handWrittenMock != nil, builderValue: builderValue)
			// A public construction function tries no alternative, so a place entered left out reads each field's default where
			// its construction does, as the construction of a node with no configuration reads it, and no builder: it never makes
			// its configuration, whose fields would hold one evaluation of each default for every build through the place.
			if let leftOutRead {
				record = publicMockConstruction(of: record, readingDefaultsWhere: leftOutRead, fieldArguments: fieldArguments, instantiable: instantiable, usesMockInitializer: handWrittenMock != nil)
			}
		}
		if let property = world.property(of: declaration), let value = promotedValueTriedFirst(for: property, in: world), world.edges(from: world.rootDeclaration).contains(declaration) {
			if record.property.propertyType.isConstant {
				// Built in line, the constant reads the value as its first alternative; built in a function, its call
				// reads it first (`BuiltPlaceRecord.wrapperValueTriedFirst`), so that nothing beneath it is built when it is passed.
				record.alternatives.insert(publicMockPromotedAlternative(named: value.name, of: record.property.typeDescription), at: 0)
			}
			// A wrapper's function builds the wrapped value, so the wrapper `mock()` takes is tried around the binding.
			record.wrapperValueTriedFirst = value
		}
		return record
	}

	/// The value a public mock's `mock()` takes for `property`, a child of its root, which the root's binding of the child
	/// reads before it builds its own; `nil` where the root promotes no such property. Another parent's child of the same
	/// property builds its own, so a caller asks for the root's child alone.
	static func promotedValueTriedFirst(for property: Property, in world: some NodeRecordVariantFacts) -> ValueTriedFirst? {
		guard let publicMock = world.mockRootNames.publicMock, publicMock.promotedProperties.contains(property) else { return nil }
		return ValueTriedFirst(name: publicMock.promotedParameterNames[property] ?? property.label)
	}

	/// The default-valued arguments among `fieldArguments` that the construction of `declaration`, which has no
	/// configuration, reads from a configuration of its type built afresh, as the walk reads them where no override
	/// reaches a node (`MockLowering.Walk.constructionArguments`): where the node is built with `init`, each default its
	/// type's hand-written mock declares too, under the same label and type, whose default the configuration holds. A node
	/// built with its hand-written mock leaves every default to the mock's own.
	static func mockFieldArgumentsReadAfresh(
		of declaration: DeclarationID,
		among fieldArguments: [(position: Int, argument: Initializer.Argument)],
		in world: some NodeRecordVariantFacts & NodeRecordParentFacts,
	) -> [(position: Int, argument: Initializer.Argument)] {
		let instantiable = world.scope(of: declaration).instantiable
		guard world.construction(of: declaration) != .handWrittenMock, let mockInitializer = instantiable.mockInitializer else { return [] }
		let handWrittenDefaults = ScopeGenerator.DefaultParameter.defaultParameters(of: mockInitializer, dependencies: instantiable.dependencies)
		return fieldArguments.filter { _, argument in
			handWrittenDefaults.contains { $0.isDefault(forParameterLabeled: argument.label, ofType: argument.typeDescription.strippingEscaping) }
		}
	}

	/// The type of the override of `record`'s node, of `instantiable`'s type: its configuration where `isConfigured`, and
	/// otherwise its override closure, as the configuration that holds it spells it
	/// (the type 2.4.6's tree walk gave a node's override closure), `@Sendable` where `isSendable`: a `@Sendable` function captures it.
	static func mockOverrideType(of record: BuiltPlaceRecord, usesHandWrittenMock: Bool, isConfigured: Bool, isSendable: Bool, instantiable: Instantiable) -> TypeDescription {
		if isConfigured {
			mockConfigurationType(of: instantiable)
		} else {
			.unknown(text: "(\(isSendable ? "@Sendable " : "")\(MockLowering.BuilderParameters(of: instantiable, usesMockInitializer: usesHandWrittenMock).closureType(returning: record.property.typeDescription.asInstantiatedTypeSpelledAsDeclared.asSource)))?")
		}
	}

	/// Where `declaration`, a node of a mock root's world built as the property labeled `label`, reads its override, a
	/// value of `type`: the field of its parent's configuration under its label. Every function is declared in the root's
	/// body, where it can capture no other function's argument, so a node with a function of its own is handed the value
	/// as a passed argument named as `mock()`'s own overrides are, which its body reads as the root's reads `mock()`'s; a
	/// node built in place reads the field where it is built. A function that only the root's body calls, and whose body
	/// alone reads the value, captures `mock()`'s own overrides instead and takes no argument, as the walk writes it: its
	/// one parent's configuration is `mock()`'s. A function that hands its overrides to its children keeps the argument,
	/// since a child built under two parents reads one name in both. A `@Sendable` function can neither capture the
	/// overrides nor be handed them, so it reads the local its parent's body binds the value to before it, as the walk
	/// writes it (`NodeRecords+MockSendable.swift`). Each record of a mock root's world takes its override from here, so
	/// that no record spells the path.
	/// - Parameters:
	///   - hasFunction: Whether the node is built in a function of its own.
	///   - handsOverridesToChildren: Whether the value is a configuration whose fields the node's children read.
	///   - isSendable: Whether the node's function is `@Sendable`.
	///   - slots: The slots of the places the world's cycles enter, and which nodes take them; `nil` for a world with no
	///     cycle.
	/// - Returns: The value the node's own construction reads, and what each call of its function hands it.
	static func mockOverrideSlot(
		of declaration: DeclarationID,
		labeled label: String,
		typed type: TypeDescription,
		in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts,
		hasFunction: Bool,
		handsOverridesToChildren: Bool,
		isSendable: Bool,
		slots: MockEnteredSlots?,
	) -> (value: ValuePath, passedArguments: [PassedArgument]) {
		let field = mockConfigurationField(named: label)
		guard hasFunction else { return (field, []) }
		// A `@Sendable` function can neither capture the overrides nor be handed them: its value is read into a local before
		// it (`mockOverridesBindingPlace(of:record:in:slots:hasConfigurationByDeclaration:)`), which the function captures where the root's body declares both,
		// and is handed elsewhere. A wrapper an actor is sent reads its value so too, since its closure is sent with it.
		// A node built in a `@Sendable` function of its own beneath a `@Sendable` function that captures its local reads its field
		// of that local, as a plain function there does: the walk nests its function in its parent's, which reads the local.
		guard !isSendable || readsCapturedLocalAsSendableNode(declaration, in: world, slots: slots), !isWrapperSentToActor(declaration, in: world) else { return mockSendableOverrideSlot(of: declaration, labeled: label, typed: type, in: world) }
		// A function a `@Sendable` function calls captures the local that function captures, as the walk's reads do
		// (`readsOverridesCapturedBySendableFunction(_:in:slots:)`); the type-key layout declares it in the root's body.
		if readsOverridesCapturedBySendableFunction(declaration, in: world, slots: slots) {
			return (field, [])
		} else if !handsOverridesToChildren, world.isBuiltByRootAlone(declaration) {
			return (.member(label, of: .rootDeclaration(ReservedName.mockOverridesParameterName)), [])
		} else {
			// The overrides are not `Sendable`: no call inside a `@Sendable` function hands them on, but those of the `Sendable`
			// form a function that takes the places was handed with them, and those a child of a `@Sendable` function with
			// another parent is handed (`isSharedChildOfSendableFunction(_:in:)`), and those of a node beneath a `@Sendable` node
			// whose function is handed its configuration (`isBeneathSendableNodeHandedItsConfiguration(_:in:)`).
			return (
				.passedArgument(ReservedName.mockOverridesParameterName),
				[PassedArgument(parameterName: ReservedName.mockOverridesParameterName, type: type, value: field, staysOutsideSendableFunctions: mockOverridesStayOutsideSendableFunctions(of: declaration, in: slots) && !isSharedChildOfSendableFunction(declaration, in: world) && !isBeneathSendableNodeHandedItsConfiguration(declaration, in: world))],
			)
		}
	}

	/// The override of the node built as the property labeled `label`, as the body that builds the node reads it: the
	/// field under that label of the overrides the body hands its children (`.handedToChildrenByPlacingBody`), which
	/// each body that places the node's record resolves to its own (`mockOverridesOfChildren(of:in:slots:)`): the overrides
	/// its function was handed, which the root's body reads of `mock()`'s own, or the local a `@Sendable` function
	/// captures (`mockPlace(_:record:of:builtBy:in:slots:)`).
	static func mockConfigurationField(named label: String) -> ValuePath {
		.member(label, of: .handedToChildrenByPlacingBody)
	}

	/// `children` with the receives `receivesBoundAgain` binds again at their top, but after the loop rebinding of each
	/// name apart one of them reads: a loop member the mock's root names apart is made again in the node's function under
	/// that name (`loopRebindings(of:functionName:cycleParameters:in:mockLoopLevels:ownFunctionArguments:enteredSlots:)`),
	/// which a receive of the member's label bound again then reads; and after the node's own binding of a name apart one
	/// of them reads.
	static func childrenAfterReceivesBoundAgain(_ receivesBoundAgain: [MockReceiveBoundAgain], children: [GeneratedCode]) -> [GeneratedCode] {
		let namesRead = Set(receivesBoundAgain.compactMap(\.nameApart?.label))
		let rebindingCount = children.lastIndex { child in
			switch child.placeRecord {
			case let .closer(closer)?:
				namesRead.contains(closer.property.label)
			case let .alias(binding)?:
				// So is the binding the node makes at its top of a dependency `mock()` takes as a `@Sendable` autoclosure, under
				// its name apart (`mockBindingsAtTopOfFunction(of:in:)`), which a receive bound again from that name reads.
				namesRead.contains(binding.property.label)
			case .built?, nil:
				false
			}
		}.map { $0 + 1 } ?? 0
		return Array(children.prefix(rebindingCount)) + receivesBoundAgain.map(\.place) + children.dropFirst(rebindingCount)
	}

	/// Whether `declaration`, a child of the mock root's level the mock names apart, is also built in line by another
	/// parent (not called on a cycle). One record serves every build of the node, and the other parent's body reads it
	/// under its label, so the node binds its label wherever it is built, as a node beneath the root does, and only the
	/// root's body reads its override under the name apart (`mockPlace(_:record:of:builtBy:in:slots:)`), which the root's
	/// overrides hold it under (`mockRootSurface(in:handWrittenMockDefaultParameters:)`). The root's own place binds the
	/// label only where the root's scope leaves it free (`rootPlaceBindsLabelBesideNameApart(_:in:)`).
	static func bindsUnderLabelBesideNameApart(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> Bool {
		// The world shares one declaration per property, so another parent is any type that instantiates the same property:
		// the mocked type built again on a cycle, or another type. A row of the mock worlds' shared graph holds no root
		// (`MockWorldsTable`), nor does a world whose edges it reads.
		guard world.isMockWorld, world.edges(from: world.rootDeclaration).contains(declaration), let property = world.property(of: declaration), world.rootLevelNames.nameApart(of: property) != nil, let edges = world as? any NodeRecordEdgeFacts else { return false }
		return world.parents(of: declaration).contains { parent in
			// A parent that calls the node on a cycle (`TypeFactsEdge.isCallEdge`) does not build it in line.
			parent.parent != world.rootDeclaration && !edges.edgeFacts(from: parent.parent).contains { $0.child == declaration && $0.isCallEdge }
		}
	}

	/// Whether the mock root's own place of `declaration`, a child of its level that another parent builds in line
	/// (`bindsUnderLabelBesideNameApart(_:in:)`), binds its name apart, as the walk does, while the other parent's place
	/// binds its label. The root's scope holds the label already where a parameter of `mock()` keeps it (a forwarded
	/// property, or a default-valued argument of the mocked type's construction) or where another child of the level of
	/// the label is built in line elsewhere too: binding the label there would hide that parameter, or declare the label
	/// twice.
	static func rootPlaceKeepsNameApart(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> Bool {
		guard bindsUnderLabelBesideNameApart(declaration, in: world), let label = world.property(of: declaration)?.label else { return false }
		let rootInstantiable = world.scope(of: world.rootDeclaration).instantiable
		let parameterLabels = rootInstantiable.dependencies.filter { $0.source == .forwarded }.map(\.property.label) + ScopeGenerator.defaultValuedMockParameterArguments(of: rootInstantiable).map(\.argument.label)
		return parameterLabels.contains(label) || world.edges(from: world.rootDeclaration).contains { other in
			other != declaration && world.property(of: other)?.label == label && bindsUnderLabelBesideNameApart(other, in: world)
		}
	}

	/// Whether the mock root's own place of `declaration`, a child of its level it names apart, binds its label: another
	/// parent builds it in line (`bindsUnderLabelBesideNameApart(_:in:)`), and the root's scope leaves the label free
	/// (`rootPlaceKeepsNameApart(_:in:)`).
	static func rootPlaceBindsLabelBesideNameApart(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> Bool {
		bindsUnderLabelBesideNameApart(declaration, in: world) && !rootPlaceKeepsNameApart(declaration, in: world)
	}
}
