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

/// What node records refuse of a root's filled seam call so that they never lay out a root whose fills
/// `DependencyTreeGenerator.validateFills` reports: each fact a finding of it reads (`FillFinding.Kind`), judged from the
/// world and the holes alone, wider than the check, which judges the tree. A root refused here keeps its tree until the
/// check reads the facts.
enum FillFindingFacts {
	/// Whether a fill of `facts`, the fills of one call of `world`, reads anything `validateFills` judges: the instantiator
	/// whose values the fill builds (`receivesInstantiatorBuildingSite`), a label the place's path declares where the fill
	/// cannot read it (`uncarriedDeclarations`, `cycleReentryDeclarations`, `declarationsHiddenByFields`, and every route's
	/// to the case's places, `FillFacts.labelsDeclaredOutOfReachAtPlaces`), a place whose fills build the seam again
	/// (`reenteringCallDeclarations`, `reenteringPlaceFields`), a field the root's module may not read, a field that does not
	/// give every form the fill's tree receives of its label, a lazy wrapper read beside a memo the fill binds of its label,
	/// or a label whose fields differ in form between the places of one case.
	static func mayBeReported(_ facts: [FillFacts], in world: TypeFactsGraph) -> Bool {
		let rootModuleName = world.scope(of: world.rootDeclaration).instantiable.moduleName
		var fieldFormsByCaseAndLabel = [String: Set<TypeDescription>]()
		for fill in facts {
			let hole = fill.hole
			guard hole.reenteringCallDeclarations.isEmpty, hole.reenteringPlaceFields.isEmpty else { return true }
			// `readLabels` leaves out a receive only if available, by a type beneath the one the fill builds, of the instantiator
			// whose values the fill builds: the world hands it `nil`, since the instantiator is still being built. Nothing else
			// the guess reads shows such a receive, which the check reports (`receivesInstantiatorBuildingSite`).
			// A nearer declaration that provides the receive hides that instantiator.
			let (formsByLabel, receivesOwnBuilder) = receivedForms(beneath: fill.declaration, ofLabels: Set(fill.readLabels), ownBuilder: ScopeGenerator.isBuilder(hole.property) ? hole.property : nil, in: world)
			guard !receivesOwnBuilder else { return true }
			// Inline, a receive only if available of the property the fill builds, or of its instance, finds it still being
			// built and is handed `nil`, as the fill's tree is, unless the property is an instantiator, which is handed a
			// wrapper of its own: the check judges nothing else of such a receive, so a label read only so is judged by none.
			let readLabels = Set(fill.readLabels).filter { label in
				guard let forms = formsByLabel[label] else { return true }
				return forms.contains { !$0.isOnlyIfAvailable || ScopeGenerator.isBuilder(hole.property) || !isOwnProperty($0.property, of: hole) }
			}
			let unreadableLabels = Set(hole.uncarriedDeclarations.map(\.property.label))
				.union(hole.cycleReentryDeclarations.map(\.property.label))
				.union(hole.declarationsHiddenByFields.map(\.property.label))
			guard readLabels.isDisjoint(with: unreadableLabels) else { return true }
			// A label some other place of the case, on some route to it, declares where that place cannot carry it: a type the
			// seam builds again beneath the type that declares the label, outside the `@Sendable` function that builds it.
			guard readLabels.isDisjoint(with: fill.labelsDeclaredOutOfReachAtPlaces) else { return true }
			let caseKey = ScopeGenerator.fillCaseKey(of: hole)
			// A label the routes to the case's places declare in forms one value cannot carry.
			guard readLabels.isDisjoint(with: fill.irreconcilableLabels) else { return true }
			for field in hole.fields where readLabels.contains(field.property.label) {
				let label = field.property.label
				fieldFormsByCaseAndLabel["\(caseKey)\u{0}\(label)", default: []].insert(field.property.typeDescription.unwrapped)
				// A field is as visible as its type's proof (`TypeAccessProof`), and no field's type is `fileprivate` or `private`:
				// Swift rejects an initializer less private than a type it takes, and the macro rejects an `@Instantiable` type whose
				// initializer is `fileprivate` or `private` (`FixableInstantiableError.missingRequiredInitializer`), so every
				// type a declaration of the seam's tree takes is at least `internal`. Below `public`, only the seam's own module reads it.
				let isReadable = field.access >= .public || (rootModuleName != nil && rootModuleName == hole.scopeSeamModule.moduleName)
				guard isReadable else { return true }
				for form in formsByLabel[label, default: []] {
					// As `validateFills` asks whether a field gives a receive its value.
					let candidates = [form.property] + (form.property.typeDescription.isOptional ? [form.property.asUnwrappedProperty] : [])
					// A `@Sendable` memo the fill takes of the label serves a read of that wrapper, as the tree reads it
					// (`ScopeGenerator.fillSendableWrapperReads`).
					let readsTakenMemo = fill.parametersTaken.contains { $0.property.label == label && $0.deferral == .deferred(isSendable: true) && $0.memoType == form.property.typeDescription }
					let provided = readsTakenMemo || candidates.contains { $0 == field.property || $0 == field.property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding }
					guard provided else { return true }
					// A wrapper read beside a memo the fill binds of its label, but for the memo itself, which serves it.
					guard readsTakenMemo || form.property.typeDescription.unwrapped.lazilyInstantiatedInstanceType == nil || !fill.memoBoundLabels.contains(label) else { return true }
				}
			}
		}
		return fieldFormsByCaseAndLabel.values.contains { $0.count > 1 }
	}

	/// Whether node records refuse `call`, a filled seam call of `world` whose fills are `facts`, for a finding
	/// `validateFills` may report. The guess of `mayBeReported(_:in:)` refuses no call it does not fire on. Where it fires
	/// on a call, the world answers the findings beneath the call exactly
	/// (`FillFindingsFromFacts.answer(in:beneath:callerModule:compilesGeneratedMocks:)`), as the tree's check reports them
	/// for the root's module, a build that compiles the generated mocks: a call it finds nothing beneath, of the kinds it
	/// answers, is laid out. A call inside a fill, whose findings the enclosing fills' keys change, is answered beneath the
	/// outermost call on its route, which answers the calls inside its fills with their enclosing keys. A call it declines,
	/// finds something beneath, or that reads a lazy wrapper beside a memo its fill binds
	/// (`sendableWrapperReadBesidePlainMemo`, which the world does not answer yet), keeps the guess's refusal. Asked only
	/// where the guess fires, so a world whose calls it does not fire on pays for no answer.
	///
	/// A world where a call inside a fill re-enters a fill of a call enclosing it (`OrderedGraph.isReenteredFill`) is
	/// answered whether or not the guess fires, whose facts leave such a call out: the tree's findings of a fill that
	/// re-enters its call are found beneath the outermost call on the call's route, which answers the calls inside its fills
	/// with their enclosing keys. So is a world that holds a cycle, since only the answer judges a fill that closes a cycle
	/// on its seam's path (`closesCycleInSeamTree`).
	/// - Parameter routes: What the world's answers read of its routes, made by the first and kept for every one after it.
	static func refuses(_ facts: [FillFacts], call: DeclarationID, in world: TypeFactsGraph, routes: inout FillFindingsFromFacts.Routes?) -> Bool {
		let guessFires = mayBeReported(facts, in: world)
		guard guessFires || world.holdsReenteredFill || mayCloseCycleInSeamTree(facts, in: world) else { return false }
		let isInsideFill = FillInnerScopes.isInsideFill(call, in: world)
		guard !mayReadWrapperBesideMemo(facts, in: world) else { return true }
		let root = world.scope(of: world.rootDeclaration).instantiable
		let callerModule = ModuleIdentity(moduleName: root.moduleName, packageName: root.packageName)
		let answeredCall = isInsideFill ? EnclosingFilledCalls.calls(enclosing: call, in: world).first ?? call : call
		let refuses = routes?.refusesBeneathCall[answeredCall] ?? refusesAnswering(beneath: answeredCall, callerModule: callerModule, in: world, routes: &routes)
		routes?.refusesBeneathCall[answeredCall] = refuses
		return refuses
	}

	/// Whether the fill findings answered beneath `call` find something, or the answer is declined.
	private static func refusesAnswering(beneath call: DeclarationID, callerModule: ModuleIdentity, in world: TypeFactsGraph, routes: inout FillFindingsFromFacts.Routes?) -> Bool {
		guard case let .findings(findings, work) = FillFindingsFromFacts.answer(in: world, beneath: call, callerModule: callerModule, compilesGeneratedMocks: true, routes: &routes) else { return true }
		GenerationWork.record(work, by: .answeringFilledCalls)
		return !findings.isEmpty
	}

	/// Whether a fill of `facts` may close a cycle on its seam's path (`closesCycleInSeamTree`) or receive an instantiator
	/// that path is building (`receivesInstantiatorBuildingSite`), which the guess of `mayBeReported(_:in:)` does not judge
	/// in a world that holds a cycle: only a fill beneath which the world holds a cycle (a closer on the path is an edge
	/// back to a declaration built above the fill), or that receives a label of that path (`Hole.fillPropertyStack`) or of
	/// the place itself, can, and there the world's answer judges it. Whether the world holds a cycle is read
	/// from its cycle facts, never a scan of its declarations, which for each filled call cost the many-seams row 2%; each
	/// fill's subtree is walked once.
	private static func mayCloseCycleInSeamTree(_ facts: [FillFacts], in world: TypeFactsGraph) -> Bool {
		guard world.cycleFacts != nil else { return false }
		return facts.contains { fill in
			let pathLabels = Set(fill.hole.fillPropertyStack.map(\.label) + [fill.hole.property.label])
			var pending = [fill.declaration]
			var visited: Set = [fill.declaration]
			while let declaration = pending.popLast() {
				let instantiable = world.scope(of: declaration).instantiable
				// A receive reads its own label, an alias the label of the property it renames.
				let receivesPathLabel = instantiable.dependencies.contains { dependency in
					let labelRead = dependency.source.fulfillingProperty?.label ?? (dependency.source.isReceived ? dependency.property.label : nil)
					return labelRead.map(pathLabels.contains) ?? false
				}
				guard !world.isOnCycle(declaration), !receivesPathLabel else { return true }
				for child in world.edges(from: declaration) where visited.insert(child).inserted {
					pending.append(child)
				}
			}
			return false
		}
	}

	/// Whether a fill of `facts` reads, of a label the fill binds a plain memo of, a lazy wrapper its tree receives: the
	/// `sendableWrapperReadBesidePlainMemo` finding's fact. The
	/// finding is of a `LazilyInstantiated` memo alone, never of a `@Sendable` one the fill binds.
	private static func mayReadWrapperBesideMemo(_ facts: [FillFacts], in world: TypeFactsGraph) -> Bool {
		facts.contains { fill in
			let memoReadLabels = Set(fill.readLabels).intersection(fill.memoBoundLabels).subtracting(fill.sendableMemoBoundLabels)
			guard !memoReadLabels.isEmpty else { return false }
			return receivedForms(beneath: fill.declaration, ofLabels: memoReadLabels, in: world).byLabel.values.contains { forms in
				forms.contains { form in
					form.property.propertyType == .sendableLazilyInstantiated && !form.property.typeDescription.isOptional && forms.contains { $0.property == form.property.asLazilyInstantiatedInstanceProperty }
				}
			}
		}
	}

	/// A type beneath a fill of `world`'s calls that receives a label as a `SendableLazilyInstantiated`, where the fill's
	/// tree receives the label's instance too and the place's field of the label is a plain `LazilyInstantiated` memo of a
	/// seam that defers it: the fill has no `Sendable` wrapper of the label to hand the reader, which neither 2.4.5 nor
	/// 2.4.6 wrote compiling code for. The first such reader in declaration order, or `nil`.
	static func readerOfSendableWrapperBesidePlainMemo(in world: TypeFactsGraph) -> (reader: Instantiable, property: Property, hole: SeamSignature.Hole, memo: SeamSignature.Hole.Field)? {
		for call in 0..<DeclarationID(world.declarationCount) {
			let holeArguments = world.scope(of: call).holeArguments
			let edges = world.edges(from: call)
			for index in world.fillIndices(ofEdgesIn: edges.indices) {
				let worldFill = world.fill(index)
				// The world makes a fill of each `.fill` among the call's `holeArguments` (`fillNodesByKey(of:in:)`).
				for case let .fill(hole, _, _) in [holeArguments[Int(worldFill.holeIndex)]] {
					let memos = hole.fields.filter { $0.deferral == .deferred(isSendable: false) }
					let forms = receivedForms(beneath: edges[Int(worldFill.edge)], ofLabels: Set(memos.map(\.property.label)), in: world).byLabel
					for memo in memos {
						let formsOfLabel = forms[memo.property.label] ?? []
						for (property, _) in formsOfLabel where property.propertyType == .sendableLazilyInstantiated && !property.typeDescription.isOptional && formsOfLabel.contains(where: { $0.property == property.asLazilyInstantiatedInstanceProperty }) {
							let reader = firstReceiver(of: property, beneath: edges[Int(worldFill.edge)], in: world)
							return (reader, property, hole, memo)
						}
					}
				}
			}
		}
		return nil
	}

	/// The first type, in declaration order, beneath `fill` that receives `property`, which some type there receives.
	private static func firstReceiver(of property: Property, beneath fill: DeclarationID, in world: TypeFactsGraph) -> Instantiable {
		var pending = [fill]
		var visited: Set = [fill]
		var receivers = [DeclarationID]()
		while let declaration = pending.popLast() {
			if world.scope(of: declaration).instantiable.dependencies.contains(where: { $0.property == property && $0.source.isReceived }) {
				receivers.append(declaration)
			}
			for child in world.edges(from: declaration) where visited.insert(child).inserted {
				pending.append(child)
			}
		}
		return world.scope(of: receivers.min() ?? fill).instantiable
	}

	/// Whether `property`, which a type in a fill's tree receives, is `hole`'s own property or its instance, as
	/// `validateFills` asks (`findingsOfFill`).
	private static func isOwnProperty(_ property: Property, of hole: SeamSignature.Hole) -> Bool {
		[hole.property, hole.property.asLazilyInstantiatedInstanceProperty]
			.compactMap(\.self)
			.contains { $0 == property || $0 == property.asUnwrappedProperty }
	}

	/// The forms of each of `labels` the tree beneath `fill` receives, each with whether it is received only if available,
	/// in one walk of that tree, and whether a type of it receives the label of `ownBuilder`, the instantiator whose values
	/// the fill builds, on a route on which no type of the tree declares that label. A receive that a nearer declaration of
	/// the label in another form hides is an error of the graph's validation. The walk visits a declaration at most twice.
	private static func receivedForms(beneath fill: DeclarationID, ofLabels labels: Set<String>, ownBuilder: Property? = nil, in world: TypeFactsGraph) -> (byLabel: [String: [(property: Property, isOnlyIfAvailable: Bool)]], receivesOwnBuilder: Bool) {
		struct Visit: Hashable {
			let declaration: DeclarationID
			/// Whether a type above the declaration, in the tree, declares the label of `ownBuilder`.
			let isOwnBuilderHidden: Bool
		}
		var forms = [String: [(property: Property, isOnlyIfAvailable: Bool)]]()
		var receivesOwnBuilder = false
		var pending = [Visit(declaration: fill, isOwnBuilderHidden: ownBuilder == nil)]
		var visited = Set(pending)
		while let visit = pending.popLast() {
			let scope = world.scope(of: visit.declaration)
			let isOwnBuilderHidden = visit.isOwnBuilderHidden
				|| scope.propertiesToDeclare.contains { $0.label == ownBuilder?.label }
				|| scope.instantiable.forwardedReceivableProperties.contains { $0.label == ownBuilder?.label }
			for dependency in scope.instantiable.dependencies {
				let received: Property
				let isReceivedOnlyIfAvailable: Bool
				switch dependency.source {
				case let .received(onlyIfAvailable):
					received = dependency.property
					isReceivedOnlyIfAvailable = onlyIfAvailable
				case let .aliased(fulfillingProperty, _, onlyIfAvailable):
					received = fulfillingProperty
					isReceivedOnlyIfAvailable = onlyIfAvailable
				case .instantiated, .forwarded:
					continue
				}
				if labels.contains(received.label) {
					forms[received.label, default: []].append((received, isReceivedOnlyIfAvailable))
				}
				if !isOwnBuilderHidden, received.label == ownBuilder?.label {
					receivesOwnBuilder = true
				}
			}
			for child in world.edges(from: visit.declaration) {
				let childVisit = Visit(declaration: child, isOwnBuilderHidden: isOwnBuilderHidden)
				if visited.insert(childVisit).inserted {
					pending.append(childVisit)
				}
			}
		}
		GenerationWork.record(visited.count, by: .readingFormsBeneathFill)
		return (forms, receivesOwnBuilder)
	}
}
