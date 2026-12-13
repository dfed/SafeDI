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

/// A mock root's node built in a `@Sendable` function of its own: a `SendableInstantiator`, erased or not, or a
/// `SendableLazilyInstantiated`. The function cannot capture the overrides, which are not `Sendable`, nor be handed them,
/// so its override is read into a local bound just before the function, which the function captures, as the walk writes
/// it (`ScopeGenerator.SendableOverrideExtractor`): the node's whole configuration, `<function>__overrides`, whose
/// fields its children read, or, for a node with no configuration, its override closure, `<function>__safeDIBuilder`.
/// A configuration of a type built in a `@Sendable` function takes the `Sendable` form, as does each configuration
/// beneath it, so the local can cross into the function.
///
/// A wrapper an actor is sent that is not `@Sendable` (an `Instantiator`, erased or not, or a `LazilyInstantiated` the
/// actor builds) reads its override so too (`isWrapperSentToActor(_:in:)`): its closure is sent with it, so it captures
/// the local, and hands it to the wrapper's function.
///
/// A node on a cycle reads no local: its function takes the places the mock's cycles enter, and is handed its
/// configuration with them (`NodeRecords+MockCycle.swift`). The closure that calls it is `@Sendable` too, so a body that
/// takes no places, whose own overrides that closure could not capture, binds the configuration it hands to the same
/// local before the node's place (`mockEnteredConfigurationLocal(of:labeled:handedBy:in:slots:)`).
///
/// The node's record is `mockConstruction`'s, marked `@Sendable` as the production kind's is
/// (`NodeRecords+Sendable.swift`); the local is a place of its parent's body, built in place before the node's
/// (`mockOverridesBindingPlace(of:record:in:slots:hasConfigurationByDeclaration:)`).
extension NodeRecords {
	/// The refusals of stage 1 a mock root's node built in a `@Sendable` function of its own discharges: `sendable`.
	static func mockSendableDischarges(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Set<NodeRecordRefusal> {
		isBuiltInSendableFunction(declaration, in: world) ? [.sendable] : []
	}

	/// The shapes of a node built in a `@Sendable` function this kind does not make yet, refused as `sendable`: a node
	/// with more than one parent in a world that takes rows, or where a parent is a wrapper an actor is sent (elsewhere
	/// each parent's body binds the node's configuration and hands it to the node's one function, a parent on a cycle of
	/// the configuration it is handed with the places entered); a node
	/// beneath a child of it that has another parent, or a child or node beneath one that reads its
	/// override into a local of its own (a wrapper an actor is sent), whose function would be handed the local's field
	/// across the `@Sendable` function; and a local whose name a node's label or function takes, which the walk names
	/// apart. A child wrapper that builds nothing
	/// captures the local (`readsOverridesCapturedBySendableFunction(_:in:slots:)`), unless it has another parent, when
	/// each parent hands it its configuration (`isSharedChildOfSendableFunction(_:in:)`), beside a cycle's places too.
	/// So does a child, or a node beneath one, built in a `@Sendable` function of its own:
	/// it reads its field of the captured local and binds no local of its own (`mockOverridesBindingPlace(of:record:in:slots:hasConfigurationByDeclaration:)`),
	/// where the walk nests its function in its parent's, which reads that local.
	///
	/// A node on a cycle reads no local of its own: its function is handed its configuration with the places entered
	/// (`NodeRecords+MockCycle.swift`), which each parent's call hands it and which `mock()` declares in their `Sendable`
	/// form (`mockConfigurationTypeNamesHandedWithPlacesThatMustBeSendable(in:slots:)`). So it may have several parents,
	/// and each child is handed its override of that configuration, in each body that builds it
	/// (`mockPlace(_:record:of:builtBy:in:slots:)`), so only the local's name is refused of such a node: a body that takes
	/// no places binds the configuration it hands the node to that local
	/// (`mockEnteredConfigurationLocal(of:labeled:handedBy:in:slots:)`). A child on a cycle of a node on none is handed
	/// the places too, where the node's function hands it a field of the node's local.
	/// - Parameter filledCalls: The world's memo, which finds the names its nodes take once (`FilledCallRecordsMemo.takenNames(in:)`).
	static func mockSendableRefusals(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, filledCalls: inout FilledCallRecordsMemo) -> [NodeRecordRefusal] {
		guard isBuiltInSendableFunction(declaration, in: world), let label = world.property(of: declaration)?.label else { return [] }
		// A deliberate gap: a world that takes rows knows the names of its own nodes alone, so the name a local takes apart
		// from them could meet another row's, and it keeps refusing a local whose name a node takes.
		guard !world.takesRows || !overridesLocalNameIsTaken(ofNodeLabeled: label, among: filledCalls.takenNames(in: world)) else { return [.sendable] }
		guard !world.isOnCycle(declaration) else { return [] }
		// A node with several parents is handed each parent's configuration (`mockSendableOverrideSlot(of:labeled:typed:in:)`),
		// which each parent's body binds to a local before the call, a wrapper an actor is sent included, whose body binds its
		// own override to a local before the send and reads its children's from that local. A world that takes rows answers
		// parents from the shared graph, which no world logs, so it keeps refusing the node (a deliberate gap). A parent on a
		// cycle binds the local of the configuration it is handed with the places entered, and a parent built in a
		// `@Sendable` function the local of its own overrides
		// (`mockPlace(_:record:of:builtBy:in:slots:bindsEnteredConfigurationAhead:bindsLoopOverridesLocalAhead:differsFromFirstParentsPlace:)`), a
		// parent of a type another parent built in a `@Sendable` function shares included: the one function the type's
		// parents share (`TypeKeyLayout`) binds the local inside its body, of the overrides that function is handed.
		guard world.hasExactlyOneParent(declaration) || !world.takesRows else { return [.sendable] }
		// A world built whole lays out every child: a wrapper an actor is sent beneath the function reads its override into a
		// local each parent's body binds before it (`mockOverridesBindingPlace(of:record:in:slots:hasConfigurationByDeclaration:)`),
		// of that body's overrides, a body inside the function of its field of the captured local and one outside of its own
		// (`mockPlace(_:record:of:builtBy:in:slots:bindsEnteredConfigurationAhead:bindsLoopOverridesLocalAhead:differsFromFirstParentsPlace:)`).
		// A child that builds children reads its own field of the local, and hands each node it builds that node's field of
		// its own, at every depth (`mockOverridesOfChildren(of:in:slots:)`), and none reads a local of its own. A node beneath
		// the child with another parent is handed each parent's configuration (`isSharedChildOfSendableFunction(_:in:)`), so
		// its children read that one. A node beneath it on a cycle is handed its configuration with the places entered, which
		// the first call into the cycle enters of its parent's field of the local (`NodeRecords+MockCycle.swift`).
		guard world.takesRows else { return [] }
		for child in world.edges(from: declaration) where !world.isOnCycle(child) {
			// A deliberate gap: rows answer parents from the shared graph, which no world logs, so a world that takes rows (a
			// row's, or a clean world's top graph) keeps refusing a child with another parent or with children of its own,
			// which a world built whole lays out (`MockWorldParents.firstParentCapturesOverridesLocal(_:)`). A frontier of a
			// top graph is a leaf there, so its children are asked of the shared graph.
			guard world.hasExactlyOneParent(child),
			      world.edges(from: child).isEmpty,
			      !world.buildsMockChildWithOverride(child),
			      !isBuiltInSendableFunction(child, in: world),
			      !isWrapperSentToActor(child, in: world)
			else { return [.sendable] }
		}
		return []
	}

	/// The shape of a wrapper an actor is sent (`isWrapperSentToActor(_:in:)`) that is not made yet, refused as
	/// `mockActor`: in a world that takes rows, a local whose name a node's label or function takes, as
	/// `mockSendableRefusals(of:in:filledCalls:)` refuses one (a deliberate gap). Any other world names the local apart
	/// from every node's names (`mockOverridesLocalName(labeled:isConfigured:in:)`).
	static func mockActorWrapperRefusals(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, filledCalls: inout FilledCallRecordsMemo) -> [NodeRecordRefusal] {
		guard isWrapperSentToActor(declaration, in: world),
		      let label = world.property(of: declaration)?.label,
		      overridesLocalNameIsTaken(ofNodeLabeled: label, among: filledCalls.takenNames(in: world))
		else { return [] }
		return world.takesRows ? [.mockActor] : []
	}

	/// The labels and functions of every node but the root, which is built as no property.
	static func takenNames(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts) -> Set<String> {
		let labels = (1..<Int32(world.declarationCount)).compactMap { world.property(of: $0)?.label }
		return Set(labels + labels.map(ScopeGenerator.functionName(toBuildPropertyNamed:)))
	}

	/// The one allocator of the names the records give a local or a function apart from others: `base`, with a `_`
	/// appended while `taken` holds it. The name depends on `base` and `taken` alone, so every site that names one local
	/// names it alike, and two locals of distinct bases, neither ending in `_`, never meet.
	static func freshName(_ base: String, apartFrom taken: Set<String>) -> String {
		var name = base
		while taken.contains(name) {
			name += "_"
		}
		return name
	}

	/// Whether a node of a mock world reads its override into a local its records name: one built in a `@Sendable`
	/// function of its own or a wrapper an actor is sent (`mockOverridesLocal(of:labeled:typed:isConfigured:in:)`), or one
	/// an actor is built with or that starts an extraction of a `@Sendable` `@autoclosure`'s fields
	/// (`publicMockActorLocals(of:startedBy:in:)`), or is handed such fields as arguments of its function
	/// (`handsSendableAutoclosureFieldsToItsFunction(_:in:)`). Such a world finds its nodes' names once
	/// (`TypeFactsGraph.takenNodeNames`).
	static func readsOverridesIntoLocal(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		(1..<Int32(world.declarationCount)).contains {
			isBuiltInSendableFunction($0, in: world)
				|| isWrapperSentToActor($0, in: world)
				|| isActorBuiltWithInitializer($0, in: world)
				|| startsSendableAutoclosureExtraction($0, in: world)
				|| handsSendableAutoclosureFieldsToItsFunction($0, in: world)
		}
	}

	/// Whether a node's label or function takes a name of the local the override of the node labeled `label` is read
	/// into: whether `takenNames`, the world's `takenNames(in:)`, holds one.
	private static func overridesLocalNameIsTaken(ofNodeLabeled label: String, among takenNames: Set<String>) -> Bool {
		[true, false].contains { takenNames.contains(mockOverridesLocalName(ofNodeLabeled: label, isConfigured: $0)) }
	}

	/// Where `declaration`, a mock root's node built in a `@Sendable` function as the property labeled `label`, reads its
	/// override, a value of `type`: the local its parent's body binds it to before the function, which a function the
	/// root's body declares captures, as the walk writes it. Every other function is declared in the root's body too, away
	/// from the local, so it is handed the local's value as `mockOverrideSlot(of:labeled:typed:in:hasFunction:handsOverridesToChildren:isSendable:)`
	/// hands any function its overrides: the value is a configuration of the `Sendable` form, or a `@Sendable` closure,
	/// so it may cross into the function.
	static func mockSendableOverrideSlot(
		of declaration: DeclarationID,
		labeled label: String,
		typed type: TypeDescription,
		in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts,
	) -> (value: ValuePath, passedArguments: [PassedArgument]) {
		let local = ValuePath.read(mockOverridesLocal(of: declaration, labeled: label, typed: type, isConfigured: isConfigured(declaration, in: world), in: world))
		if capturesOverridesLocal(declaration, in: world) {
			return (local, [])
		} else {
			return (
				.passedArgument(ReservedName.mockOverridesParameterName),
				[PassedArgument(parameterName: ReservedName.mockOverridesParameterName, type: type, value: local, staysOutsideSendableFunctions: false)],
			)
		}
	}

	/// Whether the first parent of `declaration` in `world`'s own `parents(of:)` is a node other than the root that is
	/// built in a `@Sendable` function of its own and captures the local its override is read into
	/// (`NodeRecordSources.firstParentCapturesOverridesLocal(_:)`).
	static func firstParentCapturesOverridesLocal(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		guard let parent = world.parents(of: declaration).first?.parent, parent != world.rootDeclaration else { return false }
		return isBuiltInSendableFunction(parent, in: world) && capturesOverridesLocal(parent, in: world)
	}

	/// Whether a mock root's node captures the local its override is read into: a node built in a `@Sendable` function
	/// where the root's body builds it, and so declares both. A wrapper an actor is sent (`isWrapperSentToActor(_:in:)`)
	/// is built in a function the root's body declares once, before the local, so it is handed the local.
	static func capturesOverridesLocal(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		!isWrapperSentToActor(declaration, in: world) && world.isBuiltByRootAlone(declaration)
	}

	/// Whether `declaration`, a node of a mock root's world built in a `@Sendable` function of its own, reads its field of
	/// the local a `@Sendable` function above it captures (`readsOverridesCapturedBySendableFunction(_:in:slots:)`), and so
	/// binds no local of its own. A world that takes rows refuses such a node (`mockSendableRefusals(of:in:filledCalls:)`),
	/// so its rows ask nothing of it.
	static func readsCapturedLocalAsSendableNode(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots?) -> Bool {
		!world.takesRows && readsOverridesCapturedBySendableFunction(declaration, in: world, slots: slots)
	}

	/// Whether a node of a mock root's world is a child of a node built in a `@Sendable` function that captures the local
	/// its override is read into (`capturesOverridesLocal(_:in:)`) and takes no places `slots` enter: its own function,
	/// declared in the root's body and called inside the `@Sendable` one, captures that local too, and is handed nothing.
	/// The node's first parent is the world's to answer (`NodeRecordParentFacts.firstParentCapturesOverridesLocal(_:)`): a
	/// row of the mock worlds' shared graph answers it for the world it is made for.
	static func readsOverridesCapturedBySendableFunction(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots?) -> Bool {
		// Only a world with a cycle has slots, and the mock worlds share nothing a cycle reaches.
		guard !(slots.map { slots in world.parents(of: declaration).first.map { takesMockEnteredPlaces($0.parent, in: slots) } ?? false } ?? false), !isSharedChildOfSendableFunction(declaration, in: world) else { return false }
		return world.firstParentCapturesOverridesLocal(declaration) || readsOverridesOfChildCapturingLocal(declaration, in: world)
	}

	/// Whether a node of a mock root's world is the one child of a node that has one parent and is a child of a
	/// `@Sendable` function that captures the local (`NodeRecordSources.firstParentCapturesOverridesLocal(_:)`), or of a
	/// node beneath one so, at any depth: its function, declared in the root's body and called inside the child's, captures
	/// the local too, and reads its field of its parent's field (`mockOverridesOfChildren(of:in:slots:)`). A world that
	/// takes rows refuses such a node (`mockSendableRefusals(of:in:filledCalls:)`).
	private static func readsOverridesOfChildCapturingLocal(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> Bool {
		let answers = world.parentChainAnswers
		guard answers.isEmpty else { return answers[Int(declaration)].readsOverridesOfChildCapturingLocal }
		// The chain is climbed in a loop: it is as deep as the mock's tree.
		var declaration = declaration
		while true {
			GenerationWork.record(1, by: .readingOverridesLocalParentChain)
			guard let parent = overridesLocalChainParent(of: declaration, in: world) else { return false }
			guard !world.firstParentCapturesOverridesLocal(parent) else { return true }
			declaration = parent
		}
	}

	/// The answers of `readsOverridesOfChildCapturingLocal(_:in:)` for every declaration of `world`, folding each chain of
	/// parents once: a declaration whose chain continues answers as its parent does, unless that parent's first parent
	/// captures the local, so each declaration is read once however many declarations beneath it ask.
	static func overridesLocalParentChainAnswers(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> [Bool] {
		var answers = [Bool?](repeating: nil, count: world.declarationCount)
		for start in 0..<Int32(world.declarationCount) {
			var chain = [DeclarationID]()
			var declaration = start
			var answer = false
			while let unanswered = answers[Int(declaration)] == nil ? declaration : nil {
				GenerationWork.record(1, by: .readingOverridesLocalParentChain)
				chain.append(unanswered)
				guard let parent = overridesLocalChainParent(of: unanswered, in: world) else { break }
				guard !world.firstParentCapturesOverridesLocal(parent) else {
					answer = true
					break
				}
				declaration = parent
			}
			if let known = answers[Int(declaration)] {
				answer = known
			}
			for member in chain {
				answers[Int(member)] = answer
			}
		}
		return answers.map { $0 ?? false }
	}

	/// The parent through which `declaration` may read its overrides beneath a child of a `@Sendable` function that captures
	/// the local: its one parent, where that is no root and has one parent itself, in a world that takes no rows.
	private static func overridesLocalChainParent(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> DeclarationID? {
		guard !world.takesRows,
		      world.hasExactlyOneParent(declaration), let parent = world.parents(of: declaration).first?.parent, parent != world.rootDeclaration, world.hasExactlyOneParent(parent) else { return nil }
		return parent
	}

	/// Whether a node of a mock root's world built whole lies beneath a node built in a `@Sendable` function that does not
	/// capture its overrides local (`capturesOverridesLocal(_:in:)`), or beneath a child of a `@Sendable` function with
	/// another parent (`isSharedChildOfSendableFunction(_:in:)`), along parents that each have one: that node's function is
	/// handed its configuration, of the `Sendable` form since it is configured inside a `@Sendable` function, so the
	/// configuration of each node beneath it, a field of that one, may cross into the functions built inside it, and a
	/// builder beneath it built inside the `@Sendable` function is a `@Sendable` copy of the one built outside it.
	static func isBeneathSendableNodeHandedItsConfiguration(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		guard !world.takesRows else { return false }
		// A whole mock world is folded ahead of its walk, which alone asks this (`NodeRecordParentChainAnswers`).
		let answers = world.parentChainAnswers
		return answers.indices.contains(Int(declaration)) && answers[Int(declaration)].isBeneathSendableNodeHandedItsConfiguration
	}

	/// The answers of `isBeneathSendableNodeHandedItsConfiguration(_:in:)` for every declaration of `world`, climbing each
	/// chain of parents once: a declaration whose parent is built in no `@Sendable` function and is no shared child of one
	/// answers as that parent does, so each declaration is read once however many declarations beneath it ask. Empty for a
	/// world that takes rows, whose every answer is `false`.
	static func sendableNodeHandedConfigurationAnswers(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> [Bool] {
		guard !world.takesRows else { return [] }
		var answers = [Bool?](repeating: nil, count: world.declarationCount)
		for start in 0..<Int32(world.declarationCount) {
			var chain = [DeclarationID]()
			var declaration = start
			var answer = false
			while let unanswered = answers[Int(declaration)] == nil ? declaration : nil {
				GenerationWork.record(1, by: .climbingToSendableNodeHandedItsConfiguration)
				chain.append(unanswered)
				guard let parent = sendableClimbParent(of: unanswered, in: world) else { break }
				guard !isBuiltInSendableFunction(parent, in: world) else {
					answer = handsItsConfigurationToNodesBeneath(parent, in: world)
					break
				}
				guard !isSharedChildOfSendableFunction(parent, in: world) else {
					answer = true
					break
				}
				declaration = parent
			}
			if let known = answers[Int(declaration)] {
				answer = known
			}
			for member in chain {
				answers[Int(member)] = answer
			}
		}
		return answers.map { $0 ?? false }
	}

	/// The parent the climb of `isBeneathSendableNodeHandedItsConfiguration(_:in:)` takes from `declaration`: its one
	/// parent, where that is no root and on no cycle.
	private static func sendableClimbParent(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> DeclarationID? {
		guard world.hasExactlyOneParent(declaration), let parent = world.parents(of: declaration).first?.parent, parent != world.rootDeclaration, !world.isOnCycle(parent) else { return nil }
		return parent
	}

	/// Whether `node`, built in a `@Sendable` function, hands the nodes beneath it their configurations: its function
	/// captures no overrides local, and it is no wrapper sent to an actor.
	private static func handsItsConfigurationToNodesBeneath(_ node: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		!capturesOverridesLocal(node, in: world) && !isWrapperSentToActor(node, in: world)
	}

	/// Whether a mock root's node on no cycle is a child of a node on no cycle built in a `@Sendable` function, and has
	/// another parent. (A node on a cycle built in a `@Sendable` function hands its children their configurations with
	/// the places entered, `NodeRecords+MockCycle.swift`.) One function per family builds it (`TypeKeyLayout`), and each parent's call hands it its configuration,
	/// of the `Sendable` form since the node's type is configured inside a `@Sendable` function, so no family's function
	/// captures a parent's local: the `@Sendable` one is called inside the `@Sendable` function and the plain one
	/// elsewhere, where the walk nests a copy of the function in each parent's that reads its parent's overrides
	/// (approved mock difference 41).
	static func isSharedChildOfSendableFunction(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		!world.takesRows && !world.isOnCycle(declaration) && !world.hasExactlyOneParent(declaration) && world.parents(of: declaration).contains { !world.isOnCycle($0.parent) && isBuiltInsideSendableFunction($0.parent, in: world) }
	}

	/// Whether some body of `declaration`, a node of a mock root's world, runs inside a `@Sendable` function: it is built in
	/// one of its own, or lies beneath one along parents on no cycle, through any of its parents. A body beneath it
	/// outside the function is handed the configuration of the `Sendable` form too (`isSharedChildOfSendableFunction(_:in:)`),
	/// so a builder beneath it built inside the function is a `@Sendable` copy of the one built outside it.
	static func isBuiltInsideSendableFunction(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		// A world built whole folds the answers once ahead of its walk (`TypeFactsGraph.builtInsideSendableFunctionAnswers`);
		// a world that takes rows never asks (`isSharedChildOfSendableFunction(_:in:)`).
		let folded = (world as? TypeFactsGraph)?.builtInsideSendableFunctionAnswers ?? []
		return (folded.isEmpty ? builtInsideSendableFunctionAnswers(in: world) : folded)[Int(declaration)]
	}

	/// The answers of `isBuiltInsideSendableFunction(_:in:)` for every declaration of `world`, each declaration read once,
	/// after its parents, so linear in the world's edges: a declaration on a cycle, and the root, answer `false`.
	static func builtInsideSendableFunctionAnswers(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> [Bool] {
		var answers = [Bool?](repeating: nil, count: world.declarationCount)
		// A member of a loop of builders may be its own ancestor: it is entered once, and a parent still being answered reads
		// as outside.
		var isEntered = [Bool](repeating: false, count: world.declarationCount)
		answers[Int(world.rootDeclaration)] = false
		for start in 0..<Int32(world.declarationCount) where answers[Int(start)] == nil {
			var unanswered = [(declaration: start, parentsAnswered: false)]
			while let (declaration, parentsAnswered) = unanswered.popLast() {
				guard answers[Int(declaration)] == nil, parentsAnswered || !isEntered[Int(declaration)] else { continue }
				isEntered[Int(declaration)] = true
				if world.isOnCycle(declaration) || isBuiltInSendableFunction(declaration, in: world) {
					answers[Int(declaration)] = !world.isOnCycle(declaration)
				} else if parentsAnswered {
					answers[Int(declaration)] = world.parents(of: declaration).contains { answers[Int($0.parent)] == true }
				} else {
					unanswered.append((declaration, true))
					for parent in world.parents(of: declaration) where answers[Int(parent.parent)] == nil {
						unanswered.append((parent.parent, false))
					}
				}
			}
		}
		return answers.map { $0 ?? false }
	}

	/// Where the children of `parent`, a node of a mock root's world, read their overrides: the configuration a function
	/// that takes the places `slots` enter was handed with them (`mockEnteredConfiguration`), which reads no local; the
	/// local a node built in a `@Sendable` function captures; and otherwise the overrides `parent`'s body was handed, which the root's body
	/// reads of `mock()`'s own.
	static func mockOverridesOfChildren(of parent: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots?) -> ValuePath {
		let found = mockOverridesOfChildrenAndTheirHolder(of: parent, in: world, slots: slots)
		return .members(found.members, of: found.overrides)
	}

	/// The members of `levels`, nodes of a mock root's world, whose body reads its children's overrides of a
	/// `safeDIOverrides` parameter of a function other than `mock()`, its own or one enclosing it, which hides `mock()`'s
	/// own there. Each node's answer is its holder's (`mockOverridesOfChildrenAndTheirHolder(of:in:slots:)`), so a climb
	/// that meets a node an earlier climb answered takes that answer, and every node a climb passes keeps the answer it
	/// found: each node of the world is stepped from at most once, however many levels share its chain
	/// (`GenerationWork.Step.findingLevelsHidingMockOverrides`).
	static func levelsHidingMockOverrides(among levels: Set<DeclarationID>, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots?) -> Set<DeclarationID> {
		// A world with no loop of builders has no level, and makes no table.
		guard !levels.isEmpty else { return [] }
		var hidesByNode = [Bool?](repeating: nil, count: world.declarationCount)
		var stepped = 0
		var hiding = Set<DeclarationID>()
		for level in levels where level != world.rootDeclaration {
			var climbed = [DeclarationID]()
			var node = level
			var answer = hidesByNode[Int(node)]
			while answer == nil {
				climbed.append(node)
				stepped += 1
				switch mockOverridesOfChildrenStep(of: node, in: world, slots: slots) {
				case let .overrides(overrides):
					answer = node != world.rootDeclaration && overrides == .passedArgument(ReservedName.mockOverridesParameterName)
				case let .field(_, of: parentsParent):
					node = parentsParent
					answer = hidesByNode[Int(parentsParent)]
				}
			}
			for climbedNode in climbed {
				hidesByNode[Int(climbedNode)] = answer
			}
			if answer == true {
				hiding.insert(level)
			}
		}
		GenerationWork.record(stepped, by: .findingLevelsHidingMockOverrides)
		return hiding
	}

	/// The overrides `mockOverridesOfChildren(of:in:slots:)` reads, the members it reads of them, and the node whose body
	/// is handed them.
	private static func mockOverridesOfChildrenAndTheirHolder(of parent: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots?) -> (overrides: ValuePath, members: [String], holder: DeclarationID) {
		// A node that hands its children its own field of its parent's reads it of its parent's parent's overrides, so the
		// chain of such parents is climbed in a loop, since it is as deep as the mock's tree, and its labels are read
		// as one chain of members, the nearest the root first.
		var labels = [String]()
		var parent = parent
		while true {
			switch mockOverridesOfChildrenStep(of: parent, in: world, slots: slots) {
			case let .overrides(overrides):
				return (overrides, Array(labels.reversed()), parent)
			case let .field(label, of: parentsParent):
				labels.append(label)
				parent = parentsParent
			}
		}
	}

	/// Where the children of `parent` read their overrides (`mockOverridesOfChildren(of:in:slots:)`): a value, or the field
	/// `label` of the overrides the children of `parentsParent` read.
	private enum MockOverridesOfChildrenStep {
		case overrides(ValuePath)
		case field(String, of: DeclarationID)
	}

	private static func mockOverridesOfChildrenStep(of parent: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots?) -> MockOverridesOfChildrenStep {
		if let slots, takesMockEnteredPlaces(parent, in: slots) {
			.overrides(mockEnteredConfiguration)
		} else if parent != world.rootDeclaration, isBuiltInSendableFunction(parent, in: world), capturesOverridesLocal(parent, in: world), let property = world.property(of: parent) {
			.overrides(.read(mockOverridesLocal(
				of: parent,
				labeled: mockBoundLabel(of: parent, property: property, in: world),
				typed: mockConfigurationType(of: world.scope(of: parent).instantiable, in: world),
				isConfigured: true,
				in: world,
			)))
		} else if !world.takesRows, parent != world.rootDeclaration, world.hasExactlyOneParent(parent), world.firstParentCapturesOverridesLocal(parent) || readsOverridesOfChildCapturingLocal(parent, in: world), let property = world.property(of: parent), let parentsParent = world.parents(of: parent).first?.parent {
			// A child of a `@Sendable` function that captures its local, or a node beneath one, hands its children its own
			// field of its parent's, as the walk's copy nested in the `@Sendable` function reads it.
			.field(property.label, of: parentsParent)
		} else {
			.overrides(.passedArgument(ReservedName.mockOverridesParameterName))
		}
	}

	/// The label `declaration`, a node of a mock root's world built as `property`, is bound and overridden under, which its
	/// own override's local is named after (`mockOverridesBindingPlace(of:record:in:slots:hasConfigurationByDeclaration:)`):
	/// the name apart of a child of the root's level the mock root names apart, as its record binds it
	/// (`mockConstructionRecord`), and its label otherwise.
	static func mockBoundLabel(of declaration: DeclarationID, property: Property, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> String {
		guard world.edges(from: world.rootDeclaration).contains(declaration), !bindsUnderLabelBesideNameApart(declaration, in: world) else { return property.label }
		return world.rootLevelNames.nameApart(of: property) ?? property.label
	}

	/// The local a node of a mock root's world built as the property labeled `label` in a `@Sendable` function of its own
	/// reads its override into, a value of `type`: its configuration where `isConfigured`, and otherwise its override
	/// closure.
	static func mockOverridesLocal(of declaration: DeclarationID, labeled label: String, typed type: TypeDescription, isConfigured: Bool, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> PlaceRead {
		let name = mockOverridesLocalName(of: declaration, labeled: label, isConfigured: isConfigured, in: world)
		return PlaceRead(argumentLabel: name, label: name, property: Property(label: name, typeDescription: type), source: .binding(label: name))
	}

	/// The place that binds `record`'s override before its `@Sendable` function, where `record` is the record of a mock
	/// root's node built in one (`mockOverrideSlot(of:labeled:typed:in:hasFunction:handsOverridesToChildren:isSendable:)`),
	/// and `nil` for any other record: the field of its parent's overrides under its label, built in place.
	static func mockOverridesBindingPlace(of declaration: DeclarationID, record: PlaceRecord, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots?, hasConfigurationByDeclaration: [Bool]?) -> BuiltPlaceRecord? {
		// A function that takes the places entered is handed its configuration with them, which a body that takes none binds
		// to the local itself (`mockEnteredConfigurationLocal(of:labeled:handedBy:in:slots:)`).
		// A call of another module's public mock spelled where its place is (`InPlaceCall`) reads its override as its call's
		// record does.
		var builtRecord: BuiltPlaceRecord?
		if case let .built(built) = record {
			builtRecord = built
		}
		if case let .alias(alias) = record {
			builtRecord = alias.call?.record
		}
		guard world.isMockWorld, let built = builtRecord, built.isSendable || isWrapperSentToActor(declaration, in: world), hasConfigurationByDeclaration?[Int(declaration)] ?? true, !(slots.map { takesMockEnteredPlaces(declaration, in: $0) } ?? false) else { return nil }
		// A node beneath a `@Sendable` function that captures its local reads its field of that local, and binds none of its own.
		// A wrapper an actor is sent binds a local of its own in every parent's body, inside the function or outside it
		// (`mockPlaceReadingFirstParentsIsLeftOut`); only a world that takes rows refuses one with several parents
		// (`mockSendableRefusals(of:in:filledCalls:)`).
		guard isWrapperSentToActor(declaration, in: world) || !readsCapturedLocalAsSendableNode(declaration, in: world, slots: slots) else { return nil }
		// A call through which a public mock root passes a place up has no override (`publicMockCallInputs`).
		guard !publicMockRootPassesPlaceUp(through: declaration, in: world) else { return nil }
		let instantiable = world.scope(of: declaration).instantiable
		let isConfigured = isConfigured(declaration, in: world)
		let usesHandWrittenMock = world.construction(of: declaration) == .handWrittenMock && instantiable.mockInitializer != nil
		// A call of another module's public mock reads the closure that builds the called type (`NodeRecords+PublicMockCall.swift`).
		let type = publicMockCallSendableOverrideType(of: declaration, in: world)
			?? mockOverrideType(of: built, usesHandWrittenMock: usesHandWrittenMock, isConfigured: isConfigured, isSendable: built.isSendable, instantiable: instantiable)
		let local = mockOverridesLocal(of: declaration, labeled: built.property.label, typed: type, isConfigured: isConfigured, in: world)
		return mockOverridesBinding(of: local, to: mockConfigurationField(named: built.property.label))
	}

	/// The place that binds `local`, a local a mock's `@Sendable` function reads its override of, to `value`, built in
	/// place in the body that reads `value`.
	static func mockOverridesBinding(of local: PlaceRead, to value: ValuePath) -> BuiltPlaceRecord {
		let type = local.property.typeDescription
		var binding = BuiltPlaceRecord(
			property: local.property,
			isErased: false,
			concreteType: type,
			isExtension: false,
			target: .initializer(type),
			arguments: [],
			forwardedProperties: [],
			cycleParameters: [],
			callCycleArguments: [],
			functionName: local.label,
			isSendable: false,
			typesDeclaredEscaping: [],
			lineEnd: "",
			hasFunction: false,
			children: [],
			node: PlanNode(),
		)
		binding.constructionValue = ConstructionValue(value: value, resultWrapper: nil)
		return binding
	}

	/// Whether a node of a mock root's world has a configuration, as its record's override type says
	/// (`mockConstructionRecord(of:variant:in:unavailableProperties:lazilyInstantiatedInstanceProperties:receivesBoundAgain:wrapperArgumentNames:typesDeclaredEscaping:children:)`):
	/// whether it builds a child with an override of its own (`buildsMockChildWithOverride(_:in:)`), or passes its
	/// construction a field of its configuration (`mockConfigurationFieldArguments(of:in:)`). A node whose children are
	/// all renames has none, so the local its override is bound to is named as a closure's.
	static func isConfigured(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		// A call of another module's public mock is configured where it takes the called mock's own overrides, and reads an
		// override closure otherwise (`publicMockCallOverrideType`): the nodes its fills build read no override. One a
		// `@Sendable` function builds reads its configuration through an override closure, as its field's type says.
		if world.construction(of: declaration) == .publicMockCall, let call = world.scope(of: declaration).publicMockCall {
			call.takesOverrides && !isBuiltInSendableFunction(declaration, in: world)
		} else {
			buildsMockChildWithOverride(declaration, in: world) || !mockConfigurationFieldArguments(of: declaration, in: world).isEmpty
		}
	}

	/// The type of the configuration of a node of `instantiable`'s type.
	static func mockConfigurationType(of instantiable: Instantiable) -> TypeDescription {
		.nested(name: ScopeGenerator.mockConfigurationStructName, parentType: instantiable.concreteInstantiable, generics: [])
	}

	/// The type of the configuration of a node of `instantiable`'s type in `world`: a public mock's module-level
	/// configuration where the world is a public mock root's and configures the type (`PublicMockRootNames`), and the
	/// type's own `SafeDIMockConfiguration` otherwise.
	static func mockConfigurationType(of instantiable: Instantiable, in world: some NodeRecordVariantFacts) -> TypeDescription {
		world.mockRootNames.publicMock?.configurationType(of: instantiable.concreteInstantiable) ?? mockConfigurationType(of: instantiable)
	}

	private static func mockOverridesLocalName(ofNodeLabeled label: String, isConfigured: Bool) -> String {
		"\(ScopeGenerator.functionName(toBuildPropertyNamed: label))__\(isConfigured ? "overrides" : ReservedName.configurationBuilderPropertyName)".spelledAsJoinedIdentifier
	}

	/// The name of the local the override of `declaration`, a node labeled `label`, is read into, named apart from every
	/// node's label and function (`freshName(_:apartFrom:)`), so it shadows none of them and none shadows it, and from
	/// the local of every node that captures its own (`capturedOverridesLocalNames(in:taken:)`): a body that binds the
	/// node's local is built inside such a node's function, or beneath it, where a body reads its configuration from that
	/// local, which a local of one name would hide (a `t1Builder` built in the function of the root's `t1Builder`, or a
	/// `t3Builder` built beneath a plain `t4` that the function of the root's `t3Builder` builds). A world that takes rows
	/// refuses a node whose local's name a node takes (`mockSendableRefusals(of:in:filledCalls:)`), so its locals keep
	/// their names.
	private static func mockOverridesLocalName(of declaration: DeclarationID, labeled label: String, isConfigured: Bool, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> String {
		let name = mockOverridesLocalName(ofNodeLabeled: label, isConfigured: isConfigured)
		guard !world.takesRows else { return name }
		let taken = (world as? TypeFactsGraph)?.takenNodeNames ?? takenNames(in: world)
		let fresh = freshName(name, apartFrom: taken)
		// A node that captures its own local is the root's child alone, and the root's body binds its local beside those of
		// the root's other children, none of which a body of the root reads its configuration from.
		guard !(isBuiltInSendableFunction(declaration, in: world) && capturesOverridesLocal(declaration, in: world)) else { return fresh }
		let capturedLocalNames = (world as? TypeFactsGraph)?.capturedOverridesLocalNames ?? capturedOverridesLocalNames(in: world, taken: taken)
		var apart = fresh
		while capturedLocalNames.contains(apart) {
			apart = freshName(apart + "_", apartFrom: taken)
		}
		return apart
	}

	/// The locals of the root's children that capture their own (`capturesOverridesLocal(_:in:)`), each named apart from
	/// `taken`, the labels and functions of every node: read in each body inside such a child's function, or beneath it,
	/// so every other node's local is named apart from them all (`mockOverridesLocalName(of:labeled:isConfigured:in:)`).
	/// Linear in the root's children: each is the root's child by construction, so its bound label is read without asking
	/// that again, or whether another parent builds it (`mockBoundLabel(of:property:in:)`).
	static func capturedOverridesLocalNames(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, taken: Set<String>) -> Set<String> {
		var names = Set<String>()
		let children = world.edges(from: world.rootDeclaration)
		GenerationWork.record(children.count, by: .findingCapturedOverridesLocals)
		for child in children where isBuiltInSendableFunction(child, in: world) && capturesOverridesLocal(child, in: world) {
			if let property = world.property(of: child) {
				// A child that captures its local has the root alone for a parent (`capturesOverridesLocal(_:in:)`), so it binds
				// under no label beside its name apart (`bindsUnderLabelBesideNameApart(_:in:)`).
				names.insert(freshName(mockOverridesLocalName(ofNodeLabeled: world.rootLevelNames.nameApart(of: property) ?? property.label, isConfigured: isConfigured(child, in: world)), apartFrom: taken))
			}
		}
		return names
	}

	/// Whether a node of a mock root's world is built in a `@Sendable` function of its own.
	static func isBuiltInSendableFunction(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> Bool {
		switch world.kind(of: declaration) {
		case .sendableInstantiator, .sendableErasedInstantiator, .sendableLazy:
			true
		case .constant, .instantiator, .erasedInstantiator, .lazy, .alias, .hole:
			false
		}
	}

	/// Whether a node of a mock root's world is a wrapper an actor's initializer is sent: an `Instantiator`, erased or
	/// not, or a `LazilyInstantiated`, built by an actor the mock builds with its initializer. The wrapper's closure would
	/// capture the overrides the actor's function was handed, which are not `Sendable`, so its override is read into a
	/// local before it, as a `@Sendable` function's is, and as the walk writes it (`isInsideActorArgument` in
	/// `MockLowering+Walk.swift`).
	static func isWrapperSentToActor(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		switch world.kind(of: declaration) {
		case .instantiator, .erasedInstantiator, .lazy:
			world.isSentToActor(declaration)
		case .constant, .sendableInstantiator, .sendableErasedInstantiator, .sendableLazy, .alias, .hole:
			false
		}
	}

	/// Whether a node of a mock root's world, or its root, is an actor the mock builds with its initializer, which is
	/// sent each of its arguments.
	static func isActorBuiltWithInitializer(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		isActorBuiltWithInitializer(world.scope(of: declaration).instantiable, builtBy: world.construction(of: declaration))
	}

	/// Whether a node of `instantiable` built by `construction` is an actor the mock builds with its initializer, as
	/// `isActorBuiltWithInitializer(_:in:)` finds it.
	static func isActorBuiltWithInitializer(_ instantiable: Instantiable, builtBy construction: TypeFactsConstruction) -> Bool {
		instantiable.declarationType == .actorType && !(construction == .handWrittenMock && instantiable.mockInitializer != nil)
	}
}
