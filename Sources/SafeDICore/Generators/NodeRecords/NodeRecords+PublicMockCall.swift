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

/// A call of another module's public mock: a leaf of a mock world whose scope carries the called tier's stored plan
/// (`ConstructionScope.publicMockCall`), built by `__safeDI_mock` with the tier's parameters and the called mock's own
/// `SafeDIOverrides`, read from the enclosing configuration under the node's label, on the line after the mock's guard line
/// (`MockLowering.Walk.publicMockCallNode`). Its subtree is the called module's, so the record holds no children.
///
/// This stage makes a constant or an `Instantiator` of the called type that fills no builder, passes none up, and reads its
/// override from its parent's configuration. Every other call keeps its world on the walk, with the refusal that names its
/// shape.
/// What an override closure of a call of another module's public mock is handed for a builder the call fills: the
/// builder `mock()` takes for the fill's places, which it takes for every hole type and family its calls fill
/// (`calling-mock-hole-builders.md`), so that a builder a test passes is never ignored, or else a function over the call's
/// fill (`PublicMockCallFillRecords.OverrideFill`; `ScopeGenerator.FillPlaceBindings.HoleBuilder`, whose text this
/// spells piece by piece, since the engine spells each value the fill is handed). The fill is of a plain place, the only
/// one `filledCallRefusal(of:in:filledCalls:)` admits, so the function takes nothing and returns the value.
struct MockOverrideFill: Sendable {
	let fill: PublicMockCallFillRecords.OverrideFill
	let builder: MockFilledCallBuilder

	/// The pieces of the function, given the position of the argument the call passes each parameter of the called mock,
	/// by the parameter's name: a value the fill takes that the call passes none of is read by its label.
	func pieces(positionByParameterName: [String: Int]) -> [CalledArgumentPiece] {
		guard builder.isOptional else { return [.text("{ \(builder.name)() }")] }
		var pieces = [CalledArgumentPiece.text("{ if let \(builder.name) { \(builder.name)() } else { \(fill.functionName)(")]
		for (index, label) in fill.parameterLabels.enumerated() {
			pieces.append(.text("\(index == 0 ? "" : ", ")\(label.spelledAsArgumentLabel): "))
			pieces.append(positionByParameterName[label].map { .argument(at: $0) } ?? .text(label))
		}
		pieces.append(.text(") } }"))
		return pieces
	}
}

extension NodeRecords {
	/// The claim of a node that calls another module's public mock: the kind, which makes the stage-1 refusals of a call
	/// (`construction`; and `onlyIfAvailable`, since the leaf receives only if available each parameter its tier omits,
	/// which no call passes), and a refusal of its own for each shape of a call this stage does not make yet. `nil` for any
	/// other node. The called type always has an initializer, since a public mock is never `mockOnly`. Every other stage-1
	/// check still runs on the node, so a call held lazily, erased, `@Sendable` or on a cycle is refused by that check.
	static func publicMockCallClaim(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordCallSources & NodeRecordParentFacts, filledCalls: inout FilledCallRecordsMemo) -> NodeRecordClaim? {
		guard world.construction(of: declaration) == .publicMockCall else { return nil }
		let scope = world.scope(of: declaration)
		guard let call = scope.publicMockCall else { return nil }
		var refusals = [NodeRecordRefusal]()
		let fills = scope.holeArguments.contains { argument in
			switch argument {
			case .fill:
				true
			case .passUp:
				false
			}
		}
		// A call that fills a builder declares its fills and level functions in a builder function of its own, which the
		// records make for a call of the shape `filledCallRefusal(of:in:filledCalls:)` admits.
		let fillRefusal = fills ? filledCallRefusal(of: declaration, in: world, filledCalls: &filledCalls) : nil
		if let fillRefusal {
			refusals.append(fillRefusal)
		}
		// A builder the call passes up is `mock()`'s, which the record reads under the name `mock()` binds it apart by
		// (`MockRootNames.passedUpBuilderName(of:)`); one `mock()` takes no builder for is left to the walk.
		// An override closure is handed a builder the call passes up as it is, where the call passes the called mock a struct
		// made of it.
		// A builder the call fills is handed what its fills make (`publicMockFilledCallRecord`), never one `mock()` takes:
		// only a builder whose routes reach a place the call does not fill is passed up (`PublicMockCall.passedUpBuilders`),
		// whether or not the records make the call's fills.
		let passedUpLabels = Set(call.passedUpBuilders.map(\.label))
		if call.passedParameters.contains(where: { $0.builder != nil && passedUpLabels.contains($0.name) && world.mockRootNames.passedUpBuilderName(of: $0.dependency.property) == nil }) {
			refusals.append(.publicMockCallPassesUp)
		}
		// One record makes the call under every parent: a call whose overrides one parent's configuration holds as they are
		// and another's as a `@Sendable` closure (`callReadsOverridesOfSendableForm(_:in:)`) reads them as they are, and
		// each body of the second kind makes them of its closure where it places the record
		// (`mockPublicMockCall(_:of:builtBy:in:)`). A call that fills a builder is written where its place is
		// (`publicMockFilledCallRecord`), which no body makes again, so one whose parents hold both forms is left to the walk.
		if fills, call.takesOverrides, callReadsOverridesOfSendableForm(declaration, in: world) == nil {
			refusals.append(.mockOverrideNotParentField)
		}
		// The leaf receives only if available each parameter its tier omits, which the call never passes, and each `T? = nil`
		// parameter of the tier, which the call passes what the caller's tree holds, or `nil`: the variant's answer, which the
		// record reads (`passedOnlyIfAvailable(_:by:variant:in:)`).
		// The call makes its record of the builders it passes up and of the fills `filledCallRefusal(of:in:filledCalls:)` admits
		// (`.fill` is stage 1's refusal of any hole argument).
		return NodeRecordClaim(kind: .publicMockCall, discharges: fillRefusal == nil ? [.construction, .onlyIfAvailable, .fill] : [.construction, .onlyIfAvailable], refusals: refusals)
	}

	/// The refusal of `declaration`, a call of another module's public mock that fills a builder, where its records do not
	/// make it yet, once a test turns on records of filled calls (`NodeRecordsObservation.recordsFilledCalls`), and `nil`
	/// where they do: a constant call, or one an `Instantiator` holds, whose function declares the fills and takes what the
	/// call is forwarded, not erased, written where its place is in each body that builds it, whose fills each build, at a place that is not
	/// erased, a type of no hand-written mock whose tree its initializers alone build
	/// (`buildsTreeRecordsMake(_:in:filledCalls:)`), are handed nothing of the caller's scope, read from
	/// above them only what they bind, take, or find declared by a type around the call (a value only `mock()` takes, which
	/// no type declares, is left to the walk), and return the value they bind. Every other call is left to the walk, as is a
	/// call that binds a receive again (`publicMockFilledCallRecord`).
	private static func filledCallRefusal(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts & NodeRecordWorldCounts, filledCalls: inout FilledCallRecordsMemo) -> NodeRecordRefusal? {
		guard NodeRecordsObservation.recordsFilledCalls,
		      world.kind(of: declaration) == .constant || world.kind(of: declaration) == .instantiator,
		      !world.isErased(declaration),
		      case let .success(records) = filledCalls.publicMockRecords(of: declaration, in: world),
		      records.fills.allSatisfy({ fill in
		      	fill.signature.returnsBoundValue
		      		&& !fill.facts.hole.erasedToConcreteExistential
		      		&& fill.facts.callerReads.isEmpty
		      		&& Set(fill.facts.readLabels).isSubset(of: fill.outerDeclarations.map(\.label))
		      		&& world.scope(of: fill.facts.declaration).instantiable.mockInitializer == nil
		      })
		else { return .publicMockCallFills }
		for fill in records.fills where !buildsTreeRecordsMake(fill.facts.declaration, in: world, filledCalls: &filledCalls) {
			return .publicMockCallFills
		}
		return nil
	}

	/// Whether the records make the tree of `fill`, a fill of a call of another module's public mock: every node beneath it
	/// is a constant that is not erased, built with the initializer of a type that declares no public mock, and built by no
	/// body outside the fill's tree, so the records make each as production builds it, reading no override
	/// (`insideFillClaim(of:in:filledCalls:)`); and no other fill of the world builds its type, whose body the walk would
	/// declare once for both (`MockLowering.Walk.declareFillBodies`), even where it builds nothing else, as where a mock root
	/// reaches one call at two places. A place of a public mock built inline in the tree is bound from a builder `mock()`
	/// takes, which no record reads yet. Every other fill is left to the walk.
	private static func buildsTreeRecordsMake(_ fill: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts & NodeRecordWorldCounts, filledCalls: inout FilledCallRecordsMemo) -> Bool {
		guard filledCalls.isOnlyFillOfItsType(fill, in: world) else { return false }
		guard !world.edges(from: fill).isEmpty else { return true }
		var tree: Set<DeclarationID> = [fill]
		var pending = Array(world.edges(from: fill))
		while let node = pending.popLast() {
			guard tree.insert(node).inserted else { continue }
			guard world.construction(of: node) == .initializer,
			      world.kind(of: node) == .constant,
			      !world.isErased(node),
			      world.scope(of: node).instantiable.generateMock != .public
			else { return false }
			pending.append(contentsOf: world.edges(from: node))
		}
		return tree.allSatisfy { node in
			node == fill || world.parents(of: node).allSatisfy { tree.contains($0.parent) }
		}
	}

	/// The type of the member of the enclosing configuration that configures `call`, of `calledType`'s public mock, called
	/// through `calledFunction` for a node built as `property`: the called mock's own overrides where it takes them, else the
	/// closure that builds the called type, handed what the call passes the called mock (`MockLowering.PublicMockCallNode`'s
	/// `overrideClosureType`). The call's record and the member of its parent's configuration both ask here.
	static func publicMockCallOverrideType(of call: PublicMockCall, calledType: TypeDescription, calledFunction: Initializer, builtAs property: Property) -> TypeDescription {
		if call.takesOverrides {
			.nested(name: ReservedName.mockOverridesTypeName, parentType: calledType, generics: [])
		} else {
			.unknown(text: "(\(publicMockCallOverrideClosureType(of: call, calledFunction: calledFunction, builtAs: property)))?")
		}
	}

	/// The closure that builds the type of a call of a public mock that takes no overrides, handed what the call passes
	/// `calledFunction`, for a node built as `property`.
	static func publicMockCallOverrideClosureType(of call: PublicMockCall, calledFunction: Initializer, builtAs property: Property) -> String {
		let parameterTypes = calledFunction.arguments.map { argument in
			(argument.typeDescription.strippingEscaping.autoclosureValueType ?? argument.typeDescription)
				.asFunctionParameter(amongTypesDeclaredEscaping: call.typesDeclaredEscaping)
				.asSource
		}
		return "(\(parameterTypes.joined(separator: ", "))) -> \(property.typeDescription.asInstantiatedTypeSpelledAsDeclared.asSource)"
	}

	/// The function of the called tier the call passes its arguments to: the leaf's mock, which takes the tier's
	/// parameters (`publicMockLeafInstantiable`), where it returns the property's type, as the walk chooses it.
	static func calledMockFunction(of instantiable: Instantiable, builtAs property: Property?) -> Initializer? {
		guard let property else { return nil }
		return instantiable.mockReturnTypeIsCompatible(withPropertyType: property.typeDescription.asInstantiatedType) ? instantiable.mockInitializer : instantiable.initializer
	}

	/// Where a call passes a tier's parameter the leaf receives only if available: the nearest declaration of its label,
	/// where every call into the variant binds the read of whether it is handed a value (`ReadChannel.optional`) to a
	/// declaration. A variant's keys leave that answer out (rule 1), so it is read from what each call hands its callee
	/// (`TypeFactsWorld.sources(ofCall:of:)`), followed up through each call that passes its caller's answer through. A
	/// declaration still being built, a lazy or optional form, or no declaration at all (where a mock binds its own
	/// override of the value, which the root's body answers) is a shape this stage does not make. Calls that disagree are
	/// among these, since every call that does not hand a declaration refuses.
	private static func passedOnlyIfAvailable(
		_ dependency: Dependency,
		by declaration: DeclarationID,
		variant: VariantID,
		in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordCallSources,
	) throws(NodeRecordRefusal) -> ArgumentSource {
		let reads = world.reads(of: declaration)
		guard let position = reads.indices.first(where: {
			let asked = world.read(reads[$0])
			return asked.channel == .optional && world.text(ofLabel: asked.label) == dependency.property.label
		}) else { throw .onlyIfAvailable }
		// Each variant whose callers' answers are still to read, with the position of the read in its run of keys. Variants
		// that pass the answer through one another, around a loop or along two paths to one caller, are each read once:
		// a pair is followed the first time it is met, and reading it again would check the same calls.
		var pending = [VariantPosition(variant: variant, position: position - reads.startIndex)]
		var followed = Set(pending)
		while let next = pending.popLast() {
			let callee = next.variant
			var isCalled = false
			for caller in 0..<Int32(world.variantCount) {
				for (edgeIndex, called) in world.calls(of: caller).enumerated() where called == callee {
					let sources = world.sources(ofCall: edgeIndex, of: caller)
					let source = sources[sources.startIndex + next.position]
					switch source.kind {
					case .passedThrough:
						let passingCaller = VariantPosition(variant: caller, position: Int(source.payload))
						if followed.insert(passingCaller).inserted {
							pending.append(passingCaller)
						}
					case .bound, .none:
						guard source.kind == .bound, world.answer(source.answer).form == .declared else { throw .onlyIfAvailable }
					}
					isCalled = true
				}
			}
			guard isCalled else { throw .onlyIfAvailable }
		}
		return .binding(label: dependency.property.label)
	}

	/// A variant, with the position of a read in its run of keys.
	private struct VariantPosition: Hashable {
		let variant: VariantID
		let position: Int
	}

	/// The record of `declaration`'s place, a node of kind `publicMockCall`.
	static func publicMockCallRecord(
		of declaration: DeclarationID,
		variant: VariantID,
		in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordCallSources & NodeRecordParentFacts,
		receivesBoundAgain: [MockReceiveBoundAgain],
		enteredSlots: MockEnteredSlots?,
		typesDeclaredEscaping: Set<TypeDescription>,
		children _: [GeneratedCode],
		filledBuilderValues: [String: String] = [:],
		overrideFills: [String: MockOverrideFill] = [:],
		isSpelledInPlace: Bool = false,
	) throws -> BuiltPlaceRecord {
		let scope = world.scope(of: declaration)
		let instantiable = scope.instantiable
		// A call is a node built as a property, whose leaf takes the called tier's parameters as its mock's
		// (`publicMockLeafInstantiable`).
		guard let property = world.property(of: declaration),
		      let call = scope.publicMockCall,
		      let initializer = calledMockFunction(of: instantiable, builtAs: property)
		else { throw NodeRecordRefusal.construction }
		let calledType = instantiable.concreteInstantiable
		var arguments = [PlaceRead]()
		// Each builder the call passes up is bound again under the label the leaf receives it as, first in the call's function,
		// from the name `mock()` binds it apart by (`mockNamesReadApart(in:)`).
		var builderStructValues = [Int: ValuePath]()
		// The position of the argument the call passes each parameter of the called mock, by the parameter's name, and the
		// label of each builder the call fills, by its position.
		var positionByParameterName = [String: Int]()
		var filledLabelByPosition = [Int: String]()
		for calledArgument in initializer.arguments {
			positionByParameterName[calledArgument.innerLabel] = arguments.count
			// A builder the call fills is handed what its fills make (`publicMockFilledCallRecord`), spelled where the call is.
			if let value = filledBuilderValues[calledArgument.label] {
				filledLabelByPosition[arguments.count] = calledArgument.label
				builderStructValues[arguments.count] = .spliced([.text(value)])
				arguments.append(PlaceRead(argumentLabel: calledArgument.label, label: calledArgument.label, property: Property(label: calledArgument.label, typeDescription: .void(.tuple)), source: .spelledArgument(calledArgument.label), staysOutsideSendableFunctions: true))
				continue
			}
			// The leaf receives a builder the call passes up as its label alone, which no argument's type matches: the called
			// mock takes the builder's struct (`MockLowering.Walk.publicMockCallNode` matches it by label too).
			if let dependency = instantiable.dependencies.first(where: { $0.property.label == calledArgument.innerLabel }),
			   call.passesUpBuilder(receivedAs: dependency.property),
			   world.mockRootNames.passedUpBuilderName(of: dependency.property) != nil
			{
				// The called mock takes the builder's struct, made of the builder alone.
				builderStructValues[arguments.count] = .implicitMemberCall("init", arguments: [PlaceRead(
					argumentLabel: ReservedName.noScopeArgumentLabel,
					label: dependency.property.label,
					property: dependency.property,
					source: .binding(label: dependency.property.label),
				)])
				arguments.append(PlaceRead(
					argumentLabel: calledArgument.label,
					label: dependency.property.label,
					property: dependency.property,
					source: .binding(label: dependency.property.label),
				))
				continue
			}
			// The leaf declares each argument the called tier takes under the argument's own name, and the walk matches them
			// by label alone (`MockLowering.Walk.publicMockCallNode`): a type match would miss an argument spelled
			// `@escaping`, which the leaf's property is not.
			if let dependency = instantiable.dependencies.first(where: { $0.property.label == calledArgument.innerLabel }) {
				// A receive the call's function binds again under its label (a label the mock root names apart) reads that
				// binding, as the walk passes it; any other receive only if available reads what the callers hand the variant.
				let source = dependency.source == .received(onlyIfAvailable: true) && !receivesBoundAgain.contains(where: { $0.property == dependency.property })
					? try passedOnlyIfAvailable(dependency, by: declaration, variant: variant, in: world)
					: ArgumentSource.binding(label: calledArgument.innerLabel)
				arguments.append(PlaceRead(argumentLabel: calledArgument.label, label: dependency.property.label, property: dependency.property, source: source))
			}
		}
		// An `Instantiator` or an `ErasedInstantiator` declares the builder function it holds, as does a call that binds a
		// builder again; any other constant call is made where it is bound.
		let hasFunction = isSpelledInPlace || world.kind(of: declaration) == .instantiator || world.kind(of: declaration) == .erasedInstantiator || !receivesBoundAgain.isEmpty
		// A call spelled in place is written in the body that builds it, whose function captures that body's configuration:
		// it reads its member of it as a call with no function does, and is handed nothing.
		let readsOverridesAsFunction = hasFunction && !isSpelledInPlace
		let argumentValues: [Int: ValuePath]
		let alternatives: [ConstructionAlternative]
		let passedArguments: [PassedArgument]
		let overrideType = publicMockCallOverrideType(of: call, calledType: calledType, calledFunction: initializer, builtAs: property)
		if call.takesOverrides {
			// The called mock's own overrides: the enclosing configuration's field under the node's label, which the record
			// never spells (`mockConfigurationField(named:)`).
			let overridesType = overrideType
			let overridesProperty = Property(label: ReservedName.mockOverridesParameterName, typeDescription: overridesType)
			// The called mock's overrides are its own: the node hands no configuration to children, since it has none.
			let slot = mockOverrideSlot(of: declaration, labeled: property.label, typed: overridesType, in: world, hasFunction: readsOverridesAsFunction, handsOverridesToChildren: false, isSendable: false, slots: enteredSlots)
			var values = builderStructValues
			// A configuration `@Sendable`-typed holds the overrides as a `@Sendable` closure that makes them, `nil` by default
			// (`MockLowering.PublicMockCallNode.sendableConfigurationFieldForm`), which the call calls, as the walk's does
			// (`MockLowering.Walk.publicMockCallNode`): where the call reads the field, and, for a function handed the
			// overrides, where each call of the function hands them.
			// Where the call's parents hold them in both forms, the record reads them as they are, and each body that holds
			// the closure makes them of it where it places the record (`mockPublicMockCall(_:of:builtBy:in:)`): its call of
			// the function, or its construction made in place. A function that reads the field itself is one body for every
			// parent, so it is left to the walk.
			let form = callReadsOverridesOfSendableForm(declaration, in: world)
			guard form != nil || !hasFunction || !slot.passedArguments.isEmpty else { throw NodeRecordRefusal.mockOverrideNotParentField }
			values[arguments.count] = slot.value
			argumentValues = values
			arguments.append(PlaceRead(argumentLabel: overridesProperty.label, label: overridesProperty.label, property: overridesProperty, source: .binding(label: overridesProperty.label)))
			alternatives = []
			passedArguments = slot.passedArguments
		} else if isSpelledInPlace, overrideFills.isEmpty {
			// A call that fills a builder it cannot hand its override closure as a function a person could write has no such
			// closure (`PublicMockFilledCallRecords.overrideFillsByLabel`), and the enclosing configuration no member for it
			// (`mockConfigurationChildren(of:in:frontier:)`).
			argumentValues = builderStructValues
			alternatives = []
			passedArguments = []
		} else {
			// A mock that takes no overrides is configured by an override closure, which the enclosing configuration holds
			// under the node's label, called with what the call passes the called mock (`MockLowering.PublicMockCallNode`'s
			// `overrideClosureType`).
			let closureType = overrideType
			let slot = mockOverrideSlot(of: declaration, labeled: property.label, typed: closureType, in: world, hasFunction: readsOverridesAsFunction, handsOverridesToChildren: false, isSendable: false, slots: enteredSlots)
			argumentValues = builderStructValues
			// The closure takes a builder the call passes up as `mock()` takes it, where the called mock takes a struct made
			// of it (`ScopeGenerator.publicMockOverrideBuilders`).
			var alternative = ConstructionAlternative(
				closure: slot.value,
				bindingName: ReservedName.configurationBuilderPropertyName,
				requiresAbsent: [],
				use: .calledWithConstructionArguments,
				resultWrapper: nil,
			)
			alternative.positionsCalledWithArgumentAsRead = Set(builderStructValues.keys).subtracting(filledLabelByPosition.keys)
			// The closure takes a builder the call fills as a function over the fill, which hands the fill what the call passes
			// the called mock's parameter of each label it takes (`ScopeGenerator.PublicMockOverrideBuilder.fill`).
			for (position, label) in filledLabelByPosition {
				alternative.argumentsMadeOfOtherArguments[position] = overrideFills[label]?.pieces(positionByParameterName: positionByParameterName)
			}
			alternatives = [alternative]
			passedArguments = slot.passedArguments
		}
		var record = BuiltPlaceRecord(
			// A call the mock makes for an optional property it promotes is bound as the unwrapped type it returns, as every
			// node the mock builds is bound non-optional (`mockConstructionRecord(of:variant:in:unavailableProperties:lazilyInstantiatedInstanceProperties:receivesBoundAgain:enteredSlots:hasConfigurationByDeclaration:wrapperArgumentNames:typesDeclaredEscaping:children:)`); the optional receiver takes it
			// through optional promotion.
			property: property.typeDescription.isOptional ? Property(label: property.label, typeDescription: property.typeDescription.unwrapped) : property,
			// Production's erasure, which joins the call's claim (`joiningProductionMarks(_:to:of:in:)`), wraps the call in
			// the property's type where the node is erased.
			isErased: world.isErased(declaration),
			concreteType: calledType,
			isExtension: false,
			// A call spelled in place names the mock's guard in a statement of its own (`publicMockFilledCallRecord`).
			target: isSpelledInPlace ? .mock(calledType, name: ReservedName.publicMockFunctionName) : .publicMockCall(calledType, guard: CallGuard(calledType: calledType, guardTypeName: call.guardTypeName, comment: call.comment)),
			arguments: arguments,
			forwardedProperties: instantiable.dependencies.filter { $0.source == .forwarded }.map(\.property).sorted(),
			cycleParameters: [],
			callCycleArguments: [],
			functionName: ScopeGenerator.functionName(toBuildPropertyNamed: property.label),
			isSendable: false,
			typesDeclaredEscaping: typesDeclaredEscaping.union(call.typesDeclaredEscaping),
			lineEnd: "",
			hasFunction: hasFunction,
			children: receivesBoundAgain.map(\.place),
			node: PlanNode(),
		)
		record.sharingFields = PlaceSharingFields(passedArguments: passedArguments, constructionValue: nil, alternatives: alternatives, argumentValues: argumentValues, functionReturnType: nil)
		if call.takesOverrides, callReadsOverridesOfSendableForm(declaration, in: world) == true {
			record = record.makingCalledOverridesOfSendableClosure
		}
		// An erased call's function returns the property's type, as an erased construction's does.
		return isMockErased(declaration, in: world) ? mockErasedDecoration(of: record) : record
	}

	/// `built`, placed in `parent`'s body, which reads the overrides of a call of another module's public mock as its own
	/// configuration holds them: where the call's parents hold them in both forms (`callReadsOverridesOfSendableForm(_:in:)`),
	/// a parent whose configuration is `@Sendable`-typed makes them of the closure it holds, as the walk's call reads
	/// them there (`MockLowering.Walk.publicMockCallNode`). Any other record is returned as it is.
	static func mockPublicMockCall(_ built: BuiltPlaceRecord, of declaration: DeclarationID, builtBy parent: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> BuiltPlaceRecord {
		guard built.target.isPublicMockCall,
		      world.scope(of: declaration).publicMockCall?.takesOverrides == true,
		      callReadsOverridesOfSendableForm(declaration, in: world) == nil,
		      parentHoldsOverridesOfSendableForm(parent, in: world)
		else { return built }
		return built.makingCalledOverridesOfSendableClosure
	}

	/// Whether `parent`'s configuration holds the overrides of a call it builds as a `@Sendable` closure: it is
	/// `@Sendable`-typed (`MockRootNames.sendableConfigurationTypeNames`). `mock()`'s own overrides hold them as they are.
	static func parentHoldsOverridesOfSendableForm(_ parent: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> Bool {
		parent != world.rootDeclaration
			&& world.mockRootNames.sendableConfigurationTypeNames.contains(world.scope(of: parent).instantiable.concreteInstantiable.asSource)
	}
}

extension BuiltPlaceRecord {
	/// This record of a call of another module's public mock, reading the called mock's overrides as a configuration
	/// `@Sendable`-typed holds them: a `@Sendable` closure that makes them, `nil` by default
	/// (`MockLowering.PublicMockCallNode.sendableConfigurationFieldForm`), which the call calls, as the walk's does
	/// (`MockLowering.Walk.publicMockCallNode`): where the call reads the field, and, for a function handed the overrides,
	/// where each call of the function hands them.
	fileprivate var makingCalledOverridesOfSendableClosure: BuiltPlaceRecord {
		func made(by field: ValuePath) -> ValuePath {
			.spliced([.value(field), .text("?() ?? .init()")])
		}
		var record = self
		if passedArguments.isEmpty {
			if let position = arguments.firstIndex(where: { $0.argumentLabel == ReservedName.mockOverridesParameterName }), let field = argumentValues[position] {
				record.argumentValues[position] = made(by: field)
			}
		} else {
			record.passedArguments = passedArguments.map { argument in
				var handed = PassedArgument(parameterName: argument.parameterName, type: argument.type, value: made(by: argument.value), staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions)
				handed.bindsBeforeCall = argument.bindsBeforeCall
				return handed
			}
		}
		return record
	}
}

extension NodeRecords {
	/// Whether the configuration `declaration`, a call of another module's public mock that takes overrides, reads its
	/// overrides from holds them as a `@Sendable` closure: the configuration of a node that builds the call is
	/// `@Sendable`-typed (`MockRootNames.sendableConfigurationTypeNames`), as every configuration read inside a
	/// `@Sendable` function is. `mock()`'s own overrides, which a call the root builds reads, hold them as they are.
	/// `nil` where the nodes that build the call hold them in both forms.
	/// A call built in a `@Sendable` function of its own, which the walk also hands the closure whatever its parent's
	/// configuration (`MockLowering.Walk.publicMockCallNode`'s `overridesAreSendable`), is never asked: the stage-1
	/// refusal `sendable` keeps its world on the walk.
	static func callReadsOverridesOfSendableForm(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> Bool? {
		let forms = Set(world.parents(of: declaration).map { parentHoldsOverridesOfSendableForm($0.parent, in: world) })
		return forms.count > 1 ? nil : forms.contains(true)
	}
}

extension BuiltPlaceRecord {
	/// This record of a call of another module's public mock, built in place, calling the mock with no override: without
	/// the overrides argument a mock that takes overrides is handed, or the override closure a call of any other mock
	/// tries first (`NodeRecords.publicMockCallRecord(of:variant:in:receivesBoundAgain:enteredSlots:typesDeclaredEscaping:children:)`).
	var callingPublicMockWithNoOverride: BuiltPlaceRecord {
		let overridesPosition = arguments.firstIndex { $0.argumentLabel == ReservedName.mockOverridesParameterName }
		var record = BuiltPlaceRecord(
			property: property,
			isErased: isErased,
			concreteType: concreteType,
			isExtension: isExtension,
			target: target,
			arguments: arguments.filter { $0.argumentLabel != ReservedName.mockOverridesParameterName },
			forwardedProperties: forwardedProperties,
			cycleParameters: cycleParameters,
			callCycleArguments: callCycleArguments,
			functionName: functionName,
			isSendable: isSendable,
			typesDeclaredEscaping: typesDeclaredEscaping,
			lineEnd: lineEnd,
			hasFunction: hasFunction,
			children: children,
			node: node,
		)
		record.sharingFields = sharingFields
		record.callFields = callFields
		record.returnsPropertyType = returnsPropertyType
		record.functionAlwaysWritesReturn = functionAlwaysWritesReturn
		record.wrapsCallOnOneLine = wrapsCallOnOneLine
		record.declaresOnlyItsFunction = declaresOnlyItsFunction
		record.alternatives = []
		record.argumentValues = argumentValues.filter { $0.key != overridesPosition }
		return record
	}
}
