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

/// A public mock's node built for an actor's argument. An actor's initializer is sent each of its arguments, so a value
/// built from the mock's overrides, which are not `Sendable`, could not be sent. As the walk writes it
/// (`isInsideActorArgument` in `MockLowering+Walk.swift`), the first node beneath the actor built in a function of its
/// own starts an extraction (`ScopeGenerator.SendableOverrideExtractor`): its parent's body reads every override the
/// node's tree reads, each a `@Sendable` closure, into a local before the node's function, and every function of the
/// tree reads those locals instead of a configuration. A public mock's `SafeDIOverrides` is never `Sendable`, so each
/// field is read into a local of its own, named after the function that starts the extraction and the field's path:
/// `<function>__<path>_<field>`, the path the labels from the root to the node, joined with underscores; the starting
/// node's own builder is `<function>__safeDIBuilder`.
///
/// Each parent's body that builds the starting node binds the locals before it, and each function of the tree is handed
/// the locals it reads, under their own names, as parameters typed as the configuration holds them, so a node another
/// parent builds too shares its one function: each parent hands it the locals of its own configuration.
extension NodeRecords {
	/// Whether `declaration`, a node of a public mock's world, is built for an actor's argument: a parent of it is an
	/// actor the mock builds with its initializer, or its first parent is a node so built that is no wrapper, whose
	/// children are what the argument is built from. Asked up the node's first parents. A node another parent builds too
	/// is one: its one function reads the locals its extraction binds in each parent's body, which the actor can be sent.
	static func isBuiltForPublicMockActorArgument(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		// Every accepted cycle holds a deferred hop, which is no constant, so the walk up the first parents ends.
		var node = declaration
		while true {
			let parents = world.parents(of: node)
			if parents.contains(where: { isActorBuiltWithInitializer($0.parent, in: world) }) {
				return true
			}
			guard let firstParent = parents.first?.parent, firstParent != world.rootDeclaration, world.kind(of: firstParent) == .constant else { return false }
			node = firstParent
		}
	}

	/// Whether `declaration`, a node of a public mock's world built for an actor's argument, is built in a function of its
	/// own: it builds a child, is a wrapper, or reads a field of its configuration.
	static func publicMockActorNodeHasFunction(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		!world.edges(from: declaration).isEmpty || world.kind(of: declaration) != .constant || !mockConfigurationFieldArguments(of: declaration, in: world).isEmpty
	}

	/// The node that starts the extraction `declaration`'s overrides are read in, `declaration` itself included, or `nil`
	/// where it is read in none: the topmost node above it built for an actor's argument whose parent is not, where that
	/// node has a function of its own; but the start of the `@Sendable` function's extraction it is built in, where it is
	/// built in one (`publicMockSendableExtractionStart(of:in:)`).
	///
	/// A whole world answers every declaration once ahead of its walk (`publicMockActorExtractionStartAnswers(in:)`), which
	/// this reads where it has; the walk up the parents below answers a world asked before that.
	static func publicMockActorExtractionStart(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> DeclarationID? {
		if let answers = (world as? TypeFactsGraph)?.publicMockActorExtractionStartAnswers {
			return answers[Int(declaration)]
		}
		guard world.mockRootNames.publicMock != nil, declaration != world.rootDeclaration else { return nil }
		guard isBuiltForPublicMockActorArgument(declaration, in: world) else {
			// A `@Sendable` function built for an actor's argument is inside the actor's extraction, and so is every node
			// beneath it that reads its overrides in that function's extraction.
			guard let sendableStart = publicMockSendableExtractionStart(of: declaration, in: world), sendableStart != declaration, isBuiltForPublicMockActorArgument(sendableStart, in: world) else {
				return publicMockSendableExtractionStart(of: declaration, in: world)
			}
			return publicMockActorExtractionStart(of: sendableStart, in: world)
		}
		// An actor a `@Sendable` function builds is inside that function's extraction, which binds the locals of every node
		// beneath it, so its argument's nodes read those rather than start one of their own in a body with no overrides. A
		// `@Sendable` function built for the actor's argument, from `declaration` up to `start`, is inside the actor's
		// extraction instead. The walk up to `start` notes whether it meets that function, so it costs one comparison a step.
		let sendableStart = publicMockSendableExtractionStart(of: declaration, in: world)
		var start = declaration
		var sendableStartIsBuiltForArgument = sendableStart == start
		while let parent = world.parents(of: start).first?.parent, parent != world.rootDeclaration, isBuiltForPublicMockActorArgument(parent, in: world) {
			start = parent
			sendableStartIsBuiltForArgument = sendableStartIsBuiltForArgument || sendableStart == start
		}
		if let sendableStart, !sendableStartIsBuiltForArgument {
			return sendableStart
		}
		// A node of several parents, one of them built in a `@Sendable` function's extraction, starts none of its own: that
		// parent's body reads the extraction's locals and holds no configuration to bind the node's from, so each parent
		// hands the node's one function the locals of its own path (`isBuiltAlongEachParentsPath(_:in:besideRoot:)`).
		let isBuiltInSendableExtractionBesideOtherParent = start == declaration && !world.hasExactlyOneParent(start) && world.parents(of: start).contains(where: { $0.parent != world.rootDeclaration && publicMockSendableExtractionStart(of: $0.parent, in: world) != nil })
		return !isBuiltInSendableExtractionBesideOtherParent && publicMockActorNodeHasFunction(start, in: world) ? start : nil
	}

	/// `publicMockActorExtractionStart(of:in:)` for every declaration of `world`, by declaration, found in time linear in the
	/// world's declarations and parent edges: each of the walks up the parents that function takes, which a node asked of
	/// each parent of a node of several parents would take again, is answered once for each declaration and read by every
	/// declaration beneath it (`GenerationWork.Step.answeringPublicMockActorExtractionStarts`).
	static func publicMockActorExtractionStartAnswers(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> [DeclarationID?] {
		var answers = PublicMockActorExtractionStartAnswers(declarationCount: world.declarationCount)
		let starts = (0..<Int32(world.declarationCount)).map { answers.start(of: $0, in: world) }
		GenerationWork.record(answers.steps, by: .answeringPublicMockActorExtractionStarts)
		return starts
	}

	/// The node that starts the extraction a `@Sendable` function of a public mock's world reads `declaration`'s overrides
	/// in, `declaration` itself included, or `nil` where none does: the outermost `@Sendable` node on its one path up from
	/// it, where that node builds a child. As the walk writes it (`startsForSendableFunction` in `MockLowering+Walk.swift`),
	/// the outermost `@Sendable` function starts an extraction, and a public mock's `SafeDIOverrides` is never `Sendable`, so
	/// every function beneath it reads a local of each override its node reads, named and bound as an actor's argument's are.
	/// A `@Sendable` node that builds no child reads the locals of its own configuration
	/// (`publicMockSendableLocals(of:labeled:in:)`), named alike.
	private static func publicMockSendableExtractionStart(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> DeclarationID? {
		var start: DeclarationID?
		var node = declaration
		// A path that meets a declaration again is on a cycle, whose nodes have no one path to name their locals by.
		var visited = Set<DeclarationID>()
		while node != world.rootDeclaration {
			guard visited.insert(node).inserted, world.hasExactlyOneParent(node), let parent = world.parents(of: node).first?.parent else { return nil }
			// A call of another module's public mock reads its own override, which has no configuration's fields: it starts no
			// extraction, though it reads its override from one an enclosing node starts, and its fills and what they build
			// read none.
			let isCall = world.construction(of: node) == .publicMockCall
			guard !isCall || node == declaration else { return nil }
			if isBuiltInSendableFunction(node, in: world), !isCall {
				start = node
			}
			node = parent
		}
		guard let start, !world.edges(from: start).isEmpty else { return nil }
		return start
	}

	/// Whether `declaration`, a node of an internal mock's world, starts an extraction of its own: its construction passes a
	/// field of its configuration to a `@Sendable` `@autoclosure`, which would capture the overrides a read of the field
	/// names, so, as the walk writes it (`constructionPassesConfigurationReadToSendableAutoclosure` in
	/// `MockLowering+Defaults.swift`), its parent's body reads the node's builder and each field its construction takes
	/// into a local before the node's function, which reads those locals, named as an extraction for an actor's argument
	/// names them (`publicMockActorLocals(of:startedBy:in:)`), as each node beneath it does. Made for a configured constant with
	/// one parent, outside a `@Sendable` function and an actor's argument, whose extraction of its own configuration the
	/// walk starts there instead; any other such node keeps the walk (`passesSendableAutoclosureNoRecordMakes(_:given:)`),
	/// and so does a world where such a node cannot read its locals (`checkSendableAutoclosureExtractions(in:slots:)`).
	/// Never in a row of the mock worlds' shared graph, which has no root (`TypeFactsGraph.noRoot`): the walk names each
	/// local by the path from its mock root, which two worlds sharing the row reach by different paths, so such a row
	/// stays in each world's own layout. Never at a call of another module's public mock, whose overrides are the called
	/// mock's `SafeDIOverrides`, which hold no builder and no field of its construction: the call passes them whole.
	static func startsSendableAutoclosureExtraction(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		guard world.isMockWorld,
		      world.rootDeclaration != TypeFactsGraph.noRoot,
		      world.mockRootNames.publicMock == nil,
		      declaration != world.rootDeclaration,
		      startsExtractionAsKind(world.kind(of: declaration)),
		      world.construction(of: declaration) != .publicMockCall,
		      world.hasExactlyOneParent(declaration),
		      isOverriddenByConfiguration(declaration, in: world),
		      !isBuiltInSendableFunction(declaration, in: world),
		      !isBuiltForPublicMockActorArgument(declaration, in: world),
		      configurationFieldArguments(of: declaration, in: world).contains(where: { MockLowering.isSendableAutoclosure($0.argument.typeDescription) })
		else { return false }
		return true
	}

	/// The default-valued arguments of `declaration`'s construction that it reads from a configuration: every field of its
	/// configuration, but where the node, of a type with a hand-written mock, is built with `init` on a cycle beside a node
	/// the hand-written mock builds, only those the hand-written mock declares too
	/// (`mockFieldArgumentsReadAfresh(of:among:in:)`): the node finds its place among those entered above it, which hold
	/// its type's configuration, the hand-written mock's. The rest the construction leaves to its own default.
	private static func configurationFieldArguments(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> [(position: Int, argument: Initializer.Argument)] {
		let fieldArguments = mockConfigurationFieldArguments(of: declaration, in: world)
		guard readsHandWrittenMocksConfigurationOnCycle(declaration, in: world) else { return fieldArguments }
		return mockFieldArgumentsReadAfresh(of: declaration, among: fieldArguments, in: world)
	}

	/// Whether `declaration`, of a type with a hand-written mock, is built with `init` on a cycle of a world where a node of
	/// its type is built with the hand-written mock. Asked only of such a node with a `@Sendable` `@autoclosure` field.
	private static func readsHandWrittenMocksConfigurationOnCycle(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		let instantiable = world.scope(of: declaration).instantiable
		guard world.isOnCycle(declaration), world.construction(of: declaration) != .handWrittenMock, instantiable.mockInitializer != nil else { return false }
		let concreteType = instantiable.concreteInstantiable
		return (1..<Int32(world.declarationCount)).contains { other in
			world.construction(of: other) == .handWrittenMock && world.scope(of: other).instantiable.concreteInstantiable == concreteType
		}
	}

	/// Whether the construction of `declaration`, a type with a hand-written mock built with `init` on a cycle beside a
	/// node its hand-written mock builds (`readsHandWrittenMocksConfigurationOnCycle(_:in:)`), leaves each of its `@Sendable` `@autoclosure` arguments to its own default: it reads
	/// none of them from a configuration (`configurationFieldArguments(of:in:)`), so the construction passes none, as the
	/// walk does, and nothing is extracted for them.
	static func leavesSendableAutoclosuresToTheirDefaults(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		guard readsHandWrittenMocksConfigurationOnCycle(declaration, in: world) else { return false }
		return !configurationFieldArguments(of: declaration, in: world).contains(where: { MockLowering.isSendableAutoclosure($0.argument.typeDescription) })
	}

	/// Whether `declaration`, a configured constant or wrapper whose function is not `@Sendable`, of an internal mock's world
	/// with more than one parent, is handed each
	/// field of its configuration that its construction passes to a `@Sendable` `@autoclosure` as an argument of its own
	/// function, which each call reads of the overrides it hands: the autoclosure then captures the function's parameter, a
	/// `@Sendable` closure, never the overrides, which are not `Sendable`. The walk reads those fields into locals named by
	/// each path instead, before a function of its own in each parent; the value is the same, read once where the node is
	/// built. A node with one parent starts an extraction (`startsSendableAutoclosureExtraction(_:in:)`); one built in a
	/// `@Sendable` function, for an actor's argument, or at a call of another module's public mock keeps the walk. Never in
	/// a row of the mock worlds' shared graph, which has no root, so that each parameter is named apart from the names of
	/// a world built whole, found once per world (`TypeFactsGraph.takenNodeNames`, which `readsOverridesIntoLocal(in:)` asks for).
	static func handsSendableAutoclosureFieldsToItsFunction(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		guard world.isMockWorld,
		      world.rootDeclaration != TypeFactsGraph.noRoot,
		      world.mockRootNames.publicMock == nil,
		      declaration != world.rootDeclaration,
		      startsExtractionAsKind(world.kind(of: declaration)),
		      world.construction(of: declaration) != .publicMockCall,
		      !world.hasExactlyOneParent(declaration),
		      isOverriddenByConfiguration(declaration, in: world),
		      !isBuiltInSendableFunction(declaration, in: world),
		      !isBuiltForPublicMockActorArgument(declaration, in: world)
		else { return false }
		return mockConfigurationFieldArguments(of: declaration, in: world).contains(where: { MockLowering.isSendableAutoclosure($0.argument.typeDescription) })
	}

	/// Whether `declaration`'s function is handed each field its construction passes to a `@Sendable` `@autoclosure` as an
	/// argument where it reads no local of an extraction (`checkSendableAutoclosureExtractions(in:slots:)`): a node with more
	/// than one parent (`handsSendableAutoclosureFieldsToItsFunction(_:in:)`), or one that would start an extraction but
	/// whose function or whose parent's takes the places a cycle enters.
	static func takesSendableAutoclosureFieldsAsArguments(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		handsSendableAutoclosureFieldsToItsFunction(declaration, in: world) || startsSendableAutoclosureExtraction(declaration, in: world)
	}

	/// The parameters of the function of `declaration`, a node `takesSendableAutoclosureFieldsAsArguments(_:in:)` holds:
	/// one for each field its construction passes to a `@Sendable` `@autoclosure`, at that argument's position, each named
	/// as the walk names its local of the field, apart from every node's label and function, and each call's argument,
	/// read of `configuration`, the overrides that call hands. Empty for any other node, and for one reached only beneath an
	/// edge the configurations leave out (`hasConfiguration` false): its construction reads no field of a configuration
	/// handed to it (`mockConstructionRecord`'s `fieldArgumentsPassed`), so a call that read one would make a configuration,
	/// evaluating its defaults, at each build, where the walk makes none.
	static func sendableAutoclosureFieldArguments(of declaration: DeclarationID, readOf configuration: ValuePath, hasConfiguration: Bool, staysOutsideSendableFunctions: Bool, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> [(position: Int, argument: PassedArgument)] {
		guard hasConfiguration, takesSendableAutoclosureFieldsAsArguments(declaration, in: world), let label = world.property(of: declaration)?.label else { return [] }
		let takenNames = (world as? TypeFactsGraph)?.takenNodeNames ?? takenNames(in: world)
		// A configuration chosen by whether the place is entered left out is spelled whole before its member is read.
		let configuration: ValuePath = if case .spliced = configuration {
			.spliced([.text("("), .value(configuration), .text(")")])
		} else {
			configuration
		}
		return mockConfigurationFieldArguments(of: declaration, in: world).compactMap { position, argument in
			guard MockLowering.isSendableAutoclosure(argument.typeDescription) else { return nil }
			let declared = argument.typeDescription.strippingEscaping
			return (position, PassedArgument(
				parameterName: freshName("\(ScopeGenerator.functionName(toBuildPropertyNamed: label))__\(argument.label)".spelledAsJoinedIdentifier, apartFrom: takenNames),
				type: MockLowering.closureTaken(forAutoclosureReturning: declared.autoclosureValueType ?? declared, isSendable: true),
				value: .member(argument.label, of: configuration),
				staysOutsideSendableFunctions: staysOutsideSendableFunctions,
			))
		}
	}

	/// Whether `declaration`, a node of an internal mock's world built for the argument of an actor the mock builds with its
	/// initializer (`FilledCallRecordsMemo.isBuiltForActorArgument(_:in:)`), reads a configuration of the `Sendable` form, as
	/// a type built beneath an actor does (`TypeFactsSendableConfigurations`): its function is handed that configuration,
	/// which a `@Sendable` `@autoclosure` of a field read of it may capture, as the walk's read of the field of the local it
	/// binds the actor's overrides into does. A node of that form beneath a `Sendable` wrapper rather than an actor is built
	/// in a `@Sendable` function whose parent reads the fields into locals the function does not read, so it keeps the walk.
	/// A public mock's node is built by its type's construction function (`isBuiltByPublicConstructionFunction(_:in:)`).
	static func readsSendableFormOfItsConfiguration(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, filledCalls: inout FilledCallRecordsMemo) -> Bool {
		world.isMockWorld
			&& world.mockRootNames.publicMock == nil
			&& world.construction(of: declaration) != .publicMockCall
			&& world.mockRootNames.sendableConfigurationTypeNames.contains(world.scope(of: declaration).instantiable.concreteInstantiable.asSource)
			&& filledCalls.isBuiltForActorArgument(declaration, in: world)
	}

	/// Whether a public mock builds `declaration`'s node with its type's construction function, which takes each field of
	/// the type's configuration and evaluates a `@Sendable` `@autoclosure` one where it builds the type, as the walk passes it
	/// (`constructionPassesConfigurationReadToSendableAutoclosure` in `MockLowering+Defaults.swift`): every configured node of
	/// a public mock's world but a call of another module's public mock (`mockConstructionRecord`'s `publicMockConstruction`).
	static func isBuiltByPublicConstructionFunction(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		world.isMockWorld
			&& world.mockRootNames.publicMock != nil
			&& world.construction(of: declaration) != .publicMockCall
			&& isOverriddenByConfiguration(declaration, in: world)
	}

	/// Whether a node of `kind` can start an extraction for a `@Sendable` `@autoclosure` (`startsSendableAutoclosureExtraction(_:in:)`):
	/// a constant, or a wrapper whose function is not `@Sendable`, around which the walk starts it as it does before a
	/// constant's function. A `Sendable` wrapper's function is `@Sendable`, which starts an extraction of its own.
	private static func startsExtractionAsKind(_ kind: TypeFactsKind) -> Bool {
		switch kind {
		case .constant, .instantiator, .erasedInstantiator, .lazy:
			true
		case .sendableInstantiator, .sendableErasedInstantiator, .sendableLazy, .alias, .hole:
			false
		}
	}

	/// Throws `mockDefaultValuedParameter` where a node that starts an extraction of its own
	/// (`startsSendableAutoclosureExtraction(_:in:)`) cannot read its locals as the walk writes them: where two locals share
	/// a name. One whose function or whose parent's takes the places entered starts none, and is handed its fields as
	/// arguments (`takesSendableAutoclosureFieldsAsArguments(_:in:)`), and so is one beneath which a node cannot read the
	/// extraction's locals – one with another parent, of another kind, at a call of another module's public mock, or built in
	/// a `@Sendable` function – or beneath which another start is handed its fields so: the autoclosure then captures the
	/// function's parameter, and each node beneath is handed its overrides, with the same values. Each local is named apart
	/// from every node's label and function (`publicMockActorLocals(of:startedBy:in:)`). Once per world: one pass over its
	/// declarations, each node beneath a start visited once, and the locals of each start that keeps its extraction. Returns,
	/// by declaration, the node that starts the extraction whose locals it reads: itself where it starts one beneath no
	/// other, else the outermost such node above it along its one parent; `nil` where no node starts one.
	static func checkSendableAutoclosureExtractions(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots?) throws(NodeRecordRefusal) -> [DeclarationID?]? {
		guard world.isMockWorld, world.mockRootNames.publicMock == nil else { return nil }
		// A node whose function or whose parent's takes the places entered in place of its overrides (`takesMockEnteredPlaces(_:in:)`),
		// which no local is read from, is handed its fields as its function's arguments instead
		// (`takesSendableAutoclosureFieldsAsArguments(_:in:)`). Nor does a node reached only beneath an edge the
		// configurations leave out, which has no configuration to read a field of (`MockEnteredSlots.hasConfigurationByDeclaration`):
		// the walk builds it with no override, and its parent's body, handed no overrides, binds no local.
		let starts = (1..<Int32(world.declarationCount)).filter { declaration in
			startsSendableAutoclosureExtraction(declaration, in: world) && !(slots.map { slots in !slots.hasConfigurationByDeclaration[Int(declaration)] || takesMockEnteredPlaces(declaration, in: slots) || world.parents(of: declaration).contains(where: { takesMockEnteredPlaces($0.parent, in: slots) }) } ?? false)
		}
		guard !starts.isEmpty else { return nil }
		var startByDeclaration = [DeclarationID?](repeating: nil, count: world.declarationCount)
		for start in starts {
			startByDeclaration[Int(start)] = start
		}
		// Each node beneath the starting node reads its locals too, so each has the one path the walk names them by, and none
		// is built in a `@Sendable` function, whose own locals the walk reads otherwise, nor held in a wrapper, whose
		// extraction the walk orders otherwise. A start beneath another is visited by its own pass, which claims the nodes
		// beneath it, and then reads the outermost start's locals, as each node it claimed does. A start beneath which a node cannot, or beneath which another start
		// keeps no extraction, keeps none either: each start has one parent, so the starts beneath one another form a forest,
		// and one beneath another comes after it in no fixed order, so whether each keeps its extraction is settled from the
		// leaves of that forest up, once all are visited.
		var keepsExtraction = [Bool](repeating: true, count: world.declarationCount)
		var startsBeneath = [DeclarationID: [DeclarationID]]()
		for start in starts {
			var beneath = world.edges(from: start)
			while let node = beneath.popLast() {
				GenerationWork.record(1, by: .findingSendableAutoclosureExtractionNodes)
				guard world.kind(of: node) == .constant, world.construction(of: node) != .publicMockCall, world.hasExactlyOneParent(node), !isBuiltInSendableFunction(node, in: world) else {
					keepsExtraction[Int(start)] = false
					continue
				}
				if startByDeclaration[Int(node)] == nil {
					startByDeclaration[Int(node)] = start
					beneath.append(contentsOf: world.edges(from: node))
				} else if startByDeclaration[Int(node)] == node {
					startsBeneath[start, default: []].append(node)
				}
			}
		}
		var isSettled = [Bool](repeating: false, count: world.declarationCount)
		func settlesExtraction(of start: DeclarationID) -> Bool {
			if !isSettled[Int(start)] {
				isSettled[Int(start)] = true
				for inner in startsBeneath[start] ?? [] where !settlesExtraction(of: inner) {
					keepsExtraction[Int(start)] = false
				}
			}
			return keepsExtraction[Int(start)]
		}
		for start in starts {
			_ = settlesExtraction(of: start)
		}
		for declaration in 1..<world.declarationCount where startByDeclaration[declaration].map({ !keepsExtraction[Int($0)] }) ?? false {
			startByDeclaration[declaration] = nil
		}
		// The outer start's extraction binds a local for every node beneath it, a start beneath it and the nodes beneath that
		// one included (`publicMockActorExtractionLocals(startedBy:in:slots:callsNothingConfigures:)`), along the path from the
		// root, as the walk names them. A start beneath another, whose parent's body is handed no overrides, reads those
		// locals, and so does each node beneath it: it binds none of its own.
		var outerStartByStart = [DeclarationID: DeclarationID]()
		for start in starts where keepsExtraction[Int(start)] {
			for inner in startsBeneath[start] ?? [] {
				outerStartByStart[inner] = start
			}
		}
		func outermostStart(of start: DeclarationID) -> DeclarationID {
			guard let outer = outerStartByStart[start] else { return start }
			let outermost = outermostStart(of: outer)
			outerStartByStart[start] = outermost
			return outermost
		}
		if !outerStartByStart.isEmpty {
			for declaration in 1..<world.declarationCount {
				if let start = startByDeclaration[declaration] {
					startByDeclaration[declaration] = outermostStart(of: start)
				}
			}
		}
		var namesTaken = Set<String>()
		for start in starts where keepsExtraction[Int(start)] && outerStartByStart[start] == nil {
			for local in publicMockActorExtractionLocals(startedBy: start, in: world, slots: slots) {
				guard namesTaken.insert(local.local.label).inserted else { throw .mockDefaultValuedParameter }
			}
		}
		return startByDeclaration
	}

	/// A local an extraction binds: the read, and the value its binding reads of the starting node's field of its
	/// parent's overrides.
	struct PublicMockActorLocal {
		let local: PlaceRead
		let value: ValuePath
	}

	/// The path that names the locals the extraction `start` starts binds for `declaration`, the configuration of
	/// `declaration` those locals read members of, and a function that makes a local of the extraction named after a
	/// suffix, apart from every node's label and function. `labelsBeneathStart` as `publicMockActorLocals(of:startedBy:labelsBeneathStart:in:)` takes it.
	private static func publicMockExtractionPath(of declaration: DeclarationID, startedBy start: DeclarationID, labelsBeneathStart givenLabelsBeneathStart: [String]?, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> (path: String, configurationValue: ValuePath, local: (_ suffix: String, _ type: TypeDescription, _ value: ValuePath) -> PublicMockActorLocal)? {
		// A child of the mock root's level the mock names apart is built in a function named after that name, and the root's
		// overrides hold its field under it (`mockBoundLabel(of:property:in:)`), so the path names it so too.
		guard let startProperty = world.property(of: start) else { return nil }
		let startLabel = mockBoundLabel(of: start, property: startProperty, in: world)
		let functionName = ScopeGenerator.functionName(toBuildPropertyNamed: startLabel)
		// The labels from the node up to the root's child spell the path; those beneath the starting node lead from its
		// configuration, the field of its parent's overrides, to the node's.
		var labels = givenLabelsBeneathStart.map { Array($0.reversed()) } ?? []
		var labelsBeneathStart = labels.count
		var node = givenLabelsBeneathStart == nil ? declaration : start
		while node != world.rootDeclaration, let nodeProperty = world.property(of: node) {
			if node == start {
				labelsBeneathStart = labels.count
			}
			labels.append(mockBoundLabel(of: node, property: nodeProperty, in: world))
			node = world.parents(of: node).first?.parent ?? world.rootDeclaration
		}
		let configuration = labels.prefix(labelsBeneathStart)
		let path = labels.reversed().joined(separator: "_")
		// A child of the root's level the mock root names apart is overridden under that name (`mockConstructionRecord`).
		let startFieldName = world.isMockWorld && world.edges(from: world.rootDeclaration).contains(start) && !bindsUnderLabelBesideNameApart(start, in: world) ? world.property(of: start).flatMap(world.rootLevelNames.nameApart(of:)) : nil
		var configurationValue = mockConfigurationField(named: startFieldName ?? startLabel)
		for label in configuration.reversed() {
			configurationValue = .member(label, of: configurationValue)
		}
		// Each local is named apart from every node's label and function, so it shadows none of them.
		let takenNames = (world as? TypeFactsGraph)?.takenNodeNames ?? takenNames(in: world)
		return (path, configurationValue, { suffix, type, value in
			let name = freshName("\(functionName)__\(suffix)".spelledAsJoinedIdentifier, apartFrom: takenNames)
			return PublicMockActorLocal(local: PlaceRead(argumentLabel: name, label: name, property: Property(label: name, typeDescription: type), source: .binding(label: name)), value: value)
		})
	}

	/// The local the extraction that `parent`, a node of a public mock's world reading the extraction's locals, is built in
	/// binds of the configuration of `declaration`, its child, which reads its configuration of the places its world's
	/// cycles enter there (`readsConfigurationOfEnteredPlaces(_:inExtractionStartedBy:in:slots:)`): `parent`'s body has no
	/// configuration to hand `declaration` with the places, or as the overrides of a function another parent that reads
	/// them calls too, so the body that binds the extraction's locals binds this one too, the field of its overrides along
	/// the path down to `declaration`, which is `Sendable` where the places must be
	/// (`mockConfigurationTypeNamesHandedWithPlacesThatMustBeSendable(in:slots:)`). `nil` where `parent` reads no
	/// extraction's locals, reads its configuration of the places itself, or `declaration` does not.
	static func publicMockEnteredConfigurationLocal(of declaration: DeclarationID, handedBy parent: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots?) -> PublicMockActorLocal? {
		guard let slots, let start = publicMockActorExtractionStart(of: parent, in: world), readsConfigurationOfEnteredPlaces(declaration, inExtractionStartedBy: start, in: world, slots: slots), !readsConfigurationOfEnteredPlaces(parent, inExtractionStartedBy: start, in: world, slots: slots), let label = world.property(of: declaration)?.label else { return nil }
		// The labels from the start's child down through `parent`, along the first parents the extraction's walk names
		// `parent`'s locals by, then `declaration`'s own.
		var labels = [label]
		var node = parent
		while node != start {
			guard let nodeLabel = world.property(of: node)?.label, let nodeParent = world.parents(of: node).first?.parent else { return nil }
			labels.append(nodeLabel)
			node = nodeParent
		}
		return publicMockEnteredConfigurationLocal(of: declaration, startedBy: start, labelsBeneathStart: labels.reversed(), in: world)
	}

	/// The local of `declaration`'s configuration that the extraction `start` starts binds
	/// (`publicMockEnteredConfigurationLocal(of:handedBy:in:slots:)`), with the labels from the start's child down to it.
	private static func publicMockEnteredConfigurationLocal(of declaration: DeclarationID, startedBy start: DeclarationID, labelsBeneathStart: [String], in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> PublicMockActorLocal? {
		guard let (path, configurationValue, local) = publicMockExtractionPath(of: declaration, startedBy: start, labelsBeneathStart: labelsBeneathStart, in: world) else { return nil }
		return local(path, mockConfigurationType(of: world.scope(of: declaration).instantiable, in: world), configurationValue)
	}

	/// Whether `declaration`, a node of a public mock's world that builds a child, off every cycle, is built by more than one
	/// parent, each a node of the extraction `start` starts (`publicMockActorExtractionStart(of:in:)`), as a `@Sendable`
	/// function that builds a type twice builds a child they share. The walk builds it in each parent's body, reading the
	/// overrides of that parent's own path, so the extraction binds what the node reads along each parent's path, and each
	/// parent's place hands its own: a configured node's configuration whole, which its one function takes as its parameter
	/// and its children read their fields of (`publicMockSharedConfigurationLocal(of:handedBy:in:slots:)`), or the closure
	/// that overrides any other node (`publicMockOverrideLocalOfNodeBuiltAgain(_:builtBy:in:slots:)`), which builds holes
	/// alone, as no override reaches a hole: each family's function builds them from the builder of its own family, and a
	/// node's one `@Sendable` function on a hole's route reads the family each parent binds before its place
	/// (`isOneSendableFunctionOfEveryPath(_:in:)`). A configured node built in a `@Sendable` function of its own, such as
	/// a `SendableLazilyInstantiated` one, keeps refusing: its one function reads its configuration from a local of its
	/// own that no body inside the extraction binds.
	static func isBuiltByEachParentInExtraction(_ declaration: DeclarationID, startedBy start: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots?) -> Bool {
		guard world.mockRootNames.publicMock != nil,
		      !readsConfigurationOfEnteredPlaces(start, slots: slots),
		      !readsConfigurationOfEnteredPlaces(declaration, slots: slots),
		      !world.hasExactlyOneParent(declaration),
		      !world.isOnCycle(declaration),
		      world.kind(of: declaration) != .hole,
		      world.scope(of: declaration).publicMockCall == nil,
		      !world.edges(from: declaration).isEmpty,
		      publicMockActorExtractionStart(of: declaration, in: world) == nil,
		      !isBuiltInExtractionOfEachParent(declaration, in: world),
		      isOverriddenByConfiguration(declaration, in: world) || world.edges(from: declaration).allSatisfy({ world.kind(of: $0) == .hole }),
		      !isBuiltInSendableFunction(declaration, in: world) || !isOverriddenByConfiguration(declaration, in: world)
		else { return false }
		return world.parents(of: declaration).allSatisfy { publicMockActorExtractionStart(of: $0.parent, in: world) == start }
	}

	/// The local of `declaration`'s configuration that the extraction `parent` is a node of binds whole along the path down
	/// through `parent`, which `parent`'s place hands the node's function, where every parent builds the node in that
	/// extraction and its configuration overrides it (`isBuiltByEachParentInExtraction(_:startedBy:in:slots:)`); `nil` for any
	/// other node.
	static func publicMockSharedConfigurationLocal(of declaration: DeclarationID, handedBy parent: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots?) -> PublicMockActorLocal? {
		guard world.mockRootNames.publicMock != nil, let start = publicMockActorExtractionStart(of: parent, in: world), isOverriddenByConfiguration(declaration, in: world), isBuiltByEachParentInExtraction(declaration, startedBy: start, in: world, slots: slots), let labels = labelsBeneathExtractionStart(start, to: declaration, builtBy: parent, in: world) else { return nil }
		return publicMockEnteredConfigurationLocal(of: declaration, startedBy: start, labelsBeneathStart: labels, in: world)
	}

	/// Whether `declaration`, a configured node of a public mock's world built in a `@Sendable` function of its own, off
	/// every cycle, has several parents that build it neither in one extraction nor along each parent's path: the root among
	/// them, beside a node of an extraction (`publicMockActorExtractionStart(of:in:)`). Each parent binds the locals the
	/// node's one function is handed, of the fields of its configuration (`publicMockSendableBindingPlaces`), which a body
	/// inside the extraction holds no overrides to read: the extraction binds the node's configuration whole along that
	/// parent's path, and the parent's body reads the fields of that local
	/// (`publicMockSendableConfigurationLocal(of:handedBy:in:)`).
	static func isReadWholeInExtractionOfParent(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		world.mockRootNames.publicMock != nil
			&& !world.hasExactlyOneParent(declaration)
			&& !world.isOnCycle(declaration)
			&& world.kind(of: declaration) != .hole
			&& world.scope(of: declaration).publicMockCall == nil
			&& isBuiltInSendableFunction(declaration, in: world)
			&& isOverriddenByConfiguration(declaration, in: world)
			&& publicMockActorExtractionStart(of: declaration, in: world) == nil
			&& !isBuiltAlongEachParentsPath(declaration, in: world)
			&& !isBuiltInExtractionOfEachParent(declaration, in: world)
	}

	/// The local of `declaration`'s configuration that the extraction `parent` is a node of binds whole along the path down
	/// through `parent`, where the node is read whole there (`isReadWholeInExtractionOfParent(_:in:)`); `nil` for any other
	/// node or parent.
	static func publicMockSendableConfigurationLocal(of declaration: DeclarationID, handedBy parent: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> PublicMockActorLocal? {
		guard parent != world.rootDeclaration, let start = publicMockActorExtractionStart(of: parent, in: world), isReadWholeInExtractionOfParent(declaration, in: world), let labels = labelsBeneathExtractionStart(start, to: declaration, builtBy: parent, in: world) else { return nil }
		return publicMockEnteredConfigurationLocal(of: declaration, startedBy: start, labelsBeneathStart: labels, in: world)
	}

	/// The locals of `declaration`, a node of the extraction `start` starts, that its construction reads: its builder,
	/// then each field its construction takes, in order.
	/// `labelsBeneathStart`, where given, are the labels from the starting node's child down to `declaration`, which name a
	/// node reached from the start along a path its first parents do not take: a node the start's function builds again.
	static func publicMockActorLocals(of declaration: DeclarationID, startedBy start: DeclarationID, labelsBeneathStart givenLabelsBeneathStart: [String]? = nil, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> (builder: PublicMockActorLocal, fields: [PublicMockActorLocal])? {
		// Every node but the root is built as a property.
		guard isChildWithOverride(kind: world.kind(of: declaration), scope: world.scope(of: declaration)), let property = world.property(of: declaration), let (path, configurationValue, local) = publicMockExtractionPath(of: declaration, startedBy: start, labelsBeneathStart: givenLabelsBeneathStart, in: world) else { return nil }
		let builderName = ReservedName.configurationBuilderPropertyName
		// A call of another module's public mock reads its member of its parent's configuration whole into one local, named as
		// a builder is, in the form that configuration holds it (`callReadsOverridesOfSendableForm(_:in:)`), as the walk's does.
		// A call through which the root passes a place up has no member (`isCallNothingConfigures(_:in:)`), so no local.
		if world.scope(of: declaration).publicMockCall != nil {
			guard !publicMockRootPassesPlaceUp(through: declaration, in: world), let member = mockPublicMockCallChildField(of: declaration, in: world) else { return nil }
			let typeSource = callReadsOverridesOfSendableForm(declaration, in: world) == true ? member.sendableForm?.typeSource ?? member.typeSource : member.typeSource
			return (local("\(path)_\(builderName)", .unknown(text: typeSource), configurationValue), [])
		}
		let isConfigured = isOverriddenByConfiguration(declaration, in: world)
		// The builder of a node's configuration, or the closure that overrides it, each `@Sendable`, as a configuration built
		// for an actor's argument holds it (`publicMockChildMembers(of:requiresSendable:childrenAreBuiltForActorArgument:in:)`):
		// a function beneath a body other than the root's is handed the local, as a parameter of this type.
		let instantiable = world.scope(of: declaration).instantiable
		let builderParameters = MockLowering.BuilderParameters(of: instantiable, usesMockInitializer: usesHandWrittenMock(declaration, in: world))
		let returnType = isConfigured ? instantiable.concreteInstantiable.asSource : property.typeDescription.asInstantiatedTypeSpelledAsDeclared.asSource
		// An internal mock's node that starts an extraction of its own (`startsSendableAutoclosureExtraction(_:in:)`) holds its
		// configuration in whichever form the type's configurations take, which stores a `@Sendable` `@autoclosure` field as a
		// `@Sendable` closure and, in the `Sendable` form, every value that is no function behind one.
		let isInternalMock = world.mockRootNames.publicMock == nil
		let storesFieldsAsClosures = world.mockRootNames.sendableConfigurationTypeNames.contains(instantiable.concreteInstantiable.asSource)
		let isBuilderSendable = !isInternalMock || storesFieldsAsClosures
		let builder = local(
			declaration == start ? builderName : "\(path)_\(builderName)",
			.unknown(text: "(\(isBuilderSendable ? "@Sendable " : "")\(builderParameters.closureType(returning: returnType)))?"),
			isConfigured ? .member(builderName, of: configurationValue) : configurationValue,
		)
		let fields = mockConfigurationFieldArguments(of: declaration, in: world).map { _, argument in
			let declared = argument.typeDescription.strippingEscaping
			let type: TypeDescription = if isInternalMock, mockConfigurationStoresAsClosure(argument, storesFieldsAsClosures: storesFieldsAsClosures) {
				MockLowering.closureTaken(forAutoclosureReturning: declared.autoclosureValueType ?? declared, isSendable: storesFieldsAsClosures || MockLowering.isSendableAutoclosure(declared))
			} else if !isInternalMock {
				// A public configuration an extraction reads is of the `Sendable` form, whose member holds the field's public
				// value, optional, behind a `@Sendable` closure (`ScopeGenerator.publicDefaultMember`).
				MockLowering.closureTaken(forAutoclosureReturning: publicSendableMemberValueType(of: declared), isSendable: true)
			} else {
				declared
			}
			return local("\(path)_\(argument.label)", type, .member(argument.label, of: configurationValue))
		}
		return (builder, fields)
	}

	/// The value a public configuration's member holds of a field declared `declared`, as its `Sendable` form wraps it:
	/// an `@autoclosure` parameter's as the closure a public mock takes, made optional where it is not.
	static func publicSendableMemberValueType(of declared: TypeDescription) -> TypeDescription {
		let valueType = declared.autoclosureValueType.map { MockLowering.closureTaken(forAutoclosureReturning: $0, isSendable: MockLowering.isSendableAutoclosure(declared)) } ?? declared
		return valueType.isOptional ? valueType : .optional(valueType)
	}

	/// Whether `declaration` reads its configuration of the places its world's cycles enter, where those must be `Sendable`
	/// (`MockEnteredSlots.placesMustBeSendable`): it takes them (`takesMockEnteredPlaces(_:in:)`), or is built
	/// beneath a node that does, whose configuration holds its own (`mockOverridesStayOutsideSendableFunctions(of:in:)`).
	static func readsConfigurationOfEnteredPlaces(_ declaration: DeclarationID, slots: MockEnteredSlots?) -> Bool {
		guard let slots, slots.placesMustBeSendable else { return false }
		return takesMockEnteredPlaces(declaration, in: slots) || slots.isBuiltBeneathEnteredPlacesByDeclaration[Int(declaration)]
	}

	/// Throws `sendable` where a hole of a public mock's world is built beneath a function that takes the `Sendable` places
	/// its world's cycles enter, or is built by one (`readsConfigurationOfEnteredPlaces(_:slots:)`), and more than one
	/// parent outside those functions enters them: each function is declared once for every place that enters it, so it
	/// would read the struct of the hole's route that one parent's place binds, while the walk's copy at each place reads
	/// its own place's struct, and every other parent's binding of its struct would go unread, unless the function is handed
	/// the struct of each parent's own route (`MockRouteParameter`). Each node above a hole visited once per hole.
	static func checkPublicMockHolesBeneathEnteredPlaces(in world: some NodeRecordSources, slots: MockEnteredSlots?, seamHoles: SeamHoles?, heldInstanceProperties: HeldInstanceProperties) throws(NodeRecordRefusal) {
		guard world.mockRootNames.publicMock != nil else { return }
		for hole in 1..<Int32(world.declarationCount) where world.kind(of: hole) == .hole && readsConfigurationOfEnteredPlaces(hole, slots: slots) {
			var visited: Set<DeclarationID> = [hole]
			var pending = [hole]
			var hasEntry = false
			while let node = pending.popLast() {
				// A function handed the struct of each parent's own route reads none another parent's place binds
				// (`mockRouteParameters(in:slots:seamHoles:heldInstanceProperties:)`), and neither does one that makes no
				// member call on a struct it does not bind itself.
				let readsEachEntrysRoute = slots?.routeParametersByDeclaration[node]?.contains { $0.readBy == node }
				for parent in world.parents(of: node) where visited.insert(parent.parent).inserted {
					if readsConfigurationOfEnteredPlaces(parent.parent, slots: slots) {
						pending.append(parent.parent)
					} else if !(readsEachEntrysRoute ?? readsNoStructOfARoute(node, in: world, slots: slots, seamHoles: seamHoles, heldInstanceProperties: heldInstanceProperties)) {
						guard !hasEntry else { throw .sendable }
						hasEntry = true
					}
				}
			}
		}
	}

	/// Whether `declaration`, a node of the extraction `start` starts, reads its configuration of the places its world's
	/// cycles enter (`readsConfigurationOfEnteredPlaces(_:slots:)`) rather than the extraction's locals: every node that
	/// reads them does beneath a start that reads them too; beneath one that does not, a node that takes them, a node each
	/// of whose parents reads them, which hands it its configuration, and a node that builds a child, whose one function
	/// reads the configuration each parent hands it: a parent inside the extraction hands the local the extraction binds of
	/// it whole (`publicMockEnteredConfigurationLocal(of:handedBy:in:slots:)`). A node that builds no child and reads them
	/// only because a parent elsewhere does, while a parent inside the extraction reads its locals, is built in place in
	/// each parent's body, reading the locals there.
	static func readsConfigurationOfEnteredPlaces(_ declaration: DeclarationID, inExtractionStartedBy start: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots?) -> Bool {
		guard let slots, readsConfigurationOfEnteredPlaces(declaration, slots: slots) else { return false }
		guard !readsConfigurationOfEnteredPlaces(start, slots: slots), !takesMockEnteredPlaces(declaration, in: slots), world.edges(from: declaration).isEmpty else { return true }
		return world.parents(of: declaration).allSatisfy { readsConfigurationOfEnteredPlaces($0.parent, slots: slots) }
	}

	/// Throws `sendable` where a node beneath the start of an extraction of a public mock's world, for an actor's argument
	/// or a `@Sendable` function (`publicMockActorExtractionStart(of:in:)`), has two parents inside the extraction, off every
	/// cycle: the walk builds it once per path, each reading the override of its own path, while the records' function reads
	/// the locals the walk names by the first path (`publicMockActorExtractionLocals(startedBy:in:slots:)`), so the second parent
	/// would hand it another path's overrides. A node built by one parent inside and others outside shares its function, as
	/// a place in its tree does: each parent hands it its own overrides and the struct of the place's level it binds. Each
	/// node beneath a start visited once.
	/// Where the places a world's cycles enter must be `Sendable` (`MockEnteredSlots.handsPlacesToSendableFunction`), a node
	/// that takes them, or is built beneath one (`readsConfigurationOfEnteredPlaces(_:slots:)`), reads its configuration of
	/// them rather than the extraction's locals
	/// (`mockConstructionRecord(of:variant:in:unavailableProperties:lazilyInstantiatedInstanceProperties:receivesBoundAgain:enteredSlots:hasConfigurationByDeclaration:sendableAutoclosureExtractionStartByDeclaration:wrapperArgumentNames:typesDeclaredEscaping:children:)`),
	/// which no parent's body binds for it: as the walk's function captures its locals, each call
	/// that closes a cycle on it finds the configuration its place was entered with. So a start that takes them is laid out
	/// where every node beneath it reads them too, and throws `sendable` where a node beneath it does not: that node would
	/// read locals no parent binds. Beneath a start that does not take them, a node that does reads its configuration
	/// whole from a local the extraction binds (`publicMockEnteredConfigurationLocal(of:handedBy:in:slots:)`), as does a node
	/// that builds a child and is built too by a parent that reads its configuration of the places, and the walk goes no
	/// deeper there.
	static func checkPublicMockActorExtractions(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots?) throws(NodeRecordRefusal) {
		guard world.isMockWorld, world.mockRootNames.publicMock != nil else { return }
		// The start of the extraction each node beneath a start is a member of, found the first time a walk from a start
		// meets it: a node a second start meets too is built by parents in two extractions.
		var startByMember = [DeclarationID: DeclarationID]()
		for start in 1..<Int32(world.declarationCount) where publicMockActorExtractionStart(of: start, in: world) == start {
			let startReadsPlaces = readsConfigurationOfEnteredPlaces(start, slots: slots)
			var members = [DeclarationID]()
			var beneath = world.edges(from: start)
			while let node = beneath.popLast() {
				guard node != start else { continue }
				let nodeReadsPlaces = readsConfigurationOfEnteredPlaces(node, inExtractionStartedBy: start, in: world, slots: slots)
				guard nodeReadsPlaces || !startReadsPlaces else { throw .sendable }
				// A node that reads its configuration of the places beneath a start that does not is handed the local of it
				// the extraction binds (`publicMockEnteredConfigurationLocal(of:handedBy:in:slots:)`), and so is each node
				// beneath it by its parent: neither reads the extraction's locals, so the walk goes no deeper.
				guard !nodeReadsPlaces || startReadsPlaces else { continue }
				// A leaf built along each parent's path reads that path's locals, as does a configured one the root builds too,
				// which the root's body hands its own members (`isBuiltInExtractionOfEachParent(_:in:)`). A hole reads none: it is
				// placed once for each path (`holesPlacedOnSeveralPaths(entries:postOrder:kinds:seamCallsPlacedPerPath:in:)`),
				// reading the struct of the level its parent's body binds there.
				if let memberOf = startByMember[node] {
					guard memberOf == start || world.isOnCycle(node) || world.kind(of: node) == .hole || isBuiltAlongEachParentsPath(node, in: world) || isBuiltInExtractionOfEachParent(node, in: world) else { throw .sendable }
					continue
				}
				GenerationWork.record(1, by: .findingPublicMockActorExtractionLocals)
				startByMember[node] = start
				members.append(node)
				// A call of another module's public mock reads its member whole, and the nodes beneath it read none of the
				// extraction's locals (`publicMockActorExtractionLocals(startedBy:in:slots:)`): each call's fills build its places.
				guard world.scope(of: node).publicMockCall == nil else { continue }
				beneath.append(contentsOf: world.edges(from: node))
			}
			// A node that reads its configuration of the places is handed it by each parent, so it reads no path's locals.
			for node in members where !startReadsPlaces && !world.isOnCycle(node) && world.kind(of: node) != .hole && !isBuiltAlongEachParentsPath(node, in: world) && !isBuiltInExtractionOfEachParent(node, in: world) && !isBuiltByEachParentInExtraction(node, startedBy: start, in: world, slots: slots) {
				var hasParentInside = false
				for parent in world.parents(of: node) where parent.parent == start || startByMember[parent.parent] == start {
					guard !hasParentInside else { throw .sendable }
					hasParentInside = true
				}
			}
		}
	}

	/// Whether `declaration`, a configured node of a public mock's world that builds no child but holes and leaves built in
	/// place (`isLeafBuiltInPlace(_:in:)`), is built by parents that each build it in an extraction
	/// (`isBuiltAlongEachParentsPath(_:in:besideRoot:)`), two `@Sendable` functions building one type, or one building it
	/// twice: each extraction binds the node's locals along each parent's path, its leaves' too, as the walk's copy of the
	/// node in each parent's body reads them, so the node's one function takes those locals as its arguments, which each
	/// parent hands from its own path (`publicMockExtractionLocals(handedBy:to:in:slots:)`).
	static func isBuiltInExtractionOfEachParent(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		isBuiltAlongEachParentsPath(declaration, in: world, besideRoot: true) && isOverriddenByConfiguration(declaration, in: world)
	}

	/// Whether `declaration`, a node of a public mock's world that builds no child, off every cycle, has several parents
	/// that build it in an extraction (`publicMockActorExtractionStart(of:in:)`), one or several: a type two `@Sendable`
	/// functions build, or a node of a public mock built twice in one, beside any parent outside every extraction, such as
	/// the root. The walk builds it in each parent's body, reading the overrides of that parent's own path, so each
	/// extraction binds the node's locals along each path, and each parent's place reads its own: a configured node's
	/// (`isBuiltInExtractionOfEachParent(_:in:)`), or the closure that overrides any other
	/// (`publicMockOverrideLocalOfNodeBuiltAgain(_:builtBy:in:)`). Each parent has one path from its start, so the locals
	/// grow with the node's parents. A place of a public mock's own tree, which its caller fills, keeps refusing.
	///
	/// `besideRoot` also takes a configured node the root, or another configured node outside every extraction, builds too,
	/// which that parent's body hands the members of the configuration it holds in place of locals
	/// (`handsMembersOfOwnConfiguration(_:in:)`, `publicMockRootHandedFields(to:in:overrides:)`); holes beneath the node, which
	/// read no override: each family's function builds them from the builder of its own family; and leaves beneath it built
	/// in place, whose builders and fields, or override closures, the node's function takes after its own fields.
	static func isBuiltAlongEachParentsPath(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, besideRoot: Bool = false) -> Bool {
		guard world.mockRootNames.publicMock != nil,
		      declaration != world.rootDeclaration,
		      !world.hasExactlyOneParent(declaration),
		      !world.isOnCycle(declaration),
		      besideRoot ? world.edges(from: declaration).allSatisfy({ world.kind(of: $0) == .hole || isLeafBuiltInPlace($0, in: world) }) : world.edges(from: declaration).isEmpty,
		      world.kind(of: declaration) != .hole,
		      publicMockActorExtractionStart(of: declaration, in: world) == nil
		else { return false }
		// A configured node's one function takes the locals of each parent's path, which only a parent in an extraction
		// holds, or, beside the root (`besideRoot`), the members of the root's configuration. Another node's parent outside
		// every extraction reads its override as its body hands it.
		guard isOverriddenByConfiguration(declaration, in: world) else { return true }
		var hasParentInExtraction = false
		for parent in world.parents(of: declaration) {
			guard publicMockActorExtractionStart(of: parent.parent, in: world) != nil, parent.parent != world.rootDeclaration else {
				guard besideRoot, handsMembersOfOwnConfiguration(parent.parent, in: world) else { return false }
				continue
			}
			hasParentInExtraction = true
		}
		return hasParentInExtraction
	}

	/// Whether `parent`'s body hands a child it shares with parents in extractions the members of the configuration it hands
	/// its children (`publicMockRootHandedFields(to:in:overrides:)`) in place of an extraction's locals: the root, or a
	/// configured node off every cycle outside every extraction (`publicMockActorExtractionStart(of:in:)`), whose body
	/// holds its configuration as a value it reads members of, as the walk's copy of the child in that body reads them. No
	/// body of such a node runs inside a `@Sendable` function, through any of its parents, those on a cycle above it too
	/// (`isBuiltInsideSendableFunction(_:in:)`, `NodeRecordParentFacts.isReachedInsideSendableFunction(_:)`), or is built
	/// beneath an actor's argument or a cycle through any of them
	/// (`NodeRecordParentFacts.reachedBeneathActorArgumentOrCycleAnswers`): such a body holds no configuration it could
	/// hand, only the locals of its own path, or the configuration a cycle's shared functions are entered with, which
	/// another parent, in an extraction, cannot hand the child's function in members. A world that folded no answers hands none.
	static func handsMembersOfOwnConfiguration(_ parent: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		guard parent != world.rootDeclaration else { return true }
		let reachedInsideSendableFunction = world.reachedInsideSendableFunctionAnswers
		let reachedBeneathActorArgumentOrCycle = world.reachedBeneathActorArgumentOrCycleAnswers
		return !world.isOnCycle(parent) && !isBuiltInsideSendableFunction(parent, in: world) && !(reachedInsideSendableFunction.isEmpty || world.isReachedInsideSendableFunction(parent) || reachedBeneathActorArgumentOrCycle[Int(parent)]) && publicMockActorExtractionStart(of: parent, in: world) == nil && isOverriddenByConfiguration(parent, in: world)
	}

	/// The values the body of a parent that hands members of its own configuration (`handsMembersOfOwnConfiguration(_:in:)`),
	/// the root or a plain node, hands `declaration`, a node each other parent builds in an extraction of its own
	/// (`isBuiltInExtractionOfEachParent(_:in:)`), in place of an extraction's locals: the builder
	/// and fields of its configuration, the field of `overrides` under its label, then those of each leaf it builds in place
	/// (`isLeafBuiltInPlace(_:in:)`), or its override closure, in the order of the locals.
	static func publicMockRootHandedFields(to declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, overrides: ValuePath) -> [ValuePath]? {
		guard isBuiltInExtractionOfEachParent(declaration, in: world), let label = world.property(of: declaration)?.label else { return nil }
		func handed(of node: DeclarationID, configuration: ValuePath) -> [ValuePath] {
			guard isOverriddenByConfiguration(node, in: world) else { return [configuration] }
			return [.member(ReservedName.configurationBuilderPropertyName, of: configuration)] + mockConfigurationFieldArguments(of: node, in: world).map { _, argument in
				.member(argument.label, of: configuration)
			}
		}
		let configuration = ValuePath.member(label, of: overrides)
		var values = handed(of: declaration, configuration: configuration)
		for leaf in world.edges(from: declaration) {
			guard isLeafBuiltInPlace(leaf, in: world), let leafLabel = world.property(of: leaf)?.label else { continue }
			values += handed(of: leaf, configuration: .member(leafLabel, of: configuration))
		}
		return values
	}

	/// Whether `declaration`, a node of a public mock's world, is a constant leaf off every cycle that its one parent
	/// builds in place, by its initializer or its hand-written mock. Where that parent is built in an extraction of each of
	/// its own parents (`isBuiltInExtractionOfEachParent(_:in:)`), the parent's one function takes the leaf's builder and
	/// fields, or the closure that overrides it, as its arguments (`publicMockLeafParameterNames(of:in:)`), which each of
	/// its parents hands from its own path, as the walk's copy of the leaf in each parent's body reads them.
	static func isLeafBuiltInPlace(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		// A seam's call, another module's public mock's call and a fill are built as their calls build them, by no override.
		let construction = world.construction(of: declaration)
		return construction != .seamCall && construction != .publicMockCall && construction != .fill
			&& world.kind(of: declaration) == .constant
			&& world.edges(from: declaration).isEmpty
			&& world.hasExactlyOneParent(declaration)
			&& !world.isOnCycle(declaration)
			&& isChildWithOverride(kind: world.kind(of: declaration), scope: world.scope(of: declaration))
	}

	/// The parameters under which the one function of the parent of `declaration`, a leaf built in place
	/// (`isLeafBuiltInPlace(_:in:)`) whose parent each of its own parents builds in an extraction
	/// (`isBuiltInExtractionOfEachParent(_:in:)`), takes what the leaf's construction reads: its builder, then its fields,
	/// each the leaf's label then the member's, or, for a leaf no configuration overrides, its override closure, under its
	/// label then the builder's name. `nil` for any other node.
	static func publicMockLeafParameterNames(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> [String]? {
		guard isLeafBuiltInPlace(declaration, in: world), let parent = world.parents(of: declaration).first?.parent, isBuiltInExtractionOfEachParent(parent, in: world), let label = world.property(of: declaration)?.label else { return nil }
		return ["\(label)_\(ReservedName.configurationBuilderPropertyName)"] + mockConfigurationFieldArguments(of: declaration, in: world).map { _, argument in
			"\(label)_\(argument.label)"
		}
	}

	/// The parameters of the one function of the parent of `declaration`, a leaf built in place whose parent each of its own
	/// parents builds in an extraction (`publicMockLeafParameterNames(of:in:)`), with the types of the locals each
	/// extraction hands them from. `nil` for any other node.
	static func publicMockLeafParameters(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots?) -> [(name: String, type: TypeDescription)]? {
		guard let parent = world.parents(of: declaration).first?.parent, let locals = world.parents(of: parent).lazy.compactMap({ publicMockExtractionLocals(handedBy: $0.parent, to: parent, in: world, slots: slots) }).first, let leaf = locals.leaves.first(where: { $0.leaf == declaration }) else { return nil }
		return leaf.arguments.map { ($0.parameterName, $0.local.local.property.typeDescription) }
	}

	/// The locals of `declaration`'s extraction that `parent`'s body hands its function, where each parent builds it in an
	/// extraction of its own (`isBuiltInExtractionOfEachParent(_:in:)`): the builder and the fields of the extraction `parent`
	/// is in, then those of each leaf `declaration` builds in place, or its override closure (`isLeafBuiltInPlace(_:in:)`),
	/// each with its parameter's name (`publicMockLeafParameterNames(of:in:)`), named along the path from its start down
	/// through `parent`.
	static func publicMockExtractionLocals(handedBy parent: DeclarationID, to declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots?) -> (builder: PublicMockActorLocal, fields: [PublicMockActorLocal], leaves: [(leaf: DeclarationID, arguments: [(parameterName: String, local: PublicMockActorLocal)])])? {
		guard isBuiltInExtractionOfEachParent(declaration, in: world), let start = publicMockActorExtractionStart(of: parent, in: world), !readsConfigurationOfEnteredPlaces(start, slots: slots), let labels = labelsBeneathExtractionStart(start, to: declaration, builtBy: parent, in: world), let own = publicMockActorLocals(of: declaration, startedBy: start, labelsBeneathStart: labels, in: world) else { return nil }
		var leaves = [(leaf: DeclarationID, arguments: [(parameterName: String, local: PublicMockActorLocal)])]()
		for leaf in world.edges(from: declaration) {
			guard let parameterNames = publicMockLeafParameterNames(of: leaf, in: world), let leafLabel = world.property(of: leaf)?.label, let leafLocals = publicMockActorLocals(of: leaf, startedBy: start, labelsBeneathStart: labels + [leafLabel], in: world) else { continue }
			leaves.append((leaf, Array(zip(parameterNames, [leafLocals.builder] + leafLocals.fields))))
		}
		return (own.builder, own.fields, leaves)
	}

	/// The labels from the child of `start` down to `declaration`, which `parent` builds: those of the nodes from the start's
	/// child down through `parent`, along the first parents the extraction's walk names their locals by, then
	/// `declaration`'s own. `nil` where that climb does not reach `start`.
	static func labelsBeneathExtractionStart(_ start: DeclarationID, to declaration: DeclarationID, builtBy parent: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> [String]? {
		guard let label = world.property(of: declaration)?.label else { return nil }
		var labels = [label]
		var node = parent
		// A climb longer than the world's declarations has met a node again, off any path down from the start.
		while node != start {
			guard labels.count <= world.declarationCount, let nodeLabel = world.property(of: node)?.label, let nodeParent = world.parents(of: node).first?.parent else { return nil }
			labels.append(nodeLabel)
			node = nodeParent
		}
		return labels.reversed()
	}

	/// The locals the extraction `start` starts binds before its function, in the order the walk reads them: each node
	/// beneath it its builder, its fields, then its children's; the starting node its children's, then its builder and
	/// its fields, or, for a wrapper, its fields and its builder. A call of `callsNothingConfigures`, whose records the body
	/// that binds the locals has made, binds none.
	static func publicMockActorExtractionLocals(startedBy start: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots?, callsNothingConfigures: Set<DeclarationID> = []) -> [PublicMockActorLocal] {
		var locals = [PublicMockActorLocal]()
		let startReadsPlaces = readsConfigurationOfEnteredPlaces(start, slots: slots)
		// Each node with the labels from the start's child down to it: a node the start's function builds again, whose
		// first parent is above the start, is named along this path.
		// Each node is visited once, along the first path the walk meets it on, which names its locals: a child already
		// visited closes a cycle there or is built by another parent too, and its function reads the locals bound the first
		// time, so the walk binds nothing for it again and goes no deeper. The walk grows with the nodes, never the paths.
		var visited: Set<DeclarationID> = [start]
		var enteredConfigurationLocalNames = Set<String>()
		func children(of node: DeclarationID, labels: [String]) -> [(DeclarationID, [String])] {
			world.edges(from: node).reversed().compactMap { child in
				world.property(of: child).map { (child, labels + [$0.label]) }
			}
		}
		var stack = children(of: start, labels: [])
		while let (node, labelsBeneathStart) = stack.popLast() {
			// A node that reads its configuration of the places beneath a start that does not reads none of the extraction's
			// locals, and neither does any node beneath it: the extraction binds its configuration whole, which its parent
			// hands it with the places (`publicMockEnteredConfigurationLocal(of:handedBy:in:slots:)`). Each parent inside the
			// extraction hands the local named along its own path, so the local is bound along each edge the walk meets the
			// node by, two parents of one type included, as each parent is met once.
			let readsEnteredPlacesWhole = !startReadsPlaces && readsConfigurationOfEnteredPlaces(node, inExtractionStartedBy: start, in: world, slots: slots)
			// A node each parent's place reads along that parent's own path is bound along each.
			let isBuiltByEachParent = isBuiltByEachParentInExtraction(node, startedBy: start, in: world, slots: slots)
			guard visited.insert(node).inserted || readsEnteredPlacesWhole || isBuiltAlongEachParentsPath(node, in: world) || isBuiltInExtractionOfEachParent(node, in: world) || isBuiltByEachParent || publicMockLeafParameterNames(of: node, in: world) != nil else { continue }
			GenerationWork.record(1, by: .findingPublicMockActorExtractionLocals)
			// A configured node each parent builds binds its configuration whole along each parent's path, and the nodes beneath
			// it read their fields of it, none of the extraction's locals (`publicMockSharedConfigurationLocal(of:handedBy:in:slots:)`).
			if isBuiltByEachParent, isOverriddenByConfiguration(node, in: world) {
				if let configuration = publicMockEnteredConfigurationLocal(of: node, startedBy: start, labelsBeneathStart: labelsBeneathStart, in: world), enteredConfigurationLocalNames.insert(configuration.local.label).inserted {
					locals.append(configuration)
				}
				continue
			}
			if readsEnteredPlacesWhole {
				if let configuration = publicMockEnteredConfigurationLocal(of: node, startedBy: start, labelsBeneathStart: labelsBeneathStart, in: world), enteredConfigurationLocalNames.insert(configuration.local.label).inserted {
					locals.append(configuration)
				}
				continue
			}
			// A configured node read whole in the extraction (`isReadWholeInExtractionOfParent(_:in:)`) binds its configuration
			// whole, which its parent's body reads its fields of, and the nodes beneath it read none of the extraction's locals.
			if slots == nil, isReadWholeInExtractionOfParent(node, in: world) {
				if let configuration = publicMockEnteredConfigurationLocal(of: node, startedBy: start, labelsBeneathStart: labelsBeneathStart, in: world) {
					locals.append(configuration)
				}
				continue
			}
			// A call whose record holds no override closure has no member of the start's configuration
			// (`isCallNothingConfigures(_:in:)`), so no local (public seed 1931: `t9Builder.t6` read a member `t9Builder` lacks).
			if !callsNothingConfigures.contains(node), let own = publicMockActorLocals(of: node, startedBy: start, labelsBeneathStart: labelsBeneathStart, in: world) {
				locals.append(own.builder)
				locals.append(contentsOf: own.fields)
			}
			// A call of another module's public mock is handed its own configuration whole, which no field of the start's
			// configuration holds, so the nodes beneath it, its holes' fills among them, read none of the extraction's
			// locals (public seed 1479: `t9Builder.t6.hole` named a fill of `t6`'s hole).
			guard world.scope(of: node).publicMockCall == nil else { continue }
			stack.append(contentsOf: children(of: node, labels: labelsBeneathStart))
		}
		if let own = publicMockActorLocals(of: start, startedBy: start, in: world) {
			if world.kind(of: start) == .constant {
				locals.append(own.builder)
				locals.append(contentsOf: own.fields)
			} else {
				locals.append(contentsOf: own.fields)
				locals.append(own.builder)
			}
		}
		return locals
	}
}

/// What `NodeRecords.publicMockActorExtractionStartAnswers(in:)` has found of a public mock's world so far: each walk up
/// the parents `NodeRecords.publicMockActorExtractionStart(of:in:)` takes, answered once for each declaration on it.
private struct PublicMockActorExtractionStartAnswers {
	init(declarationCount: Int) {
		isBuiltForArgument = [Bool?](repeating: nil, count: declarationCount)
		argumentTop = [DeclarationID?](repeating: nil, count: declarationCount)
		sendableClimb = [SendableClimb?](repeating: nil, count: declarationCount)
	}

	/// The declarations and parent edges the walks read, counted for `GenerationWork`.
	private(set) var steps = 0

	/// `NodeRecords.publicMockActorExtractionStart(of:in:)`'s answer for `declaration`.
	mutating func start(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> DeclarationID? {
		steps += 1
		guard world.mockRootNames.publicMock != nil, declaration != world.rootDeclaration else { return nil }
		let sendableStart = sendableExtractionStart(of: declaration, in: world)
		guard isBuiltForArgument(declaration, in: world) else {
			// A `@Sendable` function built for an actor's argument is inside the actor's extraction, and so is every node
			// beneath it that reads its overrides in that function's extraction.
			guard let sendableStart, sendableStart != declaration, isBuiltForArgument(sendableStart, in: world) else { return sendableStart }
			return start(of: sendableStart, in: world)
		}
		// The actor's extraction starts at the top of the chain of first parents built for its argument; a `@Sendable`
		// function's extraction starts above that chain where its start is not on it (`isBuiltForArgument` and the same top).
		let start = argumentTop(of: declaration, in: world)
		if let sendableStart, sendableStart != declaration, !(isBuiltForArgument(sendableStart, in: world) && argumentTop(of: sendableStart, in: world) == start) {
			return sendableStart
		}
		steps += world.parents(of: declaration).count
		let isBuiltInSendableExtractionBesideOtherParent = start == declaration && !world.hasExactlyOneParent(start) && world.parents(of: start).contains(where: { $0.parent != world.rootDeclaration && sendableExtractionStart(of: $0.parent, in: world) != nil })
		return !isBuiltInSendableExtractionBesideOtherParent && NodeRecords.publicMockActorNodeHasFunction(start, in: world) ? start : nil
	}

	/// `NodeRecords.isBuiltForPublicMockActorArgument(_:in:)` of each declaration, found once.
	private var isBuiltForArgument: [Bool?]
	/// The top of the chain of first parents built for an actor's argument above each declaration that is.
	private var argumentTop: [DeclarationID?]
	/// What the walk up each declaration's one parent finds above it (`SendableClimb`).
	private var sendableClimb: [SendableClimb?]

	/// What a walk of `NodeRecords.publicMockSendableExtractionStart(of:in:)` finds from a declaration up to the root, the
	/// declaration included, where the declaration is not the one asked about: the outermost node built in a `@Sendable`
	/// function, or none, where every node up to the root has one parent and none meets the walk again or calls another
	/// module's public mock; or that the walk finds no start.
	private enum SendableClimb: Equatable {
		case reachesRoot(outermostSendable: DeclarationID?)
		case findsNoStart
	}

	private mutating func isBuiltForArgument(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		// Every accepted cycle holds a deferred hop, which is no constant, so the walk up the first parents ends.
		var path = [DeclarationID]()
		var node = declaration
		var answer = false
		while true {
			if let known = isBuiltForArgument[Int(node)] {
				answer = known
				break
			} else {
				path.append(node)
				let parents = world.parents(of: node)
				steps += parents.count
				guard !parents.contains(where: { NodeRecords.isActorBuiltWithInitializer($0.parent, in: world) }) else {
					answer = true
					break
				}
				guard let firstParent = parents.first?.parent, firstParent != world.rootDeclaration, world.kind(of: firstParent) == .constant else { break }
				node = firstParent
			}
		}
		for node in path {
			isBuiltForArgument[Int(node)] = answer
		}
		return answer
	}

	/// The top of the chain of first parents from `declaration`, which is built for an actor's argument, each built for it too.
	private mutating func argumentTop(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> DeclarationID {
		var path = [DeclarationID]()
		var node = declaration
		var top: DeclarationID
		while true {
			if let known = argumentTop[Int(node)] {
				top = known
				break
			} else {
				path.append(node)
				steps += 1
				guard let parent = world.parents(of: node).first?.parent, parent != world.rootDeclaration, isBuiltForArgument(parent, in: world) else {
					top = node
					break
				}
				node = parent
			}
		}
		for node in path {
			argumentTop[Int(node)] = top
		}
		return top
	}

	/// `NodeRecords.publicMockSendableExtractionStart(of:in:)`'s answer for `declaration`.
	private mutating func sendableExtractionStart(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> DeclarationID? {
		guard declaration != world.rootDeclaration, world.hasExactlyOneParent(declaration), let parent = world.parents(of: declaration).first?.parent else { return nil }
		// The declaration asked about may be a call of another module's public mock, which starts no extraction itself.
		let ownStart = NodeRecords.isBuiltInSendableFunction(declaration, in: world) && world.construction(of: declaration) != .publicMockCall ? declaration : nil
		switch climb(from: parent, in: world) {
		case let .reachesRoot(outermostSendable):
			guard let start = outermostSendable ?? ownStart, !world.edges(from: start).isEmpty else { return nil }
			return start
		case .findsNoStart:
			return nil
		}
	}

	/// What the walk up one parent at a time from `declaration` finds (`SendableClimb`).
	private mutating func climb(from declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> SendableClimb {
		var path = [DeclarationID]()
		var onPath = Set<DeclarationID>()
		var node = declaration
		var found: SendableClimb
		while true {
			if let known = sendableClimb[Int(node)] {
				found = known
				break
			} else if node == world.rootDeclaration {
				found = .reachesRoot(outermostSendable: nil)
				break
			} else {
				steps += 1
				// A path that meets a declaration again is on a cycle, whose nodes have no one path to name their locals by; a
				// call of another module's public mock reads its own override, so no extraction reaches through it.
				guard onPath.insert(node).inserted, world.hasExactlyOneParent(node), world.construction(of: node) != .publicMockCall, let parent = world.parents(of: node).first?.parent else {
					found = .findsNoStart
					break
				}
				path.append(node)
				node = parent
			}
		}
		// Each node of the path, from the top down, finds what its parent found, or itself where nothing above is `@Sendable`.
		for node in path.reversed() {
			if case let .reachesRoot(outermostSendable) = found, outermostSendable == nil, NodeRecords.isBuiltInSendableFunction(node, in: world) {
				found = .reachesRoot(outermostSendable: node)
			}
			sendableClimb[Int(node)] = found
		}
		return found
	}
}
