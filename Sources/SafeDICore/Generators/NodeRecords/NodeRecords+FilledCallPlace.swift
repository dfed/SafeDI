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
		OldAnswer.called("NodeRecords+FilledCallPlace:fillClaim:29")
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
	/// the walk does, and `nil` where no declaration on the node's path answers it, as where the nearest is built in a form it
	/// does not read (`OnlyIfAvailableAnswers.unavailablePropertiesAnsweredByNothing(of:)`), as
	/// `receivesOnlyIfAvailableRecord` passes it.
	/// In a seam's own tree the declaration a fill takes can be the seam's parameter, which the call hands it as the seam's
	/// initializer binds it (`FillCallerSources`). A receive the world finds unavailable that some declaration on the path
	/// would answer keeps the tree: one a caller builds after the call, which the walk builds before it, one the fill's seam
	/// tree declares where the place cannot read it, which `validateFills` judges, or one still being built where the node
	/// reads it, as a loop's builder.
	static let fillOnlyIfAvailableDischarges: Set<NodeRecordRefusal> = [.onlyIfAvailable]

	/// `uncoveredDependency` where `declaration`, a fill or a node of a fill's tree in a mock root's world, instantiates
	/// places of an internal mock's builders (`ScopeGenerator.FillPlace`) and binds each from its builder at the top of its
	/// function (`mockPlaceBuilderBindings(of:in:)`); empty otherwise. A place the
	/// mock also takes a flat parameter for outside its fills has no binding (`MockRootNames.placeBuilderBinding(of:)`), nor
	/// does a node built in or beneath a `@Sendable` function, so such a node keeps the refusal.
	static func fillPlaceDischarges(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Set<NodeRecordRefusal> {
		OldAnswer.called("NodeRecords+FilledCallPlace:fillPlaceDischarges:58")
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
		OldAnswer.called("NodeRecords+FilledCallPlace:insideFillClaim:70")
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
		OldAnswer.called("NodeRecords+FilledCallPlace:fillTreeHandWrittenMock:86")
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
	///   - cycleVariantsMadeBefore: The variants of the per-type plan of the world's cycles made before the call, in the
	///     plan's order, which a loop of builders inside a fill calls by index (`NodeRecords.cycleVariants`).
	///   - functionsAroundCallClosedOnBy: The functions of the places around the call, beneath the root's places, that the
	///     tree of a fill's variant closes a cycle on, which a fill declared where the call is reaches.
	///   - closesOnCall: Whether the tree of a fill's variant closes a cycle on the call, which the fill then builds again,
	///     naming the call's dispatchers.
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
		functionsClosedOnOutsideOf: (VariantID) -> Set<String>,
		functionsAroundCallClosedOnBy: (VariantID) -> Set<String>,
		cycleVariantsMadeBefore: (() throws(NodeRecordRefusal) -> [CycleVariantRecord])? = nil,
		reenteredCallsClosedOnBy: (VariantID, [Property]) -> Result<[String: AliasPlaceRecord], NodeRecordRefusal>,
		closesOnCall: (VariantID) -> Bool,
		loopRebindings: [GeneratedCode],
		labelsReadByNameWhereCallsCloseOn: Set<String> = [],
	) throws(NodeRecordRefusal) -> AliasPlaceRecord {
		OldAnswer.called("NodeRecords+FilledCallPlace:filledSeamCallRecord:117")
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
		// What the root dispatcher hands of the caller's scope, which the call's function captures. A value the call is
		// forwarded is its function's parameter, and a label the function binds again before its guard (`loopRebindings`) is
		// that binding, as an unfilled call's (`seamCallRecord`): no declaration outside the function answers either.
		let labelsBoundAgain = Set(loopRebindings.compactMap { $0.placeRecord?.boundProperty.label })
		// The call a fill builds again begins with every rebinding the call's function begins with (`reenteredCall`), where an
		// enclosing call a fill builds again begins only with its own builder's (a deliberate gap, `reenteredCallsClosedOnBy`).
		func reenteredCallsInside(_ fill: FilledCallRecords.Fill) throws(NodeRecordRefusal) -> [String: AliasPlaceRecord] {
			try [construction.functionName: reenteredCall(reentered, of: declaration, variant: variant, in: world, records: records, answers: answers, lazilyInstantiatedInstanceProperties: lazilyInstantiatedInstanceProperties, typesDeclaredEscaping: typesDeclaredEscaping, labelsReadByName: labelsReadByNameWhereCallsCloseOn, loopRebindings: loopRebindings, declaredAround: fill.outerDeclarations)]
		}
		// A loop of builders inside a fill is laid out from the per-type plan of the world's cycles, whose variants under the
		// call are made before it (`NodeRecords.cycleVariants`): the fill's closing places call them by index.
		let variants = try cycleVariantsMadeBefore?() ?? []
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
		for fill in records.fills {
			// A fill whose node the call does not place (one a loop of builders calls by index, or closes on above the call)
			// has no tree to lay out: the call would name a function nothing declares, so its world keeps the tree. A call of a
			// seam that a call outside every fill calls too names the function that call declares, where the fill reads
			// nothing from above but its own label, so builds what that function builds (`closesOnFill`).
			// A fill whose tree closes its cycle on the node of an enclosing call's fill calls that fill's function instead
			// (`FilledCallRecords.enclosingFillFunctionByFillKey`).
			if let variant = fill.variant, placeByVariantByDeclaration[fill.facts.declaration]?[variant] == nil, !readsOnlyItsOwnLabel(fill.facts.declaration, in: world) || !seamsCalledOutsideFills(in: world).contains(world.scope(of: declaration).instantiable.concreteInstantiable) {
				guard let closedOnFunction = records.enclosingFillFunctionByFillKey[fill.facts.key] else { throw .fill }
				if declaredFillKeys.insert(fill.facts.key).inserted {
					// A function of nothing but the name it calls, which the root declares once at its top only where it declares the
					// function it calls there (`RootFunctionRecord.calls`), and holds in place otherwise.
					let code = fill.functionCode(calling: closedOnFunction, typesDeclaredEscaping: world.scope(of: fill.facts.declaration).typesDeclaredEscaping)
					statements.append(.rootFunction(RootFunctionRecord.sharedFill(code: code, name: fill.functionName, calledSeam: fill.facts.hole.scopeSeamType, level: fill.facts.key, isSendable: false, calls: [closedOnFunction], inPlaceIndentation: indent)))
				}
			}
			if let variant = fill.variant,
			   let place = placeByVariantByDeclaration[fill.facts.declaration]?[variant],
			   declaredFillKeys.insert(fill.facts.key).inserted
			{
				let typesEscaping = world.scope(of: fill.facts.declaration).typesDeclaredEscaping
				let outside = functionsClosedOnOutsideOf(variant)
				// A fill declared where its call is also reaches the functions of the places around the call its tree closes on.
				let outsideInReach = outside.union(functionsAroundCallClosedOnBy(variant))
				// A fill whose tree builds a call enclosing this one again declares that call in its place too, naming that call's
				// dispatchers, declared around this call: the call's own record wins where the two share a function's name.
				let enclosingCallsReentered = try reenteredCallsClosedOnBy(variant, fill.outerDeclarations).get()
				let fillReenteredCalls = try enclosingCallsReentered.merging(reenteredCallsInside(fill)) { _, own in own }
				let variants = Self.variants(variants, readingOptionalWrappersOf: fill.outerDeclarations)
				if records.decisions.inlinedFillKeys.contains(fill.facts.key),
				   let inlinedFill = try ScopeGenerator.FillDispatcher.InlinedFill(hole: fill.facts.hole, carrierUse: fill.facts.carrierUse, builtProperty: world.property(of: fill.facts.declaration), code: fill.functionLines(place: place, typesDeclaredEscaping: typesEscaping, namesInScope: namesInScope, functionsDeclaredOutside: outsideInReach, functionNamesCallsReferTo: functionNamesCallsReferTo, reenteredCalls: fillReenteredCalls, variants: variants).map { indent + $0 }.joined(separator: "\n"), leadingMemberWhitespace: indent)
				{
					inlinedFills[fill.facts.key] = inlinedFill
				} else if records.decisions.rootFunctionFillKeys.contains(fill.facts.key) {
					// A fill that is a function of what it is handed alone, which the root declares once for every call, as the tree's
					// `fillRootFunction(of:code:in:leadingMemberWhitespace:)` records it: the call leaves it out where it is spelled
					// where the root declares it (`TypeKeyLayout.spelledInPlace(_:inClass:at:)`), and writes it there otherwise.
					// Its shared body names the dispatchers of each call its tree builds again, this one's where the tree closes a cycle
					// on it, and this call's where its tree holds a call re-entering its levels, which the root may keep where a call
					// declares them: the body is then kept where its fill is, in reach of them.
					let callsReentered = (closesOnCall(variant) ? [construction.functionName] : []) + enclosingCallsReentered.keys.sorted()
					let dispatchersOfReenteringCalls = records.fillKeysHoldingReenteringCalls.contains(fill.facts.key) ? records.dispatcherNames.sorted { $0.key < $1.key }.map(\.value) : []
					let calledDispatcherNames = callsReentered.flatMap { fillReenteredCalls[$0]?.call?.calledDispatcherNames ?? [] } + dispatchersOfReenteringCalls
					let record = try fill.rootFunctionRecord(place: place, typesDeclaredEscaping: typesEscaping, namesInScope: namesInScope, indent: indent, functionsDeclaredOutside: outside, functionNamesCallsReferTo: functionNamesCallsReferTo, reenteredCalls: fillReenteredCalls, variants: variants, calledFunctionNames: calledDispatcherNames)
					statements.append(.rootFunction(record))
				} else {
					// A fill kept in its call holds the root functions of a call inside its tree after its function, as the call's own
					// dispatchers are: the root finds and declares them at its top, as the tree does, rather than the fill's function
					// declaring them at its own top.
					let (code, rootFunctions) = try fill.functionCodeAndRootFunctions(place: place, typesDeclaredEscaping: typesEscaping, namesInScope: namesInScope, functionsDeclaredOutside: outsideInReach, functionNamesCallsReferTo: functionNamesCallsReferTo, reenteredCalls: fillReenteredCalls, variants: variants)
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
		var alias = AliasPlaceRecord(property: construction.property, fulfillingProperty: nil, text: "", reads: reads.filter { !labelsBoundAgain.contains($0.label) })
		alias.declaredFunctionNames = [construction.functionName]
		// The root functions the call's statements hold, as the tree's record of a seam call lists them: a fill around the
		// call reads the list, not the call's plan, so the calls nested k deep are read once each, not k times.
		alias.calledRootFunctionNames = RootFunctionHoisting.names(in: statements)
		alias.listsEveryRootFunctionOfPlan = true
		// A call that makes a member of a loop of builders again rebinds it before its guard, as an unfilled call does
		// (`seamCallRecord`), so its fills read the rebinding.
		alias.call = InPlaceCall(record: record, statementsBeforeLeadingStatement: loopRebindings, statementsAfterLeadingStatement: statements)
		return alias
	}

	/// The records of `declaration`, a call of a seam that fills a place of it, whose records are `records`: its construction,
	/// the record of its call that hands each builder the argument the records make of it, what the call reads, and the call as
	/// a fill whose tree builds it again declares it in its place, naming the call's dispatchers rather than declaring its fills
	/// again, as the tree does (`TypeKeyLayout.reenteredCalls`).
	static func inPlaceCallRecords(of declaration: DeclarationID, variant: VariantID, in world: some NodeRecordVariantFacts, records: FilledCallRecords, answers: OnlyIfAvailableAnswers, lazilyInstantiatedInstanceProperties: Set<Property>, typesDeclaredEscaping: Set<TypeDescription>, labelsReadByName: Set<String> = []) throws(NodeRecordRefusal) -> (construction: BuiltPlaceRecord, record: BuiltPlaceRecord, reads: [PlaceRead], reentered: AliasPlaceRecord) {
		OldAnswer.called("NodeRecords+FilledCallPlace:inPlaceCallRecords:262")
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
			reentered.call = InPlaceCall(record: record, statementsBeforeLeadingStatement: [], statementsAfterLeadingStatement: [], calledDispatcherNames: records.closureDispatcherNames)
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
	/// `reentered`, the call of `declaration` a fill whose tree builds it again declares in its place
	/// (`inPlaceCallRecords(of:variant:in:records:answers:lazilyInstantiatedInstanceProperties:typesDeclaredEscaping:labelsReadByName:)`),
	/// as the call's own function: it begins with `loopRebindings`, the rebindings the call's function begins with, so a
	/// call that passes its own builder reads the builder its function binds, never the fill's binding of that label, which
	/// is declared after the function and is the function's own builder. It reads by its name each label it receives only if
	/// available and is passed `nil` for that `declaredAround`, the declarations around the fill's body, declare in a form
	/// that answers it, as the tree reads the nearest declaration of the label: the seam's tree, which declares the value a
	/// fill's case carries, is no place of the caller's world, so no place between the call and the fill declares it there
	/// (`labelsReadByName`).
	static func reenteredCall(
		_ reentered: AliasPlaceRecord,
		of declaration: DeclarationID,
		variant: VariantID,
		in world: some NodeRecordVariantFacts,
		records: FilledCallRecords,
		answers: OnlyIfAvailableAnswers,
		lazilyInstantiatedInstanceProperties: Set<Property>,
		typesDeclaredEscaping: Set<TypeDescription>,
		labelsReadByName: Set<String>,
		loopRebindings: [GeneratedCode],
		declaredAround: [Property],
	) throws(NodeRecordRefusal) -> AliasPlaceRecord {
		OldAnswer.called("NodeRecords+FilledCallPlace:reenteredCall:329")
		let labelsDeclaredAround = Set(answers.unavailableProperties(of: variant).lazy.filter { received in
			!labelsReadByName.contains(received.label) && declaredAround.contains { $0.label == received.label && $0.typeDescription.unwrapped == received.typeDescription.unwrapped }
		}.map(\.label))
		var call = try labelsDeclaredAround.isEmpty ? reentered : inPlaceCallRecords(of: declaration, variant: variant, in: world, records: records, answers: answers, lazilyInstantiatedInstanceProperties: lazilyInstantiatedInstanceProperties, typesDeclaredEscaping: typesDeclaredEscaping, labelsReadByName: labelsReadByName.union(labelsDeclaredAround)).reentered
		let labelsBoundAgain = Set(loopRebindings.compactMap { $0.placeRecord?.boundProperty.label })
		call.reads = call.reads?.filter { !labelsBoundAgain.contains($0.label) }
		call.call = call.call.map { InPlaceCall(record: $0.record, statementsBeforeLeadingStatement: loopRebindings, statementsAfterLeadingStatement: $0.statementsAfterLeadingStatement) }
		return call
	}

	/// The declarations every fill of `records` whose tree holds `declaration` declares around its body, in the first such
	/// fill's order: a call that fill's tree builds is laid out inside that body, which declares them wherever the tree
	/// reaches the call. It walks every node above `declaration`, which a caller asks only of a call made again that is
	/// passed `nil` for a label it receives only if available.
	static func declarationsAroundEveryFill(of records: FilledCallRecords, holding declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> [Property] {
		OldAnswer.called("NodeRecords+FilledCallPlace:declarationsAroundEveryFill:356")
		var ancestors = Set<DeclarationID>()
		var unvisited = [declaration]
		while let next = unvisited.popLast() {
			for parent in world.parents(of: next) where ancestors.insert(parent.parent).inserted {
				unvisited.append(parent.parent)
			}
		}
		let enclosing = records.fills.filter { ancestors.contains($0.facts.declaration) }.map(\.outerDeclarations)
		return enclosing.first?.filter { declared in enclosing.allSatisfy { $0.contains(declared) } } ?? []
	}
}

extension NodeRecords {
	/// `variants`, each taking optionally a lazy wrapper it takes where the fill around them declares it optional, as a
	/// fill takes a deferred value read only if available: the facts type a variant's wrapper parameter by what arrives
	/// at its calls, where the fill's parameter is a value that can be `nil`.
	static func variants(_ variants: [CycleVariantRecord], readingOptionalWrappersOf outerDeclarations: [Property]) -> [CycleVariantRecord] {
		OldAnswer.called("NodeRecords+FilledCallPlace:variants:373")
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
	/// The declarations around the fill's body: what the fill binds of its case and takes as a function's parameters, and
	/// what it reads of the caller's scope and takes no parameter of, which it captures as the caller declares it. A field
	/// bound or taken as a deferred parameter's memo is declared as the memo, whose instance the body reads.
	var outerDeclarations: [Property] {
		OldAnswer.called("NodeRecords+FilledCallPlace:outerDeclarations:388")
		let taken = takenDeclarations
		let takenLabels = Set(taken.map(\.label))
		let captured = capturedCallerDeclarations
		let capturedLabels = Set(captured.map(\.label))
		return captured + facts.parametersTakenOfCallerReads.filter { !takenLabels.contains($0.label) && !capturedLabels.contains($0.label) } + taken
	}

	/// The declarations of the caller's scope the fill captures, as the caller declares them: those it reads and neither
	/// binds of its case nor takes as a function's parameters.
	var capturedCallerDeclarations: [Property] {
		OldAnswer.called("NodeRecords+FilledCallPlace:capturedCallerDeclarations:398")
		let takenLabels = Set(takenDeclarations.map(\.label))
		return callerDeclarations.filter { !takenLabels.contains($0.label) }
	}

	/// The fields among `outerDeclarations` the fill declares as a deferred parameter's memo, each as its own property: the
	/// body reads the memo's instance where its tree reads the field, so a receive the field gives reads the memo, its
	/// instance optional too where the field is (`TypeKeyBody.spelledRead(_:declaredAs:)`), as the tree reads it.
	var fieldsDeclaredAsMemos: [Property] {
		OldAnswer.called("NodeRecords+FilledCallPlace:fieldsDeclaredAsMemos:406")
		let captured = Set(capturedCallerDeclarations.map(\.label))
		let bound = signature.bound.filter(\.bindsMemo).map(\.field.property)
		return (bound + (signature.fieldsTakenUnbound + signature.parameters).filter(\.bindsMemo).map(\.property)).filter { !captured.contains($0.label) }
	}

	/// What the fill binds of its case and takes as a function's parameters.
	private var takenDeclarations: [Property] {
		OldAnswer.called("NodeRecords+FilledCallPlace:takenDeclarations:413")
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
		OldAnswer.called("NodeRecords+FilledCallPlace:functionCode:427")
		guard let body = bodyStatements(place: place, namesInScope: namesInScope, functionsDeclaredOutside: functionsDeclaredOutside, functionNamesCallsReferTo: functionNamesCallsReferTo, reenteredCalls: reenteredCalls, variants: variants) else { throw .notLaidOut }
		return functionCode(body: body, typesDeclaredEscaping: typesDeclaredEscaping)
	}

	/// `functionCode(place:typesDeclaredEscaping:namesInScope:)`, and the root functions `place` holds, which the root
	/// declares at its top as the tree declares a nested call's, and which the function's body leaves out
	/// (`TypeKeyBody.statementsAndRootFunctions(ofBodyHolding:outerDeclarations:namesInScope:)`).
	func functionCodeAndRootFunctions(place: GeneratedCode, typesDeclaredEscaping: Set<TypeDescription>, namesInScope: Set<String>, functionsDeclaredOutside: Set<String> = [], functionNamesCallsReferTo: Set<String> = [], reenteredCalls: [String: AliasPlaceRecord] = [:], variants: [CycleVariantRecord] = []) throws(NodeRecordRefusal) -> (code: GeneratedCode, rootFunctions: [GeneratedCode]) {
		OldAnswer.called("NodeRecords+FilledCallPlace:functionCodeAndRootFunctions:435")
		let (outerDeclarations, names) = bodyDeclarations(namesInScope: namesInScope)
		guard let (body, rootFunctions) = TypeKeyBody.statementsAndRootFunctions(ofBodyHolding: place, outerDeclarations: outerDeclarations, namesInScope: names, functionsDeclaredOutside: functionsDeclaredOutside, functionNamesCallsReferTo: functionNamesCallsReferTo, reenteredCalls: reenteredCalls, variants: variants) else { throw .notLaidOut }
		return (functionCode(body: body, typesDeclaredEscaping: typesDeclaredEscaping), rootFunctions)
	}

	/// The fill's function, which takes no parameter, where it returns what `function`, an enclosing call's fill of the same
	/// node that takes none either, returns.
	func functionCode(calling function: String, typesDeclaredEscaping: Set<TypeDescription>) -> GeneratedCode {
		OldAnswer.called("NodeRecords+FilledCallPlace:functionCode:443")
		let indent = ScopeGenerator.standardIndent
		let lines = signature.spelledSignature(functionName: functionName, scopeParameterName: scopeParameterName, indent: indent, typesDeclaredEscaping: typesDeclaredEscaping) + [indent + "return \(function)()", "}"]
		return .lines(lines.map(GeneratedCode.text))
	}

	/// The fill's function whose body is `body`.
	private func functionCode(body: [GeneratedCode], typesDeclaredEscaping: Set<TypeDescription>) -> GeneratedCode {
		OldAnswer.called("NodeRecords+FilledCallPlace:functionCode:450")
		let indent = ScopeGenerator.standardIndent
		var lines = [GeneratedCode]()
		for line in signature.spelledSignature(functionName: functionName, scopeParameterName: scopeParameterName, indent: indent, typesDeclaredEscaping: typesDeclaredEscaping) + linesBindingNamesApart(indentedBy: indent) {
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
		OldAnswer.called("NodeRecords+FilledCallPlace:functionLines:466")
		guard let statements = bodyStatements(place: place, namesInScope: namesInScope, functionsDeclaredOutside: functionsDeclaredOutside, functionNamesCallsReferTo: functionNamesCallsReferTo, reenteredCalls: reenteredCalls, variants: variants) else { throw .notLaidOut }
		let body = TypeKeyBody.lines(of: statements)
		let indent = ScopeGenerator.standardIndent
		var lines = signature.spelledSignature(functionName: functionName, scopeParameterName: scopeParameterName, indent: indent, typesDeclaredEscaping: typesDeclaredEscaping) + linesBindingNamesApart(indentedBy: indent)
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
		OldAnswer.called("NodeRecords+FilledCallPlace:bodyStatements:483")
		if let statement = TypeKeyBody.statementBuiltInLineReadingNothing(place) {
			return [statement]
		}
		let (outerDeclarations, names) = bodyDeclarations(namesInScope: namesInScope)
		return TypeKeyBody.statements(ofBodyHolding: place, outerDeclarations: outerDeclarations, namesInScope: names, functionsDeclaredOutside: functionsDeclaredOutside, functionNamesCallsReferTo: functionNamesCallsReferTo, reenteredCalls: reenteredCalls, variants: variants)
	}

	/// What a fill's body is laid out with: the declarations around it (`outerDeclarations`), and the names in scope
	/// where it is declared.
	private func bodyDeclarations(namesInScope: Set<String>) -> (outerDeclarations: [Property], namesInScope: Set<String>) {
		OldAnswer.called("NodeRecords+FilledCallPlace:bodyDeclarations:493")
		let outerDeclarations = outerDeclarations
		// A place of a node on a cycle of the mock hands its function `mock()`'s own places, with none entered
		// (`NodeRecords.mockArgumentsHanded(to:labeled:by:in:slots:)`), which `mock()` binds before every fill.
		let mockPlacesNames = [ReservedName.mockEnteredPlacesParameterName, ReservedName.mockEnteredSendablePlacesName]
		return (outerDeclarations, namesInScope.union(outerDeclarations.map(\.label) + callerDeclarationNamesApart.values + [scopeParameterName] + mockPlacesNames))
	}

	/// The lines that bind each declaration the fill captures that a mock root binds apart from its label under the label, to
	/// the name the root binds it under, in the order the fill captures them, indented by `indent`: the fill's tree reads the
	/// label, as the walk's fill bound it.
	private func linesBindingNamesApart(indentedBy indent: String) -> [String] {
		OldAnswer.called("NodeRecords+FilledCallPlace:linesBindingNamesApart:504")
		return capturedCallerDeclarations.compactMap { declaration in
			callerDeclarationNamesApart[declaration.label].map { "\(indent)let \(declaration.label) = \($0)" }
		}
	}
}

extension FilledCallRecords.Fill {
	/// The fill's function where it calls a shared body, written where the call declares it (a call of another module's
	/// public mock), whose body the root declares once where two or more fills call it and holds in place otherwise
	/// (`RootFunctionHoisting.hoisting(_:indentation:)`), as the walk's `declareFillBodies(of:isInsideSendableFunction:)` does.
	/// - Throws: `NodeRecordRefusal.notLaidOut` where the engine cannot lay the place out.
	func sharedBodyFunctionCode(place: GeneratedCode, typesDeclaredEscaping: Set<TypeDescription>, namesInScope: Set<String>, functionsDeclaredOutside: Set<String> = [], functionNamesCallsReferTo: Set<String> = [], variants: [CycleVariantRecord] = []) throws(NodeRecordRefusal) -> GeneratedCode {
		OldAnswer.called("NodeRecords+FilledCallPlace:sharedBodyFunctionCode:516")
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
	func rootFunctionRecord(place: GeneratedCode, typesDeclaredEscaping: Set<TypeDescription>, namesInScope: Set<String>, indent: String, functionsDeclaredOutside: Set<String> = [], functionNamesCallsReferTo: Set<String> = [], reenteredCalls: [String: AliasPlaceRecord] = [:], variants: [CycleVariantRecord] = [], calledFunctionNames: [String] = []) throws(NodeRecordRefusal) -> RootFunctionRecord {
		OldAnswer.called("NodeRecords+FilledCallPlace:rootFunctionRecord:528")
		// The root functions of a call inside the fill's tree are held after its body, where the root finds and declares them.
		let (outerDeclarations, names) = bodyDeclarations(namesInScope: namesInScope)
		guard let (body, rootFunctions) = TypeKeyBody.statementsAndRootFunctions(ofBodyHolding: place, outerDeclarations: outerDeclarations, namesInScope: names, functionsDeclaredOutside: functionsDeclaredOutside, functionNamesCallsReferTo: functionNamesCallsReferTo, reenteredCalls: reenteredCalls, variants: variants) else { throw .notLaidOut }
		let code = signature.sharedBodyFunction(functionName: functionName, scopeParameterName: scopeParameterName, indent: indent, typesDeclaredEscaping: typesDeclaredEscaping, place: place, tree: body, rootFunctions: rootFunctions, calledFunctionNames: calledFunctionNames)
		// Its code's root functions are listed, so a call around the fill's call reads them once.
		return RootFunctionRecord.sharedFill(code: code, name: functionName, calledSeam: facts.hole.scopeSeamType, level: facts.key, isSendable: signature.isSendable, calls: [], inPlaceIndentation: indent).listingRootFunctionsOfItsCode
	}
}

extension FilledCallRecords {
	/// The declarations of the call's dispatchers, in the order the call declares them, each indented by `indent`: a root
	/// function the root declares once where it captures nothing of the call, and otherwise text in the call's body.
	/// - Parameter inlinedFills: The fills a dispatcher's case holds, by key.
	func dispatcherDeclarations(inlinedFills: [String: ScopeGenerator.FillDispatcher.InlinedFill], indent: String, typesDeclaredEscaping: Set<TypeDescription>) -> [GeneratedCode] {
		OldAnswer.called("NodeRecords+FilledCallPlace:dispatcherDeclarations:542")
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
		OldAnswer.called("NodeRecords+FilledCallPlace:callerReads:593")
		return Self.callerReads(of: fills)
	}

	/// What `fills`, those of one call, read of the caller's scope (`callerReads`): a call of another module's public mock
	/// reads it as a seam call does (`PublicMockFilledCallRecords.fills`).
	static func callerReads(of fills: [Fill]) -> [PlaceRead] {
		OldAnswer.called("NodeRecords+FilledCallPlace:callerReads:599")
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
