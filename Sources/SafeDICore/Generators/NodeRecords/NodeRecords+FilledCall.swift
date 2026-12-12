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

import Foundation

/// The records of a root's seam call that fills places of the seam it calls (step 3, row 6 of
/// `lanes/node-records-fills/step3-interface.md`), made from the world alone: each fill's function, the call's dispatchers,
/// what the call passes each builder it fills, what the root dispatcher hands of the caller's scope, and the call's names.
/// Each fill is laid out once per case, whatever the paths that reach it. The engine spells the call in place from these.
struct FilledCallRecords: Sendable {
	/// One fill of the call: its facts, its function's record, and the names the call gives it. A class, so that a copy of
	/// a fill, which laying out a call's record makes of each of its fills, retains one reference rather than each of its
	/// facts' many fields.
	final class Fill: Sendable {
		init(facts: FillFacts, signature: FillSignature, functionName: String, scopeParameterName: String, callerDeclarations: [Property], callerDeclarationNamesApart: [String: String], variant: VariantID?) {
			self.facts = facts
			self.signature = signature
			self.functionName = functionName
			self.scopeParameterName = scopeParameterName
			self.callerDeclarations = callerDeclarations
			self.callerDeclarationNamesApart = callerDeclarationNamesApart
			self.variant = variant
		}

		let facts: FillFacts
		let signature: FillSignature
		let functionName: String
		let scopeParameterName: String
		/// The declaration visible where the call declares the fill of each label its tree reads from above it, as declared
		/// there, which the fill's function captures where it takes no parameter of the label.
		let callerDeclarations: [Property]
		/// The name a mock root binds each of `callerDeclarations` under apart from its label, by label
		/// (`FillCallerSources.rootBindingNamesApart(facts:call:variant:)`): the fill's function binds the label to it before
		/// its tree, where it captures the declaration.
		let callerDeclarationNamesApart: [String: String]
		/// The variant of the fill's node whose place the fill's function is laid out from: one the call reaches on an edge
		/// that carries the fill's case, and whose every case takes the caller's reads as this one does. Each is a callee of
		/// the call's variant, so its place is among the call's children. `nil` where the call is a public mock's.
		let variant: VariantID?
	}

	/// The call's node.
	let call: DeclarationID
	/// The call's fills that generate code, one per case, in the order of the call's fill arguments.
	let fills: [Fill]
	/// The call's dispatchers, in the order it declares them, each `@Sendable` as the call decides.
	let dispatchers: [DispatcherRecord]
	/// Each dispatcher's function, by key.
	let dispatcherNames: [String: String]
	/// The function of the fill of each place the call fills itself, by the place's key (`ScopeGenerator.fillKey(of:)`): a
	/// place of a case nested by type is filled by its case's fill. A call inside one of the call's fills names these.
	let fillNameByKey: [String: String]
	let decisions: FillEmissionDecisions
	let fields: FilledCallFields
	/// What the call passes each builder it fills, in the order of the called seam's builders.
	let closureArguments: [ClosureArgumentEntry]
	let builtClosures: [BuiltClosure]
	/// What the call hands each built closure's root dispatcher, by the closure's index in `builtClosures`: the binding of
	/// each struct it carries, in the order of the closure's `carriedStructs` (`BuiltClosure.spelled(dispatcherName:structNames:)`).
	let carriedStructNames: [[String]]

	/// What the call hands each builder of `closureArguments`, in its order, as the tree spells it.
	let spelledClosureArguments: [String]
	/// The dispatcher each of `builtClosures` calls, in its order, as `spelledClosureArguments` names it.
	let closureDispatcherNames: [String]
	/// The fills the root may declare once whose tree holds a seam call re-entering this call's levels or an enclosing
	/// call's (`holdsReenteringCall(beneath:in:)`), which names this call's dispatchers.
	let fillKeysHoldingReenteringCalls: Set<String>
	/// The function of an enclosing call's fill of the same node that each fill of the call its call places no tree of calls
	/// instead, by the fill's key: the fill builds its value as that function does, since the node reads nothing from above
	/// but its own label (`filledSeamCallRecord`).
	var enclosingFillFunctionByFillKey = [String: String]()

	/// Whether every fill of the call of the node `fillNode` calls an enclosing call's fill function instead
	/// (`enclosingFillFunctionByFillKey`).
	func callsEnclosingFill(ofNode fillNode: DeclarationID) -> Bool {
		let fillsOfNode = fills.filter { $0.facts.declaration == fillNode }
		return !fillsOfNode.isEmpty && fillsOfNode.allSatisfy { enclosingFillFunctionByFillKey[$0.facts.key] != nil }
	}

	/// The function of each of the call's fills that takes no parameter and that no dispatcher's case holds in place, and the
	/// type it returns, by the fill's node: what a fill of a call inside it whose tree closes its cycle on that node calls.
	var fillFunctionsTakingNoParameterByNode: [DeclarationID: (name: String, returnType: TypeDescription)] {
		var functions = [DeclarationID: (name: String, returnType: TypeDescription)]()
		for fill in fills where !decisions.inlinedFillKeys.contains(fill.facts.key) && fill.signature.takesNoParameter && functions[fill.facts.declaration] == nil {
			functions[fill.facts.declaration] = (fill.functionName, fill.signature.returnType)
		}
		return functions
	}

	/// The keys of the call's fills and dispatchers whose function is `@Sendable`, as the call declares them: those its
	/// decisions make so, and those the root declares at its top that a `@Sendable` function calls. A place its case's fill
	/// fills beside the place that fill's facts are keyed by (`fillNameByKey`) names the same function, and so is `@Sendable`
	/// where that function is: a call inside a `@Sendable` function that names it (graph fuzzer seed 883) passes that function.
	var sendableKeys: Set<String> {
		let keys = decisions.sendableKeys
			.union(dispatchers.filter(\.isSendable).map(\.key))
			.union(fills.filter(\.signature.isSendable).map(\.facts.key))
		let sendableFillNames = Set(fillNameByKey.filter { keys.contains($0.key) }.map(\.value))
		return keys.union(fillNameByKey.filter { sendableFillNames.contains($0.value) }.map(\.key))
	}

	/// The seam calls of `world` that re-enter an enclosing call's levels (`FillInnerScopes.reentersEnclosingCall(_:in:)`),
	/// found once for the world's filled calls: a call that calls no builder re-enters nothing, so most worlds find none
	/// without reading a call's ancestors, and a filled call then walks no fill's tree for one.
	static func reenteringCalls(in world: TypeFactsGraph, memo: inout FillReferencesMemo) -> Set<DeclarationID> {
		if let found = memo.reenteringCalls {
			return found
		} else {
			let found = Set((0..<DeclarationID(world.declarationCount)).filter { declaration in
				let scope = world.scope(of: declaration)
				return scope.seamCall != nil && scope.calledBuilders != nil && FillInnerScopes.reentersEnclosingCall(declaration, in: world)
			})
			memo.reenteringCalls = found
			return found
		}
	}

	/// Whether the tree beneath `fillNode`, a fill's node, holds a seam call that re-enters an enclosing call's levels
	/// (`FillInnerScopes.reentersEnclosingCall(_:in:)`), which may name the functions the enclosing calls declare. Read only
	/// for a fill the root would declare at its top beneath a call that declares a function in place.
	static func holdsReenteringCall(beneath fillNode: DeclarationID, in world: TypeFactsGraph) -> Bool {
		var pending = [fillNode]
		var visited: Set = [fillNode]
		while let declaration = pending.popLast() {
			if world.scope(of: declaration).seamCall != nil, FillInnerScopes.reentersEnclosingCall(declaration, in: world) {
				return true
			}
			for target in world.edges(from: declaration) where visited.insert(target).inserted {
				pending.append(target)
			}
		}
		return false
	}

	/// The nodes of the fills of `call`, whose variant is `variant`, whose trees close a cycle on a place a fill enclosing
	/// the call builds above it: a place of `pathToCall` (`pathOfFirstWalk(to:in:)`) that the root's body does not build,
	/// other than a call that fills a place, which a fill closing on it builds again in its own place
	/// (`TypeKeyLayout.reenteredCalls`), and a fill, which a call closing on it names by its function (`closesOnFill`).
	/// Such a place's function is declared inside the enclosing fill, out of reach of the root's top, so the fill is
	/// declared where its call is, in its reach (`FillEmissionDecisions.Fill.holdsCallNamingInPlaceFunctions`), and closes
	/// on that function by name (`NodeRecords.filledSeamCallRecord`'s `functionsAroundCallClosedOnBy`), as 2.4.5 builds it
	/// again from the fill's function.
	static func fillsClosingOnPlacesOfEnclosingFills(of call: DeclarationID, variant: VariantID, pathToCall: [VariantID], in world: TypeFactsGraph) -> Set<DeclarationID> {
		// The walk of a fill's tree stops at every variant of the path, the root's and the places its body builds included: a
		// call it makes to one of them closes a cycle on it.
		let above = Set(pathToCall)
		let placesOfEnclosingFills = Set(pathToCall.dropFirst(2).filter { !NodeRecords.fillsAPlace(world.declaration(of: $0), in: world) && world.construction(of: world.declaration(of: $0)) != .fill })
		guard !placesOfEnclosingFills.isEmpty else { return [] }
		// A fill the walk closes on a fill above the call, on the path or as its twin (`NodeRecords.closesOnFill`), builds no
		// tree beneath the call.
		let seamsCalledOutsideFills = NodeRecords.seamsCalledOutsideFills(in: world)
		func isClosedOn(_ fill: DeclarationID, as fillVariant: VariantID) -> Bool {
			above.contains(fillVariant) || pathToCall.indices.dropFirst().contains { index in
				let declaration = world.declaration(of: pathToCall[index])
				return (declaration == fill || world.cycle(of: declaration) == world.cycle(of: fill)) && NodeRecords.closesOnFill(declaration, ofCall: world.declaration(of: pathToCall[index - 1]), as: fill, ofCall: call, seamsCalledOutsideFills: seamsCalledOutsideFills, in: world)
			}
		}
		var fills = Set<DeclarationID>()
		for (target, fillVariant) in zip(world.edges(from: call), world.calls(of: variant)) where world.construction(of: target) == .fill && !isClosedOn(target, as: fillVariant) {
			var pending = [fillVariant]
			var visited: Set = [variant, fillVariant]
			while let reached = pending.popLast() {
				for callee in world.calls(of: reached) where visited.insert(callee).inserted {
					if placesOfEnclosingFills.contains(callee) {
						fills.insert(target)
					} else if !above.contains(callee) {
						pending.append(callee)
					}
				}
			}
		}
		return fills
	}

	/// The variants on the path the walk of the world's places first reaches `variant` by, root first, `variant` left out: on
	/// it, a call of a variant closes a cycle on it rather than placing it beneath. The walk goes depth first from the root,
	/// along each node's edges in build order but the fills a call passes by name (`isReenteredFill`), and enters each variant
	/// once, as the walk of a world holding a cycle does (`NodeRecords.init`). Empty where the walk does not reach `variant`.
	static func pathOfFirstWalk(to variant: VariantID, in world: TypeFactsGraph) -> [VariantID] {
		func edgeIndices(of variant: VariantID) -> [Int] {
			let declaration = world.declaration(of: variant)
			return world.edgeFacts(from: declaration).enumerated().sorted { $0.element.buildPosition < $1.element.buildPosition }.map(\.offset).filter { !world.isReenteredFill(from: declaration, edgeIndex: $0) }
		}
		var isWalked = [Bool](repeating: false, count: world.variantCount)
		var stack = [(variant: world.rootVariant, edgeIndices: edgeIndices(of: world.rootVariant), next: 0)]
		isWalked[Int(world.rootVariant)] = true
		while let top = stack.last, top.variant != variant {
			guard top.next < top.edgeIndices.count else {
				stack.removeLast()
				continue
			}
			stack[stack.count - 1].next += 1
			let calls = world.calls(of: top.variant)
			let callee = calls[calls.startIndex + top.edgeIndices[top.next]]
			guard !isWalked[Int(callee)] else { continue }
			isWalked[Int(callee)] = true
			stack.append((variant: callee, edgeIndices: edgeIndices(of: callee), next: 0))
		}
		return stack.dropLast().map(\.variant)
	}

	/// Whether the tree beneath `fillNode`, a fill's node, holds a seam call.
	static func holdsSeamCall(beneath fillNode: DeclarationID, in world: TypeFactsGraph) -> Bool {
		var pending = Array(world.edges(from: fillNode))
		var visited = Set(pending)
		while let declaration = pending.popLast() {
			guard world.scope(of: declaration).seamCall == nil else { return true }
			for target in world.edges(from: declaration) where visited.insert(target).inserted {
				pending.append(target)
			}
		}
		return false
	}

	/// The records of `call`, a node of `world` that calls a seam and fills a place of it, whose variant is `variant`.
	/// - Parameters:
	///   - seamTree: What `world`'s root, where it is a seam, is handed, whose holes the places of the call's fills are: the
	///     fills then take the structs of their levels (`FillInnerScopes.of(call:in:seamTree:)`); `nil` for any other root.
	///   - reservedNames: The names the seam binds for its builders, where `world`'s root is a seam
	///     (`RootScopeInfo.SeamTree.namesBoundForBuilders`), which no function of the call takes: none for a root's call.
	///   - enclosing: What the filled calls whose fills hold the call declare, which it names rather than declares again,
	///     and whose names no function of the call takes: nothing for a call no fill holds.
	/// - Throws: The refusal of a call whose records node records do not make, such as one whose inner scope levels they
	///   do not make.
	///   - callerSources: The sources of `world`'s fills' caller reads (`FillCallerSources`), which every filled call of the
	///     world reads, so the world makes them once.
	///   - seamCallRoutes: The structs `seamTree`'s calls pass their builders up in (`SeamCallRoutes`), made the first time a
	///     call passes one up and read by each after it.
	///   - findingRoutes: What the world's answers of fill findings read of its routes, made by the first filled call that
	///     asks and read by every one after it (`FillFindingsFromFacts.Routes`).
	///   - fillReferences: What the walks of the fills of calls made before found for the calls inside them
	///     (`FillReferencesMemo`), which the call reads of its own, and adds what the walk of its own fills finds to.
	static func of(call: DeclarationID, variant: VariantID, in world: TypeFactsGraph, seamTree: DependencyTreeGenerator.RootScopeInfo.SeamTree?, reservedNames: [String], enclosing: EnclosingFilledCalls, callerSources: FillCallerSources, seamCallRoutes: inout SeamCallRoutes?, findingRoutes: inout FillFindingsFromFacts.Routes?, fillReferences: inout FillReferencesMemo) throws(NodeRecordRefusal) -> FilledCallRecords {
		GenerationWork.record(1, by: .makingRecordsOfAFilledCall)
		let innerScopes = try FillInnerScopes.of(call: call, in: world, seamTree: seamTree, enclosing: enclosing)
		// Found once, with placeholder names, for both the fills' facts and the dispatchers' records: those the world's store
		// made once for the call's record where the call hands no enum a level's scope or struct and no enclosing call declares
		// a function the call names, which the store's leave out alike, so the fills' findings, their re-entry hidings and the
		// records of every world that reaches the call read one set.
		let madeDispatchers = innerScopes.enums.isEmpty && enclosing.functionNameByKey.isEmpty ? world.callDispatchers(ofCall: call) : nil
		let unnamedDispatchers = madeDispatchers ?? FillDispatchers.unnamed(of: call, in: world, innerScopes: innerScopes, enclosing: enclosing)
		let allFacts = try FillFacts.of(call: call, in: world, levelsOfCallingTree: innerScopes.levelsOfCallingTree, enclosing: enclosing, madeDispatchers: unnamedDispatchers).facts()
		guard !FillFindingFacts.refuses(allFacts, call: call, in: world, routes: &findingRoutes) else { throw .fillFinding }
		// In a seam's own tree, a case whose places both of the inner seam's root enums reach, and whose fill's tree builds a
		// place or passes one up, is reported (`placeInsideFillOfCaseOfBothRootEnums`), which the world answers where it
		// holds no cycle (`FillFindingsFromFacts.reportedInPlaceOfTree(in:callerModule:declaredTypeNames:)`).
		guard innerScopes.levelsOfCallingTree == nil || !allFacts.contains(where: { $0.placesComeFromBothRootEnums && callerSources.holdsPlace(beneath: $0.declaration) }) else { throw .fillFinding }
		// A fill whose tree calls the call's seam again beneath a declaration of a label the fill reads where it is declared
		// keeps the tree.
		let reenteringCalls = Self.reenteringCalls(in: world, memo: &fillReferences)
		guard !allFacts.contains(where: { callsItsSeamAgainBeneathDeclaration(of: labelsReadFromWhereDeclared(by: $0), inTreeOf: $0.declaration, call: call, in: world, reenteringCalls: reenteringCalls) }) else { throw .fillHoldsCall }
		// What the root dispatcher hands each parameter of the caller's scope a fill takes: the first fill that reads it bound.
		var callerArguments = [Property: ArgumentSource]()
		// A caller's value a fill reads that the caller builds after the call, which the tree's sibling order builds before
		// it, or that no declaration above the call answers (`FillCallerSources.readsAnsweredAboveRoot`), is unavailable to the
		// fill: a label its tree receives only if available in every form is passed `nil`, as the tree passes it, and any
		// other keeps the tree.
		let readsAnsweredAboveRoot = allFacts.map { callerSources.readsAnsweredAboveRoot(facts: $0, call: call, variant: variant) }
		for (facts, answeredAboveRoot) in zip(allFacts, readsAnsweredAboveRoot) {
			for (read, isAnsweredAboveRoot) in zip(facts.callerReads, answeredAboveRoot) where isAnsweredAboveRoot {
				let forms = receivedForms(ofLabel: read.label, beneath: facts.declaration, in: world)
				guard !forms.isEmpty, forms.allSatisfy(\.isOnlyIfAvailable) else { throw .fill }
			}
		}
		for (facts, answeredAboveRoot) in zip(allFacts, readsAnsweredAboveRoot) {
			let declarations = callerSources.declarations(facts: facts, call: call, variant: variant)
			let sources = callerSources.of(facts: facts, call: call, variant: variant)
			for (read, (declared, (parameter, (source, isAnsweredAboveRoot)))) in zip(facts.callerReads, zip(declarations, zip(facts.parametersTakenOfCallerReads, zip(sources, answeredAboveRoot)))) {
				// A form of the label the fill's tree receives only if available that the caller's declaration does not provide is
				// unavailable to it; a label every form of which is unavailable is passed `nil`, unless another fill finds it.
				let isAvailable = !isAnsweredAboveRoot && source != .nil && receivedForms(ofLabel: read.label, beneath: facts.declaration, in: world).contains { form in
					// An optional declaration stands for the value it may hold, as a forwarded optional does.
					!form.isOnlyIfAvailable || declared.map { CycleParameter.forms(providedBy: $0).union(CycleParameter.forms(providedBy: $0.asUnwrappedProperty)).contains(form.property.asUnwrappedProperty) } ?? false
				}
				if isAvailable {
					callerArguments[parameter] = source
				} else if callerArguments[parameter] == nil {
					callerArguments[parameter] = .nil
				}
			}
		}
		// What the root dispatcher hands a fill's parameter that takes a `@Sendable` memo: the caller's declaration of the
		// `SendableLazilyInstantiated` itself, or one made of the caller's value, as the tree hands it
		// (`ScopeGenerator.FillCallerReads.memoArgumentByMemo`).
		var callerMemoArguments = [Property: ArgumentSource]()
		for facts in allFacts {
			for parameter in facts.memberParameters where parameter.bindsMemo && parameter.deferral == .deferred(isSendable: true) && callerMemoArguments[parameter.memoProperty] == nil {
				callerMemoArguments[parameter.memoProperty] = callerSources.argument(reading: parameter.memoProperty, call: call, variant: variant)
			}
		}
		let fillParameters = allFacts.map { (fillKey: $0.key, parameters: $0.memberParameters) }
		// The names are claimed from the dispatchers' stems, which do not depend on names; the dispatchers are then named,
		// each other and their fills, as the call names them.
		let unnamedLevels = FillDispatchers.of(call: call, in: world, fillParameters: fillParameters, innerScopes: innerScopes, enclosing: enclosing, madeDispatchers: unnamedDispatchers)
		// The keys the call names, its fills' and its dispatchers' and their cases'. A dispatcher whose case leads to a function
		// an enclosing call declares in its body, rather than at the root's top, is declared where the call is, in reach of it
		// (`FillEmissionDecisions.of(fills:dispatchers:callerArguments:callerMemoArguments:references:enclosingKeysDeclaredInPlace:)`),
		// and so is the enclosing call's fill that holds the call (`holdsCallNamingInPlaceFunctions`).
		let keysNamed = allFacts.map(\.key) + unnamedLevels.dispatchers.flatMap { [$0.key] + $0.dispatcher.cases.compactMap(\.target?.key) }
		let names = FillNames(
			reserving: reservedNames + enclosing.names,
			fills: allFacts.map { FillNames.Fill(caseKey: ScopeGenerator.fillCaseKey(of: $0.hole), functionNameStem: $0.functionNameStem, labelsReadOrDeclared: $0.labelsReadOrDeclared) },
			dispatchers: unnamedLevels.dispatchers.map { FillNames.Dispatcher(key: $0.key, functionNameStem: $0.dispatcher.functionNameStem) },
		)
		let levels = unnamedLevels.named(by: names, enclosing: enclosing) ?? FillDispatchers.of(call: call, in: world, fillParameters: fillParameters, innerScopes: innerScopes, enclosing: enclosing, names: names)
		// In every world, what the calls inside the call's fills refer to of its fills and dispatchers from a `@Sendable`
		// function, which makes each `@Sendable`, as the tree's `sendableFills(of:referencedFromSendableFunctions:)` does
		// (a plain function a `@Sendable` one captures is made `@Sendable` for it, along a chain of fills). Only the call's
		// attributes read it: which fills a case holds in place is decided as before. A call inside a fill checks what it names
		// against the attributes this decides (`EnclosingFilledCalls.sendableKeys`), so where this finds less than it names,
		// that call keeps the tree. Only a call whose fills build a place can be re-entered with the structs of its levels, or
		// hold a call that re-enters an enclosing call by a fill it passes. Which of the call's functions a call inside names
		// does not follow which values of a fill's case it reads, so no fill's payload labels are handed, and with no calling
		// tree's levels read, nothing is refused.
		let referencesFromSendableFunctions: FillReferences
		let worldHoldsReenteringCall = !reenteringCalls.isEmpty
		if allFacts.contains(where: { callerSources.holdsPlace(beneath: $0.declaration) || worldHoldsReenteringCall && Self.holdsReenteringCall(beneath: $0.declaration, in: world) }) {
			let references: FillReferences
			do {
				references = try FillReferences.of(
					call: call,
					fills: allFacts.map { (key: $0.key, node: $0.declaration, payloadLabels: []) },
					dispatchers: levels.dispatchers.map(\.dispatcher),
					enclosingKeys: Set(enclosing.functionNameByKey.keys),
					in: world,
					memo: &fillReferences,
				)
			} catch where seamTree == nil {
				// A root's world lays the call out as before, without these references, where a call inside reads what they
				// cannot follow: a call inside that names a function then keeps the tree (`.fillHoldsCall` below).
				references = FillReferences()
			}
			referencesFromSendableFunctions = FillReferences(referencesByFillKey: references.referencesByFillKey, referencedFromSendableFunctions: references.referencedFromSendableFunctions)
		} else {
			referencesFromSendableFunctions = FillReferences()
		}
		let labelsHiddenByReenteringCalls = Set(allFacts.flatMap(\.deferredLabelsHiddenByReenteringCalls))
		// A fill whose tree closes a cycle on a place of a fill enclosing the call is declared where its call is, in reach of
		// that place's function (`fillsClosingOnPlacesOfEnclosingFills(of:variant:pathToCall:in:)`), whatever else is kept.
		let fillsClosingOnPlacesOfEnclosingFills = enclosing.functionNameByKey.isEmpty ? [] : Self.fillsClosingOnPlacesOfEnclosingFills(of: call, variant: variant, pathToCall: Self.pathOfFirstWalk(to: variant, in: world), in: world)
		func madeDecisions(keepingInPlace keptInPlace: Set<DeclarationID>) -> FillEmissionDecisions {
			FillEmissionDecisions.of(
				fills: allFacts.map { facts in
					var fill = FillEmissionDecisions.Fill(
						key: facts.key,
						hole: facts.hole,
						carrierUse: facts.carrierUse,
						takesPayloadFields: facts.takesPayloadFields,
						labelsReadOrDeclared: Set(facts.labelsReadOrDeclared),
						boundLabels: Set(facts.boundLabels),
						parameters: facts.memberParameters,
						innerScopeParameters: facts.innerScopeParameters,
						declaresFunction: facts.declaresFunction,
						readLabels: facts.labelsReceived,
						holdsPlace: callerSources.holdsPlace(beneath: facts.declaration),
						holdsCallNamingInPlaceFunctions: keptInPlace.contains(facts.declaration) || fillsClosingOnPlacesOfEnclosingFills.contains(facts.declaration),
					)
					fill.readsCallersFormOfHandedLabel = facts.readsCallersFormOfHandedLabel
					return fill
				},
				dispatchers: levels.dispatchers,
				callerArguments: callerArguments,
				callerMemoArguments: callerMemoArguments,
				references: referencesFromSendableFunctions,
				enclosingKeysDeclaredInPlace: enclosing.keysDeclaredInPlace,
				labelsHiddenByReenteringCalls: labelsHiddenByReenteringCalls,
			)
		}
		// A fill the root would declare at its top, itself or in a dispatcher it declares there, that holds a call re-entering
		// this call's levels, or an enclosing call's, is declared where its call is wherever this call or one enclosing it
		// declares a function in its body, which the call inside may name and the root's top cannot reach, as the tree's
		// root keeps such a fill in place (`RootFunctionHoisting`).
		var decisions = madeDecisions(keepingInPlace: [])
		let ownKeys = Set(allFacts.map(\.key) + levels.dispatchers.map(\.key))
		let declaresInPlace = !enclosing.keysDeclaredInPlace.isEmpty || !ownKeys.subtracting(decisions.rootFunctionFillKeys).subtracting(decisions.rootFunctionDispatcherKeys).isEmpty
		let hoistedFillsHoldingReenteringCalls = declaresInPlace ? Set(allFacts.filter { (decisions.rootFunctionFillKeys.contains($0.key) || decisions.inlinedFillKeys.contains($0.key)) && Self.holdsReenteringCall(beneath: $0.declaration, in: world) }.map(\.declaration)) : []
		// A fill the root would declare once that a dispatcher of the call leads to, and that is not `@Sendable`, is kept in
		// place by the root with each function that calls it, where a `@Sendable` function calls one (`RootFunctionHoisting`):
		// for a call inside a fill, that place is after the body of the fill holding the call, outside a `@Sendable` function
		// between the two, which would then capture it. So where the call is spelled inside such a function, the fill is
		// declared where the call is spelled, inside that function, with each dispatcher leading to it, as 2.4.5 declares
		// them. The keys are those the call's dispatchers reach; the call's route is read only where one is such a fill.
		let plainFillKeysOfDispatchers = FillEmissionDecisions.keysReached(from: levels.dispatchers)
			.intersection(decisions.rootFunctionFillKeys)
			.subtracting(decisions.sendableKeys)
		let fillsKeptAtSpellingInsideSendableFunction = !plainFillKeysOfDispatchers.isEmpty && Self.isSpelledInSendableFunctionBeneathEnclosingFill(call, in: world)
			? Set(allFacts.filter { plainFillKeysOfDispatchers.contains($0.key) }.map(\.declaration))
			: []
		if !hoistedFillsHoldingReenteringCalls.isEmpty || !fillsKeptAtSpellingInsideSendableFunction.isEmpty {
			decisions = madeDecisions(keepingInPlace: hoistedFillsHoldingReenteringCalls.union(fillsKeptAtSpellingInsideSendableFunction))
		}
		// Where neither does, the root may still keep the call's dispatchers where the call is, where another call of the seam
		// declares functions of the same names apart, which only the root sees: such a fill's shared body names them, so it
		// is declared at the root's top only where they are (`filledSeamCallRecord`).
		let fillKeysHoldingReenteringCalls = worldHoldsReenteringCall ? Set(allFacts.filter { decisions.rootFunctionFillKeys.contains($0.key) && Self.holdsReenteringCall(beneath: $0.declaration, in: world) }.map(\.key)) : []
		// A call some route builds inside a `@Sendable` function calls its dispatchers there. Each one the root declares once
		// at its top, outside that function (`RootFunctionHoisting`), is `@Sendable`, since a `@Sendable` function calls no
		// other local function, and so is each such dispatcher their cases lead to. A fill the root declares once calls its
		// shared body, which is `@Sendable` as the fill's own place makes it, as the tree's is: the root marks the fill
		// `@Sendable` where a `@Sendable` function calls it, and keeps both in place where the body cannot be declared once.
		// A dispatcher or fill the call declares where it is spelled is inside that function, and stays plain.
		let keysInsideSendableFunction = world.isBuiltInsideSendableFunction(call)
			? FillEmissionDecisions.keysReached(from: levels.dispatchers)
			.subtracting(decisions.inlinedFillKeys)
			.intersection(decisions.rootFunctionDispatcherKeys)
			: []
		// The variant each case's fill is laid out as. A fill node is one declaration for every case of the call that fills
		// it, and its variants are told apart by what answers its reads, not by the case: two cases can reach one variant
		// while their functions take a label of the caller's in other forms (one a wrapper a route's level binds, the other
		// the value). Each case is laid out as the first variant, in edge order, that it reaches where every case reaching
		// that variant's fill node takes each label of the caller's reads it takes in the form it does; a case may take a label
		// another leaves to the fill's own receive (one inside a scope that forwards it, one outside), since each case's fill
		// takes the parameters of its own facts. A variant whose declaration answers the label inside the call reads it in that
		// declaration's form, so a case is laid out from such a variant where one serves it. Where every variant the case
		// reaches is reached by a case that takes the label in another form, the label is the caller's, which each case's
		// fill reads in the form its own function takes, and the case is laid out as the first variant it reaches. The cases
		// are compared by the fill node they reach, never by the variant: which variants a call's edges reach follows how many
		// of its places get a fill of their own, which a run can decide otherwise for the same graph.
		let edges = world.edges(from: call)
		var calleesByCaseKey = [String: [VariantID]]()
		var caseKeysByFillNode = [DeclarationID: Set<String>]()
		for (offset, callee) in world.calls(of: variant).enumerated() {
			guard let caseKey = FillCallerSources.caseKey(ofFillEdge: edges.startIndex + offset, of: call, in: world) else { continue }
			calleesByCaseKey[caseKey, default: []].append(callee)
			caseKeysByFillNode[world.declaration(of: callee), default: []].insert(caseKey)
		}
		let callerReadParametersByCaseKey = Dictionary(allFacts.map { (ScopeGenerator.fillCaseKey(of: $0.hole), $0.parametersTakenOfCallerReads) }, uniquingKeysWith: { first, _ in first })
		var fillVariantsByCaseKey = [String: VariantID]()
		for (caseKey, callees) in calleesByCaseKey {
			let typeByLabel = Dictionary((callerReadParametersByCaseKey[caseKey] ?? []).map { ($0.label, $0.typeDescription) }, uniquingKeysWith: { first, _ in first })
			let servingVariant = callees.first { callee in
				caseKeysByFillNode[world.declaration(of: callee), default: []].allSatisfy { otherCaseKey in
					(callerReadParametersByCaseKey[otherCaseKey] ?? []).allSatisfy { parameter in typeByLabel[parameter.label].map { $0 == parameter.typeDescription } ?? true }
				}
			}
			// A fill the root declares once calls a shared body laid out as its variant, where a seam call inside the fill's tree
			// reads the caller's label as the variant answers it: a case laid out as a variant another case reaches with the
			// label in another form would hand that call a form its own function does not take (graph fuzzer seed 1209), so
			// node records leave the call to the tree.
			let isDeclaredOnce = allFacts.contains { ScopeGenerator.fillCaseKey(of: $0.hole) == caseKey && decisions.rootFunctionFillKeys.contains($0.key) }
			guard servingVariant != nil || !isDeclaredOnce || !callees.contains(where: { Self.holdsSeamCall(beneath: world.declaration(of: $0), in: world) }) else { throw .fillHoldsCall }
			fillVariantsByCaseKey[caseKey] = servingVariant ?? callees.first
		}
		// The structs the seam's tree binds outside a fill that a call beneath it passes a member of up, which the fill captures.
		func structsBoundOutside(_ fill: DeclarationID) -> [Property] {
			guard let seamTree, let routes = callerSources.callRoutesThroughFills[fill], let seamHoles = innerScopes.levelsOfCallingTree?.seamHoles else { return [] }
			return SeamCallRoutes.structsBoundOutside(by: routes, seamTree: seamTree, seamHoles: seamHoles)
		}
		var fills = [Fill]()
		var seenCaseKeys = Set<String>()
		for facts in allFacts {
			let caseKey = ScopeGenerator.fillCaseKey(of: facts.hole)
			guard seenCaseKeys.insert(caseKey).inserted,
			      let functionName = names.functionName(ofFill: caseKey),
			      let scopeParameterName = names.scopeParameterName(ofFill: caseKey)
			else { continue }
			fills.append(Fill(
				facts: facts,
				// A seam's call has no override closure.
				signature: signature(of: facts, isSendable: decisions.sendableKeys.contains(facts.key) || keysInsideSendableFunction.contains(facts.key), isCalledByOverrideClosure: false),
				functionName: functionName,
				scopeParameterName: scopeParameterName,
				callerDeclarations: callerSources.visibleDeclarations(facts: facts, call: call, variant: variant) + structsBoundOutside(facts.declaration),
				callerDeclarationNamesApart: callerSources.rootBindingNamesApart(facts: facts, call: call, variant: variant),
				variant: fillVariantsByCaseKey[caseKey],
			))
		}
		// The fills are declared in the order the call's body builds them, as the tree declared the fills of a call in its
		// ordered children: a fill whose place takes a sibling's value follows that sibling's fill. A case keeps the first
		// position among its own edges, so two cases whose fills share a node are each declared where their own edge falls.
		let edgeFacts = world.edgeFacts(from: call)
		var buildPositionByCaseKey = [String: Int]()
		for edge in edges.indices {
			guard let caseKey = FillCallerSources.caseKey(ofFillEdge: edge, of: call, in: world) else { continue }
			let position = Int(edgeFacts[edge].buildPosition)
			buildPositionByCaseKey[caseKey] = min(buildPositionByCaseKey[caseKey] ?? position, position)
		}
		fills = fills.enumerated().sorted { first, second in
			let firstPosition = buildPositionByCaseKey[ScopeGenerator.fillCaseKey(of: first.element.facts.hole)] ?? first.offset
			let secondPosition = buildPositionByCaseKey[ScopeGenerator.fillCaseKey(of: second.element.facts.hole)] ?? second.offset
			return firstPosition == secondPosition ? first.offset < second.offset : firstPosition < secondPosition
		}.map(\.element)
		let dispatchers = levels.dispatchers.map { DispatcherRecord(dispatcher: $0.dispatcher, parameters: $0.parameters, isSendable: decisions.sendableKeys.contains($0.key) || keysInsideSendableFunction.contains($0.key)) }
		// A call that names a function an enclosing call declares and passes a place up keeps the tree where it is reached on
		// several routes: the tree builds it once beneath each enclosing call, whose levels may differ, while records decide
		// its levels once, from its shortest path (`FillInnerScopes.of(call:in:seamTree:enclosing:)`). A level function the call reuses takes this call's structs of its levels
		// (`reusedTargetReads(of:)`). A call that passes a fill an enclosing call declares re-enters that call's levels, and
		// may name any of its functions. A `@Sendable` call names only functions its enclosing calls made `@Sendable`
		// (`EnclosingFilledCalls.sendableKeys`), as a `@Sendable` function captures only `@Sendable` ones: each its fills, its
		// dispatchers' cases or its closures' roots name, and each fill it passes by name.
		let reentersEnclosingCall = world.scope(of: call).holeArguments.contains { argument in
			switch argument {
			case let .fill(hole, _, _):
				enclosing.declares(ScopeGenerator.fillKey(of: hole))
			case .passUp:
				false
			}
		}
		let keysNamedOfEnclosing = reentersEnclosingCall ? Set(enclosing.functionNameByKey.keys) : Set(keysNamed).filter(enclosing.declares)
		let callIsSendable = world.isBuiltInsideSendableFunction(call) || dispatchers.contains(where: \.isSendable) || fills.contains(where: \.signature.isSendable)
		let passesUpAPlace = world.scope(of: call).holeArguments.contains { argument in
			switch argument {
			case .passUp:
				true
			case .fill:
				false
			}
		}
		guard keysNamedOfEnclosing.isEmpty || !passesUpAPlace || (callerSources.variantsByDeclaration[call]?.count ?? 0) <= 1 else { throw .fillHoldsCall }
		var namedEnclosingKeys = Set(keysNamed + levels.builtClosures.map(\.rootDispatcherKey)).filter(enclosing.declares)
		for case let .fill(hole, _, _) in world.scope(of: call).holeArguments where enclosing.declares(ScopeGenerator.fillKey(of: hole)) {
			namedEnclosingKeys.insert(ScopeGenerator.fillKey(of: hole))
		}
		// Where the call is spelled outside every `@Sendable` function, only its own `@Sendable` functions capture what they
		// name: the enclosing keys its `@Sendable` dispatchers and fills reach along the dispatchers' cases, and each fill it
		// passes a `@Sendable` builder by name. A plain function of its names a plain enclosing function (graph fuzzer seed 794).
		let isSpelledInsideSendableFunction = world.isBuiltInsideSendableFunction(call) || isBeneathFunctionACycleMakesSendable(call, in: world)
		var keysReachedFromSendableFunctions = Set(dispatchers.filter(\.isSendable).map(\.key) + fills.filter(\.signature.isSendable).map(\.facts.key))
		if !isSpelledInsideSendableFunction {
			let targetKeysByKey = Dictionary(levels.dispatchers.map { ($0.key, $0.dispatcher.cases.compactMap(\.target?.key)) }, uniquingKeysWith: { first, _ in first })
			var pendingKeys = Array(keysReachedFromSendableFunctions)
			while let key = pendingKeys.popLast() {
				for target in targetKeysByKey[key] ?? [] where keysReachedFromSendableFunctions.insert(target).inserted {
					pendingKeys.append(target)
				}
			}
			for case let .fill(hole, _, _) in world.scope(of: call).holeArguments where hole.isSendable {
				keysReachedFromSendableFunctions.insert(ScopeGenerator.fillKey(of: hole))
			}
		}
		let keysNamedFromSendableFunctions = isSpelledInsideSendableFunction ? namedEnclosingKeys : namedEnclosingKeys.intersection(keysReachedFromSendableFunctions)
		// A plain function an enclosing call declares is named from the `@Sendable` function the call is spelled in where that
		// function encloses the enclosing calls too: where the enclosing call declares it in its body, or where the outermost
		// enclosing call is itself built inside a `@Sendable` function, whose body holds every function the calls declare. No
		// `@Sendable` function lies between them, so none captures it, as 2.4.6 names it there. The routes are read only where
		// the call names a plain enclosing function.
		guard keysNamedFromSendableFunctions.isSubset(of: enclosing.sendableKeys) || !callIsSendable && !isSpelledInsideSendableFunction
			|| isSpelledInsideSendableFunction
			&& (keysNamedFromSendableFunctions.subtracting(enclosing.sendableKeys).isSubset(of: enclosing.keysDeclaredInPlace) || EnclosingFilledCalls.calls(enclosing: call, in: world).first.map(world.isBuiltInsideSendableFunction) == true)
			&& !Self.holdsSendableFunctionBetweenEnclosingCalls(and: call, in: world, sendableKeys: enclosing.sendableKeys)
			|| isSpelledInsideSendableFunction && !Self.holdsSendableFunctionBelowEnclosingCallOnSomeRoute(to: call, in: world, sendableKeys: enclosing.sendableKeys)
		else { throw .fillHoldsCall }
		let dispatcherByKey = Dictionary(dispatchers.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
		var closureArguments = [ClosureArgumentEntry]()
		var builtClosures = [BuiltClosure]()
		var carriedStructNames = [[String]]()
		var spelledClosureArguments = [String]()
		var closureDispatcherNames = [String]()
		let closuresByLabel = Dictionary(levels.builtClosures.map { ($0.label, $0) }, uniquingKeysWith: { first, _ in first })
		// In the order of the called seam's builders: a closure for each builder the call fills; for each it fills no place of
		// that a seam's tree passes up, the member of the struct it passes, as the tree's call does (`SeamCallRoutes`); and for
		// each other whose places are only if available, the levels built from a builder that returns `nil` (`LevelsWithoutScope`).
		let calledBuilders = world.scope(of: call).calledBuilders
		let dispatcherNames = Dictionary(names.dispatchers.map { ($0.key, $0.functionName) }, uniquingKeysWith: { first, _ in first })
		for builder in calledBuilders?.builders ?? [] {
			if let closure = closuresByLabel[builder.generatedOnlyArgumentLabel] {
				carriedStructNames.append(closure.carriedStructBindings)
				closureArguments.append(ClosureArgumentEntry(label: closure.label, value: .built(BuiltClosureID(builtClosures.count))))
				let builtClosure = BuiltClosure(
					rootDispatcherKey: closure.rootDispatcherKey,
					dispatchers: closure.dispatcherKeys.compactMap { dispatcherByKey[$0] },
					fillChildIndices: closure.fillKeys.compactMap { key in fills.firstIndex { $0.facts.key == key } },
					carriedStructs: closure.carriedStructs,
				)
				builtClosures.append(builtClosure)
				let dispatcherName = dispatcherNames[closure.rootDispatcherKey] ?? enclosing.functionNameByKey[closure.rootDispatcherKey] ?? ""
				closureDispatcherNames.append(dispatcherName)
				spelledClosureArguments.append(builtClosure.spelled(dispatcherName: dispatcherName, structNames: closure.carriedStructBindings))
			} else if let passedUp = passedUp(by: call, to: builder, in: world, seamTree: seamTree, routes: &seamCallRoutes) {
				closureArguments.append(ClosureArgumentEntry(label: builder.generatedOnlyArgumentLabel, value: .passedOn(passedUp.read)))
				spelledClosureArguments.append(passedUp.read.member.spelled(on: passedUp.structName, caseName: passedUp.read.caseName))
			} else if let calledBuilders, builder.enumKey.holeType.builtType.isOptional {
				closureArguments.append(ClosureArgumentEntry(label: builder.generatedOnlyArgumentLabel, value: .passingNil(builder.enumKey)))
				spelledClosureArguments.append(ScopeGenerator.LevelsWithoutScope.passingNil(toLevelOf: builder.enumKey, scopeEnums: calledBuilders.scopeEnums).value)
			}
		}
		var fillNameByKey = [String: String]()
		for case let .fill(hole, _, _) in world.scope(of: call).holeArguments where !enclosing.declares(ScopeGenerator.fillKey(of: hole)) {
			fillNameByKey[ScopeGenerator.fillKey(of: hole)] = names.functionName(ofFill: ScopeGenerator.fillCaseKey(of: hole))
		}
		var records = FilledCallRecords(
			call: call,
			fills: fills,
			dispatchers: dispatchers,
			dispatcherNames: dispatcherNames,
			fillNameByKey: fillNameByKey,
			decisions: decisions,
			fields: FilledCallFields(callerArguments: callerArguments, callerMemoArguments: callerMemoArguments, labelsHiddenByReenteringCalls: labelsHiddenByReenteringCalls),
			closureArguments: closureArguments,
			builtClosures: builtClosures,
			carriedStructNames: carriedStructNames,
			spelledClosureArguments: spelledClosureArguments,
			closureDispatcherNames: closureDispatcherNames,
			fillKeysHoldingReenteringCalls: fillKeysHoldingReenteringCalls,
		)
		// A fill of the node of an enclosing call's fill, which reads nothing from above but its own label, calls that fill's
		// function where its own call places no tree of it, the two take nothing and return one type, and a plain function can
		// call it (`filledSeamCallRecord`), where no call of the seam outside every fill declares the fill's function
		// (`NodeRecords.closesOnFill`): the enclosing function builds what its own tree would, as 2.4.5's fills of both call
		// one shared body.
		if !enclosing.fillFunctionsTakingNoParameterByNode.isEmpty, !NodeRecords.seamsCalledOutsideFills(in: world).contains(world.scope(of: call).instantiable.concreteInstantiable) {
			for fill in fills where fill.signature.takesNoParameter && !fill.signature.isSendable && !decisions.inlinedFillKeys.contains(fill.facts.key) && NodeRecords.readsOnlyItsOwnLabel(fill.facts.declaration, in: world) {
				if let closedOn = enclosing.fillFunctionsTakingNoParameterByNode[fill.facts.declaration], closedOn.returnType == fill.signature.returnType {
					records.enclosingFillFunctionByFillKey[fill.facts.key] = closedOn.name
				}
			}
		}
		return records
	}

	/// Whether `call` is spelled inside a `@Sendable` function of a node between the nearest seam call whose fill holds it, along
	/// its first route, and itself: the call itself, built in a `Sendable` wrapper's function, or a node beneath the fill's node
	/// built in one. The fill's own function, `@Sendable` or not, holds what the root keeps after the fill's body. Reads the
	/// route once, so it grows with the route's length.
	private static func isSpelledInSendableFunctionBeneathEnclosingFill(_ call: DeclarationID, in world: TypeFactsGraph) -> Bool {
		let route = world.firstRoute(to: call)
		guard let enclosingCall = route.indices.dropLast().last(where: { NodeRecords.callsSeam(route[$0], in: world) && world.construction(of: route[$0 + 1]) == .fill }) else { return false }
		return route[(enclosingCall + 2)...].contains { NodeRecords.isBuiltInSendableFunction($0, in: world) }
	}

	/// Whether a `@Sendable` function may lie between the outermost seam call whose fills enclose `call`, along its first
	/// route, and `call` itself: a node of the route built in one, a node on a cycle, which a closing call may make
	/// `@Sendable`, a fill of the route among `sendableKeys`, which its call makes `@Sendable`, or a node that another route
	/// reaches, whose functions that route may make `@Sendable`. A parent inside the route is a call re-entering it.
	private static func holdsSendableFunctionBetweenEnclosingCalls(and call: DeclarationID, in world: TypeFactsGraph, sendableKeys: Set<String>) -> Bool {
		let route = world.firstRoute(to: call)
		guard let outermost = route.indices.dropLast().first(where: { NodeRecords.callsSeam(route[$0], in: world) && world.construction(of: route[$0 + 1]) == .fill }) else { return true }
		let segment = Set(route[outermost...])
		for (caller, child) in zip(route[outermost...], route[outermost...].dropFirst()) {
			// A node reached from outside the route, or from its caller through two fills, is reached on another route too, which
			// this walk does not read (graph fuzzer seed 4686: one fill node beneath a plain place and a `@Sendable` one).
			let parents = world.parents(of: child)
			guard parents.allSatisfy({ segment.contains($0.parent) }), parents.count(where: { $0.parent == caller }) == 1, !world.isOnCycle(child), !NodeRecords.isBuiltInSendableFunction(child, in: world) else { return true }
			guard world.construction(of: child) == .fill else { continue }
			let holeArguments = world.scope(of: caller).holeArguments
			let edges = world.edges(from: caller)
			for index in world.fillIndices(ofEdgesIn: edges.indices) where edges[Int(world.fill(index).edge)] == child {
				// The world makes a fill of each `.fill` among the call's `holeArguments`, recording its index there as
				// `holeIndex` (`TypeFactsGraph`), so the subscript cannot trap.
				guard case let .fill(hole, _, _) = holeArguments[Int(world.fill(index).holeIndex)], !hole.isSendable, !sendableKeys.contains(ScopeGenerator.fillKey(of: hole)) else { return true }
			}
		}
		return false
	}

	/// Whether a `@Sendable` function may lie, on some route to `call`, between `call` and the seam call whose fill holds it
	/// there. Each route is climbed from `call` to its one enclosing call: a node on a cycle, a node built in a `@Sendable`
	/// function of its own, a fill of the call that is `@Sendable` or among `sendableKeys`, a route that meets no such call or
	/// a fill above it, and an enclosing call that fills other places than the one its first route meets (whose functions
	/// `call` names) each may. Where none does on any route, `call` is spelled on each route in the function its enclosing
	/// call is spelled in, so it names that call's plain functions as the call itself does, `@Sendable` or not: a seam built
	/// plainly and again in a `Sendable` wrapper's function, whose fill builds the seam again (graph fuzzer seed 9617026).
	/// Each node above `call` and beneath its enclosing calls is visited once.
	private static func holdsSendableFunctionBelowEnclosingCallOnSomeRoute(to call: DeclarationID, in world: TypeFactsGraph, sendableKeys: Set<String>) -> Bool {
		func filledKeys(of enclosingCall: DeclarationID) -> Set<String> {
			var keys = Set<String>()
			for case let .fill(hole, _, _) in world.scope(of: enclosingCall).holeArguments {
				keys.insert(ScopeGenerator.fillKey(of: hole))
			}
			return keys
		}
		func isBeneathFill(_ enclosingCall: DeclarationID) -> Bool {
			var pending = [enclosingCall]
			var visited: Set = [enclosingCall]
			while let declaration = pending.popLast() {
				guard world.construction(of: declaration) != .fill else { return true }
				for parent in world.parents(of: declaration) where visited.insert(parent.parent).inserted {
					pending.append(parent.parent)
				}
			}
			return false
		}
		guard let firstEnclosingCall = EnclosingFilledCalls.calls(enclosing: call, in: world).last else { return true }
		let namedKeys = filledKeys(of: firstEnclosingCall)
		var pending = [call]
		var visited: Set = [call]
		while let declaration = pending.popLast() {
			let parents = world.parents(of: declaration)
			guard !parents.isEmpty, !world.isOnCycle(declaration), !NodeRecords.isBuiltInSendableFunction(declaration, in: world) else { return true }
			// A parent already visited is beneath the declaration, a call inside a fill that re-enters it by name.
			for parent in parents.map(\.parent) where !visited.contains(parent) {
				guard world.construction(of: declaration) == .fill, NodeRecords.callsSeam(parent, in: world) else {
					visited.insert(parent)
					pending.append(parent)
					continue
				}
				guard filledKeys(of: parent) == namedKeys, !isBeneathFill(parent) else { return true }
				let holeArguments = world.scope(of: parent).holeArguments
				let edges = world.edges(from: parent)
				for index in world.fillIndices(ofEdgesIn: edges.indices) where edges[Int(world.fill(index).edge)] == declaration {
					// The world makes a fill of each `.fill` among the call's `holeArguments`, recording its index there as
					// `holeIndex` (`TypeFactsGraph`), so the subscript cannot trap.
					guard case let .fill(hole, _, _) = holeArguments[Int(world.fill(index).holeIndex)], !hole.isSendable, !sendableKeys.contains(ScopeGenerator.fillKey(of: hole)) else { return true }
				}
			}
		}
		return false
	}

	/// Whether `call` is built beneath a builder function a cycle makes `@Sendable`: a member of a cycle that a member of a
	/// `Sendable` wrapper's kind closes, whose function the tree declares `@Sendable` for that member to capture. Such a call
	/// names only functions its enclosing calls made `@Sendable`, as a call built inside a `@Sendable` wrapper's function
	/// does. Read only where the call names a plain function of an enclosing call, so each declaration above it, and each
	/// member of a cycle above it, is read once for such a call.
	private static func isBeneathFunctionACycleMakesSendable(_ call: DeclarationID, in world: TypeFactsGraph) -> Bool {
		var pending = [call]
		var visited: Set = [call]
		var cycleMembers = [DeclarationID]()
		while let declaration = pending.popLast() {
			if world.isOnCycle(declaration) {
				cycleMembers.append(declaration)
			}
			for parent in world.parents(of: declaration) where visited.insert(parent.parent).inserted {
				pending.append(parent.parent)
			}
		}
		// The members of the cycles above the call, and each member they reach along members.
		var reached = Set(cycleMembers)
		while let member = cycleMembers.popLast() {
			guard !NodeRecords.isBuiltInSendableFunction(member, in: world) else { return true }
			for target in world.edges(from: member) where world.isOnCycle(target) && reached.insert(target).inserted {
				cycleMembers.append(target)
			}
		}
		return false
	}

	/// The labels `facts`' fill reads from above it that nothing it is handed answers: no field it binds, no parameter it
	/// takes and no read of the caller's scope a parameter hands it. The fill's function reads them where it is declared.
	private static func labelsReadFromWhereDeclared(by facts: FillFacts) -> Set<String> {
		Set(facts.readLabels)
			.subtracting(facts.boundLabels)
			.subtracting(facts.memberParameters.map(\.property.label))
			.subtracting(facts.callerReads.map(\.label))
	}

	/// Whether the tree of `fill`, a fill of `call`, calls `call`'s seam again beneath a declaration of a label in `labels`,
	/// labels the fill's tree reads from above it: the fill, one function, reads the outer declaration where the call
	/// inside sees its own, so the tree, which reads the field the call inside hands it, is kept. Each declaration beneath
	/// the fill is read at most twice, once beneath such a declaration and once not.
	/// - Parameter reenteringCalls: The calls of `world` that re-enter an enclosing call (`reenteringCalls(in:memo:)`): one of
	///   another seam names that call's functions, declared where that call is, so the walk does not go beneath it.
	static func callsItsSeamAgainBeneathDeclaration(of labels: Set<String>, inTreeOf fill: DeclarationID, call: DeclarationID, in world: TypeFactsGraph, reenteringCalls: Set<DeclarationID>) -> Bool {
		guard !labels.isEmpty else { return false }
		let seamType = world.scope(of: call).instantiable.concreteInstantiable
		var pending = [(declaration: fill, isBeneathDeclaration: false)]
		var visited: Set = [[Int32(fill), 0]]
		while let (declaration, isBeneathDeclaration) = pending.popLast() {
			let children = world.edges(from: declaration)
			let declaresLabel = isBeneathDeclaration || children.contains { world.property(of: $0).map { labels.contains($0.label) } ?? false }
			for child in children where visited.insert([Int32(child), declaresLabel ? 1 : 0]).inserted {
				guard !declaresLabel || world.scope(of: child).seamCall == nil || world.scope(of: child).instantiable.concreteInstantiable != seamType else { return true }
				// A call of another seam that re-enters an enclosing call names that call's functions, laid out where it is
				// declared, so the seam calls of its fills are not laid out again here.
				if !reenteringCalls.contains(child) || world.scope(of: child).instantiable.concreteInstantiable == seamType {
					pending.append((child, declaresLabel))
				}
			}
		}
		return false
	}

	/// The read of the struct `call`, a call in the tree of the seam `seamTree` describes, passes `builder` up in, from
	/// `routes`, made here the first time a call asks: `nil` for a call of a tree that is no seam's, which passes nothing up.
	private static func passedUp(by call: DeclarationID, to builder: SeamSignature.Builder, in world: TypeFactsGraph, seamTree: DependencyTreeGenerator.RootScopeInfo.SeamTree?, routes: inout SeamCallRoutes?) -> SeamCallRoutes.PassedUp? {
		guard let seamTree else { return nil }
		let madeRoutes = routes ?? SeamCallRoutes(world: world, seamTree: seamTree)
		routes = madeRoutes
		return madeRoutes.read(passedUpBy: call, at: nil, to: builder)
	}

	/// The forms of `label` the tree beneath `fill` receives from above it, each with whether it is received only if available.
	static func receivedForms(ofLabel label: String, beneath fill: DeclarationID, in world: TypeFactsGraph) -> [(property: Property, isOnlyIfAvailable: Bool)] {
		var forms = [(property: Property, isOnlyIfAvailable: Bool)]()
		var pending = [fill]
		var visited: Set = [fill]
		while let declaration = pending.popLast() {
			for dependency in world.scope(of: declaration).instantiable.dependencies {
				switch dependency.source {
				case let .received(onlyIfAvailable):
					if dependency.property.label == label {
						forms.append((dependency.property, onlyIfAvailable))
					}
				case let .aliased(fulfillingProperty, _, onlyIfAvailable):
					if fulfillingProperty.label == label {
						forms.append((fulfillingProperty, onlyIfAvailable))
					}
				case .instantiated, .forwarded:
					break
				}
			}
			for child in world.edges(from: declaration) where visited.insert(child).inserted {
				pending.append(child)
			}
		}
		return forms
	}

	/// The record of the function of the fill `facts` are of: how it takes and binds its case's values, as the tree writes it
	/// (`ScopeGenerator.generateFillCode`).
	/// - Parameter isCalledByOverrideClosure: Whether an override closure of the call is handed a function over the fill,
	///   which then takes each field of its payload by itself (`PublicMockFilledCallRecords.overrideFillsByLabel`).
	static func signature(of facts: FillFacts, isSendable: Bool, isCalledByOverrideClosure: Bool) -> FillSignature {
		let hole = facts.hole
		let form: FillSignature.Form
		var bound = [FillSignature.BoundValue]()
		if facts.takesPayloadFields {
			form = .wrapperBuilder(parameters: facts.memberParameters, innerScopeLabels: Set(facts.innerScopeParameters.map(\.property.label)))
		} else if isCalledByOverrideClosure {
			form = .payloadFields(parameters: facts.payloadFields + facts.parametersTaken)
		} else {
			let valuesType = hole.valuesType(qualifiedBy: hole.scopeSeamType)
			// A seam's carrier hands the fill the case's values as arguments.
			let takesValuesAsArguments = if case let .nested(_, enumType, _)? = valuesType {
				ReservedName.seamCarrier(ofEnum: enumType) != nil
			} else {
				false
			}
			form = if let carrierUse = facts.carrierUse, takesValuesAsArguments {
				.carrierUse(carrierUse)
			} else if takesValuesAsArguments {
				.caseArguments
			} else {
				.caseValues(valuesType: valuesType)
			}
			if valuesType != nil {
				let boundLabels = Set(facts.bound)
				for (index, field) in (hole.enumPlace?.values ?? hole.fields).enumerated() where boundLabels.contains(field.property.label) {
					bound.append(FillSignature.BoundValue(index: index, field: field, bindsMemo: facts.memoBoundLabels.contains(field.property.label)))
				}
			}
		}
		return FillSignature(
			hole: hole,
			functionNameStem: facts.functionNameStem,
			isSendable: isSendable,
			form: form,
			bound: bound,
			parameters: form.takesCaseValues ? facts.parametersTaken : [],
			labelsReadOrDeclared: Set(facts.labelsReadOrDeclared),
			returnsBoundValue: facts.returnsBoundValue,
		)
	}
}

extension FillSignature.Form {
	/// Whether a fill of the form takes its case's values, then what it takes after them (`FillSignature.parameters`).
	fileprivate var takesCaseValues: Bool {
		switch self {
		case .caseValues, .caseArguments, .carrierUse:
			true
		case .wrapperBuilder, .payloadFields:
			false
		}
	}
}

/// What the filled calls enclosing a call declare, which the call names rather than declares again, as the tree hands a call
/// inside a fill its enclosing calls' fills and dispatchers (`ScopeGeneratorUnderConstruction.callFills`): a call inside a
/// fill that reaches a level an enclosing call reaches passes that call's fill of each place both fill, and calls its
/// dispatcher of each level both reach.
struct EnclosingFilledCalls: Sendable {
	init() {}

	/// The function of each fill and dispatcher an enclosing call declares, by key, the nearest call's where two declare one.
	private(set) var functionNameByKey = [String: String]()
	/// The function of each fill an enclosing call declares that takes no parameter and that no dispatcher's case holds in
	/// place, and the type it returns, by the fill's node, the nearest call's where two declare one
	/// (`FilledCallRecords.fillFunctionsTakingNoParameterByNode`).
	private(set) var fillFunctionsTakingNoParameterByNode = [DeclarationID: (name: String, returnType: TypeDescription)]()
	/// The structs each enclosing dispatcher's level functions take, by the dispatcher's key, where it takes any.
	private(set) var carriedInnerScopesByKey = [String: [ScopeGenerator.FillDispatcher.CarriedInnerScope]]()
	/// The keys of the fills and dispatchers the nearest enclosing call that declares each declares in its body, rather than
	/// as a root function the root declares at its top (`FillEmissionDecisions.rootFunctionFillKeys`, `rootFunctionDispatcherKeys`).
	private(set) var keysDeclaredInPlace = Set<String>()
	/// The keys of the fills and dispatchers the nearest enclosing call that declares each makes `@Sendable`
	/// (`FillEmissionDecisions.sendableKeys`): a call inside a `@Sendable` function names only these of them.
	private(set) var sendableKeys = Set<String>()

	/// The names of the enclosing calls' functions, which no function of the call takes, in name order.
	var names: [String] {
		Set(functionNameByKey.values).sorted()
	}

	/// Whether an enclosing call declares the fill or dispatcher of `key`.
	func declares(_ key: String) -> Bool {
		functionNameByKey[key] != nil
	}

	/// These, beneath a call that declares the fills of `fillNameByKey` and `dispatchers`, which hide an outer call's of
	/// the same key, as the tree's `enclosingFillsOfThisCall` does.
	/// - Parameters:
	///   - rootFunctionKeys: The keys of the fills and dispatchers the call declares as root functions.
	///   - sendableKeys: The keys of the fills and dispatchers the call makes `@Sendable`.
	///   - fillFunctionsTakingNoParameterByNode: The functions of the call's fills that take no parameter, by the fill's node.
	func enclosing(fillNameByKey: [String: String], dispatchers: [ScopeGenerator.FillDispatcher], rootFunctionKeys: Set<String>, sendableKeys: Set<String> = [], fillFunctionsTakingNoParameterByNode: [DeclarationID: (name: String, returnType: TypeDescription)] = [:]) -> EnclosingFilledCalls {
		var enclosing = self
		enclosing.fillFunctionsTakingNoParameterByNode.merge(fillFunctionsTakingNoParameterByNode, uniquingKeysWith: { _, nearest in nearest })
		for key in Array(fillNameByKey.keys) + dispatchers.map(\.key) {
			if rootFunctionKeys.contains(key) {
				enclosing.keysDeclaredInPlace.remove(key)
			} else {
				enclosing.keysDeclaredInPlace.insert(key)
			}
			if sendableKeys.contains(key) {
				enclosing.sendableKeys.insert(key)
			} else {
				enclosing.sendableKeys.remove(key)
			}
		}
		enclosing.functionNameByKey.merge(fillNameByKey, uniquingKeysWith: { _, nearest in nearest })
		for dispatcher in dispatchers {
			enclosing.functionNameByKey[dispatcher.key] = dispatcher.functionName
			if !dispatcher.carriedInnerScopes.isEmpty {
				enclosing.carriedInnerScopesByKey[dispatcher.key] = dispatcher.carriedInnerScopes
			}
		}
		return enclosing
	}

	/// The seam calls whose fills enclose `call` along its first route, outermost first: each node of the route that is a
	/// seam call and builds the next node of the route as one of its fills.
	static func calls(enclosing call: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordRouteFacts) -> [DeclarationID] {
		let route = world.firstRoute(to: call)
		var calls = [DeclarationID]()
		for (caller, child) in zip(route, route.dropFirst()) where NodeRecords.callsSeam(caller, in: world) && world.construction(of: child) == .fill {
			calls.append(caller)
		}
		return calls
	}
}

/// The records of each filled call of one world (`NodeRecordWholeWorldFacts.filledCallRecords(of:)`), each made once: a call's claim
/// (`NodeRecords.filledSeamCallClaim(of:in:filledCalls:)`) and its place (`NodeRecords.filledSeamCallRecord`) both read
/// them, and made for each, every filled call's records were made twice.
struct FilledCallRecordsMemo {
	/// - Parameter seamTree: What the world's root, where it is a seam, is handed (`FilledCallRecords.of(call:variant:in:seamTree:reservedNames:)`);
	///   `nil` for any other root.
	///   - publicMockRootHoles: The holes of the world's root, where it is a public mock whose tree holds places
	///     (`PublicMockFilledCallRecords.of(call:variant:in:mockRootHoles:callerSources:publicMockCalls:)`); `nil` for any other root.
	init(seamTree: DependencyTreeGenerator.RootScopeInfo.SeamTree? = nil, publicMockRootHoles: SeamHoles? = nil) {
		self.seamTree = seamTree
		self.publicMockRootHoles = publicMockRootHoles
	}

	/// A memo of a record made in a world whose declarations built beneath a fill are already found
	/// (`declarationsBuiltBeneathFill(in:)`): the mock worlds' rows each make a memo of their own over the one shared
	/// graph, which finds them once for every row of a round.
	init(isBuiltBeneathFillByDeclaration: [Bool]) {
		seamTree = nil
		publicMockRootHoles = nil
		isBeneathFillByDeclaration = isBuiltBeneathFillByDeclaration
	}

	/// The records of `call`, a filled seam call of `world`, as it is reached as `variant`, made the first time they are asked
	/// for, each after the records of the calls whose fills hold it on the route to `variant`, which it names
	/// (`EnclosingFilledCalls`): a call reached on several routes is spelled on each from that route's records, since its
	/// callers' bindings, `@Sendable` family and enclosing calls may differ between them.
	mutating func records(of call: DeclarationID, variant: VariantID, in world: some NodeRecordWholeWorldFacts & NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordVariantCount & NodeRecordRouteFacts) -> Result<FilledCallRecords, NodeRecordRefusal> {
		if let records = recordsByVariant[variant] {
			return records
		} else {
			let records = enclosing(of: variant, in: world).flatMap { enclosing in
				world.filledCallRecords(of: call, variant: variant, seamTree: seamTree, enclosing: enclosing, callerSources: &callerSources, seamCallRoutes: &seamCallRoutes, findingRoutes: &findingRoutes, fillReferences: &fillReferences)
			}
			store(records, of: variant)
			return records
		}
	}

	/// What the calls whose fills hold `variant`'s call on its route declare (`EnclosingFilledCalls`), from their records as
	/// that route reaches them, or the refusal of the first whose records do not assemble: a call inside a fill of a call
	/// node records leave to the tree is the tree's too. Made once per variant, from what its nearest enclosing call holds
	/// beneath it, so each call adds its own fills and dispatchers to its enclosing call's once, rather than every call
	/// folding every call above it again.
	mutating func enclosing(of variant: VariantID, in world: some NodeRecordWholeWorldFacts & NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordVariantCount & NodeRecordRouteFacts) -> Result<EnclosingFilledCalls, NodeRecordRefusal> {
		if let enclosing = enclosingByVariant[variant] {
			return enclosing
		} else {
			let enclosing: Result<EnclosingFilledCalls, NodeRecordRefusal> = if let enclosingCall = nearestEnclosingCall(of: variant, in: world) {
				// The enclosing call's records are made beneath its own enclosing calls, whose refusal they hold first.
				records(of: world.declaration(of: enclosingCall), variant: enclosingCall, in: world).flatMap { enclosingRecords in
					self.enclosing(of: enclosingCall, in: world).map { aroundEnclosingCall in
						aroundEnclosingCall.enclosing(
							fillNameByKey: enclosingRecords.fillNameByKey,
							dispatchers: enclosingRecords.dispatchers.map(\.dispatcher),
							rootFunctionKeys: enclosingRecords.decisions.rootFunctionFillKeys.union(enclosingRecords.decisions.rootFunctionDispatcherKeys),
							sendableKeys: enclosingRecords.sendableKeys,
							fillFunctionsTakingNoParameterByNode: enclosingRecords.fillFunctionsTakingNoParameterByNode,
						)
					}
				}
			} else {
				.success(EnclosingFilledCalls())
			}
			enclosingByVariant[variant] = enclosing
			return enclosing
		}
	}

	/// The variant of the nearest seam call whose fills enclose `variant` on its route, or `nil` where none does: the
	/// nearest variant up its first callers (`FillCallerSources.caller(of:)`) that is a seam call, a fill's node that calls a
	/// seam among them (`NodeRecords.callsSeam(_:in:)`), and calls the next variant as one of its fills. Every variant a climb
	/// passes keeps the answer, so the climbs of all the world's calls together pass each variant once.
	private mutating func nearestEnclosingCall(of variant: VariantID, in world: some NodeRecordWholeWorldFacts & NodeRecordVariantFacts & NodeRecordVariantCount) -> VariantID? {
		let callerSources = world.fillCallerSources(seamTree: seamTree, callerSources: &callerSources)
		var climbed = [VariantID]()
		var child = variant
		var nearest = nearestEnclosingCallByVariant[child]
		while nearest == nil {
			climbed.append(child)
			if let caller = callerSources.caller(of: child) {
				if NodeRecords.callsSeam(world.declaration(of: caller), in: world), world.construction(of: world.declaration(of: child)) == .fill {
					nearest = .some(caller)
				} else {
					child = caller
					nearest = nearestEnclosingCallByVariant[child]
				}
			} else {
				nearest = .some(nil)
			}
		}
		for climbedVariant in climbed {
			nearestEnclosingCallByVariant[climbedVariant] = nearest
		}
		return nearest ?? nil
	}

	/// The inner seams' functions the fill reached as `variant` is handed and calls first with the value its
	/// instantiator forwards, in the order it takes them: a fill that returns an instantiator's builder binds each struct of
	/// its own level from the function it takes for it, at the top of the instantiator's builder function, as the tree does
	/// (`ScopeGenerator`'s `innerScopesCalledWithForwardedValue`). Empty for any other node, and where the records of the
	/// fill's call are not made.
	mutating func innerScopesCalledWithForwardedValue(byFill variant: VariantID, in world: some NodeRecordWholeWorldFacts & NodeRecordVariantFacts & NodeRecordVariantCount) -> [Property] {
		let declaration = world.declaration(of: variant)
		guard !fillsCallingInnerScopesWithForwardedValueByCall.isEmpty,
		      world.construction(of: declaration) == .fill,
		      let call = world.fillCallerSources(seamTree: seamTree, callerSources: &callerSources).caller(of: variant),
		      let fill = fillsCallingInnerScopesWithForwardedValueByCall[call]?.first(where: { $0.facts.declaration == declaration })
		else { return [] }
		return fill.facts.innerScopeParameters.map(\.property)
	}

	/// Keeps those of `fills`, the fills of a filled call reached as `variant` whose records were made, that call their inner
	/// seams' functions with the value their instantiator forwards (`innerScopesCalledWithForwardedValue(byFill:in:)`).
	private mutating func keepFillsCallingInnerScopesWithForwardedValue(_ fills: [FilledCallRecords.Fill], reachedAs variant: VariantID) {
		let fills = fills.filter(\.signature.callsInnerScopesWithForwardedValue)
		guard !fills.isEmpty else { return }
		fillsCallingInnerScopesWithForwardedValueByCall[variant] = fills
	}

	/// Whether the walk using the memo only finds which filled calls it reaches, deferring their records
	/// (`madeInParallel(in:seamTree:declaredTypeNames:)`).
	private(set) var defersRecords = false
	/// The routes of filled calls whose records the walk deferred, in the order it reached them.
	private var deferredCalls = [DeferredFilledCall]()

	/// Notes that the walk reaches `call` as `variant`, whose records are made after it: no refusal until then.
	mutating func deferRecords(of call: DeclarationID, variant: VariantID) -> [NodeRecordRefusal] {
		deferredCalls.append(DeferredFilledCall(call: call, variant: variant))
		return []
	}

	/// A memo holding the records of every filled call the claim walk of `world` reaches
	/// (`NodeRecords.claimEachDeclaration(of:seamTree:declaredTypeNames:kinds:filledCalls:)`), made in parallel, one task per
	/// processor, rather than one after another as the walk reaches each: a filled call's records read only the world and
	/// what the world's calls share (`FillCallerSources`, `FillFindingsFromFacts.Routes`), made once before the tasks start.
	/// A first walk finds the calls, deferring their records, up to its first refusal or error; their records are then
	/// made in the walk's order, and no call is started after one whose records refuse it, since the walk throws there.
	/// The walk that then makes the node records reads them, and throws what it threw before, in the same order. A test
	/// that observes node records makes them one at a time. `nil` where the world's filled calls and the hole arguments they
	/// pass are fewer than `NodeRecordsObservation.fewestCallsAndHoleArgumentsMadeInParallel`, whose walk makes their records
	/// itself.
	static func madeInParallel(in world: TypeFactsGraph, seamTree: DependencyTreeGenerator.RootScopeInfo.SeamTree?, declaredTypeNames: DeclaredTypeNames?) async -> FilledCallRecordsMemo? {
		// A world of few filled calls and hole arguments, or none whose records are made, makes each call's records as the
		// walk reaches it, with no first walk: counted on every route of every filled call of the world, as a route the walk
		// never reaches only makes the count larger.
		guard NodeRecordsObservation.recordsFilledCalls else { return nil }
		var callsAndHoleArguments = Int.zero
		for declaration in (0..<Int32(world.variantCount)).map({ world.declaration(of: $0) }) where world.construction(of: declaration) == .seamCall && NodeRecords.fillsAPlace(declaration, in: world) {
			callsAndHoleArguments += 1 + world.scope(of: declaration).holeArguments.count
		}
		guard callsAndHoleArguments >= NodeRecordsObservation.fewestCallsAndHoleArgumentsMadeInParallel else { return nil }
		var memo = FilledCallRecordsMemo(seamTree: seamTree)
		memo.defersRecords = true
		var kinds = [NodeRecordKind]()
		// safedi-source-rule: allow optionalTry — the walk that makes the node records claims the same declarations in the same order, and throws this error again.
		_ = try? NodeRecords.claimEachDeclaration(of: world, seamTree: seamTree, declaredTypeNames: declaredTypeNames, kinds: &kinds, filledCalls: &memo)
		memo.defersRecords = false
		// A call inside another's fill names what its enclosing calls' records declare, so the walk makes its records after
		// theirs; only calls no fill encloses are made here.
		var deferredCalls = [DeferredFilledCall]()
		for deferredCall in memo.deferredCalls where memo.nearestEnclosingCall(of: deferredCall.variant, in: world) == nil {
			deferredCalls.append(deferredCall)
		}
		memo.deferredCalls = []
		guard !deferredCalls.isEmpty else { return memo }
		let callerSources = memo.callerSources ?? FillCallerSources(world: world, seamTree: seamTree)
		let findingRoutes = memo.findingRoutes ?? FillFindingsFromFacts.Routes(world: world)
		(memo.callerSources, memo.findingRoutes) = (callerSources, findingRoutes)
		// The structs the seam tree's calls pass their builders up in are made by the first call of a run that passes one up,
		// as the walk makes them, and read by each call of that run after it.
		let seamCallRoutes = memo.seamCallRoutes
		// The calls that re-enter an enclosing call are found here, once for every task: a task that found them itself would
		// walk every call's ancestors again, at the same time as every other task, over the objects they all share.
		let reenteringCalls = FilledCallRecords.reenteringCalls(in: world, memo: &memo.fillReferences)
		// safedi-source-rule: allow outsideRead — the processor count decides only how many calls' records are made at once; each is read by its route, in no completion order.
		let width = NodeRecordsObservation.observer == nil ? NodeRecordsObservation.filledCallRecordsWidth ?? ProcessInfo.processInfo.activeProcessorCount : 1
		// Calls are made in runs of neighbors, about four runs per processor, so a world of many small calls starts few
		// tasks, and a refusal leaves at most a run per other processor made past it.
		let runLength = max(1, deferredCalls.count / (width * 4))
		let runs = stride(from: deferredCalls.startIndex, to: deferredCalls.endIndex, by: runLength).map { deferredCalls[$0..<min($0 + runLength, deferredCalls.endIndex)] }
		let outcomes = await BoundedConcurrency.outcomes(
			of: runs,
			width: width,
			failurePolicy: .stopAdmittingAtFirstFailure,
		) { run, _ in
			var (taskCallerSources, taskSeamCallRoutes, taskFindingRoutes): (FillCallerSources?, SeamCallRoutes?, FillFindingsFromFacts.Routes?) = (callerSources, seamCallRoutes, findingRoutes)
			// What the walks of the run's calls find for the calls inside their fills, whose records the walk makes after.
			var taskFillReferences = FillReferencesMemo()
			taskFillReferences.reenteringCalls = reenteringCalls
			var recordsOfRun = [Result<FilledCallRecords, NodeRecordRefusal>]()
			for deferredCall in run {
				let records = world.filledCallRecords(of: deferredCall.call, variant: deferredCall.variant, seamTree: seamTree, enclosing: EnclosingFilledCalls(), callerSources: &taskCallerSources, seamCallRoutes: &taskSeamCallRoutes, findingRoutes: &taskFindingRoutes, fillReferences: &taskFillReferences)
				recordsOfRun.append(records)
				// The walk throws at a call whose records refuse it, so it reaches no call after it.
				guard NodeRecords.refusals(of: records).isEmpty else { throw RefusingFilledCallRecords(records: recordsOfRun, fillReferences: taskFillReferences) }
			}
			return (records: recordsOfRun, fillReferences: taskFillReferences)
		}
		for (run, outcome) in zip(runs, outcomes) {
			let (recordsOfRun, fillReferencesOfRun): ([Result<FilledCallRecords, NodeRecordRefusal>], FillReferencesMemo) = switch outcome {
			case let .finished(made):
				made
			case let .failed(error):
				((error as? RefusingFilledCallRecords)?.records ?? [], (error as? RefusingFilledCallRecords)?.fillReferences ?? FillReferencesMemo())
			case .notAdmitted:
				([], FillReferencesMemo())
			}
			// Added in the order of the runs, so the answer kept for a call is the same whichever run finished first.
			memo.fillReferences.add(fillReferencesOfRun)
			for (deferredCall, records) in zip(run, recordsOfRun) {
				memo.store(records, of: deferredCall.variant)
			}
		}
		return memo
	}

	/// The records of `call`, a call of another module's public mock in `world` that fills places, reached as `variant`, made
	/// the first time they are asked for: the call's claim (`NodeRecords.publicMockCallClaim(of:in:filledCalls:)`), which asks
	/// for every variant of the call, and its place (`NodeRecords.publicMockFilledCallRecord`) both read them.
	/// A call a public mock root whose tree holds places places once for each path the tree reaches it along, at `sitePath`,
	/// has records of its own only where its fills read other structs there than along the shortest path
	/// (`FillInnerScopes.ofPublicMockCall(_:in:mockRootHoles:callPath:)`), made once for each set of structs read
	/// (`FillInnerScopes.structsRead`): a path that reads the shortest path's structs shares the variant's records, and the
	/// paths that read one other set share that set's, so the records made grow with the sets, never with the paths.
	mutating func publicMockRecords(of call: DeclarationID, variant: VariantID, placedAt sitePath: [Property]? = nil, in world: some NodeRecordWholeWorldFacts) -> Result<PublicMockFilledCallRecords, NodeRecordRefusal> {
		if let sitePath, let publicMockRootHoles, let structsRead = otherStructsRead(by: call, variant: variant, at: sitePath, in: world, mockRootHoles: publicMockRootHoles) {
			let key = PublicMockCallReadingStructs(variant: variant, structsRead: structsRead)
			// A path that reads a set another path read takes that set's records.
			let records = publicMockRecordsByStructsRead[key] ?? world.publicMockFilledCallRecords(of: call, variant: variant, seamTree: seamTree, mockRootHoles: publicMockRootHoles, callPath: sitePath, callerSources: &callerSources, publicMockCalls: &publicMockCalls)
			publicMockRecordsByStructsRead[key] = records
			if case let .success(records) = records {
				keepFillsCallingInnerScopesWithForwardedValue(records.fills, reachedAs: variant)
			}
			return records
		} else if let records = publicMockRecordsByVariant[variant] {
			return records
		} else {
			let records = world.publicMockFilledCallRecords(of: call, variant: variant, seamTree: seamTree, mockRootHoles: publicMockRootHoles, callPath: nil, callerSources: &callerSources, publicMockCalls: &publicMockCalls)
			publicMockRecordsByVariant[variant] = records
			if case let .success(records) = records {
				keepFillsCallingInnerScopesWithForwardedValue(records.fills, reachedAs: variant)
			}
			return records
		}
	}

	/// The records of `call`, reached as `variant`, as a call inside `reenteringFill`, a fill of another call, re-enters its
	/// root level functions: each read of a label the fill binds reads the fill's field
	/// (`PublicMockFilledCallRecords.of(call:variant:in:mockRootHoles:callerSources:publicMockCalls:reenteredFrom:)`). Made
	/// for each re-entering fill and kept by none, since the records of the call itself are another's.
	mutating func publicMockRecords(of call: DeclarationID, variant: VariantID, reenteredFrom reenteringFill: VariantID, in world: some NodeRecordWholeWorldFacts) -> Result<PublicMockFilledCallRecords, NodeRecordRefusal> {
		world.publicMockFilledCallRecords(of: call, variant: variant, reenteredFrom: reenteringFill, seamTree: seamTree, mockRootHoles: publicMockRootHoles, callerSources: &callerSources, publicMockCalls: &publicMockCalls)
	}

	/// The declaration of the field of `label` the fill enclosing `variant` binds, where the nearest declaration of `label`
	/// above `variant` is that field (`FillCallerSources.fillBinding(ofLabel:above:)`), asked only of a declaration a fill's
	/// tree builds.
	mutating func fillBinding(ofLabel label: String, above variant: VariantID, in world: some NodeRecordWholeWorldFacts & NodeRecordVariantFacts & NodeRecordWorldCounts) -> Property? {
		guard isBuiltBeneathFill(world.declaration(of: variant), in: world) else { return nil }
		return world.fillCallerSources(seamTree: seamTree, callerSources: &callerSources).fillBinding(ofLabel: label, above: variant)
	}

	/// Whether a fill's tree builds `declaration`, beneath the fill: found for every declaration of `world` in one walk
	/// down from its fills, the first time it is asked.
	mutating func isBuiltBeneathFill(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts) -> Bool {
		if let isBeneathFillByDeclaration {
			return isBeneathFillByDeclaration[Int(declaration)]
		} else {
			let isBeneathFill = Self.declarationsBuiltBeneathFill(in: world)
			isBeneathFillByDeclaration = isBeneathFill
			return isBeneathFill[Int(declaration)]
		}
	}

	/// The variants `declaration` is reached as, in variant order, found for every declaration of `world` in one pass the
	/// first time it is asked: a world asks once per filled seam call, and reading every variant at each was calls times
	/// variants.
	mutating func variants(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordVariantCount) -> [VariantID] {
		if let variantsByDeclaration {
			return variantsByDeclaration[declaration] ?? []
		} else {
			GenerationWork.record(world.variantCount, by: .listingVariantsOfFilledCalls)
			var found = [DeclarationID: [VariantID]]()
			for variant in 0..<VariantID(world.variantCount) {
				found[world.declaration(of: variant), default: []].append(variant)
			}
			variantsByDeclaration = found
			return found[declaration] ?? []
		}
	}

	/// Whether every route to `variant` passes a fill a call inside an enclosing call's fill passes by name
	/// (`NodeRecordWholeWorldFacts.isReenteredFill(from:edgeIndex:)`): no record builds such a fill, which the call names
	/// where the enclosing call declares it, so no call beneath it on those routes is ever spelled, and its records are never
	/// made, as 2.4.6 spells none of it. Found for every variant of `world` in one walk down from the variants nothing calls
	/// that enters no re-entered fill, the first time it is asked.
	mutating func isReachedOnlyThroughReenteredFill(_ variant: VariantID, in world: some NodeRecordWholeWorldFacts & NodeRecordVariantFacts & NodeRecordVariantCount) -> Bool {
		if let isReachedOutsideReenteredFillsByVariant {
			return !isReachedOutsideReenteredFillsByVariant.isEmpty && !isReachedOutsideReenteredFillsByVariant[Int(variant)]
		} else {
			let isReached = Self.variantsReachedOutsideReenteredFills(in: world)
			isReachedOutsideReenteredFillsByVariant = isReached
			return !isReached.isEmpty && !isReached[Int(variant)]
		}
	}

	/// Whether a route from a variant nothing calls reaches each variant of `world` along no re-entered fill, by variant;
	/// empty where `world` re-enters no fill.
	private static func variantsReachedOutsideReenteredFills(in world: some NodeRecordWholeWorldFacts & NodeRecordVariantFacts & NodeRecordVariantCount) -> [Bool] {
		guard world.holdsReenteredFill else { return [] }
		var isCalled = [Bool](repeating: false, count: world.variantCount)
		for caller in 0..<VariantID(world.variantCount) {
			for callee in world.calls(of: caller) {
				isCalled[Int(callee)] = true
			}
		}
		var isReached = [Bool](repeating: false, count: world.variantCount)
		var pending = [VariantID]()
		for variant in 0..<VariantID(world.variantCount) where !isCalled[Int(variant)] {
			isReached[Int(variant)] = true
			pending.append(variant)
		}
		while let caller = pending.popLast() {
			let declaration = world.declaration(of: caller)
			for (offset, callee) in world.calls(of: caller).enumerated() where !isReached[Int(callee)] && !world.isReenteredFill(from: declaration, edgeIndex: offset) {
				isReached[Int(callee)] = true
				pending.append(callee)
			}
		}
		return isReached
	}

	/// Whether every declaration of `world` on a cycle that a route from the root entering no fill reaches is a call of
	/// another module's public mock that its own fill's tree builds again, or a fill of one
	/// (`NodeRecords.reenteredCallCycleDischarges(of:in:)`): every other node on a cycle is built only inside fills'
	/// trees. The walk builds a fill's tree as production builds it, so each cycle there closes as production's do, on the
	/// function of the declaration it closes on, with no override and none of the places a mock's cycles enter
	/// (`MockEnteredSlots`), and a call built again in its fill's tree re-enters the functions the call declares, entering
	/// no place either. Found in one walk down from the root that enters no fill, the first time it is asked. A world one of
	/// whose other cycles is built outside a fill's tree keeps its refusal of a cycle inside one.
	mutating func closesCyclesOutsideFillsOnlyAtReenteredCalls(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordFillFacts & NodeRecordParentFacts) -> Bool {
		if let closesCyclesOutsideFillsOnlyAtReenteredCalls {
			return closesCyclesOutsideFillsOnlyAtReenteredCalls
		} else {
			let isReachedOutsideFills = declarationsReachedOutsideFills(in: world)
			let closesCyclesOutsideFillsOnlyAtReenteredCalls = (0..<DeclarationID(world.declarationCount)).allSatisfy { declaration in
				!world.isOnCycle(declaration) || !isReachedOutsideFills[Int(declaration)] || !NodeRecords.reenteredCallCycleDischarges(of: declaration, in: world).isEmpty
			}
			self.closesCyclesOutsideFillsOnlyAtReenteredCalls = closesCyclesOutsideFillsOnlyAtReenteredCalls
			return closesCyclesOutsideFillsOnlyAtReenteredCalls
		}
	}

	/// Whether only fills' trees build `declaration`: a fill's tree builds it (`isBuiltBeneathFill(_:in:)`), and no route
	/// from the root that enters no fill reaches it.
	mutating func isBuiltOnlyBeneathFill(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts) -> Bool {
		isBuiltBeneathFill(declaration, in: world) && !declarationsReachedOutsideFills(in: world)[Int(declaration)]
	}

	/// Whether `declaration` is built as production builds it, reading no override (`insideFillClaim(of:in:filledCalls:)`):
	/// a fill's tree builds it, unless a route outside the fills reaches it too and it is a leaf its initializer builds, as
	/// the root builds a value of the label and type a node of the tree builds, or a node on a cycle, as where the root
	/// builds a type the fill's tree builds again through an `Instantiator`. Such a leaf reads its override outside the
	/// fills, and its place in a body only fills' trees write drops it
	/// (`mockPlace(_:record:of:builtBy:in:slots:bindsEnteredConfigurationAhead:bindsLoopOverridesLocalAhead:differsFromFirstParentsPlace:isWrittenInsideFillOnly:)`).
	/// Such a node on a cycle is a node of the mock's cycle, whose function the fill's place enters with no configuration,
	/// as the walk builds the fill's tree reading no override (`mockArgumentsHanded(to:labeled:by:in:slots:)`).
	mutating func readsNoOverrideBeneathFill(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts) -> Bool {
		guard isBuiltBeneathFill(declaration, in: world) else { return false }
		guard declarationsReachedOutsideFills(in: world)[Int(declaration)] else { return true }
		return !(world.isOnCycle(declaration) || world.edges(from: declaration).isEmpty && world.construction(of: declaration) == .initializer)
	}

	/// Whether a route from the root that enters no fill reaches each declaration of `world`, by declaration: found in one
	/// walk down from the root, the first time it is asked.
	private mutating func declarationsReachedOutsideFills(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts) -> [Bool] {
		if let isReachedOutsideFillsByDeclaration {
			return isReachedOutsideFillsByDeclaration
		} else {
			var isReachedOutsideFills = Array(repeating: false, count: world.declarationCount)
			var pending = [world.rootDeclaration]
			while let node = pending.popLast() {
				guard !isReachedOutsideFills[Int(node)] else { continue }
				isReachedOutsideFills[Int(node)] = true
				pending.append(contentsOf: world.edges(from: node).filter { world.construction(of: $0) != .fill })
			}
			isReachedOutsideFillsByDeclaration = isReachedOutsideFills
			return isReachedOutsideFills
		}
	}

	/// Whether a fill's tree builds each declaration of `world`, beneath the fill, by declaration: one walk down from its
	/// fills, after a look at each declaration's construction.
	static func declarationsBuiltBeneathFill(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts) -> [Bool] {
		var isBeneathFill = Array(repeating: false, count: world.declarationCount)
		var pending = [DeclarationID]()
		for fill in 0..<DeclarationID(world.declarationCount) where world.construction(of: fill) == .fill {
			pending.append(contentsOf: world.edges(from: fill))
		}
		while let node = pending.popLast() {
			guard !isBeneathFill[Int(node)] else { continue }
			isBeneathFill[Int(node)] = true
			pending.append(contentsOf: world.edges(from: node))
		}
		return isBeneathFill
	}

	/// Whether one call of `world` passes one fill that builds `fill`'s type: counted over every edge of the world to a
	/// fill in one pass, the first time it is asked.
	mutating func isOnlyFillOfItsType(_ fill: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts) -> Bool {
		let type = world.scope(of: fill).instantiable.concreteInstantiable
		if let fillCountByType {
			return fillCountByType[type] == 1
		} else {
			var counts = [TypeDescription: Int]()
			for declaration in 0..<DeclarationID(world.declarationCount) {
				for target in world.edges(from: declaration) where world.construction(of: target) == .fill {
					counts[world.scope(of: target).instantiable.concreteInstantiable, default: 0] += 1
				}
			}
			fillCountByType = counts
			return counts[type] == 1
		}
	}

	/// The labels and functions of every node of `world` but the root (`NodeRecords.takenNames(in:)`), found the first time
	/// they are asked: each node a mock root's world builds in a `@Sendable` function asks whether a name of the local its
	/// override is read into is among them (`NodeRecords.mockSendableRefusals(of:in:filledCalls:)`), and found for each,
	/// every such node read every node of the world.
	mutating func takenNames(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts) -> Set<String> {
		if let takenNames {
			return takenNames
		} else {
			let names = NodeRecords.takenNames(in: world)
			takenNames = names
			return names
		}
	}

	/// Whether `declaration`, a node of an internal mock's world, is sent to an actor the mock builds with its initializer
	/// (`NodeRecordParentFacts.isSentToActor(_:)`), or its first parent is a node other than the root, built in line, that
	/// is: what the actor's argument is built from, whose function is handed its configuration in the `Sendable` form too.
	/// Asked up the node's first parents, as `NodeRecords.isBuiltForPublicMockActorArgument(_:in:)` asks a public mock's,
	/// and answered for every node the walk climbs, so a chain of such nodes, each asked, is climbed once
	/// (`GenerationWork.Step.climbingToActorArgument`).
	mutating func isBuiltForActorArgument(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		if isBuiltForActorArgumentByDeclaration.isEmpty {
			isBuiltForActorArgumentByDeclaration = [Bool?](repeating: nil, count: world.declarationCount)
		}
		// Every accepted cycle holds a deferred hop, which is no constant, so the walk up the first parents ends.
		var path = [DeclarationID]()
		var node = declaration
		var answer = false
		while true {
			if let known = isBuiltForActorArgumentByDeclaration[Int(node)] {
				answer = known
				break
			} else {
				path.append(node)
				guard !world.isSentToActor(node) else {
					answer = true
					break
				}
				guard let firstParent = world.parents(of: node).first?.parent, firstParent != world.rootDeclaration, world.kind(of: firstParent) == .constant else { break }
				node = firstParent
			}
		}
		GenerationWork.record(path.count, by: .climbingToActorArgument)
		for node in path {
			isBuiltForActorArgumentByDeclaration[Int(node)] = answer
		}
		return answer
	}

	/// The sources of the world's fills' caller reads, made the first time a filled call's records are (`FillCallerSources`).
	private var callerSources: FillCallerSources?
	/// `isBuiltForActorArgument(_:in:)` of each declaration it has answered, by declaration; empty until it is first asked.
	private var isBuiltForActorArgumentByDeclaration = [Bool?]()
	private var seamCallRoutes: SeamCallRoutes?
	/// What the world's answers of fill findings read of its routes, made the first time a filled call's records ask.
	private var findingRoutes: FillFindingsFromFacts.Routes?
	/// What the walks of filled calls' fills found for the calls inside them, which those calls' records read.
	private var fillReferences = FillReferencesMemo()
	private var fillCountByType: [TypeDescription: Int]?
	private var takenNames: Set<String>?
	private var isBeneathFillByDeclaration: [Bool]?
	private var closesCyclesOutsideFillsOnlyAtReenteredCalls: Bool?
	private var isReachedOutsideFillsByDeclaration: [Bool]?
	/// Whether a route reaches each variant along no re-entered fill, empty where none is re-entered, found the first time
	/// it is asked (`isReachedOnlyThroughReenteredFill(_:in:)`).
	private var isReachedOutsideReenteredFillsByVariant: [Bool]?
	/// The variants of each declaration, in variant order, found the first time they are asked (`variants(of:in:)`).
	private var variantsByDeclaration: [DeclarationID: [VariantID]]?
	private let seamTree: DependencyTreeGenerator.RootScopeInfo.SeamTree?
	private let publicMockRootHoles: SeamHoles?
	private var recordsByVariant = [VariantID: Result<FilledCallRecords, NodeRecordRefusal>]()
	/// Each variant's nearest enclosing seam call, `nil` for a variant no fill encloses, kept for every variant a climb passes
	/// (`nearestEnclosingCall(of:in:)`).
	private var nearestEnclosingCallByVariant = [VariantID: VariantID?]()
	/// What each variant's enclosing calls declare, made once per variant (`enclosing(of:in:)`).
	private var enclosingByVariant = [VariantID: Result<EnclosingFilledCalls, NodeRecordRefusal>]()
	/// The fills of each filled call, by the variant it is reached as, whose records were made and that call their inner
	/// seams' functions with the value their instantiator forwards (`innerScopesCalledWithForwardedValue(byFill:in:)`): only
	/// where any does are the variants' callers found, which a world whose fills forward nothing never needs.
	private var fillsCallingInnerScopesWithForwardedValueByCall = [VariantID: [FilledCallRecords.Fill]]()

	/// The functions the records made so far declare for their calls' fills and dispatchers, and for the fills and level
	/// functions of the calls of other modules' public mocks, which a call inside a fill refers to by name, so that no name
	/// claimed beside them may hide one (`NodeRecords`' `_received` functions).
	var fillAndDispatcherFunctionNames: Set<String> {
		var names = Set<String>()
		for case let .success(records) in recordsByVariant.values {
			names.formUnion(records.fillNameByKey.values)
			names.formUnion(records.dispatcherNames.values)
			names.formUnion(records.fills.map(\.functionName))
		}
		for case let .success(records) in Array(publicMockRecordsByVariant.values) + Array(publicMockRecordsByStructsRead.values) {
			names.formUnion(records.fills.map(\.functionName))
			names.formUnion(records.levelFunctions.functionNames)
			names.formUnion(records.levelFunctions.fillNames.values)
		}
		return names
	}

	/// Keeps `records`, the records of a filled call reached as `variant`.
	private mutating func store(_ records: Result<FilledCallRecords, NodeRecordRefusal>, of variant: VariantID) {
		recordsByVariant[variant] = records
		if case let .success(records) = records {
			keepFillsCallingInnerScopesWithForwardedValue(records.fills, reachedAs: variant)
		}
	}

	/// The structs of the mock root's levels the fills of `call`, reached as `variant` and placed at `sitePath`, read there,
	/// where they are other than along the shortest path to the call, whose levels are found once for the variant; `nil`
	/// where they are the same. Each path is asked once, as it is placed, in work linear in its length.
	private mutating func otherStructsRead(by call: DeclarationID, variant: VariantID, at sitePath: [Property], in world: some NodeRecordWholeWorldFacts, mockRootHoles: SeamHoles) -> FillInnerScopes.StructsRead? {
		let shortest: FillInnerScopes.StructsRead?
		if let found = shortestPathStructsReadByVariant[variant] {
			shortest = found
		} else {
			shortest = world.publicMockCallLevels(of: call, mockRootHoles: mockRootHoles, callPath: nil)?.structsRead
			shortestPathStructsReadByVariant[variant] = .some(shortest)
		}
		guard let shortest, let atPath = world.publicMockCallLevels(of: call, mockRootHoles: mockRootHoles, callPath: sitePath)?.structsRead, atPath != shortest else { return nil }
		return atPath
	}

	private var publicMockRecordsByVariant = [VariantID: Result<PublicMockFilledCallRecords, NodeRecordRefusal>]()
	private var shortestPathStructsReadByVariant = [VariantID: FillInnerScopes.StructsRead?]()
	private var publicMockRecordsByStructsRead = [PublicMockCallReadingStructs: Result<PublicMockFilledCallRecords, NodeRecordRefusal>]()
	/// What the records of the world's calls of public mocks share (`PublicMockFilledCallsMemo`).
	private var publicMockCalls = PublicMockFilledCallsMemo()
}

/// A route of a filled call whose records a walk deferred (`FilledCallRecordsMemo.deferRecords(of:variant:)`).
private struct DeferredFilledCall: Sendable {
	let call: DeclarationID
	let variant: VariantID
}

/// The records of a filled call's route that refuse it, which stop the calls after it from starting
/// (`FilledCallRecordsMemo.madeInParallel(in:seamTree:declaredTypeNames:)`).
private struct RefusingFilledCallRecords: Error {
	/// The records of the run's calls up to and including the one that refuses.
	let records: [Result<FilledCallRecords, NodeRecordRefusal>]
	/// What the walks of those calls' fills found for the calls inside them.
	let fillReferences: FillReferencesMemo
}

/// A call of another module's public mock, reached as `variant`, whose fills read `structsRead` where its world's walk places
/// it once for each path (`FilledCallRecordsMemo.publicMockRecords(of:variant:placedAt:in:)`).
struct PublicMockCallReadingStructs: Hashable {
	let variant: VariantID
	let structsRead: FillInnerScopes.StructsRead
}
