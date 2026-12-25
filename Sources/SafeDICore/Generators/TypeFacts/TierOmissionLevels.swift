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

/// The levels of a place graph drafted to the calls whose tier omits a parameter, read as generation resolves a call's
/// labels (`PublicMockTierOmissionsFromPlaces`): a call's leaf reads its label from the
/// nearest level above it on each route that declares the label. A scope's own declarations hide the parameters of the
/// builder function a lazy cycle closes on, which hide everything above, and a seam's root's own declarations hide the
/// seam's parameters. That level's first declaration of the label that provides the leaf's form is the value, where it
/// is bound before the level's next property. The levels each label is decided at are found once per label, from the
/// root down, so the work grows with the levels and the labels, never with the routes.
///
/// A read of a parameter of a builder function a lazy cycle closes on is the value each call of the function passes: the
/// level that builds the function in line, and each call beneath its scope that closes the cycle on it. A level reached
/// along several routes lists what its variant's function takes at any of its places; a place that takes fewer reads the
/// value its caller holds, which the calls of the function provide, so the one list judges every route.
struct TierOmissionLevels {
	init(world: TypeFactsGraph, assembly: SeamPlacesLevelAssembly, workStep: GenerationWork.Step) {
		self.world = world
		self.assembly = assembly
		places = SeamSignature.Places(levels: assembly.levels, cases: [], declarationLists: assembly.declarationLists)
		var children = [[Int]](repeating: [], count: places.levels.count)
		for (index, level) in places.levels.enumerated() {
			for parent in level.parents {
				children[parent].append(index)
			}
		}
		self.children = children
		self.workStep = workStep
	}

	let world: TypeFactsGraph
	let assembly: SeamPlacesLevelAssembly
	let places: SeamSignature.Places
	/// Each level's children, in level order.
	let children: [[Int]]
	/// The step each label's pass over the levels counts.
	private let workStep: GenerationWork.Step
	private var decidingLevelsByLabel = [String: [Set<Int>]]()

	/// The levels that make a call of the place graph: each level built in line whose next edge is the call, with that
	/// edge's node. A fill that is itself a call is made at the fill's entry level.
	func callLevels() -> [(index: Int, call: TypeFactsDeclaration)] {
		zip(places.levels, assembly.draftedLevels).enumerated().compactMap { index, levelAndDraft in
			let (level, draft) = levelAndDraft
			guard level.closesOn == nil, assembly.inLineLevelByDraft[draft] == index else { return nil }
			let targets = world.edges(from: world.declaration(of: draft.variant))
			let call = world.graph.nodes[Int(targets[targets.startIndex + Int(draft.edge)])]
			guard call.key.isFill else { return (index, call) }
			guard let entryLevel = assembly.entryLevelByCall[draft] else { return nil }
			return (entryLevel, call)
		}
	}

	/// The type the scope of `level` builds.
	func instantiable(ofLevel level: Int) -> Instantiable {
		world.graph.nodes[Int(world.declaration(of: assembly.draftedLevels[level].variant))].scope.instantiable
	}

	/// The declarations of `label` at `level` that a read of it there chooses among: the scope's own, else the parameters
	/// of its builder function a lazy cycle closes on, else, at the root, the seam's parameters. Empty where the level
	/// declares none, and the read looks above.
	func hidingDeclarations(ofLabel label: String, at level: Int) -> [SeamSignature.Places.Declaration] {
		let labelled = places.declarations(ofLevel: level).filter { $0.field.property.label == label && !$0.isReboundByBuilderFunction }
		let own = labelled.filter { !$0.isSeamParameter && !$0.isCycleParameter }
		guard own.isEmpty else { return own }
		let cycleParameters = labelled.filter(\.isCycleParameter)
		guard cycleParameters.isEmpty else { return cycleParameters }
		return labelled.filter(\.isSeamParameter)
	}

	/// For `label`, the levels that decide it on the routes to each level: a level that declares it decides it for itself;
	/// any other is decided where its parents are.
	mutating func decidingLevels(ofLabel label: String) -> [Set<Int>] {
		if let known = decidingLevelsByLabel[label] {
			return known
		}
		var deciding = [Set<Int>](repeating: [], count: places.levels.count)
		let declares = places.levels.indices.map { !hidingDeclarations(ofLabel: label, at: $0).isEmpty }
		var levelsToVisit = [Int]()
		for index in places.levels.indices where declares[index] {
			deciding[index] = [index]
			levelsToVisit.append(index)
		}
		while let level = levelsToVisit.popLast() {
			for child in children[level] where !declares[child] && !deciding[child].isSuperset(of: deciding[level]) {
				deciding[child].formUnion(deciding[level])
				levelsToVisit.append(child)
			}
		}
		GenerationWork.record(places.levels.count, by: workStep)
		decidingLevelsByLabel[label] = deciding
		return deciding
	}

	/// The levels that decide `label` on the routes to `level` alone, as `decidingLevels(ofLabel:)` finds them for every
	/// level: found over `level`'s ancestors only, whose count the pass records, so that a mock whose calls each omit a
	/// label of their own reads, for each call, the levels above it rather than every level of its tree.
	func decidingLevels(ofLabel label: String, at level: Int) -> Set<Int> {
		var ancestors: Set = [level]
		var ancestorsToVisit = [level]
		while let ancestor = ancestorsToVisit.popLast() {
			for parent in places.levels[ancestor].parents where ancestors.insert(parent).inserted {
				ancestorsToVisit.append(parent)
			}
		}
		var deciding = [Int: Set<Int>]()
		var declares = Set<Int>()
		var levelsToVisit = [Int]()
		for ancestor in ancestors.sorted() where !hidingDeclarations(ofLabel: label, at: ancestor).isEmpty {
			declares.insert(ancestor)
			deciding[ancestor] = [ancestor]
			levelsToVisit.append(ancestor)
		}
		while let decided = levelsToVisit.popLast() {
			let decidedBy = deciding[decided, default: []]
			for child in children[decided] where ancestors.contains(child) && !declares.contains(child) && !deciding[child, default: []].isSuperset(of: decidedBy) {
				deciding[child, default: []].formUnion(decidedBy)
				levelsToVisit.append(child)
			}
		}
		GenerationWork.record(ancestors.count, by: workStep)
		return deciding[level, default: []]
	}

	/// The levels that call the builder function of `level`, which a lazy cycle closes on: each level that builds it, and
	/// each level whose next property is a call that closes the cycle on it (`closesOn`) beneath a level of its scope, one
	/// for each property the scope builds next, in level order.
	func callers(ofFunctionAt level: Int) -> [Int] {
		let variant = assembly.draftedLevels[level].variant
		let scopeLevels = places.levels.indices.filter { assembly.draftedLevels[$0].variant == variant && places.levels[$0].parents == places.levels[level].parents }
		// A call closes on the scope's declaration by its label and type: a constant that closes a cycle on a lazily
		// instantiated declaration names it by the instance's property.
		let builtType = places.levels[level].key.builtType
		let entries = Set(places.levels[level].parents.compactMap { parent in places.levels[parent].key.nextProperty?.label })
		var closingLevels = Set<Int>()
		var visited = Set<Int>()
		var levelsToVisit = scopeLevels.flatMap { children[$0] }
		while let visitedLevel = levelsToVisit.popLast() {
			guard visited.insert(visitedLevel).inserted else { continue }
			if let closesOn = places.levels[visitedLevel].closesOn, closesOn.concreteType == builtType, entries.contains(closesOn.property.label) {
				closingLevels.insert(visitedLevel)
			}
			levelsToVisit.append(contentsOf: children[visitedLevel])
		}
		return places.levels[level].parents + closingLevels.sorted()
	}

	/// The declarations a read of `unwrappedProperty` under `label` resolves to, where the first such declaration of the
	/// label at `decidingLevel` provides it: that declaration itself, or, where it is a parameter of a builder function a
	/// lazy cycle closes on, what each call of the function passes it, and the calls of an enclosing function in turn where
	/// a call passes its own parameter on.
	mutating func providers(ofLabel label: String, readingAs unwrappedProperty: Property, decidedAt decidingLevel: Int) -> [SeamSignature.Places.Declaration] {
		func provider(at level: Int) -> SeamSignature.Places.Declaration? {
			guard let provider = hidingDeclarations(ofLabel: label, at: level).first(where: { Self.provides(unwrappedProperty, $0) }),
			      provider.isBoundBeforeNextProperty
			else { return nil }
			return provider
		}
		guard let first = provider(at: decidingLevel) else { return [] }
		guard first.isCycleParameter else { return [first] }
		var found = [SeamSignature.Places.Declaration]()
		var judgedFunctions: Set = [decidingLevel]
		var functionsToJudge = [decidingLevel]
		while let function = functionsToJudge.popLast() {
			for caller in callers(ofFunctionAt: function) {
				for callerDecidingLevel in decidingLevels(ofLabel: label)[caller].sorted() {
					guard let passed = provider(at: callerDecidingLevel) else { continue }
					if !passed.isCycleParameter {
						found.append(passed)
					} else if judgedFunctions.insert(callerDecidingLevel).inserted {
						// A call that passes a function's parameter passes what that function's calls pass.
						functionsToJudge.append(callerDecidingLevel)
					}
				}
			}
		}
		return found
	}

	/// Whether a read of `unwrappedProperty`, or of its optional form, resolves to `declaration`: its property, or the
	/// instance a lazy wrapper offers, as the scope that declares it binds it.
	static func provides(_ unwrappedProperty: Property, _ declaration: SeamSignature.Places.Declaration) -> Bool {
		provides(unwrappedProperty, declaration.field.property, asDeclaredBinding: declaration.isForwarded || declaration.alias != nil || declaration.isSeamParameter)
	}

	/// Whether a read of `unwrappedProperty`, or of its optional form, resolves to `property`, or to the instance it offers as
	/// a lazy wrapper: as it is spelled where `isDeclaredBinding`, and as the type that builds it binds it otherwise.
	static func provides(_ unwrappedProperty: Property, _ property: Property, asDeclaredBinding isDeclaredBinding: Bool) -> Bool {
		let instanceProperty = isDeclaredBinding
			? property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding
			: property.asLazilyInstantiatedInstanceProperty
		return property.asUnwrappedProperty == unwrappedProperty || instanceProperty?.asUnwrappedProperty == unwrappedProperty
	}
}
