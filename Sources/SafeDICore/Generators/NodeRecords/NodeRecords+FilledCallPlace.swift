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
	static func fillClaim(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> NodeRecordClaim? {
		guard NodeRecordsObservation.recordsFilledCalls, world.construction(of: declaration) == .fill else { return nil }
		return NodeRecordClaim(kind: .builtByInitializer, discharges: wrapperRefusalsDischarged(of: declaration, in: world).union([.construction]).union(fillPlaceDischarges(of: declaration, in: world)).union(fillOnlyIfAvailableDischarges(in: world)))
	}

	/// `onlyIfAvailable` where the node is a fill, or a node a fill's tree builds, in a mock root's world: its construction
	/// passes each receive only if available of its type the declaration of its label the fill binds, takes or captures, or
	/// one its tree declares, as the walk does, where the world finds that receive answered on the node's path
	/// (`requireReceivesOnlyIfAvailableAnswered(of:variant:in:answers:)`, which the record asks). Empty in a production
	/// world, whose fills keep the refusal.
	static func fillOnlyIfAvailableDischarges(in world: some NodeRecordVariantFacts) -> Set<NodeRecordRefusal> {
		world.isMockWorld ? [.onlyIfAvailable] : []
	}

	/// Throws `onlyIfAvailable` where `answers` finds a receive only if available of `declaration`'s type unavailable at
	/// `variant`: the record passes no receive `nil`, so such a node keeps its tree. That covers a receive nothing the fill
	/// binds, takes, captures or builds answers, and one the world's build order finds unanswered where the walk orders the
	/// caller's value before the call, since the fill reads it.
	static func requireReceivesOnlyIfAvailableAnswered(of declaration: DeclarationID, variant: VariantID, in world: some NodeRecordVariantFacts, answers: OnlyIfAvailableAnswers) throws(NodeRecordRefusal) {
		let receivedOnlyIfAvailable = world.scope(of: declaration).instantiable.dependencies.filter { $0.source == .received(onlyIfAvailable: true) }.map(\.property)
		guard !receivedOnlyIfAvailable.isEmpty else { return }
		let unavailable = answers.unavailableProperties(of: variant)
		guard receivedOnlyIfAvailable.allSatisfy({ !unavailable.contains($0) }) else { throw .onlyIfAvailable }
	}

	/// `uncoveredDependency` where `declaration`, a fill or a node of a fill's tree in a mock root's world, instantiates
	/// places of an internal mock's builders (`ScopeGenerator.FillPlace`) and binds each from its builder at the top of its
	/// function, as the walk does (`FillPlaceBindings`, `mockPlaceBuilderBindings(of:in:)`); empty otherwise. A place the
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
	static func insideFillClaim(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, filledCalls: inout FilledCallRecordsMemo) -> NodeRecordClaim? {
		guard NodeRecordsObservation.recordsFilledCalls, filledCalls.isBuiltBeneathFill(declaration, in: world) else { return nil }
		let builtWithMock: Set<NodeRecordRefusal> = world.construction(of: declaration) == .handWrittenMock ? [.construction] : []
		return NodeRecordClaim(kind: .builtByInitializer, discharges: wrapperRefusalsDischarged(of: declaration, in: world).union(builtWithMock).union(fillPlaceDischarges(of: declaration, in: world)).union(fillOnlyIfAvailableDischarges(in: world)))
	}

	/// The hand-written mock that builds `declaration`, a fill in a mock root's world or a node a fill's tree builds there,
	/// where the walk builds it with its type's mock (`ScopeGenerator.constructsWithHandWrittenMock`): a node of a fill's
	/// tree the world says so of (`TypeFactsConstruction.handWrittenMock`), and a fill whose type's mock returns the type of
	/// the property it fills, as the world decides for every other node of a mock. `nil` where its initializer builds it.
	/// No override reaches a fill's tree, so the mock is handed only what its construction takes and leaves every default
	/// to the mock's own. An argument without a default that no dependency of the type is passed to (one only an `#if`
	/// clause the build does not select declares, in a build that compiles no generated mock) is passed the value of its own
	/// name, as the walk passes it (`Initializer.createHandWrittenMockArgumentList`): the mock is called without it, and
	/// the record reads it at its place among the arguments the call passes (`argumentsFulfilledByNone`).
	static func fillTreeHandWrittenMock(of declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> FillTreeHandWrittenMock? {
		let instantiable = world.scope(of: declaration).instantiable
		guard world.isMockWorld, let mockInitializer = instantiable.mockInitializer else { return nil }
		let construction = world.construction(of: declaration)
		let isBuiltWithMock = construction == .handWrittenMock
			|| construction == .fill && world.property(of: declaration).map { instantiable.mockReturnTypeIsCompatible(withPropertyType: $0.typeDescription.asInstantiatedType) } == true
		guard isBuiltWithMock else { return nil }
		// Each argument's place among those the call passes: those a dependency is passed to and those passed their own name,
		// since an argument with a default no dependency is passed to keeps its default and is left out.
		var argumentsFulfilledByNone = [(position: Int, argument: Initializer.Argument)]()
		var argumentsKept = [Initializer.Argument]()
		var passedCount = 0
		for argument in mockInitializer.arguments {
			if instantiable.dependencies.contains(where: argument.isFulfilled(by:)) {
				argumentsKept.append(argument)
				passedCount += 1
			} else if argument.hasDefaultValue {
				argumentsKept.append(argument)
			} else {
				argumentsFulfilledByNone.append((position: passedCount, argument: argument))
				passedCount += 1
			}
		}
		let function = Initializer(
			access: mockInitializer.access,
			isOptional: mockInitializer.isOptional,
			isAsync: mockInitializer.isAsync,
			doesThrow: mockInitializer.doesThrow,
			hasGenericParameter: mockInitializer.hasGenericParameter,
			hasGenericWhereClause: mockInitializer.hasGenericWhereClause,
			arguments: argumentsKept,
			spelledAttributes: mockInitializer.spelledAttributes,
		)
		return FillTreeHandWrittenMock(
			construction: (function, .mock(instantiable.concreteInstantiable, name: instantiable.customMockName ?? InstantiableVisitor.mockMethodName)),
			argumentsFulfilledByNone: argumentsFulfilledByNone,
		)
	}

	/// How a fill's tree builds a node with its type's hand-written mock (`fillTreeHandWrittenMock(of:in:)`).
	struct FillTreeHandWrittenMock {
		/// The mock, without the arguments no dependency is passed to, and the target its call names.
		let construction: (function: Initializer, target: ConstructionTarget)
		/// Each argument without a default that no dependency is passed to, with its place among the arguments the call passes.
		let argumentsFulfilledByNone: [(position: Int, argument: Initializer.Argument)]
	}

	/// The record of `declaration`'s place where its call fills places of the seam it calls (`FilledCallRecords`): a call the
	/// engine spells where its place is written (`InPlaceCall`), as `seamCallRecord` makes one, whose function holds after
	/// its guard line the call's children, each fill's function or, where a dispatcher's case holds it, nothing, and then the
	/// call's dispatchers, each one that captures nothing of the call a root function the root declares once
	/// (`RootFunctionHoisting`), and whose construction passes each builder it fills the call of its root dispatcher. A fill's
	/// body is its place laid out by the engine with what the fill binds and takes declared around it.
	/// - Parameters:
	///   - isInSeamTree: Whether the world is a seam's own tree, whose fills a seam's own tree would reach otherwise: the claim
	///     accepts a filled call only where its records assemble (`filledSeamCallClaim(of:in:filledCalls:)`), as a root's call.
	///   - childPlaces: The declaration and place of each of the node's children, in the order its body builds them.
	///   - typesDeclaredEscapingOf: The types a node's tree declares `@escaping`, as the tree's generator of the node unions
	///     them over its children.
	/// - Throws: `NodeRecordRefusal.fill` in a seam's own tree, and `NodeRecordRefusal.notLaidOut` where the engine cannot
	///   lay a fill's body out.
	static func filledSeamCallRecord(
		of declaration: DeclarationID,
		variant: VariantID,
		in world: some NodeRecordVariantFacts,
		records filledCallRecords: Result<FilledCallRecords, NodeRecordRefusal>,
		isInSeamTree: Bool,
		lazilyInstantiatedInstanceProperties: Set<Property>,
		typesDeclaredEscaping: Set<TypeDescription>,
		childPlaces: [(declaration: DeclarationID, place: GeneratedCode)],
		typesDeclaredEscapingOf: (DeclarationID) -> Set<TypeDescription>,
	) throws(NodeRecordRefusal) -> AliasPlaceRecord {
		guard !isInSeamTree, case let .success(records) = filledCallRecords else { throw NodeRecordRefusal.fill }
		let scope = world.scope(of: declaration)
		let construction = try builtByInitializerRecord(of: declaration, variant: variant, in: world, lazilyInstantiatedInstanceProperties: lazilyInstantiatedInstanceProperties, alwaysDeclaresFunction: true, typesDeclaredEscaping: typesDeclaredEscaping, children: [])
		let indent = ScopeGenerator.standardIndent
		// The names a fill's body sees where the call declares it, which a function laid out inside it is named apart from:
		// the call's function, its other children and their functions, its dispatchers and its fills.
		let fillDeclarations = Set(records.fills.map(\.facts.declaration))
		let childLabels = childPlaces.filter { !fillDeclarations.contains($0.declaration) }.compactMap { world.property(of: $0.declaration)?.label }
		let namesInScope = Set([construction.functionName] + childLabels + childLabels.map(ScopeGenerator.functionName(toBuildPropertyNamed:)) + records.dispatcherNames.values + records.fills.map(\.functionName))
		// A fill node reached on several routes is the place of one fill per case that reaches it, in the call's order.
		let fillsByDeclaration = Dictionary(grouping: records.fills, by: \.facts.declaration)
		var statements = [GeneratedCode]()
		var inlinedFills = [String: ScopeGenerator.FillDispatcher.InlinedFill]()
		// A fill node the call reaches on more than one of its variants is among its children once per variant, and its
		// fills are declared once, at the first.
		var declaredFillKeys = Set<String>()
		for child in childPlaces {
			// A seam call is a leaf of its caller's tree, so its only children are its fills; a child that is none keeps the tree.
			guard let fills = fillsByDeclaration[child.declaration] else { throw NodeRecordRefusal.fill }
			for fill in fills where declaredFillKeys.insert(fill.facts.key).inserted {
				let typesEscaping = typesDeclaredEscapingOf(fill.facts.declaration)
				if records.decisions.inlinedFillKeys.contains(fill.facts.key),
				   let inlinedFill = try ScopeGenerator.FillDispatcher.InlinedFill(hole: fill.facts.hole, carrierUse: fill.facts.carrierUse, builtProperty: world.property(of: fill.facts.declaration), code: fill.functionLines(place: child.place, typesDeclaredEscaping: typesEscaping, namesInScope: namesInScope).map { indent + $0 }.joined(separator: "\n"), leadingMemberWhitespace: indent)
				{
					inlinedFills[fill.facts.key] = inlinedFill
				} else if records.decisions.rootFunctionFillKeys.contains(fill.facts.key) {
					// A fill that is a function of what it is handed alone, which the root declares once for every call and the call
					// leaves out where it is spelled, as the tree's `fillRootFunction(of:code:in:leadingMemberWhitespace:)` records it.
					let record = try fill.rootFunctionRecord(place: child.place, typesDeclaredEscaping: typesEscaping, namesInScope: namesInScope, indent: indent)
					statements.append(.omittingRootFunctions(.rootFunction(record), named: [record.name]))
				} else {
					try statements.append(.indented(fill.functionCode(place: child.place, typesDeclaredEscaping: typesEscaping, namesInScope: namesInScope), by: indent))
				}
			}
		}
		// A dispatcher the root declares once is left out where the call is spelled, and found there by the root
		// (`RootFunctionHoisting`), which keeps the path key's body where it cannot declare one once.
		let dispatcherDeclarations = records.dispatcherDeclarations(inlinedFills: inlinedFills, indent: indent, typesDeclaredEscaping: typesDeclaredEscaping)
		let rootFunctionNames = Set(RootFunctionHoisting.names(in: dispatcherDeclarations))
		statements.append(rootFunctionNames.isEmpty ? .lines(dispatcherDeclarations) : .omittingRootFunctions(.lines(dispatcherDeclarations), named: rootFunctionNames))
		// The construction hands each builder it fills the call of its root dispatcher, which reads nothing but what the
		// dispatcher's declaration reads.
		var arguments = construction.arguments
		var argumentValues = [Int: ValuePath]()
		for (argument, closure) in zip(records.closureArguments, records.builtClosures) {
			argumentValues[arguments.count] = .spliced([.text(closure.spelled(dispatcherName: records.dispatcherNames[closure.rootDispatcherKey] ?? "", structNames: []))])
			arguments.append(PlaceRead(argumentLabel: argument.label, label: argument.label, property: Property(label: argument.label, typeDescription: .void(.tuple)), source: .spelledArgument(argument.label), staysOutsideSendableFunctions: true))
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
		record.callFields = CallFields(leadingStatement: scope.seamCall?.callGuard(for: construction.concreteType), closureArguments: records.closureArguments, builtClosures: records.builtClosures)
		// What the root dispatcher hands of the caller's scope, which the call's function captures. A value the call is
		// forwarded is its function's parameter, which no declaration outside it answers.
		let reads = construction.arguments.filter { read in !construction.forwardedProperties.contains { $0.label == read.label } } + records.callerReads
		var alias = AliasPlaceRecord(property: construction.property, fulfillingProperty: nil, text: "", reads: reads)
		alias.declaredFunctionNames = [construction.functionName]
		// The root functions the call's statements hold, as the tree's record of a seam call lists them: a fill around the
		// call reads the list, not the call's plan, so the calls nested k deep are read once each, not k times.
		alias.calledRootFunctionNames = RootFunctionHoisting.names(in: statements)
		alias.listsEveryRootFunctionOfPlan = true
		alias.call = InPlaceCall(record: record, statementsBeforeLeadingStatement: [], statementsAfterLeadingStatement: statements)
		return alias
	}
}

extension FilledCallRecords.Fill {
	/// The declarations around the fill's body: what the fill binds of its case and takes as a function's parameters, and
	/// what it reads of the caller's scope and takes no parameter of, which it captures as the caller declares it. A field
	/// bound or taken as a deferred parameter's memo is declared as the memo, whose instance the body reads.
	var outerDeclarations: [Property] {
		let bound = signature.bound.map { $0.bindsMemo ? $0.field.bindingItsMemo.memoProperty : $0.field.property }
		let taken = bound + (signature.fieldsTakenUnbound + signature.parameters).map { $0.bindsMemo ? $0.memoProperty : $0.property }
		let takenLabels = Set(taken.map(\.label))
		let captured = callerDeclarations.filter { !takenLabels.contains($0.label) }
		let capturedLabels = Set(captured.map(\.label))
		return captured + facts.parametersTakenOfCallerReads.filter { !takenLabels.contains($0.label) && !capturedLabels.contains($0.label) } + taken
	}
}

extension FilledCallRecords.Fill {
	/// The fill's function, whose place is `place`, as the tree writes it with no indentation: its lines up to its tree,
	/// its place laid out with what it binds, takes and captures declared around it, the return of a constant's value, and
	/// its close.
	/// - Parameter namesInScope: The names visible where the call declares the fill, beside what the fill binds and takes.
	/// - Throws: `NodeRecordRefusal.notLaidOut` where the engine cannot lay the place out.
	func functionCode(place: GeneratedCode, typesDeclaredEscaping: Set<TypeDescription>, namesInScope: Set<String>) throws(NodeRecordRefusal) -> GeneratedCode {
		let (outerDeclarations, names) = bodyDeclarations(namesInScope: namesInScope)
		guard let body = TypeKeyBody.statements(ofBodyHolding: place, outerDeclarations: outerDeclarations, namesInScope: names) else { throw .notLaidOut }
		return functionCode(body: body, typesDeclaredEscaping: typesDeclaredEscaping)
	}

	/// `functionCode(place:typesDeclaredEscaping:namesInScope:)`, and the root functions `place` holds, which the root
	/// declares at its top as the tree declares a nested call's, and which the function's body leaves out
	/// (`TypeKeyBody.statementsAndRootFunctions(ofBodyHolding:outerDeclarations:namesInScope:)`).
	func functionCodeAndRootFunctions(place: GeneratedCode, typesDeclaredEscaping: Set<TypeDescription>, namesInScope: Set<String>) throws(NodeRecordRefusal) -> (code: GeneratedCode, rootFunctions: [GeneratedCode]) {
		let (outerDeclarations, names) = bodyDeclarations(namesInScope: namesInScope)
		guard let (body, rootFunctions) = TypeKeyBody.statementsAndRootFunctions(ofBodyHolding: place, outerDeclarations: outerDeclarations, namesInScope: names) else { throw .notLaidOut }
		return (functionCode(body: body, typesDeclaredEscaping: typesDeclaredEscaping), rootFunctions)
	}

	/// The fill's function whose body is `body`.
	private func functionCode(body: [GeneratedCode], typesDeclaredEscaping: Set<TypeDescription>) -> GeneratedCode {
		let indent = ScopeGenerator.standardIndent
		var lines = [GeneratedCode]()
		for line in signature.spelledSignature(functionName: functionName, scopeParameterName: scopeParameterName, indent: indent, typesDeclaredEscaping: typesDeclaredEscaping) {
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
	/// body it takes as lines (`TypeKeyBody.lines(ofBodyHolding:outerDeclarations:namesInScope:)`, a bridge).
	func functionLines(place: GeneratedCode, typesDeclaredEscaping: Set<TypeDescription>, namesInScope: Set<String>) throws(NodeRecordRefusal) -> [String] {
		let (outerDeclarations, names) = bodyDeclarations(namesInScope: namesInScope)
		guard let body = TypeKeyBody.lines(ofBodyHolding: place, outerDeclarations: outerDeclarations, namesInScope: names) else { throw .notLaidOut }
		let indent = ScopeGenerator.standardIndent
		var lines = signature.spelledSignature(functionName: functionName, scopeParameterName: scopeParameterName, indent: indent, typesDeclaredEscaping: typesDeclaredEscaping)
		lines += body.map { indent + $0 }
		if signature.returnsBoundValue {
			lines.append(indent + "return \(facts.hole.property.label)")
		}
		lines.append("}")
		return lines
	}

	/// What a fill's body is laid out with: the declarations around it (`outerDeclarations`), and the names in scope
	/// where it is declared.
	private func bodyDeclarations(namesInScope: Set<String>) -> (outerDeclarations: [Property], namesInScope: Set<String>) {
		let outerDeclarations = outerDeclarations
		return (outerDeclarations, namesInScope.union(outerDeclarations.map(\.label) + [scopeParameterName]))
	}
}

extension FilledCallRecords.Fill {
	/// The fill's function as a root function the root declares once for every call
	/// (`FillEmissionDecisions.rootFunctionFillKeys`), written in place after `indent` where the root does not declare it.
	/// A fill of a call no fill encloses names no other fill or dispatcher of its call (`FillReferences`).
	/// - Throws: `NodeRecordRefusal.notLaidOut` where the engine cannot lay the place out.
	func rootFunctionRecord(place: GeneratedCode, typesDeclaredEscaping: Set<TypeDescription>, namesInScope: Set<String>, indent: String) throws(NodeRecordRefusal) -> RootFunctionRecord {
		// The root functions of a call inside the fill's tree are held after the fill, where the root finds and declares them.
		let (code, rootFunctions) = try functionCodeAndRootFunctions(place: place, typesDeclaredEscaping: typesDeclaredEscaping, namesInScope: namesInScope)
		// Its code's root functions are listed, so a call around the fill's call reads them once.
		return RootFunctionRecord.sharedFill(code: rootFunctions.isEmpty ? code : .lines([code] + rootFunctions), name: functionName, calledSeam: facts.hole.scopeSeamType, level: facts.key, isSendable: signature.isSendable, calls: [], inPlaceIndentation: indent).listingRootFunctionsOfItsCode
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
		let fillsTakingPayloadFields = Set(fills.filter(\.facts.takesPayloadFields).map(\.facts.key))
		return dispatchers.map { dispatcher in
			let asRootFunction = decisions.rootFunctionDispatcherKeys.contains(dispatcher.key)
			let text = fields.declaration(
				of: dispatcher,
				among: dispatchers,
				asRootFunction: asRootFunction,
				indent: indent,
				inlinedFills: inlinedFills,
				fillParametersByKey: fillParametersByKey,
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
			))
		}
	}

	/// What the call reads of the caller's scope: each declaration visible where the call declares a fill of a label the
	/// fill's tree reads from above it (`Fill.callerDeclarations`), which the fill captures or the root dispatcher hands
	/// it, once per label, in label order, so that a function that holds the call takes or captures each as the tree's does.
	var callerReads: [PlaceRead] {
		var readsByLabel = [String: PlaceRead]()
		for fill in fills {
			for declaration in fill.callerDeclarations where readsByLabel[declaration.label] == nil {
				readsByLabel[declaration.label] = PlaceRead(argumentLabel: declaration.label, label: declaration.label, property: declaration, source: .binding(label: declaration.label))
			}
		}
		return readsByLabel.sorted { $0.key < $1.key }.map(\.value)
	}
}
