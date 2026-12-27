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

/// Which of a module's declarations lead to an open place of a library's own tree, a place no type of the module fills,
/// and which loops of declarations have a `Sendable` way around them.
/// Found once for the module, in one walk over its declarations and the calls between them, whatever the number of its
/// libraries.
struct WaysToPlaces {
	init(in declarations: TypeFactsModuleDeclarations) {
		let count = declarations.graph.nodes.count
		var parents = [[Int]](repeating: [], count: count)
		var ways = [[Way]](repeating: [], count: count)
		var holdsPlace = [Bool](repeating: false, count: count)
		var children = [Set<Int>](repeating: [], count: count)
		var sendableEdges = [(parent: Int, child: Int)]()
		var toVisit = [Int]()
		for declaration in 0..<count {
			let node = declarations.graph.nodes[declaration]
			guard node.key.leaf == .none else { continue }
			var filledHoleTypes = Set<SeamSignature.HoleType>()
			filledHoleTypes.formUnion(node.scope.seamCall?.holeTypesLeftNil ?? [])
			var isPlaceHere = false
			for child in declarations.children(of: declaration) {
				let childNode = declarations.graph.nodes[child.declaration]
				switch childNode.key.leaf {
				case .hole:
					isPlaceHere = true
					ways[declaration].append(Way(target: child.declaration, property: childNode.property))
					holdsPlace[child.declaration] = true
				case .alias:
					break
				case .none:
					guard !childNode.scope.isUnavailableDependency else { continue }
					if let hole = child.filledHole {
						filledHoleTypes.insert(hole.holeType)
					}
					parents[child.declaration].append(declaration)
					ways[declaration].append(Way(target: child.declaration, property: child.filledHole == nil ? childNode.property : nil))
					children[declaration].insert(child.declaration)
					if (child.filledHole?.property ?? childNode.property)?.propertyType.isSendable == true || child.filledHole?.isSendable == true {
						sendableEdges.append((declaration, child.declaration))
					}
				}
			}
			let passesPlacesOn = node.scope.publicMockCall.map { !$0.passedUpBuilders.isEmpty }
				?? node.scope.seamCall?.calledBuilders.builders.contains { !filledHoleTypes.contains($0.enumKey.holeType) }
			if isPlaceHere || passesPlacesOn == true {
				toVisit.append(declaration)
			}
		}
		var leadsToPlace = [Bool](repeating: false, count: count)
		while let declaration = toVisit.popLast() {
			if !leadsToPlace[declaration] {
				leadsToPlace[declaration] = true
				toVisit += parents[declaration]
			}
		}
		self.leadsToPlace = leadsToPlace
		self.ways = ways
		self.holdsPlace = holdsPlace
		forMockGeneration = declarations.forMockGeneration
		builds = declarations.graph.nodes.map { .init(type: $0.scope.instantiable.concreteInstantiable, property: $0.property?.asValidatedForDependencyCycles) }
		declarationsByValue = declarations.declarationsByValue(joinsEveryBuild: forMockGeneration && ways.contains { $0.contains { $0.property == nil } })
		loops = ScopeGenerator.stronglyConnectedComponents(of: children)
		var typesByLoop = [Int: Set<TypeDescription>]()
		for (loop, type) in zip(loops, builds.lazy.map(\.type)) {
			typesByLoop[loop, default: []].insert(type)
		}
		self.typesByLoop = typesByLoop
		loopsWithSendableWay = Set(sendableEdges.lazy.filter { [loops] in loops[$0.parent] == loops[$0.child] }.map { [loops] in loops[$0.parent] })
	}

	/// Whether each declaration, by its index, builds an open place or leads to one.
	let leadsToPlace: [Bool]
	/// The loop each declaration is in, which declarations that lead to one another share.
	private let loops: [Int]
	private let loopsWithSendableWay: Set<Int>
	/// The types the declarations of each loop build.
	private let typesByLoop: [Int: Set<TypeDescription>]

	/// Whether the declarations are of the module's mocks.
	private let forMockGeneration: Bool

	private struct Way {
		let target: Int
		/// The property the target is built for; `nil` for what fills a place of a called library.
		let property: Property?
	}

	/// The ways out of each declaration, open places among their targets.
	private let ways: [[Way]]
	/// Whether each declaration is an open place. A call of a library that passes one on starts in no particular place.
	private let holdsPlace: [Bool]
	/// The type each declaration builds and the property it builds it for, a lazily instantiated one as the constant it stands
	/// for; `nil` for a root.
	private let builds: [BuildsOnEveryWayToPlaces.Build<TypeDescription, Property?>]

	/// For each declaration, the one it is the same as where a build closes a cycle: a lazily instantiated property is built
	/// at most once, as the constant it stands for (`Property.asValidatedForDependencyCycles`). In a mock, a type that a call of
	/// another module's public mock takes in a fill is also the same as that type built for that property outside the call.
	private let declarationsByValue: [Int]

	/// The properties of each type that start after their siblings in the tree of the library whose own root is `root`: those
	/// that hold an open place or lead to one along a way that closes no loop on every build. Of these, the ones that lead to
	/// one only through the type itself, built again further around a loop, start before the others where the way there goes
	/// through a fill, in a library: a mock keeps their declared order (`BuildsOnEveryWayToPlaces`). So do, in a mock too, those
	/// that lead to one only around a loop entered as a lazily instantiated property, and entered again as the constant the
	/// property stands for: a place may read what they build.
	///
	/// `leadingBackToRoot` holds the properties of each type through which a mock builds its mocked type again
	/// (`TypeBody.Library.propertiesLeadingBackToMockedType`).
	func propertiesStartingLast(beneath root: Int) -> (startingLast: [TypeDescription: [Property: SiblingOrder.Start]], leadingBackToRoot: [TypeDescription: Set<Property>]) {
		var indexByDeclaration = [root: 0]
		var declarations = [root]
		var next = 0
		while next < declarations.count {
			for way in ways[declarations[next]] where (leadsToPlace[way.target] || holdsPlace[way.target]) && indexByDeclaration[way.target] == nil {
				indexByDeclaration[way.target] = declarations.count
				declarations.append(way.target)
			}
			next += 1
		}
		let waysAlongPlaces = declarations.map { declaration in ways[declaration].compactMap { way in indexByDeclaration[way.target].map { (target: $0, isFill: way.property == nil) } } }
		let targets = waysAlongPlaces.map { $0.map(\.target) }
		let dominatorTree = DominatorTree(immediateDominators: MockTreeNamesFromWorld.immediateDominators(count: declarations.count, root: 0, successors: targets), root: 0)
		// The same with a lazily instantiated property and the constant it stands for as one declaration: a loop entered as
		// one closes at the other.
		let firstByValue = Dictionary(declarations.enumerated().map { (declarationsByValue[$1], $0) }, uniquingKeysWith: { first, _ in first })
		let byValue = declarations.map { firstByValue[declarationsByValue[$0], default: 0] }
		// Where no two declarations are one by value, both ways of telling them apart give the same dominators.
		let dominatorTreeByValue: DominatorTree
		if byValue.elementsEqual(declarations.indices) {
			dominatorTreeByValue = dominatorTree
		} else {
			var targetsByValue = [[Int]](repeating: [], count: declarations.count)
			for (source, targets) in targets.enumerated() {
				targetsByValue[byValue[source]] += targets.map { byValue[$0] }
			}
			dominatorTreeByValue = DominatorTree(immediateDominators: MockTreeNamesFromWorld.immediateDominators(count: declarations.count, root: 0, successors: targetsByValue), root: 0)
		}
		var sources = [[Int]](repeating: [], count: declarations.count)
		var sourcesOutsideFills = sources
		// The ways that close a loop on every build only with the lazily instantiated property told apart from its constant.
		var sourcesOfWaysClosingApart = sources
		for (source, ways) in waysAlongPlaces.enumerated() {
			for (target, isFill) in ways where !dominatorTreeByValue.dominates(byValue[target], byValue[source]) {
				if !dominatorTree.dominates(target, source) {
					sources[target].append(source)
					if !isFill {
						sourcesOutsideFills[target].append(source)
					}
				} else {
					sourcesOfWaysClosingApart[target].append(source)
				}
			}
		}
		func leading(along sources: [[Int]], to isTarget: (Int) -> Bool) -> [Bool] {
			var toVisit = declarations.indices.filter { isTarget(declarations[$0]) }
			var leads = [Bool](repeating: false, count: declarations.count)
			while let declaration = toVisit.popLast() {
				if !leads[declaration] {
					leads[declaration] = true
					toVisit += sources[declaration]
				}
			}
			return leads
		}
		let leads = leading(along: sources) { holdsPlace[$0] }
		var leadsAlongWaysClosingApart = leads
		if sourcesOfWaysClosingApart.contains(where: { !$0.isEmpty }) {
			let sourcesWithThoseClosingApart = zip(sources, sourcesOfWaysClosingApart).map { $0 + $1 }
			leadsAlongWaysClosingApart = leading(along: sourcesWithThoseClosingApart) { holdsPlace[$0] }
			GenerationWork.record(declarations.count + sourcesWithThoseClosingApart.lazy.map(\.count).reduce(0, +), by: .bindingTypeBodies)
		}
		let buildsOnEveryWay = forMockGeneration ? nil : BuildsOnEveryWayToPlaces(roots: [0], sources: sources, sourcesOutsideFills: sourcesOutsideFills) { holdsPlace[declarations[$0]] ? nil : builds[declarations[$0]] }
		var properties = [TypeDescription: [Property: SiblingOrder.Start]]()
		for (source, declaration) in declarations.enumerated() {
			for way in ways[declaration] {
				guard let property = way.property, let target = indexByDeclaration[way.target], leadsAlongWaysClosingApart[target], !dominatorTreeByValue.dominates(byValue[target], byValue[source]) else { continue }
				let closesLoopApart = dominatorTree.dominates(target, source)
				let start: SiblingOrder.Start = leads[target] && !closesLoopApart && buildsOnEveryWay?.everyWay(from: target, passes: source) != true ? .last : .afterSiblings
				properties[builds[declaration].type, default: [:]][property] = max(start, properties[builds[declaration].type]?[property] ?? start)
			}
		}
		GenerationWork.record(declarations.count + targets.lazy.map(\.count).reduce(0, +), by: .bindingTypeBodies)
		var propertiesLeadingBack = [TypeDescription: Set<Property>]()
		let rootType = builds[root].type
		if forMockGeneration, declarations.contains(where: { $0 != root && !holdsPlace[$0] && builds[$0].type == rootType }) {
			let leadsBack = leading(along: sources) { $0 != root && !holdsPlace[$0] && builds[$0].type == rootType }
			GenerationWork.record(declarations.count + targets.lazy.map(\.count).reduce(0, +), by: .bindingTypeBodies)
			for declaration in declarations where builds[declaration].type != rootType {
				for way in ways[declaration] {
					guard let property = way.property, let target = indexByDeclaration[way.target], leadsBack[target] else { continue }
					propertiesLeadingBack[builds[declaration].type, default: []].insert(property)
				}
			}
		}
		return (properties, propertiesLeadingBack)
	}

	/// Whether `caller` builds `called` on a way around a loop, some way around which goes through a `Sendable` builder. A call
	/// that enters the loop from outside is on no such way.
	func isInLoopWithSendableWay(from caller: Int, to called: Int) -> Bool {
		loops[caller] == loops[called] && isInLoopWithSendableWay(called)
	}

	/// Whether `declaration` is built again on a way around a loop, some way around which goes through a `Sendable` builder.
	func isInLoopWithSendableWay(_ declaration: Int) -> Bool {
		loopsWithSendableWay.contains(loops[declaration])
	}

	/// Whether the type `caller` builds makes `called` on a way around a loop, whether or not `caller` itself is one of the
	/// loop's declarations: the property a loop is entered by stands outside it, while its type is built again around it.
	func isInLoop(typeBuiltBy caller: Int, making called: Int) -> Bool {
		typesByLoop[loops[called]]?.contains(builds[caller].type) == true
	}
}
