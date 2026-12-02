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
	/// The claim of `declaration` where it is a node whose type receives a property only if available or declares a rename:
	/// of kind `receivesOnlyIfAvailable`, discharging `onlyIfAvailable` and `renameOrHole` (a hole its scope declares is a
	/// node of its own, `seamHoleClaim(of:in:)`), and the refusal of the wrapper it is built in, which its record reads of
	/// the node (`wrapperRefusalsDischarged(of:in:)`); `nil` for any other node.
	static func receivesOnlyIfAvailableClaim(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordCallSources & NodeRecordLoopFacts) -> NodeRecordClaim? {
		guard world.kind(of: declaration) != .alias, world.kind(of: declaration) != .hole else { return nil }
		let scope = world.scope(of: declaration)
		let declaresRename = scope.propertiesToGenerate.contains {
			if case .aliased = $0 {
				true
			} else {
				false
			}
		}
		guard declaresRename || scope.instantiable.dependencies.contains(where: { $0.source == .received(onlyIfAvailable: true) }) else { return nil }
		return NodeRecordClaim(kind: .receivesOnlyIfAvailable, discharges: wrapperRefusalsDischarged(of: declaration, in: world).union([.onlyIfAvailable, .renameOrHole]), refusals: [])
	}

	/// The record of `declaration`'s place in `variant`, a node of kind `receivesOnlyIfAvailable`: a `builtByInitializer`
	/// record whose construction is passed `nil` for each receive only if available `answers` finds unavailable there, and
	/// the instance of each of `lazilyInstantiatedInstanceProperties`, those the variant's key says a lazy wrapper answers
	/// (`lazilyInstantiatedInstanceProperties(of:variant:in:)`), and of each wrapper a seam's root holds a parameter in that
	/// is the nearest declaration of a receive (`OnlyIfAvailableAnswers.rootWrappersInstancesRead(by:)`).
	static func receivesOnlyIfAvailableRecord(
		of declaration: DeclarationID,
		variant: VariantID,
		in world: some NodeRecordVariantFacts,
		answers: OnlyIfAvailableAnswers,
		fillDeclarations: [Property]? = nil,
		cycleParameterLabels: Set<String> = [],
		enclosingFunctionParameterLabels: Set<String> = [],
		lazilyInstantiatedInstanceProperties: Set<Property>,
		typesDeclaredEscaping: Set<TypeDescription>,
		children: [GeneratedCode],
	) throws(NodeRecordRefusal) -> BuiltPlaceRecord {
		let unavailableProperties: Set<Property>
		// A member of a cycle reads a label its function takes as a cycle parameter from that parameter, which the call that
		// sees the root's wrapper passes the instance of (`cycleArguments`), so the body reads no wrapper's instance for it.
		var instanceProperties = lazilyInstantiatedInstanceProperties.union(answers.rootWrappersInstancesRead(by: variant)).filter { !cycleParameterLabels.contains($0.label) && !enclosingFunctionParameterLabels.contains($0.label) }
		if let fillDeclarations {
			// A fill's tree is handed what its function binds, takes and captures, and nothing else of the world above it:
			// each receive only if available reads the declaration of its label there, in the form it reads, or is passed
			// `nil`.
			// A rename only if available inside a fill is not answered here yet: the tree's fill keeps it.
			guard !world.scope(of: declaration).instantiable.dependencies.contains(where: { dependency in
				if case .aliased(fulfillingProperty: _, erasedToConcreteExistential: _, onlyIfAvailable: true) = dependency.source {
					true
				} else {
					false
				}
			}) else { throw NodeRecordRefusal.onlyIfAvailable }
			var unavailableInFill = Set<Property>()
			for dependency in world.scope(of: declaration).instantiable.dependencies where dependency.source == .received(onlyIfAvailable: true) {
				if let declared = fillDeclarations.first(where: { $0.label == dependency.property.label }) {
					if declared.propertyType.isLazilyInstantiated, !dependency.property.propertyType.isLazilyInstantiated {
						// A value held in a `LazilyInstantiated` is read through its instance, and through an optional one's
						// optionally (`token?.instance`), as the tree's fill reads what its function takes.
						// A member of a cycle reads a label its function takes as a cycle parameter from that parameter, and a
						// place inside the function a cycle closes on reads the function's parameter of the label.
						if !cycleParameterLabels.contains(dependency.property.label), !enclosingFunctionParameterLabels.contains(dependency.property.label) {
							instanceProperties.insert(declared.typeDescription.isOptional ? dependency.property.asUnwrappedProperty.asOptionalProperty : dependency.property.asUnwrappedProperty)
						}
					} else {
						// A declaration of the label in no form the receive reads, which the tree answers by what else is in
						// scope where the fill runs, is not answered here yet.
						guard !CycleParameter.forms(providedBy: declared).isDisjoint(with: dependency.property.formsReadByOnlyIfAvailableReceive) else { throw NodeRecordRefusal.onlyIfAvailable }
					}
				} else {
					// A value the world answers above the fill that the fill is not handed, such as a wrapper that rebinds
					// itself around the call, is one the tree's fill captures where it is in scope: a shape this record does
					// not make.
					guard answers.unavailableProperties(of: variant).contains(dependency.property) else { throw NodeRecordRefusal.onlyIfAvailable }
					unavailableInFill.insert(dependency.property)
				}
			}
			unavailableProperties = unavailableInFill
		} else {
			// A member of a cycle reads a label its function takes as a cycle parameter from that parameter, which each call
			// passes as it sees it.
			unavailableProperties = answers.unavailableProperties(of: variant).filter { !cycleParameterLabels.contains($0.label) }
		}
		return try builtByInitializerRecord(
			of: declaration,
			variant: variant,
			in: world,
			unavailableProperties: unavailableProperties,
			lazilyInstantiatedInstanceProperties: instanceProperties,
			typesDeclaredEscaping: typesDeclaredEscaping,
			children: children,
		)
	}

	/// What the function of the fill `declaration` builds declares for its tree, where `declaration` fills a place of a seam
	/// its parent calls whose records are made (`FilledCallRecords`): the values of its case it binds, what it takes after
	/// them, and the caller's declarations its tree reads; `nil` for any other node.
	/// - Throws: `NodeRecordRefusal.onlyIfAvailable` where the fills of two cases the node fills declare a label a receive
	///   only if available of its type reads in different forms, or one does and the other does not: the call lays the node
	///   out once for all of them (`filledSeamCallRecord`), where the tree writes each fill's own. `NodeRecordRefusal.fill`
	///   where a fill of the call reads a value the call's parent builds after the call.
	static func fillDeclarations(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts & NodeRecordWholeWorldFacts, filledCalls: inout FilledCallRecordsMemo) throws(NodeRecordRefusal) -> [Property]? {
		guard world.construction(of: declaration) == .fill else { return nil }
		let labelsRead = Set(world.scope(of: declaration).instantiable.dependencies.filter { $0.source == .received(onlyIfAvailable: true) }.map(\.property.label))
		var declarationsOfEachFill = [[Property]]()
		for parent in world.parents(of: declaration).map(\.parent) {
			guard case let .success(records) = filledCalls.records(of: parent, in: world) else { continue }
			// Once for each call, however many of its fills receive a value only if available.
			let surroundings = filledCalls.surroundings(of: parent, records: records, in: world)
			guard !surroundings.fillReadsValueBuiltAfterCall else { throw .fill }
			let labelsBeingBuilt = surroundings.labelsBeingBuilt
			for fill in records.fills where fill.facts.declaration == declaration {
				let facts = fill.facts
				let boundLabels = Set(facts.bound)
				let fields = facts.takesPayloadFields
					? facts.memberParameters
					: (facts.hole.enumPlace?.values ?? facts.hole.fields).filter { boundLabels.contains($0.property.label) } + facts.parametersTaken
				// A caller's declaration the call is built inside of is still being built where the fill runs: the tree hands a
				// receive of it only if available a rebinding, which this record does not make.
				guard !fill.callerDeclarations.contains(where: { labelsBeingBuilt.contains($0.label) && labelsRead.contains($0.label) }) else { throw .onlyIfAvailable }
				declarationsOfEachFill.append(fields.map(\.property) + fill.callerDeclarations.filter { !labelsBeingBuilt.contains($0.label) })
			}
		}
		guard let first = declarationsOfEachFill.first else { return nil }
		let firstRead = Set(first.filter { labelsRead.contains($0.label) })
		guard declarationsOfEachFill.allSatisfy({ Set($0.filter { labelsRead.contains($0.label) }) == firstRead }) else { throw .onlyIfAvailable }
		return first
	}
}

/// Which receives only if available each variant of a world is passed `nil` for: those whose label's nearest declaration
/// on the variant's path provides no form the receive reads, is still being built there, or is built after the branch
/// that leads to the variant (`TypeFactsEdge.buildPosition`), as `NearestDeclarations.resolvingBinding(of:)` and the
/// `propertiesGeneratedLater` a scope's children are generated with find them for today's tree.
///
/// Rule 1 of the per-type facts keys a read only if available alike whether it is `nil` or a value, so one variant can be
/// called where the read is `nil` and where it is a value. Such a variant reads the value: its function takes the label
/// as one optional parameter, and the call that finds no declaration passes `nil` (`context(merging:with:isMockWorld:renamedLabels:comparesEveryLabel:comparing:)`). A member of
/// a production cycle does so only where its function takes each such label as a parameter (`TypeFactsOutcome.parameter`);
/// a mock's, like any other, whose calls around the cycle hand the parameter on. So does a variant one call of which
/// sees a declaration and another that declaration's optional form, as beneath a mock root's override of a receive only
/// if available and beneath a type that instantiates the label. Two calls see a label alike where every read of the
/// variant's tree from above answers it as `nil` or by a key of the variant (`TypeFactsOutcome.none`, `.keysVariant`)
/// and every receive only if available of it finds the same declaration at both calls, whatever else each call
/// declares of it, and where their declarations differ only in that one call's children hide a
/// declaration above (`Binding.State.hiddenAvailable`), which no read is given. A world in which two calls of one variant
/// see declarations of one label that differ otherwise is refused (`onlyIfAvailableAnsweredApart`). Only the labels some
/// receive only if available reads are followed, so a world without one costs nothing.
///
/// Holds, per variant, the set of the properties it is passed `nil` for, for as long as the world's records are made.
///
/// A bridge: a private copy of the facts' rule of which declaration answers a read (the nearest above, bound before the
/// edge). Rule 1 keys a read only if available alike whether it is `nil` or a value, but the facts hand each call
/// whether it finds a value there: the call's source of the read (`TypeFactsWorld.sources(ofCall:of:)`) is none exactly
/// where this finds the receive unavailable (type facts check 37). It goes in the change that has records read those
/// sources instead.
struct OnlyIfAvailableAnswers: Sendable {
	/// - Parameters:
	///   - world: A world each of whose nodes is of a kind `NodeRecords` makes, off every cycle.
	///   - rootParameters: A seam's parameters, which its root is handed as the nearest declarations of their labels
	///     (`DependencyTreeGenerator.seamRootDeclarations(of:seamRoot:)`), or what a mock root's body is declared inside,
	///     the parameters of `mock()` and the overrides it binds before its nodes; empty for any other root.
	///   - rootLazilyInstantiatedInstanceProperties: The instances a seam's root reads through the `LazilyInstantiated`
	///     wrappers it holds or is handed (`DependencyTreeGenerator.RootScopeInfo.SeamTree.rootLazilyInstantiatedInstanceProperties`);
	///     empty for any other root.
	///   - receivesPassedNil: By variant, the receives only if available a mock root's variant is passed `nil` for whatever
	///     the declarations above it bind (`NodeRecords.MockNamesReadApart.receivesPassedNil`), unless a sibling built
	///     before it declares the property or its unwrapped form, which it then reads, as the walk does
	///     (`ScopeGenerator.unavailableProperties(isGeneratedBefore:propertiesGeneratedLater:)`); empty for any other root.
	init(world: some NodeRecordWholeWorld, rootParameters: [Property] = [], rootLazilyInstantiatedInstanceProperties: Set<Property> = [], receivesPassedNil: [Set<Property>] = []) throws(NodeRecordRefusal) {
		var labels = Set<String>()
		// By label, the properties receives only if available read, which the facts' reads do not list: each call hands
		// such a receive the declaration it finds, so calls that differ there are compared whatever the outcomes say.
		var receivesOnlyIfAvailableByLabel = [String: Set<Property>]()
		// The labels a rename only if available is fulfilled by.
		var renamedLabels = Set<String>()
		// The properties the world's types receive only if available.
		var receivesOnlyIfAvailable = Set<Property>()
		let holdsHoleOrFill = (0..<Int32(world.declarationCount)).contains { declaration in
			world.kind(of: declaration) == .hole || world.edgeFacts(from: declaration).contains(where: \.isFill)
		}
		// A seam's call spells one argument for every place of its variant, and a world with a hole or a fill writes the
		// places beneath them from its sites' code, so neither world merges declarations its calls see apart.
		let comparesEveryLabel = holdsHoleOrFill || (0..<Int32(world.declarationCount)).contains { world.construction(of: $0) == .seamCall }
		for declaration in 0..<Int32(world.declarationCount) where world.kind(of: declaration) != .alias && world.kind(of: declaration) != .hole {
			for dependency in world.scope(of: declaration).instantiable.dependencies {
				switch dependency.source {
				case .received(onlyIfAvailable: true):
					labels.insert(dependency.property.label)
					receivesOnlyIfAvailableByLabel[dependency.property.label, default: []].insert(dependency.property)
					receivesOnlyIfAvailable.insert(dependency.property)
				case let .aliased(fulfillingProperty, _, onlyIfAvailable: true):
					labels.insert(fulfillingProperty.label)
					renamedLabels.insert(fulfillingProperty.label)
				case .instantiated, .forwarded, .received(onlyIfAvailable: false), .aliased(_, _, onlyIfAvailable: false):
					break
				}
			}
		}
		var unavailablePropertiesByVariant = [Set<Property>](repeating: [], count: world.variantCount)
		var renameBindingByVariant = [RenameBinding?](repeating: nil, count: world.variantCount)
		var receivesReadingRootWrappersInstanceByVariant = [Set<Property>](repeating: [], count: world.variantCount)
		followedLabels = labels
		guard !labels.isEmpty else {
			oneVariantsAnswers = nil
			self.unavailablePropertiesByVariant = unavailablePropertiesByVariant
			self.renameBindingByVariant = renameBindingByVariant
			self.receivesReadingRootWrappersInstanceByVariant = receivesReadingRootWrappersInstanceByVariant
			variantsPinningReceiveByVariant = []
			return
		}
		// Whether some call hands each receive a value, read from the facts' source of each call. The facts seed nothing of
		// what a mock root binds, so a mock root's world still reads the declarations this walk finds (below).
		let callSources: OnlyIfAvailableCallSources? = world.isMockWorld ? nil : OnlyIfAvailableCallSources(world: world, receives: receivesOnlyIfAvailable, rootParameters: rootParameters)
		// What each variant's construction sees of each followed label: what the call that reaches it sees, with the
		// declarations of the node that calls it, in the order that node builds its children.
		var contextByVariant = [[String: [Binding]]?](repeating: nil, count: world.variantCount)
		// A seam's parameters, and what a mock root binds before its nodes, are available throughout the tree, each the
		// nearest declaration of its label.
		var rootContext = [String: [Binding]]()
		for parameter in rootParameters where labels.contains(parameter.label) {
			// A deferred parameter is held in a wrapper of its own, and a wrapper parameter offers its instance.
			let instanceProperty = parameter.asLazilyInstantiatedInstancePropertyOfDeclaredBinding ?? parameter.asUnwrappedProperty
			let rootWrappersInstance = rootLazilyInstantiatedInstanceProperties.contains(instanceProperty) ? instanceProperty : nil
			rootContext[parameter.label, default: []].append(Binding(property: parameter, state: .available, rootWrappersInstance: rootWrappersInstance))
		}
		contextByVariant[Int(world.rootVariant)] = rootContext
		// By variant, whether a sibling built before some call of it declares each receive it is otherwise passed `nil` for.
		var siblingDeclaresReceivePassedNilByVariant = [[Property: Bool]](repeating: [:], count: receivesPassedNil.count)
		// By variant, for each such receive, the variants whose calls of it see no such sibling: where another call sees one,
		// the receive reads the name apart, and each of these binds that name to `nil` for the calls it makes, as a variant
		// whose required receive pins it does (`MockNamesReadApart.bindNamesToNil(beneathPinsFoundBy:in:)`).
		var callersSeeingNoSiblingByVariant = [[Property: Set<VariantID>]](repeating: [:], count: receivesPassedNil.count)
		// By variant, for each label a required receive pins from above in some place of the mock
		// (`MockRootNames.pinsFromAbove(label:)`), what the required receives above each call of the variant read while the
		// mock root's binding is the label's nearest declaration, one entry per set of calls that read alike: each pins that
		// binding to its form for the receives only if available beneath it
		// (`NearestDeclarations.recordRequiredReceives(of:reading:)`). A label a node between declares on the way to every
		// call has no entry. Each label is kept on its own, so a variant holds as many entries as its calls read one label
		// in different ways, never one per combination of labels, and an entry keeps only the nearest variant whose
		// receive reads each set of properties.
		var pinsByVariant = [[String: Set<Set<Pin>>]](repeating: [:], count: world.variantCount)
		// By variant, the receives only if available that only some calls of it are beneath a pin of, each with those pins.
		var pinsOfReceiveByVariant = [[Property: Set<Pin>]](repeating: [:], count: world.variantCount)
		let pinnedLabels = world.isMockWorld ? labels.filter { world.rootLevelNames.pinsFromAbove(label: $0) } : []
		for label in pinnedLabels {
			pinsByVariant[Int(world.rootVariant)][label] = [[]]
		}
		// By variant, the receives only if available of the types above it, by label, that no type between declares again:
		// what the nearest declaration of a label is where the walk reaches a rename beneath them.
		var onlyIfAvailableReceivesAboveByVariant = [[String: Set<Property>]](repeating: [:], count: world.variantCount)
		// By variant, the followed labels some read of its tree from above takes a value of: every call hands the others alike.
		// Built once from the facts' outcomes, read for each call of the variant after its first.
		let labelsReadByValueByVariant = (0..<Int32(world.variantCount)).map { Self.labelsReadByValue(of: $0, among: labels, in: world) }
		// By variant, the followed labels some read of its tree from above takes through a rename only if available.
		let labelsReadThroughRenameByVariant = (0..<Int32(world.variantCount)).map { Self.labelsReadThroughRename(of: $0, among: labels, in: world) }
		// By variant, in a mock's world, for each followed label, the callers whose calls see it only hidden (`true`) and
		// those whose calls see it (`false`) (`isHidden(atOneCallOf:_:)`).
		var callersByHiddenByVariant = [[String: [Bool: Set<VariantID>]]](repeating: [:], count: world.isMockWorld ? world.variantCount : 0)
		var variantsToVisit = [world.rootVariant]
		while let variant = variantsToVisit.popLast() {
			let declaration = world.declaration(of: variant)
			// A rename or a hole is a leaf of the scope that declares it, which reads for it (below).
			guard let callContext = contextByVariant[Int(variant)], world.kind(of: declaration) != .alias, world.kind(of: declaration) != .hole else { continue }
			let scope = world.scope(of: declaration)
			// A member of a loop of builders begins its builder function by binding each member it makes again
			// (`NodeRecords.loopRebindings(of:functionName:cycleParameters:in:mockLoopLevels:ownFunctionArguments:enteredSlots:)`), so its construction and everything inside it read those bindings.
			var context = callContext
			for property in world.madeAgainProperties(of: variant) where labels.contains(property.label) {
				context[property.label] = [Binding(property: property, state: .available)]
			}
			// Inside the node's builder function, its forwarded properties are the nearest declarations of their labels.
			// A mock root binds its children on one level with what `mock()` takes and binds before them, each form of a label
			// under a name of its own, so no child of the root hides another declaration of its label there.
			let bindsLevelBesideParameters = variant == world.rootVariant && world.isMockWorld
			var contextInside = context
			// A mock root's forwarded properties are parameters of `mock()`, which `rootParameters` hold beside every other
			// value `mock()` binds under the label or apart from it.
			for dependency in scope.instantiable.dependencies where dependency.source == .forwarded && labels.contains(dependency.property.label) && !bindsLevelBesideParameters {
				contextInside[dependency.property.label] = [Binding(property: dependency.property, state: .available)]
			}
			// So is each dependency its type instantiates that its scope does not build, which a mock is passed as a parameter
			// of `mock()` before any node is built (`Scope.propertiesToDeclare`); a production root's world holds none. A
			// mock root's own is one more value `mock()` binds beside the others of its label, each under a name of its own,
			// so it hides none of them: an override of another form of the label is still read beneath it.
			for dependency in scope.instantiatedDependenciesNotGenerated where labels.contains(dependency.property.label) {
				let binding = Binding(property: dependency.property, state: .available)
				if bindsLevelBesideParameters {
					contextInside[dependency.property.label] = (contextInside[dependency.property.label] ?? []).filter { $0 != binding } + [binding]
				} else {
					contextInside[dependency.property.label] = [binding]
				}
			}
			// A variant is read again where a later call answers a label its first call did not.
			unavailablePropertiesByVariant[Int(variant)] = []
			pinsOfReceiveByVariant[Int(variant)] = [:]
			let calls = world.calls(of: variant)
			let edges = world.edges(from: declaration)
			let positionByEdgeIndex = world.edgeFacts(from: declaration).map(\.buildPosition)
			// The records of a filled seam call, made once for the call rather than once for each fill it builds. A call of a
			// public mock has records of another kind (`PublicMockFilledCallRecords`), which a seam call's never make.
			let filledCallRecords: FilledCallRecords? = if NodeRecordsObservation.recordsFilledCalls, world.construction(of: declaration) == .seamCall, calls.contains(where: { world.construction(of: world.declaration(of: $0)) == .fill }), case let .success(records) = world.filledCallRecords(of: declaration) {
				records
			} else {
				nil
			}
			for (edgeIndex, callee) in calls.enumerated() {
				var calleeContext = contextInside
				// The node's children are the nearest declarations of their labels, each built before, during or after the
				// call's branch.
				var childBindingsByLabel = [String: [Binding]]()
				for (siblingEdgeIndex, sibling) in edges.enumerated() {
					guard let property = world.property(of: sibling), labels.contains(property.label) else { continue }
					let state: Binding.State = if siblingEdgeIndex == edgeIndex {
						.beingBuilt
					} else if positionByEdgeIndex[siblingEdgeIndex] < positionByEdgeIndex[edgeIndex] {
						.available
					} else {
						.builtLater
					}
					childBindingsByLabel[property.label, default: []].append(Binding(property: property, state: state))
				}
				for (label, bindings) in childBindingsByLabel {
					calleeContext[label] = Self.bindingsSeenByCall(amongChildren: bindings, inside: contextInside[label], besideParameters: bindsLevelBesideParameters, isMockWorld: world.isMockWorld)
				}
				var calleeIsReadAgain = false
				if receivesPassedNil.indices.contains(Int(callee)) {
					for property in receivesPassedNil[Int(callee)] {
						let siblingDeclaresIt = childBindingsByLabel[property.label, default: []].contains {
							$0.state == .available && ($0.property == property || $0.property == property.asUnwrappedProperty)
						}
						if siblingDeclaresIt {
							// The variant, read before as passed `nil` for the receive, reads it again.
							if siblingDeclaresReceivePassedNilByVariant[Int(callee)].updateValue(true, forKey: property) != true {
								calleeIsReadAgain = true
							}
						} else {
							siblingDeclaresReceivePassedNilByVariant[Int(callee)][property] = siblingDeclaresReceivePassedNilByVariant[Int(callee)][property] ?? false
							callersSeeingNoSiblingByVariant[Int(callee)][property, default: []].insert(variant)
						}
					}
				}
				if !pinnedLabels.isEmpty, !Self.reusesFunctionOfCycleEntry(callee, from: declaration, in: world) {
					// The node's own declarations of a label hide the mock root's binding from everything it builds, and its
					// required receives pin that binding for them; a mock root's own pin nothing in the children it promotes.
					// The mock root's children are its bindings.
					let declaredLabels = bindsLevelBesideParameters ? [] : Set(edges.compactMap { world.property(of: $0)?.label })
						.union(scope.instantiable.dependencies.filter { $0.source == .forwarded }.map(\.property.label))
						.union(scope.instantiatedDependenciesNotGenerated.map(\.property.label))
					let pinsNothing = variant == world.rootVariant && (world.property(of: world.declaration(of: callee)).map { world.rootLevelNames.promotes($0) } ?? false)
					let requiredReceives = pinsNothing ? [] : DependencyTreeGenerator.propertiesReadByRequiredReceivesFromAbove(of: scope.instantiable, publicMockCall: scope.publicMockCall)
					for (label, pinsOfCalls) in pinsByVariant[Int(variant)] where !declaredLabels.contains(label) {
						for var pinsAbove in pinsOfCalls {
							for requiredReceive in requiredReceives where requiredReceive.label == label {
								pinsAbove = pinsAbove.filter { $0.propertiesRead != requiredReceive.propertiesRead }
								pinsAbove.insert(Pin(
									propertiesRead: requiredReceive.propertiesRead,
									variant: variant,
									isMadeAfterMockRootsBinding: variant == world.rootVariant && (calleeContext[label] ?? []).contains { $0.state == .available },
								))
							}
							if pinsByVariant[Int(callee)][label, default: []].insert(pinsAbove).inserted {
								calleeIsReadAgain = true
							}
						}
					}
				}
				var receivesAboveCallee = onlyIfAvailableReceivesAboveByVariant[Int(variant)]
				for edge in edges {
					if let property = world.property(of: edge) {
						receivesAboveCallee[property.label] = nil
					}
				}
				for dependency in scope.instantiable.dependencies where dependency.source == .forwarded {
					receivesAboveCallee[dependency.property.label] = nil
				}
				for dependency in scope.instantiable.dependencies where dependency.source == .received(onlyIfAvailable: true) {
					receivesAboveCallee[dependency.property.label] = [dependency.property]
				}
				onlyIfAvailableReceivesAboveByVariant[Int(callee)].merge(receivesAboveCallee) { $0.union($1) }
				// A fill's body is a function of its own, which declares what the fill binds, takes and captures around it
				// (`FilledCallRecords.Fill.outerDeclarations`).
				if world.construction(of: world.declaration(of: callee)) == .fill, let fill = filledCallRecords?.fills.first(where: { $0.facts.declaration == world.declaration(of: callee) }) {
					for property in fill.outerDeclarations where labels.contains(property.label) {
						calleeContext[property.label] = [Binding(property: property, state: .available)]
					}
				}
				// Two variants of one type the type key lays out as one function, which makes one call of the callee for both: where
				// one sees the label only hidden and the other sees it, that call cannot answer each apart.
				if world.isMockWorld, !world.isOnCycle(declaration), !world.isOnCycle(world.declaration(of: callee)) {
					let callerType = scope.instantiable.concreteInstantiable
					for (label, bindings) in calleeContext {
						let isHidden = Self.isHidden(bindings)
						callersByHiddenByVariant[Int(callee)][label, default: [:]][isHidden, default: []].insert(variant)
						guard !(callersByHiddenByVariant[Int(callee)][label]?[!isHidden] ?? []).contains(where: { $0 != variant && world.scope(of: world.declaration(of: $0)).instantiable.concreteInstantiable == callerType }) else {
							throw .onlyIfAvailableAnsweredApart
						}
					}
				}
				if let existingContext = contextByVariant[Int(callee)] {
					// The labels the calls hand the variant apart: those some read takes a value of, and those a receive only if
					// available finds another declaration of at one call than at the other.
					// A call into or out of a member of a production cycle also compares a label a rename only if available is
					// fulfilled by that one call declares, if only hidden, and the other does not: the tree writes each entry of the
					// cycle apart there, and no read of the rename keys a cycle member's entries apart.
					let renamedLabelsOneCallDeclares = !world.isMockWorld && (world.isOnCycle(world.declaration(of: callee)) || world.isOnCycle(declaration)) ? renamedLabels.intersection(Set(existingContext.keys).symmetricDifference(calleeContext.keys)) : []
					let labelsCompared = labelsReadByValueByVariant[Int(callee)].union(Self.labelsReceivedApart(by: existingContext, and: calleeContext, receivesOnlyIfAvailableByLabel: receivesOnlyIfAvailableByLabel))
						// A production world binds a rename only if available by one statement for every call, where its scope is
						// built, so a label a rename above the variant is fulfilled by and one call sees is compared, unless the
						// variant's tree, or its caller's, reads it through a rename, whose read keys the calls apart.
						.union(world.isMockWorld ? [] : renamedLabels.intersection(Self.labelsSeen(in: existingContext).symmetricDifference(Self.labelsSeen(in: calleeContext))).subtracting(labelsReadThroughRenameByVariant[Int(callee)]).subtracting(labelsReadThroughRenameByVariant[Int(variant)]))
						.union(renamedLabelsOneCallDeclares)
					// In a production world a declaration only hidden is no answer: it gives a read nothing.
					var labelsOneCallAnswers = world.isMockWorld ? Set(existingContext.keys).symmetricDifference(calleeContext.keys) : Self.labelsSeen(in: existingContext).symmetricDifference(Self.labelsSeen(in: calleeContext)).union(renamedLabelsOneCallDeclares)
					// In a mock's world, a call that sees a declaration of a label only hidden by a child its caller builds after
					// it, or by the one it builds, sees none, which it is passed as `nil` (`context(merging:with:…)`).
					if world.isMockWorld {
						var labelsSeenHiddenAtOneCall = Set<String>()
						for (label, bindings) in existingContext where calleeContext[label].map({ Self.isHidden(bindings) != Self.isHidden($0) }) ?? false {
							labelsOneCallAnswers.insert(label)
							let hiddenBindings = Self.isHidden(bindings) ? bindings : calleeContext[label] ?? []
							if hiddenBindings.contains(where: \.isHiddenByScopeBeingBuilt) {
								labelsSeenHiddenAtOneCall.insert(label)
							}
						}
						// The variant's one function is declared where the call that sees the label is made, and every other call
						// of it calls that function, so a read beneath it would find the declaration that a scope still being built
						// around the other call hides from the walk's copy, which passes `nil` there (corpus seed 21, where the
						// callers are of two types). A declaration a later sibling hides the layout passes `nil` for
						// (`hidesDeclarationsAboveLaterOnes`). Unless the function, or the caller's function it is called in, takes
						// each such label from its calls as a parameter, the world is refused.
						guard labelsSeenHiddenAtOneCall.allSatisfy({ Self.takesAsParameter($0, callee, in: world) || Self.takesAsParameter($0, variant, in: world) }) else {
							throw .onlyIfAvailableAnsweredApart
						}
					}
					labelsOneCallAnswers.formIntersection(labelsCompared)
					// A rename only if available is bound where its scope is built, to the declaration or to `nil`, by one
					// statement for every call, so in a production world a label one fulfills is not taken as a parameter. A
					// mock's world takes it as one where the call is made in a cycle member's function or calls one, or where
					// the variant's function takes the label from above as a parameter (`TypeFactsOutcome.parameter`): each call
					// passes its own answer, `nil` where it sees no declaration, and the statement reads the parameter. Anywhere
					// else the statement is made from the variant's merged context and would bind `nil` where a call sees the
					// declaration, so the world is refused.
					// A world with a hole or a fill writes the places beneath them from its sites' code, which passes `nil` where
					// one call sees no declaration, so it takes no such parameter either.
					// A member of a production cycle takes what its calls answer as its cycle parameters, whose rows are made per
					// call: each call passes what it sees, so a label one call answers is merged where the member's function takes
					// it as a parameter, and refused where the function captures it.
					let cycleMemberTakesLabels = world.isMockWorld || !world.isOnCycle(world.declaration(of: callee)) || Self.takesAsParameters(labelsOneCallAnswers, callee, in: world)
					guard labelsOneCallAnswers.isEmpty || (!holdsHoleOrFill && cycleMemberTakesLabels && ((world.isMockWorld && (world.isOnCycle(declaration) || world.isOnCycle(world.declaration(of: callee)) || Self.takesAsParameters(labelsOneCallAnswers.intersection(renamedLabels), callee, in: world))) || renamedLabels.isDisjoint(with: labelsOneCallAnswers))) else {
						throw .onlyIfAvailableAnsweredApart
					}
					let mergedContext = try Self.context(merging: existingContext, with: calleeContext, isMockWorld: world.isMockWorld, renamedLabels: renamedLabels, comparesEveryLabel: comparesEveryLabel, comparing: labelsCompared)
					// A call that answers a label another call does not: the variant, and everything it calls, is read again.
					guard mergedContext != existingContext || calleeIsReadAgain else { continue }
					contextByVariant[Int(callee)] = mergedContext
					variantsToVisit.append(callee)
				} else {
					contextByVariant[Int(callee)] = calleeContext
					variantsToVisit.append(callee)
				}
			}
			for dependency in scope.instantiable.dependencies where dependency.source == .received(onlyIfAvailable: true) {
				if receivesPassedNil.indices.contains(Int(variant)),
				   receivesPassedNil[Int(variant)].contains(dependency.property),
				   siblingDeclaresReceivePassedNilByVariant[Int(variant)][dependency.property] != true
				{
					unavailablePropertiesByVariant[Int(variant)].insert(dependency.property)
				} else {
					let pinning = try Self.pins(of: dependency, among: pinsByVariant[Int(variant)][dependency.property.label] ?? [])
					if pinning.isPinnedAtEveryCall {
						unavailablePropertiesByVariant[Int(variant)].insert(dependency.property)
					} else {
						// In a production or seam world, the receive is passed `nil` only where no call hands it a value: its
						// function reads the label, and each call spells what its own look-up finds.
						// A seam's call spells one argument for every place of its variant, from what this walk finds.
						let binding = Self.declaration(reading: dependency.property, in: context)
						let callHandsValue = world.construction(of: declaration) == .seamCall ? nil : callSources?.someCallHandsValue(to: dependency.property, of: variant)
						if callHandsValue ?? (binding != nil) {
							if let binding, try binding.readsRootWrappersInstance(dependency.property) {
								receivesReadingRootWrappersInstanceByVariant[Int(variant)].insert(dependency.property)
							}
							if !pinning.pins.isEmpty {
								pinsOfReceiveByVariant[Int(variant)][dependency.property] = pinning.pins
							}
						} else {
							unavailablePropertiesByVariant[Int(variant)].insert(dependency.property)
						}
					}
				}
			}
			// A rename only if available is bound from a property its scope creates, whatever order it is built in, else from
			// a child its node builds that its scope does not create, a dependency a mock root promotes, where that child is
			// built before the rename, else from the nearest declaration above the scope, or to `nil` (`Scope`'s
			// `aliasBindings`).
			for (edgeIndex, (callee, renameDeclaration)) in zip(calls, edges).enumerated() where world.kind(of: renameDeclaration) == .alias {
				for dependency in scope.instantiable.dependencies where dependency.property == world.property(of: renameDeclaration) {
					guard case let .aliased(fulfillingProperty, _, onlyIfAvailable: true) = dependency.source else { continue }
					let binding: Binding?
					// A rename the mock passes `nil` wherever its type is built, or beneath a required receive above that pins its
					// fulfilling label to a form it cannot read, binds `nil`, as a receive only if available does (below).
					let isPassedNilByMock = receivesPassedNil.indices.contains(Int(variant)) && receivesPassedNil[Int(variant)].contains(fulfillingProperty)
					let pinning = try Self.pins(of: dependency, among: pinsByVariant[Int(callee)][fulfillingProperty.label] ?? [])
					if scope.createdBinding(of: fulfillingProperty) == nil, isPassedNilByMock || pinning.isPinnedAtEveryCall {
						binding = nil
					} else if let createdBinding = scope.createdBinding(of: fulfillingProperty) {
						binding = Binding(property: createdBinding, state: .available)
					} else {
						// The answer of each call decides whether its calls may share one function. One statement binds the
						// rename for every call of its scope's function, from the declaration the calls read, so where a
						// required receive pins its fulfilling label at only some calls, which the walk answers `nil` in a
						// function of their own, no one statement binds what each call answers, and the world is refused.
						guard pinning.pins.isEmpty else { throw .onlyIfAvailableAnsweredApart }
						// A rename that keeps its label is no declaration of it where its own value is read.
						let childBindings = edges.indices.compactMap { siblingEdgeIndex -> Binding? in
							guard world.kind(of: edges[siblingEdgeIndex]) != .alias, let property = world.property(of: edges[siblingEdgeIndex]), property.label == fulfillingProperty.label else { return nil }
							return Binding(property: property, state: positionByEdgeIndex[siblingEdgeIndex] < positionByEdgeIndex[edgeIndex] ? .available : .builtLater)
						}
						// A receive only if available above of the fulfilling label in no form the rename reads is the nearest
						// declaration the records hand the rename's type, where the walk reads the mock's own binding: not laid
						// out here yet.
						guard !childBindings.isEmpty || !(onlyIfAvailableReceivesAboveByVariant[Int(variant)][fulfillingProperty.label] ?? []).contains(where: {
							CycleParameter.forms(providedBy: $0).isDisjoint(with: fulfillingProperty.formsReadByOnlyIfAvailableReceive)
						}) else { throw .onlyIfAvailableAnsweredApart }
						var renameContext = context
						if !childBindings.isEmpty {
							renameContext[fulfillingProperty.label] = childBindings
						}
						binding = Self.declaration(reading: fulfillingProperty, in: renameContext)
					}
					if let binding {
						renameBindingByVariant[Int(callee)] = .bound(fulfillingBindingIsOptional: binding.property.typeDescription.isOptional, fulfillingBindingIsLazyWrapper: binding.property.asLazilyInstantiatedInstanceProperty != nil, readsRootWrappersInstance: try binding.readsRootWrappersInstance(fulfillingProperty))
					} else {
						renameBindingByVariant[Int(callee)] = .boundToNil
						unavailablePropertiesByVariant[Int(variant)].insert(fulfillingProperty)
					}
				}
			}
		}
		oneVariantsAnswers = nil
		self.unavailablePropertiesByVariant = unavailablePropertiesByVariant
		self.renameBindingByVariant = renameBindingByVariant
		self.receivesReadingRootWrappersInstanceByVariant = receivesReadingRootWrappersInstanceByVariant
		var variantsPinningReceiveByVariant = pinsOfReceiveByVariant.map { $0.mapValues { Set($0.map(\.variant)) } }
		for (variant, callersByProperty) in callersSeeingNoSiblingByVariant.enumerated() {
			for (property, callers) in callersByProperty where siblingDeclaresReceivePassedNilByVariant[variant][property] == true {
				// One function serves every call of the variant, and the mock root binds nothing to `nil`: a call it makes beside
				// no such sibling, where another call sees one, is refused.
				guard !callers.contains(world.rootVariant) else { throw .onlyIfAvailableAnsweredApart }
				variantsPinningReceiveByVariant[variant][property, default: []].formUnion(callers)
			}
		}
		self.variantsPinningReceiveByVariant = variantsPinningReceiveByVariant
	}

	/// What a required receive above a call reads of the mock root's binding of a label, which pins that binding to its
	/// form for the receives only if available beneath it.
	private struct Pin: Hashable {
		/// What the required receive reads.
		let propertiesRead: Set<Property>
		/// The variant whose type declares the receive, the nearest one above the call that reads these properties.
		let variant: VariantID
		/// Whether the mock root's own type declares the receive and the pin is made through a call the mock root makes
		/// after it binds the label. The mock root's level holds the binding itself, so no function of its own binds `nil`
		/// for only what it builds: a call made before the binding passes a function beneath the pin `nil`, since the name
		/// is not declared yet (`TypeKeyBody.spelledArgument(_:passing:to:)`), and the mock builds its own children before
		/// what it promotes, but a call made after passes the binding.
		let isMadeAfterMockRootsBinding: Bool
	}

	/// Whether the call of `callee` that `caller` makes closes a cycle on a member its tree enters from off the cycle: the
	/// mock's walk writes that member's function where the cycle is entered and every closing call reuses it, so what the
	/// cycle's required receives pin reaches nothing beneath the call, and the call is read as the entering one.
	private static func reusesFunctionOfCycleEntry(_ callee: VariantID, from caller: DeclarationID, in world: some NodeRecordWholeWorld) -> Bool {
		let calleeDeclaration = world.declaration(of: callee)
		guard world.isOnCycle(caller), world.isOnCycle(calleeDeclaration) else { return false }
		let component = world.component(of: calleeDeclaration)
		return world.component(of: caller) == component && world.parents(of: calleeDeclaration).contains { world.component(of: $0.parent) != component }
	}

	/// Whether `variant`'s function takes every read of its tree of one of `labels` from above as a parameter
	/// (`TypeFactsOutcome.parameter`). A label its tree does not read from above, which a place of its tree declares
	/// before any read, is nothing its calls pass.
	private static func takesAsParameters(_ labels: Set<String>, _ variant: VariantID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordCallSources & NodeRecordLoopFacts) -> Bool {
		zip(world.reads(of: world.declaration(of: variant)), world.outcomes(of: variant)).allSatisfy { read, outcome in
			!labels.contains(world.text(ofLabel: world.read(read).label)) || outcome == .parameter
		}
	}

	/// Whether the function of `variant` reads `label` and takes it from its calls as a parameter
	/// (`TypeFactsOutcome.parameter`) at each read of it.
	private static func takesAsParameter(_ label: String, _ variant: VariantID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordCallSources & NodeRecordLoopFacts) -> Bool {
		let outcomes = zip(world.reads(of: world.declaration(of: variant)), world.outcomes(of: variant)).filter { read, _ in world.text(ofLabel: world.read(read).label) == label }.map(\.1)
		return !outcomes.isEmpty && outcomes.allSatisfy { $0 == .parameter }
	}

	/// How a rename only if available is bound where its scope is built.
	enum RenameBinding: Equatable {
		/// To `nil`: no declaration it reads is available.
		case boundToNil
		/// From the declaration it reads, which may be optional, may be a lazy wrapper, and may be a parameter a seam's root
		/// holds in a `LazilyInstantiated`, whose instance it reads.
		case bound(fulfillingBindingIsOptional: Bool, fulfillingBindingIsLazyWrapper: Bool, readsRootWrappersInstance: Bool)
	}

	/// How `variant`, a rename, is bound: `nil` for a required rename, bound from its fulfilling property.
	func renameBinding(of variant: VariantID) -> RenameBinding? {
		if let oneVariantsAnswers {
			oneVariantsAnswers.variant == variant ? oneVariantsAnswers.renameBinding : nil
		} else {
			renameBindingByVariant[Int(variant)]
		}
	}

	/// What a call sees of a label its caller's children declare as `children`, each built before, during or after the
	/// call's branch, where the caller's construction sees `inside` of it (its own context, or the forwarded property or
	/// dependency its scope does not build that replaces it): on a mock root's level (`besideParameters`), which binds its
	/// children beside what `mock()` binds, every child built before the call, a child built after it being no
	/// declaration the call sees, followed by `inside`; beneath any other node, the nearest of them
	/// (`nearestBindings(_:shadowing:keepsInstantiatorsBuiltLater:)`), which keeps an `Instantiator` not built yet
	/// outside a mock's world. `nil` where it sees none. The rows' walk above a read only if available
	/// (`MockWorldParents`) reads it too, for what each path's call sees.
	static func bindingsSeenByCall(amongChildren children: [Binding], inside: [Binding]?, besideParameters: Bool, isMockWorld: Bool) -> [Binding]? {
		if besideParameters {
			let besideParameters = children.filter { $0.state == .available } + (inside ?? [])
			return besideParameters.isEmpty ? nil : besideParameters
		} else {
			return nearestBindings(children, shadowing: inside, keepsInstantiatorsBuiltLater: !isMockWorld)
		}
	}

	/// What a call sees of a label its caller's children declare as `bindings`, which are nearer than `shadowed`, what the
	/// caller sees of the label: the children built before the call, and, where `keepsInstantiatorsBuiltLater`, each
	/// `Instantiator` not built yet, which a loop of builders may give the read (`declaration(reading:in:)`). A child not built
	/// yet gives a read nothing, so it is left out, and a call that sees only such children sees no declaration (`nil`), as
	/// a call does whose caller declares none; where a declaration above is available, though, the children hide it, which
	/// the mark `hiddenAvailable` keeps. A mock's world keeps no `Instantiator` not built yet: a loop member reads its
	/// loop's builders from its own rebindings (`TypeFactsWorld.madeAgain(from:)`), and a read of one by any other type
	/// finds no declaration, so the call is passed `nil` as a call whose caller declares none is.
	private static func nearestBindings(_ bindings: [Binding], shadowing shadowed: [Binding]?, keepsInstantiatorsBuiltLater: Bool) -> [Binding]? {
		var nearest = bindings.filter { $0.state == .available || (keepsInstantiatorsBuiltLater && $0.property.propertyType.isInstantiator) }
		if !nearest.contains(where: { $0.state == .available }), let hidden = shadowed?.first(where: { $0.state == .available || $0.state == .hiddenAvailable }) {
			nearest.append(Binding(
				property: hidden.property,
				state: .hiddenAvailable,
				rootWrappersInstance: hidden.rootWrappersInstance,
				readsRootWrappersInstanceAtSomeCalls: hidden.readsRootWrappersInstanceAtSomeCalls,
				isHiddenByScopeBeingBuilt: hidden.isHiddenByScopeBeingBuilt || bindings.contains { $0.state == .beingBuilt },
			))
		}
		return nearest.isEmpty ? nil : nearest
	}

	/// The labels of `labels` that some read of `variant`'s tree from above takes a value of: by capture, before a
	/// `@Sendable` function or as a parameter. Every other read of a label is `nil` at every call, or keys the variant,
	/// whose calls all give it one answer.
	private static func labelsReadByValue(of variant: VariantID, among labels: Set<String>, in world: some NodeRecordVariantFacts) -> Set<String> {
		var labelsReadByValue = Set<String>()
		for (read, outcome) in zip(world.reads(of: world.declaration(of: variant)), world.outcomes(of: variant)) where world.read(read).channel.asksAboutLabel {
			switch outcome {
			case .none, .keysVariant:
				break
			case .captured, .readBeforeSendableFunction, .parameter:
				let label = world.text(ofLabel: world.read(read).label)
				if labels.contains(label) {
					labelsReadByValue.insert(label)
				}
			}
		}
		return labelsReadByValue
	}

	/// The labels of `labels` that some read of `variant`'s tree from above takes through a rename only if available
	/// (`ReadChannel.optionalRename`), whose read keys the variant by whether the label is bound.
	private static func labelsReadThroughRename(of variant: VariantID, among labels: Set<String>, in world: some NodeRecordVariantFacts) -> Set<String> {
		var labelsReadThroughRename = Set<String>()
		for read in world.reads(of: world.declaration(of: variant)) where world.read(read).channel == .optionalRename {
			let label = world.text(ofLabel: world.read(read).label)
			if labels.contains(label) {
				labelsReadThroughRename.insert(label)
			}
		}
		return labelsReadThroughRename
	}

	/// The labels a receive only if available finds another declaration of in `existing` than in `other`, or a
	/// declaration in one and none in the other: the tree writes the variant once per answer, unless one optional
	/// parameter carries both (`context(merging:with:isMockWorld:renamedLabels:comparesEveryLabel:comparing:)`).
	private static func labelsReceivedApart(by existing: [String: [Binding]], and other: [String: [Binding]], receivesOnlyIfAvailableByLabel: [String: Set<Property>]) -> Set<String> {
		var labelsReceivedApart = Set<String>()
		for (label, receives) in receivesOnlyIfAvailableByLabel where existing[label] != other[label] {
			if receives.contains(where: { Self.declaration(reading: $0, in: existing) != Self.declaration(reading: $0, in: other) }) {
				labelsReceivedApart.insert(label)
			}
		}
		return labelsReceivedApart
	}

	/// The labels `context` sees a declaration of that is not only hidden (`isHidden(_:)`), which gives a read nothing.
	private static func labelsSeen(in context: [String: [Binding]]) -> Set<String> {
		Set(context.filter { !isHidden($0.value) }.keys)
	}

	/// What a variant sees of each followed label, where one call of it sees `existing` and another `other`. A label one
	/// call sees no declaration of takes what the other call sees: the variant's function takes the label as one optional
	/// parameter, which the call that sees nothing passes `nil` (the engine's `TypeKeyBody.spelledArgument`), so one
	/// variant serves a call that answers a read only if available and a call that does not. Where the calls see
	/// declarations that differ only in that one's is the optional form of the other's, the variant sees the optional
	/// ones, which the same parameter carries. In a mock's world, a label one call sees only hidden by its caller's
	/// children is taken as a label that call sees no declaration of, and a declaration of a label one call sees beside
	/// the declarations both see, such as an `Instantiator` the other call's caller builds after it (`nearestBindings`) or
	/// a form of the label the mock root binds before one call and after the other, is taken as a label is: a read of it
	/// is a parameter the other call passes `nil`. Each merge only adds a label or such a declaration, or makes a
	/// declaration optional, and such a declaration provides no form another declaration of its label provides, so the
	/// result does not depend on the order the calls are met in.
	/// Only `labelsCompared` are compared: no read of the variant's tree takes a value of another label, and every
	/// receive only if available of it finds the same declaration at both calls, so the calls hand it alike.
	///
	/// In a production or seam world, calls that see declarations of a label that differ otherwise see all of them: each
	/// call hands the variant what its own source of the read says (`OnlyIfAvailableCallSources`), so no rule merges
	/// them per call, and the receives read no declaration here. A label a rename only if available is fulfilled by
	/// (`renamedLabels`) is still compared, since a rename is one statement that binds what this walk finds, and so is
	/// every label of a world with a hole or a fill, whose sites' code writes the places beneath them, or with a seam's
	/// call, which spells one argument for every place of its variant (`comparesEveryLabel`).
	/// - Throws: `onlyIfAvailableAnsweredApart` where the two calls see declarations of one label that differ otherwise,
	///   in a mock's world, in a world with a hole, a fill or a seam's call, or of a label a rename only if available
	///   is fulfilled by.
	private static func context(merging existing: [String: [Binding]], with other: [String: [Binding]], isMockWorld: Bool, renamedLabels: Set<String>, comparesEveryLabel: Bool, comparing labelsCompared: Set<String>) throws(NodeRecordRefusal) -> [String: [Binding]] {
		var merged = existing
		// A label not compared keeps what the first call sees: calls that see a rename's fulfilling label declared plain at
		// one and optional at another share the variant, whose rename reads the optional at both, which the comparison of
		// records reads as the same value (`NodeRecordsObservation.fieldDifferences(between:and:)` of a rename).
		for (label, bindings) in other where labelsCompared.contains(label) {
			if let existingBindings = existing[label], let bindingsSeenAlike = Self.bindings(seenAlikeBy: existingBindings, and: bindings) {
				merged[label] = bindingsSeenAlike
			} else if let existingBindings = existing[label], isMockWorld || comparesEveryLabel || renamedLabels.contains(label) {
				merged[label] = try Self.bindings(merging: existingBindings, with: bindings, isMockWorld: isMockWorld)
			} else if let existingBindings = existing[label] {
				do {
					merged[label] = try Self.bindings(merging: existingBindings, with: bindings, isMockWorld: isMockWorld)
				} catch {
					merged[label] = existingBindings + bindings.filter { !existingBindings.contains($0) }
				}
			} else {
				merged[label] = bindings
			}
		}
		return merged
	}

	/// What a variant sees of one followed label where one call of it sees `existing` and another `other`, both
	/// declarations of it (`context(merging:with:isMockWorld:renamedLabels:comparesEveryLabel:comparing:)`). In a mock's world, a call that sees the label only
	/// hidden sees no declaration of it, so the variant sees what the other call sees; otherwise the declarations merge
	/// (`bindings(merging:with:mergesDeclarationsOneCallLacks:)`). The rows' walk above a read only if available folds
	/// what each path's call sees with it (`MockWorldParents`), so a row refuses where the world built whole does.
	/// - Throws: `onlyIfAvailableAnsweredApart` where the two calls see declarations that differ otherwise.
	static func bindings(merging existing: [Binding], with other: [Binding], isMockWorld: Bool) throws(NodeRecordRefusal) -> [Binding] {
		if isMockWorld, isHidden(existing) != isHidden(other) {
			isHidden(existing) ? other : existing
		} else {
			try bindings(merging: existing, with: other, mergesDeclarationsOneCallLacks: isMockWorld)
		}
	}

	/// Whether one of two calls of a variant sees a label only hidden by a child of its caller, where the other sees a
	/// declaration of it. Each call answers the variant apart, `nil` beneath the hiding child, where the two calls are
	/// written in two functions. Where two variants of one type make them, off a cycle, the type key lays both out as one
	/// function, which makes one call for both: declared where the declaration the other call sees is in scope, it hands
	/// that declaration to the call beneath the hiding child too, where the walk's copy there passes `nil` (corpus seeds
	/// 2288 and 4746). Until that function takes the label from each of its callers, such a world is refused
	/// (`onlyIfAvailableAnsweredApart`) and keeps the walk, in the world built whole and in a row of the shared mock worlds
	/// (`MockWorldParents`) alike.
	static func isHidden(atOneCallOf bindings: [Binding], _ otherBindings: [Binding]) -> Bool {
		isHidden(bindings) != isHidden(otherBindings)
	}

	/// Whether a call that sees `bindings` of a label sees only a declaration children of its caller hide
	/// (`nearestBindings`), which gives a read nothing.
	private static func isHidden(_ bindings: [Binding]) -> Bool {
		bindings.allSatisfy { $0.state == .hiddenAvailable }
	}

	/// The declarations of one label two calls see, `existing` and `other`: those both see, in the order both see them, as
	/// the optional one where the calls see a declaration and its optional form, then, where
	/// `mergesDeclarationsOneCallLacks`, each declaration only one of them sees, which provides no form another
	/// declaration of the label provides (its type, its unwrapped type, or its lazy wrapper's instance): an `Instantiator`, or any declaration but a
	/// `LazilyInstantiated` one or one whose type another's wraps in `LazilyInstantiated`, which provide one form alike.
	/// - Throws: `onlyIfAvailableAnsweredApart` where the calls see the declarations both see in other states or another
	///   order, or one sees a declaration the other does not that is not such a declaration.
	private static func bindings(merging existing: [Binding], with other: [Binding], mergesDeclarationsOneCallLacks: Bool) throws(NodeRecordRefusal) -> [Binding] {
		let existingProperties = Set(existing.map(\.property.asUnwrappedProperty))
		let otherProperties = Set(other.map(\.property.asUnwrappedProperty))
		let existingShared = existing.filter { otherProperties.contains($0.property.asUnwrappedProperty) }
		let otherShared = other.filter { existingProperties.contains($0.property.asUnwrappedProperty) }
		let onlyOneCallSees = existing.filter { !otherProperties.contains($0.property.asUnwrappedProperty) }
			+ other.filter { !existingProperties.contains($0.property.asUnwrappedProperty) }
		let lazilyInstantiatedInstanceTypes = Set((existing + other).compactMap(\.property.typeDescription.unwrapped.lazilyInstantiatedInstanceType))
		guard existingShared.map(\.unwrapped.comparedForMerging) == otherShared.map(\.unwrapped.comparedForMerging),
		      onlyOneCallSees.isEmpty || (mergesDeclarationsOneCallLacks && onlyOneCallSees.allSatisfy { binding in
		      	let type = binding.property.typeDescription.unwrapped
		      	return binding.property.propertyType.isInstantiator || (type.lazilyInstantiatedInstanceType == nil && !lazilyInstantiatedInstanceTypes.contains(type))
		      })
		else { throw .onlyIfAvailableAnsweredApart }
		// The merged declarations keep the order each call sees them in, a declaration only one call sees beside the
		// declarations both see where that call sees it, so that the merge of a third call's compares the declarations both
		// see in the order the calls see them, never in an order the merge made: the mock root's forms of one label are
		// seen in the order of their types' spellings, which a merge that moved the declarations one call lacks to the end
		// would make a refusal follow.
		var otherOnlyBeforeShared = [[Binding]](repeating: [], count: otherShared.count + 1)
		var sharedSeen = 0
		for binding in other {
			if existingProperties.contains(binding.property.asUnwrappedProperty) {
				sharedSeen += 1
			} else {
				otherOnlyBeforeShared[sharedSeen].append(binding)
			}
		}
		var merged = [Binding]()
		sharedSeen = 0
		for binding in existing {
			if otherProperties.contains(binding.property.asUnwrappedProperty) {
				merged += otherOnlyBeforeShared[sharedSeen]
				var mergedBinding = binding.property.typeDescription.isOptional ? binding : otherShared[sharedSeen]
				mergedBinding.isHiddenByScopeBeingBuilt = binding.isHiddenByScopeBeingBuilt || otherShared[sharedSeen].isHiddenByScopeBeingBuilt
				merged.append(mergedBinding)
				sharedSeen += 1
			} else {
				merged.append(binding)
			}
		}
		return merged + otherOnlyBeforeShared[sharedSeen]
	}

	/// What a variant sees of one label where one call sees `existing` and another `other`, which differ only in that one
	/// call's children of the label hide a declaration above (`Binding.State.hiddenAvailable`): the children hide it from
	/// every read at both calls, so the calls see alike, and the variant keeps the mark, `existing`'s first. `nil` where the
	/// two are equal, where a call sees no child of the label, or where they differ otherwise.
	private static func bindings(seenAlikeBy existing: [Binding], and other: [Binding]) -> [Binding]? {
		let existingChildren = existing.filter { $0.state != .hiddenAvailable }
		guard existing.map(\.comparedForMerging) != other.map(\.comparedForMerging), !existingChildren.isEmpty, existingChildren == other.filter({ $0.state != .hiddenAvailable }) else { return nil }
		let hiddenBindings = (existing + other).filter { $0.state == .hiddenAvailable }
		return existingChildren + hiddenBindings.prefix(1).map { hidden in
			var binding = hidden
			binding.isHiddenByScopeBeingBuilt = hiddenBindings.contains(where: \.isHiddenByScopeBeingBuilt)
			return binding
		}
	}

	/// The declaration in `context` a read only if available of `property` is passed, or `nil` where none is available.
	/// A declaration still being built, or built after the branch, is passed nothing: where the tree passes a builder of
	/// its loop instead, the loop's member rebinds it at its top, which its context holds (`TypeFactsWorld.madeAgain(of:)`).
	private static func declaration(reading property: Property, in context: [String: [Binding]]) -> Binding? {
		(context[property.label] ?? []).first { binding in
			binding.state == .available && ScopeGenerator.provides(binding.property, aFormReadBy: property)
		}
	}

	/// The pins of the mock root's binding of the label of `dependency`, which a variant's type receives only if
	/// available, that required receives above some call of the variant make to a form it cannot read, so that the mock
	/// passes it `nil` beneath them as production does (`NearestDeclarations.resolvingPassesNil(to:receivedBy:on:)`), and
	/// whether every call that reads the mock root's binding of the label is beneath one; none, at no call, where
	/// `pinsOfCalls` is empty: no call reads that binding of a label pinned from above.
	/// - Throws: `onlyIfAvailableAnsweredApart` where only some calls are beneath such a receive and two receives above
	///   one call make the pin, or the mock root's own receive makes it through a call made after the mock root binds the
	///   label, so that no one variant's function binds `nil` for what is beneath it.
	private static func pins(of dependency: Dependency, among pinsOfCalls: Set<Set<Pin>>) throws(NodeRecordRefusal) -> (pins: Set<Pin>, isPinnedAtEveryCall: Bool) {
		var pins = Set<Pin>()
		var isPinnedAtEveryCall = !pinsOfCalls.isEmpty
		var pinsOnlyOncePerCall = true
		for pinsAbove in pinsOfCalls {
			let pinning = pinsAbove.filter { DependencyTreeGenerator.requiredReceive(reading: $0.propertiesRead, pinsReceiveOf: dependency) }
			pins.formUnion(pinning)
			isPinnedAtEveryCall = isPinnedAtEveryCall && !pinning.isEmpty
			pinsOnlyOncePerCall = pinsOnlyOncePerCall && pinning.count <= 1 && !pinning.contains(where: \.isMadeAfterMockRootsBinding)
		}
		guard isPinnedAtEveryCall || pinsOnlyOncePerCall else { throw .onlyIfAvailableAnsweredApart }
		return (pins, isPinnedAtEveryCall)
	}

	/// The properties `variant`'s construction is passed `nil` for.
	func unavailableProperties(of variant: VariantID) -> Set<Property> {
		if let oneVariantsAnswers {
			oneVariantsAnswers.variant == variant ? oneVariantsAnswers.unavailableProperties : []
		} else {
			unavailablePropertiesByVariant[Int(variant)]
		}
	}

	/// The instances `variant`'s construction reads of the `LazilyInstantiated` wrappers a seam's root holds its parameters
	/// in: one for each receive only if available of the variant whose nearest declaration is such a parameter, which the
	/// tree passes the wrapper's instance (`lazilyInstantiatedInstanceSource(of:boundAs:)`). The variant's key does not say
	/// so, since rule 1 keys that read alike whether the root's parameter answers it or nothing does.
	func rootWrappersInstancesRead(by variant: VariantID) -> Set<Property> {
		receivesReadingRootWrappersInstanceByVariant.indices.contains(Int(variant)) ? Set(receivesReadingRootWrappersInstanceByVariant[Int(variant)].map(\.asUnwrappedProperty)) : []
	}

	/// The receives only if available of `variant` that only some of its calls are beneath a required receive that pins
	/// them (`MockRootNames.pinsFromAbove(label:)`), each with the variants whose types declare those receives: the one
	/// function that serves every call reads the mock root's binding as a parameter, which each of those variants binds
	/// to `nil` for everything it builds (`NodeRecords.MockNamesReadApart.bindNamesToNil(beneathPinsFoundBy:)`).
	func variantsPinningReceives(of variant: VariantID) -> [Property: Set<VariantID>] {
		variantsPinningReceiveByVariant.indices.contains(Int(variant)) ? variantsPinningReceiveByVariant[Int(variant)] : [:]
	}

	/// Answers of one variant, every other variant finding every receive only if available available and binding no
	/// rename: those a row of the mock worlds' shared graph makes for the one variant it is of, answered for the world it
	/// is made for (`MockWorldsRows`). They hold the one variant's answers alone, with no column by variant, since a row is
	/// made per variant and a column per row would grow with the rows times the variants.
	init(answering variant: VariantID, unavailableProperties: Set<Property>, renameBinding: RenameBinding?) {
		oneVariantsAnswers = (variant, unavailableProperties, renameBinding)
		unavailablePropertiesByVariant = []
		renameBindingByVariant = []
		// A row holds no column by variant, which `rootWrappersInstancesRead(by:)` reads as no wrapper's instance read.
		receivesReadingRootWrappersInstanceByVariant = []
		followedLabels = []
		variantsPinningReceiveByVariant = []
	}

	/// A declaration of a followed label that a call sees, and whether it is built where the call reads it.
	/// A declaration of a followed label a call sees, and how it is built where the call is made. The rows' walk above a
	/// read only if available makes them as the world built whole does (`MockWorldParents`).
	struct Binding: Hashable, Sendable {
		enum State: Hashable, Sendable {
			/// Built before the call's branch, or forwarded.
			case available
			/// The property the call's branch builds, or a property of a scope it is built inside.
			case beingBuilt
			/// Built after the call's branch.
			case builtLater
			/// Available above the node whose children hide it: no read is given it, and the engine's look-up would find it.
			case hiddenAvailable
		}

		let property: Property
		let state: State
		/// Where the property is a parameter a seam's root holds in a `LazilyInstantiated`, or a wrapper it is handed, the
		/// instance the tree reads through that wrapper.
		var rootWrappersInstance: Property?
		/// Whether the calls of a variant that see this declaration see `rootWrappersInstance` at some of them only, so that a
		/// read of the instance, which the tree reads through the root's wrapper at those calls and as a value at the others,
		/// is one the variant's one function cannot write.
		var readsRootWrappersInstanceAtSomeCalls = false
		/// Whether, for a declaration a call sees only hidden (`hiddenAvailable`), a scope that hides it is still being built
		/// around the call, rather than built after it: the type key's layout passes `nil` for a declaration a later sibling
		/// hides (`hidesDeclarationsAboveLaterOnes`), and has no such rule for one a scope being built hides.
		var isHiddenByScopeBeingBuilt = false

		/// This declaration as two calls' declarations are compared when they merge: why a declaration is hidden is no part
		/// of what a call sees, and a merge keeps it if either call's declaration has it.
		var comparedForMerging: Binding {
			var binding = self
			binding.isHiddenByScopeBeingBuilt = false
			return binding
		}

		/// Whether a read of `property` is of the instance of the wrapper a seam's root holds.
		/// - Throws: `lazy` where only some of the calls that see this declaration see that wrapper.
		func readsRootWrappersInstance(_ property: Property) throws(NodeRecordRefusal) -> Bool {
			let readsInstance = rootWrappersInstance == property.asUnwrappedProperty
			guard !(readsInstance && readsRootWrappersInstanceAtSomeCalls) else { throw .lazy }
			return readsInstance
		}

		/// The declaration of the unwrapped form of the property, built as this one is.
		var unwrapped: Binding {
			Binding(property: property.asUnwrappedProperty, state: state, rootWrappersInstance: rootWrappersInstance, readsRootWrappersInstanceAtSomeCalls: readsRootWrappersInstanceAtSomeCalls, isHiddenByScopeBeingBuilt: isHiddenByScopeBeingBuilt)
		}
	}

	/// The answers of the one variant a row is of, where these answer for a row (`init(answering:unavailableProperties:renameBinding:)`);
	/// `nil` for a world's, whose columns below are by variant.
	private let oneVariantsAnswers: (variant: VariantID, unavailableProperties: Set<Property>, renameBinding: RenameBinding?)?
	/// The labels some receive only if available reads, a rename's fulfilling label among them: the only labels a call
	/// can pass `nil` for.
	let followedLabels: Set<String>
	/// By variant.
	private let unavailablePropertiesByVariant: [Set<Property>]
	/// By variant.
	private let receivesReadingRootWrappersInstanceByVariant: [Set<Property>]
	/// By variant: set for a rename only if available.
	private let renameBindingByVariant: [RenameBinding?]
	/// By variant, the receives only if available that only some calls of it are beneath a pin of, with the variants whose
	/// required receives pin them; empty where the world follows no label.
	private let variantsPinningReceiveByVariant: [[Property: Set<VariantID>]]
}
