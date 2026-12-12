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
		cycleParameterLabels: Set<String> = [],
		lazilyInstantiatedInstanceProperties: Set<Property>,
		typesDeclaredEscaping: Set<TypeDescription>,
		children: [GeneratedCode],
	) throws(NodeRecordRefusal) -> BuiltPlaceRecord {
		// A member of a cycle reads a label its function takes as a cycle parameter from that parameter, which each call
		// passes as it sees it.
		try builtByInitializerRecord(
			of: declaration,
			variant: variant,
			in: world,
			unavailableProperties: answers.unavailableProperties(of: variant).filter { !cycleParameterLabels.contains($0.label) },
			lazilyInstantiatedInstanceProperties: lazilyInstantiatedInstanceProperties.union(answers.rootWrappersInstancesRead(by: variant)),
			typesDeclaredEscaping: typesDeclaredEscaping,
			children: children,
		)
	}
}

/// Which receives only if available each variant of a world is passed `nil` for: those whose label's nearest declaration
/// on the variant's path provides no form the receive reads, is still being built there, or is built after the branch
/// that leads to the variant (`TypeFactsEdge.buildPosition`), as `Property.formsReadByOnlyIfAvailableReceive` and the
/// `propertiesGeneratedLater` a scope's children are generated with find them for today's tree.
///
/// Rule 1 of the per-type facts keys a read only if available alike whether it is `nil` or a value, so one variant can be
/// called where the read is `nil` and where it is a value. Such a variant reads the value: its function takes the label
/// as one optional parameter, and the call that finds no declaration passes `nil` (`context(merging:with:isMockWorld:)`). A member of
/// a production cycle does so only where its function takes each such label as a parameter (`TypeFactsOutcome.parameter`);
/// a mock's, like any other, whose calls around the cycle hand the parameter on. So does a variant one call of which
/// sees a declaration and another that declaration's optional form, as beneath a mock root's override of a receive only
/// if available and beneath a type that instantiates the label. A world in which two calls of one variant see
/// declarations of one label that differ otherwise is refused (`onlyIfAvailableAnsweredApart`). Only the labels some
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
	///     (`ScopeGenerator.SeamRoot`'s signature), or what a mock root's body is declared inside,
	///     the parameters of `mock()` and the overrides it binds before its nodes; empty for any other root.
	///   - rootLazilyInstantiatedInstanceProperties: The instances a seam's root reads through the `LazilyInstantiated`
	///     wrappers it holds or is handed (`DependencyTreeGenerator.RootScopeInfo.SeamTree.rootLazilyInstantiatedInstanceProperties`);
	///     empty for any other root.
	///   - receivesPassedNil: By variant, the receives only if available a mock root's variant is passed `nil` for whatever
	///     the declarations above it bind (`NodeRecords.MockNamesReadApart.receivesPassedNil`), unless a sibling built
	///     before it declares the property or its unwrapped form, which it then reads, as the walk does
	///     (`ScopeGenerator.unavailableProperties(isGeneratedBefore:propertiesGeneratedLater:)`); empty for any other root.
	///   - seamTree: What the root, where it is a seam, is handed, with which a filled call's records are made
	///     (`FilledCallRecords.of(call:variant:in:seamTree:reservedNames:)`); `nil` for any other root.
	///   - madeFilledCalls: The records its kinds' claims made of the world's calls of other modules' public mocks, which the
	///     answers read rather than make again; `nil` where none were made, and the answers make those they read.
	init(world: some NodeRecordWholeWorld, rootParameters: [Property] = [], rootLazilyInstantiatedInstanceProperties: Set<Property> = [], receivesPassedNil: [Set<Property>] = [], seamTree: DependencyTreeGenerator.RootScopeInfo.SeamTree? = nil, madeFilledCalls: FilledCallRecordsMemo? = nil) throws(NodeRecordRefusal) {
		var labels = Set<String>()
		// The labels a rename only if available is fulfilled by.
		var renamedLabels = Set<String>()
		// By declaration and label, the property each receive of the label at the declaration reads, whatever its type: a
		// declaration that provides none of the forms a variant's subtree reads gives that subtree's reads nothing, so a call
		// that sees only such declarations answers the label as a call that sees none does
		// (`context(merging:with:readersByLabel:isMockWorld:)`).
		var readersByDeclaration = [[String: Set<Property>]](repeating: [:], count: world.declarationCount)
		// Whether a mock's world holds a cycle, beneath which a scope being built around one call of a variant is refused.
		let holdsCycle = world.isMockWorld && (0..<Int32(world.declarationCount)).contains(where: world.isOnCycle)
		for declaration in 0..<Int32(world.declarationCount) where world.kind(of: declaration) != .alias && world.kind(of: declaration) != .hole {
			for dependency in world.scope(of: declaration).instantiable.dependencies {
				switch dependency.source {
				case .received(onlyIfAvailable: true):
					labels.insert(dependency.property.label)
				case let .aliased(fulfillingProperty, _, onlyIfAvailable: true):
					labels.insert(fulfillingProperty.label)
					renamedLabels.insert(fulfillingProperty.label)
				case .instantiated, .forwarded, .received(onlyIfAvailable: false), .aliased(_, _, onlyIfAvailable: false):
					break
				}
			}
		}
		// A rename's statement names its fulfilling label, which Swift's look-up resolves to the nearest declaration whatever
		// its type, so a label a rename reads has no readers here and is merged as before.
		var labelsRenamed = Set<String>()
		// By renamed label, the forms its renames read: a declaration that provides none of them leaves a rename only if
		// available `nil`, as one built after the call does.
		var renameReadersByLabel = [String: Set<Property>]()
		for declaration in 0..<Int32(world.declarationCount) where world.kind(of: declaration) != .alias && world.kind(of: declaration) != .hole {
			for dependency in world.scope(of: declaration).instantiable.dependencies {
				switch dependency.source {
				case .received:
					if labels.contains(dependency.property.label) {
						readersByDeclaration[Int(declaration)][dependency.property.label, default: []].insert(dependency.property)
					}
				case let .aliased(fulfillingProperty, _, onlyIfAvailable):
					labelsRenamed.insert(fulfillingProperty.label)
					renameReadersByLabel[fulfillingProperty.label, default: []].formUnion(onlyIfAvailable ? fulfillingProperty.formsReadByOnlyIfAvailableReceive : [fulfillingProperty])
				case .instantiated, .forwarded:
					break
				}
			}
		}
		for declaration in readersByDeclaration.indices {
			for label in labelsRenamed {
				readersByDeclaration[declaration][label] = nil
			}
		}
		// By declaration, the readers at or beneath it: those a call of one of its variants can hand a declaration to.
		let readersBeneathDeclaration = Self.readersAtOrBeneathEachDeclaration(readersByDeclaration, in: world)
		var unavailablePropertiesByVariant = [Set<Property>](repeating: [], count: world.variantCount)
		var unavailablePropertiesAnsweredByNothingByVariant = [Set<Property>](repeating: [], count: world.variantCount)
		// By variant, the receives only if available it reads from a declaration its calls see, and those it finds no
		// declaration of, which a mock's world with a cycle reads together across the variants of one type (below).
		var receivesFoundByVariant = [Set<Property>](repeating: [], count: world.variantCount)
		var receivesFoundNoDeclarationByVariant = [Set<Property>](repeating: [], count: world.variantCount)
		// The same of renames only if available: by rename variant, its caller and the label it fulfills from, where the
		// rename binds a declaration its calls see, and where it binds `nil` because it finds none.
		var renamesFound = [(rename: Int, caller: VariantID, fulfillingProperty: Property)]()
		var renamesFoundNoDeclaration = [(rename: Int, caller: VariantID, fulfillingProperty: Property)]()
		var renameBindingByVariant = [RenameBinding?](repeating: nil, count: world.variantCount)
		// The renames whose binding is a lazy wrapper, which a function its calls answer apart takes as an optional parameter.
		var renamesBoundToLazyWrapper = Set<Int>()
		// In a mock's world, the renames a call of whose variant sees no declaration of the fulfilling label.
		var renamesFindingNoneAtACall = Set<Int>()
		// Per variant, the labels of its renames only if available that its calls answer apart in a production world: its
		// function takes each as one optional parameter, which each call passes, `nil` where it sees no declaration.
		var renamedLabelsAnsweredApartByVariant = [Set<String>](repeating: [], count: world.variantCount)
		// In a mock's world with a cycle, the labels a scope being built around one call of a variant hides whose calls answer
		// each read of them only if available `nil` or a value: each call passes its own answer (`labelsAnsweredPerCall`).
		var labelsAnsweredPerCall = Set<String>()
		var labelsAnsweredPerCallAcrossVariants = Set<String>()
		// Per variant of a rename only if available bound from a declaration, its caller's variant and its fulfilling label.
		var renameCallerByVariant = [(caller: VariantID, label: String)?](repeating: nil, count: world.variantCount)
		var receivesReadingRootWrappersInstanceByVariant = [Set<Property>](repeating: [], count: world.variantCount)
		var optionalWrappersInstancesReadByVariant = [Set<Property>](repeating: [], count: world.variantCount)
		followedLabels = labels
		guard !labels.isEmpty else {
			oneVariantsAnswers = nil
			self.unavailablePropertiesByVariant = unavailablePropertiesByVariant
			self.unavailablePropertiesAnsweredByNothingByVariant = unavailablePropertiesAnsweredByNothingByVariant
			self.renameBindingByVariant = renameBindingByVariant
			self.labelsAnsweredPerCall = labelsAnsweredPerCall
			self.labelsAnsweredPerCallAcrossVariants = labelsAnsweredPerCallAcrossVariants
			self.receivesReadingRootWrappersInstanceByVariant = receivesReadingRootWrappersInstanceByVariant
			self.optionalWrappersInstancesReadByVariant = optionalWrappersInstancesReadByVariant
			variantsPinningReceiveByVariant = []
			rootCallsPinningReceiveByVariant = []
			labelsPassedNilByCallByVariant = []
			variantsPinningRenameByVariant = []
			return
		}
		// What each variant's construction sees of each followed label: what the call that reaches it sees, with the
		// declarations of the node that calls it, in the order that node builds its children.
		var contextByVariant = [[String: [Binding]]?](repeating: nil, count: world.variantCount)
		// By declaration, the followed labels read at or beneath it, wherever a node between declares them again.
		let labelsReadByDeclaration = Self.labelsRead(atOrBeneathEachDeclarationAmong: labels, in: world)
		// A seam's parameters, and what a mock root binds before its nodes, are available throughout the tree, each the
		// nearest declaration of its label.
		var rootContext = [String: [Binding]]()
		// A public mock's parameter for a child it promotes is no declaration of the child's label on the root's level: the
		// child's node binds the label, reading that parameter first, where the root builds it, so a node on the root's level
		// built before the child that receives the label only if available is passed `nil`, as production builds the two
		// side by side (graph fuzzer seed 9109793). Beneath a node on the root's level, the parameter is the value passed in
		// for what production builds above the mocked type, which a receive only if available there reads, as production
		// reads it (`promotedParameterBindings`, below).
		let promotedParameters: Set<Property> = world.mockRootNames.publicMock.map { publicMock in
			Set(publicMock.promotedProperties.map { property in
				Property(label: publicMock.promotedParameterNames[property] ?? property.label, typeDescription: .optional(property.typeDescription.unwrapped))
			})
		} ?? []
		var promotedParameterBindings = [String: [Binding]]()
		for parameter in rootParameters where labels.contains(parameter.label) {
			// A deferred parameter is held in a wrapper of its own, and a wrapper parameter offers its instance.
			let instanceProperty = parameter.asLazilyInstantiatedInstancePropertyOfDeclaredBinding ?? parameter.asUnwrappedProperty
			let rootWrappersInstance = rootLazilyInstantiatedInstanceProperties.contains(instanceProperty) ? instanceProperty : nil
			let binding = Binding(property: parameter, state: .available, rootWrappersInstance: rootWrappersInstance)
			if promotedParameters.contains(parameter) {
				promotedParameterBindings[parameter.label, default: []].append(binding)
			} else {
				rootContext[parameter.label, default: []].append(binding)
			}
		}
		// The nodes on the root's level, inside each of which the promoted children's parameters are declarations too.
		let rootLevelVariants: Set<VariantID> = promotedParameterBindings.isEmpty ? [] : Set(world.calls(of: world.rootVariant))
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
		// By variant and pinned label, the entries each of its callers hands it, and the callers whose node declares the
		// label again, other than by a forward, so that their calls hand an entry no pin holds: what decides which calls
		// of the variant's one function are beneath a pin (`callersBeneathPins(of:label:in:)`).
		var pinsHandedByCallerByVariant = [[String: [VariantID: Set<Set<Pin>>]]](repeating: [:], count: world.variantCount)
		var callersDeclaringPinnedLabelByVariant = [[String: Set<VariantID>]](repeating: [:], count: world.variantCount)
		// By variant, the labels its one function takes from its calls that each caller beneath a pin of them passes `nil`,
		// by caller (`labelsPassedNilByCall(of:from:)`).
		var labelsPassedNilByCallerByVariant = [[String: Set<VariantID>]](repeating: [:], count: world.variantCount)
		// The callers of `variant` whose every call is beneath a pin that makes `dependency`'s reading of `label` a required
		// receive, where each other caller declares the label again or takes it from its own calls; `nil` where no caller
		// does, or a call is beneath neither, which the mock root's names apart answer
		// (`MockNamesReadApart.bindNamesToNil(beneathPinsFoundBy:in:)`). A caller some of whose calls no such pin holds is
		// built beneath such a declaration only if it takes the label from its own calls in turn, which this records for it,
		// as 2.4.5 writes a function for each call between the declaration and the reader.
		func callersBeneathPins(of dependency: Dependency, label: String, in variant: VariantID) -> Set<VariantID>? {
			var callersBeneathPinsByCallerTakingLabel = [VariantID: Set<VariantID>]()
			var variantsVisited: Set<VariantID> = [variant]
			func callersBeneathPins(in variant: VariantID) -> Set<VariantID>? {
				let handedByCaller = pinsHandedByCallerByVariant[Int(variant)][label] ?? [:]
				let declaringCallers = (callersDeclaringPinnedLabelByVariant[Int(variant)][label] ?? []).union(handedByCaller.keys.filter { labelsPassedNilByCallerByVariant[Int($0)][label] != nil })
				var isCalledBeneathDeclaration = !declaringCallers.isEmpty
				var callers = Set<VariantID>()
				for (caller, pinsOfCalls) in handedByCaller.sorted(by: { $0.key < $1.key }) where !declaringCallers.contains(caller) {
					if pinsOfCalls.contains(where: { pins in !pins.contains { DependencyTreeGenerator.requiredReceive(reading: $0.propertiesRead, pinsReceiveOf: dependency) } }) {
						guard variantsVisited.insert(caller).inserted, let callersOfCaller = callersBeneathPins(in: caller) else { return nil }
						callersBeneathPinsByCallerTakingLabel[caller] = callersOfCaller
						isCalledBeneathDeclaration = true
					} else {
						callers.insert(caller)
					}
				}
				return isCalledBeneathDeclaration ? callers : nil
			}
			guard let callers = callersBeneathPins(in: variant) else { return nil }
			for (caller, callersOfCaller) in callersBeneathPinsByCallerTakingLabel {
				labelsPassedNilByCallerByVariant[Int(caller)][label] = callersOfCaller
			}
			return callers
		}
		// By variant, the receives only if available that only some calls of it are beneath a pin of, each with those pins.
		var pinsOfReceiveByVariant = [[Property: Set<Pin>]](repeating: [:], count: world.variantCount)
		// By rename variant, the pins its fulfilling property is beneath at only some calls (`variantsPinningRename(of:)`).
		var pinsOfRenameByVariant = [Set<Pin>](repeating: [], count: world.variantCount)
		// By variant, the labels a pin holds above some call of it that a node between declares on the way to another call:
		// that other call reads the node's declaration, which no pin holds.
		var labelsDeclaredAboveSomeCallByVariant = [Set<String>](repeating: [], count: world.variantCount)
		let pinnedLabels = world.isMockWorld ? labels.filter { world.rootLevelNames.pinsFromAbove(label: $0) } : []
		for label in pinnedLabels {
			pinsByVariant[Int(world.rootVariant)][label] = [[]]
		}
		// By variant, the receives only if available of the types above it, by label, that no type between declares again:
		// what the nearest declaration of a label is where the walk reaches a rename beneath them.
		var onlyIfAvailableReceivesAboveByVariant = [[String: Set<Property>]](repeating: [:], count: world.variantCount)
		// By variant, the followed labels something on some path to it declares where the variant cannot read it, with no
		// declaration of the label it can read nearer: a seam tree whose fill is on that path and declares the label where its
		// place's path cannot carry it (`unavailablePropertiesAnsweredByNothing(of:)`). A caller that declares the label after
		// the call is no such declaration: the world's sibling order, as the tree's, builds what a call's fills read before
		// the call wherever it can, so one built after it answers the read nothing there.
		var labelsDeclaredOutOfReachAboveByVariant = [Set<String>](repeating: [], count: world.variantCount)
		// By variant, the labels renamed only if available whose nearest declaration a cycle member's
		// function on some path to the variant takes as an optional cycle parameter (`takesOptionallyAsCycleParameter`), with
		// no declaration of the label between: the variant's renames of such a label read that optional parameter, as the
		// tree's function binds it, whatever the declaration above the cycle is.
		var labelsReadThroughOptionalCycleParameterByVariant = [Set<String>](repeating: [], count: world.variantCount)
		var variantsToVisit = [world.rootVariant]
		// The records of the world's filled calls, each made once, with what every call reads made once for the world.
		var filledCalls = FilledCallRecordsMemo(seamTree: seamTree)
		// The records of the world's calls of other modules' public mocks, which its kinds' claims made where they were handed.
		var publicMockCalls = madeFilledCalls ?? filledCalls
		while let variant = variantsToVisit.popLast() {
			GenerationWork.record(1, by: .foldingOnlyIfAvailableCallContexts)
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
			// Beneath a node on a public mock root's level, the parameter `mock()` takes for each child it promotes is a
			// declaration of the child's label beside what the root binds of it: a receive only if available beneath another
			// promoted child reads the value passed in, as production reads the value built above the mocked type
			// (`mock_handsPlaceTheValuePassedIn_whenPublicMockReceivesValueThatTypeBeneathReceivesOnlyIfAvailable`). Beneath the
			// promoted child itself, its label is still being built, as it is in production.
			if rootLevelVariants.contains(variant) {
				for (label, bindings) in promotedParameterBindings where world.property(of: declaration)?.label != label {
					contextInside[label] = (contextInside[label] ?? []) + bindings
				}
			}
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
			unavailablePropertiesAnsweredByNothingByVariant[Int(variant)] = []
			pinsOfReceiveByVariant[Int(variant)] = [:]
			let calls = world.calls(of: variant)
			let edges = world.edges(from: declaration)
			// A cycle member's function takes each label it reads from above as a cycle parameter, optionally where nothing in
			// it requires the label; a declaration the node itself makes inside its function hides that parameter.
			var labelsReadThroughOptionalCycleParameter = labelsReadThroughOptionalCycleParameterByVariant[Int(variant)]
			if world.isOnCycle(declaration) {
				for label in renamedLabels where Self.takesOptionallyAsCycleParameter(label, variant, in: world) {
					labelsReadThroughOptionalCycleParameter.insert(label)
				}
			}
			labelsReadThroughOptionalCycleParameter = labelsReadThroughOptionalCycleParameter.filter { contextInside[$0] == callContext[$0] }
			let positionByEdgeIndex = world.edgeFacts(from: declaration).map(\.buildPosition)
			// The records of a filled seam call, made once for the call rather than once for each fill it builds. A call of a
			// public mock has records of another kind (`PublicMockFilledCallRecords`), which a seam call's never make.
			let filledCallRecords: FilledCallRecords? = if NodeRecordsObservation.recordsFilledCalls, NodeRecords.callsSeam(declaration, in: world), calls.contains(where: { world.construction(of: world.declaration(of: $0)) == .fill }), case let .success(records) = filledCalls.records(of: declaration, variant: variant, in: world) {
				records
			} else {
				nil
			}
			// A call of another module's public mock hands each fill what the called mock's places carry, which the fill's
			// function takes as its parameters (`PublicMockFilledCallRecords`), as a seam call's fills are handed theirs.
			let publicMockCallFills: [FilledCallRecords.Fill] = if world.isMockWorld, world.construction(of: declaration) == .publicMockCall, calls.contains(where: { world.construction(of: world.declaration(of: $0)) == .fill }), case let .success(records) = publicMockCalls.publicMockRecords(of: declaration, variant: variant, in: world) {
				records.fills
			} else {
				[]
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
					// A call beneath the node's own forward of a label is pinned by nothing above it, so where another call of the
					// callee is beneath a pin, the callee's receives are pinned at only some of its calls (area seed A-10, where a
					// forwarding node builds the type another node builds beneath a required receive of the label as another type).
					// The node's function binds the mock root's name apart again to what it is forwarded
					// (`NodeRecords.mockNamesReadApart(in:)`), which the call reads; a child or a rename it declares binds no such
					// name, so those calls keep the pin's answer.
					let forwardedLabels = bindsLevelBesideParameters ? [] : Set(scope.instantiable.dependencies.filter { $0.source == .forwarded }.map(\.property.label))
					for label in pinsByVariant[Int(variant)].keys where forwardedLabels.contains(label) {
						if labelsDeclaredAboveSomeCallByVariant[Int(callee)].insert(label).inserted {
							calleeIsReadAgain = true
						}
					}
					// A node that declares a pinned label again, other than by a forward, is the nearest declaration for every call
					// it makes, which no pin holds: those calls hand an entry no pin holds (graph fuzzer area seed A-34).
					for label in pinsByVariant[Int(variant)].keys where declaredLabels.contains(label) && !forwardedLabels.contains(label) {
						if callersDeclaringPinnedLabelByVariant[Int(callee)][label, default: []].insert(variant).inserted {
							pinsByVariant[Int(callee)][label, default: []].insert([])
							calleeIsReadAgain = true
						}
					}
					for (label, pinsOfCalls) in pinsByVariant[Int(variant)] where !declaredLabels.contains(label) {
						for var pinsAbove in pinsOfCalls {
							for requiredReceive in requiredReceives where requiredReceive.label == label {
								pinsAbove = pinsAbove.filter { $0.propertiesRead != requiredReceive.propertiesRead }
								// A pin the mock root's own receive makes through a call it makes after it binds the label is bound to
								// `nil` by the callee's function, for everything that call builds (`Pin.isMadeAfterMockRootsBinding`).
								let isMadeAfterMockRootsBinding = variant == world.rootVariant && (calleeContext[label] ?? []).contains { $0.state == .available }
								pinsAbove.insert(Pin(
									propertiesRead: requiredReceive.propertiesRead,
									variant: isMadeAfterMockRootsBinding ? callee : variant,
									isMadeAfterMockRootsBinding: isMadeAfterMockRootsBinding,
								))
							}
							if pinsByVariant[Int(callee)][label, default: []].insert(pinsAbove).inserted {
								calleeIsReadAgain = true
							}
							if pinsHandedByCallerByVariant[Int(callee)][label, default: [:]][variant, default: []].insert(pinsAbove).inserted {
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
				// A fill's body is a function of its own, which declares what the fill binds and takes around it
				// (`FilledCallRecords.Fill.outerDeclarations`). What it captures is the caller's declaration, which the call
				// sees as the caller's scope holds it: one built after the call, or being built, gives a read nothing, and the
				// tree passes it `nil`.
				// The fills of one call that build one node are each a call of their own, by the fill argument its edge carries
				// (`FillCallerSources.caseKey(ofFillEdge:of:in:)`): each answers the node's reads with its own declarations, and
				// where two fills answer a read differently the merge below answers them apart, as it does any two calls.
				let fillsOfCallee = (filledCallRecords?.fills ?? publicMockCallFills).filter { $0.facts.declaration == world.declaration(of: callee) }
				let edgeFill: FilledCallRecords.Fill? = world.fillIndices(ofEdgesIn: (edges.startIndex + edgeIndex)..<(edges.startIndex + edgeIndex + 1)).first.flatMap { fillIndex in
					let caseKey = ScopeGenerator.fillCaseKey(of: world.scope(of: declaration).hole(ofArgumentAt: Int(world.fill(fillIndex).holeIndex)))
					return fillsOfCallee.first { ScopeGenerator.fillCaseKey(of: $0.facts.hole) == caseKey }
				}
				// What the fill takes around it and does not capture is a parameter of its function, which each fill's call passes
				// from what its caller sees, so two fills of one node that see other declarations of it answer it each for itself.
				if world.construction(of: world.declaration(of: callee)) == .fill, let fill = edgeFill ?? fillsOfCallee.first {
					let capturedLabels = Set(fill.capturedCallerDeclarations.map(\.label))
					for property in fill.outerDeclarations where labels.contains(property.label) && !capturedLabels.contains(property.label) {
						// A wrapper the fill takes optionally offers a receive only if available its instance through the optional.
						// So does a memo it binds of a value it may hold, a wrapper of an optional: its instance (`x0.instance`).
						let optionalWrappersInstance: Property? = if property.typeDescription.isOptional {
							property.asUnwrappedProperty.asLazilyInstantiatedInstanceProperty?.asOptionalProperty
						} else if let instanceType = property.typeDescription.lazilyInstantiatedInstanceType, instanceType.isOptional {
							Property(label: property.label, typeDescription: instanceType)
						} else {
							nil
						}
						calleeContext[property.label] = [Binding(property: property, state: .available, optionalWrappersInstance: optionalWrappersInstance)]
					}
					// A memo's instance is the field it holds, which gives what the field's own property gives: a receive only
					// if available of an optional field reads `memo.instance`, which no form of `LazilyInstantiated<X?>` provides.
					for field in fill.fieldsDeclaredAsMemos where labels.contains(field.label) {
						calleeContext[field.label, default: []].append(Binding(property: field, state: .available))
					}
				}
				// A call hands its callee only the labels its subtree reads, so two calls that differ in a label nothing the callee
				// builds reads answer it alike. A label something inside declares again is still handed: what the call sees of it
				// decides whether a read beneath sees it only hidden, by a child being built or built later.
				let labelsReadBeneath = labelsReadByDeclaration[Int(world.declaration(of: callee))]
				calleeContext = calleeContext.filter { labelsReadBeneath.contains($0.key) }
				var calleeLabelsDeclaredOutOfReach = labelsDeclaredOutOfReachAboveByVariant[Int(variant)]
				for fill in fillsOfCallee where fill.variant == callee || !fillsOfCallee.contains(where: { $0.variant == callee }) {
					calleeLabelsDeclaredOutOfReach.formUnion(fill.facts.labelsDeclaredOutOfReachAtPlaces)
				}
				calleeLabelsDeclaredOutOfReach = calleeLabelsDeclaredOutOfReach.filter { label in !(calleeContext[label] ?? []).contains { $0.state == .available } }
				if !labelsDeclaredOutOfReachAboveByVariant[Int(callee)].isSuperset(of: calleeLabelsDeclaredOutOfReach) {
					labelsDeclaredOutOfReachAboveByVariant[Int(callee)].formUnion(calleeLabelsDeclaredOutOfReach)
					calleeIsReadAgain = true
				}
				// A child the node builds of such a label is the callee's nearest declaration instead.
				let calleeLabelsReadThroughOptionalCycleParameter = labelsReadThroughOptionalCycleParameter.filter { childBindingsByLabel[$0] == nil }
				if !labelsReadThroughOptionalCycleParameterByVariant[Int(callee)].isSuperset(of: calleeLabelsReadThroughOptionalCycleParameter) {
					labelsReadThroughOptionalCycleParameterByVariant[Int(callee)].formUnion(calleeLabelsReadThroughOptionalCycleParameter)
					calleeIsReadAgain = true
				}
				if let existingContext = contextByVariant[Int(callee)] {
					var labelsOneCallAnswers = Set(existingContext.keys).symmetricDifference(calleeContext.keys)
					// In a mock's world, a call that sees a declaration of a label only hidden by a child its caller builds after
					// it, or by the one it builds, sees none, which it is passed as `nil` (`context(merging:with:…)`).
					// In a production world, a call that sees a declaration only hidden by a scope being built around it, or built
					// after it, is passed `nil` by its own call (`NodeRecords.labelsPassedNil(byCallOf:from:atEdge:in:)`), the other call
					// the declaration: a label each call answers apart, judged as one call answers and another does not.
					if !world.isMockWorld {
						// A call that sees a label only hidden by its caller's children answers it `nil`, as a call that sees no
						// declaration of it does: neither call answers the label, so the calls do not answer it apart. The merged
						// context holds the hidden declaration, which gives every read of the variant nothing, so the variant's
						// record writes `nil` for each such read rather than look the label up, and no call hands it a parameter;
						// a seam's own root, whose parameters are in scope beneath its holes, is laid out from its records so. A
						// rename only if available of such a label is bound `nil` at both calls as well, from the same record, so
						// the calls do not answer it apart either: a read of the label beneath the hidden declaration is given
						// nothing, and the rename's statement is bound from what the record writes rather than from the label
						// Swift's look-up resolves.
						labelsOneCallAnswers = labelsOneCallAnswers.filter { label in
							guard let seen = existingContext[label] ?? calleeContext[label] else { return true }
							return !Self.isHidden(seen)
						}
						// A label one call sees declared only in forms no read beneath the callee reads, a rename only if available
						// of it included, and the other call sees not at all, gives every read `nil` at both calls, as the walk
						// passes it: the calls do not answer it apart.
						let readersBeneathCallee = readersBeneathDeclaration[Int(world.declaration(of: callee))]
						labelsOneCallAnswers = labelsOneCallAnswers.filter { label in
							guard let seen = existingContext[label] ?? calleeContext[label] else { return true }
							return !Self.readable(seen, by: (readersBeneathCallee[label] ?? []).union(renameReadersByLabel[label] ?? [])).isEmpty
						}
						for (label, bindings) in existingContext where calleeContext[label].map({ Self.isHidden(bindings) != Self.isHidden($0) }) ?? false {
							labelsOneCallAnswers.insert(label)
						}
						// A call that sees only declarations no read of the label beneath the callee reads answers it as a call that
						// sees none.
						let readersByLabel = readersBeneathDeclaration[Int(world.declaration(of: callee))]
						for (label, bindings) in existingContext where calleeContext[label].map({ Self.readable(bindings, by: readersByLabel[label]).isEmpty != Self.readable($0, by: readersByLabel[label]).isEmpty }) ?? false {
							labelsOneCallAnswers.insert(label)
						}
						// A rename only if available names its fulfilling label, which one call sees declared in a form the rename reads
						// and another only being built around it, built after it, or in no such form, where the walk binds the rename
						// `nil`: the calls answer it apart.
						for (label, bindings) in existingContext where labelsRenamed.contains(label) && calleeContext[label].map({ Self.answersRenameApart(bindings, $0, readers: renameReadersByLabel[label]) }) ?? false {
							labelsOneCallAnswers.insert(label)
						}
					}
					if world.isMockWorld {
						var labelsSeenHiddenAtOneCall = Set<String>()
						for (label, bindings) in existingContext where calleeContext[label].map({ Self.isHidden(bindings) != Self.isHidden($0) }) ?? false {
							labelsOneCallAnswers.insert(label)
							let hiddenBindings = Self.isHidden(bindings) ? bindings : calleeContext[label] ?? []
							if hiddenBindings.contains(where: \.isHiddenByScopeBeingBuilt) || !FillInnerScopes.isInsideFill(world.declaration(of: callee), in: world) {
								labelsSeenHiddenAtOneCall.insert(label)
							}
						}
						// A scope still being built around one call, or a sibling of it built after it, hides the label from it. Off
						// every cycle the type key resolves the label to none at that call, as the statement building the scope hides
						// its own label while it is built (`TypeKeyLayout.resolution(of:atPlace:edge:)`) and a later sibling hides
						// the declarations above it (`hidesDeclarationsAboveLaterOnes`), and the variant's function takes it as a
						// parameter. In a world with a cycle the variant's one function can be hoisted where the call that sees the
						// label is made, so a read beneath it would find the declaration the walk's copy passes `nil` for at the
						// other call (corpus seed 21; a sibling built after the call: area seed A-7). There each such label is taken
						// from the calls as a parameter: by the function, or the caller's function it is called in, or by every
						// function that reads it, which each call passes its own answer (`labelsAnsweredPerCall`), whether the calls
						// answer a read `nil` at some calls and a value at others or one way at all of them (graph fuzzer seed
						// 8034638, where 2.4.5 writes each call's answer). Inside a fill, only a scope being built counts: a call
						// there that re-enters a fill's functions reads the fill's own binding of the label, which a later sibling
						// of the cycle's call does not hide, and a parameter of the cycle's function would shadow it (reentry
						// seeds of the re-entered fill draw). A callee whose tree reads no such label from above, which a
						// place of its tree declares before any read, is passed none, so where its function is written does not
						// matter (`takesAsParameters(_:_:in:)`).
						if holdsCycle {
							for label in labelsSeenHiddenAtOneCall.sorted() where !Self.takesAsParameters([label], callee, in: world) && !Self.takesAsParameter(label, variant, in: world) && !Self.answersNilAtEveryCall(label, callee, in: world) {
								labelsAnsweredPerCall.insert(label)
							}
						}
					}
					// A rename only if available is bound where its scope is built, by one statement for every call of the
					// variant's function. Where two calls answer its fulfilling label apart, the statement reads what each call hands:
					// - a production world, where the callee's function takes each such label it reads from above from its calls
					//   (`TypeFactsOutcome.parameter`), as a cycle parameter where it is a cycle member, each call passing what it sees,
					//   `nil` where it sees no declaration or sees one only hidden (`labelsPassedNil`); the statement is then bound from
					//   an optional (`renamedLabelsAnsweredApartByVariant`, below). A label nothing the callee builds reads from above
					//   it, as where the rename's own scope declares the label it renames, the calls hand nothing;
					// - a mock's world, whose type key lays each place out where the walk writes it: the statement is bound from the
					//   label where a call sees its declaration, and to `nil` at a place whose look-up finds none
					//   (`AliasPlaceRecord.textBoundToNil`), each checked against the walk's look-up there.
					// A world with a hole, or a mock's world with a fill, writes the places beneath them from its sites' code, which
					// passes `nil` where one call sees no declaration. A production fill's body is a place the engine lays out, which
					// reads what its calls hand it as any other place does.
					let renamedLabelsAnsweredApart = labelsOneCallAnswers.intersection(renamedLabels)
					if !world.isMockWorld {
						renamedLabelsAnsweredApartByVariant[Int(callee)].formUnion(renamedLabelsAnsweredApart.filter { Self.readsFromAbove($0, callee, in: world) })
					}
					// A rename only if available whose label every call answers `nil` or a value is read from one optional
					// parameter, which each call passes as its own answer spells it, `nil` where it sees the label declared as
					// another type: such a call hands the rename no value of that type.
					let renamedLabelsAnsweredPerCall = world.isMockWorld ? Set<String>() : renamedLabelsAnsweredApart.filter { Self.answersPerCall($0, callee, in: world) }
					// In a production world, a rename whose label nothing the callee builds reads from above it, as where the rename's
					// own scope declares the label it renames, reads that declaration at every call, so the calls answer it alike
					// whatever each sees above (graph fuzzer seed 11493).
					let labelsRenamedFromAbove = world.isMockWorld ? labelsRenamed : labelsRenamed.filter { Self.readsFromAbove($0, callee, in: world) }
					let mergedContext = try Self.context(merging: existingContext, with: calleeContext, readersByLabel: readersBeneathDeclaration[Int(world.declaration(of: callee))], labelsRenamed: labelsRenamedFromAbove, renameReadersByLabel: renameReadersByLabel, renamedLabelsAnsweredPerCall: renamedLabelsAnsweredPerCall, isMockWorld: world.isMockWorld)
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
					// A call beneath a declaration of the label that no pin holds reads that declaration where the mock root names
					// the receive's form apart, which the pinning variants bind to `nil` for their calls
					// (`MockNamesReadApart.bindNamesToNil(beneathPinsFoundBy:in:)`); without such a name, every call is passed `nil`.
					let isReadBeneathUnpinnedDeclaration = labelsDeclaredAboveSomeCallByVariant[Int(variant)].contains(dependency.property.label) && world.rootLevelNames.nameApart(of: dependency.property.asUnwrappedProperty) != nil
					// Where every call no pin holds is made beneath a declaration of the label again, each call beneath a pin passes
					// the variant's one function `nil`, and each other call the declaration it sees.
					let callersPassingNil = pinning.isPinnedAtEveryCall || pinning.pins.isEmpty ? nil : callersBeneathPins(of: dependency, label: dependency.property.label, in: variant)
					labelsPassedNilByCallerByVariant[Int(variant)][dependency.property.label] = callersPassingNil
					if pinning.isPinnedAtEveryCall, !isReadBeneathUnpinnedDeclaration {
						unavailablePropertiesByVariant[Int(variant)].insert(dependency.property)
					} else if let binding = Self.declaration(reading: dependency.property, in: context) {
						receivesFoundByVariant[Int(variant)].insert(dependency.property)
						if let optionalWrappersInstance = binding.optionalWrappersInstance, optionalWrappersInstance == dependency.property.asUnwrappedProperty.asOptionalProperty {
							optionalWrappersInstancesReadByVariant[Int(variant)].insert(optionalWrappersInstance)
						}
						if try binding.readsRootWrappersInstance(dependency.property) {
							receivesReadingRootWrappersInstanceByVariant[Int(variant)].insert(dependency.property)
						}
						if !pinning.pins.isEmpty, callersPassingNil == nil {
							pinsOfReceiveByVariant[Int(variant)][dependency.property] = pinning.pins
						}
					} else {
						unavailablePropertiesByVariant[Int(variant)].insert(dependency.property)
						receivesFoundNoDeclarationByVariant[Int(variant)].insert(dependency.property)
						// No declaration of the label on the variant's path that answers it (`unavailablePropertiesAnsweredByNothing(of:)`):
						// none at all, or only declarations built after the call. The world's sibling order, as the tree's, builds what a
						// call's fills read before the call wherever it can, so one still built after it is one the tree builds after it
						// too, and passes the read `nil` there (`FillCallerReads`).
						if (context[dependency.property.label] ?? []).allSatisfy({ $0.state == .builtLater }), !labelsDeclaredOutOfReachAboveByVariant[Int(variant)].contains(dependency.property.label) {
							unavailablePropertiesAnsweredByNothingByVariant[Int(variant)].insert(dependency.property)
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
					// Whether the binding is the nearest declaration above the rename's scope, which no child of it hides.
					var isBoundFromAbove = false
					// A rename the mock passes `nil` wherever its type is built, or beneath a required receive above that pins its
					// fulfilling label to a form it cannot read, binds `nil`, as a receive only if available does (below).
					let isPassedNilByMock = receivesPassedNil.indices.contains(Int(variant)) && receivesPassedNil[Int(variant)].contains(fulfillingProperty)
					let pinning = try Self.pins(of: dependency, among: pinsByVariant[Int(callee)][fulfillingProperty.label] ?? [])
					pinsOfRenameByVariant[Int(callee)] = []
					if scope.createdBinding(of: fulfillingProperty) == nil, isPassedNilByMock || pinning.isPinnedAtEveryCall {
						binding = nil
					} else if let createdBinding = scope.createdBinding(of: fulfillingProperty) {
						binding = Binding(property: createdBinding, state: .available)
					} else {
						// The answer of each call decides whether its calls may share one function. One statement binds the
						// rename for every call of its scope's function, from the declaration the calls read. Where a required
						// receive pins its fulfilling label at only some calls, which the walk answers `nil` in a function of
						// their own, the statement reads the mock root's name apart of the label, which each pinning variant
						// binds to `nil` for everything it builds, as for a receive only if available
						// (`NodeRecords.MockNamesReadApart.bindNamesToNil(beneathPinsFoundBy:in:)`). A pin the mock root's own
						// type makes after it binds the label moves to the variant the mock root calls, whose function binds
						// `nil` for everything it builds where every call of that variant is beneath the pin; where another call
						// is not, that function has nothing of its own to bind `nil` in, so it is refused.
						// Where every call of the rename's scope no pin holds is made beneath a declaration of the label again, each
						// call beneath a pin passes the scope's one function `nil`, and each other call the declaration it sees.
						let callersPassingNil = pinning.pins.isEmpty ? nil : callersBeneathPins(of: dependency, label: fulfillingProperty.label, in: variant)
						labelsPassedNilByCallerByVariant[Int(variant)][fulfillingProperty.label] = callersPassingNil
						guard pinning.pins.isEmpty || callersPassingNil != nil || (world.isMockWorld && !pinning.pins.contains(where: { pin in
							pin.isMadeAfterMockRootsBinding && !(pinsByVariant[Int(pin.variant)][fulfillingProperty.label] ?? []).allSatisfy { $0.contains(pin) }
						})) else { throw .onlyIfAvailableAnsweredApart }
						pinsOfRenameByVariant[Int(callee)] = callersPassingNil == nil ? pinning.pins : []
						// A rename that keeps its label is no declaration of it where its own value is read.
						let childBindings = edges.indices.compactMap { siblingEdgeIndex -> Binding? in
							guard world.kind(of: edges[siblingEdgeIndex]) != .alias, let property = world.property(of: edges[siblingEdgeIndex]), property.label == fulfillingProperty.label else { return nil }
							return Binding(property: property, state: positionByEdgeIndex[siblingEdgeIndex] < positionByEdgeIndex[edgeIndex] ? .available : .builtLater)
						}
						// A receive only if available above of the fulfilling label in no form the rename reads is the nearest
						// declaration the records hand the rename's type, where the walk reads the mock's own binding of the form
						// the rename reads: the override the mock root names apart from the receive's, or, where the root binds
						// that form under the label itself and names the receive's form apart, that binding, which the context
						// holds. Without either it is not laid out here yet. In production such a receive declares nothing: its type
						// is passed the nearest declaration above or `nil`, and binds no name of the label, so the rename reads the
						// nearest declaration above it that provides a form it reads, as any rename does.
						let isAboveInFormNotRead = world.isMockWorld && childBindings.isEmpty && (onlyIfAvailableReceivesAboveByVariant[Int(variant)][fulfillingProperty.label] ?? []).contains(where: {
							CycleParameter.forms(providedBy: $0).isDisjoint(with: fulfillingProperty.formsReadByOnlyIfAvailableReceive)
						})
						if isAboveInFormNotRead {
							let bindingApart = fulfillingProperty.formsReadByOnlyIfAvailableReceive.lazy.compactMap { form in world.rootLevelNames.nameApart(of: form).map { Binding(property: Property(label: $0, typeDescription: form.typeDescription), state: .available) } }.first
							guard let rootsBinding = bindingApart ?? Self.declaration(reading: fulfillingProperty, in: context) else { throw .onlyIfAvailableAnsweredApart }
							binding = rootsBinding
						} else {
							var renameContext = context
							if !childBindings.isEmpty {
								renameContext[fulfillingProperty.label] = childBindings
							}
							isBoundFromAbove = childBindings.isEmpty
							let declaration = Self.declaration(reading: fulfillingProperty, in: renameContext)
							// The mock root's own rename of a label whose override `mock()` names apart, since a value of
							// another type holds the label, reads that override, which no context holds under the label, as
							// 2.4.5 reads it (read review A-20: `Root`'s `xv1`, renaming `v1: T6` only if available beside the
							// `v1: X` the root builds, reads the override `v1_T6`).
							binding = if declaration == nil, world.isMockWorld, variant == world.rootVariant {
								fulfillingProperty.formsReadByOnlyIfAvailableReceive.lazy.compactMap { form in world.rootLevelNames.nameApart(of: form).map { Binding(property: Property(label: $0, typeDescription: form.typeDescription), state: .available) } }.first
							} else {
								declaration
							}
						}
					}
					if let binding {
						renameCallerByVariant[Int(callee)] = (variant, fulfillingProperty.label)
						// In production and in a mock's world alike, a function a lazy cycle closes on that takes the fulfilling label as a cycle parameter
						// takes it optionally where no read of it in the function requires it (`CycleParameter`), and the
						// rename reads that parameter, whatever the call's declaration is. A lazy wrapper the call declares is the
						// parameter itself, as it is declared, whose instance the rename reads (`TypeFactsWorld.parameterType(of:_:arrivals:)`).
						// So does a rename beneath such a function, of a type off the cycle, that reads the parameter
						// (`labelsReadThroughOptionalCycleParameterByVariant`).
						let readsOptionalCycleParameter = binding.property.asLazilyInstantiatedInstanceProperty == nil
							&& (world.isOnCycle(declaration) && Self.takesOptionallyAsCycleParameter(fulfillingProperty.label, variant, in: world)
								|| isBoundFromAbove && labelsReadThroughOptionalCycleParameter.contains(fulfillingProperty.label))
						if binding.property.asLazilyInstantiatedInstanceProperty != nil {
							renamesBoundToLazyWrapper.insert(Int(callee))
						}
						// In a mock's world, a rename of the instance of a lazy wrapper that the cycle member's function building it
						// takes as an optional cycle parameter, `nil` at the call that sees none, reads the instance through that
						// optional, as 2.4.5 binds `nil` there (read review A-v2-3: `T2`'s `y2`, renaming the lazy `v2` its
						// function takes from the mock root's call, which passes `nil`, and from `T4`'s, which passes the root's).
						let readsWrapperThroughOptionalCycleParameter = world.isMockWorld && isBoundFromAbove
							&& binding.property.asLazilyInstantiatedInstanceProperty != nil && !binding.property.typeDescription.isOptional
							&& world.isOnCycle(declaration) && Self.takesOptionallyAsCycleParameter(fulfillingProperty.label, variant, in: world)
						renameBindingByVariant[Int(callee)] = .bound(fulfillingBindingIsOptional: binding.property.typeDescription.isOptional || readsOptionalCycleParameter || !pinsOfRenameByVariant[Int(callee)].isEmpty, fulfillingBindingIsLazyWrapper: binding.property.asLazilyInstantiatedInstanceProperty != nil, readsRootWrappersInstance: try binding.readsRootWrappersInstance(fulfillingProperty), readsWrapperFromOptionalParameter: readsWrapperThroughOptionalCycleParameter, readsOptionalWrapper: binding.property.typeDescription.isOptional && binding.property.typeDescription.unwrapped.lazilyInstantiatedInstanceType != nil, readsOptionalCycleParameter: readsOptionalCycleParameter)
						renamesFound.append((Int(callee), variant, fulfillingProperty))
					} else {
						// In production, where another call of the rename's variant binds its fulfilling label, the one statement
						// binds that label as an optional parameter, which this call passes `nil` (`labelsPassedNil`); in a mock's
						// world it binds the label, and the place where this call finds none binds `nil`
						// (`AliasPlaceRecord.textBoundToNil`). No production call is pinned: only a mock root's required receives
						// pin a label (`pinnedLabels`).
						if !pinsOfRenameByVariant[Int(callee)].isEmpty {
							// A call beneath a pin at only some calls binds what the other calls bind, the mock root's name apart,
							// which the pinning variant binds to `nil` (`variantsPinningRename(of:)`), or `nil` where no call binds it.
							renameBindingByVariant[Int(callee)] = renameBindingByVariant[Int(callee)] ?? .boundToNil
							continue
						}
						if renameCallerByVariant[Int(callee)] == nil {
							renameBindingByVariant[Int(callee)] = .boundToNil
							renamesFoundNoDeclaration.append((Int(callee), variant, fulfillingProperty))
						}
						if world.isMockWorld {
							renamesFindingNoneAtACall.insert(Int(callee))
						}
						unavailablePropertiesByVariant[Int(variant)].insert(fulfillingProperty)
					}
				}
			}
		}
		// Two calls of one declaration in a mock's world with a cycle can land on two of its variants, which the type key may
		// write as one function: one sees a label only hidden by a scope being built around it, another sees a declaration
		// of it, the mock root's override included (`mock_passesOverriddenWrapperToTypeBuiltBeneathItsOwnSendableBuilder_…`:
		// `Basket`, built beneath `Order`'s lazy `basket`, where the mock root's `order` is seen, and beneath `Courier`'s
		// lazy `order` being built, which hides it). The walk above compares only two calls of one variant, so it misses
		// this; the label is answered per call here too, unless a variant's tree takes it as a parameter already, which
		// its calls pass each their own, or every variant answers it `nil` at every call. One pass over the variants'
		// contexts, then for each label seen both ways a look at its variants' reads: linear in the variants times the
		// labels their contexts hold, times the declaration's reads.
		if holdsCycle {
			var seenByDeclaration = [DeclarationID: [String: LabelSeenByVariantsOfOneDeclaration]]()
			for (variant, context) in contextByVariant.enumerated() {
				guard let context else { continue }
				let declaration = world.declaration(of: VariantID(variant))
				for (label, bindings) in context {
					seenByDeclaration[declaration, default: [:]][label, default: LabelSeenByVariantsOfOneDeclaration()].add(VariantID(variant), seeing: bindings)
				}
			}
			for labels in seenByDeclaration.values {
				for (label, seen) in labels where seen.isHiddenByScopeBeingBuiltAtOneVariant && seen.isSeenAtAnother
					&& !labelsAnsweredPerCall.contains(label)
					&& !seen.variants.contains(where: { Self.takesAsParameters([label], $0, in: world) })
					&& !seen.variants.allSatisfy({ Self.answersNilAtEveryCall(label, $0, in: world) })
				{
					labelsAnsweredPerCall.insert(label)
					labelsAnsweredPerCallAcrossVariants.insert(label)
				}
			}
		}
		// A label a variant's calls answer apart is the variant's optional parameter, which each call it makes hands on to a
		// callee that declares no nearer one and is no cycle member, or is one whose function takes the label from its calls
		// as a cycle parameter, optional since one call passes `nil`: there the callee's function takes it as an optional
		// parameter too, so a rename
		// that reads it maps over an optional, erased or not. A worklist hands each label on once per variant.
		if !world.isMockWorld {
			var variantsHandingOn = (0..<world.variantCount).filter { !renamedLabelsAnsweredApartByVariant[$0].isEmpty }
			while let caller = variantsHandingOn.popLast() {
				for callee in world.calls(of: VariantID(caller)) {
					let calleeIsOnCycle = world.isOnCycle(world.declaration(of: callee))
					let handedOn = renamedLabelsAnsweredApartByVariant[caller].filter { label in
						(!calleeIsOnCycle || Self.takesAsParameter(label, callee, in: world))
							&& !renamedLabelsAnsweredApartByVariant[Int(callee)].contains(label) && contextByVariant[Int(callee)]?[label] != nil && contextByVariant[Int(callee)]?[label] == contextByVariant[caller]?[label]
					}
					guard !handedOn.isEmpty else { continue }
					renamedLabelsAnsweredApartByVariant[Int(callee)].formUnion(handedOn)
					variantsHandingOn.append(Int(callee))
				}
			}
			for (rename, renameCaller) in renameCallerByVariant.enumerated() {
				guard let renameCaller, renamedLabelsAnsweredApartByVariant[Int(renameCaller.caller)].contains(renameCaller.label) || renamedLabelsAnsweredApartByVariant[rename].contains(renameCaller.label), case let .bound(_, fulfillingBindingIsLazyWrapper, readsRootWrappersInstance, _, readsOptionalWrapper, readsOptionalCycleParameter) = renameBindingByVariant[rename] else { continue }
				renameBindingByVariant[rename] = .bound(fulfillingBindingIsOptional: true, fulfillingBindingIsLazyWrapper: fulfillingBindingIsLazyWrapper, readsRootWrappersInstance: readsRootWrappersInstance, readsWrapperFromOptionalParameter: readsRootWrappersInstance || renamesBoundToLazyWrapper.contains(rename), readsOptionalWrapper: readsOptionalWrapper, readsOptionalCycleParameter: readsOptionalCycleParameter)
			}
		} else {
			// In a mock's world, a label each call answers apart (`labelsAnsweredPerCall`) is taken by the one function of each
			// variant that reads it as an optional parameter, `nil` where a call sees none, so a rename bound to a lazy wrapper
			// of it reads the wrapper's instance through that optional, as a production function reads it (above).
			for (rename, renameCaller) in renameCallerByVariant.enumerated() {
				guard let renameCaller, renamesBoundToLazyWrapper.contains(rename), labelsAnsweredPerCall.contains(renameCaller.label), case let .bound(_, fulfillingBindingIsLazyWrapper, readsRootWrappersInstance, _, readsOptionalWrapper, readsOptionalCycleParameter) = renameBindingByVariant[rename] else { continue }
				renameBindingByVariant[rename] = .bound(fulfillingBindingIsOptional: true, fulfillingBindingIsLazyWrapper: fulfillingBindingIsLazyWrapper, readsRootWrappersInstance: readsRootWrappersInstance, readsWrapperFromOptionalParameter: true, readsOptionalWrapper: readsOptionalWrapper, readsOptionalCycleParameter: readsOptionalCycleParameter)
			}
		}
		// In a mock's world, a rename of a lazy wrapper's instance whose variant's one function also serves a call that sees no
		// declaration of the wrapper takes the wrapper as an optional parameter, which that call passes `nil`, so the rename
		// reads the instance through the optional, with no cycle as on one (read review A-36: `A`'s `y`, renaming `G`'s lazy
		// `x` only if available, where `G` builds `a: A` before `x` and `a2: A` after it, as 2.4.5 binds `nil` in the first
		// and `x`'s instance in the second).
		for rename in renamesFindingNoneAtACall.intersection(renamesBoundToLazyWrapper).sorted() {
			guard case let .bound(fulfillingBindingIsOptional, fulfillingBindingIsLazyWrapper, readsRootWrappersInstance, false, readsOptionalWrapper, readsOptionalCycleParameter) = renameBindingByVariant[rename], !readsRootWrappersInstance, !readsOptionalWrapper else { continue }
			renameBindingByVariant[rename] = .bound(fulfillingBindingIsOptional: fulfillingBindingIsOptional, fulfillingBindingIsLazyWrapper: fulfillingBindingIsLazyWrapper, readsRootWrappersInstance: false, readsWrapperFromOptionalParameter: true, readsOptionalWrapper: false, readsOptionalCycleParameter: readsOptionalCycleParameter)
		}
		// In a mock's world with a cycle, the type key lays two variants of one type out as one function where they differ only
		// in what their calls see of a label read only if available (rule 1 keys a read alike whether it is `nil` or a value),
		// as a type built both plain and behind a `@Sendable` builder whose cycle closes on that builder is: the plain variant's
		// call sees the label only hidden by the scope being built around it, the `@Sendable` one's sees the declaration. The
		// function takes the label as an optional parameter, which each call passes as it sees it (`nil` beneath the hiding
		// scope), so the variant that finds no declaration reads that parameter too, as one variant both of whose calls are
		// merged does (`context(merging:with:…)`), rather than write `nil` where the other variant's call passes a value.
		if holdsCycle {
			var foundByDeclaration = [DeclarationID: Set<Property>]()
			for (variant, found) in receivesFoundByVariant.enumerated() where !found.isEmpty {
				foundByDeclaration[world.declaration(of: VariantID(variant)), default: []].formUnion(found)
			}
			for (variant, foundNothing) in receivesFoundNoDeclarationByVariant.enumerated() where !foundNothing.isEmpty {
				unavailablePropertiesByVariant[variant].subtract(foundNothing.intersection(foundByDeclaration[world.declaration(of: VariantID(variant))] ?? []))
			}
			// A rename reads the parameter alike: the variant that binds `nil` binds what its calls pass, as the variant that
			// finds the declaration does, through an optional, since a call passes `nil`. Where the variants that find it bind
			// it in different forms (a value and a lazy wrapper's instance), they are no one function, and the variant keeps
			// `nil`.
			var renameBindingFoundByDeclaration = [DeclarationID: RenameBinding?]()
			for found in renamesFound {
				guard case let .bound(_, fulfillingBindingIsLazyWrapper, readsRootWrappersInstance, readsWrapperFromOptionalParameter, readsOptionalWrapper, readsOptionalCycleParameter) = renameBindingByVariant[found.rename] else { continue }
				let binding = RenameBinding.bound(fulfillingBindingIsOptional: true, fulfillingBindingIsLazyWrapper: fulfillingBindingIsLazyWrapper, readsRootWrappersInstance: readsRootWrappersInstance, readsWrapperFromOptionalParameter: readsWrapperFromOptionalParameter, readsOptionalWrapper: readsOptionalWrapper, readsOptionalCycleParameter: readsOptionalCycleParameter)
				let declaration = world.declaration(of: VariantID(found.rename))
				if fulfillingBindingIsLazyWrapper {
					renameBindingFoundByDeclaration[declaration] = RenameBinding?.none
				} else if let earlier = renameBindingFoundByDeclaration[declaration] {
					renameBindingFoundByDeclaration[declaration] = earlier == binding ? binding : RenameBinding?.none
				} else {
					renameBindingFoundByDeclaration[declaration] = binding
				}
			}
			for foundNothing in renamesFoundNoDeclaration {
				guard let binding = renameBindingFoundByDeclaration[world.declaration(of: VariantID(foundNothing.rename))] ?? nil else { continue }
				renameBindingByVariant[foundNothing.rename] = binding
				unavailablePropertiesByVariant[Int(foundNothing.caller)].remove(foundNothing.fulfillingProperty)
			}
		}
		oneVariantsAnswers = nil
		self.unavailablePropertiesByVariant = unavailablePropertiesByVariant
		self.unavailablePropertiesAnsweredByNothingByVariant = unavailablePropertiesAnsweredByNothingByVariant
		self.renameBindingByVariant = renameBindingByVariant
		self.labelsAnsweredPerCall = labelsAnsweredPerCall
		self.labelsAnsweredPerCallAcrossVariants = labelsAnsweredPerCallAcrossVariants
		self.receivesReadingRootWrappersInstanceByVariant = receivesReadingRootWrappersInstanceByVariant
		self.optionalWrappersInstancesReadByVariant = optionalWrappersInstancesReadByVariant
		// The callee a pin the mock root makes after it binds the label moves to binds `nil` for every call of it, where each
		// of its calls is beneath the pin. Where another call of the callee is not, the one function that serves both takes the
		// mock root's binding as a parameter, which the mock root's own call passes `nil` and every other call the binding:
		// the answer of each call (`TypeFactsWorld.callAnswer(ofCall:of:at:)`), the pinned call's `nil`.
		var rootCallsPinningReceiveByVariant = [[Property: Set<VariantID>]](repeating: [:], count: world.variantCount)
		for variant in pinsOfReceiveByVariant.indices {
			for (property, pins) in pinsOfReceiveByVariant[variant] {
				for pin in pins where pin.isMadeAfterMockRootsBinding && !(pinsByVariant[Int(pin.variant)][property.label] ?? []).allSatisfy({ $0.contains(pin) }) {
					rootCallsPinningReceiveByVariant[variant][property, default: []].insert(pin.variant)
					pinsOfReceiveByVariant[variant][property]?.remove(pin)
				}
				if pinsOfReceiveByVariant[variant][property]?.isEmpty == true {
					pinsOfReceiveByVariant[variant][property] = nil
				}
			}
		}
		self.rootCallsPinningReceiveByVariant = rootCallsPinningReceiveByVariant
		var labelsPassedNilByCallByVariant = [[VariantID: Set<String>]](repeating: [:], count: world.variantCount)
		for (variant, callersByLabel) in labelsPassedNilByCallerByVariant.enumerated() {
			for (label, callers) in callersByLabel {
				for caller in callers {
					labelsPassedNilByCallByVariant[variant][caller, default: []].insert(label)
				}
			}
		}
		self.labelsPassedNilByCallByVariant = labelsPassedNilByCallByVariant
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
		variantsPinningRenameByVariant = pinsOfRenameByVariant.map { Set($0.map(\.variant)) }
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
		/// is not declared yet (`TypeKeyBody.spelledArgument(_:passing:to:)`), but a call made after passes the binding, so
		/// the pin's variant is then the callee, whose function binds `nil` for everything it builds, where every call of
		/// the callee is beneath the pin.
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

	/// Whether the calls into `variant` answer each read only if available of `label` its function makes `nil` or a value,
	/// so that the function takes the label as one optional parameter (`TypeFactsCallAnswers` holding `nilValue` and
	/// another answer), which each call passes as its own answer spells it
	/// (`NodeRecords.labelsPassedNil(byCallOf:from:atEdge:in:amongLabels:)`). A read that is not only if available has no call
	/// answers, and reads what its nearest declaration binds. `false` where no read only if available of the label has
	/// call answers, or one is answered `nil` alone.
	private static func answersPerCall(_ label: String, _ variant: VariantID, in world: some NodeRecordVariantFacts & TypeFactsWorld) -> Bool {
		let answers = world.reads(of: world.declaration(of: variant)).enumerated().filter { world.text(ofLabel: world.read($0.element).label) == label }.map { world.callAnswers(of: variant, at: $0.offset) }.filter { !$0.isEmpty }
		return !answers.isEmpty && answers.allSatisfy { $0.contains(.nilValue) && $0 != .nilValue }
	}

	/// Whether every call into `variant` answers each read only if available of `label` its function makes `nil` alone, so
	/// that the function reads `nil` there wherever it is written: the calls do not answer the label apart.
	private static func answersNilAtEveryCall(_ label: String, _ variant: VariantID, in world: some NodeRecordVariantFacts & TypeFactsWorld) -> Bool {
		let answers = world.reads(of: world.declaration(of: variant)).enumerated().filter { world.text(ofLabel: world.read($0.element).label) == label }.map { world.callAnswers(of: variant, at: $0.offset) }.filter { !$0.isEmpty }
		return !answers.isEmpty && answers.allSatisfy { $0 == .nilValue }
	}

	/// Whether anything the function of `variant` builds reads `label` from above the variant.
	private static func readsFromAbove(_ label: String, _ variant: VariantID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordCallSources & NodeRecordLoopFacts) -> Bool {
		world.reads(of: world.declaration(of: variant)).contains { world.text(ofLabel: world.read($0).label) == label }
	}

	/// Whether the function of `variant` reads `label` and takes it from its calls as a parameter
	/// (`TypeFactsOutcome.parameter`) at each read of it that carries a value. A read that only keys the variant
	/// (`ReadChannel.carriesValue`), such as a mock root's pin of the label, is no read of the parameter.
	private static func takesAsParameter(_ label: String, _ variant: VariantID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordCallSources & NodeRecordLoopFacts) -> Bool {
		let outcomes = zip(world.reads(of: world.declaration(of: variant)), world.outcomes(of: variant)).filter { read, _ in world.read(read).channel.carriesValue && world.text(ofLabel: world.read(read).label) == label }.map(\.1)
		return !outcomes.isEmpty && outcomes.allSatisfy { $0 == .parameter }
	}

	/// Whether the function of `variant` takes `label` from its calls as a parameter (`takesAsParameter(_:_:in:)`) and no
	/// read of it there requires it, so that a cycle parameter of it is optional (`CycleParameter`).
	private static func takesOptionallyAsCycleParameter(_ label: String, _ variant: VariantID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordCallSources & NodeRecordLoopFacts) -> Bool {
		takesAsParameter(label, variant, in: world) && !world.reads(of: world.declaration(of: variant)).contains { readID in
			let read = world.read(readID)
			return world.text(ofLabel: read.label) == label && (read.channel == .value || read.channel == .alias)
		}
	}

	/// How a rename only if available is bound where its scope is built.
	enum RenameBinding: Equatable {
		/// To `nil`: no declaration it reads is available.
		case boundToNil
		/// From the declaration it reads, which may be optional, may be a lazy wrapper, and may be a parameter a seam's root
		/// holds in a `LazilyInstantiated`, whose instance it reads; where the variant's function takes that wrapper from its
		/// calls, which pass `nil` where they see none (`readsWrapperFromOptionalParameter`), through an optional; where the
		/// declaration is itself an optional `LazilyInstantiated`, as a fill's parameter handed a wrapper only where its caller
		/// holds one (`readsOptionalWrapper`), through that optional, whose instance is the rename's optional value; where a
		/// cycle member's function takes the declaration as an optional cycle parameter (`readsOptionalCycleParameter`), from
		/// that parameter, which the rename then requires nothing of.
		case bound(fulfillingBindingIsOptional: Bool, fulfillingBindingIsLazyWrapper: Bool, readsRootWrappersInstance: Bool, readsWrapperFromOptionalParameter: Bool = false, readsOptionalWrapper: Bool = false, readsOptionalCycleParameter: Bool = false)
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
	/// - Throws: `onlyIfAvailableAnsweredApart` where the two calls see declarations of one label that differ otherwise.
	private static func context(merging existing: [String: [Binding]], with other: [String: [Binding]], readersByLabel: [String: Set<Property>], labelsRenamed: Set<String>, renameReadersByLabel: [String: Set<Property>], renamedLabelsAnsweredPerCall: Set<String>, isMockWorld: Bool) throws(NodeRecordRefusal) -> [String: [Binding]] {
		var merged = existing
		for (label, bindings) in other {
			if let existingBindings = existing[label] {
				// In a production world, a call that sees only declarations no read of the label reads, such as one of another
				// type than every receive of the label, is passed `nil` by its own call (`NodeRecords.labelsPassedNil`), as a
				// call that sees no declaration is, so the variant sees what the other call sees.
				let existingReadable = isMockWorld ? existingBindings : Self.readable(existingBindings, by: readersByLabel[label])
				let readable = isMockWorld ? bindings : Self.readable(bindings, by: readersByLabel[label])
				merged[label] = if existingReadable.isEmpty, !readable.isEmpty {
					readable
				} else if readable.isEmpty, !existingReadable.isEmpty {
					// The variant keeps what it saw, as every merge does (`mergedDeclarations(_:with:)`):
					// keeping only the readable declarations would drop one another call's merge added, and the walk would read the
					// variant again each time the two calls are met.
					existingBindings
				} else if !isMockWorld, !labelsRenamed.contains(label), readersByLabel[label] == nil {
					// No read of the label at or beneath the variant: no call hands it a declaration, whichever each sees.
					existingBindings
				} else if !isMockWorld, labelsRenamed.contains(label), Self.answersRenameApart(existingBindings, bindings, readers: renameReadersByLabel[label]) {
					// A rename only if available that one call answers and the other binds `nil` reads the label as an optional
					// parameter each call passes (`renamedLabelsAnsweredApartByVariant`): the variant sees the declaration that gives
					// the rename a value, whichever call is met first.
					try Self.bindingsGivingRenameValue(existingBindings, bindings, readers: renameReadersByLabel[label], isAnsweredPerCall: renamedLabelsAnsweredPerCall.contains(label))
				} else {
					Self.bindings(merging: existingBindings, with: bindings)
				}
			} else {
				merged[label] = bindings
			}
		}
		return merged
	}

	/// Whether one of two calls of a variant sees a declaration of a label that gives a rename of it (`readers`, the forms its
	/// renames read) a value and the other sees none at all: declarations only being built around it or built after it, none
	/// of them only hidden (`isHidden(atOneCallOf:_:)` judges those). A call that sees an available declaration of no form
	/// the rename reads, another type under the label, answers it otherwise, which the merge refuses: the parameter each call
	/// passes would be of that other type.
	private static func answersRenameApart(_ bindings: [Binding], _ otherBindings: [Binding], readers: Set<Property>?) -> Bool {
		!isHidden(bindings) && !isHidden(otherBindings) && readable(bindings, by: readers).isEmpty != readable(otherBindings, by: readers).isEmpty
	}

	/// Of two calls' declarations of a label that one gives a rename only if available a value and the other none, those that
	/// give it one.
	/// - Throws: `onlyIfAvailableAnsweredApart` where the other call sees a declaration of another type than the rename reads,
	///   unless each call passes its own answer (`isAnsweredPerCall`, `answersPerCall(_:_:in:)`), which that call answers `nil`.
	private static func bindingsGivingRenameValue(_ existingBindings: [Binding], _ bindings: [Binding], readers: Set<Property>?, isAnsweredPerCall: Bool) throws(NodeRecordRefusal) -> [Binding] {
		let existingGivesNone = readable(existingBindings, by: readers).isEmpty
		guard isAnsweredPerCall || !seesOtherTypeThanRenameReads(existingGivesNone ? existingBindings : bindings) else { throw .onlyIfAvailableAnsweredApart }
		return existingGivesNone ? bindings : existingBindings
	}

	/// Whether `bindings`, which give a rename only if available of their label no value, hold an available declaration of
	/// another type than the rename reads that is no instantiator: a call that sees it would pass the rename's parameter a value
	/// of that other type, so the calls are refused rather than answered apart. An instantiator of the label binds the rename
	/// `nil`, as the walk does.
	private static func seesOtherTypeThanRenameReads(_ bindings: [Binding]) -> Bool {
		bindings.contains { $0.state == .available && !$0.property.propertyType.isInstantiator }
	}

	/// Those of `bindings` that are available and provide a form one of `readers` reads
	/// (`ScopeGenerator.provides(_:aFormReadBy:)`): the declarations a read of their label can be given. A declaration
	/// being built around the call, or built after it, gives a read only if available `nil`, as the tree passes it.
	private static func readable(_ bindings: [Binding], by readers: Set<Property>?) -> [Binding] {
		bindings.filter { binding in
			binding.state == .available && (readers ?? []).contains { ScopeGenerator.provides(binding.property, aFormReadBy: $0) }
		}
	}

	/// By declaration, `readersByDeclaration` of it and of every declaration beneath it, as
	/// `labelsRead(atOrBeneathEachDeclarationAmong:in:)` folds labels: declarations on one cycle reach each other, so the passes
	/// go on until no union grows.
	private static func readersAtOrBeneathEachDeclaration(_ readersByDeclaration: [[String: Set<Property>]], in world: some NodeRecordWholeWorld) -> [[String: Set<Property>]] {
		var readersBeneath = readersByDeclaration
		var grew = true
		while grew {
			grew = false
			for declaration in (0..<world.declarationCount).reversed() {
				for child in world.edges(from: DeclarationID(declaration)) {
					for (label, readers) in readersBeneath[Int(child)] where !readers.isSubset(of: readersBeneath[declaration][label] ?? []) {
						readersBeneath[declaration][label, default: []].formUnion(readers)
						grew = true
					}
				}
			}
		}
		return readersBeneath
	}

	/// Those of `labels` that the subtree of `declaration` reads from above it (`TypeFactsRecordReads.reads(of:)`): the
	/// labels whose declaration above it a read beneath it can find, which are all its calls can answer apart.
	/// By declaration, the followed labels its subtree reads, wherever a node of it declares them again: the union of what
	/// the facts fold as each declaration's subtree reads from above it (`reads(of:)`), over every declaration at or
	/// beneath it, each declaration's reads read once. Declarations on one cycle reach each other, so the passes go on
	/// until no union grows.
	private static func labelsRead(atOrBeneathEachDeclarationAmong labels: Set<String>, in world: some NodeRecordWholeWorld) -> [Set<String>] {
		var labelsByDeclaration = (0..<world.declarationCount).map { declaration in
			Set(world.reads(of: DeclarationID(declaration)).lazy.map { world.read($0) }.filter(\.channel.asksAboutLabel).map { world.text(ofLabel: $0.label) }.filter { labels.contains($0) })
		}
		var grew = true
		while grew {
			grew = false
			for declaration in (0..<world.declarationCount).reversed() {
				for child in world.edges(from: DeclarationID(declaration)) where !labelsByDeclaration[Int(child)].isSubset(of: labelsByDeclaration[declaration]) {
					labelsByDeclaration[declaration].formUnion(labelsByDeclaration[Int(child)])
					grew = true
				}
			}
		}
		return labelsByDeclaration
	}

	/// What a variant sees of one followed label where one call of it sees `existing` and another `other`, both
	/// declarations of it (`context(merging:with:isMockWorld:)`). In a mock's world, a call that sees the label only
	/// hidden sees no declaration of it, so the variant sees what the other call sees; otherwise the declarations merge
	/// (`mergedDeclarations(_:with:)`). The rows' walk above a read only if available folds
	/// what each path's call sees with it (`MockWorldParents`), so a row answers as the world built whole does.
	static func bindings(merging existing: [Binding], with other: [Binding]) -> [Binding] {
		if isHidden(existing) != isHidden(other) {
			isHidden(existing) ? other : existing
		} else {
			mergedDeclarations(existing, with: other)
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

	/// `bindings`, which one call sees of a label nearest first, without each declaration seen only hidden
	/// (`hiddenAvailable`) behind a nearer one it does not see hidden: a look-up finds the nearer one first, and a hidden one
	/// gives a read nothing, so where a nearer declaration is seen, a call that also sees a hidden one answers the label as a
	/// call that sees only the nearer one does.
	private static func droppingHiddenBehindNearer(_ bindings: [Binding]) -> [Binding] {
		guard let nearer = bindings.firstIndex(where: { $0.state != .hiddenAvailable }) else { return bindings }
		return bindings.enumerated().filter { index, binding in index <= nearer || binding.state != .hiddenAvailable }.map(\.element)
	}

	/// The declarations of one label two calls see, `existing` and `other`: `existing` in its order, each declaration in it
	/// the optional one where the other call sees the same declaration in its optional form, then each declaration only
	/// `other` sees, in its order, which provides no form another declaration of the label provides (its type, its unwrapped
	/// type, or its lazy wrapper's instance): an `Instantiator`, or any declaration but a `LazilyInstantiated` one or one
	/// whose type another's wraps in `LazilyInstantiated`, which provide one form alike.
	///
	/// The merge only grows `existing`, which is why the walk that folds every call of a variant into its context ends
	/// (`init(world:rootParameters:rootLazilyInstantiatedInstanceProperties:receivesPassedNil:seamTree:madeFilledCalls:)`, which reads a variant again only where its context changed): it keeps every declaration of `existing`
	/// where it is, changes one only to its optional form or to being hidden by a scope being built, never back, and adds
	/// only a declaration of another unwrapped type than any it holds. Each such change takes one of finitely many steps
	/// up, so a variant's context changes a bounded number of times, however its calls are met. A declaration is matched
	/// with the other call's by its unwrapped property, never by position: two calls can see a label's declarations in
	/// another order (a mock binds its own overrides before a receive it declares, and a call beneath that receive sees the
	/// receive nearer), and pairing by position would trade one declaration for another and could undo an earlier merge.
	private static func mergedDeclarations(_ existing: [Binding], with otherSeen: [Binding]) -> [Binding] {
		// A declaration a call sees only hidden behind a nearer one gives no read anything, and no look-up reaches it past the
		// nearer one, so the other call's declarations are taken without it.
		let other = Self.droppingHiddenBehindNearer(otherSeen)
		var otherUnmatched = other
		var merged = existing.map { existingBinding in
			guard let index = otherUnmatched.firstIndex(where: { $0.property.asUnwrappedProperty == existingBinding.property.asUnwrappedProperty }) else {
				return existingBinding
			}
			let otherBinding = otherUnmatched.remove(at: index)
			var binding = !existingBinding.property.typeDescription.isOptional && otherBinding.property.typeDescription.isOptional ? otherBinding : existingBinding
			binding.isHiddenByScopeBeingBuilt = existingBinding.isHiddenByScopeBeingBuilt || otherBinding.isHiddenByScopeBeingBuilt
			return binding
		}
		let existingProperties = Set(existing.map(\.property.asUnwrappedProperty))
		let seesNearerDeclaration = merged.contains { $0.state != .hiddenAvailable }
		for binding in other where !existingProperties.contains(binding.property.asUnwrappedProperty) && !(seesNearerDeclaration && binding.state == .hiddenAvailable) {
			merged.append(binding)
		}
		return merged
	}

	/// The declaration in `context` a read only if available of `property` is passed, or `nil` where none is available.
	/// A declaration still being built, or built after the branch, is passed nothing: where the tree passes a builder of
	/// its loop instead, the loop's member rebinds it at its top, which its context holds (`TypeFactsWorld.madeAgain(of:)`).
	private static func declaration(reading property: Property, in context: [String: [Binding]]) -> Binding? {
		(context[property.label] ?? []).first { binding in
			binding.state == .available && (ScopeGenerator.provides(binding.property, aFormReadBy: property) || binding.optionalWrappersInstance.map(property.formsReadByOnlyIfAvailableReceive.contains) == true)
		}
	}

	/// The pins of the mock root's binding of the label of `dependency`, which a variant's type receives only if
	/// available, that required receives above some call of the variant make to a form it cannot read, so that the mock
	/// passes it `nil` beneath them as production does (`NearestDeclarations.resolvingPassesNil(to:receivedBy:on:)`), and
	/// whether every call that reads the mock root's binding of the label is beneath one; none, at no call, where
	/// `pinsOfCalls` is empty: no call reads that binding of a label pinned from above.
	/// - Throws: `onlyIfAvailableAnsweredApart` where only some calls are beneath such a receive and two receives above
	///   one call make the pin, so that no one variant's function binds `nil` for what is beneath it.
	private static func pins(of dependency: Dependency, among pinsOfCalls: Set<Set<Pin>>) throws(NodeRecordRefusal) -> (pins: Set<Pin>, isPinnedAtEveryCall: Bool) {
		var pins = Set<Pin>()
		var isPinnedAtEveryCall = !pinsOfCalls.isEmpty
		var pinsOnlyOncePerCall = true
		for pinsAbove in pinsOfCalls {
			let pinning = pinsAbove.filter { DependencyTreeGenerator.requiredReceive(reading: $0.propertiesRead, pinsReceiveOf: dependency) }
			pins.formUnion(pinning)
			isPinnedAtEveryCall = isPinnedAtEveryCall && !pinning.isEmpty
			pinsOnlyOncePerCall = pinsOnlyOncePerCall && pinning.count <= 1
		}
		guard isPinnedAtEveryCall || pinsOnlyOncePerCall else { throw .onlyIfAvailableAnsweredApart }
		return (pins, isPinnedAtEveryCall)
	}

	/// The labels the call `caller` makes of `variant` passes `nil`: those of receives only if available, and of renames
	/// only if available, that the call is beneath a pin of, where every call no pin holds is made beneath a declaration of
	/// the label again. The variant's one function takes the label from its calls, and each such call passes the
	/// declaration it sees, as 2.4.5 writes a function for each call (graph fuzzer area seed A-34).
	func labelsPassedNilByCall(of variant: VariantID, from caller: VariantID) -> Set<String> {
		labelsPassedNilByCallByVariant.indices.contains(Int(variant)) ? labelsPassedNilByCallByVariant[Int(variant)][caller] ?? [] : []
	}

	/// The properties `variant`'s construction is passed `nil` for.
	func unavailableProperties(of variant: VariantID) -> Set<Property> {
		if let oneVariantsAnswers {
			oneVariantsAnswers.variant == variant ? oneVariantsAnswers.unavailableProperties : []
		} else {
			unavailablePropertiesByVariant[Int(variant)]
		}
	}

	/// The receives only if available `variant`'s construction is passed `nil` for that no declaration answers in any form
	/// anywhere on its path: none the variant sees, and none the seam tree of a fill on its path declares where the place's
	/// path cannot carry it. A fill, or a node a fill's tree builds, passes `nil` for these alone; any other receive the world
	/// finds unavailable keeps the tree (`NodeRecords.fillOnlyIfAvailableDischarges`).
	func unavailablePropertiesAnsweredByNothing(of variant: VariantID) -> Set<Property> {
		unavailablePropertiesAnsweredByNothingByVariant.indices.contains(Int(variant)) ? unavailablePropertiesAnsweredByNothingByVariant[Int(variant)] : []
	}

	/// The instances `variant`'s construction reads of the `LazilyInstantiated` wrappers a seam's root holds its parameters
	/// in: one for each receive only if available of the variant whose nearest declaration is such a parameter, which the
	/// tree passes the wrapper's instance (`lazilyInstantiatedInstanceSource(of:boundAs:)`). The variant's key does not say
	/// so, since rule 1 keys that read alike whether the root's parameter answers it or nothing does.
	func rootWrappersInstancesRead(by variant: VariantID) -> Set<Property> {
		receivesReadingRootWrappersInstanceByVariant.indices.contains(Int(variant)) ? Set(receivesReadingRootWrappersInstanceByVariant[Int(variant)].map(\.asUnwrappedProperty)) : []
	}

	/// The receives only if available `variant`'s construction reads through a `LazilyInstantiated` a fill takes optionally,
	/// where that wrapper is the nearest declaration of the label: each in its optional form, which the construction reads
	/// as the wrapper's instance through the optional (`token?.instance`), as the tree does
	/// (`Scope.Fill.optionalLazilyInstantiatedLabels`, `lazilyInstantiatedInstanceSource(of:boundAs:)`).
	func optionalWrappersInstancesRead(by variant: VariantID) -> Set<Property> {
		optionalWrappersInstancesReadByVariant.indices.contains(Int(variant)) ? optionalWrappersInstancesReadByVariant[Int(variant)] : []
	}

	/// The receives only if available of `variant` that only some of its calls are beneath a required receive that pins
	/// them (`MockRootNames.pinsFromAbove(label:)`), each with the variants whose types declare those receives: the one
	/// function that serves every call reads the mock root's binding as a parameter, which each of those variants binds
	/// to `nil` for everything it builds (`NodeRecords.MockNamesReadApart.bindNamesToNil(beneathPinsFoundBy:)`).
	func variantsPinningReceives(of variant: VariantID) -> [Property: Set<VariantID>] {
		variantsPinningReceiveByVariant.indices.contains(Int(variant)) ? variantsPinningReceiveByVariant[Int(variant)] : [:]
	}

	/// The variants whose types declare the required receives that pin the fulfilling label of `variant`, a rename only if
	/// available, at only some of its calls: its one statement reads the mock root's name apart of the label, which each of
	/// those variants binds to `nil` for everything it builds (`NodeRecords.MockNamesReadApart.bindNamesToNil(beneathPinsFoundBy:in:)`).
	func variantsPinningRename(of variant: VariantID) -> Set<VariantID> {
		variantsPinningRenameByVariant.indices.contains(Int(variant)) ? variantsPinningRenameByVariant[Int(variant)] : []
	}

	/// The receives only if available of `variant` that a required receive of the mock root's own type pins at the mock
	/// root's calls of some variants made after it binds the label, which other calls of those variants are not beneath,
	/// each with those variants: the one function that serves every call reads the mock root's binding as a parameter,
	/// which the mock root's call of each of those variants passes `nil` (`NodeRecords.MockNamesReadApart.namesPassedNilByRootCall`).
	func rootCallsPinningReceives(of variant: VariantID) -> [Property: Set<VariantID>] {
		rootCallsPinningReceiveByVariant.indices.contains(Int(variant)) ? rootCallsPinningReceiveByVariant[Int(variant)] : [:]
	}

	/// Answers of one variant, every other variant finding every receive only if available available and binding no
	/// rename: those a row of the mock worlds' shared graph makes for the one variant it is of, answered for the world it
	/// is made for (`MockWorldsRows`). They hold the one variant's answers alone, with no column by variant, since a row is
	/// made per variant and a column per row would grow with the rows times the variants.
	init(answering variant: VariantID, unavailableProperties: Set<Property>, renameBinding: RenameBinding?) {
		oneVariantsAnswers = (variant, unavailableProperties, renameBinding)
		unavailablePropertiesByVariant = []
		unavailablePropertiesAnsweredByNothingByVariant = []
		renameBindingByVariant = []
		labelsAnsweredPerCall = []
		labelsAnsweredPerCallAcrossVariants = []
		// A row holds no column by variant, which `rootWrappersInstancesRead(by:)` reads as no wrapper's instance read.
		receivesReadingRootWrappersInstanceByVariant = []
		optionalWrappersInstancesReadByVariant = []
		followedLabels = []
		variantsPinningReceiveByVariant = []
		rootCallsPinningReceiveByVariant = []
		labelsPassedNilByCallByVariant = []
		variantsPinningRenameByVariant = []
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
		/// Where the property is a `LazilyInstantiated` a fill takes optionally, the optional instance a receive only if
		/// available reads through it (`optionalWrappersInstancesRead(by:)`).
		var optionalWrappersInstance: Property?

		/// Whether a read of `property` is of the instance of the wrapper a seam's root holds.
		/// - Throws: `lazy` where only some of the calls that see this declaration see that wrapper.
		func readsRootWrappersInstance(_ property: Property) throws(NodeRecordRefusal) -> Bool {
			let readsInstance = rootWrappersInstance == property.asUnwrappedProperty
			guard !(readsInstance && readsRootWrappersInstanceAtSomeCalls) else { throw .lazy }
			return readsInstance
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
	/// By variant: those of `unavailablePropertiesByVariant` no declaration answers anywhere on the variant's path.
	private let unavailablePropertiesAnsweredByNothingByVariant: [Set<Property>]
	/// By variant.
	private let receivesReadingRootWrappersInstanceByVariant: [Set<Property>]
	/// By variant: the receives only if available whose nearest declaration is a wrapper a fill takes optionally, each in
	/// the optional form the construction reads through it (`optionalWrappersInstancesRead(by:)`).
	private let optionalWrappersInstancesReadByVariant: [Set<Property>]
	/// By variant: set for a rename only if available.
	private let renameBindingByVariant: [RenameBinding?]
	/// In a mock's world with a cycle, the labels a scope being built around one call of a variant hides whose calls answer
	/// each read of them only if available `nil` or a value (`answersPerCall(_:_:in:)`): the function of each variant that
	/// reads one so takes it as one optional parameter, which each call passes as its own answer spells it, `nil` at a call
	/// a scope being built hides it from (`NodeRecords.labelsPassedNil(byCallOf:from:atEdge:in:amongLabels:)`). Empty in any other
	/// world.
	let labelsAnsweredPerCall: Set<String>
	/// Of `labelsAnsweredPerCall`, those that two variants of one declaration answer apart, one seeing the label only hidden
	/// by a scope being built around its call and another seeing its declaration, where no variant's calls differ: the
	/// answers of the variants built alike are folded for these labels on a cycle too
	/// (`NodeRecords.answersOfVariantsBuiltAlike`).
	let labelsAnsweredPerCallAcrossVariants: Set<String>
	/// By variant, the receives only if available that only some calls of it are beneath a pin of, with the variants whose
	/// required receives pin them; empty where the world follows no label.
	private let variantsPinningReceiveByVariant: [[Property: Set<VariantID>]]
	/// By variant, the receives only if available the mock root's own pins reach at only its calls of some variants, with
	/// those variants (`rootCallsPinningReceives(of:)`); empty where the world follows no label.
	private let rootCallsPinningReceiveByVariant: [[Property: Set<VariantID>]]
	/// By variant, the labels each caller beneath a pin of them passes its one function `nil` (`labelsPassedNilByCall(of:from:)`);
	/// empty where the world follows no label.
	private let labelsPassedNilByCallByVariant: [[VariantID: Set<String>]]

	/// By rename variant, the variants whose required receives pin its fulfilling label at only some of its calls
	/// (`variantsPinningRename(of:)`); empty where the world follows no label.
	private let variantsPinningRenameByVariant: [Set<VariantID>]
}

extension OnlyIfAvailableAnswers {
	/// How the variants of one declaration see one label in a mock's world: whether one sees it only hidden by a scope
	/// being built around its call and another sees a declaration of it.
	fileprivate struct LabelSeenByVariantsOfOneDeclaration {
		var isHiddenByScopeBeingBuiltAtOneVariant = false
		var isSeenAtAnother = false
		var variants = [VariantID]()

		mutating func add(_ variant: VariantID, seeing bindings: [Binding]) {
			if OnlyIfAvailableAnswers.isHidden(bindings) {
				isHiddenByScopeBeingBuiltAtOneVariant = isHiddenByScopeBeingBuiltAtOneVariant || bindings.contains(where: \.isHiddenByScopeBeingBuilt)
			} else {
				isSeenAtAnother = true
			}
			variants.append(variant)
		}
	}
}
