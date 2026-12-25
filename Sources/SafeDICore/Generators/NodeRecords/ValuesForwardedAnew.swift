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
/// The declarations beneath the fills are walked once for the call and once more for each label. A walk back from a call that
/// builds a place again covers only what a declaration of the label is above, so it is made only for a place whose fill an
/// error then names, and once for the places that the same calls build again. What a walk finds is held until the call is
/// judged: the ways beneath its fills, and for each label a few entries for each declaration there.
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
		let search = Search(label: label, calls: calls.filter { ofLabel.beneath.contains($0) }.uniqued())
		guard !search.calls.isEmpty else { return [] }
		if let made = declarationsBySearch[search] {
			return made
		} else {
			let made = declarations(of: ofLabel, before: search.calls, work: &work)
			declarationsBySearch[search] = made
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
		/// The indices in `first` of those that lead to a declaration directly.
		let indicesByReaching: [DeclarationID: [Int]]
		/// What some declaration of `first` is above.
		let beneath: Set<DeclarationID>
		/// What leads to each declaration that a way from a fill reaches with no declaration of the label above it.
		let reachedFrom: [DeclarationID: [DeclarationID]]
	}

	/// The calls of a search that lie beneath a declaration of the label.
	private struct Search: Hashable {
		let label: String
		let calls: [DeclarationID]
	}

	private let world: ModuleFillJudgeWorld
	/// What the call's own fills build, in the order their places are declared.
	private var fills = [DeclarationID]()
	/// The places that each of `fills` fills, the first of each function that a fill forms.
	private var placesByFill = [DeclarationID: [SeamSignature.Hole]]()
	private var childrenByDeclaration = [DeclarationID: [Child]]()
	private var parentsByDeclaration = [DeclarationID: [DeclarationID]]()
	private var declarationsByLabel = [String: DeclarationsOfLabel]()
	private var declarationsBySearch = [Search: [DependencyTreeGenerator.DeclarationOnPathToReenteringCall]]()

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
			var indicesByReaching = [DeclarationID: [Int]]()
			var beneath = Set<DeclarationID>()
			var pending = [DeclarationID]()
			for (index, declaration) in first.enumerated() {
				indicesByReaching[declaration.reaching, default: []].append(index)
				pending += declaration.caller == nil ? (childrenByDeclaration[declaration.reaching] ?? []).map(\.declaration) : [declaration.reaching]
			}
			while let declaration = pending.popLast() {
				work += 1
				guard beneath.insert(declaration).inserted else { continue }
				pending += (childrenByDeclaration[declaration] ?? []).map(\.declaration)
			}
			let made = DeclarationsOfLabel(first: first, indicesByReaching: indicesByReaching, beneath: beneath, reachedFrom: reachedFrom)
			declarationsByLabel[label] = made
			return made
		}
	}

	/// `declarations(of:before:work:)` for `calls` that all lie beneath a declaration of the label.
	private func declarations(of ofLabel: DeclarationsOfLabel, before calls: [DeclarationID], work: inout Int) -> [DependencyTreeGenerator.DeclarationOnPathToReenteringCall] {
		var callsByIndex = [Int: [Call]]()
		for call in calls {
			guard let property = world.property(of: call) else { continue }
			for caller in (parentsByDeclaration[call] ?? []).uniqued() {
				let made = Call(caller: caller, call: call, property: property)
				var indices = Set((ofLabel.indicesByReaching[call] ?? []).filter { ofLabel.first[$0].caller == caller })
				var met = Set<DeclarationID>()
				var pending = [caller]
				while let declaration = pending.popLast() {
					work += 1
					let indicesHere = ofLabel.indicesByReaching[declaration] ?? []
					guard !indicesHere.isEmpty || ofLabel.beneath.contains(declaration), met.insert(declaration).inserted else { continue }
					indices.formUnion(indicesHere)
					pending += parentsByDeclaration[declaration] ?? []
				}
				// Each into a list of its own, so the set's order reaches nothing.
				for index in indices {
					callsByIndex[index, default: []].append(made)
				}
			}
		}
		return callsByIndex.sorted { $0.key < $1.key }.flatMap { index, calls in
			let first = ofLabel.first[index]
			let places = places(leadingTo: first.caller ?? first.reaching, reachedFrom: ofLabel.reachedFrom, work: &work)
			return calls.flatMap { call in
				places.map { place in
					DependencyTreeGenerator.DeclarationOnPathToReenteringCall(
						declaration: first.declaration,
						pathHole: place,
						callingType: world.scope(of: call.caller).instantiable.concreteInstantiable,
						callProperty: call.property,
						calledSeam: world.scope(of: call.call).instantiable.concreteInstantiable,
					)
				}
			}
		}
	}

	/// The places whose fills lead to `declaration` over the ways of `reachedFrom`.
	private func places(leadingTo declaration: DeclarationID, reachedFrom: [DeclarationID: [DeclarationID]], work: inout Int) -> [SeamSignature.Hole] {
		var places = [SeamSignature.Hole]()
		var met = Set<DeclarationID>()
		var pending = [declaration]
		while let declaration = pending.popLast() {
			work += 1
			guard met.insert(declaration).inserted else { continue }
			places += placesByFill[declaration] ?? []
			pending += reachedFrom[declaration] ?? []
		}
		return places
	}
}
