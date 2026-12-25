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

/// The ways that lead through a library's types to the places a call of the library passes builders for, worked out from
/// the types' own declarations. A library's file lists each place once, by the first way its tree reaches it, so what names
/// or draws the other ways reads them here: an error, which names the shortest, and the DOT graph, which draws every one.
struct SeamPlaceWays {
	/// - Parameters:
	///   - instantiables: The declarations the calling module sees, by each type they fulfill.
	///   - viewInstantiablesByModuleName: The declarations it reads only through another module's view, by module, which a
	///     way may lead through.
	///   - signatures: The signature of each library type whose initializer the module calls or generates, which tells the
	///     places of the library's own tree from the properties the library builds.
	init(instantiables: [TypeDescription: Instantiable], viewInstantiablesByModuleName: [String: [Instantiable]], signatures: [SeamSignature]) {
		self.instantiables = instantiables
		var placesByLibrary = [TypeDescription: Set<Place>]()
		for signature in signatures {
			placesByLibrary[signature.seamType] = Set(signature.holes.map(Place.init))
		}
		self.placesByLibrary = placesByLibrary
		var viewInstantiableByType = [TypeDescription: Instantiable]()
		for instantiable in viewInstantiablesByModuleName.sorted(by: { $0.key < $1.key }).flatMap(\.value) where !instantiable.mockOnly {
			for type in instantiable.instantiableTypes where viewInstantiableByType[type] == nil {
				viewInstantiableByType[type] = instantiable
			}
		}
		self.viewInstantiableByType = viewInstantiableByType
	}

	/// The types on the shortest way from `seamType` to the place of `hole`, `seamType` left out and the place's owner last,
	/// the first in declaration order among equally short ones, and whether another way leads there; `nil` where the types
	/// the module reads lead to no such place. A loop that leads from the owner back up the way is no other way. Work: each
	/// type once, and each once more for the question whether there is another way.
	func shortestWay(from seamType: TypeDescription, to hole: SeamSignature.Hole) -> (types: [TypeDescription], isOnlyWay: Bool)? {
		let start = Stop(type: seamType, seamType: seamType)
		let end = Stop(type: hole.ownerType, seamType: hole.scopeSeamType)
		var stepBefore = [Stop: Stop]()
		var stepsByStop = [Stop: [Stop]]()
		var visited: Set = [start]
		var pending = [start]
		var next = 0
		while next < pending.count {
			let stop = pending[next]
			next += 1
			let steps = steps(from: stop, inTreeOf: seamType).compactMap { $0.isPlace ? nil : $0.stop }
			stepsByStop[stop] = steps
			for step in steps where visited.insert(step).inserted {
				stepBefore[step] = stop
				pending.append(step)
			}
		}
		guard visited.contains(end) else { return nil }
		var way = [end]
		while let before = way.last.flatMap({ stepBefore[$0] }) {
			way.append(before)
		}
		way.reverse()
		return (way.dropFirst().map(\.type), !leavesAndComesBack(way, stepsByStop: stepsByStop))
	}

	/// A way to a place through a declaration that the place's fill builds again, which closes a cycle on it.
	struct ClosedWay {
		/// The properties on the way, from the library whose tree holds the place to the place itself.
		let declaredPath: [SeamSignature.Hole.DeclaredProperty]
		/// Whether no other way leads to the place.
		let isOnlyWay: Bool
		/// Every declaration on some way that a cycle closing here repeats: of one label and type, each by another owner, the
		/// one `declaredPath` leads through first.
		let closedOnDeclarations: [SeamSignature.Hole.DeclaredProperty]
	}

	/// A shortest way to the place of `hole` in the tree of the library that declares it, through a property that builds
	/// `declaration` as cycle validation sees it, or `nil` where none leads there without building a declaration twice, or
	/// where the place stands in a fill that library makes, whose ways the library's own types don't show.
	///
	/// The shortest way to the declaration and from it on, where one of the two can be the shortest and the other keep clear
	/// of it: a way where both have to give way isn't found. Work: a few walks of the library's types.
	func closedWay(to hole: SeamSignature.Hole, through declaration: ScopeGenerator.BuiltDeclaration) -> ClosedWay? {
		let identity = declaration.identity
		guard let way = steps(to: hole, through: identity) else { return nil }
		let start = Stop(type: hole.scopeSeamType, seamType: hole.scopeSeamType)
		var stepsByStop = [Stop: [Stop]]()
		var visited: Set = [start]
		var pending = [start]
		var next = 0
		var repeated = [Step]()
		while next < pending.count {
			let stop = pending[next]
			next += 1
			let steps = steps(from: stop, inTreeOf: start.type).filter { !$0.isPlace }
			stepsByStop[stop] = steps.compactMap(\.stop)
			for step in steps where step.stop.map({ visited.insert($0).inserted }) == true || step.identity == identity {
				if step.identity == identity {
					repeated.append(step)
				}
				if let next = step.stop, stepsByStop[next] == nil {
					pending.append(next)
				}
			}
		}
		// The declaration leads to the place from each of its owners, but one that only the place's own loop leads to is on no way.
		let closedOn = way.filter { $0.identity == identity }
		repeated.removeAll { owned in steps(to: hole, through: identity, builtBy: owned.owner) == nil }
		return ClosedWay(
			declaredPath: way.map(\.declared),
			isOnlyWay: !leavesAndComesBack(way.map(\.owner), stepsByStop: stepsByStop),
			closedOnDeclarations: (closedOn + repeated).map(\.declared).uniqued(),
		)
	}

	/// The properties of `type`, a type of the tree of `place`'s library, that lead to the place or are it, in declaration
	/// order; none where the types the module reads don't lead from `type` there. One that leads there only through `type`
	/// again, or through a call that builds the library again, is on none of its ways. Work: each type once.
	func properties(of type: TypeDescription, leadingTo place: SeamSignature.Hole.UncarriedDeclaration.PresentedPlace) -> [SeamSignature.Hole.DeclaredProperty] {
		let library = Stop(type: place.seamType, seamType: place.seamType)
		let start = Stop(type: type, seamType: place.seamType)
		let end = Place(owner: Stop(type: place.ownerType, seamType: place.seamType), property: place.property)
		let ownSteps = steps(from: start, inTreeOf: library.type)
		var stopsLeadingTo = [Stop: [Stop]]()
		var leading = [Stop]()
		var visited: Set = [start, library]
		var pending = ownSteps.compactMap { $0.isPlace ? nil : $0.stop }.filter { visited.insert($0).inserted }
		while let stop = pending.popLast() {
			let steps = steps(from: stop, inTreeOf: library.type)
			GenerationWork.record(steps.count, by: .findingSeamWays)
			for step in steps {
				if step.isPlace {
					if step.place == end {
						leading.append(stop)
					}
				} else if let next = step.stop {
					stopsLeadingTo[next, default: []].append(stop)
					if visited.insert(next).inserted {
						pending.append(next)
					}
				}
			}
		}
		var leadingToPlace = Set(leading)
		while let stop = leading.popLast() {
			leading.append(contentsOf: (stopsLeadingTo[stop] ?? []).filter { leadingToPlace.insert($0).inserted })
		}
		return ownSteps.filter { step in
			step.isPlace ? step.place == end : step.stop.map(leadingToPlace.contains) == true
		}.map(\.declared)
	}

	/// What stands above each place that a call fills on the place's other ways, where the fill's tree may build it again.
	func declarationsOnOtherWays() -> DeclarationsOnOtherWays {
		DeclarationsOnOtherWays(ways: self)
	}

	/// The declarations on other ways of the places a module's calls fill. A library's file lists what stands above a place
	/// on the first way there, and a fill that builds a declaration of another way again closes a cycle just the same.
	///
	/// Such a declaration leads to the place, whose fill leads to it: only a fill whose type is on a cycle with the place's
	/// owner is looked at, and in its tree only what is on that cycle. So a module without such a fill does no more than find
	/// the cycles of the types its fills lead to, each type once. A place that many libraries pass up is looked at once.
	struct DeclarationsOnOtherWays {
		init(ways: SeamPlaceWays) {
			self.ways = ways
		}

		/// `hole`, which the type `type` fills, with the declarations that stand above it on its other ways alone and that the
		/// fill's tree builds again (`SeamSignature.Hole.declarationsOnOtherWays`), each with the declaration a lazily
		/// instantiated property's instance is, as `SeamSignature.Hole.fillPropertyStack` holds them.
		mutating func telling(_ hole: SeamSignature.Hole, filledBy type: TypeDescription) -> SeamSignature.Hole {
			findComponents(reachedFrom: type)
			guard let component = componentByType[type], component == componentByType[hole.ownerType] else { return hole }
			let aboveOnFirstWay = Set(zip(hole.fillPropertyStack, hole.fillConcreteTypeStack).map { ScopeGenerator.BuiltDeclaration(property: $0, concreteType: $1).identity })
			let filledPlace = FilledPlace(place: Place(hole), fillType: type, aboveOnFirstWay: aboveOnFirstWay)
			let declarations: [ScopeGenerator.BuiltDeclaration]
			if let found = declarationsByFilledPlace[filledPlace] {
				declarations = found
			} else {
				declarations = self.declarations(above: hole, filledBy: type, onCycle: component, besides: aboveOnFirstWay)
				declarationsByFilledPlace[filledPlace] = declarations
			}
			guard !declarations.isEmpty else { return hole }
			var told = hole
			told.declarationsOnOtherWays = declarations
			return told
		}

		/// A place, the type that fills it, and what stands above the place on the first way there.
		private struct FilledPlace: Hashable {
			let place: Place
			let fillType: TypeDescription
			let aboveOnFirstWay: Set<ScopeGenerator.BuiltDeclaration>
		}

		private let ways: SeamPlaceWays
		private var declarationsByFilledPlace = [FilledPlace: [ScopeGenerator.BuiltDeclaration]]()
		/// The strongly connected component of each type a fill looked at so far leads to, in the graph of what each instantiates.
		private var componentByType = [TypeDescription: Int]()
		private var componentCount = 0
		/// By library, what the types of its tree build, as cycle validation sees it.
		private var declarationsBuiltByLibrary = [TypeDescription: Set<ScopeGenerator.BuiltDeclaration>]()
		/// By library and a declaration its tree builds, the places the shortest way to that declaration leads on to.
		private var placesLedToByLibrary = [TypeDescription: [ScopeGenerator.BuiltDeclaration: Set<Place>]]()

		/// What the tree of the fill `type` builds, on the cycle `component`, that stands above the place of `hole` on some way
		/// and isn't one of `aboveOnFirstWay`.
		private mutating func declarations(above hole: SeamSignature.Hole, filledBy type: TypeDescription, onCycle component: Int, besides aboveOnFirstWay: Set<ScopeGenerator.BuiltDeclaration>) -> [ScopeGenerator.BuiltDeclaration] {
			var declarations = [ScopeGenerator.BuiltDeclaration]()
			var visited: Set = [type]
			var asked = Set<ScopeGenerator.BuiltDeclaration>()
			var pending = [type]
			while let builder = pending.popLast() {
				let steps = ways.steps(from: Stop(type: builder, seamType: builder), inTreeOf: builder)
				GenerationWork.record(steps.count, by: .findingSeamWays)
				for step in steps {
					guard let built = step.stop, componentByType[built.type] == component, !aboveOnFirstWay.contains(step.identity) else { continue }
					if asked.insert(step.identity).inserted, leads(step.identity, to: hole) {
						if let instance = step.property.asLazilyInstantiatedInstanceProperty {
							declarations.append(ScopeGenerator.BuiltDeclaration(property: instance, concreteType: built.type))
						}
						declarations.append(ScopeGenerator.BuiltDeclaration(property: step.property, concreteType: built.type))
					} else if built.seamType == builder, visited.insert(built.type).inserted {
						// A library the fill calls builds its own tree, on which no cycle of the place's library closes.
						pending.append(built.type)
					}
				}
			}
			return declarations
		}

		/// Whether a way of `hole`'s library to its place leads through a property that builds `declaration`
		/// (`SeamPlaceWays.steps(to:through:builtBy:)`). Most declarations a fill builds are none of the library's, and one that
		/// is leads to most of its places by the same shortest way to it: so each declaration is looked up once for a library,
		/// however many of its places are filled, and only a place that way doesn't lead to has the library searched for it.
		private mutating func leads(_ declaration: ScopeGenerator.BuiltDeclaration, to hole: SeamSignature.Hole) -> Bool {
			let library = hole.scopeSeamType
			if declarationsBuiltByLibrary[library] == nil {
				declarationsBuiltByLibrary[library] = ways.declarationsBuilt(by: library)
			}
			guard declarationsBuiltByLibrary[library]?.contains(declaration) == true else { return false }
			let placesLedTo: Set<Place>
			if let known = placesLedToByLibrary[library]?[declaration] {
				placesLedTo = known
			} else {
				placesLedTo = ways.placesOnShortestWay(through: declaration, inTreeOf: library)
				placesLedToByLibrary[library, default: [:]][declaration] = placesLedTo
			}
			return placesLedTo.contains(Place(hole)) || ways.steps(to: hole, through: declaration) != nil
		}

		/// Finds the components of the types that `type` leads to and no earlier fill did. A type found before led to its whole
		/// component then, so none of the new ones is in it.
		private mutating func findComponents(reachedFrom type: TypeDescription) {
			guard componentByType[type] == nil else { return }
			var indexByType = [type: 0]
			var types = [type]
			var arrows = [Set<Int>]()
			while arrows.count < types.count {
				let type = types[arrows.count]
				let steps = ways.steps(from: Stop(type: type, seamType: type), inTreeOf: nil)
				GenerationWork.record(steps.count, by: .findingSeamWays)
				var arrowsFromType = Set<Int>()
				for built in steps.compactMap({ $0.stop?.type }) where componentByType[built] == nil {
					if let index = indexByType[built] {
						arrowsFromType.insert(index)
					} else {
						indexByType[built] = types.count
						arrowsFromType.insert(types.count)
						types.append(built)
					}
				}
				arrows.append(arrowsFromType)
			}
			let components = ScopeGenerator.stronglyConnectedComponents(of: arrows)
			for (type, component) in zip(types, components) {
				componentByType[type] = componentCount + component
			}
			componentCount += types.count
		}
	}

	/// How many ways lead from `seamType` to the place of each of `holes`, none of which builds a declaration again inside
	/// itself, where the types the module reads show one, and 1 for a place they don't lead to. One step for each stop of
	/// each way, which grows with the ways: only the DOT graph, which draws a line for each, asks for them.
	func wayCounts(from seamType: TypeDescription, to holes: [SeamSignature.Hole]) -> [Int] {
		var indexByPlace = [Place: Int]()
		for (index, hole) in holes.enumerated() {
			let place = Place(hole)
			if indexByPlace[place] == nil {
				indexByPlace[place] = index
			}
		}
		var counts = [Int](repeating: 0, count: holes.count)
		var pending = [(stop: Stop(type: seamType, seamType: seamType), builtAbove: Set<ScopeGenerator.BuiltDeclaration>())]
		while let (stop, builtAbove) = pending.popLast() {
			for step in steps(from: stop, inTreeOf: seamType) {
				if step.isPlace {
					if let index = indexByPlace[step.place] {
						counts[index] += 1
					}
				} else if let next = step.stop {
					let built = ScopeGenerator.BuiltDeclaration(property: step.property.asValidatedForDependencyCycles, concreteType: next.type)
					if !builtAbove.contains(built) {
						pending.append((next, builtAbove.union([built])))
					}
				}
			}
		}
		return counts.map { max($0, 1) }
	}

	// MARK: Private

	/// A type a way leads through, and the library whose generated initializer builds it.
	private struct Stop: Hashable {
		let type: TypeDescription
		let seamType: TypeDescription
	}

	/// A place of a library, by the property that declares it and the library whose generated initializer builds its owner.
	private struct Place: Hashable {
		init(owner: Stop, property: Property) {
			self.owner = owner
			self.property = property
		}

		init(_ hole: SeamSignature.Hole) {
			self.init(owner: Stop(type: hole.ownerType, seamType: hole.scopeSeamType), property: hole.property)
		}

		let owner: Stop
		let property: Property
	}

	/// One property a type instantiates: the stop it leads to, or `nil` where no type the module reads fulfills it.
	private struct Step {
		let owner: Stop
		let property: Property
		let declarationLocation: Dependency.DeclarationLocation?
		let stop: Stop?
		/// What the property builds, as cycle validation sees it.
		let identity: ScopeGenerator.BuiltDeclaration

		var declared: SeamSignature.Hole.DeclaredProperty {
			SeamSignature.Hole.DeclaredProperty(property: property, declaringType: owner.type, declarationLocation: declarationLocation)
		}

		/// Whether the property is a place of the library whose tree the way is in, which that library's caller fills: no way
		/// of the library leads on through it.
		let isPlace: Bool

		var place: Place {
			Place(owner: owner, property: property)
		}
	}

	private let instantiables: [TypeDescription: Instantiable]
	private let placesByLibrary: [TypeDescription: Set<Place>]
	private let viewInstantiableByType: [TypeDescription: Instantiable]

	private func instantiable(fulfilling type: TypeDescription) -> Instantiable? {
		DependencyTreeGenerator.productionInstantiable(fulfilling: type, in: instantiables) ?? viewInstantiableByType[type]
	}

	/// The properties the type at `stop` instantiates, in declaration order, in the tree of `library`, whose own places lead
	/// nowhere, or in every tree where it is `nil`. A place of a library that `library` calls and that is none of its own is
	/// one it fills, with a type it builds itself.
	private func steps(from stop: Stop, inTreeOf library: TypeDescription?) -> [Step] {
		let placesOfTree = library.flatMap { placesByLibrary[$0] } ?? []
		let placesOfStop = placesByLibrary[stop.seamType] ?? []
		return (instantiable(fulfilling: stop.type)?.dependencies ?? []).compactMap { dependency in
			guard case .instantiated = dependency.source else { return nil }
			let place = Place(owner: stop, property: dependency.property)
			let isPlace = placesOfTree.contains(place)
			let builderOfFulfilling = if !isPlace, let library, placesOfStop.contains(place) {
				library
			} else {
				stop.seamType
			}
			let built = instantiable(fulfilling: dependency.asInstantiatedType).map { fulfilling in
				Stop(type: fulfilling.concreteInstantiable, seamType: fulfilling.generatesDependencyTree ? fulfilling.concreteInstantiable : builderOfFulfilling)
			}
			return Step(
				owner: stop,
				property: dependency.property,
				declarationLocation: dependency.declarationLocation,
				stop: built,
				identity: ScopeGenerator.BuiltDeclaration(property: dependency.property, concreteType: built?.type ?? dependency.asInstantiatedType).identity,
				isPlace: isPlace,
			)
		}
	}

	/// The properties on a way to the place of `hole` through one that builds `declaration`, of the type at `owner` where one
	/// is given, none building a declaration another of them builds (`closedWay(to:through:)`), and none building the library
	/// itself: that calls its initializer again, and the call's places have ways of their own.
	private func steps(to hole: SeamSignature.Hole, through declaration: ScopeGenerator.BuiltDeclaration, builtBy owner: Stop? = nil) -> [Step]? {
		let start = Stop(type: hole.scopeSeamType, seamType: hole.scopeSeamType)
		let place = Place(hole)
		let isPlace = { (step: Step) in step.place == place }
		let buildsDeclaration = { (step: Step) in !step.isPlace && step.identity == declaration && (owner == nil || step.owner == owner) }
		guard let nearest = shortestSteps(from: start, inTreeOf: start, to: buildsDeclaration, avoiding: [declaration]),
		      let built = nearest.last?.stop, built != start
		else { return nil }
		if let onward = shortestSteps(from: built, inTreeOf: start, to: isPlace, avoiding: Set(nearest.map(\.identity))) {
			return nearest + onward
		} else if let onward = shortestSteps(from: built, inTreeOf: start, to: isPlace, avoiding: [declaration]),
		          let clear = shortestSteps(from: start, inTreeOf: start, to: buildsDeclaration, avoiding: Set(onward.map(\.identity)).union([declaration]))
		{
			return clear + onward
		} else {
			return nil
		}
	}

	/// What the types of the tree of `library` build, as cycle validation sees it, the places left out. Each type once.
	private func declarationsBuilt(by library: TypeDescription) -> Set<ScopeGenerator.BuiltDeclaration> {
		var declarations = Set<ScopeGenerator.BuiltDeclaration>()
		_ = shortestSteps(from: Stop(type: library, seamType: library), inTreeOf: Stop(type: library, seamType: library), to: { step in
			if !step.isPlace {
				declarations.insert(step.identity)
			}
			return false
		}, avoiding: [])
		return declarations
	}

	/// The places of `library` that the shortest way in its tree to a property that builds `declaration` leads on to, none of
	/// them through a declaration that way builds. Each type at most twice.
	private func placesOnShortestWay(through declaration: ScopeGenerator.BuiltDeclaration, inTreeOf library: TypeDescription) -> Set<Place> {
		let start = Stop(type: library, seamType: library)
		var places = Set<Place>()
		if let nearest = shortestSteps(from: start, inTreeOf: start, to: { !$0.isPlace && $0.identity == declaration }, avoiding: [declaration]),
		   let built = nearest.last?.stop, built != start
		{
			_ = shortestSteps(from: built, inTreeOf: start, to: { step in
				if step.isPlace {
					places.insert(step.place)
				}
				return false
			}, avoiding: Set(nearest.map(\.identity)))
		}
		return places
	}

	/// The fewest properties that lead from `start` to one that `isEnd` accepts, that one last, the first in declaration
	/// order among equally few: none before it leads through a place of `library`, builds that library, or builds a declaration
	/// of `avoided`. Each type once.
	private func shortestSteps(from start: Stop, inTreeOf library: Stop, to isEnd: (Step) -> Bool, avoiding avoided: Set<ScopeGenerator.BuiltDeclaration>) -> [Step]? {
		var stepTo = [Stop: Step]()
		var visited: Set = [start, library]
		var pending = [start]
		var next = 0
		while next < pending.count {
			let steps = steps(from: pending[next], inTreeOf: library.type)
			next += 1
			GenerationWork.record(steps.count, by: .findingSeamWays)
			for step in steps {
				if isEnd(step) {
					var way = [step]
					while let before = way.last.flatMap({ stepTo[$0.owner] }) {
						way.append(before)
					}
					return way.reversed()
				} else if !step.isPlace, !avoided.contains(step.identity), let stop = step.stop, visited.insert(stop).inserted {
					stepTo[stop] = step
					pending.append(stop)
				}
			}
		}
		return nil
	}

	/// Whether a way leaves `way` at one of its stops and comes back to it farther down.
	private func leavesAndComesBack(_ way: [Stop], stepsByStop: [Stop: [Stop]]) -> Bool {
		let positionByStop = Dictionary(way.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
		var visited = Set<Stop>()
		for (position, stop) in way.enumerated() {
			var steps = stepsByStop[stop] ?? []
			// One of the steps to the next stop is the way itself: a second property of its type is another way.
			if position + 1 < way.count, let ownStep = steps.firstIndex(of: way[position + 1]) {
				steps.remove(at: ownStep)
			}
			var pending = steps
			while let next = pending.popLast() {
				if let positionOfNext = positionByStop[next] {
					if positionOfNext > position {
						return true
					}
				} else if visited.insert(next).inserted {
					pending += stepsByStop[next] ?? []
				}
			}
		}
		return false
	}
}
