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

// The declarations of a seam's place graph, drafted from its facts world: each binding of a level's scope as the graph's
// list holds it, before any next property, and each signature parameter as the root's list holds it.

struct SeamPlacesDeclarationDrafter {
	init(drafts: SeamPlacesDrafts, parameters: [SeamSignature.Parameter], access: SeamPlacesFieldAccess? = nil, cycleParameters: TypeFactsVariantCycleParameters? = nil) {
		self.drafts = drafts
		self.access = access
		self.cycleParameters = cycleParameters
		let world = drafts.world
		rootVariant = world.rootVariant(0)
		let rootForwardedLabels = world.worldBindings(of: Int(world.declaration(of: rootVariant))).filter(\.isForwarded).map { world.propertyTable[Int($0.property)].label }
		// The labels the seam's caller holds: its parameters but the ones the seam forwards.
		receivedLabels = Set(parameters.map(\.property.label)).subtracting(rootForwardedLabels)
		seam = world.graph.nodes[Int(world.declaration(of: rootVariant))].scope.instantiable
		var seamDependencyByProperty = [Property: Dependency]()
		for dependency in seam.dependencies where seamDependencyByProperty[dependency.property] == nil {
			seamDependencyByProperty[dependency.property] = dependency
		}
		self.seamDependencyByProperty = seamDependencyByProperty
		labelsNotReceivedBySeam = Set(seam.dependencies.filter { !$0.source.isReceived }.map(\.property.label))
	}

	let drafts: SeamPlacesDrafts
	/// What proves each field's access, where the drafts are assembled into a signature's graph; `nil` for a report, whose
	/// fields keep `internal`.
	let access: SeamPlacesFieldAccess?
	/// The parameters of the functions lazy cycles close on, with what each call that closes one passes; `nil` where they are
	/// not solved, or the world holds no cycle.
	let cycleParameters: TypeFactsVariantCycleParameters?
	let rootVariant: VariantID
	let receivedLabels: Set<String>
	let seam: Instantiable
	let seamDependencyByProperty: [Property: Dependency]
	/// The labels the seam, or the mocked type, declares other than by receiving them.
	let labelsNotReceivedBySeam: Set<String>

	/// What a public mock's root binds of its own, where the drafts are a public mock's (`SeamPlacesFieldAccess.publicMockRoot`).
	var publicMockRoot: SeamPlacesPublicMockRoot? {
		access?.publicMockRoot
	}

	var world: TypeFactsGraph {
		drafts.world
	}

	/// What decides, for the child a binding of `variant`'s scope builds, whether a type above the seam can build it: the
	/// labels the seam's caller would hold, sorted, and the places its tree holds or passes up. `nil` for an alias, a fill
	/// and a child whose tree receives a label the caller does not hold other than its own.
	func buildability(ofBinding property: Property, atVariant variant: VariantID, siblings: Siblings) -> SeamPlacesDraftedBuildability? {
		let targets = world.edges(from: world.declaration(of: variant))
		guard let edge = siblings.edgeIndexByProperty[property] else { return nil }
		let child = targets[edge]
		let node = world.graph.nodes[Int(child)]
		guard node.alias == nil, !node.key.isFill else { return nil }
		let level = SeamPlacesLevelID(variant: variant, edge: Int32(edge - targets.startIndex))
		let receivedByTree: [String] = if drafts.closesCycle(level), !drafts.buildsInLine(level) {
			labelsReceived(byCallClosingCycleAt: level, building: child)
		} else {
			// The tree receives what the fills of the seam calls in it receive: a type above the seam that built the tree would
			// hand the fills their values too.
			world.receives.receivedIncludingFills(inRow: Int(child)).map { world.propertyTable[Int($0)].label }
		}
		guard receivedByTree.allSatisfy({ receivedLabels.contains($0) || $0 == property.label }) else { return nil }
		return SeamPlacesDraftedBuildability(
			labelsHeldAboveSeam: receivedLabels.union([property.label]).sorted(),
			placesInTree: placesInTree(of: SeamPlacesLevelID(variant: variant, edge: Int32(edge - targets.startIndex))),
		)
	}

	/// What the call at `level`'s next edge receives, where every route to it closes a cycle: as the tree's scope that closes
	/// it (`ScopeGenerator.receives`), the receives of the built type's own dependencies from above its builder function and
	/// the parameters the call passes the function it closes on, since that function builds the rest. The edge's
	/// declaration, which the build closed on shares, receives its whole tree.
	func labelsReceived(byCallClosingCycleAt level: SeamPlacesLevelID, building child: DeclarationID) -> [String] {
		var labels = ScopeGenerator.receivesFromAbove(ofOwnDependencies: world.graph.nodes[Int(child)].scope.instantiable.dependencies).map(\.property.label)
		let calls = world.calls(of: level.variant)
		for closingCall in cycleParameters?.closingCalls(of: calls[calls.startIndex + Int(level.edge)]) ?? [] where closingCall.closer == child {
			labels += closingCall.passed.map(\.label)
		}
		return labels
	}

	/// The places the tree a level's next edge builds holds or passes up, each once, in the order a last-in-first-out walk
	/// of it reaches them. The walk follows the calls that build in line, so a call that closes a cycle adds nothing.
	func placesInTree(of start: SeamPlacesLevelID) -> [SeamPlacesPlaceInTree] {
		var places = [SeamPlacesPlaceInTree]()
		var levelsToVisit = [start]
		var visitedVariants = Set<VariantID>()
		while let visited = levelsToVisit.popLast() {
			let targets = world.edges(from: world.declaration(of: visited.variant))
			let target = targets[targets.startIndex + Int(visited.edge)]
			let node = world.graph.nodes[Int(target)]
			for (holeIndex, passUp) in world.passUps(of: Int(target)).enumerated() where passUp.calledCaseIndex >= 0 {
				places.append(.passedUp(call: target, passUpIndex: Int32(holeIndex)))
			}
			if node.key.leaf == .hole {
				places.append(.hole(owner: visited.variant, hole: target))
			}
			guard node.key.leaf == .none, drafts.buildsInLine(visited) else { continue }
			let callee = world.calls(of: visited.variant)[world.calls(of: visited.variant).startIndex + Int(visited.edge)]
			guard visitedVariants.insert(callee).inserted else { continue }
			for edge in 0..<Int32(world.edges(from: world.declaration(of: callee)).count) {
				levelsToVisit.append(SeamPlacesLevelID(variant: callee, edge: edge))
			}
		}
		return places.uniqued()
	}

	/// The facts of the child a binding of `variant`'s scope builds that decide its declaration before each next property
	/// (`Places.Declaration.beforeNextProperty(of:)`). `nil` for a binding that is no child, and a fill.
	func childFacts(ofBinding property: Property, atVariant variant: VariantID, siblings: Siblings) -> SeamSignature.Places.ChildFacts? {
		let declaration = world.declaration(of: variant)
		let targets = world.edges(from: declaration)
		let edgeFacts = world.edgeFacts(from: Int(declaration))
		guard let edge = siblings.edgeIndexByProperty[property] else { return nil }
		let child = targets[edge]
		let node = world.graph.nodes[Int(child)]
		let facts = edgeFacts[edgeFacts.startIndex + (edge - targets.startIndex)]
		guard !facts.isFill else { return nil }
		// The siblings the child's tree receives only if available, each found by the form it receives, not by a walk of
		// every sibling for each child, which grew with the square of a scope's children.
		var receivedSiblings = [Siblings.Sibling]()
		for received in Set(world.receives.onlyIfAvailableUnwrapped.columns(inRow: Int(child)).map { world.propertyTable[Int($0)] }) {
			receivedSiblings += siblings.byUnwrappedProperty[received] ?? []
		}
		// The siblings that start as carriers and that the child's tree requires, the first two in build order.
		var carriers = [Siblings.Sibling]()
		for required in Set(world.receives.required.columns(inRow: Int(child)).map { world.propertyTable[Int($0)] }) {
			carriers += (siblings.byProperty[required] ?? []).filter(\.isCarrier)
		}
		return SeamSignature.Places.ChildFacts(
			position: Int(facts.buildPosition),
			isBuilder: ScopeGenerator.isBuilder(property),
			loop: facts.loop < 0 ? nil : Int(facts.loop),
			builtType: node.key.leaf == .none ? world.typeTable[Int(world.builtTypes[Int(child)])] : nil,
			isPlace: node.key.leaf == .hole,
			receivesOnlyIfAvailable: receivedSiblings.sorted(by: Siblings.Sibling.isBuiltBefore).map(\.property),
			carriers: Array(carriers.sorted(by: Siblings.Sibling.isBuiltBefore).prefix(2).map(\.property)),
		)
	}

	/// What the children of one variant's scope are found by, made once for the scope rather than once per binding:
	/// each edge by its child's property, and the children that are no fill by their property and its unwrapped form.
	struct Siblings {
		init(of variant: VariantID, in world: TypeFactsGraph) {
			let declaration = world.declaration(of: variant)
			let targets = world.edges(from: declaration)
			let edgeFacts = world.edgeFacts(from: Int(declaration))
			for (offset, (target, facts)) in zip(targets, edgeFacts).enumerated() {
				guard let property = world.graph.nodes[Int(target)].property else { continue }
				let edge = targets.startIndex + offset
				// The first edge whose child has the property, as a walk of the edges in order finds it.
				if edgeIndexByProperty[property] == nil {
					edgeIndexByProperty[property] = edge
				}
				guard !facts.isFill else { continue }
				let sibling = Sibling(position: facts.buildPosition, edge: edge, property: property, isCarrier: facts.isCarrier)
				byProperty[property, default: []].append(sibling)
				byUnwrappedProperty[property.asUnwrappedProperty, default: []].append(sibling)
			}
		}

		struct Sibling {
			let position: Int32
			let edge: Int
			let property: Property
			let isCarrier: Bool

			/// Build order, and edge order between two built at one position, the order a stable sort of the edges by position
			/// gives.
			static func isBuiltBefore(_ lhs: Sibling, _ rhs: Sibling) -> Bool {
				(lhs.position, lhs.edge) < (rhs.position, rhs.edge)
			}
		}

		fileprivate(set) var edgeIndexByProperty = [Property: Int]()
		fileprivate(set) var byProperty = [Property: [Sibling]]()
		fileprivate(set) var byUnwrappedProperty = [Property: [Sibling]]()
	}

	/// A binding of `variant`'s scope as the place graph's list holds it, before any next property, with the places of its
	/// buildability, which the cases the graph assembles name. The rows the facts do not give yet keep the walk's defaults.
	/// - Parameter siblings: The children of `variant`'s scope (`Siblings(of:in:)`), which a caller drafting each binding of
	///   one scope makes once.
	func declaration(of binding: TypeFactsWorldBinding, atVariant variant: VariantID, siblings: Siblings) -> (declaration: SeamSignature.Places.Declaration, placesInTree: [SeamPlacesPlaceInTree]) {
		let boundProperty = world.propertyTable[Int(binding.property)]
		// A public mock's root binds what it promotes as the non-optional value it builds (`mockRootBinding(ofChild:of:)`).
		let bindsAtPublicMockRoot = publicMockRoot != nil && variant == rootVariant
		let property = bindsAtPublicMockRoot
			? DependencyTreeGenerator.mockRootBinding(ofChild: boundProperty, isDependencyOfMockedType: { seamDependencyByProperty[boundProperty] != nil })
			: boundProperty
		let buildability = buildability(ofBinding: boundProperty, atVariant: variant, siblings: siblings)
		let child = childFacts(ofBinding: boundProperty, atVariant: variant, siblings: siblings)
		let targets = world.edges(from: world.declaration(of: variant))
		let aliasNode = targets.lazy.map { world.graph.nodes[Int($0)] }.first { $0.property == boundProperty && $0.alias != nil }
		let declaringType = world.typeTable[Int(binding.declaringType)]
		let fieldAccess = access?.access(of: property, declaredBy: declaringType)
		let declaration = SeamSignature.Places.Declaration(
			field: SeamSignature.Hole.Field(
				property: property,
				access: fieldAccess?.level ?? .internal,
				accessCause: fieldAccess?.cause,
				declaringType: declaringType,
				// A public mock's root child is located where the mocked type declares it; one it promotes, nowhere.
				declarationLocation: bindsAtPublicMockRoot
					? seamDependencyByProperty[property]?.declarationLocation
					: binding.declarationLocation < 0 ? nil : world.declarationLocations[Int(binding.declarationLocation)],
				// Only a seam parameter's field is received only if available (`declaration(of:)` of a parameter below), as the
				// tree's path declarations hold it: a value renamed only if available is bound as its optional form.
				isReceivedOnlyIfAvailable: false,
				parameterTakingType: binding.parameterTakingType < 0 ? nil : world.typeTable[Int(binding.parameterTakingType)],
				isSeamParameter: binding.isSeamParameter,
				// A public mock's root binds each received dependency it promotes, among the mocked type's own children.
				isBoundByPublicMockRoot: bindsAtPublicMockRoot && !labelsNotReceivedBySeam.contains(property.label),
			),
			isBoundBeforeNextProperty: child == nil,
			builtAfter: nil,
			reason: .other,
			isForwarded: binding.isForwarded,
			cycleParameterOrigin: nil,
			alias: aliasNode?.aliasFulfillingProperty.map { .init(fulfillingProperty: $0, isSeams: variant == rootVariant) },
			// A public mock's root child that a type of its tree receives is bound from the optional parameter `mock()` takes,
			// which a calling mock passes its own nearest declaration of the label.
			isBoundFromCallersArgument: bindsAtPublicMockRoot && (seamDependencyByProperty[property]?.source.isReceived ?? true),
			isCycleParameter: binding.isCycleParameter,
			isReboundByBuilderFunction: binding.isReboundByBuilderFunction && variant != rootVariant,
			isFieldOfSeamParameter: false,
			fillFieldHiding: nil,
			buildability: buildability.map { .init(labelsHeldAboveSeam: $0.labelsHeldAboveSeam, placesInTree: []) },
		)
		return (child.map(declaration.asChild) ?? declaration, buildability?.placesInTree ?? [])
	}

	/// The receives a public mock binds again at the top of `variant`'s scope, outside every fill, as the type's level carries
	/// them (`DependencyTreeGenerator.receivesBoundAgainOfAnyBuild`): each the nearest declaration of its label beneath,
	/// declared by the receiving type, bound before anything the scope builds. None at the root, nor in a seam's graph.
	func receivesBoundAgainDeclarations(atVariant variant: VariantID) -> [SeamSignature.Places.Declaration] {
		guard variant != rootVariant, let receivesBoundAgainByType = publicMockRoot?.receivesBoundAgainByType else { return [] }
		let instantiable = world.graph.nodes[Int(world.declaration(of: variant))].scope.instantiable
		let declaringType = instantiable.concreteInstantiable
		guard let properties = receivesBoundAgainByType[declaringType] else { return [] }
		return properties.map { property in
			let fieldAccess = access?.access(of: property, declaredBy: declaringType)
			return SeamSignature.Places.Declaration(
				field: SeamSignature.Hole.Field(
					property: property,
					access: fieldAccess?.level ?? .internal,
					accessCause: fieldAccess?.cause,
					declaringType: declaringType,
					declarationLocation: instantiable.dependencies.first { $0.property == property }?.declarationLocation,
					isReceivedOnlyIfAvailable: false,
					parameterTakingType: nil,
					isSeamParameter: false,
				),
				isBoundBeforeNextProperty: true,
				builtAfter: nil,
				reason: .other,
				isForwarded: false,
				cycleParameterOrigin: nil,
				alias: nil,
				isBoundFromCallersArgument: false,
				isCycleParameter: false,
				isReboundByBuilderFunction: false,
				isFieldOfSeamParameter: false,
				fillFieldHiding: nil,
				buildability: nil,
			)
		}
	}

	/// A signature parameter as the root's list holds it: bound before any child, declared where its first receiver
	/// declares it.
	func parameterDeclaration(of parameter: SeamSignature.Parameter) -> SeamSignature.Places.Declaration {
		let firstReceiver = parameter.receivers.first
		let declaringType = firstReceiver?.declaringType ?? seam.concreteInstantiable
		let location = firstReceiver?.declarationLocation ?? seamDependencyByProperty[parameter.property]?.declarationLocation ?? seam.declarationLocation
		return SeamSignature.Places.Declaration(
			field: SeamSignature.Hole.Field(
				property: parameter.property,
				access: parameter.tierAccess,
				accessCause: parameter.accessCause,
				declaringType: declaringType,
				declarationLocation: location,
				isReceivedOnlyIfAvailable: parameter.isOnlyIfAvailable,
				deferral: parameter.deferral,
				isSeamParameter: true,
				isBoundByPublicMockRoot: publicMockRoot != nil,
				// A public mock's root level records its receivers apart (`PublicMockRootLevel.receiversByField`).
				seamParameterOrigin: .init(of: parameter, of: seam, declaringType: declaringType, declarationLocation: location, receivers: publicMockRoot?.receiversByField[parameter.property]),
			),
			isBoundBeforeNextProperty: true,
			builtAfter: nil,
			reason: .other,
			isForwarded: false,
			cycleParameterOrigin: nil,
			alias: nil,
			isBoundFromCallersArgument: false,
			isCycleParameter: false,
			isReboundByBuilderFunction: false,
			isFieldOfSeamParameter: false,
			fillFieldHiding: nil,
			buildability: nil,
		)
	}
}

/// What decides whether a type above the seam can build a declaration's tree (`Places.Buildability`), with its places as
/// the facts name them.
struct SeamPlacesDraftedBuildability: Equatable, Sendable {
	let labelsHeldAboveSeam: [String]
	let placesInTree: [SeamPlacesPlaceInTree]
}

/// A place a declaration's tree holds or passes up.
enum SeamPlacesPlaceInTree: Hashable, Sendable {
	/// A hole, by the variant of the scope that declares it and its node.
	case hole(owner: VariantID, hole: DeclarationID)
	/// A hole of a called seam the call passes up, by the call's node and the hole's position among its pass-ups.
	case passedUp(call: DeclarationID, passUpIndex: Int32)
}

/// What a public mock's root binds that its graph's root level reads: each parameter's receivers, which the root level
/// records apart (`DependencyTreeGenerator.PublicMockRootLevel.receiversByField`).
struct SeamPlacesPublicMockRoot {
	let receiversByField: [Property: [SeamSignature.Receiver]]
	/// The labels no child of the root declares: those `mock()` names apart (`PublicMockRootLevel.NamesApart.labels`) and
	/// its parameters', which the root level holds first.
	let labelsNoRootChildDeclares: Set<String>
	/// The receives the mock binds again in any build of each type outside every fill, by type, in the type's declaration
	/// order (`DependencyTreeGenerator.receivesBoundAgainOfAnyBuild`), read from the tree until the facts find them.
	let receivesBoundAgainByType: [TypeDescription: [Property]]
}

/// What proves the access of the fields a seam's graph lists: the type access proof of the seam's module, capped at the
/// access of the seam's generated initializer, as the walk proves it (`SeamBuilderParameters.holes(of:)`).
struct SeamPlacesFieldAccess {
	let proof: TypeAccessProof
	let seam: Instantiable
	let instantiables: [TypeDescription: Instantiable]
	/// What the root of a public mock binds, where the graph is a public mock's; `nil` for a seam's.
	var publicMockRoot: SeamPlacesPublicMockRoot?

	/// The access of the seam's generated initializer, which caps every field's.
	var seamTypeAccess: AccessLevel {
		DependencyTreeGenerator.parameterAccess(seam.effectiveTypeAccess)
	}

	/// The access of a field of `property` that `declaringType` declares, and what proves it.
	func access(of property: Property, declaredBy declaringType: TypeDescription?) -> (level: AccessLevel, cause: TypeAccessProof.Cause?) {
		let declaringModuleName = declaringType.flatMap { instantiables[$0]?.moduleName }
		let access = proof.access(ofParameterTyped: property.typeDescription, mentionedFrom: .declaration(seam), admittedModules: Set([seam.moduleName, declaringModuleName]))
		return (min(access.level, seamTypeAccess), access.cause)
	}

	/// The access of the builder of a place of `property` that `ownerType` holds: its type's, as the field of a type its
	/// owner's module declares, no wider than the seam's type.
	func builderAccess(ofPlace property: Property, ownedBy ownerType: TypeDescription) -> SeamSignature.Places.Case.Access {
		let access = access(of: property, declaredBy: ownerType)
		return SeamSignature.Places.Case.Access(level: access.level, cause: access.cause)
	}

	/// What decides the access of the builder this seam passes up for a called seam's hole (`builderAccess(passingUp:)`).
	struct PassedUpBuilder: Equatable {
		/// The called seam's scope, which the builder takes.
		let scopeSeamType: TypeDescription
		/// The place's type, which the builder returns.
		let placeType: TypeDescription
		/// The module that declares the hole's owner.
		let ownerModuleName: String?
	}

	/// The builder this seam passes up for `hole`, a called seam's.
	func passedUpBuilder(of hole: SeamSignature.Hole) -> PassedUpBuilder {
		PassedUpBuilder(scopeSeamType: hole.scopeSeamType, placeType: hole.property.typeDescription, ownerModuleName: instantiables[hole.ownerType]?.moduleName)
	}

	/// The access of `builder`: a function from the called seam's scope to the place's type, which the hole's owner's
	/// module declares, no wider than the seam's type.
	func builderAccess(passingUp builder: PassedUpBuilder) -> SeamSignature.Places.Case.Access {
		let access = proof.access(
			ofParameterTyped: .closure(arguments: [builder.scopeSeamType], isAsync: false, doesThrow: false, returnType: builder.placeType),
			mentionedFrom: .declaration(seam),
			admittedModules: Set([seam.moduleName, builder.ownerModuleName]),
		)
		return SeamSignature.Places.Case.Access(level: min(access.level, seamTypeAccess), cause: access.cause)
	}
}
