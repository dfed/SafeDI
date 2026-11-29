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
	/// The claim of `declaration` as a hole its scope declares, `nil` for any other node. A hole's place is its own
	/// node's, so it discharges the refusal of a hole (`renameOrHole`). A hole beside a sibling on a cycle is refused: a
	/// cycle-closing scope beneath that sibling can rename the hole's builder function apart
	/// (`ScopeGenerator.builderFunctionNames(for:enclosingFunctionNames:)`), which the cycle stage decides. One the tree
	/// reaches along more than one path has a place for each path (`NodeRecords+SeamHolePaths.swift`), which the walk
	/// refuses only in a world with a cycle (`holeOnSeveralPaths`). A hole is never a member of a loop of builders: it
	/// receives nothing.
	static func seamHoleClaim(of declaration: DeclarationID, in world: some NodeRecordSources) -> NodeRecordClaim? {
		guard world.kind(of: declaration) == .hole else { return nil }
		var refusals = [NodeRecordRefusal]()
		let besideACycle = world.parents(of: declaration).contains { parent in
			world.edgeFacts(from: parent.parent).contains { world.isOnCycle($0.child) || $0.isCallEdge }
		}
		if besideACycle {
			refusals.append(.cycle)
		}
		if routeFacts(of: declaration, in: world).passesAWrapper {
			refusals.append(.holeInWrapper)
		}
		return NodeRecordClaim(kind: .seamHole, discharges: [.renameOrHole], refusals: refusals)
	}

	/// Whether `declaration`, a hole, is reached along more than one path from the world's root: some node from it up to
	/// the root has more than one parent.
	static func isReachedAlongSeveralPaths(_ declaration: DeclarationID, in world: some NodeRecordSources) -> Bool {
		!routeFacts(of: declaration, in: world).isOnePath
	}

	/// Whether every node from `declaration`, a hole, up to the world's root has one parent, and whether the hole is held
	/// in, or a path to it passes, a wrapper but an `Instantiator`: an erased, lazy or `@Sendable` one, whose builder
	/// function binds the route's payloads apart. A hole reached along several paths visits each node above it once.
	private static func routeFacts(of declaration: DeclarationID, in world: some NodeRecordSources) -> (isOnePath: Bool, passesAWrapper: Bool) {
		var passesAWrapper = world.property(of: declaration).map { !isPlain($0.propertyType) } ?? false
		var isOnePath = true
		var nodes = [declaration]
		var isVisited: Set<DeclarationID> = [declaration]
		while let node = nodes.popLast() {
			guard node != world.rootDeclaration else { continue }
			let parents = world.parents(of: node)
			if parents.count != 1 {
				isOnePath = false
			}
			for parent in parents where isVisited.insert(parent.parent).inserted {
				if parent.parent != world.rootDeclaration, world.isErased(parent.parent) || !isPlain(world.kind(of: parent.parent)) {
					passesAWrapper = true
				}
				nodes.append(parent.parent)
			}
		}
		return (isOnePath, passesAWrapper)
	}

	private static func isPlain(_ propertyType: Property.PropertyType) -> Bool {
		switch propertyType {
		case .constant, .instantiator:
			true
		case .erasedInstantiator, .sendableInstantiator, .sendableErasedInstantiator, .lazilyInstantiated, .sendableLazilyInstantiated:
			false
		}
	}

	private static func isPlain(_ kind: TypeFactsKind) -> Bool {
		switch kind {
		case .constant, .instantiator:
			true
		case .sendableInstantiator, .erasedInstantiator, .sendableErasedInstantiator, .lazy, .sendableLazy, .alias, .hole:
			false
		}
	}

	/// The place of `declaration`, a hole: its site's code, as a seam's tree writes it (`HoleSitePlaces`), from the site and
	/// what the tree binds at its path, which `seamHoles` holds by path (`pathFacts(of:in:rootLazilyInstantiatedInstanceProperties:)`).
	/// The place is text, one alias record for the site and one for each payload bound before it, so it is held as a place,
	/// not as one `PlaceRecord`.
	static func seamHolePlace(
		of declaration: DeclarationID,
		in world: some NodeRecordSources,
		seamHoles: SeamHoles,
		rootLazilyInstantiatedInstanceProperties: Set<Property>,
	) -> GeneratedCode {
		let (sitePath, lazilyInstantiatedInstanceProperties) = pathFacts(of: declaration, in: world, rootLazilyInstantiatedInstanceProperties: rootLazilyInstantiatedInstanceProperties)
		return seamHolePlace(of: declaration, in: world, seamHoles: seamHoles, at: sitePath, readingInstancesOf: lazilyInstantiatedInstanceProperties)
	}

	/// The place of `declaration`, a hole, at the site `sitePath`, reading `lazilyInstantiatedInstanceProperties` as the
	/// instances of the `LazilyInstantiated` properties the scopes above it hold: the place of one of its paths.
	static func seamHolePlace(
		of declaration: DeclarationID,
		in world: some NodeRecordSources,
		seamHoles: SeamHoles,
		at sitePath: [Property],
		readingInstancesOf lazilyInstantiatedInstanceProperties: Set<Property>,
	) -> GeneratedCode {
		let carrierSite = seamHoles.carrierSite(at: sitePath)
		// A hole is a leaf its scope declares, built as its property (`TypeFactsDeclaration.init(leafOf:...)`).
		return world.property(of: declaration).map { property in
			HoleSitePlaces.place(
				of: property,
				at: seamHoles.site(at: sitePath),
				routeMembers: seamHoles.routeMembers(at: sitePath),
				functionName: nil,
				valuesBindings: carrierSite?.formations ?? [],
				carrierUse: carrierSite?.use,
				readingInstancesOf: lazilyInstantiatedInstanceProperties,
				loopBindsPayloads: false,
			)
		} ?? .empty
	}

	/// The place of a node built on the route to a hole's place, `builtPlace`, after the payloads the seam's tree binds just
	/// before building it (`SeamHoles.valuesBindings(at:)`), each a place of its own, as a scope's place is written
	/// (`HoleSitePlaces.valuesBindingPlaces(of:readingInstancesOf:)`); `builtPlace` alone off every route.
	static func placeOnRouteToHole(
		_ builtPlace: GeneratedCode,
		of declaration: DeclarationID,
		in world: some NodeRecordSources,
		seamHoles: SeamHoles,
		rootLazilyInstantiatedInstanceProperties: Set<Property>,
	) -> GeneratedCode {
		let (path, lazilyInstantiatedInstanceProperties) = pathFacts(of: declaration, in: world, rootLazilyInstantiatedInstanceProperties: rootLazilyInstantiatedInstanceProperties)
		return placeOnRouteToHole(builtPlace, seamHoles: seamHoles, at: path, readingInstancesOf: lazilyInstantiatedInstanceProperties)
	}

	/// The place of a node built at `path`, after the payloads the seam's tree binds just before building it there, read
	/// with `lazilyInstantiatedInstanceProperties` as the instances the scopes above it hold: the place of one of its paths.
	static func placeOnRouteToHole(
		_ builtPlace: GeneratedCode,
		seamHoles: SeamHoles,
		at path: [Property],
		readingInstancesOf lazilyInstantiatedInstanceProperties: Set<Property>,
	) -> GeneratedCode {
		guard let bindingPlaces = HoleSitePlaces.valuesBindingPlaces(of: seamHoles.valuesBindings(at: path), readingInstancesOf: lazilyInstantiatedInstanceProperties) else { return builtPlace }
		return .sequence(bindingPlaces + [builtPlace])
	}

	/// The properties from the world's root to `declaration`'s, by each node's first parent, and what the scope that builds
	/// it holds only as the instance of a `LazilyInstantiated`: each scope on the path hides what its declarations shadow and
	/// adds what it declares lazily, as a scope's generator hands its children (`ScopeGeneratorUnderConstruction`'s
	/// `childLazilyInstantiatedInstanceProperties`). A hole reached along several paths, and each node on its routes, is
	/// placed once for each path (`NodeRecords+SeamHolePaths.swift`), since the names a route binds follow its path; any
	/// other node binds nothing, so the first path the world reaches it by is read, and no other is walked.
	private static func pathFacts(
		of declaration: DeclarationID,
		in world: some NodeRecordSources,
		rootLazilyInstantiatedInstanceProperties: Set<Property>,
	) -> (path: [Property], lazilyInstantiatedInstanceProperties: Set<Property>) {
		var path = [Property]()
		var scopesAbove = [DeclarationID]()
		var node = declaration
		while node != world.rootDeclaration, let property = world.property(of: node), let parent = world.parents(of: node).first {
			path.append(property)
			node = parent.parent
			scopesAbove.append(node)
		}
		var lazilyInstantiatedInstanceProperties = rootLazilyInstantiatedInstanceProperties
		for scopeNode in scopesAbove.reversed() {
			lazilyInstantiatedInstanceProperties = Self.lazilyInstantiatedInstanceProperties(handedBy: world.scope(of: scopeNode), holding: lazilyInstantiatedInstanceProperties)
		}
		return (path.reversed(), lazilyInstantiatedInstanceProperties)
	}

	/// What `scope` hands its children as the instances of `LazilyInstantiated` properties, where the scopes above it hand
	/// it `instanceProperties`: it hides what its declarations shadow and adds what it declares lazily.
	static func lazilyInstantiatedInstanceProperties(handedBy scope: ConstructionScope, holding instanceProperties: Set<Property>) -> Set<Property> {
		instanceProperties
			.filter { !scope.declaredLabels.contains($0.label) }
			.union(scope.declaredLazilyInstantiatedInstanceProperties)
	}
}
