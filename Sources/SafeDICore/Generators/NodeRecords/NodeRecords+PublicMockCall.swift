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
/// fill (`PublicMockCallFillRecords.OverrideFill`, whose text this spells piece by piece, since the engine spells each value the fill is handed). The function takes nothing and returns
/// the value, as `ScopeGenerator.PublicMockOverrideBuilder.fill` spells it: a fill that returns its place's wrapper's
/// builder is called with `()` where the place forwards nothing, and is handed as that builder where it forwards a value.
struct MockOverrideFill: Sendable {
	let fill: PublicMockCallFillRecords.OverrideFill
	let builder: MockFilledCallBuilder

	/// The pieces of the function, given the position of the argument the call passes each parameter of the called mock,
	/// by the parameter's name: a value the fill takes that the call passes none of is read by its label.
	func pieces(positionByParameterName: [String: Int]) -> [CalledArgumentPiece] {
		let handsWrapperBuilder = fill.returnsWrapperBuilder && !fill.forwardsNothing
		guard builder.isOptional else { return [.text(handsWrapperBuilder ? builder.name : "{ \(builder.name)() }")] }
		var pieces = [CalledArgumentPiece.text(handsWrapperBuilder ? "\(builder.name) ?? \(fill.functionName)(" : "{ if let \(builder.name) { \(builder.name)() } else { \(fill.functionName)(")]
		for (index, label) in fill.parameterLabels.enumerated() {
			pieces.append(.text("\(index == 0 ? "" : ", ")\(label.spelledAsArgumentLabel): "))
			pieces.append(positionByParameterName[label].map { .argument(at: $0) } ?? .text(label))
		}
		if handsWrapperBuilder {
			pieces.append(.text(")"))
		} else {
			pieces.append(.text(fill.returnsWrapperBuilder ? ")(()) } }" : ") } }"))
		}
		return pieces
	}
}

extension NodeRecords {
	/// The claim of a node that calls another module's public mock: the kind, which makes the stage-1 refusals of a call
	/// (`construction`; and `onlyIfAvailable`, since the leaf receives only if available each parameter its tier omits,
	/// which no call passes), and a refusal of its own for each shape of a call this stage does not make yet. `nil` for any
	/// other node. The called type always has an initializer, since a public mock is never `mockOnly`. Every other stage-1
	/// check still runs on the node, so a call erased, held lazily, `@Sendable` or on a cycle is refused by that check unless
	/// a mark joins the claim and discharges it (`joiningProductionMarks(_:to:of:in:)`: erasure and laziness).
	static func publicMockCallClaim(of declaration: DeclarationID, in world: some NodeRecordSources & NodeRecordWholeWorldFacts & NodeRecordVariantCount, filledCalls: inout FilledCallRecordsMemo) -> NodeRecordClaim? {
		// A fill's node that calls another module's public mock is claimed as that call, as one that calls a seam is
		// (`seamCallClaim(of:in:)`).
		let construction = world.construction(of: declaration)
		guard construction == .publicMockCall || construction == .fill else { return nil }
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
		// One record makes the call under every parent, reading its overrides as they are where its parents hold them in
		// both forms, and each parent's body whose configuration holds them as a `@Sendable` closure reads them made by it
		// (`callReadingOverrides(of:declaration:placedBy:in:)`). In a public mock, a parent's `@Sendable` function reads
		// that closure from the local its extraction binds (`publicMockOverrideLocalOfNodeBuiltAgain`), made the same way.
		// The leaf receives only if available each parameter its tier omits, which the call never passes, and each `T? = nil`
		// parameter of the tier, which the call passes what the caller's tree holds, or `nil`: the variant's answer, which the
		// record reads (`passedOnlyIfAvailable(_:by:variant:in:)`).
		// The call makes its record of the builders it passes up and of the fills `filledCallRefusal(of:in:filledCalls:)` admits
		// (`.fill` is stage 1's refusal of any hole argument).
		// A call held in a `Sendable` wrapper is built in a `@Sendable` function of its own, which reads its override from a
		// local its parent's body binds before it, as any node built so does (`NodeRecords+MockSendable.swift`). A call that
		// takes the called mock's own overrides reads a `@Sendable` closure that makes them, and calls it inside the function
		// (`publicMockCallOverrideType(of:calledType:instantiable:calledFunction:builtAs:isSendable:)`). In a public mock's
		// world it reads them so only where every parent's configuration holds them as a `@Sendable` closure
		// (`callReadsOverridesOfSendableForm(_:in:)`), since the locals of its extraction read the module-level configuration:
		// a deliberate gap, stated under "A call of another module's public mock" in `mock-node-records-layout.md`, where
		// the call keeps its `sendable` refusal.
		var discharges: Set<NodeRecordRefusal> = fillRefusal == nil ? [.construction, .onlyIfAvailable, .fill] : [.construction, .onlyIfAvailable]
		if fillRefusal == nil {
			discharges.formUnion(reenteredCallCycleDischarges(of: declaration, in: world))
		}
		if !call.takesOverrides || world.mockRootNames.publicMock == nil || callReadsOverridesOfSendableForm(declaration, in: world) == true {
			discharges.formUnion(mockSendableDischarges(of: declaration, in: world))
			refusals += mockSendableRefusals(of: declaration, in: world, filledCalls: &filledCalls)
		}
		return NodeRecordClaim(kind: .publicMockCall, discharges: discharges, refusals: refusals)
	}

	/// `cycle` where `declaration`, a call of another module's public mock or a fill of one, is on a cycle that the call's
	/// fill closes by building the call again in its tree, an `Instantiator` of the type that holds it: the call inside the
	/// fill re-enters the functions the call declares (`PublicMockEnclosingCalls`), as the walk closes it. Empty otherwise.
	/// A fill two calls share asks only its parents on the cycle: a call of another type off the cycle enters it, and declares
	/// the functions the call inside re-enters (`callsReenteredBeneath(_:in:filledCalls:)`).
	static func reenteredCallCycleDischarges(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordFillFacts & NodeRecordParentFacts) -> Set<NodeRecordRefusal> {
		guard world.isOnCycle(declaration) else { return [] }
		let calls = world.construction(of: declaration) == .fill ? world.parents(of: declaration).map(\.parent).filter { world.isOnCycle($0) } : [declaration]
		return calls.allSatisfy { world.construction(of: $0) == .publicMockCall && FillInnerScopes.reentersEnclosingCall($0, in: world) } ? [.cycle] : []
	}

	/// The refusal of `declaration`, a call of another module's public mock that fills a builder, where its records do not
	/// make it yet, once a test turns on records of filled calls (`NodeRecordsObservation.recordsFilledCalls`), and `nil`
	/// where they do: a call of any wrapper, erased or not, whose function declares the fills and takes what the call is
	/// forwarded, written where its place is in each body that builds it (inside its own `@Sendable` function where a
	/// `Sendable` wrapper holds it, which reads its override of a local as any node built so does), whose fills each build their
	/// type as the walk does, erased to the place's type and returning the value they bind or the wrapper's builder
	/// (`FilledCallRecords.Fill.functionCode`), with its hand-written mock where the walk builds it so, with a tree the
	/// records make (`buildsTreeRecordsMake(_:in:filledCalls:)`), and read from above them only what they bind, take, or
	/// find declared by a type around the call, a value of the caller's scope included, which the call's place declares and
	/// hands each fill that reads it (`PublicMockFilledCallRecords.callerReadDeclarations`), or by what the mock's body is
	/// declared inside, such as a parameter of `mock()` (`MockRootNames.outerDeclarations`; a value the facts build after the
	/// call's route, or one no declaration answers, is left to the walk: `FillCallerSources.readsAnsweredAboveRoot`). A receive only
	/// if available of the property the fill builds reads nothing above it (`FillFacts.labelsReceived`): the walk and the
	/// records both pass it `nil`, since that property is still being built. So does a receive only if available of a label
	/// a field of the fill holds in another form (`FillFacts.labelsHiddenByFieldsOfOtherForms`), which hides the caller's
	/// declaration from the fill's tree. Every other
	/// call is left to the walk, as is a call that binds a receive again (`publicMockFilledCallRecord`).
	private static func filledCallRefusal(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts & NodeRecordWorldCounts & NodeRecordWholeWorldFacts & NodeRecordVariantCount, filledCalls: inout FilledCallRecordsMemo) -> NodeRecordRefusal? {
		guard NodeRecordsObservation.recordsMockFilledCalls, !fillsDropConfiguration(of: declaration, in: world) else { return .publicMockCallFills }
		// A fill whose tree builds the called type of an enclosing call again reads the labels of that call's places, which the
		// fill declares in its place (`publicMockFilledCallRecord`'s `enclosingCallsReenteredByFills`).
		var labelsOfEnclosingCallsPlaces = Set<String>()
		for enclosingCall in enclosingPublicMockCalls(of: declaration, in: world) {
			for variant in filledCalls.variants(of: enclosingCall, in: world) {
				if case let .success(records) = filledCalls.publicMockRecords(of: enclosingCall, variant: variant, in: world) {
					labelsOfEnclosingCallsPlaces.formUnion(records.fills.map(\.facts.hole.property.label))
				}
			}
		}
		// Each route the call is reached on has records of its own (`publicMockRecords(of:variant:in:)`): the claim covers the
		// call on every route, so it makes them all.
		for variant in filledCalls.variants(of: declaration, in: world) {
			guard case let .success(records) = filledCalls.publicMockRecords(of: declaration, variant: variant, in: world),
			      records.fills.allSatisfy({ fill in fill.facts.labelsReceived.subtracting(fill.facts.labelsHiddenByFieldsOfOtherForms).subtracting(fill.facts.labelsPassedTheirOwnName).subtracting(labelsOfEnclosingCallsPlaces).isSubset(of: fill.outerDeclarations.map(\.label)) })
			else { return .publicMockCallFills }
			for fill in records.fills where !buildsTreeRecordsMake(fill.facts.declaration, in: world) {
				return .publicMockCallFills
			}
		}
		return nil
	}

	/// Whether a fill of `declaration`, a call of another module's public mock, builds a shape whose records drop the
	/// mock's configuration, which generation refuses rather than write wrong values:
	/// - a loop of builders inside the fill's tree that the fill's tree and a body outside the fills each enter at one
	///   member: each lap of the loop reads the configuration the first lap stores;
	/// - a call that takes the called mock's overrides and that the fill's tree builds again beneath a type a body outside
	///   the fills builds the call beneath too: the outer call reads no override.
	/// A loop the fill enters at one member and the root's tree at another, and a call the fill's tree re-enters beneath
	/// types of its own, are laid out as the walk builds them. A walk of the fills' trees, each node once, and one of the
	/// root's tree outside them (`declarationsBuiltOutsideFillsAndCalls(in:)`).
	private static func fillsDropConfiguration(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordFillFacts & NodeRecordParentFacts) -> Bool {
		var tree = Set<DeclarationID>()
		var pending = world.edges(from: declaration).filter { world.construction(of: $0) == .fill }
		while let node = pending.popLast() {
			guard tree.insert(node).inserted else { continue }
			pending.append(contentsOf: world.edges(from: node))
		}
		let loopMembers = tree.filter { node in
			world.construction(of: node) != .fill && world.construction(of: node) != .publicMockCall && world.isOnCycle(node)
		}
		let takesOverrides = world.scope(of: declaration).publicMockCall?.takesOverrides == true
		guard !loopMembers.isEmpty || takesOverrides && tree.contains(declaration) else { return false }
		let outside = declarationsBuiltOutsideFillsAndCalls(in: world)
		// Outside the fills, a parent of a type of the loop, off the loop, builds the loop's first lap of its own, as a type
		// whose builder builds the type itself does.
		let typesOfLoop = Set(loopMembers.map { world.scope(of: $0).instantiable.concreteInstantiable })
		func isEnteredByFill(_ member: DeclarationID) -> Bool {
			world.parents(of: member).contains { tree.contains($0.parent) && !world.isOnCycle($0.parent) }
		}
		func isEnteredOutsideFills(_ member: DeclarationID) -> Bool {
			world.parents(of: member).contains { outside.contains($0.parent) && !world.isOnCycle($0.parent) && !typesOfLoop.contains(world.scope(of: $0.parent).instantiable.concreteInstantiable) }
		}
		guard !loopMembers.contains(where: { isEnteredByFill($0) && isEnteredOutsideFills($0) }) else { return true }
		guard takesOverrides, tree.contains(declaration) else { return false }
		let callers = world.parents(of: declaration).map(\.parent)
		let typesAroundOutside = Set(callers.filter { outside.contains($0) }.map { world.scope(of: $0).instantiable.concreteInstantiable })
		return callers.contains { tree.contains($0) && typesAroundOutside.contains(world.scope(of: $0).instantiable.concreteInstantiable) }
	}

	/// The declarations the root's tree builds through neither a fill nor a call of another module's public mock: a walk
	/// from the root that enters no fill and no such call, each node once.
	private static func declarationsBuiltOutsideFillsAndCalls(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordFillFacts) -> Set<DeclarationID> {
		var built = Set<DeclarationID>()
		var pending = [world.rootDeclaration]
		while let node = pending.popLast() {
			guard built.insert(node).inserted else { continue }
			pending += world.edges(from: node).filter { world.construction(of: $0) != .fill && world.construction(of: $0) != .publicMockCall }
		}
		return built
	}

	/// The calls of other modules' public mocks above `declaration` on any route from the root, each once, in declaration
	/// order: a walk of the declarations above it, each visited once.
	private static func enclosingPublicMockCalls(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> [DeclarationID] {
		var visited = Set<DeclarationID>()
		var stack = world.parents(of: declaration).map(\.parent)
		while let ancestor = stack.popLast() {
			guard visited.insert(ancestor).inserted else { continue }
			stack.append(contentsOf: world.parents(of: ancestor).map(\.parent))
		}
		return visited.filter { world.construction(of: $0) == .publicMockCall }.sorted()
	}

	/// Whether the records make the tree of `fill`, a fill of a call of another module's public mock: every node beneath it
	/// is built with the initializer or hand-written mock of a type that declares no public mock, of any wrapper and
	/// erased or not, and built by no body outside the fill's tree, so the records make each as the walk builds it, reading
	/// no override (`insideFillClaim(of:in:filledCalls:)`). A place of a public mock built inline in the tree is bound from a
	/// builder `mock()` takes, which no record reads yet. Every other fill is left to the walk.
	private static func buildsTreeRecordsMake(_ fill: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts & NodeRecordWorldCounts & NodeRecordFillFacts) -> Bool {
		guard !world.edges(from: fill).isEmpty else { return true }
		var tree: Set<DeclarationID> = [fill]
		var pending = Array(world.edges(from: fill))
		while let node = pending.popLast() {
			guard tree.insert(node).inserted else { continue }
			// Every node the walk meets beneath the fill is the fill's own or a re-entering call's, so a fill met here is a fill
			// of an enclosing call, which a re-entering call builds with that call's level functions, as the walk builds it;
			// its own tree is judged as that fill's. Such a fill takes required each value the enclosing call's level
			// functions take, whatever its own tree reads of it (`FillFacts.of(call:in:levelsOfCallingTree:enclosing:madeDispatchers:)`).
			guard world.construction(of: node) != .fill else { continue }
			guard isBuiltInFillTreeAsRecordsMakeIt(node, in: world) else { return false }
			// A call of another module's public mock in the tree has records of its own, its fills' trees included, unless it
			// reaches a level an enclosing call fills, whose functions build its tree.
			guard world.construction(of: node) != .publicMockCall || FillInnerScopes.reentersEnclosingCall(node, in: world) else { continue }
			pending.append(contentsOf: world.edges(from: node))
		}
		// A leaf built by its initializer that a body outside the tree builds too, as the root builds a value of the label and
		// type a node of the tree builds, reads its override there and none here, where its place drops it
		// (`mockPlace(_:record:of:builtBy:in:slots:bindsEnteredConfigurationAhead:bindsLoopOverridesLocalAhead:differsFromFirstParentsPlace:isWrittenInsideFillOnly:)`).
		// A call of another module's public mock that reaches a level an enclosing call fills is laid out with the functions
		// that call declares, wherever its parents are, as the walk lays it out: the call itself, which the fill's tree builds
		// again, is one. A leaf call that fills no builder and passes none up, which another fill's tree or the root's builds
		// too, is written in each body that builds it, reading no override inside the fill, as the walk writes it
		// (`publicMockCallInputs`, whose slot is `nil` inside a fill's tree). A node on a cycle that a body outside the tree
		// builds too is a node of the mock's cycle, whose one function the fill's place enters with no configuration
		// (`FilledCallRecordsMemo.readsNoOverrideBeneathFill(_:in:)`).
		return tree.allSatisfy { node in
			node == fill
				|| world.parents(of: node).allSatisfy { tree.contains($0.parent) }
				|| world.edges(from: node).isEmpty && world.construction(of: node) == .initializer
				|| world.isOnCycle(node)
				|| world.construction(of: node) == .fill
				|| world.construction(of: node) == .publicMockCall && FillInnerScopes.reentersEnclosingCall(node, in: world)
				|| world.construction(of: node) == .publicMockCall && isLeafWithoutPlace(node, in: world) && world.scope(of: node).publicMockCall?.calledBuilders.builders.isEmpty == true
		}
	}

	/// Whether the records build `node`, a node of a fill's tree, as the walk does: by its type's initializer or hand-written
	/// mock, or, for a type that declares a public mock and builds no child and no place, by its initializer, as production builds it. A
	/// type that declares a public mock and builds children keeps the walk: a place it builds inline is bound from a builder
	/// `mock()` takes, whatever fulfills it in the caller's module, and a call of the mock a fill is inside is handed the
	/// enclosing fill. A call of another module's public mock that fills a builder is laid out by records of its own
	/// (`fillsABuilder(_:in:)`). A call of another module's public mock that reaches a level an enclosing call fills
	/// (`FillInnerScopes.reentersEnclosingCall`) is laid out with the functions the enclosing call declares
	/// (`PublicMockEnclosingCalls`), as the walk lays it out.
	private static func isBuiltInFillTreeAsRecordsMakeIt(_ node: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts & NodeRecordWorldCounts & NodeRecordFillFacts) -> Bool {
		let construction = world.construction(of: node)
		guard construction != .publicMockCall else {
			if FillInnerScopes.reentersEnclosingCall(node, in: world) || fillsABuilder(node, in: world) {
				return true
			}
			return isLeafWithoutPlace(node, in: world) && world.scope(of: node).publicMockCall?.calledBuilders.builders.isEmpty == true
		}
		return (construction == .initializer || construction == .handWrittenMock)
			&& (world.scope(of: node).instantiable.generateMock != .public || isLeafWithoutPlace(node, in: world) || buildsPlacesRecordsMake(node, in: world))
	}

	/// Whether the records build the places of `node`, a type of the fill's tree that declares a public mock and builds
	/// children: each is bound from the builder `mock()` takes for it, which the record reads in the place's own function
	/// (`readingInlinePlaceBuilder(_:of:variant:in:)`), so the fill's body holds every value its places read. A place built in a
	/// `@Sendable` function of its own, or beneath one, keeps the walk: its override is read into a local before the
	/// function, which a fill's body, handed no overrides, cannot bind.
	private static func buildsPlacesRecordsMake(_ node: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> Bool {
		var pending = [node]
		var seen: Set<DeclarationID> = [node]
		while let declaration = pending.popLast() {
			guard !isBuiltInSendableFunction(declaration, in: world) || declaration == node || readsInlinePlaceBuilderAlone(declaration, in: world) else { return false }
			for child in world.edges(from: declaration) where seen.insert(child).inserted {
				pending.append(child)
			}
		}
		return true
	}

	/// Whether `declaration`, a node of a fill's tree, is a place of a public mock built inline that reads the builder
	/// `mock()` takes for it (`readingInlinePlaceBuilder(_:of:variant:in:)`) and builds no child: its `@Sendable` function reads
	/// that builder, or builds the place by its initializer, and reads no override.
	private static func readsInlinePlaceBuilderAlone(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> Bool {
		world.rootLevelNames.inlinePlaceBuilders[declaration] != nil && world.edges(from: declaration).isEmpty
	}

	/// Whether `node`, a call of another module's public mock, fills a builder it takes: the call has records of its own,
	/// as a call outside a fill does, and `mock()` takes an optional builder for each family it fills
	/// (`MockTreeNamesFromWorld.FillTreeNames.filledCalls`).
	private static func fillsABuilder(_ node: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> Bool {
		let scope = world.scope(of: node)
		return scope.holeArguments.contains { argument in
			switch argument {
			case .fill: true
			case .passUp: false
			}
		}
	}

	/// Whether `node` builds no child and instantiates no place.
	private static func isLeafWithoutPlace(_ node: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> Bool {
		world.edges(from: node).isEmpty && world.scope(of: node).instantiatedDependenciesNotGenerated.isEmpty
	}

	/// The type of the member of the enclosing configuration that configures `call`, of `calledType`'s public mock, called
	/// through `calledFunction` for a node built as `property`: the called mock's own overrides where it takes them, else the
	/// closure that builds the called type, handed what the call passes the called mock. The call's record and the member of its parent's configuration both ask here.
	///
	/// The closure is `@Sendable` where `isSendable`, the call built in a `@Sendable` function of its own, which captures
	/// the local its override is read into. The called mock's own overrides are not `Sendable`, so there the member is a
	/// `@Sendable` closure that makes them, which the call calls inside the function, as the walk writes it.
	static func publicMockCallOverrideType(of call: PublicMockCall, calledType: TypeDescription, instantiable: Instantiable, calledFunction: Initializer, builtAs property: Property, isSendable: Bool = false) -> TypeDescription {
		if call.takesOverrides {
			isSendable
				? .unknown(text: "(@Sendable () -> \(calledType.asSource).\(ReservedName.mockOverridesTypeName))?")
				: .nested(name: ReservedName.mockOverridesTypeName, parentType: calledType, generics: [])
		} else {
			.unknown(text: "(\(isSendable ? "@Sendable " : "")\(publicMockCallOverrideClosureType(of: call, instantiable: instantiable, calledFunction: calledFunction, builtAs: property)))?")
		}
	}

	/// The overrides `declaration`, a call of another module's public mock, is handed with the places entered where its
	/// function takes them (`takesMockEnteredPlaces(_:in:)`), in place of a configuration of the call's type, which has none:
	/// the called mock's own overrides, or the closure that overrides the call where the mock takes none, with the value a
	/// call along an edge the configurations leave out hands. `nil` for any other node.
	/// `slot`, the override a call of another module's public mock reads, read only where the place of each parent that
	/// builds the call is not entered left out (`MockEnteredSlots.mayBeEnteredLeftOutByDeclaration`): there the walk builds
	/// the parent with no override, so the call reads none, and reading its field would make the parent's configuration,
	/// evaluating its defaults before the walk does. A call some parent of which takes no places is read as it is.
	private static func readingNoOverrideWhereParentIsEnteredLeftOut(_ slot: (value: ValuePath, passedArguments: [PassedArgument]), of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots?) -> (value: ValuePath, passedArguments: [PassedArgument]) {
		let parents = world.parents(of: declaration).map(\.parent)
		guard let slots, let none = publicMockCallEnteredOverrides(of: declaration, in: world)?.none, !parents.isEmpty, parents.allSatisfy({ takesMockEnteredPlaces($0, in: slots) && slots.mayBeEnteredLeftOutByDeclaration[Int($0)] }) else { return slot }
		func readingNone(_ value: ValuePath) -> ValuePath {
			.choice(byMember: ReservedName.mockEnteredIsLeftOutMemberName, of: .passedArgument(ReservedName.mockEnteredPlacesParameterName), whenSet: none, otherwise: value)
		}
		return (readingNone(slot.value), slot.passedArguments.map { argument in
			PassedArgument(parameterName: argument.parameterName, type: argument.type, value: readingNone(argument.value), staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions)
		})
	}

	static func publicMockCallEnteredOverrides(of declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> (type: TypeDescription, none: ValuePath)? {
		let scope = world.scope(of: declaration)
		guard world.construction(of: declaration) == .publicMockCall, let call = scope.publicMockCall, let property = world.property(of: declaration), let calledFunction = calledMockFunction(of: scope.instantiable, builtAs: property) else { return nil }
		let type = publicMockCallOverrideType(of: call, calledType: scope.instantiable.concreteInstantiable, instantiable: scope.instantiable, calledFunction: calledFunction, builtAs: property)
		return (type, call.takesOverrides ? .emptyInitialization(type) : .spliced([.text("nil")]))
	}

	/// The type of the override of `declaration`, a call of another module's public mock in a mock root's world built in a
	/// `@Sendable` function of its own, as the local its parent's body binds it to holds it
	/// (`mockOverridesBindingPlace(of:record:in:slots:hasConfigurationByDeclaration:)`), or `nil` for any other node.
	static func publicMockCallSendableOverrideType(of declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> TypeDescription? {
		let scope = world.scope(of: declaration)
		guard world.construction(of: declaration) == .publicMockCall,
		      let call = scope.publicMockCall,
		      let property = world.property(of: declaration),
		      let calledFunction = calledMockFunction(of: scope.instantiable, builtAs: property)
		else { return nil }
		return publicMockCallOverrideType(of: call, calledType: scope.instantiable.concreteInstantiable, instantiable: scope.instantiable, calledFunction: calledFunction, builtAs: property, isSendable: true)
	}

	/// The closure that builds the type of a call of a public mock that takes no overrides, handed what the call passes
	/// `calledFunction`, the function `calledMockFunction(of:builtAs:)` chooses of `instantiable`, the call's leaf, for a
	/// node built as `property`. Where that is the leaf's mock method, it takes the arguments the call spelled its closure's
	/// parameters from once for the module (`PublicMockCall.leafMockOverrideClosureParameterTypes`), so every mock root
	/// that makes the call reads them.
	static func publicMockCallOverrideClosureType(of call: PublicMockCall, instantiable: Instantiable, calledFunction: Initializer, builtAs property: Property) -> String {
		let parameterTypes = instantiable.mockReturnTypeIsCompatible(withPropertyType: property.typeDescription.asInstantiatedType)
			? call.leafMockOverrideClosureParameterTypes
			: publicMockCallOverrideClosureParameterTypes(of: calledFunction.arguments, typesDeclaredEscaping: call.typesDeclaredEscaping)
		return "(\(parameterTypes)) -> \(property.typeDescription.asInstantiatedTypeSpelledAsDeclared.asSource)"
	}

	/// The parameter types of the closure that overrides a call of a public mock, handed what the call passes the function
	/// that takes `arguments`, joined as the closure's type spells them.
	static func publicMockCallOverrideClosureParameterTypes(of arguments: [Initializer.Argument], typesDeclaredEscaping: Set<TypeDescription>) -> String {
		arguments.map { argument in
			(argument.typeDescription.strippingEscaping.autoclosureValueType ?? argument.typeDescription)
				.asFunctionParameter(amongTypesDeclaredEscaping: typesDeclaredEscaping)
				.asSource
		}.joined(separator: ", ")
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
	/// member of a loop of builders the node answering makes again is a declaration too: a call that is that member makes
	/// it again at the top of its own function (`loopRebindings`), before the call passes it. A declaration still being
	/// built, a lazy or optional form, or no declaration at all (where a mock binds its own
	/// override of the value, which the root's body answers) is a shape this stage does not make, but for a label the mock
	/// takes no override of because a call reads it inside a `@Sendable` function (`MockRootNames.labelsPassedNilByPublicMockCalls`),
	/// which every call that no declaration above answers passes `nil`, and for a call into the variant that the answers say
	/// sees no declaration (`AnswerSource.Kind.none`, such as a sibling the caller builds after the call), which the body
	/// passes `nil`, as the walk does. A call is passed `nil` this way only where no call into the variant hands it a
	/// declaration, since the variant's one body serves every call
	/// (mock_laysOutCallPassingNil_whenSiblingTheCallReceivesOnlyIfAvailableIsBuiltAfterIt). A public mock root that takes
	/// a value's `LazilyInstantiated` as a parameter (`PublicMockRootNames.instancesReadThroughWrapperParameters`) hands the
	/// call its instance, as the walk does
	/// (mock_laysOutCallReadingInstance_whenPublicMockTakesWrapperOfValueCallReceivesOnlyIfAvailable). A call that passes a
	/// builder is answered only by a declaration (`passesBuilder`), but where the root's body passes `nil`, inside a
	/// `@Sendable` function or for a label every call is passed `nil`
	/// (mock_passesNilToEveryCallPassingHoleBuilder_whenOneCallReceivesLabelOnlyIfAvailableInSendableFunction): a place
	/// built inside the builder can read the label only if available where a value of the called scope hides it, which the
	/// records do not tell apart.
	private static func passedOnlyIfAvailable(
		_ dependency: Dependency,
		by declaration: DeclarationID,
		variant: VariantID,
		passesBuilder: Bool,
		isBuiltInSendableFunction: Bool,
		isInsideFillTree: Bool,
		in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordVariantCount & NodeRecordCallSources,
	) throws(NodeRecordRefusal) -> ArgumentSource {
		let reads = world.reads(of: declaration)
		guard let position = reads.indices.first(where: {
			let asked = world.read(reads[$0])
			return asked.channel == .optional && world.text(ofLabel: asked.label) == dependency.property.label
		}) else { throw .onlyIfAvailable }
		let isPassedNil = world.rootLevelNames.labelsPassedNilByPublicMockCalls.contains(dependency.property.label)
		let isPropertyTheCallBuilds = world.property(of: declaration)?.asUnwrappedProperty == dependency.property.asUnwrappedProperty
		// Each variant whose callers' answers are still to read, with the position of the read in its run of keys. Variants
		// that pass the answer through one another, around a loop or along two paths to one caller, are each read once:
		// a pair is followed the first time it is met, and reading it again would check the same calls.
		var pending = [VariantPosition(variant: variant, position: position - reads.startIndex, isInsideSendableFunction: isBuiltInSendableFunction)]
		var followed = Set(pending)
		// Whether some call into the variants followed passes `nil`, and whether some call hands a declaration: a variant's
		// one body cannot serve both.
		var passesNil = false
		var handsDeclaration = false
		// Whether the root's body passes the call `nil` because `mock()` takes a value of the label of another type, and no
		// override or parameter of the label and the call's type: the walk hands a receive only if available a value of its
		// label and type alone, so it passes `nil`, which the record spells, since a read of the label would find that value.
		let rootTakesLabelOfAnotherType = !passesBuilder
			&& world.rootLevelNames.onlyIfAvailableOverrideNames[dependency.property.label] == nil
			&& world.rootLevelNames.flatReceivedParameterNames[dependency.property.asUnwrappedProperty] == nil
			&& world.rootLevelNames.publicMockReceivedParameterNames[dependency.property.asUnwrappedProperty] == nil
			&& world.rootLevelNames.publicMock?.instancesReadThroughWrapperParameters.contains(dependency.property.asUnwrappedProperty) != true
			&& (world.rootLevelNames.flatReceivedParameterNames.keys.contains { $0.label == dependency.property.label }
				|| world.rootLevelNames.publicMockReceivedParameterNames.keys.contains { $0.label == dependency.property.label })
		var rootPassesNilOfAnotherType = false
		while let next = pending.popLast() {
			let callee = next.variant
			var isCalled = false
			for caller in 0..<Int32(world.variantCount) {
				for (edgeIndex, called) in world.calls(of: caller).enumerated() where called == callee {
					let sources = world.sources(ofCall: edgeIndex, of: caller)
					let source = sources[sources.startIndex + next.position]
					switch source.kind {
					case .passedThrough:
						// The caller's call builds the callee's body inside a `@Sendable` function where the callee is held in a
						// `Sendable` wrapper, so the call this walk started from is built inside one too.
						let passingCaller = VariantPosition(variant: caller, position: Int(source.payload), isInsideSendableFunction: next.isInsideSendableFunction || NodeRecords.isBuiltInSendableFunction(world.declaration(of: callee), in: world))
						if followed.insert(passingCaller).inserted {
							pending.append(passingCaller)
						}
					case .bound:
						guard world.answer(source.answer).form == .declared || world.answer(source.answer).form == .madeAgain else { throw .onlyIfAvailable }
						handsDeclaration = true
					case .none:
						// A receive of the value the call builds is answered by nothing while it is built, which the walk
						// passes `nil`, as the records do.
						guard !passesBuilder || isPropertyTheCallBuilds else { throw .onlyIfAvailable }
						passesNil = true
					}
					isCalled = true
				}
			}
			// The root's body is called by nothing: a mock binds its override of the label before its nodes (a public mock takes
			// it as its `T? = nil` parameter of that name, `PublicMockGeneration`'s `onlyIfAvailableOverrides`), or a mock takes a
			// value of the label and type as a parameter, flat in an internal mock, beside the overrides in a public one, which the
			// call is passed where nothing above it declares the label (`MockRootNames.onlyIfAvailableOverrideNames`,
			// `MockRootNames.flatReceivedParameterNames`, `MockRootNames.publicMockReceivedParameterNames`). The parameter is
			// read by its label and type: where `mock()` takes one of the label of another type alone, the call is passed `nil`
			// (`rootTakesLabelOfAnotherType`; mock_laysOutCallPassingNil_whenRootTakesCalledMockReceivesLabelAsParameterOfAnotherType).
			// A call built in a `@Sendable` function, or beneath one, reads no override, which that function could not capture:
			// where nothing above declares the label it passes `nil`, as the tree's does, a call that passes a builder too
			// (mock_leavesRootUnbuilt_whenCalledPublicMockReceivingValueOnlyIfAvailableIsBuiltInSendableFunction,
			// mock_laysOutCallPassingNil_whenCallPassingHoleBuilderReceivesLabelOnlyIfAvailableInSendableFunction).
			guard isCalled || (world.declaration(of: callee) == world.rootDeclaration && (
				isPassedNil
					|| (world.isMockWorld && next.isInsideSendableFunction)
					|| world.rootLevelNames.onlyIfAvailableOverrideNames[dependency.property.label] == dependency.property.label
					|| world.rootLevelNames.flatReceivedParameterNames[dependency.property.asUnwrappedProperty] == dependency.property.label
					|| world.rootLevelNames.publicMockReceivedParameterNames[dependency.property.asUnwrappedProperty] == dependency.property.label
					|| world.rootLevelNames.publicMock?.instancesReadThroughWrapperParameters.contains(dependency.property.asUnwrappedProperty) == true
					|| rootTakesLabelOfAnotherType
			)) else { throw .onlyIfAvailable }
			// The root's body hands the call a value, its override or parameter, unless it passes the label `nil` (a label no
			// call reads but inside a `@Sendable` function, a call built in one, or a label `mock()` takes of another type alone).
			if !isCalled, !isPassedNil, !(world.isMockWorld && next.isInsideSendableFunction) {
				if rootTakesLabelOfAnotherType {
					passesNil = true
					rootPassesNilOfAnotherType = true
				} else {
					handsDeclaration = true
				}
			}
		}
		// Where some calls into the variants pass `nil` and others hand a declaration, a mock's variant outside every fill's tree
		// takes the label as an optional parameter of its one function, which each caller hands its own value or `nil`, as the
		// walk's copies of the function read on each route. Inside a fill's tree the fill's function reads the label by name,
		// which cannot differ by route, so it is left to the walk: filled calls the label reaches apart key apart
		// (`TypeFactsGraph.optionalParameterKeyFillingCall`), so the routes meet only beneath one filled call.
		guard isPassedNil || !(passesNil && handsDeclaration) || (world.isMockWorld && !isInsideFillTree) else { throw .onlyIfAvailable }
		// A call inside a fill's tree reads its label by name inside the fill's function, which sees every name its caller's
		// body declares, a later one too: where every caller passes `nil`, the walk passes `nil`, which the record spells, inside
		// fills of two calls too.
		return rootPassesNilOfAnotherType || (!isPassedNil && isInsideFillTree && passesNil) ? .nil : .binding(label: dependency.property.label)
	}

	/// A variant, with the position of a read in its run of keys, and whether the call the walk started from is built
	/// inside a `@Sendable` function on the way from the variant's body to it.
	private struct VariantPosition: Hashable {
		let variant: VariantID
		let position: Int
		let isInsideSendableFunction: Bool
	}

	/// The record of `declaration`'s place, a node of kind `publicMockCall`, whose function makes again each member of a loop
	/// of builders the call is a member of (`loopRebindings`) and then binds again each receive it names apart
	/// (`receivesBoundAgain`), as the walk's function does, so that the call passes the member it makes again. A call inside a
	/// fill's tree (`isInsideFillTree`) reads no override, as a filled call there does (`publicMockFilledCallRecord`).
	static func publicMockCallRecord(
		of declaration: DeclarationID,
		variant: VariantID,
		in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordVariantCount & NodeRecordCallSources & NodeRecordParentFacts,
		receivesBoundAgain: [MockReceiveBoundAgain],
		wrapperArgumentNames: [Property: String],
		enteredSlots: MockEnteredSlots?,
		typesDeclaredEscaping: Set<TypeDescription>,
		ownStructRoute: PublicMockCallRoute?,
		loopRebindings: [GeneratedCode],
		isInsideFillTree: Bool,
	) throws(NodeRecordRefusal) -> BuiltPlaceRecord {
		let inputs = try publicMockCallInputs(of: declaration, variant: variant, in: world, receivesBoundAgain: receivesBoundAgain, wrapperArgumentNames: wrapperArgumentNames, loopRebindings: loopRebindings, enteredSlots: enteredSlots, typesDeclaredEscaping: typesDeclaredEscaping, filledLabels: [], takesOverrideFills: false, isSpelledInPlace: false, isInsideFillTree: isInsideFillTree, ownStructRoute: ownStructRoute)
		return publicMockCallRecord(from: inputs, filledBuilderValues: [:], overrideFills: [:])
	}

	/// What the record of `declaration`'s place, a node of kind `publicMockCall`, reads of the root's world
	/// (`PublicMockCallInputs`), so that `publicMockCallRecord(from:filledBuilderValues:overrideFills:)` makes the record
	/// from these alone. Every read of the world the record makes is here, and nowhere else.
	/// - Parameters:
	///   - wrapperArgumentNames: The name apart `mock()` binds each wrapper it makes around a value it takes under, by the
	///     receive the wrapper is passed to (`mockNamesReadApart(in:)`).
	///   - filledLabels: The labels of the builders the call fills, whose values the record is handed.
	///   - takesOverrideFills: Whether the call's override closure is handed a function over a fill
	///     (`MockOverrideFill`).
	///   - isSpelledInPlace: Whether the call is written in the body that builds it (`publicMockFilledCallRecord`).
	///   - ownStructRoute: Where the root is a public mock whose tree holds places, the routes its calls pass builders up by
	///     and the call's path from the root, by which the call finds the member of the root's own struct it passes each
	///     builder up as.
	static func publicMockCallInputs(
		of declaration: DeclarationID,
		variant: VariantID,
		in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordVariantCount & NodeRecordCallSources & NodeRecordParentFacts,
		receivesBoundAgain: [MockReceiveBoundAgain],
		wrapperArgumentNames: [Property: String],
		loopRebindings: [GeneratedCode],
		enteredSlots: MockEnteredSlots?,
		typesDeclaredEscaping: Set<TypeDescription>,
		filledLabels: Set<String>,
		takesOverrideFills: Bool,
		isSpelledInPlace: Bool,
		isInsideFillTree: Bool,
		ownStructRoute: PublicMockCallRoute?,
	) throws(NodeRecordRefusal) -> PublicMockCallInputs {
		let scope = world.scope(of: declaration)
		let instantiable = scope.instantiable
		// A call is a node built as a property, whose leaf takes the called tier's parameters as its mock's
		// (`publicMockLeafInstantiable`).
		guard let property = world.property(of: declaration),
		      let call = scope.publicMockCall,
		      let initializer = calledMockFunction(of: instantiable, builtAs: property)
		else { throw NodeRecordRefusal.construction }
		var passedUpBuilderLabels = Set<String>()
		var wrapperNameByArgument = [String: String]()
		var passedUpMembers = [String: PassedUpMember]()
		var labelsPassedNil = Set<String>()
		let passesBuilder = call.passedParameters.contains { $0.builder != nil }
		for calledArgument in initializer.arguments where !filledLabels.contains(calledArgument.label) {
			// A public mock's leaf receives no builder (`publicMockLeafInstantiable(…takesBuildersFromOwnEnums:)`): the call
			// passes up the member of the root's own struct for its case, as the walk does (`Scope`'s `builderCallArguments`).
			if world.mockRootNames.publicMock != nil, let builder = call.passedParameters.first(where: { $0.name == calledArgument.label })?.builder {
				guard let passedUp = ownStructRoute?.routes.read(passedUpBy: declaration, at: ownStructRoute?.sitePath, to: builder)
				else { throw NodeRecordRefusal.publicMockCallPassesUp }
				let structRead = passedUp.structRead(argumentLabel: calledArgument.label)
				passedUpMembers[calledArgument.label] = PassedUpMember(structRead: structRead, value: passedUp.read.member.value(reading: structRead, caseName: passedUp.read.caseName) ?? .read(structRead))
				continue
			}
			guard let dependency = instantiable.dependencies.first(where: { $0.property.label == calledArgument.innerLabel }) else { continue }
			if let name = wrapperArgumentNames[dependency.property] {
				// A wrapper `mock()` binds around a value it takes is passed by the name it binds it under, as the walk passes
				// it, whatever the callers hand the variant.
				wrapperNameByArgument[calledArgument.innerLabel] = name
			} else if call.passesUpBuilder(receivedAs: dependency.property), world.rootLevelNames.passedUpBuilderName(of: dependency.property) != nil {
				// A builder the call passes up is `mock()`'s, read under the name `mock()` binds it by. An internal mock's world
				// names every one: every call that passes a builder up is in the mock's own tree, since no row of the shared graph
				// holds a call (`MockWorldsTable`) and a fill whose tree calls a mock that passes a builder up is passed up whole
				// (`DependencyTreeGenerator.holeTypesTheFillGatesPassUp(of:in:lazilyHeldValues:)`), and `mock()` takes a builder
				// for each property such a call receives one as (`MockLowering.RootSignature.passedUpBuilderNames`).
				passedUpBuilderLabels.insert(dependency.property.label)
			} else if dependency.source == .received(onlyIfAvailable: true), !receivesBoundAgain.contains(where: { $0.property == dependency.property }) {
				// A receive only if available reads what the callers hand the variant, which records refuse where they do not
				// hand it the declaration of its label.
				if case .nil = try passedOnlyIfAvailable(dependency, by: declaration, variant: variant, passesBuilder: passesBuilder, isBuiltInSendableFunction: isBuiltInSendableFunction(declaration, in: world), isInsideFillTree: isInsideFillTree, in: world) {
					labelsPassedNil.insert(calledArgument.innerLabel)
				}
			}
		}
		// An `Instantiator`, an `ErasedInstantiator` or a `LazilyInstantiated` declares the builder function it holds, as does
		// a call that binds a builder again; any other constant call is made where it is bound.
		let isSendable = isBuiltInSendableFunction(declaration, in: world)
		let hasFunction = isSpelledInPlace || isSendable || world.kind(of: declaration) == .instantiator || world.kind(of: declaration) == .erasedInstantiator || world.kind(of: declaration) == .lazy || !receivesBoundAgain.isEmpty
		// A call spelled in place is written in the body that builds it, whose function captures that body's configuration:
		// it reads its member of it as a call with no function does, and is handed nothing. A call built in a `@Sendable`
		// function of its own, spelled in place or not, reads the local its parent's body binds its override to before that
		// function, as any node built so does (`mockOverridesBindingPlace(of:record:in:slots:hasConfigurationByDeclaration:)`).
		let readsOverridesAsFunction = hasFunction && !isSpelledInPlace
		// The call's override: the called mock's own overrides, or the override closure that builds the called type, which
		// a call spelled in place that cannot hand it a function over each fill has none of.
		// A call beneath a node whose function reads its overrides into locals reads its own (`publicMockActorLocals(of:startedBy:in:)`).
		let extractedOverride = world.mockRootNames.publicMock == nil ? nil : publicMockActorExtractionStart(of: declaration, in: world).flatMap { start in
			publicMockActorLocals(of: declaration, startedBy: start, in: world)?.builder.local
		}
		// A fill's node that calls a public mock reads no override, nor does a call inside a fill's tree: no configuration holds
		// a field for a place a fill builds, and the walk calls the mock with none.
		let fillsAPlace = world.construction(of: declaration) == .fill || isInsideFillTree
		/// The slot as the call reads it: a call spelled in place declares its function in the body that builds it, after the
		/// local a `@Sendable` function's override is read into (`mockOverridesBindingPlace(of:record:in:slots:hasConfigurationByDeclaration:)`),
		/// so its function captures what a function the root's body declares would be handed, and is handed nothing.
		func readInPlace(_ handed: (value: ValuePath, passedArguments: [PassedArgument])) -> (value: ValuePath, passedArguments: [PassedArgument]) {
			isSpelledInPlace ? (handed.passedArguments.first?.value ?? handed.value, []) : handed
		}
		let slot: (value: ValuePath, passedArguments: [PassedArgument])? = if !(call.takesOverrides || !isSpelledInPlace || takesOverrideFills) || publicMockRootPassesPlaceUp(through: declaration, in: world) || fillsAPlace {
			nil
		} else if let extractedOverride {
			(.read(extractedOverride), [])
		} else if isSpelledInPlace, isSendable, !isWrapperSentToActor(declaration, in: world), !readsCapturedLocalAsSendableNode(declaration, in: world, slots: enteredSlots) {
			// A call spelled in place in a `@Sendable` function of its own is declared in its parent's body, after the local that
			// body binds its override to, so the function captures the local and is handed nothing, as the walk writes it: its
			// function takes no parameter to hand it through. A call beneath a `@Sendable` function that captures its own local
			// binds none, and reads its field of that local, as the slot spells it.
			(.read(mockOverridesLocal(of: declaration, labeled: property.label, typed: publicMockCallOverrideType(of: call, calledType: instantiable.concreteInstantiable, instantiable: instantiable, calledFunction: initializer, builtAs: property, isSendable: isSendable), isConfigured: isConfigured(declaration, in: world), in: world)), [])
		} else if readsOverridesAsFunction, let enteredSlots, takesMockEnteredPlaces(declaration, in: enteredSlots) {
			// A call whose function takes the places entered is handed its overrides with them, in one argument, by every
			// call, as any node's function that takes them is (`mockConstructionRecord`).
			(mockEnteredConfiguration, mockArgumentsHanded(to: declaration, labeled: property.label, by: world.parents(of: declaration).first?.parent ?? world.rootDeclaration, in: world, slots: enteredSlots))
		} else {
			readingNoOverrideWhereParentIsEnteredLeftOut(readInPlace(
				mockOverrideSlot(of: declaration, labeled: property.label, typed: publicMockCallOverrideType(of: call, calledType: instantiable.concreteInstantiable, instantiable: instantiable, calledFunction: initializer, builtAs: property, isSendable: isSendable), in: world, hasFunction: readsOverridesAsFunction || isSendable, handsOverridesToChildren: false, isSendable: isSendable, slots: enteredSlots),
			), of: declaration, in: world, slots: enteredSlots)
		}
		return PublicMockCallInputs(
			scope: scope,
			property: property,
			call: call,
			initializer: initializer,
			passedUpBuilderLabels: passedUpBuilderLabels,
			wrapperNameByArgument: wrapperNameByArgument,
			labelsPassedNil: labelsPassedNil,
			passedUpMembers: passedUpMembers,
			hasFunction: hasFunction,
			isSendable: isSendable,
			slot: slot,
			callsField: call.takesOverrides && (isSendable || callReadsOverridesOfSendableForm(declaration, in: world) == true),
			isErased: world.isErased(declaration),
			isMockErased: isMockErased(declaration, in: world),
			typesDeclaredEscaping: typesDeclaredEscaping,
			children: loopRebindings + receivesBoundAgain.map(\.place),
			isSpelledInPlace: isSpelledInPlace,
			fillsAPlace: fillsAPlace,
			promotedParameterName: world.mockRootNames.publicMock.flatMap { publicMock in
				publicMock.promotedProperties.contains(property) && world.edges(from: world.rootDeclaration).contains(declaration)
					? publicMock.promotedParameterNames[property] ?? property.label
					: nil
			},
		)
	}

	/// The record of a call of another module's public mock, made from what it reads of its root's world (`inputs`)
	/// alone, so that two places with equal inputs (`PublicMockCallInputs.Key`) make equal records.
	/// - Parameters:
	///   - filledBuilderValues: What the call hands each builder it fills, by the builder's label.
	///   - overrideFills: What the call's override closure is handed for each builder it fills, by the builder's label.
	static func publicMockCallRecord(from inputs: PublicMockCallInputs, filledBuilderValues: [String: String], overrideFills: [String: MockOverrideFill]) -> BuiltPlaceRecord {
		let instantiable = inputs.scope.instantiable
		let property = inputs.property
		let call = inputs.call
		let initializer = inputs.initializer
		let isSpelledInPlace = inputs.isSpelledInPlace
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
			// A public mock root passes up the member of its own struct for the call's case.
			if let member = inputs.passedUpMembers[calledArgument.label] {
				builderStructValues[arguments.count] = member.value
				arguments.append(member.structRead)
				continue
			}
			// The leaf receives a builder the call passes up as its label alone, which no argument's type matches: the called
			// mock takes the builder's struct (`MockLowering.Walk.publicMockCallNode` matches it by label too).
			if let dependency = instantiable.dependencies.first(where: { $0.property.label == calledArgument.innerLabel }),
			   inputs.passedUpBuilderLabels.contains(dependency.property.label)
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
			// `@escaping`, which the leaf's property is not. A receive only if available the callers do not hand the variant
			// the declaration of its label is refused where the inputs are read (`publicMockCallInputs`), so every argument
			// reads the binding of its label: a receive the call's function binds again under its label (a label the mock
			// root names apart) reads that binding, as the walk passes it, and any other reads what the callers hand it.
			if let dependency = instantiable.dependencies.first(where: { $0.property.label == calledArgument.innerLabel }) {
				// A wrapper `mock()` binds around a value it takes is passed by the name it binds it under, as the walk passes it
				// (`mockNamesReadApart(in:)`).
				if let name = inputs.wrapperNameByArgument[calledArgument.innerLabel] {
					arguments.append(PlaceRead(argumentLabel: calledArgument.label, label: name, property: Property(label: name, typeDescription: dependency.property.typeDescription), source: .binding(label: name)))
					continue
				}
				// A receive only if available every caller passes `nil`, though a read of its label would find a value of another
				// type, is passed `nil` (`PublicMockCallInputs.labelsPassedNil`).
				arguments.append(PlaceRead(argumentLabel: calledArgument.label, label: dependency.property.label, property: dependency.property, source: inputs.labelsPassedNil.contains(calledArgument.innerLabel) ? .nil : .binding(label: calledArgument.innerLabel)))
			}
		}
		let argumentValues: [Int: ValuePath]
		let alternatives: [ConstructionAlternative]
		let passedArguments: [PassedArgument]
		if call.takesOverrides, let slot = inputs.slot {
			// The called mock's own overrides: the enclosing configuration's field under the node's label, which the record
			// never spells (`mockConfigurationField(named:)`).
			let overridesProperty = Property(label: ReservedName.mockOverridesParameterName, typeDescription: publicMockCallOverrideType(of: call, calledType: calledType, instantiable: instantiable, calledFunction: initializer, builtAs: property))
			// The called mock's overrides are its own: the node hands no configuration to children, since it has none.
			var values = builderStructValues
			// A configuration `@Sendable`-typed holds the overrides as a `@Sendable` closure that makes them, `nil` by default
			// (as 2.4.6's tree walk did), which the call calls, as the walk's does
			// (`MockLowering.Walk.publicMockCallNode`): where the call reads the field, and, for a function handed the
			// overrides, where each call of the function hands them.
			let callsField = inputs.callsField
			func made(by field: ValuePath) -> ValuePath {
				madeByOverridesField(field)
			}
			values[arguments.count] = callsField && slot.passedArguments.isEmpty ? made(by: slot.value) : slot.value
			argumentValues = values
			arguments.append(PlaceRead(argumentLabel: overridesProperty.label, label: overridesProperty.label, property: overridesProperty, source: .binding(label: overridesProperty.label)))
			alternatives = []
			// The function is handed the overrides made, so its parameter takes the called mock's overrides, not the field's
			// `@Sendable` closure that a call built in a `@Sendable` function of its own reads.
			passedArguments = callsField
				? slot.passedArguments.map { argument in
					PassedArgument(parameterName: argument.parameterName, type: overridesProperty.typeDescription, value: made(by: argument.value), staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions)
				}
				: slot.passedArguments
		} else if let slot = inputs.slot {
			// A mock that takes no overrides is configured by an override closure, which the enclosing configuration holds
			// under the node's label, called with what the call passes the called mock.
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
		} else {
			// A call that fills a builder it cannot hand its override closure as a function a person could write has no such
			// closure (`PublicMockFilledCallRecords.overrideFillsByLabel`), and the enclosing configuration no member for it
			// (`mockConfigurationChildren(of:in:frontier:)`).
			argumentValues = builderStructValues
			alternatives = []
			passedArguments = []
		}
		var record = BuiltPlaceRecord(
			// A call the mock makes for an optional property it promotes is bound as the unwrapped type it returns, as every
			// node the mock builds is bound non-optional (`mockConstructionRecord(of:variant:in:unavailableProperties:lazilyInstantiatedInstanceProperties:receivesBoundAgain:enteredSlots:hasConfigurationByDeclaration:wrapperArgumentNames:typesDeclaredEscaping:children:)`); the optional receiver takes it
			// through optional promotion.
			property: property.typeDescription.isOptional ? Property(label: property.label, typeDescription: property.typeDescription.unwrapped) : property,
			// Production's erasure, which joins the call's claim (`joiningProductionMarks(_:to:of:in:)`), wraps the call in
			// the property's type where the node is erased.
			isErased: inputs.isErased,
			concreteType: calledType,
			isExtension: false,
			// A call spelled in place names the mock's guard in a statement of its own (`publicMockFilledCallRecord`), and a fill's
			// node that calls the mock names none, as the walk's fill writes it.
			target: isSpelledInPlace || inputs.fillsAPlace ? .mock(calledType, name: ReservedName.publicMockFunctionName) : .publicMockCall(calledType, guard: CallGuard(calledType: calledType, guardTypeName: call.guardTypeName, comment: call.comment)),
			arguments: arguments,
			forwardedProperties: instantiable.dependencies.filter { $0.source == .forwarded }.map(\.property).sorted(),
			cycleParameters: [],
			callCycleArguments: [],
			functionName: ScopeGenerator.functionName(toBuildPropertyNamed: property.label),
			isSendable: inputs.isSendable,
			typesDeclaredEscaping: inputs.typesDeclaredEscaping.union(call.typesDeclaredEscaping),
			lineEnd: "",
			hasFunction: inputs.hasFunction,
			children: inputs.children,
			node: PlanNode(),
		)
		// A call a public mock's root promotes reads the value `mock()` takes for it first, as every node the root promotes
		// does (`mockConstructionRecord`), and as the walk passes it (`ScopeGenerator.passing(_:orBuilding:)`): a constant
		// in its construction, a wrapper around the binding of the wrapper its function builds the value of.
		let promotesConstant = property.propertyType.isConstant
		let promotedAlternatives = promotesConstant ? inputs.promotedParameterName.map { [publicMockPromotedAlternative(named: $0, of: property.typeDescription.unwrapped)] } ?? [] : []
		if !promotesConstant, let promotedParameterName = inputs.promotedParameterName {
			record.wrapperValueTriedFirst = promotedParameterName
		}
		record.sharingFields = PlaceSharingFields(passedArguments: passedArguments, constructionValue: nil, alternatives: promotedAlternatives + alternatives, argumentValues: argumentValues, functionReturnType: nil)
		// An erased call's function returns the property's type, as an erased construction's does. So does a call's function
		// that tries a value of the property's type first, the override closure's or the one `mock()` takes for a call it
		// promotes, as the walk's builder function does (`MockLowering.Walk`'s `builderFunctionDeclarationLine`): a call
		// that fills a place of a type the called mock's type fulfills, such as a protocol it names in
		// `fulfillingAdditionalTypes`, could return neither from a function that returns the called type.
		return inputs.isMockErased || !record.alternatives.isEmpty ? mockErasedDecoration(of: record) : record
	}
}

extension NodeRecords {
	/// Whether the configuration `declaration`, a call of another module's public mock that takes overrides, reads its
	/// overrides from holds them as a `@Sendable` closure: the configuration of a node that builds the call is
	/// `@Sendable`-typed (`MockRootNames.sendableConfigurationTypeNames`), as every configuration read inside a
	/// `@Sendable` function is. `mock()`'s own overrides, which a call the root builds reads, hold them as they are, but
	/// for a call built in a `@Sendable` function of its own, whose field there is a `@Sendable` closure that makes them.
	/// `nil` where the nodes that build the call hold them in both forms. A call built in a `@Sendable` function of its own
	/// is laid out only where this is `true` (`publicMockCallClaim(of:in:filledCalls:)`).
	static func callReadsOverridesOfSendableForm(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> Bool? {
		let forms = Set(world.parents(of: declaration).map { parent in
			parent.parent == world.rootDeclaration
				? isBuiltInSendableFunction(declaration, in: world)
				: world.mockRootNames.sendableConfigurationTypeNames.contains(world.scope(of: parent.parent).instantiable.concreteInstantiable.asSource)
		})
		return forms.count > 1 ? nil : forms.contains(true)
	}

	/// Whether the configuration `parent`'s body hands its children holds the overrides of `declaration`, a call of another
	/// module's public mock that takes overrides, as a `@Sendable` closure: `parent`'s configuration is `@Sendable`-typed
	/// (`MockRootNames.sendableConfigurationTypeNames`). `mock()`'s own overrides, which a call the root builds reads, hold
	/// them as they are.
	static func callReadsOverridesOfSendableForm(_: DeclarationID, placedBy parent: DeclarationID, in world: some NodeRecordVariantFacts) -> Bool {
		parent != world.rootDeclaration
			&& world.mockRootNames.sendableConfigurationTypeNames.contains(world.scope(of: parent).instantiable.concreteInstantiable.asSource)
	}

	/// `built`, the record of `declaration`, a call of another module's public mock that takes overrides, as `parent`'s body
	/// places it. Where the call's parents hold its overrides in both forms (`callReadsOverridesOfSendableForm(_:in:)`),
	/// its one record reads them as they are, and a body whose configuration is of the `Sendable` form, which holds them as
	/// a `@Sendable` closure, reads them made by it, as the walk writes the call in each body: where the call reads the
	/// field, and where it hands its function the overrides.
	static func callReadingOverrides(of built: BuiltPlaceRecord, declaration: DeclarationID, placedBy parent: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> BuiltPlaceRecord {
		guard built.target.isPublicMockCall, world.scope(of: declaration).publicMockCall?.takesOverrides == true, !isBuiltInSendableFunction(declaration, in: world), callReadsOverridesOfSendableForm(declaration, in: world) == nil, callReadsOverridesOfSendableForm(declaration, placedBy: parent, in: world) else { return built }
		var record = built
		// A call that has a function is handed its overrides, which the function reads as its parameter.
		if record.passedArguments.contains(where: { $0.parameterName == ReservedName.mockOverridesParameterName }) {
			record.passedArguments = record.passedArguments.map { argument in
				argument.parameterName == ReservedName.mockOverridesParameterName
					? PassedArgument(parameterName: argument.parameterName, type: argument.type, value: madeByOverridesField(argument.value), staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions)
					: argument
			}
		} else if let position = record.arguments.firstIndex(where: { $0.argumentLabel == ReservedName.mockOverridesParameterName }), let value = record.argumentValues[position] {
			record.argumentValues[position] = madeByOverridesField(value)
		}
		return record
	}

	/// The called mock's overrides made by `field`, a `@Sendable` closure a configuration of the `Sendable` form holds,
	/// `nil` by default.
	static func madeByOverridesField(_ field: ValuePath) -> ValuePath {
		.spliced([.value(field), .text("?() ?? .init()")])
	}
}

extension BuiltPlaceRecord {
	/// This record of a call of another module's public mock, built in place, calling the mock with no override: without
	/// the overrides argument a mock that takes overrides is handed, or the override closure a call of any other mock
	/// tries first (`NodeRecords.publicMockCallRecord(of:variant:in:receivesBoundAgain:wrapperArgumentNames:enteredSlots:typesDeclaredEscaping:ownStructRoute:loopRebindings:)`).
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

/// What the record of a call of another module's public mock reads of the root's world it is made in
/// (`NodeRecords.publicMockCallInputs`): the record is made from these alone
/// (`NodeRecords.publicMockCallRecord(from:filledBuilderValues:overrideFills:)`), so that a module's roots that make one
/// call with equal inputs make one record (`key`).
struct PublicMockCallInputs: Sendable {
	/// The call's scope, whose instantiable and call the record reads.
	let scope: ConstructionScope
	/// The property the call is built as.
	let property: Property
	let call: PublicMockCall
	/// The called mock's function the call calls.
	let initializer: Initializer
	/// The labels of the builders the call passes up that `mock()` binds by name, which the called mock takes a struct of.
	let passedUpBuilderLabels: Set<String>
	/// The name apart `mock()` binds each wrapper the call is passed under, by the called argument's inner label.
	let wrapperNameByArgument: [String: String]
	/// The inner labels of the called arguments the call passes `nil`, receives only if available that every caller passes
	/// `nil` though `mock()` takes a value of the label of another type
	/// (`NodeRecords.passedOnlyIfAvailable(_:by:variant:passesBuilder:isBuiltInSendableFunction:isInsideFillTree:in:)`).
	let labelsPassedNil: Set<String>
	/// What a public mock root passes up of its own struct for each builder the call passes up, by the builder's label.
	let passedUpMembers: [String: PassedUpMember]
	/// Whether the call declares a function of its own.
	let hasFunction: Bool
	/// Whether the call's function is `@Sendable`: the call is held in a `Sendable` wrapper (`NodeRecords.isBuiltInSendableFunction(_:in:)`).
	let isSendable: Bool
	/// The call's override, as its construction reads it and as each call of its function hands it, or `nil` where it has
	/// none.
	let slot: (value: ValuePath, passedArguments: [PassedArgument])?
	/// Whether the call calls its override, held as a `@Sendable` closure that makes the called mock's overrides.
	let callsField: Bool
	let isErased: Bool
	/// Whether the call's function returns the property's type (`NodeRecords.isMockErased(_:in:)`).
	let isMockErased: Bool
	let typesDeclaredEscaping: Set<TypeDescription>
	/// The code of the receives the call's function binds again.
	let children: [GeneratedCode]
	let isSpelledInPlace: Bool
	/// Whether the call is the node of a fill, which names no guard of the called mock and reads no override.
	let fillsAPlace: Bool
	/// The name of the parameter `mock()` takes for the call where the public mock's root promotes it, which the call reads
	/// first (`NodeRecords.publicMockPromotedAlternative(named:of:)`), or `nil` where it does not.
	let promotedParameterName: String?

	/// An explicit projection of every input, which two calls' records are equal where it is: each type by its spelling,
	/// never by `TypeDescription`'s `==`, which reads `any P` as `P`. `nil` where the call binds receives again, whose code
	/// no key compares.
	var key: Key? {
		// A public mock root's struct members are its own, which no other root's call passes.
		guard children.isEmpty, passedUpMembers.isEmpty else { return nil }
		return Key(
			scope: scope.identity,
			propertyLabel: property.label,
			propertyType: property.typeDescription.asSource,
			passedUpBuilderLabels: passedUpBuilderLabels,
			wrapperNameByArgument: wrapperNameByArgument,
			labelsPassedNil: labelsPassedNil,
			hasFunction: hasFunction,
			isSendable: isSendable,
			slotValue: slot?.value,
			slotPassedArguments: slot?.passedArguments,
			callsField: callsField,
			isErased: isErased,
			isMockErased: isMockErased,
			typesDeclaredEscaping: Set(typesDeclaredEscaping.map(\.asSource)),
			isSpelledInPlace: isSpelledInPlace,
			fillsAPlace: fillsAPlace,
			promotedParameterName: promotedParameterName,
		)
	}

	/// The projection `key` makes. The scope's record is held, so no other record takes its address while a key lives,
	/// and compared by identity.
	struct Key: Hashable, Sendable {
		let scope: ScopeRecord
		let propertyLabel: String
		let propertyType: String
		let passedUpBuilderLabels: Set<String>
		let wrapperNameByArgument: [String: String]
		let labelsPassedNil: Set<String>
		let hasFunction: Bool
		let isSendable: Bool
		let slotValue: ValuePath?
		let slotPassedArguments: [PassedArgument]?
		let callsField: Bool
		let isErased: Bool
		let isMockErased: Bool
		let typesDeclaredEscaping: Set<String>
		let isSpelledInPlace: Bool
		let fillsAPlace: Bool
		let promotedParameterName: String?

		static func == (lhs: Key, rhs: Key) -> Bool {
			lhs.scope === rhs.scope
				&& lhs.propertyLabel == rhs.propertyLabel
				&& lhs.propertyType == rhs.propertyType
				&& lhs.passedUpBuilderLabels == rhs.passedUpBuilderLabels
				&& lhs.wrapperNameByArgument == rhs.wrapperNameByArgument
				&& lhs.labelsPassedNil == rhs.labelsPassedNil
				&& lhs.hasFunction == rhs.hasFunction
				&& lhs.isSendable == rhs.isSendable
				&& lhs.slotValue == rhs.slotValue
				&& lhs.slotPassedArguments == rhs.slotPassedArguments
				&& lhs.callsField == rhs.callsField
				&& lhs.isErased == rhs.isErased
				&& lhs.isMockErased == rhs.isMockErased
				&& lhs.typesDeclaredEscaping == rhs.typesDeclaredEscaping
				&& lhs.isSpelledInPlace == rhs.isSpelledInPlace
				&& lhs.fillsAPlace == rhs.fillsAPlace
				&& lhs.promotedParameterName == rhs.promotedParameterName
		}

		func hash(into hasher: inout Hasher) {
			hasher.combine(ObjectIdentifier(scope))
			hasher.combine(propertyLabel)
			hasher.combine(propertyType)
			hasher.combine(passedUpBuilderLabels)
			hasher.combine(wrapperNameByArgument)
			hasher.combine(labelsPassedNil)
			hasher.combine(hasFunction)
			hasher.combine(isSendable)
			hasher.combine(slotValue)
			hasher.combine(slotPassedArguments)
			hasher.combine(callsField)
			hasher.combine(isErased)
			hasher.combine(isMockErased)
			hasher.combine(typesDeclaredEscaping)
			hasher.combine(isSpelledInPlace)
			hasher.combine(fillsAPlace)
			hasher.combine(promotedParameterName)
		}
	}
}

/// The member of a public mock root's own struct a call of another module's public mock passes a builder up as: the read of
/// the struct the root's tree binds on the call's route, and the member called on it.
struct PassedUpMember: Sendable {
	let structRead: PlaceRead
	let value: ValuePath
}

/// Where a public mock root whose tree holds places finds the members of its own struct a call passes up: the routes its
/// calls pass them up by (`SeamCallRoutes`), as a seam's own tree's, and the call's path from the root, where the call is
/// placed once for each path.
struct PublicMockCallRoute {
	let routes: SeamCallRoutes
	let sitePath: [Property]?
}
