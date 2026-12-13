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
	/// The claim of `declaration` as a node on a cycle, which discharges the refusal of the cycle, or `nil` where it is on
	/// none. A node on a cycle another kind claims is that kind's, closed on as this kind's is
	/// (`NodeRecords.kindAndRefusals(of:in:filledCalls:)`).
	static func cycleClaim(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordCycleFacts) -> NodeRecordClaim? {
		guard world.isOnCycle(declaration) else { return nil }
		return NodeRecordClaim(kind: .cycle, discharges: [.cycle])
	}

	/// The record of `declaration`'s place, a node of kind `cycle`: built by its initializer as a stage-1 node is, its
	/// children's places among which a call back to a place being built above it is that call's closing place
	/// (`closingRecord(closingOn:from:functionName:cycleArguments:in:)`).
	static func cycleRecord(
		of declaration: DeclarationID,
		variant: VariantID,
		in world: some NodeRecordVariantFacts,
		lazilyInstantiatedInstanceProperties: Set<Property>,
		typesDeclaredEscaping: Set<TypeDescription>,
		children: [GeneratedCode],
	) throws(NodeRecordRefusal) -> BuiltPlaceRecord {
		try builtByInitializerRecord(
			of: declaration,
			variant: variant,
			in: world,
			lazilyInstantiatedInstanceProperties: lazilyInstantiatedInstanceProperties,
			typesDeclaredEscaping: typesDeclaredEscaping,
			children: children,
		)
	}

	/// `argument`, `nil` where a call that closes a cycle while it builds `builtProperty`, a lazy wrapper of the argument's
	/// label, passes it: the wrapper is still being built, as 2.4.6's call inside it passes `nil`
	/// (`LazilyInstantiated<T2> { __safeDI_v2(v2: nil) }`).
	static func passingNil(ofLabelBeingBuilt builtProperty: Property, for argument: PlaceRead) -> PlaceRead {
		guard argument.label == builtProperty.label, argument.property.typeDescription.isOptional, !argument.property.asUnwrappedProperty.propertyType.isLazilyInstantiated, builtProperty.propertyType.isLazilyInstantiated else { return argument }
		return PlaceRead(argumentLabel: argument.argumentLabel, label: argument.label, property: argument.property, source: .nil)
	}

	/// Whether `parameter` is a lazy wrapper that is not `Sendable` whose instance the function's tree reads, which no call may
	/// capture into a `@Sendable` function: a
	/// function built inside one, or that hands the label to a call made inside one, takes the wrapper's value instead
	/// (`valueForm(of:)`), which each call reads at the call, as 2.4.6 writes such a function (`__safeDI_v1(v2: v2.instance)`,
	/// and `nil` beneath the label being built). The records' functions built two ways and the mock's capture fold take it so.
	static func crossesIntoSendableFunction(_ parameter: TypeFactsParameter) -> Bool {
		let wrapper = parameter.property.asUnwrappedProperty
		return parameter.readsInstanceOfWrapper && wrapper.propertyType.isLazilyInstantiated && wrapper.propertyType.isNonSendableWrapper
	}

	/// `parameter`'s value, where it crosses into a `@Sendable` function (`crossesIntoSendableFunction(_:)`), optional where the
	/// wrapper is.
	static func valueForm(of parameter: TypeFactsParameter) -> TypeFactsParameter {
		guard crossesIntoSendableFunction(parameter), let instance = parameter.property.asUnwrappedProperty.asLazilyInstantiatedInstanceProperty else { return parameter }
		return TypeFactsParameter(property: parameter.property.typeDescription.isOptional ? instance.asOptionalProperty : instance, readsInstanceOfWrapper: false)
	}

	/// The crossing labels declared above a variant, those of them an actor between holds, and those of them a closure
	/// beneath such an actor captures.
	private struct ActorCaptureLabels {
		var declared = Set<String>()
		var heldByActor = Set<String>()
		var capturedForActor = Set<String>()

		func isSubset(of other: ActorCaptureLabels) -> Bool {
			declared.isSubset(of: other.declared) && heldByActor.isSubset(of: other.heldByActor) && capturedForActor.isSubset(of: other.capturedForActor)
		}

		func union(_ other: ActorCaptureLabels) -> ActorCaptureLabels {
			ActorCaptureLabels(declared: declared.union(other.declared), heldByActor: heldByActor.union(other.heldByActor), capturedForActor: capturedForActor.union(other.capturedForActor))
		}

		mutating func remove(_ label: String) {
			declared.remove(label)
			heldByActor.remove(label)
			capturedForActor.remove(label)
		}
	}

	/// Whether a closure outside every `@Sendable` function that captures a lazy wrapper crossing into a `@Sendable` function
	/// (`crossesIntoSendableFunction(_:)`) is sent to an actor's initializer. The functions of the types in
	/// `valueTakingLabelsByType` take the wrapper's value (`valueForm(of:)`); the first such function on a path from the
	/// wrapper's declaration is called with the wrapper's instance, read in its caller's function, which captures the
	/// wrapper, as does every closure made beneath the declaration that calls that function: the closure of a lazy wrapper or
	/// an `Instantiator` that builds the first such node, or a node between it and the declaration. Where an actor built
	/// with its initializer (`isActorBuiltWithInitializer(_:in:)`) is between the declaration and such a closure, its
	/// initializer would be sent the closure, which captures the wrapper, which is not `Sendable`. Such a world keeps the
	/// plan's form, which refuses the read inside the `@Sendable` function, as 2.4.5 and 2.4.6 refuse it. A node whose caller
	/// takes the value already, or that its caller builds at once, captures nothing, and beneath the wrapper of the label
	/// being built each call passes `nil` (`passingNil(ofLabelBeingBuilt:for:)`). One walk over the world's variants: a
	/// variant two paths share is walked again only with a label that no walk of it had before in the same place, so each is
	/// walked a few times per crossing label.
	static func sendsCapturedWrapperToActor(valueTakingLabelsByType: [TypeDescription: Set<String>], in world: some NodeRecordWholeWorld) -> Bool {
		let crossingLabels = valueTakingLabelsByType.values.reduce(into: Set<String>()) { $0.formUnion($1) }
		// The labels of the walks of each variant so far.
		var walked = [ActorCaptureLabels?](repeating: nil, count: world.variantCount)
		var stack = [(variant: world.rootVariant, above: ActorCaptureLabels())]
		walked[Int(world.rootVariant)] = ActorCaptureLabels()
		while let (variant, above) = stack.popLast() {
			let declaration = world.declaration(of: variant)
			// The labels still read from the wrapper above whose value this variant's function takes.
			let takesValue = (valueTakingLabelsByType[world.scope(of: declaration).instantiable.concreteInstantiable] ?? []).intersection(above.declared)
			var labels = above
			switch world.kind(of: declaration) {
			case .sendableInstantiator, .sendableErasedInstantiator, .sendableLazy:
				guard takesValue.isDisjoint(with: above.capturedForActor) else { return true }
				// Nothing inside a `@Sendable` function captures the wrapper.
				continue
			case .instantiator, .erasedInstantiator, .lazy:
				// The closure that builds the variant is made in its parent's function, beneath the actors above it: where the
				// variant's function takes the value, the closure reads the instance, and otherwise it calls a function that does.
				guard takesValue.isDisjoint(with: above.capturedForActor.union(above.heldByActor)) else { return true }
				labels.capturedForActor.formUnion(above.heldByActor)
			case .constant, .alias, .hole:
				guard takesValue.isDisjoint(with: above.capturedForActor) else { return true }
			}
			if variant != world.rootVariant, isActorBuiltWithInitializer(declaration, in: world) {
				labels.heldByActor.formUnion(above.declared)
			}
			// Beneath a function that takes the value, and beneath the wrapper of the label being built, nothing reads the
			// wrapper.
			for label in takesValue.union(world.property(of: declaration).map { [$0.label] } ?? []) {
				labels.remove(label)
			}
			for label in labelsDeclared(by: declaration, in: world) where crossingLabels.contains(label) {
				labels.remove(label)
				labels.declared.insert(label)
			}
			for callee in world.calls(of: variant) where walked[Int(callee)].map({ !labels.isSubset(of: $0) }) ?? true {
				walked[Int(callee)] = walked[Int(callee)]?.union(labels) ?? labels
				stack.append((callee, labels))
			}
		}
		return false
	}

	/// Whether `declaration` is built in a `@Sendable` function of its own.
	static func buildsInSendableFunction(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> Bool {
		switch world.kind(of: declaration) {
		case .sendableInstantiator, .sendableErasedInstantiator, .sendableLazy:
			true
		case .constant, .instantiator, .erasedInstantiator, .lazy, .alias, .hole:
			false
		}
	}

	/// Whether `fill`, a fill of the seam call `call`, closes on `closedOnFill`, a fill of the seam call `closedOnCall` above
	/// it, whose function the call's dispatcher then re-enters by name. A fill of the same place of the same seam does: the
	/// dispatcher names the closed-on fill's function. So does a fill of another place where `call`'s seam is among
	/// `seamsCalledOutsideFills` and both fills read nothing from above but the label each fills: the dispatcher names the
	/// call's own fill function, which a call of the seam outside every fill declares, and the fill's tree builds what that
	/// function builds, as 2.4.5 declares each call's fill once at the root's top. Any other fill is built afresh beneath
	/// the call, as 2.4.5 builds each call's fill from its own function: a fill of another seam's place, or of another place
	/// of the seam, built only inside fills, whose function no call declares, or one that reads a label its place answers.
	static func closesOnFill(_ closedOnFill: DeclarationID, ofCall closedOnCall: DeclarationID, as fill: DeclarationID, ofCall call: DeclarationID, seamsCalledOutsideFills: Set<TypeDescription>, in world: some NodeRecordVariantFacts) -> Bool {
		guard world.scope(of: closedOnCall).seamCall != nil else { return false }
		let seam = world.scope(of: call).instantiable.concreteInstantiable
		if world.scope(of: closedOnCall).instantiable.concreteInstantiable == seam, world.property(of: closedOnFill)?.label == world.property(of: fill)?.label {
			return true
		} else {
			return seamsCalledOutsideFills.contains(seam) && readsOnlyItsOwnLabel(fill, in: world) && readsOnlyItsOwnLabel(closedOnFill, in: world)
		}
	}

	/// Whether the tree of `fill` reads nothing from above it but the label it fills, which a cycle through the fill reads.
	static func readsOnlyItsOwnLabel(_ fill: DeclarationID, in world: some NodeRecordVariantFacts) -> Bool {
		let ownLabel = world.property(of: fill)?.label
		return world.reads(of: fill).allSatisfy { read in
			let label = world.read(read).label
			return label >= 0 && world.text(ofLabel: label) == ownLabel
		}
	}

	/// The seams a call reached from the root along a route that enters no fill calls, and that no call inside a fill lays
	/// out a fill of afresh: each call outside the fills declares its fills' functions, which the root then declares once at
	/// its top, where a call of the seam inside a fill may name them (`closesOnFill`). A call inside a fill whose own fill
	/// builds another type than the fill around it lays that fill out where it is, so the root keeps the seam's fill
	/// functions where each call declares them, out of reach of a call inside another fill.
	static func seamsCalledOutsideFills(in world: some NodeRecordVariantFacts) -> Set<TypeDescription> {
		var seams = Set<TypeDescription>()
		var isReached = Set<DeclarationID>()
		var fills = [DeclarationID]()
		var pending = [world.rootDeclaration]
		while let declaration = pending.popLast() {
			guard isReached.insert(declaration).inserted else { continue }
			if world.scope(of: declaration).seamCall != nil {
				seams.insert(world.scope(of: declaration).instantiable.concreteInstantiable)
			}
			for target in world.edges(from: declaration) {
				if world.construction(of: target) == .fill {
					fills.append(target)
				} else {
					pending.append(target)
				}
			}
		}
		// Each fill's tree, down to the fills of the calls inside it, which are walked from their own nodes.
		var isFillWalked = Set<DeclarationID>()
		while !seams.isEmpty, let fill = fills.popLast() {
			guard isFillWalked.insert(fill).inserted else { continue }
			let fillType = world.scope(of: fill).instantiable.concreteInstantiable
			var isReachedBeneathFill: Set<DeclarationID> = [fill]
			var pendingBeneathFill = [fill]
			while let declaration = pendingBeneathFill.popLast() {
				let isSeamCall = world.scope(of: declaration).seamCall != nil
				for target in world.edges(from: declaration) {
					if world.construction(of: target) == .fill {
						fills.append(target)
						if isSeamCall, world.scope(of: target).instantiable.concreteInstantiable != fillType {
							seams.remove(world.scope(of: declaration).instantiable.concreteInstantiable)
						}
					} else if isReachedBeneathFill.insert(target).inserted {
						pendingBeneathFill.append(target)
					}
				}
			}
		}
		return seams
	}

	/// The labels `declaration`'s body declares: what it instantiates, what it is forwarded and the names it gives aliases.
	static func labelsDeclared(by declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordCycleFacts) -> [String] {
		world.scope(of: declaration).instantiable.dependencies.compactMap { dependency in
			switch dependency.source {
			case .instantiated, .forwarded, .aliased:
				dependency.property.label
			case .received:
				nil
			}
		}
	}

	/// By declaration, whether it is on a cycle of `world`'s graph that passes through no fill edge: a strongly connected
	/// component of more than one declaration, or one with an edge to itself, of the graph without its fill edges. One pass
	/// over the declarations and their edges (Tarjan's walk, on an explicit stack).
	static func declarationsOnCycleWithoutFills(in world: some NodeRecordEdgeFacts & NodeRecordWorldCounts) -> [Bool] {
		let count = world.declarationCount
		let successors = (0..<Int32(count)).map { declaration in
			world.edgeFacts(from: declaration).filter { !$0.isFill }.map { Int($0.child) }
		}
		var index = [Int](repeating: -1, count: count)
		var lowLink = [Int](repeating: 0, count: count)
		var isOnStack = [Bool](repeating: false, count: count)
		var componentStack = [Int]()
		var isOnCycle = [Bool](repeating: false, count: count)
		var nextIndex = 0
		for start in 0..<count where index[start] < 0 {
			var walk = [(node: start, next: 0)]
			index[start] = nextIndex
			lowLink[start] = nextIndex
			nextIndex += 1
			componentStack.append(start)
			isOnStack[start] = true
			while let (node, next) = walk.last {
				if next < successors[node].count {
					walk[walk.count - 1].next += 1
					let target = successors[node][next]
					if index[target] < 0 {
						index[target] = nextIndex
						lowLink[target] = nextIndex
						nextIndex += 1
						componentStack.append(target)
						isOnStack[target] = true
						walk.append((node: target, next: 0))
					} else if isOnStack[target] {
						lowLink[node] = min(lowLink[node], index[target])
					}
					continue
				}
				walk.removeLast()
				if let parent = walk.last?.node {
					lowLink[parent] = min(lowLink[parent], lowLink[node])
				}
				guard lowLink[node] == index[node] else { continue }
				var component = [Int]()
				while let member = componentStack.popLast() {
					isOnStack[member] = false
					component.append(member)
					if member == node {
						break
					}
				}
				let isCycle = component.count > 1 || successors[node].contains(node)
				for member in component {
					isOnCycle[member] = isCycle
				}
			}
		}
		return isOnCycle
	}

	/// The record of the place at which a call closes a cycle on `declaration`, whose place is being built above the call:
	/// a call of the function that place declares, named `functionName` where the bodies between rename it
	/// (`CycleFunctionNames`), which forwards what that place's wrapper forwards, and passes the function's parameters
	/// `cycleArguments` (`cycleArguments(of:lazilyInstantiatedInstanceProperties:)`). `caller` is the
	/// variant whose body holds the call,
	/// which a production closer reads nothing of; a mock's closer, which passes what its caller binds, takes this site.
	static func closingRecord(closingOn declaration: DeclarationID, building builtDeclaration: DeclarationID? = nil, from caller: VariantID, functionName: String? = nil, cycleArguments: [PlaceRead] = [], in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts & NodeRecordCycleFacts, enteredSlots: MockEnteredSlots? = nil) throws(NodeRecordRefusal) -> PlaceRecord {
		// Every node a call reaches is built as a property: the root is called by none.
		guard let property = world.property(of: declaration) else { throw .noInitializer }
		// The call builds its own declaration, which is the closed-on one's twin of the same label and type where they
		// differ: its wrapper around the twin's function.
		let builtDeclaration = builtDeclaration ?? declaration
		guard let builtProperty = world.property(of: builtDeclaration) else { throw .noInitializer }
		let instantiable = world.scope(of: declaration).instantiable
		var closer = ClosingPlaceRecord(
			property: builtProperty,
			isErased: world.isErased(builtDeclaration),
			isExtension: instantiable.declarationType.isExtension,
			closedOnFunctionName: functionName ?? ScopeGenerator.functionName(toBuildPropertyNamed: property.label),
			forwardedProperties: instantiable.dependencies.filter { $0.source == .forwarded }.map(\.property).sorted(),
			cycleArguments: cycleArguments.map { passingNil(ofLabelBeingBuilt: builtProperty, for: $0) },
		)
		// A mock's function on a cycle is handed its overrides and the places entered by every call, as its own place hands
		// them (`mockArgumentsHanded(to:labeled:by:in:slots:)`).
		if let enteredSlots {
			closer.passedArguments = mockCallArguments(to: declaration, labeled: property.label, from: .body(of: world.declaration(of: caller), slots: enteredSlots), bodyValues: cycleArguments, in: world).passed
		}
		return .closer(closer)
	}

	/// `record`, a place's record as its kind makes it, with its function named `functionName` where its body renames it
	/// (`CycleFunctionNames`), `@Sendable` where a call beneath it that closes a cycle on it refers to it from a
	/// `@Sendable` function (`isMadeSendable`), as today's tree makes it (`ScopeGenerator.cycleClosings`), and taking
	/// `cycleParameters`, which its binding passes `callCycleArguments`, where a cycle closes on it. A place written as text
	/// keeps its text.
	static func record(
		_ record: PlaceRecord,
		functionName: String?,
		isMadeSendable: Bool,
		cycleParameters: [Property],
		callCycleArguments: [PlaceRead],
	) -> PlaceRecord {
		switch record {
		case let .built(built):
			guard functionName != nil || (isMadeSendable && !built.isSendable) || !cycleParameters.isEmpty else { return record }
			var named = BuiltPlaceRecord(
				property: built.property,
				isErased: built.isErased,
				concreteType: built.concreteType,
				isExtension: built.isExtension,
				target: built.target,
				arguments: built.arguments,
				forwardedProperties: built.forwardedProperties,
				cycleParameters: cycleParameters.isEmpty ? built.cycleParameters : cycleParameters,
				callCycleArguments: cycleParameters.isEmpty ? built.callCycleArguments : callCycleArguments,
				functionName: functionName ?? built.functionName,
				isSendable: built.isSendable || isMadeSendable,
				typesDeclaredEscaping: built.typesDeclaredEscaping,
				lineEnd: built.lineEnd,
				hasFunction: built.hasFunction,
				children: built.children,
				node: built.node,
			)
			named.sharingFields = built.sharingFields
			named.callFields = built.callFields
			named.returnsPropertyType = built.returnsPropertyType
			// A child a public mock's root promotes keeps reading the value `mock()` takes before its function's call, as its
			// binding does where no cycle closes on it.
			named.wrapperValueTriedFirst = built.wrapperValueTriedFirst
			return .built(named)
		case .alias, .closer:
			return record
		}
	}

	/// The constants and lazily instantiated declarations on the walk's path, by label and the type built, in a world with
	/// a cycle. Today's tree closes a cycle between two of a constant, a `LazilyInstantiated` and a
	/// `SendableLazilyInstantiated` declaration of one label and type on each other (`ScopeGenerator.closedOnDeclaration`),
	/// where the facts' variants hold two nodes: a twin, which the walk refuses in a mock's world
	/// (`cycleVariantsPartitionApart`) where a place of one is built beneath a place of the other.
	struct TwinsOnPath<World: NodeRecordWholeWorld> {
		init(world: World, holdsCycle: Bool) {
			self.world = world
			self.holdsCycle = holdsCycle
			holdsHoleOrFill = holdsCycle && world.isMockWorld && (0..<DeclarationID(world.declarationCount)).contains { world.kind(of: $0) == .hole || world.construction(of: $0) == .fill }
		}

		/// Whether `declaration` is a call of another module's public mock that its own fill's tree builds again, or a fill of
		/// one, the call inside the fill re-entering the functions the call declares (`NodeRecords.reenteredCallCycleDischarges(of:in:)`).
		private func reentersItsOwnCall(_ declaration: DeclarationID) -> Bool {
			!NodeRecords.reenteredCallCycleDischarges(of: declaration, in: world).isEmpty
		}

		/// Notes that the walk enters a place of `declaration`.
		/// - Throws: `cycleVariantsPartitionApart` in a mock's world where a place of its twin is on the path: the walk closes
		///   the cycle on that place, which repeats the declaration's property and type, where the facts' variant builds it
		///   again. A place of `declaration` itself entered again beneath its own place is a variant of its own, laid out like
		///   any other, but in a mock's world that holds a hole or a fill, whose nested place would pass no fill (a public
		///   mock's `api` beneath its own `T`, which does not compile). A production world builds the variant again, which
		///   builds the same values as the tree's closing.
		mutating func enter(_ declaration: DeclarationID) throws(NodeRecordRefusal) {
			guard holdsCycle else { return }
			guard !refusesEnteringAgain(declaration) else { throw .cycleVariantsPartitionApart }
			placesOnPath[Int(declaration), default: 0] += 1
			placesOnPathByCycleIdentity[world.cycle(of: declaration), default: 0] += 1
			guard let twin = twinKey(of: declaration) else { return }
			var counts = countsOnPath[twin.key, default: [0, 0, 0]]
			guard counts.indices.allSatisfy({ $0 == twin.form || counts[$0] == 0 }) || !world.isMockWorld else { throw .cycleVariantsPartitionApart }
			counts[twin.form] += 1
			countsOnPath[twin.key] = counts
		}

		/// Whether `enter(_:)` refuses a place of `declaration` entered now: one of its places is on the path, in a mock's
		/// world with a cycle that holds a hole or a fill, and the declaration re-enters no call of its own.
		func refusesEnteringAgain(_ declaration: DeclarationID) -> Bool {
			placesOnPath[Int(declaration), default: 0] > 0 && holdsHoleOrFill && !reentersItsOwnCall(declaration)
		}

		/// Whether a place of a declaration of `declaration`'s cycle identity (`cycle(of:)`: the property as cycle
		/// validation sees it and the concrete type built) is on the path: its own, a twin's, or another spelling's of one
		/// property.
		func holdsPlaceOfItsCycleIdentity(_ declaration: DeclarationID) -> Bool {
			placesOnPathByCycleIdentity[world.cycle(of: declaration), default: 0] > 0
		}

		/// Notes that the walk leaves the place of `declaration` it entered.
		mutating func leave(_ declaration: DeclarationID) {
			guard holdsCycle else { return }
			placesOnPath[Int(declaration), default: 0] -= 1
			placesOnPathByCycleIdentity[world.cycle(of: declaration), default: 0] -= 1
			guard let twin = twinKey(of: declaration) else { return }
			countsOnPath[twin.key, default: [0, 0, 0]][twin.form] -= 1
		}

		private struct LabelAndType: Hashable {
			let label: String
			let concreteType: TypeDescription
		}

		private let world: World
		private let holdsCycle: Bool
		/// Whether a mock's world with a cycle holds a hole or a fill, where `enter(_:)` refuses a place entered again beneath
		/// its own.
		private let holdsHoleOrFill: Bool
		/// By label and type, how many places of each form are on the path: a constant, a `LazilyInstantiated` and a
		/// `SendableLazilyInstantiated`.
		private var countsOnPath = [LabelAndType: [Int]]()
		/// By declaration, how many of its places are on the path.
		private var placesOnPath = [Int: Int]()
		/// By cycle identity, how many places of its declarations are on the path.
		private var placesOnPathByCycleIdentity = [CycleID: Int]()

		/// The label and type `declaration` builds, and its form's index in `countsOnPath`, or `nil` where it is neither a
		/// constant nor lazily instantiated.
		private func twinKey(of declaration: DeclarationID) -> (key: LabelAndType, form: Int)? {
			let form = switch world.kind(of: declaration) {
			case .constant:
				0
			case .lazy:
				1
			case .sendableLazy:
				2
			case .instantiator, .sendableInstantiator, .erasedInstantiator, .sendableErasedInstantiator, .alias, .hole:
				-1
			}
			guard form >= 0, let property = world.property(of: declaration) else { return nil }
			return (LabelAndType(label: property.label, concreteType: world.scope(of: declaration).instantiable.concreteInstantiable), form)
		}
	}

	/// What a place's body holds, in the order it builds it: the place of a variant it calls, or a call that closes a cycle
	/// on a variant whose place is being built above it.
	enum BodyEntry: Equatable {
		case place(VariantID)
		/// A call that closes a cycle on `closingOn`'s place, building `building`: the closed-on variant's declaration, or,
		/// in a mock's world, another declaration of its cycle identity (`TwinsOnPath.holdsPlaceOfItsCycleIdentity(_:)`),
		/// whose call hands its own wrapper the function of that place, as today's tree closes a constant and a lazy
		/// declaration of one label and type, or two spellings of one property, on each other.
		case closer(closingOn: VariantID, building: DeclarationID)
	}

	/// The names the bodies of a world with a cycle give the functions they declare, and the functions a call that closes a
	/// cycle refers to, as today's tree names them (`ScopeGenerator.builderFunctionNames(for:enclosingFunctionNames:)`).
	///
	/// A call that closes a cycle refers by name to the function of the place it closes on, which Swift resolves to the
	/// innermost function of that name in scope, so a body between the two that declares a function of that name renames
	/// it `<name>_<type identifier>` (`ScopeGenerator.identifierSafeNames`), and the bodies beneath refer to the renamed
	/// function by its new name. A variant's place is one record wherever a body holds it, so a variant two bodies name
	/// differently, or whose body two paths hand different names, is refused (`cycleBuilderNameShared`). A mock's place
	/// serves every body that holds it (`mockPlace`), so there a function one body names apart and another does not takes
	/// the name apart in both, whichever is read first, and is refused only where that name meets another function of a
	/// body that did not give it, or where two bodies give two names apart.
	struct CycleFunctionNames {
		/// - Parameters:
		///   - entries: What each variant's body holds (`BodyEntry`), by variant.
		///   - variantsClosedOn: The variants above each variant's place that a call in its tree closes a cycle on, by
		///     variant.
		init(entries: [[BodyEntry]], variantsClosedOn: [Set<VariantID>], in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordVariantCount & NodeRecordCycleFacts & NodeRecordRootBody & NodeRecordParentFacts) throws(NodeRecordRefusal) {
			functionNames = Array(repeating: nil, count: world.variantCount)
			enclosingFunctionNames = Array(repeating: [:], count: world.variantCount)
			var isNamed = [Bool](repeating: false, count: world.variantCount)
			isNamed[Int(world.rootVariant)] = true
			let isMockWorld = world.isMockWorld
			func closedOn(_ entry: BodyEntry) -> Set<VariantID> {
				switch entry {
				case let .closer(closingOn: callee, _):
					[callee]
				case let .place(callee):
					variantsClosedOn[Int(callee)]
				}
			}
			// The name a place's function takes before any body renames it: a child of the mock root's level that the mock
			// names apart is built in a function named after that name (`mockConstructionRecord`), unless another parent builds
			// it in line too, where its one record binds it, and names its function, by its label
			// (`bindsUnderLabelBesideNameApart(_:in:)`), so a call that closes a cycle on it calls it by that name.
			func unrenamedFunctionName(of declaration: DeclarationID, property: Property) -> String {
				let nameApart = isMockWorld && world.edges(from: world.rootDeclaration).contains(declaration) && !NodeRecords.bindsUnderLabelBesideNameApart(declaration, in: world) ? world.rootLevelNames.nameApart(of: property) : nil
				return ScopeGenerator.functionName(toBuildPropertyNamed: nameApart ?? property.label)
			}
			func callee(of entry: BodyEntry) -> VariantID {
				switch entry {
				case let .closer(closingOn: callee, _), let .place(callee):
					callee
				}
			}
			// The functions a call in the body of `variant` closes a cycle on, by the names the body sees them by, each with
			// the variants it names: those enclosing the body, and, in a mock's world, the place of the body itself that a
			// call beneath a place of another variant closes on (`mockPlace`), which no function of the body shadows.
			func variantsReferenced(inBodyOf variant: VariantID, enclosing: [VariantID: String]) -> [String: Set<VariantID>] {
				var variantsByReferencedName = [String: Set<VariantID>]()
				for entry in entries[Int(variant)] {
					for closedOnVariant in closedOn(entry) {
						let closedOnDeclaration = world.declaration(of: closedOnVariant)
						if let property = world.property(of: closedOnDeclaration) {
							variantsByReferencedName[enclosing[closedOnVariant] ?? unrenamedFunctionName(of: closedOnDeclaration, property: property), default: []].insert(closedOnVariant)
						}
					}
				}
				return variantsByReferencedName
			}
			// Every entry of the body of `variant` built as a property declares or calls a function by its label: an alias or
			// a hole has none.
			func functionCandidates(inBodyOf variant: VariantID) -> [(index: Int, property: Property, name: String)] {
				var candidates = [(index: Int, property: Property, name: String)]()
				for (index, entry) in entries[Int(variant)].enumerated() {
					let declaration = world.declaration(of: callee(of: entry))
					switch world.kind(of: declaration) {
					case .constant, .instantiator, .sendableInstantiator, .erasedInstantiator, .sendableErasedInstantiator, .lazy, .sendableLazy:
						if let property = world.property(of: declaration) {
							candidates.append((index, property, unrenamedFunctionName(of: declaration, property: property)))
						}
					case .alias, .hole:
						break
					}
				}
				return candidates
			}
			// The mock's variants that took a name apart that only some of the bodies that hold their places give them.
			var variantsNamedApartByOnlySomeBodies = Set<VariantID>()
			// The variants a call closes a cycle on, which a call refers to by name.
			let variantsClosedOnAnywhere = variantsClosedOn.reduce(into: Set<VariantID>()) { $0.formUnion($1) }
			// The variants no call refers to by name that two bodies name apart differently: each takes one name apart that
			// meets nothing in any body that holds its place, which only the function's own declaration spells.
			var variantsNamedApartTwoWays = Set<VariantID>()
			var bodies = [world.rootVariant]
			while let variant = bodies.popLast() {
				let enclosing = enclosingFunctionNames[Int(variant)]
				let body = entries[Int(variant)]
				let variantsByReferencedName = variantsReferenced(inBodyOf: variant, enclosing: enclosing)
				let referencedNames = Set(variantsByReferencedName.keys)
				let candidates = functionCandidates(inBodyOf: variant)
				// A call that closes a cycle declares no function.
				let renamed = candidates.filter { candidate in
					switch body[candidate.index] {
					case let .place(callee):
						variantsByReferencedName[candidate.name].map { $0 != [callee] } ?? false
					case .closer:
						false
					}
				}
				let renamedNames = ScopeGenerator.identifierSafeNames(
					for: renamed.map { candidate in
						let typeDescription = candidate.property.typeDescription
						return (label: candidate.name, suffixTypes: [typeDescription.asInstantiatedType.simplified, typeDescription.asInstantiatedType, typeDescription])
					},
					reservedNames: referencedNames.union(candidates.map(\.name)),
				)
				// safedi-source-rule: allow uniqueKeysWithValues — the keys are distinct indices of `body`.
				let renamedNameByIndex = Dictionary(uniqueKeysWithValues: zip(renamed.map(\.index), renamedNames))
				for case let (index, .place(child)) in body.enumerated() {
					let functionName = renamedNameByIndex[index]
					// A call beneath the child refers to the functions enclosing it that it closes on, and to the child's own
					// function when the call closes on it, by the name it is declared under where that is not the label's. A
					// function enclosing it that no call beneath closes on is no name of the child's, so two bodies that name
					// such a function differently hold one place.
					var childEnclosing = enclosing.filter { variantsClosedOn[Int(child)].contains($0.key) }
					let declaredName = functionName ?? candidates.first(where: { $0.index == index }).flatMap { candidate in
						candidate.name == ScopeGenerator.functionName(toBuildPropertyNamed: candidate.property.label) ? nil : candidate.name
					}
					if let declaredName, entries[Int(child)].contains(where: { closedOn($0).contains(child) }) {
						childEnclosing[child] = declaredName
					}
					if isNamed[Int(child)] {
						// A place serves every body that holds it, so its function takes the name apart that any of them gives it,
						// in whatever order the bodies are read. Today's tree names the function in each body, and its place in a
						// body that gives no name apart calls the function its shared generator declares under the name apart,
						// so the two write the same code (`NodeRecordsReport.functionNamedApartByAnotherBodyDifferenceName`).
						let takesNameApart = functionNames[Int(child)] != functionName && (functionNames[Int(child)] == nil || functionName == nil)
						let takesOneOfTwoNamesApart = functionNames[Int(child)] != functionName && !takesNameApart && !variantsClosedOnAnywhere.contains(child)
						guard functionNames[Int(child)] == functionName || takesNameApart || takesOneOfTwoNamesApart, enclosingFunctionNames[Int(child)] == childEnclosing else {
							throw .cycleBuilderNameShared
						}
						if takesOneOfTwoNamesApart {
							variantsNamedApartTwoWays.insert(child)
						} else if takesNameApart {
							functionNames[Int(child)] = functionNames[Int(child)] ?? functionName
							variantsNamedApartByOnlySomeBodies.insert(child)
						}
					} else {
						isNamed[Int(child)] = true
						functionNames[Int(child)] = functionName
						enclosingFunctionNames[Int(child)] = childEnclosing
						bodies.append(child)
					}
				}
			}
			// A name apart that a body did not give must meet no other function that body declares, and none it refers to.
			// Where it meets one, the variant takes a name apart that no body of the world gives any function or refers to
			// (approved mock difference 54): the walk names the function in each body, which one place cannot.
			func variantWhoseNameApartMeetsAnotherFunction() -> VariantID?? {
				for variant in 0..<VariantID(world.variantCount) where isNamed[Int(variant)] {
					let variantsByReferencedName = variantsReferenced(inBodyOf: variant, enclosing: enclosingFunctionNames[Int(variant)])
					var childByDeclaredName = [String: VariantID]()
					for candidate in functionCandidates(inBodyOf: variant) {
						switch entries[Int(variant)][candidate.index] {
						case let .place(child):
							let name = functionNames[Int(child)] ?? candidate.name
							guard childByDeclaredName[name] == nil, variantsByReferencedName[name].map({ $0 == [child] }) ?? true else {
								// Of the two functions that meet, the one that took its name apart from another body is renamed.
								let met = [childByDeclaredName[name], child].compactMap(\.self)
								return .some(met.first { variantsNamedApartByOnlySomeBodies.contains($0) })
							}
							childByDeclaredName[name] = child
						case .closer:
							break
						}
					}
				}
				return .none
			}
			// A name apart that no body gives and every body leaves free: the first name apart, with `_` appended until it
			// meets no function any body declares or refers to.
			func nameApartNoBodyTakes(from oldName: String) -> String {
				var takenNames = Set<String>()
				for variant in 0..<VariantID(world.variantCount) where isNamed[Int(variant)] {
					takenNames.formUnion(variantsReferenced(inBodyOf: variant, enclosing: enclosingFunctionNames[Int(variant)]).keys)
					takenNames.formUnion(functionCandidates(inBodyOf: variant).map(\.name))
					takenNames.formUnion(functionNames.compactMap(\.self))
				}
				var name = oldName
				while takenNames.contains(name) {
					name += "_"
				}
				return name
			}
			for child in variantsNamedApartTwoWays.sorted() {
				if let oldName = functionNames[Int(child)] {
					functionNames[Int(child)] = nameApartNoBodyTakes(from: oldName)
				}
			}
			var renamedAgain = Set<VariantID>()
			while !variantsNamedApartByOnlySomeBodies.isEmpty, case let .some(clashing) = variantWhoseNameApartMeetsAnotherFunction() {
				guard let child = clashing, renamedAgain.insert(child).inserted, let oldName = functionNames[Int(child)] else { throw .cycleBuilderNameShared }
				let name = nameApartNoBodyTakes(from: oldName)
				functionNames[Int(child)] = name
				for variant in 0..<world.variantCount where enclosingFunctionNames[variant][child] == oldName {
					enclosingFunctionNames[variant][child] = name
				}
			}
		}

		/// The name of `variant`'s place's function where its body renames it, else `nil`.
		func functionName(of variant: VariantID) -> String? {
			functionNames[Int(variant)]
		}

		/// The name by which a call in the body of `variant`'s place that closes a cycle on `closedOn` refers to its function.
		func closedOnFunctionName(of closedOn: VariantID, inBodyOf variant: VariantID) -> String? {
			enclosingFunctionNames[Int(variant)][closedOn]
		}

		/// By variant: the name of its place's function where its body renames it, else `nil`.
		private var functionNames: [String?]
		/// By variant: the names of the functions enclosing its place's body that a call in it closes a cycle on, where they
		/// are renamed.
		private var enclosingFunctionNames: [[VariantID: String]]
	}
}
