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

/// Which places of a loop of library types stay `nil`, where one fill is an error only while another is made
/// (`DependencyTreeGenerator.settleLoop`).
///
/// A fill is an error for a label that its tree reads and isn’t handed. Its tree reads the label itself, or builds a type that
/// does, also through what fills a place of a library type that it builds. So whether it is an error depends on which of those
/// places are filled. This starts from what is certain. A fill that surely reads such a label is an error, and then no other
/// tree reads anything through it. A fill that can’t read one any more is made, and what other trees read through it is
/// certain. Fills that are left need one another, and stay undecided.
///
/// It reads what settling the loop with every fill made found. Settling the loop with its places left `nil` checks it.
struct FillsRefusedInTurn {
	/// - Parameters:
	///   - placesInDoubt: The places whose fills are errors where every fill is made.
	///   - refusedPlaces: Those of them whose fills are errors whatever the others ask for.
	///   - seamRoots: The signatures of the library types of the loop, settled as if every fill were made, and of those they call.
	///   - loopTypes: The library types of the loop.
	///   - fulfillingType: The type that fills a hole, if any does.
	init(
		placesInDoubt: [PlaceOfCallLeftNil],
		refusedPlaces: [PlaceOfCallLeftNil],
		seamRoots: [TypeDescription: ScopeGenerator.SeamRoot?],
		loopTypes: [Instantiable],
		instantiables: [TypeDescription: Instantiable],
		fulfillingType: (SeamSignature.Hole) -> TypeDescription?,
	) {
		var graph = Graph(labels: placesInDoubt.reduce(into: Set<String>()) { $0.formUnion($1.labelsNotHanded ?? []) })
		graph.addTypes(beneath: loopTypes, calling: seamRoots, in: instantiables, fulfillingType: fulfillingType)
		let nodesInDoubt = placesInDoubt.map { graph.node(ofPlaceOf: $0.calledType, fillCaseKey: $0.fillCaseKey) }
		let refusedNodes = refusedPlaces.map { graph.node(ofPlaceOf: $0.calledType, fillCaseKey: $0.fillCaseKey) }
		let labelsByPlace = zip(nodesInDoubt, placesInDoubt).map { (place: $0, labels: graph.nodes(ofLabels: $1.labelsNotHanded ?? [])) }
		graph.leaveOutBuildsLeadingBack(exceptThroughFillsOf: labelsByPlace)
		var decisions = Decisions(graph: graph, placesInDoubt: labelsByPlace)
		// Types that don’t tell what settling the loop found can’t tell what follows from it.
		let isComplete = decisions.possibleReads.isSuperset(of: graph.readsOfLoopTypes) && decisions.readsWithEveryFillMade.allSatisfy { !graph.nodesOfLoopTypes.contains($0.type) || graph.readsOfLoopTypes.contains($0) }
		decisions.decide(refusing: refusedNodes)
		placesThatStayNil = zip(nodesInDoubt, placesInDoubt).filter { !isComplete || !decisions.isMade[$0.0] }.map(\.1)
	}

	/// The places of those in doubt whose fills are errors, or for which that stays undecided, in the order given.
	let placesThatStayNil: [PlaceOfCallLeftNil]

	/// A label that the tree of a type reads of what is around it.
	private struct Read: Hashable {
		let type: Int
		let label: Int
	}

	/// One type that builds another.
	private struct Build {
		let builder: Int
		let builtType: Int
		/// The place that the built type fills, if it is one of a library type that the builder is.
		let place: Int?
		/// The labels that the built type’s tree is given there, and so doesn’t read of what is around the builder.
		let labelsGiven: Set<Int>
		/// The labels that the built type’s tree isn’t given on every way there. A fill that reads one is an error, so none
		/// surely reads one of what is around the builder.
		let labelsNotGivenOnSomeWay: Set<Int>
	}

	/// Which types build which, and which of them read the labels that some fill isn’t handed.
	private struct Graph {
		init(labels: Set<String>) {
			for label in labels.sorted() {
				labelNodes[label] = labelNodes.count
			}
		}

		private var labelNodes = [String: Int]()
		private var typeNodes = [TypeDescription: Int]()
		private(set) var builds = [Build]()
		/// By type, the indices in `builds` of what builds it.
		private var buildsOfType = [[Int]]()
		/// By type, the indices in `builds` of what builds it, but for the builds that only lead back to the type itself. A
		/// type reads nothing more through itself.
		private var buildsLeadingOn = [[Int]]()
		/// The builds that lead back to a type through the fill of a place that this label isn’t handed.
		private var buildsLeadingBack = [Read: [Int]]()
		/// The labels that a type reads itself, or that the tree of a library type outside the loop asks for.
		private(set) var ownReads = Set<Read>()
		/// What the initializers of the library types of the loop ask for where every fill is made.
		private(set) var readsOfLoopTypes = Set<Read>()
		private(set) var nodesOfLoopTypes = Set<Int>()
		/// By library type called and by the case of its fill.
		private var placeNodes = [TypeDescription: [String: Int]]()
		/// By place, the types that fill it.
		private(set) var typesFillingPlaces = [Set<Int>]()

		private mutating func node(ofType type: TypeDescription) -> Int {
			if let node = typeNodes[type] {
				return node
			} else {
				let node = buildsOfType.count
				typeNodes[type] = node
				buildsOfType.append([])
				return node
			}
		}

		mutating func node(ofPlaceOf calledType: TypeDescription, fillCaseKey: String) -> Int {
			if let node = placeNodes[calledType]?[fillCaseKey] {
				return node
			} else {
				let node = typesFillingPlaces.count
				placeNodes[calledType, default: [:]][fillCaseKey] = node
				typesFillingPlaces.append([])
				return node
			}
		}

		/// The nodes of those of `labels` that some fill isn’t handed.
		func nodes(ofLabels labels: some Sequence<String>) -> Set<Int> {
			Set(labels.compactMap { labelNodes[$0] })
		}

		/// The builds through which a read of a type becomes one of its builders, where that tells anything.
		func buildsToFollow(from read: Read) -> [Int] {
			let builds = buildsLeadingOn[read.type] + (buildsLeadingBack[read] ?? [])
			GenerationWork.record(builds.count, by: .findingPlacesLeftNil)
			return builds
		}

		/// Leaves out the builds of a type by one that only the type itself leads to. A library type with many places, each filled
		/// by a type that builds the library type again, would otherwise read each label once more through every place. Only what
		/// fills a place is asked whether it reads the labels that the place isn’t handed.
		mutating func leaveOutBuildsLeadingBack(exceptThroughFillsOf placesInDoubt: [(place: Int, labels: Set<Int>)]) {
			var labelsAskedFor = [Int: Set<Int>]()
			for (place, labels) in placesInDoubt {
				for type in typesFillingPlaces[place] {
					labelsAskedFor[type, default: []].formUnion(labels)
				}
			}
			// For a type with one builder, the first type above it that has several or is a library type of the loop, and the
			// labels asked for on the way there. None for a type that no such type leads to.
			var ends = [(type: Int, labels: Set<Int>)?](repeating: nil, count: buildsOfType.count)
			var isVisited = Array(repeating: false, count: buildsOfType.count)
			for type in buildsOfType.indices {
				var way = [Int]()
				var typeAbove = type
				while !isVisited[typeAbove], hasOneBuilder(typeAbove) {
					isVisited[typeAbove] = true
					way.append(typeAbove)
					typeAbove = builds[buildsOfType[typeAbove][0]].builder
				}
				var end = hasOneBuilder(typeAbove) ? ends[typeAbove] : (typeAbove, [])
				for type in way.reversed() {
					end?.labels.formUnion(labelsAskedFor[type] ?? [])
					ends[type] = end
					GenerationWork.record(1 + (end?.labels.count ?? 0), by: .findingPlacesLeftNil)
				}
			}
			for type in buildsOfType.indices {
				var buildsLeadingOn = [Int]()
				for build in buildsOfType[type] {
					if let end = ends[builds[build].builder], end.type == type {
						for label in end.labels {
							buildsLeadingBack[Read(type: type, label: label), default: []].append(build)
						}
					} else {
						buildsLeadingOn.append(build)
					}
				}
				self.buildsLeadingOn.append(buildsLeadingOn)
			}
		}

		private func hasOneBuilder(_ type: Int) -> Bool {
			buildsOfType[type].count == 1 && !nodesOfLoopTypes.contains(type)
		}

		private mutating func add(_ build: Build) {
			buildsOfType[build.builtType].append(builds.count)
			builds.append(build)
		}

		private mutating func addOwnRead(of label: String, by type: Int) {
			if let label = labelNodes[label] {
				ownReads.insert(Read(type: type, label: label))
			}
		}

		/// Adds what the trees of `loopTypes` build, with what fills the places of the library types they call, and which of
		/// these types read the labels.
		mutating func addTypes(
			beneath loopTypes: [Instantiable],
			calling seamRoots: [TypeDescription: ScopeGenerator.SeamRoot?],
			in instantiables: [TypeDescription: Instantiable],
			fulfillingType: (SeamSignature.Hole) -> TypeDescription?,
		) {
			let typesOfLoop = Set(loopTypes.map(\.concreteInstantiable))
			var typesToVisit = loopTypes
			var visitedTypes = typesOfLoop
			func addBuild(of type: TypeDescription, by builder: Int, filling place: Int?, giving labelsGiven: Set<Int>, butNotOnSomeWay labelsNotGivenOnSomeWay: Set<Int>, to graph: inout Graph) {
				guard let instantiable = instantiables[type] else { return }
				if visitedTypes.insert(instantiable.concreteInstantiable).inserted {
					typesToVisit.append(instantiable)
				}
				let builtType = graph.node(ofType: instantiable.concreteInstantiable)
				if let place {
					graph.typesFillingPlaces[place].insert(builtType)
				}
				graph.add(Build(builder: builder, builtType: builtType, place: place, labelsGiven: labelsGiven, labelsNotGivenOnSomeWay: labelsNotGivenOnSomeWay))
			}
			while let instantiable = typesToVisit.popLast() {
				let type = instantiable.concreteInstantiable
				let node = node(ofType: type)
				let signature = (seamRoots[type] ?? nil)?.signature
				for hole in signature?.holes ?? [] {
					guard let fulfillingType = fulfillingType(hole) else { continue }
					let labelsNotGivenOnSomeWay = nodes(ofLabels: hole.labelsNoFillIsHandedOnSomeWay.labels)
					let place = self.node(ofPlaceOf: type, fillCaseKey: hole.fillCaseKey)
					addBuild(of: fulfillingType, by: node, filling: place, giving: nodes(ofLabels: hole.fields.lazy.map(\.property.label)).subtracting(labelsNotGivenOnSomeWay), butNotOnSomeWay: labelsNotGivenOnSomeWay, to: &self)
				}
				if let signature, !typesOfLoop.contains(type) {
					for parameter in signature.parameters {
						addOwnRead(of: parameter.property.label, by: node)
					}
				} else {
					let labelsGiven = nodes(ofLabels: instantiable.dependencies.lazy.filter { !$0.source.isReceived }.map(\.property.label))
					for dependency in instantiable.dependencies {
						switch dependency.source {
						case .instantiated:
							addBuild(of: dependency.asInstantiatedType, by: node, filling: nil, giving: labelsGiven, butNotOnSomeWay: [], to: &self)
						case .received:
							addOwnRead(of: dependency.property.label, by: node)
						case let .aliased(fulfillingProperty, _, _):
							addOwnRead(of: fulfillingProperty.label, by: node)
						case .forwarded:
							break
						}
					}
				}
			}
			for loopType in loopTypes {
				let node = node(ofType: loopType.concreteInstantiable)
				nodesOfLoopTypes.insert(node)
				for label in nodes(ofLabels: ((seamRoots[loopType.concreteInstantiable] ?? nil)?.signature.parameters ?? []).lazy.map(\.property.label)) {
					readsOfLoopTypes.insert(Read(type: node, label: label))
				}
			}
		}
	}

	/// Decides which fills are made. A read is possible while a way to a type that reads the label itself is left on which no
	/// fill is an error, and certain once every fill on one such way is made.
	private struct Decisions {
		/// - Parameter placesInDoubt: The places in doubt, each with the labels that its fill reads and isn’t handed. One of no
		///   label stays undecided.
		init(graph: Graph, placesInDoubt: [(place: Int, labels: Set<Int>)]) {
			self.graph = graph
			let placeCount = graph.typesFillingPlaces.count
			isMade = Array(repeating: true, count: placeCount)
			isRefused = Array(repeating: false, count: placeCount)
			countsOfReadsNotHanded = Array(repeating: 0, count: placeCount)
			readsAwaitingPlaces = Array(repeating: [], count: placeCount)
			readsFoundThroughPlaces = Array(repeating: [], count: placeCount)
			// Sorted, so that each run takes the same steps.
			ownReads = graph.ownReads.sorted { ($0.label, $0.type) < ($1.label, $1.type) }
			possibleReads = graph.ownReads
			for (place, labels) in placesInDoubt {
				isMade[place] = false
				for type in graph.typesFillingPlaces[place].sorted() {
					for label in labels.sorted() {
						placesRefusedByReads[Read(type: type, label: label), default: []].append(place)
						countsOfReadsNotHanded[place] += 1
					}
				}
			}
			// The reads of labels that every way gives are found first, since those are certain where every fill is made.
			let buildsNotGivingLabels = findPossibleReads(from: ownReads, throughBuildsNotGivingLabels: false)
			readsWithEveryFillMade = possibleReads
			for (read, build) in buildsNotGivingLabels where addPossibleRead(read, through: build) {
				findPossibleReads(from: [read])
			}
		}

		private let graph: Graph
		private let ownReads: [Read]
		/// By place, whether its fill is made. One in doubt isn’t, until that is certain.
		private(set) var isMade: [Bool]
		/// By place, whether its fill is surely an error.
		private var isRefused: [Bool]
		private(set) var possibleReads: Set<Read>
		/// The reads that are certain where every fill is made.
		private(set) var readsWithEveryFillMade = Set<Read>()
		/// The build that each possible read was found through, on a way to a type that reads the label itself. Such a type’s own
		/// read has none.
		private var buildsOfPossibleReads = [Read: Int]()
		/// The other builds that a possible read was met through and that weren’t looked at since for another way to it.
		private var otherBuildsOfPossibleReads = [Read: [Int]]()
		/// By possible read and by place, the reads that were found through it.
		private var readsFoundThroughReads = [Read: [Read]]()
		private var readsFoundThroughPlaces: [[Read]]
		private var certainReads = Set<Read>()
		/// By place, the reads that are certain once its fill is made.
		private var readsAwaitingPlaces: [[Read]]
		private var placesRefusedByReads = [Read: [Int]]()
		/// By place, how many reads that would make its fill an error are possible.
		private var countsOfReadsNotHanded: [Int]

		mutating func decide(refusing refusedPlaces: [Int]) {
			var placesToRefuse = refusedPlaces
			var certainReadsToVisit = ownReads
			while !certainReadsToVisit.isEmpty || !placesToRefuse.isEmpty {
				if let read = certainReadsToVisit.popLast() {
					guard certainReads.insert(read).inserted else { continue }
					placesToRefuse += placesRefusedByReads[read] ?? []
					for build in graph.buildsToFollow(from: read).map({ graph.builds[$0] }) where passes(read.label, through: build) && !build.labelsNotGivenOnSomeWay.contains(read.label) {
						let readOfBuilder = Read(type: build.builder, label: read.label)
						if let place = build.place, !isMade[place] {
							readsAwaitingPlaces[place].append(readOfBuilder)
						} else {
							certainReadsToVisit.append(readOfBuilder)
						}
					}
				} else {
					// All of them at once: what several of them lead to is looked for on other ways only once.
					var newlyRefusedPlaces = [Int]()
					for place in placesToRefuse where !isRefused[place] {
						isRefused[place] = true
						newlyRefusedPlaces.append(place)
					}
					placesToRefuse = []
					for placeMade in placesMade(byRefusing: newlyRefusedPlaces) {
						isMade[placeMade] = true
						certainReadsToVisit += readsAwaitingPlaces[placeMade]
					}
				}
			}
		}

		/// Whether the builder’s tree reads `label` of what is around it where the built type’s does.
		private func passes(_ label: Int, through build: Build) -> Bool {
			!build.labelsGiven.contains(label) && !(build.place.map { isRefused[$0] } ?? false)
		}

		/// Finds the reads that follow from `reads`. Returns those that would follow only through a build that doesn’t give the
		/// label on some way, unless these count too.
		@discardableResult
		private mutating func findPossibleReads(from reads: [Read], throughBuildsNotGivingLabels: Bool = true) -> [(read: Read, build: Int)] {
			var readsLeftOut = [(read: Read, build: Int)]()
			var readsToVisit = reads
			var visitedCount = 0
			while visitedCount < readsToVisit.count {
				let read = readsToVisit[visitedCount]
				visitedCount += 1
				for build in graph.buildsToFollow(from: read) where passes(read.label, through: graph.builds[build]) {
					let readOfBuilder = Read(type: graph.builds[build].builder, label: read.label)
					if !throughBuildsNotGivingLabels, graph.builds[build].labelsNotGivenOnSomeWay.contains(read.label) {
						readsLeftOut.append((readOfBuilder, build))
					} else if addPossibleRead(readOfBuilder, through: build) {
						readsToVisit.append(readOfBuilder)
					}
				}
			}
			return readsLeftOut
		}

		/// Returns whether the read is new. Of one found before, `build` is kept as another way.
		private mutating func addPossibleRead(_ read: Read, through build: Int) -> Bool {
			guard possibleReads.insert(read).inserted else {
				otherBuildsOfPossibleReads[read, default: []].append(build)
				return false
			}
			buildsOfPossibleReads[read] = build
			readsFoundThroughReads[Read(type: graph.builds[build].builtType, label: read.label), default: []].append(read)
			if let place = graph.builds[build].place {
				readsFoundThroughPlaces[place].append(read)
			}
			return true
		}

		/// The next of the other builds that `read` was met through that still leads to it, if any does. None is looked at twice:
		/// a refused fill stays refused, and a read of what is built that comes back meets its builds again.
		private mutating func nextBuild(leadingTo read: Read) -> Int? {
			while let build = otherBuildsOfPossibleReads[read]?.popLast() {
				GenerationWork.record(1, by: .findingPlacesLeftNil)
				if passes(read.label, through: graph.builds[build]), possibleReads.contains(Read(type: graph.builds[build].builtType, label: read.label)) {
					return build
				}
			}
			return nil
		}

		/// Takes the reads away that no way is left for without the fills of `places`. Returns the places whose fills no possible
		/// read makes an error any more.
		private mutating func placesMade(byRefusing places: [Int]) -> [Int] {
			var readsToTakeAway = places.flatMap { place in
				readsFoundThroughPlaces[place].filter { read in
					buildsOfPossibleReads[read].map { graph.builds[$0].place == place } ?? false
				}
			}
			var readsWithoutWay = [Read]()
			while let read = readsToTakeAway.popLast() {
				guard possibleReads.remove(read) != nil else { continue }
				buildsOfPossibleReads[read] = nil
				readsWithoutWay.append(read)
				readsToTakeAway += (readsFoundThroughReads.removeValue(forKey: read) ?? []).filter { readOfBuilder in
					buildsOfPossibleReads[readOfBuilder].map { graph.builds[$0].builtType == read.type } ?? false
				}
			}
			var readsWithAnotherWay = [Read]()
			for read in readsWithoutWay where !possibleReads.contains(read) {
				if let build = nextBuild(leadingTo: read), addPossibleRead(read, through: build) {
					readsWithAnotherWay.append(read)
				}
			}
			findPossibleReads(from: readsWithAnotherWay)
			var placesMade = [Int]()
			for read in readsWithoutWay where !possibleReads.contains(read) {
				for place in placesRefusedByReads[read] ?? [] {
					countsOfReadsNotHanded[place] -= 1
					if countsOfReadsNotHanded[place] == 0, !isRefused[place] {
						placesMade.append(place)
					}
				}
			}
			return placesMade
		}
	}
}
