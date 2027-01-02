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
		self.init(
			instantiables: instantiables,
			viewInstantiablesByModuleName: viewInstantiablesByModuleName,
			holesByLibrary: signatures.reduce(into: [:]) { $0[$1.seamType] = $1.holes },
			scopeEnumsByPublicMock: nil,
		)
	}

	/// The ways to the places of the public mocks a module's mocks call. A mock builds the types of its tree itself, the
	/// mocked type and a library's again too, and calls no more than another module's public mock. The declarations are
	/// production's: a way through what a mock builds with a fake alone is not among them.
	///
	/// A called mock also hands on the places of public mocks that it calls itself, which the module may not see (Tuist lists
	/// what a module imports, and a ring of modules can't import all of itself). Such a mock’s tree is read by the places and
	/// enums that reach this module: without them, a way would lead on through a place that the mock’s caller fills, round
	/// the ring, and a fill would seem to build again what stands above its place. Work: what the calls hand on, once.
	/// - Parameter publicMockCalls: The call of each public mock, whose places and enums tell what its tree leads to.
	init(instantiables: [TypeDescription: Instantiable], viewInstantiablesByModuleName: [String: [Instantiable]], publicMockCalls: [TypeDescription: PublicMockCall]) {
		var holesByPublicMock = publicMockCalls.mapValues(\.holes)
		var scopeEnumsByPublicMock = publicMockCalls.mapValues(\.calledBuilders.scopeEnums)
		for (_, call) in publicMockCalls.sorted(by: { $0.key < $1.key }) {
			let holesOfOthers = call.holes.filter { publicMockCalls[$0.scopeSeamType] == nil }
			guard !holesOfOthers.isEmpty else { continue }
			for hole in GenerationWork.taking(holesOfOthers, by: .findingPlaceWays) {
				holesByPublicMock[hole.scopeSeamType, default: []].append(hole)
			}
			for scopeEnum in GenerationWork.taking(call.calledBuilders.scopeEnums, by: .findingPlaceWays) where publicMockCalls[scopeEnum.key.seamType] == nil {
				scopeEnumsByPublicMock[scopeEnum.key.seamType, default: []].append(scopeEnum)
			}
		}
		self.init(instantiables: instantiables, viewInstantiablesByModuleName: viewInstantiablesByModuleName, holesByLibrary: holesByPublicMock, scopeEnumsByPublicMock: scopeEnumsByPublicMock)
	}

	private init(instantiables: [TypeDescription: Instantiable], viewInstantiablesByModuleName: [String: [Instantiable]], holesByLibrary: [TypeDescription: [SeamSignature.Hole]], scopeEnumsByPublicMock: [TypeDescription: [SeamSignature.ScopeEnum]]?) {
		self.instantiables = instantiables
		calledPublicMocksByPublicMock = scopeEnumsByPublicMock.map { _ in holesByLibrary.mapValues { Set($0.map(\.scopeSeamType)) } }
		let holesByPlaceByLibrary = holesByLibrary.mapValues { holes in
			var holesByPlace = TableByKey<Place, [SeamSignature.Hole]>()
			for hole in holes {
				holesByPlace[Place(hole), default: []].append(hole)
			}
			return holesByPlace
		}
		self.holesByPlaceByLibrary = holesByPlaceByLibrary
		var viewInstantiableByType = [TypeDescription: Instantiable]()
		for instantiable in viewInstantiablesByModuleName.sorted(by: { $0.key < $1.key }).flatMap(\.value) where !instantiable.mockOnly {
			for type in instantiable.instantiableTypes where viewInstantiableByType[type] == nil {
				viewInstantiableByType[type] = instantiable
			}
		}
		self.viewInstantiableByType = viewInstantiableByType
		self.scopeEnumsByPublicMock = scopeEnumsByPublicMock ?? [:]
	}

	/// Finds what the public mock of `type` builds for the types that receive it (`stepsForReceivers(ofPublicMockOf:scopeEnums:)`),
	/// which every way in that mock's tree reads, the first time a way there is asked for: a module whose fills close no
	/// cycle asks for none. Nothing for a library, or for a type whose public mock the module doesn't call.
	mutating func findStepsForReceivers(ofPublicMockOf type: TypeDescription) {
		guard stepsForReceiversByPublicMock[type] == nil, let scopeEnums = scopeEnumsByPublicMock[type] else { return }
		stopsLeadingToPlacesByPublicMock[type] = Set(scopeEnums.map { Stop(type: $0.key.describedType ?? $0.key.seamType, seamType: $0.key.seamType) })
		stepsForReceiversByPublicMock[type] = stepsForReceivers(ofPublicMockOf: type, scopeEnums: scopeEnums)
	}

	/// The ways from `library` through the types of its tree, for an error that names some of its places. Work: each type
	/// once, however many places are then asked for.
	func ways(from library: TypeDescription) -> LibraryWays {
		let start = Stop(type: library, seamType: library)
		return LibraryWays(walk: walk(from: [start], inTreeOf: start))
	}

	/// The shortest way from a library to each stop of its tree, and whether it's the only one.
	struct LibraryWays {
		fileprivate init(walk: Walk) {
			self.walk = walk
			waysToDeclarations = WaysToDeclarations(walk: walk)
			stopsWithOneWay = walk.stopsWithOneWay()
			stepByPropertyByStop = walk.stepsByStop.mapValues { steps in
				Dictionary(steps.map { ($0.property, $0) }, uniquingKeysWith: { first, _ in first })
			}
		}

		/// The types on the shortest way to the place of `hole`, the library left out and the place's owner last, the first in
		/// declaration order among equally short ones, and whether another way leads there; `nil` where the types the module
		/// reads lead to no such place. A loop that leads from the owner back up the way is no other way.
		func shortestWay(to hole: SeamSignature.Hole) -> (types: [TypeDescription], isOnlyWay: Bool)? {
			walk.way(to: Place(hole).owner).map { ($0.compactMap { $0.stop?.type }, stopsWithOneWay.contains(Place(hole).owner)) }
		}

		/// Whether no way leaves `way`, the properties from the library to a place, at one of its stops and comes back to it
		/// farther down. `way` can come to a stop twice, by two labels: then it is the only one where the loop only leads back
		/// up, from the last of its stops, and not where a stop comes after the loop, which a way without the loop leads to.
		fileprivate func isOnlyWay(_ way: [Step]) -> Bool {
			var visited = Set<Stop>()
			var isInLoop = false
			for step in way {
				let isNew = visited.insert(step.owner).inserted
				if isNew, isInLoop || !stopsWithOneWay.contains(step.owner) {
					return false
				}
				isInLoop = isInLoop || !isNew
			}
			return true
		}

		/// The properties `declaredPath` names, from the library to a place, or `nil` where the types the module reads don't
		/// lead along them.
		fileprivate func steps(along declaredPath: [SeamSignature.Hole.DeclaredProperty]) -> [Step]? {
			var steps = [Step]()
			var stop: Stop? = walk.stops[0]
			for declared in declaredPath {
				guard let step = stop.flatMap({ stepByPropertyByStop[$0] })?[declared.property] else { return nil }
				steps.append(step)
				stop = step.stop
			}
			return steps
		}

		/// The properties in the library's tree that build `declaration` as cycle validation sees it, the nearest first.
		fileprivate func steps(building declaration: ScopeGenerator.BuiltDeclaration) -> [Step] {
			walk.stops.flatMap { walk.stepsByStop[$0, default: []] }.filter { !$0.isPlace && $0.identity == declaration }
		}

		private let walk: Walk
		/// The shortest way to each declaration the library's tree builds.
		fileprivate let waysToDeclarations: WaysToDeclarations
		private let stopsWithOneWay: Set<Stop>
		/// The shortest way to the declaration asked about last, and the walk on from it (`SeamPlaceWays.steps(to:through:startingWith:)`):
		/// the errors about one property of a fill, which come one after another, ask about one declaration and many places.
		fileprivate var latestWaysOn: WaysOn?
		/// The properties each stop leads on through, each stop's by property: a type can lead to every place of a library.
		private let stepByPropertyByStop: [Stop: [Property: Step]]
	}

	/// The shortest way from `library` to a property that builds `declaration`, and where the library's tree leads on from there
	/// without building again what that way builds: `nil` where no way leads to one that builds another type than the library.
	fileprivate struct WaysOn {
		let library: Stop
		let declaration: ScopeGenerator.BuiltDeclaration
		let shortest: (toDeclaration: [Step], built: BuiltInTree, onward: WaysOnward)?
		/// The ways on from there that keep clear of `declaration` alone, found when the first place asks for them.
		var longerWaysOnward: WaysOnward?
	}

	/// A way to a place through a declaration that the place's fill builds again, which closes a cycle on it.
	struct ClosedWay {
		/// The properties on the way, from the library whose tree holds the place to the place itself.
		let declaredPath: [SeamSignature.Hole.DeclaredProperty]
		/// Whether no other way leads to the place.
		let isOnlyWay: Bool
		/// The declarations on some way that a cycle closing here repeats: of one label and type, each by another owner, the
		/// one `declaredPath` leads through first and then the nearest, at most `mostClosedOnDeclarations`.
		let closedOnDeclarations: [ClosedOnDeclaration]
		/// How many more owners make the same declaration, without those that only the place's own loop leads to: 0 where the
		/// library has no more than `mostClosedOnDeclarations`.
		let moreDeclarationsCount: Int

		/// How many declarations an error names one by one. Asking about an owner can take a walk of the library’s types, so an
		/// error that named every owner would take work in proportion to the owners times the types.
		static let mostClosedOnDeclarations = 20
	}

	/// A declaration that a cycle repeats.
	struct ClosedOnDeclaration {
		let declared: SeamSignature.Hole.DeclaredProperty
		/// The type that receives the property, where a public mock builds it at its root for that type and no declaration
		/// instantiates it.
		let receiver: Receiver?
	}

	/// A type that receives a property, and where it declares it.
	struct Receiver {
		let type: TypeDescription
		let declarationLocation: Dependency.DeclarationLocation?
	}

	/// How many of a module's fills that close a cycle an error names the shortest way for. Finding it walks the library's
	/// types, so naming it for each of them would take work in proportion to the places times the types.
	static let mostSearchedClosedWays = 20

	/// A shortest way to the place of `hole` in the tree of the library that declares it, through a property that builds
	/// `declaration` as cycle validation sees it, or `nil` where the place stands in a fill that library makes, whose ways the
	/// library's own types don't show.
	///
	/// The shortest way to the declaration and from it on, where one of the two can be the shortest and the other keep clear
	/// of it. Where both have to give way it is the one the library's file tells, and so it is where `isSearched` is `false`,
	/// if that one leads through the declaration. Work: a few walks of the library's types, whose ways are `ways`, at most a
	/// fixed number however many owners the declaration has, and none for the file's way. The places asked about one after
	/// another for one declaration share the walks that `steps(to:through:startingWith:)` starts with.
	func closedWay(to hole: SeamSignature.Hole, through declaration: ScopeGenerator.BuiltDeclaration, among ways: inout LibraryWays, isSearched: Bool) -> ClosedWay? {
		let identity = declaration.identity
		let listedWay = ways.steps(along: hole.declaredSitePath)
		let isListedWayEnough = !isSearched && listedWay?.contains { $0.identity == identity } == true
		guard let way = (isListedWayEnough ? nil : steps(to: hole, through: identity, among: ways.waysToDeclarations, startingWith: &ways.latestWaysOn)) ?? listedWay else { return nil }
		let closedOn = way.filter { $0.identity == identity }.map(\.closedOn)
		let others: (declarations: [ClosedOnDeclaration], moreCount: Int) = isSearched ? declarations(leadingTo: hole, among: ways.steps(building: identity), building: identity, besides: closedOn.map(\.declared)) : ([], 0)
		return ClosedWay(
			declaredPath: way.map(\.declared),
			isOnlyWay: ways.isOnlyWay(way),
			closedOnDeclarations: closedOn + others.declarations,
			moreDeclarationsCount: others.moreCount,
		)
	}

	/// The place that `declaredPath`, a way to the place of `hole`, leads to. A property that some ways reach inside a
	/// `@Sendable` function and others outside one is a place in each of the library's two scope enums, under one owner and
	/// label: the one an error names is of the enum its way leads through. `hole` where the library has no other.
	func place(_ declaredPath: [SeamSignature.Hole.DeclaredProperty], leadsTo hole: SeamSignature.Hole) -> SeamSignature.Hole {
		// The place's own property is the way's last, and is not on the way to itself.
		let isBuiltBySendableBuilder = declaredPath.dropLast().contains { $0.property.propertyType.isSendable }
		guard let enumPlace = hole.enumPlace, enumPlace.isBuiltBySendableBuilder != isBuiltBySendableBuilder else { return hole }
		return holesByPlaceByLibrary[hole.scopeSeamType]?[Place(hole)]?.first { $0.enumPlace?.isBuiltBySendableBuilder == isBuiltBySendableBuilder } ?? hole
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
			GenerationWork.record(steps.count, by: .findingPlaceWays)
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

	/// The properties that `type` instantiates, in declaration order; none where the module doesn't see the type.
	func instantiatedDependencies(of type: TypeDescription) -> [Dependency] {
		(instantiable(fulfilling: type)?.dependencies ?? []).filter(\.isInstantiated)
	}

	/// Whether the module sees `type`, and it is a library type.
	func isLibrary(_ type: TypeDescription) -> Bool {
		instantiable(fulfilling: type)?.generatesDependencyTree == true
	}

	/// Whether `type`, which fills a library's place, instantiates a type that the library's module can't see, so far as this
	/// module tells: one of the module that declares `type`, or, for a library type, one that fills a place of its own tree.
	/// Work: its own properties, once.
	func instantiatesTypesOnlyItsCallersSee(_ type: TypeDescription) -> Bool {
		if holesByPlaceByLibrary[type]?.values.isEmpty == false {
			true
		} else {
			instantiatedDependencies(of: type).contains { dependency in
				instantiable(fulfilling: type)?.moduleName == instantiable(fulfilling: dependency.asInstantiatedType)?.moduleName
			}
		}
	}

	/// Whether the module sees the type that `dependency` instantiates, and it declares no dependency.
	func buildsFromNothing(_ dependency: Dependency) -> Bool {
		instantiable(fulfilling: dependency.asInstantiatedType)?.dependencies.isEmpty == true
	}

	/// Whether `type` could have to build one of its properties with `labels` before one of `dependencies`, which it instantiates,
	/// wherever it declares them: a type in the tree of one of these receives such a label, or a sibling whose tree does, or is
	/// one the module doesn't see, where `countingUnseenTypes` says so. A type that receives the label of another declaration
	/// counts too. Work: each type once.
	func waits(for labels: Set<String>, toBuild dependencies: [Dependency], of type: TypeDescription, countingUnseenTypes: Bool) -> Bool {
		let siblingsByLabel = Dictionary(grouping: instantiatedDependencies(of: type), by: \.property.label)
		var visited: Set = [type]
		var pending = dependencies.map(\.asInstantiatedType)
		while let next = pending.popLast() {
			guard let instantiable = instantiable(fulfilling: next) else {
				guard !countingUnseenTypes else { return true }
				continue
			}
			guard visited.insert(instantiable.concreteInstantiable).inserted else { continue }
			GenerationWork.record(instantiable.dependencies.count, by: .findingPlaceWays)
			for dependency in instantiable.dependencies {
				if let received = Self.propertyReceived(by: dependency) {
					guard !labels.contains(received.label) else { return true }
					pending += (siblingsByLabel[received.label] ?? []).map(\.asInstantiatedType)
				} else if dependency.isInstantiated {
					pending.append(dependency.asInstantiatedType)
				}
			}
		}
		return false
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
	/// One value serves every map of scopes a module builds, since none of its answers depends on the scopes.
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
				declarationsByFilledPlace.setValue(declarations, for: filledPlace)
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

		/// The ways, with what the walks so far found of the public mocks they lead through.
		private(set) var ways: SeamPlaceWays
		private var declarationsByFilledPlace = TableByKey<FilledPlace, [ScopeGenerator.BuiltDeclaration]>()
		/// The strongly connected component of each type a fill looked at so far leads to, in the graph of what each instantiates.
		private var componentByType = [TypeDescription: Int]()
		private var componentCount = 0
		/// By library, what the types of its tree build, as cycle validation sees it, and the shortest way to each.
		private var waysToDeclarationsByLibrary = [TypeDescription: WaysToDeclarations]()
		/// By library and a declaration its tree builds, the places the shortest way to that declaration leads on to.
		private var placesLedToByLibrary = [TypeDescription: [ScopeGenerator.BuiltDeclaration: Set<Place>]]()
		/// What a search for one declaration in one library starts with, kept for the next place asked about.
		private var latestWaysOn: WaysOn?

		/// What the tree of the fill `type` builds, on the cycle `component`, that stands above the place of `hole` on some way
		/// and isn't one of `aboveOnFirstWay`.
		private mutating func declarations(above hole: SeamSignature.Hole, filledBy type: TypeDescription, onCycle component: Int, besides aboveOnFirstWay: Set<ScopeGenerator.BuiltDeclaration>) -> [ScopeGenerator.BuiltDeclaration] {
			var declarations = [ScopeGenerator.BuiltDeclaration]()
			var visited: Set = [type]
			var asked = Set<ScopeGenerator.BuiltDeclaration>()
			var pending = [type]
			while let builder = pending.popLast() {
				ways.findStepsForReceivers(ofPublicMockOf: builder)
				let steps = ways.steps(from: Stop(type: builder, seamType: builder), inTreeOf: builder)
				GenerationWork.record(steps.count, by: .findingPlaceWays)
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
		/// (`SeamPlaceWays.steps(to:through:startingWith:)`). Most declarations a fill builds are none of the library's, and one that
		/// is leads to most of its places by the same shortest way to it: so each declaration is looked up once for a library,
		/// however many of its places are filled, and only a place that way doesn't lead to has the library searched for it.
		private mutating func leads(_ declaration: ScopeGenerator.BuiltDeclaration, to hole: SeamSignature.Hole) -> Bool {
			let library = hole.scopeSeamType
			ways.findStepsForReceivers(ofPublicMockOf: library)
			let waysToDeclarations: WaysToDeclarations
			if let known = waysToDeclarationsByLibrary[library] {
				waysToDeclarations = known
			} else {
				waysToDeclarations = ways.waysToDeclarations(of: library)
				waysToDeclarationsByLibrary[library] = waysToDeclarations
			}
			guard waysToDeclarations.lead(to: declaration) else { return false }
			let placesLedTo: Set<Place>
			if let known = placesLedToByLibrary[library]?[declaration] {
				placesLedTo = known
			} else {
				placesLedTo = ways.placesOnShortestWay(through: declaration, among: waysToDeclarations, inTreeOf: library)
				placesLedToByLibrary[library, default: [:]][declaration] = placesLedTo
			}
			return placesLedTo.contains(Place(hole)) || ways.steps(to: hole, through: declaration, among: waysToDeclarations, startingWith: &latestWaysOn) != nil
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
				GenerationWork.record(steps.count, by: .findingPlaceWays)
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
	fileprivate struct Stop: Hashable {
		let type: TypeDescription
		let seamType: TypeDescription
	}

	/// A place of a library, by the property that declares it and the library whose generated initializer builds its owner.
	fileprivate struct Place: Hashable {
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
	fileprivate struct Step {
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
		/// Whether the property is a place of a library that a type of the tree calls, which the tree fills itself: a fill's
		/// scopes see nothing of what the tree builds above that call (`waysOnward(from:inTreeOf:avoiding:)`).
		let isFilledPlace: Bool
		/// The type a public mock builds the property for (`ClosedOnDeclaration.receiver`).
		let receiver: Receiver?

		var closedOn: ClosedOnDeclaration {
			ClosedOnDeclaration(declared: declared, receiver: receiver)
		}

		var place: Place {
			Place(owner: owner, property: property)
		}
	}

	private let instantiables: [TypeDescription: Instantiable]
	/// The holes of each library, of which one place can have several: one in each of its two scope enums.
	private let holesByPlaceByLibrary: [TypeDescription: TableByKey<Place, [SeamSignature.Hole]>]
	private let viewInstantiableByType: [TypeDescription: Instantiable]
	/// The public mocks whose places each public mock hands on, itself among them: the ones its tree calls that matter to a
	/// way. `nil` for libraries, whose trees call each library they lead to.
	private let calledPublicMocksByPublicMock: [TypeDescription: Set<TypeDescription>]?

	/// The library, or public mock, whose tree builds what `instantiable`, which the tree of `builder` leads to on a way of
	/// `library`, instantiates.
	private func treeBuilding(_ instantiable: Instantiable, ledToBy builder: TypeDescription, inTreeOf library: TypeDescription?) -> TypeDescription {
		let isCalled = if let calledPublicMocksByPublicMock {
			library.flatMap { calledPublicMocksByPublicMock[$0] }?.contains(instantiable.concreteInstantiable) == true
		} else {
			instantiable.generatesDependencyTree
		}
		return isCalled ? instantiable.concreteInstantiable : builder
	}

	/// Whether a way of a library, or of a public mock, can lead through that type again: a library's tree calls its
	/// initializer there, whose call has places of its own, and a mock builds the type again.
	private var waysLeadThroughRootAgain: Bool {
		calledPublicMocksByPublicMock != nil
	}

	/// The properties each public mock builds at its root for the types of its tree that receive them, where they lead to a
	/// place: no declaration of the mocked type instantiates them (`findStepsForReceivers(ofPublicMockOf:)`).
	private var stepsForReceiversByPublicMock = [TypeDescription: [Step]]()
	/// The enums of each public mock the module's mocks call.
	private let scopeEnumsByPublicMock: [TypeDescription: [SeamSignature.ScopeEnum]]
	/// By public mock, the types of its tree that lead to one of its places, each of which has an enum
	/// (`findStepsForReceivers(ofPublicMockOf:)`).
	private var stopsLeadingToPlacesByPublicMock = [TypeDescription: Set<Stop>]()

	/// The properties the public mock of `type` builds at its root for the types of its tree that receive them, by the cases
	/// of its root enums among `scopeEnums` that no property the mocked type instantiates has, by label and type. A mock without such a case
	/// has none. In the order the tree first receives them, never the order of their labels, since a way names the first of
	/// several equally short ones. Work: each type of the mock's tree once.
	private func stepsForReceivers(ofPublicMockOf type: TypeDescription, scopeEnums: [SeamSignature.ScopeEnum]) -> [Step] {
		let root = Stop(type: type, seamType: type)
		// The mocked type can instantiate a label as another type than a type of its tree receives it as.
		let instantiated = instantiatedSteps(from: root, inTreeOf: type)
		let instantiatedProperties = Set(instantiated.map(\.property))
		let instantiatedTypesByLabel = Dictionary(grouping: instantiated, by: \.property.label).mapValues { Set($0.compactMap(\.stop?.type)) }
		let instantiatedByType = Dictionary(grouping: instantiated.filter { $0.stop != nil }, by: \.stop?.type)
		var builtTypesByLabel = [String: Set<TypeDescription>]()
		for scopeEnum in scopeEnums where scopeEnum.key.describedType == nil && scopeEnum.key.seamType == type {
			var casesByBuiltType = [TypeDescription: [String]]()
			for enumCase in scopeEnum.cases {
				switch enumCase.kind {
				case let .nested(enumKey, _, _), let .inner(enumKey, _, _):
					casesByBuiltType[enumKey.describedType ?? enumKey.seamType, default: []].append(enumCase.name)
				case .place, .fill:
					continue
				}
			}
			for (builtType, names) in casesByBuiltType {
				for name in names where instantiatedTypesByLabel[name]?.contains(builtType) != true {
					builtTypesByLabel[name, default: []].insert(builtType)
				}
				// Or as the same type in another form. The mock then builds both, and names the case of the one that is received apart
				// from the label that they share.
				let steps = instantiatedByType[builtType, default: []]
				if names.count > steps.count {
					for step in steps {
						builtTypesByLabel[step.property.label, default: []].insert(builtType)
					}
				}
			}
		}
		guard !builtTypesByLabel.isEmpty else { return [] }
		var found = [Step]()
		var foundProperties = Set<Property>()
		var visited = Set<Stop>()
		var pending = [root]
		while let stop = pending.popLast() {
			guard visited.insert(stop).inserted else { continue }
			let dependencies = instantiable(fulfilling: stop.type)?.dependencies ?? []
			GenerationWork.record(dependencies.count, by: .findingPlaceWays)
			var built = instantiatedSteps(from: stop, inTreeOf: type).filter { !$0.isPlace }.compactMap(\.stop)
			for dependency in dependencies {
				guard let property = Self.propertyReceived(by: dependency)?.asUnwrappedProperty else { continue }
				let receiver = Receiver(type: stop.type, declarationLocation: dependency.declarationLocation)
				let step = step(building: property, asInstantiatedType: dependency.asInstantiatedType, declaredAt: nil, for: receiver, from: root, inTreeOf: type)
				guard let next = step.stop else { continue }
				// What the mock builds for a receiver can lead to no place itself and receive what does.
				built.append(next)
				if builtTypesByLabel[property.label]?.contains(next.type) == true, !instantiatedProperties.contains(property), foundProperties.insert(property).inserted {
					found.append(step)
				}
			}
			pending += built.reversed().filter { !visited.contains($0) }
		}
		return found
	}

	private static func propertyReceived(by dependency: Dependency) -> Property? {
		switch dependency.source {
		case .received:
			dependency.property
		case let .aliased(fulfillingProperty, _, _):
			fulfillingProperty
		case .instantiated, .forwarded:
			nil
		}
	}

	private func instantiable(fulfilling type: TypeDescription) -> Instantiable? {
		DependencyTreeGenerator.productionInstantiable(fulfilling: type, in: instantiables) ?? viewInstantiableByType[type]
	}

	/// The properties the type at `stop` instantiates, in declaration order, in the tree of `library`, whose own places lead
	/// nowhere, or in every tree where it is `nil`. A place of a library that `library` calls and that is none of its own is
	/// one it fills, with a type it builds itself.
	///
	/// In the tree of a public mock, a property that builds a type without an enum there is left out: that type leads to no
	/// place. The mock can also build another one, as a fake of its own module, where the declarations this module sees name
	/// a type of this module's.
	private func steps(from stop: Stop, inTreeOf library: TypeDescription?) -> [Step] {
		var instantiated = instantiatedSteps(from: stop, inTreeOf: library)
		if let stopsLeadingToPlaces = library.flatMap({ stopsLeadingToPlacesByPublicMock[$0] }) {
			instantiated.removeAll { step in !step.isPlace && step.stop.map(stopsLeadingToPlaces.contains) != true }
		}
		return if stop.type == library, stop.seamType == library, let stepsForReceivers = stepsForReceiversByPublicMock[stop.type] {
			instantiated + stepsForReceivers
		} else {
			instantiated
		}
	}

	/// The properties the type at `stop` instantiates, whether they lead to a place or not (`steps(from:inTreeOf:)`).
	private func instantiatedSteps(from stop: Stop, inTreeOf library: TypeDescription?) -> [Step] {
		(instantiable(fulfilling: stop.type)?.dependencies ?? []).compactMap { dependency in
			guard case .instantiated = dependency.source else { return nil }
			return step(building: dependency.property, asInstantiatedType: dependency.asInstantiatedType, declaredAt: dependency.declarationLocation, from: stop, inTreeOf: library)
		}
	}

	/// The step from `stop` to `property`, in the tree of `library` (`steps(from:inTreeOf:)`).
	private func step(building property: Property, asInstantiatedType instantiatedType: TypeDescription, declaredAt declarationLocation: Dependency.DeclarationLocation?, for receiver: Receiver? = nil, from stop: Stop, inTreeOf library: TypeDescription?) -> Step {
		let place = Place(owner: stop, property: property)
		let isPlace = library.flatMap { holesByPlaceByLibrary[$0]?[place] } != nil
		let isFilledPlace = library != nil && !isPlace && holesByPlaceByLibrary[stop.seamType]?[place] != nil
		let builderOfFulfilling = if isFilledPlace, let library {
			library
		} else {
			stop.seamType
		}
		let built = instantiable(fulfilling: instantiatedType).map { fulfilling in
			Stop(type: fulfilling.concreteInstantiable, seamType: treeBuilding(fulfilling, ledToBy: builderOfFulfilling, inTreeOf: library))
		}
		return Step(
			owner: stop,
			property: property,
			declarationLocation: declarationLocation,
			stop: built,
			identity: ScopeGenerator.BuiltDeclaration(property: property, concreteType: built?.type ?? instantiatedType).identity,
			isPlace: isPlace,
			isFilledPlace: isFilledPlace,
			receiver: receiver,
		)
	}

	/// The properties on a way to the place of `hole` through one that builds `declaration`, none building a declaration
	/// another of them builds (`closedWay(to:through:among:)`), and none building a library itself: that calls its
	/// initializer again, and the call's places have ways of their own (`waysLeadThroughRootAgain`). The declaration is one the place's fill is built
	/// beneath (`waysOnward(from:inTreeOf:avoiding:)`).
	private func steps(to hole: SeamSignature.Hole, through declaration: ScopeGenerator.BuiltDeclaration, among waysToDeclarations: WaysToDeclarations, startingWith latest: inout WaysOn?) -> [Step]? {
		let start = Stop(type: hole.scopeSeamType, seamType: hole.scopeSeamType)
		let place = Place(hole)
		if latest?.library != start || latest?.declaration != declaration {
			latest = WaysOn(library: start, declaration: declaration, shortest: shortestWay(through: declaration, among: waysToDeclarations, inTreeOf: start))
		}
		guard let (toDeclaration, built, onward) = latest?.shortest else { return nil }
		if let onward = onward.way(to: place) {
			return toDeclaration + onward
		}
		let longerWays = latest?.longerWaysOnward ?? waysOnward(from: built, inTreeOf: start, avoiding: [declaration])
		latest?.longerWaysOnward = longerWays
		if let onward = longerWays.way(to: place),
		   let clear = walk(from: [start], inTreeOf: start, avoiding: Set(onward.map(\.identity)).union([declaration]), until: { !$0.isPlace && $0.identity == declaration && builtInTree(by: $0, of: start) == built }).wayToEnd
		{
			return clear + onward
		} else {
			return nil
		}
	}

	/// The shortest way in the tree of `library` to a property that builds `declaration`, what that builds, and the ways on
	/// from there through no declaration that way builds: `nil` where no way leads to one that builds another type than the
	/// library. The way there is one of `waysToDeclarations`, which are found once for the library, and only the types that
	/// the declaration leads on to are walked: each at most three times.
	private func shortestWay(through declaration: ScopeGenerator.BuiltDeclaration, among waysToDeclarations: WaysToDeclarations, inTreeOf library: Stop) -> (toDeclaration: [Step], built: BuiltInTree, onward: WaysOnward)? {
		guard let toDeclaration = waysToDeclarations.way(to: declaration),
		      let built = toDeclaration.last.flatMap({ builtInTree(by: $0, of: library) }), waysLeadThroughRootAgain || built.stop != library
		else { return nil }
		return (toDeclaration, built, waysOnward(from: built, inTreeOf: library, avoiding: Set(toDeclaration.map(\.identity))))
	}

	/// What a property builds, and the library whose tree holds the property: what a fill further down is built beneath.
	fileprivate struct BuiltInTree: Hashable {
		let stop: Stop
		let tree: TypeDescription
	}

	/// What `step`, a property on a way in the tree of `library`, builds, or `nil` where no type the module reads fulfills
	/// it. A place that the library fills itself stands in its own tree.
	private func builtInTree(by step: Step, of library: Stop) -> BuiltInTree? {
		step.stop.map { BuiltInTree(stop: $0, tree: step.isFilledPlace ? library.type : step.owner.seamType) }
	}

	/// The shortest ways from what a property builds on to the places of the library, on which each place's fill is built
	/// beneath it.
	fileprivate struct WaysOnward {
		init(withoutFill: Walk, toFills: Walk, fills: [Step], beneathFills: Walk) {
			self.withoutFill = withoutFill
			self.toFills = toFills
			self.beneathFills = beneathFills
			placesWithoutFill = withoutFill.stepByPlace()
			placesBeneathFills = beneathFills.stepByPlace()
			fillByStop = Dictionary(fills.compactMap { fill in fill.stop.map { ($0, fill) } }, uniquingKeysWith: { first, _ in first })
		}

		/// The places the ways lead to.
		var places: Set<Place> {
			Set([placesWithoutFill, placesBeneathFills].flatMap(\.values).filter(\.isPlace).map(\.place))
		}

		/// The way to `place`, itself included: one through no fill where there is one.
		func way(to place: Place) -> [Step]? {
			if let step = placesWithoutFill[place], let way = withoutFill.way(to: place.owner) {
				way + [step]
			} else if let step = placesBeneathFills[place], let way = beneathFills.way(to: place.owner).map({ $0 + [step] }),
			          let fill = way.first.flatMap({ fillByStop[$0.owner] }), let toFill = toFills.way(to: fill.owner)
			{
				toFill + [fill] + way
			} else {
				nil
			}
		}

		private let withoutFill: Walk
		private let toFills: Walk
		private let beneathFills: Walk
		private let placesWithoutFill: [Place: Step]
		private let placesBeneathFills: [Place: Step]
		private let fillByStop: [Stop: Step]
	}

	/// The ways from `built` on to the places of `library` on which each place's fill is built beneath `built`.
	///
	/// A fill is built beneath what stands above its place in the tree of the library that declares the place, and
	/// beneath nothing of the tree that calls that library (`SeamSignature.Hole.fillPropertyStack`). So where the library whose
	/// ways these are fills a place of a library it calls, what it builds down to that call stands above nothing in the
	/// fill, and only what the called library builds itself down to the place does: a library that calls it in turn, and
	/// passes the place up, builds nothing the fill is built beneath either. Each type at most three times.
	private func waysOnward(from built: BuiltInTree, inTreeOf library: Stop, avoiding avoided: Set<ScopeGenerator.BuiltDeclaration>) -> WaysOnward {
		let withoutFill = walk(from: [built.stop], inTreeOf: library, avoiding: avoided, stopsAtFilledPlaces: true)
		let (toFills, fills) = withoutFill.meetsFilledPlace ? fills(beneath: built, inTreeOf: library, avoiding: avoided) : (Walk(starts: []), [])
		let beneathFills = walk(from: fills.compactMap(\.stop), inTreeOf: library, avoiding: avoided, stopsAtFilledPlaces: true)
		return WaysOnward(withoutFill: withoutFill, toFills: toFills, fills: fills, beneathFills: beneathFills)
	}

	/// The places that `library` fills in the library whose tree holds `built`, on the ways from `built` down that tree, and
	/// the walk that leads to them: none where `library`'s own tree holds it, and none on a way that calls that library
	/// again, whose places stand beneath the new call.
	private func fills(beneath built: BuiltInTree, inTreeOf library: Stop, avoiding avoided: Set<ScopeGenerator.BuiltDeclaration>) -> (walk: Walk, fills: [Step]) {
		let calledLibrary = Stop(type: built.tree, seamType: built.tree)
		guard built.tree != library.type, built.stop != calledLibrary else { return (Walk(starts: [built.stop]), []) }
		let walk = walk(from: [built.stop], inTreeOf: library, avoiding: avoided, neverBuilding: calledLibrary, stopsAtFilledPlaces: true)
		return (walk, walk.stops.flatMap { walk.stepsByStop[$0, default: []] }.filter { $0.isFilledPlace && $0.owner.seamType == built.tree && !avoided.contains($0.identity) })
	}

	/// The shortest way to each declaration that the types of the tree of `library` build, the places left out. Each type once.
	private func waysToDeclarations(of library: TypeDescription) -> WaysToDeclarations {
		let start = Stop(type: library, seamType: library)
		return WaysToDeclarations(walk: walk(from: [start], inTreeOf: start))
	}

	/// The places of `library` that the shortest way in its tree to a property that builds `declaration` leads on to, none of
	/// them through a declaration that way builds, whose fills are built beneath the declaration
	/// (`waysOnward(from:inTreeOf:avoiding:)`).
	private func placesOnShortestWay(through declaration: ScopeGenerator.BuiltDeclaration, among waysToDeclarations: WaysToDeclarations, inTreeOf library: TypeDescription) -> Set<Place> {
		shortestWay(through: declaration, among: waysToDeclarations, inTreeOf: Stop(type: library, seamType: library))?.onward.places ?? []
	}

	/// The declarations of `steps`, the properties in the library's tree that build `declaration`, that a way to the place of
	/// `hole` leads through, as `steps(to:through:startingWith:)` finds one, without those of `known`: an owner that only the place's own
	/// loop leads to is on no such way. With `known` they are at most `ClosedWay.mostClosedOnDeclarations`, and `moreCount` is
	/// how many are left once that many are found, or that a walk of their own would have to decide once twice as many walks
	/// were made.
	private func declarations(
		leadingTo hole: SeamSignature.Hole,
		among steps: [Step],
		building declaration: ScopeGenerator.BuiltDeclaration,
		besides known: [SeamSignature.Hole.DeclaredProperty],
	) -> (declarations: [ClosedOnDeclaration], moreCount: Int) {
		let start = Stop(type: hole.scopeSeamType, seamType: hole.scopeSeamType)
		let place = Place(hole)
		let isPlace = { (step: Step) in step.place == place }
		let toDeclaration = walk(from: [start], inTreeOf: start, avoiding: [declaration])
		var ownersByBuilt = [Stop: OwnersAbove]()
		var searchCount = 0
		var noted = Set(known)
		var declarations = [ClosedOnDeclaration]()
		var left = Set<SeamSignature.Hole.DeclaredProperty>()
		for step in steps {
			guard let built = step.stop, toDeclaration.reaches(step.owner), !noted.contains(step.declared) else { continue }
			let mostSearches = 2 * ClosedWay.mostClosedOnDeclarations
			if ownersByBuilt[built] == nil, searchCount < mostSearches {
				searchCount += 1
				ownersByBuilt[built] = ownersAbove(place, from: built, of: declaration, among: toDeclaration, inTreeOf: start)
			}
			let owners = ownersByBuilt[built]
			guard owners?.onNoWay.contains(step.owner) != true else { continue }
			var isOnWay = owners?.onWay.contains(step.owner) == true
			if noted.count == ClosedWay.mostClosedOnDeclarations || !isOnWay && searchCount == mostSearches {
				left.insert(step.declared)
				continue
			}
			if !isOnWay, let nearest = toDeclaration.way(to: step.owner) {
				searchCount += 1
				isOnWay = walk(from: [built], inTreeOf: start, avoiding: Set(nearest.map(\.identity)).union([declaration]), until: isPlace).wayToEnd != nil
			}
			if isOnWay {
				noted.insert(step.declared)
				declarations.append(step.closedOn)
			}
		}
		return (declarations, left.subtracting(noted).count)
	}

	/// Owners of a declaration, by whether a way leads through each to the declaration and from it on to a place, none
	/// building a declaration twice. An owner in neither needs a walk of its own to tell.
	private struct OwnersAbove {
		/// Those that a way clear of the shortest one from the declaration to the place leads to.
		let onWay: Set<Stop>
		/// Those that every way leads to through something that every way from the declaration to the place builds again.
		let onNoWay: Set<Stop>
	}

	/// What a few walks tell of every stop of `toDeclaration`, the walk from the library `start` that avoided `declaration`,
	/// as an owner of `declaration` above `place`, where the declaration builds `built`.
	private func ownersAbove(_ place: Place, from built: Stop, of declaration: ScopeGenerator.BuiltDeclaration, among toDeclaration: Walk, inTreeOf start: Stop) -> OwnersAbove {
		guard let onward = walk(from: [built], inTreeOf: start, avoiding: [declaration], until: { $0.place == place }).wayToEnd else {
			return OwnersAbove(onWay: [], onNoWay: Set(toDeclaration.stops))
		}
		let builtOnEveryWay = walk(from: [built], inTreeOf: start, avoiding: [declaration]).declarationsBuilt(onEveryWayTo: place.owner, avoiding: declaration)
		return OwnersAbove(
			onWay: Set(walk(from: [start], inTreeOf: start, avoiding: Set(onward.map(\.identity)).union([declaration])).stops),
			onNoWay: toDeclaration.stops(whoseEveryWayBuildsOneOf: builtOnEveryWay, avoiding: declaration),
		)
	}

	/// Walks from `starts` through the tree of `library`, the nearest stops first and the properties of each in declaration
	/// order, until one that `isEnd` accepts: the one search for a shortest way, whose ties go to what is declared first.
	/// It leads through no place of `library`, nor, where `stopsAtFilledPlaces` is `true`, through one that the library fills,
	/// builds neither that library, unless it is a public mock's type (`waysLeadThroughRootAgain`), nor `unbuilt` anywhere, and builds no declaration of `avoided`. Each type once.
	private func walk(
		from starts: [Stop],
		inTreeOf library: Stop,
		avoiding avoided: Set<ScopeGenerator.BuiltDeclaration> = [],
		neverBuilding unbuilt: Stop? = nil,
		stopsAtFilledPlaces: Bool = false,
		until isEnd: (Step) -> Bool = { _ in false },
	) -> Walk {
		var walk = Walk(starts: starts.uniqued())
		var visited = Set(starts + (waysLeadThroughRootAgain ? [] : [library]) + [unbuilt].compactMap(\.self))
		var next = 0
		while next < walk.stops.count {
			let stop = walk.stops[next]
			let steps = steps(from: stop, inTreeOf: library.type)
			next += 1
			GenerationWork.record(steps.count, by: .findingPlaceWays)
			walk.stepsByStop[stop] = steps
			for step in steps {
				if isEnd(step) {
					walk.end = step
					return walk
				} else if step.isFilledPlace, stopsAtFilledPlaces {
					walk.meetsFilledPlace = true
				} else if !step.isPlace, !avoided.contains(step.identity), let stop = step.stop, visited.insert(stop).inserted {
					walk.stepTo[stop] = step
					walk.stops.append(stop)
				}
			}
		}
		return walk
	}

	/// The shortest way from a library to each declaration its tree builds, the first in declaration order among equally short
	/// ones, all told by one walk: no walk comes to a declaration by way of the declaration itself.
	fileprivate struct WaysToDeclarations {
		/// - Parameter walk: A walk from the library through the whole of its tree.
		init(walk: Walk) {
			self.walk = walk
			stepByDeclaration = Dictionary(
				walk.stops.lazy.flatMap { walk.stepsByStop[$0] ?? [] }.filter { !$0.isPlace }.map { ($0.identity, $0) },
				uniquingKeysWith: { first, _ in first },
			)
		}

		/// Whether the library's tree builds `declaration`.
		func lead(to declaration: ScopeGenerator.BuiltDeclaration) -> Bool {
			stepByDeclaration[declaration] != nil
		}

		/// The way to the nearest property that builds `declaration`, that one last, or `nil` where the tree builds none.
		func way(to declaration: ScopeGenerator.BuiltDeclaration) -> [Step]? {
			stepByDeclaration[declaration].flatMap { step in walk.way(to: step.owner).map { $0 + [step] } }
		}

		private let walk: Walk
		private let stepByDeclaration: [ScopeGenerator.BuiltDeclaration: Step]
	}

	/// What a walk found: the stops it came to, the nearest first, and the way to each.
	fileprivate struct Walk {
		init(starts: [Stop]) {
			stops = starts
			self.starts = Set(starts)
		}

		private let starts: Set<Stop>
		/// Whether the walk stopped at a place that the library fills itself.
		var meetsFilledPlace = false

		var stops: [Stop]
		/// The properties each stop the walk went on from leads on through.
		var stepsByStop = [Stop: [Step]]()
		/// The property the walk first came to each stop by.
		var stepTo = [Stop: Step]()
		/// The property the walk ended at.
		var end: Step?

		/// The shortest way to the property the walk ended at, that one last, or `nil` where it found none.
		var wayToEnd: [Step]? {
			end.flatMap { end in way(to: end.owner).map { $0 + [end] } }
		}

		/// The properties that the stops the walk went on from lead on through, each by the place it is: a look at each property
		/// the walk read, once for all the places that share the walk.
		func stepByPlace() -> [Place: Step] {
			let steps = stops.flatMap { stepsByStop[$0] ?? [] }
			return Dictionary(GenerationWork.taking(steps, by: .findingPlaceWays).lazy.map { ($0.place, $0) }, uniquingKeysWith: { first, _ in first })
		}

		/// Whether the walk came to `stop`.
		func reaches(_ stop: Stop) -> Bool {
			starts.contains(stop) || stepTo[stop] != nil
		}

		/// The shortest way to `stop`, empty for one of the walk's starts, or `nil` where the walk didn't come to it.
		func way(to stop: Stop) -> [Step]? {
			guard reaches(stop) else { return nil }
			var way = [Step]()
			var stop = stop
			while let step = stepTo[stop] {
				way.append(step)
				stop = step.owner
			}
			return way.reversed()
		}

		/// The declarations that every way to `stop` builds, none of them building `avoided`, which the walk avoided.
		func declarationsBuilt(onEveryWayTo stop: Stop, avoiding avoided: ScopeGenerator.BuiltDeclaration) -> Set<ScopeGenerator.BuiltDeclaration> {
			let graph = DeclarationGraph(walk: self, avoided: avoided)
			var declarations = Set<ScopeGenerator.BuiltDeclaration>()
			var node = stops.firstIndex(of: stop) ?? 0
			while node != 0 {
				node = graph.dominators[node]
				if node >= stops.count {
					declarations.insert(graph.declarations[node - stops.count])
				}
			}
			return declarations
		}

		/// The stops that every way leads to through one of `declarations`, none of the ways building `avoided`, which the walk
		/// avoided.
		func stops(whoseEveryWayBuildsOneOf declarations: Set<ScopeGenerator.BuiltDeclaration>, avoiding avoided: ScopeGenerator.BuiltDeclaration) -> Set<Stop> {
			let graph = DeclarationGraph(walk: self, avoided: avoided)
			// A stop's dominator is a declaration, whose own is a stop that the walk came to before.
			var isBehind = [Bool](repeating: false, count: stops.count)
			for index in stops.indices.dropFirst() {
				var node = graph.dominators[index]
				if node >= stops.count {
					isBehind[index] = declarations.contains(graph.declarations[node - stops.count])
					node = graph.dominators[node]
				}
				isBehind[index] = isBehind[index] || isBehind[node]
			}
			return Set(zip(stops, isBehind).filter(\.1).map(\.0))
		}

		/// The walk's stops, by their place in `Walk.stops`, and behind them a node for each declaration that leads to a stop,
		/// one for all the types that build the stop by it, so that what stands on every way tells declarations too.
		private struct DeclarationGraph {
			init(walk: Walk, avoided: ScopeGenerator.BuiltDeclaration) {
				let indexByStop = Dictionary(walk.stops.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
				var successors = [[Int]](repeating: [], count: walk.stops.count)
				var declarations = [ScopeGenerator.BuiltDeclaration]()
				var nodesByStop = [[ScopeGenerator.BuiltDeclaration: Int]](repeating: [:], count: walk.stops.count)
				for (index, stop) in walk.stops.enumerated() {
					for step in walk.stepsByStop[stop, default: []] where !step.isPlace && step.identity != avoided {
						guard let target = step.stop.flatMap({ indexByStop[$0] }) else { continue }
						if let node = nodesByStop[target][step.identity] {
							successors[index].append(node)
						} else {
							let node = successors.count
							nodesByStop[target][step.identity] = node
							declarations.append(step.identity)
							successors[index].append(node)
							successors.append([target])
						}
					}
				}
				GenerationWork.record(successors.reduce(0) { $0 + $1.count }, by: .findingPlaceWays)
				self.declarations = declarations
				dominators = ImmediateDominators.find(from: 0, successors: successors, target: \.self)
			}

			/// What each node behind the stops builds.
			let declarations: [ScopeGenerator.BuiltDeclaration]
			let dominators: [Int]
		}

		/// The stops that one way alone leads to, of a walk that avoided nothing: the way to the stop before is the only one,
		/// and one property alone enters the stop, besides those of stops that only the stop itself leads to.
		func stopsWithOneWay() -> Set<Stop> {
			let indexByStop = Dictionary(stops.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
			let successors = stops.map { stop in stepsByStop[stop, default: []].filter { !$0.isPlace }.compactMap { $0.stop.flatMap { indexByStop[$0] } } }
			GenerationWork.record(successors.reduce(0) { $0 + $1.count }, by: .findingPlaceWays)
			let dominators = ImmediateDominators.find(from: 0, successors: successors, target: \.self)
			// Numbers the stops so that those a stop dominates, itself first, are a range. A stop's dominator is on its shortest
			// way, so it comes before it.
			var dominatedCounts = [Int](repeating: 1, count: stops.count)
			for index in stops.indices.dropFirst().reversed() {
				dominatedCounts[dominators[index]] += dominatedCounts[index]
			}
			var numbers = [Int](repeating: 0, count: stops.count)
			var nextNumbers = [Int](repeating: 1, count: stops.count)
			for index in stops.indices.dropFirst() {
				let dominator = dominators[index]
				numbers[index] = nextNumbers[dominator]
				nextNumbers[dominator] += dominatedCounts[index]
				nextNumbers[index] = numbers[index] + 1
			}
			var entrances = [Int](repeating: 0, count: stops.count)
			for (source, targets) in successors.enumerated() {
				for target in targets where !(numbers[target]..<numbers[target] + dominatedCounts[target]).contains(numbers[source]) {
					entrances[target] += 1
				}
			}
			var stopsWithOneWay: Set = [stops[0]]
			for (index, stop) in stops.enumerated() where entrances[index] == 1 {
				if let before = stepTo[stop]?.owner, stopsWithOneWay.contains(before) {
					stopsWithOneWay.insert(stop)
				}
			}
			return stopsWithOneWay
		}
	}
}
