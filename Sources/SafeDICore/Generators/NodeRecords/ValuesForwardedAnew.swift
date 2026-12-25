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

/// The declarations a call's fills miss where a library call inside them builds a place of the call again with a value the
/// library forwards anew. The library makes that value in code of its own and hands on the place as this module filled it,
/// with the value nearest the library's call, where the fill should read the library's.
///
/// So once the call, or a library call beneath its fills, forwards a label anew above any place, SafeDI reports each
/// declaration of the label between the call's fills and any call that passes the fill on, this module's own calls included,
/// whichever of these calls forwards the label. That is every declaration `TypeFactsGraph.fillReentryHidings` reports for the
/// label, the rule of a layout that passes fills on by name: telling which of the calls a later round comes through would take
/// the library's own calls, which its file doesn't hold.
///
/// A deliberate gap: where no type on the way declares the label, the place holds the value forwarded a round earlier, and
/// SafeDI reports nothing, as before. Both go once a library publishes such a place as a function of what it forwards.
///
/// The declarations beneath the fills are walked once for the call and once more for each label. Only where a call that builds
/// a place again lies beneath a declaration of the label, so where an error follows, is the label walked twice more, for all
/// its calls and places at once: down from its declarations to what each is above, and up from them to the fills that lead to
/// each (`indicesReached(from:along:work:)`). What is left for each call and place is what the error names. All of it is held
/// until the call is judged.
struct ValuesForwardedAnew {
	/// - Parameters:
	///   - fills: The call's own fills.
	///   - keysPassedOn: The keys of the fills a call beneath them passes on without making their trees again.
	init(world: ModuleFillJudgeWorld, fills: [TypeFactsGraph.ReentryFillEdge], keysPassedOn: Set<String>, work: inout Int) {
		self.world = world
		var keys = Set<String>()
		for index in SeamSignature.Hole.inDeclarationOrder(fills.map(\.hole)) where keys.insert(fills[index].key).inserted {
			if placesByFill[fills[index].target] == nil {
				self.fills.append(fills[index].target)
			}
			placesByFill[fills[index].target, default: []].append(fills[index].hole)
		}
		var pending = self.fills
		while let declaration = pending.popLast() {
			guard childrenByDeclaration[declaration] == nil else { continue }
			let fillEdges = world.reentryFillEdges(of: declaration)
			var children = world.edges(from: declaration).dropLast(fillEdges.count).filter { !world.isLeaf($0) }.map { Child(declaration: $0, declaredAround: []) }
			var keysMet = keysPassedOn
			let ownFills = fillEdges.filter { keysMet.insert($0.key).inserted }
			if !ownFills.isEmpty {
				let declaredByKey = world.reentryFillDeclarations(ofFillsOf: declaration)
				children += ownFills.map { Child(declaration: $0.target, declaredAround: declaredByKey[$0.key] ?? []) }
			}
			work += 1 + children.reduce(0) { $0 + 1 + $1.declaredAround.count }
			childrenByDeclaration[declaration] = children
			for child in children {
				parentsByDeclaration[child.declaration, default: []].append(declaration)
				pending.append(child.declaration)
			}
		}
	}

	/// Each declaration of `label` that is the first on some way from a fill to one of `calls`, once for each place whose fill
	/// leads to it and for each of the calls that it leads to. Beside the calls, only what lies between them and those
	/// declarations, and between those and the fills, is looked at.
	mutating func declarations(of label: String, before calls: [DeclarationID], work: inout Int) -> [DependencyTreeGenerator.DeclarationOnPathToReenteringCall] {
		let ofLabel = declarationsOfLabel(label, work: &work)
		guard !ofLabel.first.isEmpty else { return [] }
		work += calls.count
		let callsBeneath = calls.filter { ofLabel.beneath.contains($0) }.uniqued()
		guard !callsBeneath.isEmpty else { return [] }
		if let made = declarationsByCallsByLabel[label]?[callsBeneath] {
			return made
		} else {
			let ways = waysOfLabel(label, declared: ofLabel, work: &work)
			let made = declarations(of: ofLabel, before: callsBeneath, over: ways, work: &work)
			declarationsByCallsByLabel[label, default: [:]][callsBeneath] = made
			return made
		}
	}

	private struct Child {
		let declaration: DeclarationID
		/// What the library declares around the place the child fills, without the values it takes from the caller; none for a
		/// child its parent builds.
		let declaredAround: [SeamSignature.Hole.UncarriedDeclaration]
	}

	/// A declaration of a label that no other is above, on the way from a fill to `reaching`: by `reaching` itself, for what is
	/// beneath it, or by the library that `caller` calls, around the place that `reaching` fills.
	private struct FirstDeclaration {
		let declaration: SeamSignature.Hole.UncarriedDeclaration
		let reaching: DeclarationID
		/// `nil` for a declaration by `reaching` itself.
		let caller: DeclarationID?

		/// The last on the way from the fill that the label is not declared above.
		var end: DeclarationID {
			caller ?? reaching
		}
	}

	/// A call of a library and the declaration whose scope makes it.
	private struct Call {
		let caller: DeclarationID
		let call: DeclarationID
		let property: Property
	}

	/// The declarations of one label that no other is above.
	private struct DeclarationsOfLabel {
		let first: [FirstDeclaration]
		/// What some declaration of `first` is above.
		let beneath: Set<DeclarationID>
		/// What leads to each declaration that a way from a fill reaches with no declaration of the label above it.
		let reachedFrom: [DeclarationID: [DeclarationID]]
	}

	/// What lies above and beneath each declaration of `DeclarationsOfLabel.first`, each named by its index there.
	private struct WaysOfLabel {
		/// The indices of those that lead to a declaration directly.
		let indicesByReaching: [DeclarationID: Set<Int>]
		/// The indices of those that a scope lies beneath, or makes itself.
		let indicesAbove: [DeclarationID: Set<Int>]
		/// The places whose fills lead to each, in the order the places are declared.
		let placesByIndex: [[SeamSignature.Hole]]
	}

	private let world: ModuleFillJudgeWorld
	/// What the call's own fills build, in the order their places are declared.
	private var fills = [DeclarationID]()
	/// The places that each of `fills` fills, the first of each function that a fill forms.
	private var placesByFill = [DeclarationID: [SeamSignature.Hole]]()
	private var childrenByDeclaration = [DeclarationID: [Child]]()
	private var parentsByDeclaration = [DeclarationID: [DeclarationID]]()
	private var declarationsByLabel = [String: DeclarationsOfLabel]()
	private var waysByLabel = [String: WaysOfLabel]()
	/// What `declarations(of:before:work:)` found, by label and by those of the calls that a declaration of it is above.
	private var declarationsByCallsByLabel = [String: [[DeclarationID]: [DependencyTreeGenerator.DeclarationOnPathToReenteringCall]]]()

	private mutating func declarationsOfLabel(_ label: String, work: inout Int) -> DeclarationsOfLabel {
		if let made = declarationsByLabel[label] {
			return made
		} else {
			var first = [FirstDeclaration]()
			var reachedFrom = [DeclarationID: [DeclarationID]]()
			var met = Set<DeclarationID>()
			var above = fills
			while let declaration = above.popLast() {
				guard met.insert(declaration).inserted else { continue }
				work += 1
				guard let own = world.reentryScopeDeclarations(of: declaration).first(where: { $0.property.label == label }) else {
					for child in childrenByDeclaration[declaration] ?? [] {
						// Any nearer declaration of a label hides the one above it, whatever the type of either.
						if let around = child.declaredAround.first(where: { $0.property.label == label }) {
							first.append(FirstDeclaration(declaration: around, reaching: child.declaration, caller: declaration))
						} else {
							reachedFrom[child.declaration, default: []].append(declaration)
							above.append(child.declaration)
						}
					}
					continue
				}
				first.append(FirstDeclaration(declaration: own, reaching: declaration, caller: nil))
			}
			var beneath = Set<DeclarationID>()
			var pending = [DeclarationID]()
			for declaration in first {
				pending += declaration.caller == nil ? (childrenByDeclaration[declaration.reaching] ?? []).map(\.declaration) : [declaration.reaching]
			}
			while let declaration = pending.popLast() {
				work += 1
				guard beneath.insert(declaration).inserted else { continue }
				pending += (childrenByDeclaration[declaration] ?? []).map(\.declaration)
			}
			let made = DeclarationsOfLabel(first: first, beneath: beneath, reachedFrom: reachedFrom)
			declarationsByLabel[label] = made
			return made
		}
	}

	private mutating func waysOfLabel(_ label: String, declared: DeclarationsOfLabel, work: inout Int) -> WaysOfLabel {
		if let made = waysByLabel[label] {
			return made
		} else {
			let indicesByReaching = Dictionary(grouping: declared.first.indices) { declared.first[$0].reaching }.mapValues { Set($0) }
			let indicesByEnd = Dictionary(grouping: declared.first.indices) { declared.first[$0].end }.mapValues { Set($0) }
			let indicesBeneath = Self.indicesReached(from: indicesByEnd, along: { declared.reachedFrom[$0] ?? [] }, work: &work)
			var placesByIndex = [[SeamSignature.Hole]](repeatedly: [], count: declared.first.count)
			for fill in fills {
				let places = placesByFill[fill] ?? []
				// Each into a list of its own, so the set's order reaches nothing.
				for index in indicesBeneath[fill] ?? [] {
					work += places.count
					placesByIndex[index] += places
				}
			}
			let made = WaysOfLabel(
				indicesByReaching: indicesByReaching,
				indicesAbove: Self.indicesReached(from: indicesByReaching, along: { declaration in (childrenByDeclaration[declaration] ?? []).map(\.declaration) }, work: &work),
				placesByIndex: placesByIndex,
			)
			waysByLabel[label] = made
			return made
		}
	}

	/// `declarations(of:before:work:)` for `calls` that all lie beneath a declaration of the label.
	private func declarations(of ofLabel: DeclarationsOfLabel, before calls: [DeclarationID], over ways: WaysOfLabel, work: inout Int) -> [DependencyTreeGenerator.DeclarationOnPathToReenteringCall] {
		var callsByIndex = [Int: [Call]]()
		for call in calls {
			guard let property = world.property(of: call) else { continue }
			let callers = parentsByDeclaration[call] ?? []
			work += callers.count
			let indicesAroundByCaller = Dictionary(grouping: ways.indicesByReaching[call] ?? []) { ofLabel.first[$0].caller }
			for caller in callers.uniqued() {
				let made = Call(caller: caller, call: call, property: property)
				// Each into a list of its own, so the set's order reaches nothing.
				for index in (ways.indicesAbove[caller] ?? []).union(indicesAroundByCaller[caller] ?? []) {
					work += 1
					callsByIndex[index, default: []].append(made)
				}
			}
		}
		return callsByIndex.sorted { $0.key < $1.key }.flatMap { index, calls in
			calls.flatMap { call in
				ways.placesByIndex[index].map { place in
					DependencyTreeGenerator.DeclarationOnPathToReenteringCall(
						declaration: ofLabel.first[index].declaration,
						pathHole: place,
						callingType: world.scope(of: call.caller).instantiable.concreteInstantiable,
						callProperty: call.property,
						calledSeam: world.scope(of: call.call).instantiable.concreteInstantiable,
					)
				}
			}
		}
	}

	/// The indices that reach each declaration, itself included, from where `indicesByDeclaration` puts them, over the steps of
	/// `next`.
	///
	/// Each declaration is met once, whatever the count of indices. Declarations of one loop share a set, and so does one that
	/// a single set leads to, so a chain costs its length. A set is made only where several meet, at the cost of what they
	/// hold, which is at most a walk for each index.
	private static func indicesReached(from indicesByDeclaration: [DeclarationID: Set<Int>], along next: (DeclarationID) -> [DeclarationID], work: inout Int) -> [DeclarationID: Set<Int>] {
		var numberByDeclaration = [DeclarationID: Int]()
		var declarations = [DeclarationID]()
		var pending = Array(indicesByDeclaration.keys)
		while let declaration = pending.popLast() {
			work += 1
			guard numberByDeclaration[declaration] == nil else { continue }
			numberByDeclaration[declaration] = declarations.count
			declarations.append(declaration)
			pending += next(declaration)
		}
		let arrows = declarations.map { Set(next($0).compactMap { numberByDeclaration[$0] }) }
		let componentByNumber = ScopeGenerator.stronglyConnectedComponents(of: arrows)
		let numbersByComponent = Dictionary(grouping: declarations.indices) { componentByNumber[$0] }
		var sets = [Set<Int>]()
		// The positions in `sets` of those that lead to each component.
		var positionsByComponent = [Int: Set<Int>]()
		var indicesReached = [DeclarationID: Set<Int>]()
		// A component is numbered after every one that it leads to.
		for (component, numbers) in numbersByComponent.sorted(by: { $0.key > $1.key }) {
			let own = numbers.compactMap { indicesByDeclaration[declarations[$0]] }
			let positions = positionsByComponent[component] ?? []
			let position: Int
			if own.isEmpty, positions.count == 1, let only = positions.first {
				position = only
			} else {
				let meeting = own + positions.map { sets[$0] }
				work += meeting.reduce(0) { $0 + $1.count }
				position = sets.count
				sets.append(meeting.reduce(into: Set()) { $0.formUnion($1) })
			}
			for number in numbers {
				indicesReached[declarations[number]] = sets[position]
				for arrow in arrows[number] where componentByNumber[arrow] != component {
					positionsByComponent[componentByNumber[arrow], default: []].insert(position)
				}
			}
		}
		return indicesReached
	}
}
