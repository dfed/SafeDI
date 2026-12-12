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

/// One place of a node of a seam's world on a route to a hole the tree reaches along several paths: the node's variant
/// and the first of the seam's own sites beneath it on that path (`SeamSiteID`), which the site's path decides. The key
/// the per-site readers share, so a signature that stores one hole per case removes these places with theirs.
struct SeamHolePathPlace: Hashable {
	let variant: VariantID
	let site: SeamSiteID
}

/// A place a walk of `NodeRecords.placesOfHolesOnSeveralPaths` made of a variant on one path, its record on that path, and
/// the payloads the seam's tree binds just before building it there (`SeamHoles.valuesBindings(at:)`), which a mock's body
/// writes before the place it makes of the variant's record, as it writes those of a variant placed once
/// (`payloadPlacesBeforeVariant`): empty where `place` holds them. The body writing them hands the names apart it passes
/// the constructions of its own node. A mock's body makes its place of the path's record, not of the variant's, which is
/// its first path's, where every hole the path leads to is at a site of the signature (`isOnSiteOfSignature`): a node built both by
/// the root and inside a cycle's `@Sendable` function reads, at the cycle's place, the struct of the cycle's route, of the
/// `@Sendable` family, never the root's. A path that goes round a cycle again leads to a hole at no site, so nothing binds
/// the hole's value along it: its place is made of the variant's record, whose functions the tree re-enters there.
struct PlaceOnPath {
	let place: GeneratedCode
	/// The record `place` is made of, before it is resolved for its first parent's body, which a body that hands other
	/// overrides resolves to its own (`NodeRecords.mockPlace`).
	let record: PlaceRecord?
	/// Whether every hole the path leads to is at a site the signature holds, so that the place's record binds what the
	/// path's tree binds.
	var isOnSiteOfSignature = false
	let payloadsBefore: (_ namesReadApart: [Property: String]) -> [GeneratedCode]
}

extension NodeRecords {
	/// The holes the walk from the root places along more than one path, and the seam calls of `seamCallsPlacedPerPath` it
	/// does: the sum of the paths to each of their variants along the bodies' places. A call that closes a cycle places
	/// nothing: it calls the function of a place above it, whose text every level of the cycle shares, so a hole beneath
	/// that place is one place however often the cycle re-enters it. Each count stops at two, so the walk is linear in the
	/// bodies' entries.
	/// - Parameters:
	///   - postOrder: Every variant the walk from the root reaches but the root, each after the places its body holds.
	///   - seamCallsPlacedPerPath: The seam calls whose read of the struct they pass up is each path's
	///     (`SeamCallRoutes.callsPlacedPerPath`).
	static func holesPlacedOnSeveralPaths(entries: [[BodyEntry]], postOrder: [VariantID], kinds: [NodeRecordKind], seamCallsPlacedPerPath: Set<DeclarationID>, in world: some NodeRecordSources & NodeRecordRootBody & NodeRecordVariantCount) -> Set<DeclarationID> {
		var pathCounts = [UInt8](repeating: 0, count: world.variantCount)
		pathCounts[Int(world.rootVariant)] = 1
		var pathCountsByHole = [DeclarationID: UInt8]()
		for variant in [world.rootVariant] + postOrder.reversed() {
			let pathCount = pathCounts[Int(variant)]
			for case let .place(callee) in entries[Int(variant)] {
				pathCounts[Int(callee)] = min(2, pathCounts[Int(callee)] + pathCount)
			}
			let declaration = world.declaration(of: variant)
			guard kinds[Int(declaration)] == .seamHole || seamCallsPlacedPerPath.contains(declaration) else { continue }
			pathCountsByHole[declaration] = min(2, pathCountsByHole[declaration, default: 0] + pathCount)
		}
		return Set(pathCountsByHole.compactMap { $0.value > 1 ? $0.key : nil })
	}

	/// Which variants are placed once for each path the tree reaches them along (`placesOfHolesOnSeveralPaths`): a hole
	/// in `holesOnSeveralPaths`, and every variant whose body holds the place of one such variant. `nil` where no hole is
	/// reached along several paths. A variant on a cycle is placed per path as any other: each of its places declares the
	/// cycle's function, which the calls beneath it that close the cycle call, as the tree declares one on each path.
	/// - Parameter postOrder: Every variant the walk from the root reaches but the root, each after the places its body holds.
	static func variantsPlacedPerPath(
		holesOnSeveralPaths: Set<DeclarationID>,
		entries: [[BodyEntry]],
		postOrder: [VariantID],
		in world: some NodeRecordSources & NodeRecordRootBody & NodeRecordVariantCount,
	) -> [Bool]? {
		guard !holesOnSeveralPaths.isEmpty else { return nil }
		var isPlacedPerPath = [Bool](repeating: false, count: world.variantCount)
		for variant in postOrder + [world.rootVariant] {
			isPlacedPerPath[Int(variant)] = holesOnSeveralPaths.contains(world.declaration(of: variant)) || entries[Int(variant)].contains { entry in
				switch entry {
				case let .place(callee):
					isPlacedPerPath[Int(callee)]
				case .closer:
					false
				}
			}
		}
		// A variant whose call closes a cycle on a place made per path is made per path too, with every variant between it
		// and that place: each path's call hands the function of its own path's place what that place takes there
		// (`structsReadOnPath`), as 2.4.6 writes each path's function.
		for variant in postOrder where !isPlacedPerPath[Int(variant)] {
			isPlacedPerPath[Int(variant)] = entries[Int(variant)].contains { entry in
				switch entry {
				case let .place(callee), let .closer(closingOn: callee, building: _):
					isPlacedPerPath[Int(callee)]
				}
			}
		}
		return isPlacedPerPath
	}

	/// The root's body where some hole is reached along several paths: a walk from the root down only the variants placed
	/// per path (`variantsPlacedPerPath`) makes each of their places once for each path the tree reaches it along, as the
	/// tree builds it there, from the site at the end of the path and the payloads bound along it, keyed by the variant and
	/// the first site beneath it (`SeamHolePathPlace`). Every other variant keeps its one place.
	/// The work is one place for each of the tree's sites of such a hole, and one for each node of the tree on a route to
	/// one, which the tree builds too.
	/// - Parameters:
	///   - edgeOffsets: The offsets of the edges of a variant's declaration (`NodeRecordSources.edges(from:)`) that the
	///     entries of its body follow, one for each entry, in the entries' order.
	///   - makePlace: The place of a variant at the path given, from its body's places by variant, and what the scopes
	///     above it hold as the instances of `LazilyInstantiated` properties; for a hole, its site's code.
	///   - rootBody: The root's body, from its body's places by variant.
	/// - Throws: What `makePlace` and `rootBody` throw.
	static func placesOfHolesOnSeveralPaths<RootBody>(
		isPlacedPerPath: [Bool],
		entries: [[BodyEntry]],
		edgeOffsets: (_ variant: VariantID) -> [Int],
		kinds: [NodeRecordKind],
		seamHoles: SeamHoles,
		heldInstanceProperties: HeldInstanceProperties,
		in world: some NodeRecordSources & NodeRecordRootBody & NodeRecordVariantCount & NodeRecordCallSources & NodeRecordCycleFacts,
		makePlace: (_ variant: VariantID, _ childPlaces: [VariantID: PlaceOnPath], _ sitePath: [Property], _ instancePropertiesAbove: Set<Property>) throws -> (place: PlaceOnPath, record: PlaceRecord?, escaping: Set<TypeDescription>),
		placed: (_ variant: VariantID, _ record: PlaceRecord?, _ escaping: Set<TypeDescription>) -> Void,
		entered: (_ variant: VariantID, _ structsBoundAbove: [Property]) -> Void,
		rootBody: (_ childPlaces: [VariantID: PlaceOnPath]) throws -> RootBody,
	) throws -> RootBody {
		// Each own site's key by its path, its position in the order the tree reaches the sites, keyed once for the walk.
		var siteIDBySitePath = [[Property]: SeamSiteID]()
		for (ordinal, sitePath) in seamHoles.sitePathsInWalkOrder.enumerated() where siteIDBySitePath[sitePath] == nil {
			siteIDBySitePath[sitePath] = SeamSiteID(ordinal: Int32(ordinal))
		}
		var unsitedPathCount: Int32 = 0
		func siteID(of sitePath: [Property]) -> SeamSiteID {
			if let site = siteIDBySitePath[sitePath] {
				return site
			} else {
				let site = SeamSiteID(ordinal: Int32(seamHoles.sitePathsInWalkOrder.count) + unsitedPathCount)
				unsitedPathCount += 1
				siteIDBySitePath[sitePath] = site
				return site
			}
		}
		var placesBySite = [SeamHolePathPlace: PlaceOnPath]()
		var holePlaceCount = 0
		var isPlacedOnce = [Bool](repeating: false, count: world.variantCount)
		func childPlaces(of frame: SeamHolePathFrame) -> [VariantID: PlaceOnPath] {
			frame.childSites.reduce(into: [:]) { places, child in
				places[child.key] = placesBySite[SeamHolePathPlace(variant: child.key, site: child.value)]
			}
		}
		var sitePath = [Property]()
		var stack = [SeamHolePathFrame]()
		// The variant the entry at `entryIndex` of `frame`'s body places, where it is placed per path, entered beneath `frame`.
		func enter(entryAt entryIndex: Int, beneath frame: SeamHolePathFrame) {
			guard case let .place(callee) = entries[Int(frame.variant)][entryIndex], isPlacedPerPath[Int(callee)] else { return }
			let sitePathCount = sitePath.count
			// Every node a call reaches is built as a property: the root is called by none. The path follows the entry's own
			// edge (`pathEdgeOffsets`), never the first edge that reaches its variant: two fills of one call that read the same
			// declarations are one variant.
			if let property = world.property(of: world.declaration(of: callee)) {
				let edgeOffset = frame.pathEdgeOffsets[entryIndex]
				sitePath += sitePathSegment(to: world.declaration(of: callee), building: property, from: world.declaration(of: frame.variant), in: world, isEdge: { $0 == edgeOffset })
			}
			// The structs the place's member calls read that a place above it on this path binds, rather than the seam's
			// builders: each path's place reads its own path's (`entered`).
			let bindings = seamHoles.memberCallsInsideFunction(at: sitePath)
			let namesBoundHere = Set(bindings.map(\.bindingName))
			var structsBoundAbove = [Property]()
			for binding in bindings where !namesBoundHere.contains(binding.memberCall.parentName) && !structsBoundAbove.contains(where: { $0.label == binding.memberCall.parentName }) {
				if let type = stack.lazy.reversed().compactMap({ $0.structsBound[binding.memberCall.parentName] }).first {
					structsBoundAbove.append(Property(label: binding.memberCall.parentName, typeDescription: type))
				}
			}
			entered(callee, structsBoundAbove)
			stack.append(SeamHolePathFrame(
				variant: callee,
				pathEdgeOffsets: pathEdgeOffsets(ofEntriesFollowing: edgeOffsets(callee), from: world.declaration(of: callee), in: world),
				sitePathCount: sitePathCount,
				structsBound: Dictionary(bindings.map { ($0.bindingName, $0.boundType) }, uniquingKeysWith: { first, _ in first }),
				instancePropertiesAbove: lazilyInstantiatedInstanceProperties(
					handedBy: world.scope(of: world.declaration(of: frame.variant)),
					takingCycleParameters: heldInstanceProperties.cycleParameters(ofVariant: frame.variant),
					holding: frame.instancePropertiesAbove,
				),
			))
		}
		// The site a hole's place on `path` is: the path itself where the signature holds it, and otherwise the site the
		// seam's tree builds there. A variant's body is shared by every place of it, so a body walked first where no place
		// of a cycle's member is above it builds that member again where a later path holds a place of it above: today's
		// tree, and the signature's sites (`SeamSiteWalk`), close the cycle on that place there, and re-enter its function.
		// The path is cut back to the place each member re-entered closes on, which reads the same payloads every lap: the
		// one function the records build the member with again holds them as the parameters the place above reads them by.
		let sitePathsOfSignature = Set(seamHoles.sitePathsInWalkOrder)
		func siteHeld(onPath path: [Property], beneath frames: [SeamHolePathFrame], hole: SeamHolePathFrame) -> [Property] {
			guard !sitePathsOfSignature.contains(path) else { return path }
			var kept = [Int]()
			for index in frames.indices {
				let declaration = world.declaration(of: frames[index].variant)
				if world.isOnCycle(declaration), let closedOn = kept.lastIndex(where: { world.cycle(of: world.declaration(of: frames[$0].variant)) == world.cycle(of: declaration) }) {
					kept.removeSubrange((closedOn + 1)...)
				} else {
					kept.append(index)
				}
			}
			let reducedPath = kept.flatMap { index in
				path[frames[index].sitePathCount..<(index + 1 < frames.count ? frames[index + 1].sitePathCount : hole.sitePathCount)]
			} + path[hole.sitePathCount...]
			return sitePathsOfSignature.contains(reducedPath) ? reducedPath : path
		}
		var root = SeamHolePathFrame(variant: world.rootVariant, pathEdgeOffsets: pathEdgeOffsets(ofEntriesFollowing: edgeOffsets(world.rootVariant), from: world.rootDeclaration, in: world), instancePropertiesAbove: heldInstanceProperties.root)
		for entryIndex in entries[Int(world.rootVariant)].indices {
			enter(entryAt: entryIndex, beneath: root)
			while let top = stack.last {
				if top.next < entries[Int(top.variant)].count {
					stack[stack.count - 1].next += 1
					enter(entryAt: top.next, beneath: top)
					continue
				}
				stack.removeLast()
				let isHole = kinds[Int(world.declaration(of: top.variant))] == .seamHole
				// A hole is keyed by its site, and any other place by the first site beneath it. A hole no site of the
				// signature holds, as in a root's world that is no seam's, is keyed by its path, after the sites, and so is
				// one the records reach on a path the tree re-enters a function on, whose place is the site it re-enters
				// (`siteHeld(onPath:beneath:hole:)`), made with what its own path holds.
				let placeSitePath = isHole ? siteHeld(onPath: sitePath, beneath: stack, hole: top) : sitePath
				let site = (isHole ? nil : top.firstSite) ?? siteID(of: sitePath)
				let made = try makePlace(top.variant, childPlaces(of: top), placeSitePath, top.instancePropertiesAbove)
				// A hole's path leads to a site where the signature holds one there; any other place's where every hole's beneath does.
				let leadsOnlyToSites = isHole ? seamHoles.site(at: sitePath) != nil : top.leadsOnlyToSites
				var placeOnPath = made.place
				placeOnPath.isOnSiteOfSignature = leadsOnlyToSites
				placesBySite[SeamHolePathPlace(variant: top.variant, site: site)] = placeOnPath
				holePlaceCount += isHole ? 1 : 0
				// The variant's record is its first path's, as the place its declaration's first parent builds is.
				if !isPlacedOnce[Int(top.variant)] {
					isPlacedOnce[Int(top.variant)] = true
					placed(top.variant, made.record, made.escaping)
				}
				sitePath.removeSubrange(top.sitePathCount...)
				if let parent = stack.indices.last {
					stack[parent].childSites[top.variant] = site
					stack[parent].leadsOnlyToSites = stack[parent].leadsOnlyToSites && leadsOnlyToSites
					stack[parent].firstSite = min(stack[parent].firstSite ?? site, site)
				} else {
					root.childSites[top.variant] = site
				}
			}
		}
		GenerationWork.record(holePlaceCount, by: .placingHolesOnSeveralPaths)
		GenerationWork.record(placesBySite.count - holePlaceCount, by: .placingRoutesToHolesOnSeveralPaths)
		return try rootBody(childPlaces(of: root))
	}

	/// The edge whose path each entry of `parent`'s body takes, by entry, where `edgeOffsets` are the edges the entries
	/// follow: the entry's own, or, for a fill of a place of a case nested by type, the edge of the case's first fill, the
	/// one that writes the case's code (`Scope.Fill.emitsCode`), at whose path the signature holds the places inside it.
	private static func pathEdgeOffsets(ofEntriesFollowing edgeOffsets: [Int], from parent: DeclarationID, in world: some NodeRecordVariantFacts) -> [Int] {
		let scope = world.scope(of: parent)
		// A call's fills are its edges after its properties', in the order of its fill arguments.
		var caseKeyByFillOrdinal = [String?]()
		for case let .fill(hole, _, _) in scope.holeArguments {
			caseKeyByFillOrdinal.append(hole.enumPlace == nil ? nil : hole.fillCaseKey)
		}
		func caseKey(ofEdge edgeOffset: Int) -> String? {
			let fillOrdinal = edgeOffset - scope.propertiesToGenerate.count
			return caseKeyByFillOrdinal.indices.contains(fillOrdinal) ? caseKeyByFillOrdinal[fillOrdinal] : nil
		}
		var firstEdgeOffsetByCaseKey = [String: Int]()
		for edgeOffset in edgeOffsets {
			if let caseKey = caseKey(ofEdge: edgeOffset) {
				firstEdgeOffsetByCaseKey[caseKey] = min(firstEdgeOffsetByCaseKey[caseKey] ?? edgeOffset, edgeOffset)
			}
		}
		return edgeOffsets.map { edgeOffset in caseKey(ofEdge: edgeOffset).flatMap { firstEdgeOffsetByCaseKey[$0] } ?? edgeOffset }
	}

	/// A place the walk of `placesOfHolesOnSeveralPaths` is making: its variant, the edge whose path each entry of its body
	/// takes, the next entry of its body to walk, what the scopes above it hold as the instances of `LazilyInstantiated`
	/// properties, the sites of its children's places, and the first site beneath it.
	private struct SeamHolePathFrame {
		let variant: VariantID
		/// The offset of the edge whose path each entry of the place's body takes, by entry (`pathEdgeOffsets`).
		let pathEdgeOffsets: [Int]
		var next = 0
		/// How many properties lead to the place's parent.
		var sitePathCount = 0
		/// The types of the structs the place's member calls bind, by name.
		var structsBound = [String: TypeDescription]()
		let instancePropertiesAbove: Set<Property>
		var childSites = [VariantID: SeamSiteID]()
		var firstSite: SeamSiteID?
		/// Whether every hole beneath the place on this path is at a site the signature holds (`PlaceOnPath.isOnSiteOfSignature`).
		var leadsOnlyToSites = true
	}
}
