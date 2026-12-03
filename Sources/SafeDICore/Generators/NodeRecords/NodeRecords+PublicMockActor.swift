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
/// tree reads those locals instead of a configuration. A public mock's configurations are never `Sendable`, so each
/// field is read into a local of its own, named after the function that starts the extraction and the field's path:
/// `<function>__<path>_<field>`, the path the labels from the root to the node, joined with underscores; the starting
/// node's own builder is `<function>__safeDIBuilder`.
///
/// Where the root's body builds the starting node, it declares the locals beside every function of the tree, which
/// capture them; beneath another node's body, each function is handed the locals it reads, under their own names, as
/// parameters whose types the records spell for builders alone, so a tree there that reads a field of its configuration
/// is still the walk's (`publicMockActorExtractionRefusal(startedBy:in:)`).
extension NodeRecords {
	/// Whether `declaration`, a node of a public mock's world, is built for an actor's argument: its parent is an actor
	/// the mock builds with its initializer, or a node so built that is no wrapper, whose children are what the
	/// argument is built from. Asked up the node's first parents.
	static func isBuiltForPublicMockActorArgument(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		// The first parent up the chain that settles it: an actor so built, the root, or a wrapper.
		let firstParents = sequence(first: declaration) { world.parents(of: $0).first?.parent }.dropFirst()
		let settling = firstParents.first { parent in
			isActorBuiltWithInitializer(parent, in: world) || parent == world.rootDeclaration || world.kind(of: parent) != .constant
		}
		return settling.map { isActorBuiltWithInitializer($0, in: world) } ?? false
	}

	/// Whether `declaration`, a node of a public mock's world, has more than one parent, and one of them builds it for an
	/// actor's argument: the walk builds it in a function for each, of which the one beneath the actor reads its
	/// extraction's locals and the others their configurations, so the two answer each call apart and share no function,
	/// which the records' one declaration would.
	static func isSharedBesidePublicMockActorArgument(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		!world.hasExactlyOneParent(declaration) && world.parents(of: declaration).contains { parent in
			isActorBuiltWithInitializer(parent.parent, in: world) || (parent.parent != world.rootDeclaration && world.kind(of: parent.parent) == .constant && isBuiltForPublicMockActorArgument(parent.parent, in: world))
		}
	}

	/// Whether `declaration`, a node of a public mock's world built for an actor's argument, is built in a function of its
	/// own: it builds a child, is a wrapper, or reads a field of its configuration.
	private static func publicMockActorNodeHasFunction(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		!world.edges(from: declaration).isEmpty || world.kind(of: declaration) != .constant || !mockConfigurationFieldArguments(of: declaration, in: world).isEmpty
	}

	/// The node that starts the extraction `declaration`'s overrides are read in, `declaration` itself included, or `nil`
	/// where it is read in none: the topmost node above it built for an actor's argument whose parent is not, where that
	/// node has a function of its own.
	static func publicMockActorExtractionStart(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> DeclarationID? {
		guard world.mockRootNames.publicMock != nil, declaration != world.rootDeclaration, isBuiltForPublicMockActorArgument(declaration, in: world) else { return nil }
		var start = declaration
		while let parent = world.parents(of: start).first?.parent, parent != world.rootDeclaration, isBuiltForPublicMockActorArgument(parent, in: world) {
			start = parent
		}
		return publicMockActorNodeHasFunction(start, in: world) ? start : nil
	}

	/// Whether `declaration`, a node of an internal mock's world, starts an extraction of its own: its construction passes a
	/// field of its configuration to a `@Sendable` `@autoclosure`, which would capture the overrides a read of the field
	/// names, so, as the walk writes it (`constructionPassesConfigurationReadToSendableAutoclosure` in
	/// `MockLowering+Defaults.swift`), its parent's body reads the node's builder and each field its construction takes
	/// into a local before the node's function, which reads those locals, named as an extraction for an actor's argument
	/// names them (`publicMockActorLocals(of:startedBy:in:)`), as each node beneath it does. Made for a configured constant with
	/// one parent, outside a `@Sendable` function and an actor's argument, whose extraction of its own configuration the
	/// walk starts there instead; any other such node keeps the walk (`NodeRecordRefusalSite.sendableAutoclosureArgument`),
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
		      world.kind(of: declaration) == .constant,
		      world.construction(of: declaration) != .publicMockCall,
		      world.hasExactlyOneParent(declaration),
		      isOverriddenByConfiguration(declaration, in: world),
		      !isBuiltInSendableFunction(declaration, in: world),
		      !isBuiltForPublicMockActorArgument(declaration, in: world),
		      mockConfigurationFieldArguments(of: declaration, in: world).contains(where: { MockLowering.isSendableAutoclosure($0.argument.typeDescription) })
		else { return false }
		return true
	}

	/// Throws `mockDefaultValuedParameter` where a node that starts an extraction of its own
	/// (`startsSendableAutoclosureExtraction(_:in:)`) cannot read its locals as the walk writes them: where its function or
	/// its parent's takes the places entered in place of its overrides (`takesMockEnteredPlaces(_:in:)`), which no local is
	/// read from, or where a node's label or function takes a local's name, or two locals share one, which the walk names
	/// apart. Once per world: one pass over its declarations, and the locals of each starting node, each node beneath a
	/// start visited once. Returns, by declaration, the node that starts the extraction whose locals it reads: itself where
	/// it starts one, else the nearest such node above it along its one parent; `nil` where no node starts one.
	static func checkSendableAutoclosureExtractions(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots?) throws(NodeRecordRefusal) -> [DeclarationID?]? {
		guard world.isMockWorld, world.mockRootNames.publicMock == nil else { return nil }
		let starts = (1..<Int32(world.declarationCount)).filter { startsSendableAutoclosureExtraction($0, in: world) }
		guard !starts.isEmpty else { return nil }
		var startByDeclaration = [DeclarationID?](repeating: nil, count: world.declarationCount)
		for start in starts {
			startByDeclaration[Int(start)] = start
		}
		// Every node but the root is built as a property.
		var namesTaken = Set<String>()
		for declaration in 1..<Int32(world.declarationCount) {
			if let label = world.property(of: declaration)?.label {
				namesTaken.insert(label)
				namesTaken.insert(ScopeGenerator.functionName(toBuildPropertyNamed: label))
			}
		}
		for start in starts {
			// Each node beneath the starting node reads its locals too, so each has the one path the walk names them by, and none
			// is built in a `@Sendable` function, whose own locals the walk reads otherwise, nor held in a wrapper, whose
			// extraction the walk orders otherwise.
			// A start beneath another reads its own extraction's locals, and so does each node beneath it, which its own pass visits.
			var beneath = world.edges(from: start)
			while let node = beneath.popLast() {
				GenerationWork.record(1, by: .findingSendableAutoclosureExtractionNodes)
				guard world.kind(of: node) == .constant, world.construction(of: node) != .publicMockCall, world.hasExactlyOneParent(node), !isBuiltInSendableFunction(node, in: world) else { throw .mockDefaultValuedParameter }
				if startByDeclaration[Int(node)] == nil {
					startByDeclaration[Int(node)] = start
					beneath.append(contentsOf: world.edges(from: node))
				}
			}
			if let slots {
				guard !takesMockEnteredPlaces(start, in: slots), !world.parents(of: start).contains(where: { takesMockEnteredPlaces($0.parent, in: slots) }) else { throw .mockDefaultValuedParameter }
			}
			for local in publicMockActorExtractionLocals(startedBy: start, in: world) {
				guard namesTaken.insert(local.local.label).inserted else { throw .mockDefaultValuedParameter }
			}
		}
		return startByDeclaration
	}

	/// By declaration, the node that starts the extraction of a public mock's `@Sendable` function whose locals it reads,
	/// or `nil` for a world with no such function: as the walk writes it (`ScopeGenerator.SendableOverrideExtractor`), a
	/// configured node built in a `@Sendable` function that captures its locals (`capturesOverridesLocal(_:in:)`) and is
	/// read in no extraction above it starts one, and its parent's body reads every override its tree reads into a local
	/// before its function, since a public mock's configurations are never `Sendable`: its own builder and fields, and
	/// those of each node beneath it, along nodes that each have one parent, named as an extraction for an actor's argument
	/// names them (`publicMockActorExtractionLocals(startedBy:in:)`). One pass from the root, each declaration visited once.
	static func publicMockSendableExtractions(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> [DeclarationID?]? {
		guard world.isMockWorld, world.mockRootNames.publicMock != nil, world.rootDeclaration != TypeFactsGraph.noRoot else { return nil }
		func startsExtraction(_ declaration: DeclarationID) -> Bool {
			isBuiltInSendableFunction(declaration, in: world) && capturesOverridesLocal(declaration, in: world) && isOverriddenByConfiguration(declaration, in: world)
		}
		guard (1..<Int32(world.declarationCount)).contains(where: startsExtraction) else { return nil }
		// Whether every node beneath a declaration has one parent: an extraction's locals are named along the one path to each
		// node (`publicMockActorLocals(of:startedBy:in:)`), so a node with a shared child starts none. One post-order pass.
		// A node still entered when a path reaches it again closes a loop, beneath which no node is a tree.
		var isTreeBeneath = [Bool?](repeating: nil, count: world.declarationCount)
		var isEntered = [Bool](repeating: false, count: world.declarationCount)
		var pending: [(declaration: DeclarationID, childrenDone: Bool)] = [(world.rootDeclaration, false)]
		while let (declaration, childrenDone) = pending.popLast() {
			GenerationWork.record(1, by: .findingSendableAutoclosureExtractionNodes)
			let children = world.edges(from: declaration)
			if childrenDone {
				isTreeBeneath[Int(declaration)] = children.allSatisfy { world.hasExactlyOneParent($0) && isTreeBeneath[Int($0)] == true }
			} else if isTreeBeneath[Int(declaration)] == nil, !isEntered[Int(declaration)] {
				isEntered[Int(declaration)] = true
				pending.append((declaration, true))
				for child in children.reversed() where isTreeBeneath[Int(child)] == nil && !isEntered[Int(child)] {
					pending.append((child, false))
				}
			}
		}
		var startByDeclaration = [DeclarationID?](repeating: nil, count: world.declarationCount)
		var visited = [Bool](repeating: false, count: world.declarationCount)
		visited[Int(world.rootDeclaration)] = true
		var stack: [(declaration: DeclarationID, inherited: DeclarationID?)] = world.edges(from: world.rootDeclaration).reversed().map { ($0, nil) }
		while let (declaration, inherited) = stack.popLast() {
			GenerationWork.record(1, by: .findingSendableAutoclosureExtractionNodes)
			guard !visited[Int(declaration)] else { continue }
			visited[Int(declaration)] = true
			let start = inherited ?? (startsExtraction(declaration) && isTreeBeneath[Int(declaration)] == true ? declaration : nil)
			startByDeclaration[Int(declaration)] = start
			for child in world.edges(from: declaration).reversed() {
				// A node with another parent is built in a function each parent's call shares, which reads no one extraction's
				// locals.
				stack.append((child, world.hasExactlyOneParent(child) ? start : nil))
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

	/// The locals of `declaration`, a node of the extraction `start` starts, that its construction reads: its builder,
	/// then each field its construction takes, in order.
	static func publicMockActorLocals(of declaration: DeclarationID, startedBy start: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> (builder: PublicMockActorLocal, fields: [PublicMockActorLocal])? {
		// Every node but the root is built as a property.
		guard isChildWithOverride(kind: world.kind(of: declaration), scope: world.scope(of: declaration)), let property = world.property(of: declaration), let startLabel = world.property(of: start)?.label else { return nil }
		let functionName = ScopeGenerator.functionName(toBuildPropertyNamed: startLabel)
		// The labels from the node up to the root's child spell the path; those beneath the starting node lead from its
		// configuration, the field of its parent's overrides, to the node's.
		var labels = [String]()
		var labelsBeneathStart = 0
		var node = declaration
		while node != world.rootDeclaration, let nodeProperty = world.property(of: node) {
			if node == start {
				labelsBeneathStart = labels.count
			}
			labels.append(nodeProperty.label)
			node = world.parents(of: node).first?.parent ?? world.rootDeclaration
		}
		let configuration = labels.prefix(labelsBeneathStart)
		let path = labels.reversed().joined(separator: "_")
		var configurationValue = mockConfigurationField(named: startLabel)
		for label in configuration.reversed() {
			configurationValue = .member(label, of: configurationValue)
		}
		func local(named suffix: String, type: TypeDescription, value: ValuePath) -> PublicMockActorLocal {
			let name = "\(functionName)__\(suffix)".spelledAsJoinedIdentifier
			return PublicMockActorLocal(local: PlaceRead(argumentLabel: name, label: name, property: Property(label: name, typeDescription: type), source: .binding(label: name)), value: value)
		}
		let builderName = ReservedName.configurationBuilderPropertyName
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
			named: declaration == start ? builderName : "\(path)_\(builderName)",
			type: .unknown(text: "(\(isBuilderSendable ? "@Sendable " : "")(\(builderParameters.spelled)) -> \(returnType))?"),
			value: isConfigured ? .member(builderName, of: configurationValue) : configurationValue,
		)
		let fields = mockConfigurationFieldArguments(of: declaration, in: world).map { _, argument in
			let declared = argument.typeDescription.strippingEscaping
			let type: TypeDescription = if isInternalMock, mockConfigurationStoresAsClosure(argument, storesFieldsAsClosures: storesFieldsAsClosures) {
				MockLowering.closureTaken(forAutoclosureReturning: declared.autoclosureValueType ?? declared, isSendable: storesFieldsAsClosures || MockLowering.isSendableAutoclosure(declared))
			} else {
				declared
			}
			return local(named: "\(path)_\(argument.label)", type: type, value: .member(argument.label, of: configurationValue))
		}
		return (builder, fields)
	}

	/// The locals the extraction `start` starts binds before its function, in the order the walk reads them: each node
	/// beneath it its builder, its fields, then its children's; the starting node its children's, then its builder and
	/// its fields, or, for a wrapper, its fields and its builder.
	static func publicMockActorExtractionLocals(startedBy start: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> [PublicMockActorLocal] {
		var locals = [PublicMockActorLocal]()
		var stack = Array(world.edges(from: start).reversed())
		while let node = stack.popLast() {
			if let own = publicMockActorLocals(of: node, startedBy: start, in: world) {
				locals.append(own.builder)
				locals.append(contentsOf: own.fields)
			}
			stack.append(contentsOf: world.edges(from: node).reversed())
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

	/// Why the records of a public mock's world leave an extraction to the walk, or `nil` where they make it: no node of
	/// its tree reads a field of its configuration, unless the root alone builds its starting node; no node of
	/// its tree has another parent or is built in a `@Sendable` function, whose own locals the walk reads otherwise; and
	/// no node's label or function takes a local's name, and no two locals share one, which the walk names apart.
	static func publicMockActorExtractionRefusal(startedBy start: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> NodeRecordRefusal? {
		// A function beneath a body other than the root's is handed each local it reads, whose type the records spell for a
		// builder alone: a field's is the walk's to spell.
		let readsFieldsOnlyByCapture = world.isBuiltByRootAlone(start)
		var stack = [start]
		while let node = stack.popLast() {
			guard world.hasExactlyOneParent(node),
			      !isBuiltInSendableFunction(node, in: world),
			      readsFieldsOnlyByCapture || mockConfigurationFieldArguments(of: node, in: world).isEmpty
			else { return .publicMockForm }
			stack.append(contentsOf: world.edges(from: node))
		}
		let localNames = publicMockActorExtractionLocals(startedBy: start, in: world).map(\.local.label)
		guard Set(localNames).count == localNames.count else { return .publicMockForm }
		let names = Set(localNames)
		// Every node but the root is built as a property.
		let labels = (1..<Int32(world.declarationCount)).compactMap { world.property(of: $0)?.label }
		guard !labels.contains(where: { names.contains($0) || names.contains(ScopeGenerator.functionName(toBuildPropertyNamed: $0)) }) else { return .publicMockForm }
		return nil
	}
}
