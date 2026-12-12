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
	/// The claim of `declaration` as `builtByInitializer` where it fills a place of the seam its parent calls, once a test
	/// turns on records of filled calls (`NodeRecordsObservation.recordsFilledCalls`): its place is the body of its fill's
	/// function, which the call's record declares (`filledSeamCallRecord`), built as its type's initializer builds it. A fill's
	/// node that calls a seam is claimed as that call above it (`seamCallClaim(of:in:)`). In a mock root's world it also
	/// discharges `uncoveredDependency` where it binds every place it instantiates from a builder (`fillPlaceDischarges(of:in:)`).
	/// A rename its type declares is a node of its own (`renameClaim(of:in:)`), which its construction reads
	/// (`fillRenameDischarges`).
	static func fillClaim(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordFillFacts) -> NodeRecordClaim? {
		guard NodeRecordsObservation.recordsFilledCalls(inMockWorld: world.isMockWorld), world.construction(of: declaration) == .fill else { return nil }
		return NodeRecordClaim(kind: .builtByInitializer, discharges: wrapperRefusalsDischarged(of: declaration, in: world).union([.construction]).union(fillPlaceDischarges(of: declaration, in: world)).union(fillOnlyIfAvailableDischarges).union(fillRenameDischarges).union(reenteredCallCycleDischarges(of: declaration, in: world)))
	}

	/// `renameOrHole` where the node is a fill, or a node a fill's tree builds, whose type declares a rename: the rename is
	/// a node of its own, bound from its fulfilling property as any rename is (`renameClaim(of:in:)`), and the node's
	/// construction reads it, as a node of kind `receivesOnlyIfAvailable` outside a fill does
	/// (`receivesOnlyIfAvailableClaim(of:in:)`). A node either claim makes is never a hole or a rename, the only other nodes
	/// `refusalsOfBuiltByInitializer(_:in:)` refuses as `renameOrHole`.
	static let fillRenameDischarges: Set<NodeRecordRefusal> = [.renameOrHole]

	/// `onlyIfAvailable` where the node is a fill, or a node a fill's tree builds: its construction passes each receive only
	/// if available of its type the declaration of its label the fill binds, takes or captures, or one its tree declares, as
	/// the walk does, and `nil` where no declaration answers it anywhere on the node's path
	/// (`OnlyIfAvailableAnswers.unavailablePropertiesAnsweredByNothing(of:)`), as `receivesOnlyIfAvailableRecord` passes it.
	/// In a seam's own tree the declaration a fill takes can be the seam's parameter, which the call hands it as the seam's
	/// initializer binds it (`FillCallerSources`). A receive the world finds unavailable that some declaration on the path
	/// would answer keeps the tree: one a caller builds after the call, which the walk builds before it, one the fill's seam
	/// tree declares where the place cannot read it, which `validateFills` judges, or one the node sees in a form it cannot
	/// read, as a loop's builder being built or a memo the fill takes.
	static let fillOnlyIfAvailableDischarges: Set<NodeRecordRefusal> = [.onlyIfAvailable]

	/// `uncoveredDependency` where `declaration`, a fill or a node of a fill's tree in a mock root's world, instantiates
	/// places of an internal mock's builders (`ScopeGenerator.FillPlace`) and binds each from its builder at the top of its
	/// function (`mockPlaceBuilderBindings(of:in:)`); empty otherwise. A place the
	/// mock also takes a flat parameter for outside its fills has no binding (`MockRootNames.placeBuilderBinding(of:)`), nor
	/// does a node built in or beneath a `@Sendable` function, so such a node keeps the refusal.
	static func fillPlaceDischarges(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Set<NodeRecordRefusal> {
		let uncoveredDependencies = world.scope(of: declaration).instantiatedDependenciesNotGenerated
		guard !uncoveredDependencies.isEmpty, mockPlaceBuilderBindings(of: declaration, in: world).count == uncoveredDependencies.count else { return [] }
		return [.uncoveredDependency]
	}

	/// The claim of `declaration` as `builtByInitializer` where only the trees of fills build it in a mock root's world,
	/// once a test turns on records of filled calls: no override reaches a fill's tree, so the node is built as production
	/// builds it, wrapper and erasure included, but with its type's hand-written mock where the walk builds it so
	/// (`fillTreeHandWrittenMock(of:in:)`), as the fill above it is (`fillClaim(of:in:)`). Only a fill whose whole tree is
	/// so built has its call's record made (`NodeRecords.buildsTreeRecordsMake(_:in:filledCalls:)`); any other root keeps
	/// the walk.
	static func insideFillClaim(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordFillFacts, filledCalls: inout FilledCallRecordsMemo) -> NodeRecordClaim? {
		guard NodeRecordsObservation.recordsFilledCalls(inMockWorld: world.isMockWorld), filledCalls.readsNoOverrideBeneathFill(declaration, in: world) else { return nil }
		let builtWithMock: Set<NodeRecordRefusal> = world.construction(of: declaration) == .handWrittenMock ? [.construction] : []
		// A cycle inside a fill's tree closes as production's does where the world's every cycle is inside fills, but at a
		// public mock call its fill's tree builds again, which re-enters the call's functions
		// (`FilledCallRecordsMemo.closesCyclesOutsideFillsOnlyAtReenteredCalls(in:)`).
		let cycleDischarges: Set<NodeRecordRefusal> = world.isOnCycle(declaration) && filledCalls.closesCyclesOutsideFillsOnlyAtReenteredCalls(in: world) ? [.cycle] : []
		return NodeRecordClaim(kind: .builtByInitializer, discharges: wrapperRefusalsDischarged(of: declaration, in: world).union(builtWithMock).union(fillPlaceDischarges(of: declaration, in: world)).union(fillOnlyIfAvailableDischarges).union(fillRenameDischarges).union(cycleDischarges))
	}

	/// The hand-written mock that builds `declaration`, a fill in a mock root's world or a node a fill's tree builds there,
	/// where the walk builds it with its type's mock (`ScopeGenerator.constructsWithHandWrittenMock`): a node of a fill's
	/// tree the world says so of (`TypeFactsConstruction.handWrittenMock`), and a fill whose type's mock returns the type of
	/// the property it fills, as the world decides for every other node of a mock. `nil` where its initializer builds it.
	/// No override reaches a fill's tree, so the mock is handed only what its construction takes and leaves every default
	/// to the mock's own.
	static func fillTreeHandWrittenMock(of declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> (function: Initializer, target: ConstructionTarget)? {
		let instantiable = world.scope(of: declaration).instantiable
		guard world.isMockWorld, let mockInitializer = instantiable.mockInitializer else { return nil }
		let construction = world.construction(of: declaration)
		let isBuiltWithMock = construction == .handWrittenMock
			|| construction == .fill && world.property(of: declaration).map { instantiable.mockReturnTypeIsCompatible(withPropertyType: $0.typeDescription.asInstantiatedType) } == true
		guard isBuiltWithMock else { return nil }
		return (mockInitializer, .mock(instantiable.concreteInstantiable, name: instantiable.customMockName ?? InstantiableVisitor.mockMethodName))
	}

	/// The record of `declaration`'s place where its call fills places of the seam it calls (`FilledCallRecords`): a call the
	/// engine spells where its place is written (`InPlaceCall`), as `seamCallRecord` makes one, whose function holds after
	/// its guard line the call's children, each fill's function or, where a dispatcher's case holds it, nothing, and then the
	/// call's dispatchers, each one that captures nothing of the call a root function the root declares once
	/// (`RootFunctionHoisting`), and whose construction passes each builder it fills the call of its root dispatcher. A fill's
	/// body is its place laid out by the engine with what the fill binds and takes declared around it.
	/// - Parameters:
	///   - answers: Which of the parameters the call's leaf receives only if available the call is passed `nil` for, as
	///     `seamCallRecord` reads them.
	///   - childPlaces: The declaration and place of each of the node's children, in the order its body builds them.
	///   - typesDeclaredEscapingOf: The types a node's tree declares `@escaping`, as the tree's generator of the node unions
	///     them over its children.
	///   - cycleVariantsMadeBefore: The variants of the per-type plan of the world's cycles made before the call, in the
	///     plan's order, which a loop of builders inside a fill calls by index (`NodeRecords.cycleVariants`).
	///   - loopRebindings: What the call's function binds before its guard, as `seamCallRecord`'s: the member calls a seam's
	///     own tree makes at the top of the function on a route to a place inside a fill (`memberCallPlaces`), and the
	///     members of a loop of builders it makes again.
	/// - Throws: `NodeRecordRefusal.fill` where the call's records are not made, and `NodeRecordRefusal.notLaidOut` where the engine cannot
	///   lay a fill's body out.
	static func filledSeamCallRecord(
		of declaration: DeclarationID,
		variant: VariantID,
		in world: some NodeRecordVariantFacts,
		records filledCallRecords: Result<FilledCallRecords, NodeRecordRefusal>,
		answers: OnlyIfAvailableAnswers,
		lazilyInstantiatedInstanceProperties: Set<Property>,
		typesDeclaredEscaping: Set<TypeDescription>,
		childPlaces: [(declaration: DeclarationID, variant: VariantID, place: GeneratedCode)],
		typesDeclaredEscapingOf: (DeclarationID) -> Set<TypeDescription>,
		functionsClosedOnOutsideOf: (VariantID) -> Set<String>,
		cycleVariantsMadeBefore: (() throws(NodeRecordRefusal) -> [CycleVariantRecord])? = nil,
		reenteredCallsClosedOnBy: (VariantID) -> Result<[String: AliasPlaceRecord], NodeRecordRefusal>,
		loopRebindings: [GeneratedCode],
		labelsReadByNameWhereCallsCloseOn: Set<String> = [],
	) throws(NodeRecordRefusal) -> AliasPlaceRecord {
		guard case let .success(records) = filledCallRecords else { throw NodeRecordRefusal.fill }
		let (construction, record, reads, reentered) = try inPlaceCallRecords(of: declaration, variant: variant, in: world, records: records, answers: answers, lazilyInstantiatedInstanceProperties: lazilyInstantiatedInstanceProperties, typesDeclaredEscaping: typesDeclaredEscaping, labelsReadByName: labelsReadByNameWhereCallsCloseOn)
		let indent = ScopeGenerator.standardIndent
		// The names a fill's body sees where the call declares it, which a function laid out inside it is named apart from:
		// the call's function, its other children and their functions, its dispatchers and its fills.
		let fillDeclarations = Set(records.fills.map(\.facts.declaration))
		let childLabels = childPlaces.filter { !fillDeclarations.contains($0.declaration) }.compactMap { world.property(of: $0.declaration)?.label }
		let namesInScope = Set([construction.functionName] + childLabels + childLabels.map(ScopeGenerator.functionName(toBuildPropertyNamed:)) + records.dispatcherNames.values + records.fills.map(\.functionName))
		// A call inside a fill passes the call's fills and level functions on by name, which a function the fill's body declares
		// under one's name would hide there.
		let functionNamesCallsReferTo = Set(records.dispatcherNames.values + records.fills.map(\.functionName))
		let reenteredCalls = [construction.functionName: reentered]
		// A loop of builders inside a fill is laid out from the per-type plan of the world's cycles, whose variants under the
		// call are made before it (`NodeRecords.cycleVariants`): the fill's closing places call them by index.
		let variants = try cycleVariantsMadeBefore?() ?? []
		// The call's statements, its fills laid out from `fills`.
		func statementsLayingOut(_ fills: [FilledCallRecords.Fill]) throws(NodeRecordRefusal) -> [GeneratedCode] {
			var statements = [GeneratedCode]()
			var inlinedFills = [String: ScopeGenerator.FillDispatcher.InlinedFill]()
			// A seam call is a leaf of its caller's tree, so its only children are its fills; a child that is none keeps the tree.
			for child in childPlaces where !fillDeclarations.contains(child.declaration) {
				throw NodeRecordRefusal.fill
			}
			// A fill node reached on several routes is the place of one fill per case that reaches it, and a node the call reaches
			// on more than one of its variants is among its children once per variant. Each case's fill is laid out from the place
			// of the variant its case reaches the node as, whose tree reads the label in the form the fill takes it, at the first
			// such child.
			var placeByVariantByDeclaration = [DeclarationID: [VariantID: GeneratedCode]]()
			for child in childPlaces where placeByVariantByDeclaration[child.declaration]?[child.variant] == nil {
				placeByVariantByDeclaration[child.declaration, default: [:]][child.variant] = child.place
			}
			// The fills are declared in the call's order of its fills, as the tree declares them, one per case: two cases whose
			// fills share a node are declared where each case's fill falls in that order, not side by side at the node.
			var declaredFillKeys = Set<String>()
			// The root functions of calls inside the fills' trees held after an earlier fill, by name: a later fill's tree that
			// holds one of the same key leaves it to that earlier fill, whose declaration the call's body shares, since where the
			// root keeps it in place (`RootFunctionHoisting`) the body would otherwise declare it once per fill.
			var keyByRootFunctionHeldAfterFills = [String: RootFunctionKey]()
			for fill in fills {
				if let variant = fill.variant,
				   let place = placeByVariantByDeclaration[fill.facts.declaration]?[variant],
				   declaredFillKeys.insert(fill.facts.key).inserted
				{
					let typesEscaping = typesDeclaredEscapingOf(fill.facts.declaration)
					let outside = functionsClosedOnOutsideOf(variant)
					// A fill whose tree builds a call enclosing this one again declares that call in its place too, naming that call's
					// dispatchers, declared around this call: the call's own record wins where the two share a function's name.
					let fillReenteredCalls = try reenteredCallsClosedOnBy(variant).get().merging(reenteredCalls) { _, own in own }
					let variants = Self.variants(variants, readingOptionalWrappersOf: fill.outerDeclarations)
					if records.decisions.inlinedFillKeys.contains(fill.facts.key),
					   let inlinedFill = try ScopeGenerator.FillDispatcher.InlinedFill(hole: fill.facts.hole, carrierUse: fill.facts.carrierUse, builtProperty: world.property(of: fill.facts.declaration), code: fill.functionLines(place: place, typesDeclaredEscaping: typesEscaping, namesInScope: namesInScope, functionsDeclaredOutside: outside, functionNamesCallsReferTo: functionNamesCallsReferTo, reenteredCalls: fillReenteredCalls, variants: variants).map { indent + $0 }.joined(separator: "\n"), leadingMemberWhitespace: indent)
					{
						inlinedFills[fill.facts.key] = inlinedFill
					} else if records.decisions.rootFunctionFillKeys.contains(fill.facts.key) {
						// A fill that is a function of what it is handed alone, which the root declares once for every call, as the tree's
						// `fillRootFunction(of:code:in:leadingMemberWhitespace:)` records it: the call leaves it out where it is spelled
						// where the root declares it (`TypeKeyLayout.spelledInPlace(_:inClass:at:)`), and writes it there otherwise.
						let record = try fill.rootFunctionRecord(place: place, typesDeclaredEscaping: typesEscaping, namesInScope: namesInScope, indent: indent, functionsDeclaredOutside: outside, functionNamesCallsReferTo: functionNamesCallsReferTo, reenteredCalls: fillReenteredCalls, variants: variants)
						statements.append(.rootFunction(record))
					} else {
						// A fill kept in its call holds the root functions of a call inside its tree after its function, as the call's own
						// dispatchers are: the root finds and declares them at its top, as the tree does, rather than the fill's function
						// declaring them at its own top.
						let (code, rootFunctions) = try fill.functionCodeAndRootFunctions(place: place, typesDeclaredEscaping: typesEscaping, namesInScope: namesInScope, functionsDeclaredOutside: outside, functionNamesCallsReferTo: functionNamesCallsReferTo, reenteredCalls: fillReenteredCalls, variants: variants)
						statements.append(.indented(code, by: indent))
						let rootFunctionsNotHeldYet = rootFunctions.filter { rootFunction in
							guard case let .rootFunction(record, _) = rootFunction.node else { return true }
							guard let heldKey = keyByRootFunctionHeldAfterFills[record.name] else {
								keyByRootFunctionHeldAfterFills[record.name] = record.key
								return true
							}
							return heldKey != record.key
						}
						if !rootFunctionsNotHeldYet.isEmpty {
							statements.append(.lines(rootFunctionsNotHeldYet))
						}
					}
				}
			}
			// A dispatcher the root declares once is left out where the call is spelled, and found there by the root
			// (`RootFunctionHoisting`); one the root cannot declare once is written where the call is, as the tree writes it.
			statements.append(.lines(records.dispatcherDeclarations(inlinedFills: inlinedFills, indent: indent, typesDeclaredEscaping: typesDeclaredEscaping)))
			return statements
		}
		// A fill that captures a caller's declaration its tree receives only if available reads `nil` at a place built before
		// that declaration, as the tree does: the fill is laid out once with each such declaration optional, which its function
		// binds the label to from a name of its own where its body reads the label from outside it
		// (`NodeRecords.namesReadFromOutside(_:among:)`), and the call's function binds that name at its top, where a fill reads it,
		// to the declaration its place sees, or to `nil` where its place sees none (`TypeKeyBody.spelledInPlace(_:inClass:at:)`),
		// as a function takes an optional parameter each call passes. Only a fill that captures the label binds it, so a fill
		// or a tree of the call that needs the label's value reads the caller's declaration. A caller's `LazilyInstantiated` declaration,
		// which the fill reads through its `instance`, is captured as it is, as the tree captures it.
		var declarationsCapturedOnlyIfAvailable = [Property]()
		var namesCapturedOnlyIfAvailable = [String: String]()
		for fill in records.fills {
			for declaration in fill.capturedCallerDeclarations where fill.labelsCapturedOnlyIfAvailable.contains(declaration.label) && declaration.typeDescription.lazilyInstantiatedInstanceType == nil && namesCapturedOnlyIfAvailable[declaration.label] == nil {
				declarationsCapturedOnlyIfAvailable.append(Property(label: declaration.label, typeDescription: declaration.typeDescription.isOptional ? declaration.typeDescription : .optional(declaration.typeDescription)))
				namesCapturedOnlyIfAvailable[declaration.label] = fill.callerDeclarationNamesApart[declaration.label] ?? declaration.label
			}
		}
		declarationsCapturedOnlyIfAvailable.sort { $0.label < $1.label }
		let statements = try statementsLayingOut(declarationsCapturedOnlyIfAvailable.isEmpty ? records.fills : records.fills.map { $0.declaringOptionally(declarationsCapturedOnlyIfAvailable) })
		let namesRead = NodeRecords.namesReadFromOutside(statements, among: Set(declarationsCapturedOnlyIfAvailable.map { FilledCallRecords.Fill.nameBoundOnlyIfAvailable(of: $0.label).spelledWithoutBackticks }))
		let boundDeclarations = declarationsCapturedOnlyIfAvailable.filter { namesRead.contains(FilledCallRecords.Fill.nameBoundOnlyIfAvailable(of: $0.label).spelledWithoutBackticks) }
		// What the root dispatcher hands of the caller's scope, which the call's function captures. A value the call is
		// forwarded is its function's parameter, and a label the function binds again before its guard (`loopRebindings`) is
		// that binding, as an unfilled call's (`seamCallRecord`): no declaration outside the function answers either.
		let labelsBoundAgain = Set(loopRebindings.compactMap { $0.placeRecord?.boundProperty.label })
		var alias = AliasPlaceRecord(property: construction.property, fulfillingProperty: nil, text: "", reads: reads.filter { !labelsBoundAgain.contains($0.label) })
		alias.declaredFunctionNames = [construction.functionName]
		// The root functions the call's statements hold, as the tree's record of a seam call lists them: a fill around the
		// call reads the list, not the call's plan, so the calls nested k deep are read once each, not k times.
		alias.calledRootFunctionNames = RootFunctionHoisting.names(in: statements)
		alias.listsEveryRootFunctionOfPlan = true
		// A call that makes a member of a loop of builders again rebinds it before its guard, as an unfilled call does
		// (`seamCallRecord`), so its fills read the rebinding.
		alias.call = InPlaceCall(record: record, statementsBeforeLeadingStatement: loopRebindings, statementsAfterLeadingStatement: statements, declarationsCapturedOnlyIfAvailable: boundDeclarations.map { (name: FilledCallRecords.Fill.nameBoundOnlyIfAvailable(of: $0.label), value: namesCapturedOnlyIfAvailable[$0.label] ?? $0.label, property: $0) })
		return alias
	}

	/// The records of `declaration`, a call of a seam that fills a place of it, whose records are `records`: its construction,
	/// the record of its call that hands each builder the argument the records make of it, what the call reads, and the call as
	/// a fill whose tree builds it again declares it in its place, naming the call's dispatchers rather than declaring its fills
	/// again, as the tree does (`TypeKeyLayout.reenteredCalls`).
	static func inPlaceCallRecords(of declaration: DeclarationID, variant: VariantID, in world: some NodeRecordVariantFacts, records: FilledCallRecords, answers: OnlyIfAvailableAnswers, lazilyInstantiatedInstanceProperties: Set<Property>, typesDeclaredEscaping: Set<TypeDescription>, labelsReadByName: Set<String> = []) throws(NodeRecordRefusal) -> (construction: BuiltPlaceRecord, record: BuiltPlaceRecord, reads: [PlaceRead], reentered: AliasPlaceRecord) {
		let scope = world.scope(of: declaration)
		func placeRecords(unavailableProperties: Set<Property>) throws(NodeRecordRefusal) -> (construction: BuiltPlaceRecord, record: BuiltPlaceRecord, reads: [PlaceRead], reentered: AliasPlaceRecord) {
			let construction = try builtByInitializerRecord(of: declaration, variant: variant, in: world, unavailableProperties: unavailableProperties, lazilyInstantiatedInstanceProperties: lazilyInstantiatedInstanceProperties.union(answers.rootWrappersInstancesRead(by: variant)), alwaysDeclaresFunction: true, typesDeclaredEscaping: typesDeclaredEscaping, children: [])
			// The construction hands each builder the argument the call's records make of it, in the order of the called seam's
			// builders: a builder it fills the call of its root dispatcher, which reads nothing but what the dispatcher's
			// declaration reads, and a builder it passes up the member of the struct it passes, as a call that fills nothing
			// passes it (`FilledCallRecords`, `seamCallRecord`).
			var arguments = construction.arguments
			var argumentValues = [Int: ValuePath]()
			var closureArguments = [ClosureArgumentEntry]()
			let filledByLabel = Dictionary(zip(records.closureArguments, records.spelledClosureArguments).map { ($0.label, (entry: $0, spelled: $1)) }, uniquingKeysWith: { first, _ in first })
			for builder in scope.seamCall?.calledBuilders.builders ?? [] {
				let label = builder.generatedOnlyArgumentLabel
				guard let filled = filledByLabel[label] else { throw NodeRecordRefusal.fill }
				argumentValues[arguments.count] = .spliced([.text(filled.spelled)])
				arguments.append(PlaceRead(argumentLabel: label, label: label, property: Property(label: label, typeDescription: .void(.tuple)), source: .spelledArgument(label), staysOutsideSendableFunctions: true))
				closureArguments.append(filled.entry)
			}
			var record = BuiltPlaceRecord(
				property: construction.property,
				isErased: construction.isErased,
				concreteType: construction.concreteType,
				isExtension: construction.isExtension,
				target: .initializer(construction.concreteType),
				arguments: arguments,
				forwardedProperties: construction.forwardedProperties,
				cycleParameters: [],
				callCycleArguments: [],
				functionName: construction.functionName,
				isSendable: construction.isSendable,
				typesDeclaredEscaping: typesDeclaredEscaping,
				lineEnd: "",
				hasFunction: true,
				children: [],
				node: PlanNode(),
			)
			record.argumentValues = argumentValues
			record.callFields = CallFields(leadingStatement: scope.seamCall?.callGuard(for: construction.concreteType), closureArguments: closureArguments, builtClosures: records.builtClosures)
			// A fill whose tree builds this call again declares it in its place, naming the call's dispatchers rather than
			// declaring its fills again, as the tree does (`TypeKeyLayout.reenteredCalls`).
			let reads = construction.arguments.filter { read in !construction.forwardedProperties.contains { $0.label == read.label } } + records.callerReads
			var reentered = AliasPlaceRecord(property: construction.property, fulfillingProperty: nil, text: "", reads: reads)
			reentered.declaredFunctionNames = [construction.functionName]
			reentered.listsEveryRootFunctionOfPlan = true
			reentered.call = InPlaceCall(record: record, statementsBeforeLeadingStatement: [], statementsAfterLeadingStatement: [])
			return (construction, record, reads, reentered)
		}
		let unavailableProperties = answers.unavailableProperties(of: variant)
		let (construction, record, reads, reentered) = try placeRecords(unavailableProperties: unavailableProperties)
		// Where a call beneath the call closes on it, the call made again there reads each label of `labelsReadByName` by its
		// name in that place, which a place between declares.
		let reenteredReadingByName = unavailableProperties.contains { labelsReadByName.contains($0.label) } ? try placeRecords(unavailableProperties: unavailableProperties.filter { !labelsReadByName.contains($0.label) }).reentered : reentered
		return (construction, record, reads, reenteredReadingByName)
	}
}

extension NodeRecords {
	/// `variants`, each taking optionally a lazy wrapper it takes where the fill around them declares it optional, as a
	/// fill takes a deferred value read only if available: the facts type a variant's wrapper parameter by what arrives
	/// at its calls, where the fill's parameter is a value that can be `nil`.
	static func variants(_ variants: [CycleVariantRecord], readingOptionalWrappersOf outerDeclarations: [Property]) -> [CycleVariantRecord] {
		let optionalWrapperLabels = Set(outerDeclarations.lazy.filter { $0.typeDescription.isOptional && $0.typeDescription.unwrapped.lazilyInstantiatedInstanceType != nil }.map(\.label))
		guard !optionalWrapperLabels.isEmpty else { return variants }
		return variants.map { variant in
			CycleVariantRecord(record: variant.record, isInSendableFamily: variant.isInSendableFamily, parameters: variant.parameters.map { parameter in
				optionalWrapperLabels.contains(parameter.label) && !parameter.typeDescription.isOptional && parameter.typeDescription.lazilyInstantiatedInstanceType != nil ? parameter.asOptionalProperty : parameter
			})
		}
	}
}

extension FilledCallRecords.Fill {
	/// The fill with each of `declarations` it captures only if available declared as given, optional, in place of its
	/// caller's declaration, named apart under `nameBoundOnlyIfAvailable(of:)`, which its function binds the label to where
	/// its body reads it.
	func declaringOptionally(_ declarations: [Property]) -> FilledCallRecords.Fill {
		let optional = declarations.filter { declaration in labelsCapturedOnlyIfAvailable.contains(declaration.label) && callerDeclarations.contains { $0.label == declaration.label } }
		var namesApart = callerDeclarationNamesApart
		for declaration in optional {
			namesApart[declaration.label] = Self.nameBoundOnlyIfAvailable(of: declaration.label)
		}
		return FilledCallRecords.Fill(facts: facts, signature: signature, functionName: functionName, scopeParameterName: scopeParameterName, callerDeclarations: callerDeclarations.map { declaration in optional.first { $0.label == declaration.label } ?? declaration }, callerDeclarationNamesApart: namesApart, variant: variant, labelsCapturedOnlyIfAvailable: labelsCapturedOnlyIfAvailable, labelsBoundApartWhereRead: Set(optional.map(\.label)))
	}

	/// The name the function of a seam call binds `label` under at its top where a fill of the call captures it only if
	/// available, which that fill binds the label to (`declaringOptionally(_:)`).
	static func nameBoundOnlyIfAvailable(of label: String) -> String {
		ReservedName.onlyIfAvailableBindingName(of: label)
	}
}

extension FilledCallRecords.Fill {
	/// The declarations around the fill's body: what the fill binds of its case and takes as a function's parameters, and
	/// what it reads of the caller's scope and takes no parameter of, which it captures as the caller declares it. A field
	/// bound or taken as a deferred parameter's memo is declared as the memo, whose instance the body reads.
	var outerDeclarations: [Property] {
		let taken = takenDeclarations
		let takenLabels = Set(taken.map(\.label))
		let captured = capturedCallerDeclarations
		let capturedLabels = Set(captured.map(\.label))
		return captured + facts.parametersTakenOfCallerReads.filter { !takenLabels.contains($0.label) && !capturedLabels.contains($0.label) } + taken
	}

	/// The declarations of the caller's scope the fill captures, as the caller declares them: those it reads and neither
	/// binds of its case nor takes as a function's parameters.
	var capturedCallerDeclarations: [Property] {
		let takenLabels = Set(takenDeclarations.map(\.label))
		return callerDeclarations.filter { !takenLabels.contains($0.label) }
	}

	/// The fields among `outerDeclarations` the fill declares as a deferred parameter's memo, each as its own property: the
	/// body reads the memo's instance where its tree reads the field, so a receive the field gives reads the memo, its
	/// instance optional too where the field is (`TypeKeyBody.spelledRead(_:declaredAs:)`), as the tree reads it.
	var fieldsDeclaredAsMemos: [Property] {
		let captured = Set(capturedCallerDeclarations.map(\.label))
		let bound = signature.bound.filter(\.bindsMemo).map(\.field.property)
		return (bound + (signature.fieldsTakenUnbound + signature.parameters).filter(\.bindsMemo).map(\.property)).filter { !captured.contains($0.label) }
	}

	/// What the fill binds of its case and takes as a function's parameters.
	private var takenDeclarations: [Property] {
		let bound = signature.bound.map { $0.bindsMemo ? $0.field.bindingItsMemo.memoProperty : $0.field.property }
		return bound + (signature.fieldsTakenUnbound + signature.parameters).map(\.takenDeclaration)
	}
}

extension FilledCallRecords.Fill {
	/// The fill's function, whose place is `place`, as the tree writes it with no indentation: its lines up to its tree,
	/// its place laid out with what it binds, takes and captures declared around it, the return of a constant's value, and
	/// its close.
	/// - Parameter namesInScope: The names visible where the call declares the fill, beside what the fill binds and takes.
	/// - Throws: `NodeRecordRefusal.notLaidOut` where the engine cannot lay the place out.
	/// - Parameter functionsDeclaredOutside: The functions of places above the call that the fill's tree closes a cycle on,
	///   declared where the fill can call them (`TypeKeyLayout.functionsDeclaredOutside`).
	func functionCode(place: GeneratedCode, typesDeclaredEscaping: Set<TypeDescription>, namesInScope: Set<String>, functionsDeclaredOutside: Set<String> = [], functionNamesCallsReferTo: Set<String> = [], reenteredCalls: [String: AliasPlaceRecord] = [:], variants: [CycleVariantRecord] = []) throws(NodeRecordRefusal) -> GeneratedCode {
		guard let body = bodyStatements(place: place, namesInScope: namesInScope, functionsDeclaredOutside: functionsDeclaredOutside, functionNamesCallsReferTo: functionNamesCallsReferTo, reenteredCalls: reenteredCalls, variants: variants) else { throw .notLaidOut }
		return functionCode(body: body, typesDeclaredEscaping: typesDeclaredEscaping)
	}

	/// `functionCode(place:typesDeclaredEscaping:namesInScope:)`, and the root functions `place` holds, which the root
	/// declares at its top as the tree declares a nested call's, and which the function's body leaves out
	/// (`TypeKeyBody.statementsAndRootFunctions(ofBodyHolding:outerDeclarations:namesInScope:)`).
	func functionCodeAndRootFunctions(place: GeneratedCode, typesDeclaredEscaping: Set<TypeDescription>, namesInScope: Set<String>, functionsDeclaredOutside: Set<String> = [], functionNamesCallsReferTo: Set<String> = [], reenteredCalls: [String: AliasPlaceRecord] = [:], variants: [CycleVariantRecord] = []) throws(NodeRecordRefusal) -> (code: GeneratedCode, rootFunctions: [GeneratedCode]) {
		let (outerDeclarations, names) = bodyDeclarations(namesInScope: namesInScope)
		guard let (body, rootFunctions) = TypeKeyBody.statementsAndRootFunctions(ofBodyHolding: place, outerDeclarations: outerDeclarations, namesInScope: names, functionsDeclaredOutside: functionsDeclaredOutside, functionNamesCallsReferTo: functionNamesCallsReferTo, reenteredCalls: reenteredCalls, variants: variants) else { throw .notLaidOut }
		return (functionCode(body: body, typesDeclaredEscaping: typesDeclaredEscaping), rootFunctions)
	}

	/// The fill's function whose body is `body`.
	private func functionCode(body: [GeneratedCode], typesDeclaredEscaping: Set<TypeDescription>) -> GeneratedCode {
		let indent = ScopeGenerator.standardIndent
		var lines = [GeneratedCode]()
		for line in signature.spelledSignature(functionName: functionName, scopeParameterName: scopeParameterName, indent: indent, typesDeclaredEscaping: typesDeclaredEscaping) + linesBindingNamesApart(indentedBy: indent, body: body) {
			lines.append(.text(line))
		}
		lines.append(.indented(.lines(body), by: indent))
		if signature.returnsBoundValue {
			lines.append(.text(indent + "return \(facts.hole.property.label)"))
		}
		lines.append(.text("}"))
		return .lines(lines)
	}

	/// `functionCode(place:typesDeclaredEscaping:namesInScope:)`'s lines, for a fill a dispatcher's case holds, whose
	/// body it takes as lines (`TypeKeyBody.lines(of:)`, a bridge).
	func functionLines(place: GeneratedCode, typesDeclaredEscaping: Set<TypeDescription>, namesInScope: Set<String>, functionsDeclaredOutside: Set<String> = [], functionNamesCallsReferTo: Set<String> = [], reenteredCalls: [String: AliasPlaceRecord] = [:], variants: [CycleVariantRecord] = []) throws(NodeRecordRefusal) -> [String] {
		guard let statements = bodyStatements(place: place, namesInScope: namesInScope, functionsDeclaredOutside: functionsDeclaredOutside, functionNamesCallsReferTo: functionNamesCallsReferTo, reenteredCalls: reenteredCalls, variants: variants) else { throw .notLaidOut }
		let body = TypeKeyBody.lines(of: statements)
		let indent = ScopeGenerator.standardIndent
		var lines = signature.spelledSignature(functionName: functionName, scopeParameterName: scopeParameterName, indent: indent, typesDeclaredEscaping: typesDeclaredEscaping) + linesBindingNamesApart(indentedBy: indent, body: statements)
		lines += body.map { indent + $0 }
		if signature.returnsBoundValue {
			lines.append(indent + "return \(facts.hole.property.label)")
		}
		lines.append("}")
		return lines
	}

	/// The statements of the fill's body, unindented, whose one statement is `place`, or `nil` where the layout keeps the
	/// path key's body: a constant built in line that reads nothing is spelled as the layout spells it, with nothing around
	/// it gathered (`TypeKeyBody.statementBuiltInLineReadingNothing(_:)`), and any other place is laid out with what the
	/// fill binds and takes declared around it (`TypeKeyBody.statements(ofBodyHolding:outerDeclarations:namesInScope:)`).
	private func bodyStatements(place: GeneratedCode, namesInScope: Set<String>, functionsDeclaredOutside: Set<String>, functionNamesCallsReferTo: Set<String>, reenteredCalls: [String: AliasPlaceRecord], variants: [CycleVariantRecord]) -> [GeneratedCode]? {
		if let statement = TypeKeyBody.statementBuiltInLineReadingNothing(place) {
			return [statement]
		}
		let (outerDeclarations, names) = bodyDeclarations(namesInScope: namesInScope)
		return TypeKeyBody.statements(ofBodyHolding: place, outerDeclarations: outerDeclarations, namesInScope: names, functionsDeclaredOutside: functionsDeclaredOutside, functionNamesCallsReferTo: functionNamesCallsReferTo, reenteredCalls: reenteredCalls, variants: variants)
	}

	/// What a fill's body is laid out with: the declarations around it (`outerDeclarations`), and the names in scope
	/// where it is declared.
	private func bodyDeclarations(namesInScope: Set<String>) -> (outerDeclarations: [Property], namesInScope: Set<String>) {
		let outerDeclarations = outerDeclarations
		// A place of a node on a cycle of the mock hands its function `mock()`'s own places, with none entered
		// (`NodeRecords.mockArgumentsHanded(to:labeled:by:in:slots:)`), which `mock()` binds before every fill.
		let mockPlacesNames = [ReservedName.mockEnteredPlacesParameterName, ReservedName.mockEnteredSendablePlacesName]
		return (outerDeclarations, namesInScope.union(outerDeclarations.map(\.label) + callerDeclarationNamesApart.values + [scopeParameterName] + mockPlacesNames))
	}

	/// The lines that bind each declaration the fill captures that a mock root binds apart from its label under the label, to
	/// the name the root binds it under, in the order the fill captures them, indented by `indent`: the fill's tree reads the
	/// label, as the walk's fill bound it. A label of `labelsBoundApartWhereRead` is bound only where `body` reads it from
	/// outside (`NodeRecords.namesReadFromOutside(_:among:)`).
	private func linesBindingNamesApart(indentedBy indent: String, body: [GeneratedCode]) -> [String] {
		let namesRead = NodeRecords.namesReadFromOutside(body, among: Set(labelsBoundApartWhereRead.map(\.spelledWithoutBackticks)))
		return capturedCallerDeclarations.compactMap { declaration in
			guard !labelsBoundApartWhereRead.contains(declaration.label) || namesRead.contains(declaration.label.spelledWithoutBackticks) else { return nil }
			return callerDeclarationNamesApart[declaration.label].map { "\(indent)let \(declaration.label) = \($0)" }
		}
	}
}

extension FilledCallRecords.Fill {
	/// The fill's function where it calls a shared body, written where the call declares it (a call of another module's
	/// public mock), whose body the root declares once where two or more fills call it and holds in place otherwise
	/// (`RootFunctionHoisting.hoisting(_:indentation:)`), as the walk's `declareFillBodies(of:isInsideSendableFunction:)` does.
	/// - Throws: `NodeRecordRefusal.notLaidOut` where the engine cannot lay the place out.
	func sharedBodyFunctionCode(place: GeneratedCode, typesDeclaredEscaping: Set<TypeDescription>, namesInScope: Set<String>, functionsDeclaredOutside: Set<String> = [], functionNamesCallsReferTo: Set<String> = [], variants: [CycleVariantRecord] = []) throws(NodeRecordRefusal) -> GeneratedCode {
		let (outerDeclarations, names) = bodyDeclarations(namesInScope: namesInScope)
		guard let (body, rootFunctions) = TypeKeyBody.statementsAndRootFunctions(ofBodyHolding: place, outerDeclarations: outerDeclarations, namesInScope: names, functionsDeclaredOutside: functionsDeclaredOutside, functionNamesCallsReferTo: functionNamesCallsReferTo, variants: variants) else { throw .notLaidOut }
		return signature.sharedBodyFunction(functionName: functionName, scopeParameterName: scopeParameterName, indent: ScopeGenerator.standardIndent, typesDeclaredEscaping: typesDeclaredEscaping, place: place, tree: body, rootFunctions: rootFunctions)
	}

	/// The fill's function as a root function the root declares once for every call
	/// (`FillEmissionDecisions.rootFunctionFillKeys`), written in place after `indent` where the root does not declare it:
	/// a call of its shared body, which takes what the fill binds and holds its place laid out
	/// (`FillSignature.sharedBodyFunction`), as the tree writes every such fill. A fill of a call no fill encloses names no
	/// other fill or dispatcher of its call (`FillReferences`).
	/// - Throws: `NodeRecordRefusal.notLaidOut` where the engine cannot lay the place out.
	func rootFunctionRecord(place: GeneratedCode, typesDeclaredEscaping: Set<TypeDescription>, namesInScope: Set<String>, indent: String, functionsDeclaredOutside: Set<String> = [], functionNamesCallsReferTo: Set<String> = [], reenteredCalls: [String: AliasPlaceRecord] = [:], variants: [CycleVariantRecord] = []) throws(NodeRecordRefusal) -> RootFunctionRecord {
		// The root functions of a call inside the fill's tree are held after its body, where the root finds and declares them.
		let (outerDeclarations, names) = bodyDeclarations(namesInScope: namesInScope)
		guard let (body, rootFunctions) = TypeKeyBody.statementsAndRootFunctions(ofBodyHolding: place, outerDeclarations: outerDeclarations, namesInScope: names, functionsDeclaredOutside: functionsDeclaredOutside, functionNamesCallsReferTo: functionNamesCallsReferTo, reenteredCalls: reenteredCalls, variants: variants) else { throw .notLaidOut }
		let code = signature.sharedBodyFunction(functionName: functionName, scopeParameterName: scopeParameterName, indent: indent, typesDeclaredEscaping: typesDeclaredEscaping, place: place, tree: body, rootFunctions: rootFunctions)
		// Its code's root functions are listed, so a call around the fill's call reads them once.
		return RootFunctionRecord.sharedFill(code: code, name: functionName, calledSeam: facts.hole.scopeSeamType, level: facts.key, isSendable: signature.isSendable, calls: [], inPlaceIndentation: indent).listingRootFunctionsOfItsCode
	}
}

extension FilledCallRecords {
	/// The declarations of the call's dispatchers, in the order the call declares them, each indented by `indent`: a root
	/// function the root declares once where it captures nothing of the call, and otherwise text in the call's body.
	/// - Parameter inlinedFills: The fills a dispatcher's case holds, by key.
	func dispatcherDeclarations(inlinedFills: [String: ScopeGenerator.FillDispatcher.InlinedFill], indent: String, typesDeclaredEscaping: Set<TypeDescription>) -> [GeneratedCode] {
		var fillParametersByKey = [String: [SeamSignature.Hole.Field]]()
		for fill in fills {
			fillParametersByKey[fill.facts.key] = fill.facts.memberParameters
		}
		let parametersByKey = FilledCallFields.parametersByKey(fillParametersByKey: fillParametersByKey, among: dispatchers)
		let fillsTakingPayloadFields = Set(fills.filter(\.facts.takesPayloadFields).map(\.facts.key))
		return dispatchers.map { dispatcher in
			let asRootFunction = decisions.rootFunctionDispatcherKeys.contains(dispatcher.key)
			let text = fields.declaration(
				of: dispatcher,
				asRootFunction: asRootFunction,
				indent: indent,
				inlinedFills: inlinedFills,
				parametersByKey: parametersByKey,
				typesDeclaredEscaping: typesDeclaredEscaping,
				fillsTakingPayloadFields: fillsTakingPayloadFields,
			)
			guard asRootFunction else { return .text(text) }
			let targetKeys = dispatcher.dispatcher.cases.compactMap(\.target?.key)
			// The functions the dispatcher's cases call, which its key holds as the tree's does: two calls of one level can hand a
			// case to fills of two names.
			let calledFunctionNames = dispatcher.dispatcher.cases.compactMap { dispatcherCase in
				dispatcherCase.target.flatMap { inlinedFills[$0.key] == nil ? $0.name : nil }
			}
			// A dispatcher the root keeps where its call is is written with the attributes of its own level, as the tree writes
			// it, where the root declares it `@Sendable` wherever a call reaches it inside a `@Sendable` function.
			return .rootFunction(RootFunctionRecord(
				key: RootFunctionKey(
					calledSeam: dispatcher.dispatcher.seamType,
					level: dispatcher.key,
					isSendable: dispatcher.isSendable,
					inlinedFillKeys: Set(targetKeys.filter { inlinedFills[$0] != nil }),
					fillsTakingPayloadFields: fillsTakingPayloadFields.intersection(targetKeys),
					typesDeclaredEscaping: typesDeclaredEscaping,
					labelsHiddenByReenteringCalls: [],
					calledFunctionNames: calledFunctionNames,
					indentation: indent,
				),
				name: dispatcherNames[dispatcher.key] ?? "",
				// The declaration after its indentation and the attributes it is spelled with (`RootFunctionRecord.spelled`).
				declaration: .text(String(text.dropFirst(indent.count + LocalFunctionInlining.attribute.count))),
				isSendable: dispatcher.isSendable,
				calls: calledFunctionNames,
			), writtenInPlaceAsSendable: decisions.sendableKeys.contains(dispatcher.key))
		}
	}

	/// What the call reads of the caller's scope: each declaration visible where the call declares a fill of a label the
	/// fill's tree reads from above it (`Fill.callerDeclarations`), which the fill captures or the root dispatcher hands
	/// it, once per label, in label order, so that a function that holds the call takes or captures each as the tree's does.
	var callerReads: [PlaceRead] {
		Self.callerReads(of: fills)
	}

	/// What `fills`, those of one call, read of the caller's scope (`callerReads`): a call of another module's public mock
	/// reads it as a seam call does (`PublicMockFilledCallRecords.fills`).
	static func callerReads(of fills: [Fill]) -> [PlaceRead] {
		var readsByLabel = [String: PlaceRead]()
		for fill in fills {
			for declaration in fill.callerDeclarations where readsByLabel[declaration.label] == nil {
				// A declaration a mock root binds apart from its label is read under the name it binds it under.
				let name = fill.callerDeclarationNamesApart[declaration.label] ?? declaration.label
				readsByLabel[declaration.label] = PlaceRead(argumentLabel: name, label: name, property: Property(label: name, typeDescription: declaration.typeDescription), source: .binding(label: name))
			}
		}
		return readsByLabel.sorted { $0.key < $1.key }.map(\.value)
	}
}

extension NodeRecords {
	/// The names of `candidates` (each without backticks) that `code`, as spelled, reads from outside it: an identifier
	/// outside a comment that is not a keyword (a reserved word written without backticks, as the literal `nil`), a member
	/// (after `.`), an argument's label or a parameter's or property's name (before `:`), a declaration's name (after `let`,
	/// `var` or `func`), nor a keyword before a type (before another identifier, as `any` is), and that neither a `let` or
	/// `var` of an enclosing block before it nor a parameter of a function around it declares. Generated code is indented by
	/// block, so a line less indented than a declaration leaves its scope. The scan reads bytes, and reads word by word only
	/// a line that holds a candidate, so it costs one pass over the bytes of the text, as spelling it does.
	static func namesReadFromOutside(_ code: [GeneratedCode], among candidates: Set<String>) -> Set<String> {
		var names = Set<String>()
		guard !candidates.isEmpty else { return names }
		let candidateBytes = candidates.sorted().map { Array($0.utf8) }
		// Each candidate the code declares, with the least indentation of the lines it is declared on, in the order declared,
		// which is in order of indentation, since a line leaves every scope more indented than itself; and how many hold each.
		var declared = [(name: String, indentation: Int)]()
		var declaredCountByName = [String: Int]()
		var linesRead = 0
		for statement in code {
			let bytes = Array(statement.spelled().utf8)
			var lineStart = 0
			while lineStart < bytes.count {
				let lineEnd = bytes[lineStart...].firstIndex(of: .lineFeed) ?? bytes.count
				defer { lineStart = lineEnd + 1 }
				let line = bytes[lineStart..<lineEnd]
				let indentation = line.prefix { $0 == .space || $0 == .tab }.count
				guard indentation < line.count else { continue }
				while let last = declared.last, last.indentation > indentation {
					declared.removeLast()
					declaredCountByName[last.name, default: 1] -= 1
				}
				guard candidateBytes.contains(where: { line.holds($0) }) else { continue }
				linesRead += 1
				var declaredOnLine = [String]()
				var parametersOnLine = [String]()
				var isFunctionDeclaration = false
				var previousToken = ""
				var index = line.startIndex + indentation
				while index < line.endIndex {
					let byte = line[index]
					if byte == .slash, index + 1 < line.endIndex, line[index + 1] == .slash {
						break
					} else if byte == .backtick || byte.isIdentifierByte {
						let start = index
						if byte == .backtick {
							index = (line[(index + 1)...].firstIndex(of: .backtick) ?? line.endIndex - 1) + 1
						} else {
							index = line[index...].firstIndex { !$0.isIdentifierByte } ?? line.endIndex
						}
						let token = String(decoding: line[start..<index], as: UTF8.self)
						let word = token.spelledWithoutBackticks
						let before = line[..<start].last { $0 != .space }
						let after = line[index...].first { $0 != .space }
						if token == "func" {
							isFunctionDeclaration = true
						} else if keywordsVariableNamesCannotSpell.contains(token) || !candidates.contains(word) {
							// A keyword, or a name the caller does not ask about.
						} else if previousToken == "let" || previousToken == "var" {
							declaredOnLine.append(word)
						} else if after == .colon {
							if isFunctionDeclaration {
								parametersOnLine.append(word)
							}
						} else if previousToken != "func", before != .period, !(after.map { $0 == .backtick || $0.isIdentifierByte } ?? false), declaredCountByName[word, default: 0] == 0 {
							names.insert(word)
						}
						previousToken = token
					} else {
						index += 1
						if byte != .space {
							previousToken = ""
						}
					}
				}
				// A line's declarations are pushed after it, the function's parameters (scoped to its body, one level in)
				// after its own, so the list stays in order of indentation.
				for name in declaredOnLine {
					declared.append((name: name, indentation: indentation))
					declaredCountByName[name, default: 0] += 1
				}
				for name in parametersOnLine {
					declared.append((name: name, indentation: indentation + 1))
					declaredCountByName[name, default: 0] += 1
				}
			}
		}
		GenerationWork.record(linesRead, by: .scanningFillTextForReads)
		return names
	}
}

extension ArraySlice<UInt8> {
	/// Whether these bytes hold `bytes` one after another.
	fileprivate func holds(_ bytes: [UInt8]) -> Bool {
		guard let first = bytes.first, bytes.count <= count else { return false }
		var index = startIndex
		while index <= endIndex - bytes.count {
			if self[index] == first, self[index..<(index + bytes.count)].elementsEqual(bytes) {
				return true
			}
			index += 1
		}
		return false
	}
}

extension UInt8 {
	fileprivate static let lineFeed = UInt8(ascii: "\n")
	fileprivate static let space = UInt8(ascii: " ")
	fileprivate static let tab = UInt8(ascii: "\t")
	fileprivate static let slash = UInt8(ascii: "/")
	fileprivate static let backtick: UInt8 = 0x60
	fileprivate static let colon = UInt8(ascii: ":")
	fileprivate static let period = UInt8(ascii: ".")

	/// Whether the byte can be part of a Swift identifier after its first character: an ASCII letter or digit, `_`, `$`,
	/// or a byte of a character beyond ASCII, which generated code holds only in names.
	fileprivate var isIdentifierByte: Bool {
		self >= 0x80 || self == UInt8(ascii: "_") || self == UInt8(ascii: "$") || (UInt8(ascii: "a")...UInt8(ascii: "z")).contains(self) || (UInt8(ascii: "A")...UInt8(ascii: "Z")).contains(self) || (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(self)
	}
}
