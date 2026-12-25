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
/// a place again lies beneath a declaration of the label, so where an error follows, is the label looked for further, for all
/// its calls and places at once. The error then names every such declaration, call and place, but not every pair of them, whose
/// number grows with one times the other: a declaration comes with the nearest call beneath it, a call with the nearest
/// declaration above it, and a place with the nearest declaration beneath it. A walk that meets each type once finds each of
/// these. All of it is held until the call is judged.
struct ValuesForwardedAnew {
	/// - Parameters:
	///   - fills: The call's own fills.
	///   - keysPassedOn: The keys of the fills a call beneath them passes on without making their trees again.
	///   - callsByLabel: The calls to look above for each label.
	init(world: ModuleFillJudgeWorld, fills: [TypeFactsGraph.ReentryFillEdge], keysPassedOn: Set<String>, callsByLabel: [String: Set<DeclarationID>], work: inout Int) {
		self.world = world
		self.callsByLabel = callsByLabel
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

	/// The declarations of `label` that are the first on some way from a fill to one of `calls`, each with a call beneath it and
	/// with places whose fills lead to it. The calls are among those of the label that this was made with, and each that has a
	/// declaration above it is named with one. A declaration named only with a call of another place's is left out.
	mutating func declarations(of label: String, before calls: [DeclarationID], work: inout Int) -> [DependencyTreeGenerator.DeclarationOnPathToReenteringCall] {
		let waysByCall = waysOfLabel(label, work: &work)
		work += calls.count
		return calls.uniqued().flatMap { call in
			let ways = waysByCall[call] ?? []
			work += ways.count
			return ways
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
	private struct Call: Hashable {
		let caller: DeclarationID
		let call: DeclarationID
	}

	/// The declarations of one label that no other is above.
	private struct DeclarationsOfLabel {
		var first = [FirstDeclaration]()
		/// What leads to each declaration that a way from a fill reaches with no declaration of the label above it.
		var reachedFrom = [DeclarationID: [DeclarationID]]()
		/// The position in `fills` of the nearest fill above each of those declarations.
		var fillAbove = [DeclarationID: Int]()
	}

	private let world: ModuleFillJudgeWorld
	private let callsByLabel: [String: Set<DeclarationID>]
	/// What the call's own fills build, in the order their places are declared.
	private var fills = [DeclarationID]()
	/// The places that each of `fills` fills, the first of each function that a fill forms.
	private var placesByFill = [DeclarationID: [SeamSignature.Hole]]()
	private var childrenByDeclaration = [DeclarationID: [Child]]()
	private var parentsByDeclaration = [DeclarationID: [DeclarationID]]()
	/// For each label, the declarations named with each call.
	private var waysByLabel = [String: [DeclarationID: [DependencyTreeGenerator.DeclarationOnPathToReenteringCall]]]()

	private func declarationsOfLabel(_ label: String, work: inout Int) -> DeclarationsOfLabel {
		var declared = DeclarationsOfLabel()
		declared.fillAbove = Self.nearest(
			of: fills.enumerated().map { (declaration: $1, position: $0) },
			along: { declaration in
				if let own = world.reentryScopeDeclarations(of: declaration).first(where: { $0.property.label == label }) {
					declared.first.append(FirstDeclaration(declaration: own, reaching: declaration, caller: nil))
					return []
				} else {
					return (childrenByDeclaration[declaration] ?? []).compactMap { child in
						// Any nearer declaration of a label hides the one above it, whatever the type of either.
						if let around = child.declaredAround.first(where: { $0.property.label == label }) {
							declared.first.append(FirstDeclaration(declaration: around, reaching: child.declaration, caller: declaration))
							return nil
						} else {
							declared.reachedFrom[child.declaration, default: []].append(declaration)
							return child.declaration
						}
					}
				}
			},
			work: &work,
		)
		return declared
	}

	private mutating func waysOfLabel(_ label: String, work: inout Int) -> [DeclarationID: [DependencyTreeGenerator.DeclarationOnPathToReenteringCall]] {
		if let made = waysByLabel[label] {
			return made
		} else {
			let made = makeWays(ofLabel: label, work: &work)
			waysByLabel[label] = made
			return made
		}
	}

	private func makeWays(ofLabel label: String, work: inout Int) -> [DeclarationID: [DependencyTreeGenerator.DeclarationOnPathToReenteringCall]] {
		let declared = declarationsOfLabel(label, work: &work)
		guard !declared.first.isEmpty else { return [:] }
		let declarationAbove = Self.nearest(
			of: declared.first.enumerated().map { (declaration: $1.reaching, position: $0) },
			along: { (childrenByDeclaration[$0] ?? []).map(\.declaration) },
			work: &work,
		)
		// Sorted, since the order of a set would decide between two calls that are equally near.
		let calls = (callsByLabel[label] ?? []).sorted().flatMap { call in
			(parentsByDeclaration[call] ?? []).uniqued().map { Call(caller: $0, call: call) }
		}
		// Only what lies beneath a declaration, or makes one, is on a way from it.
		let callBeneath = Self.nearest(
			of: calls.enumerated().map { (declaration: $1.caller, position: $0) }.filter { declarationAbove[$0.declaration] != nil },
			along: { (parentsByDeclaration[$0] ?? []).filter { declarationAbove[$0] != nil } },
			work: &work,
		)
		// A library that builds a place again to fill one of its own is a call right beneath what it declares around that one.
		var indexAroundByCall = [Call: Int]()
		for (index, first) in declared.first.enumerated() {
			if let caller = first.caller {
				indexAroundByCall[Call(caller: caller, call: first.reaching)] = index
			}
		}
		let indexAbove = calls.map { indexAroundByCall[$0] ?? declarationAbove[$0.caller] }
		var positionByAroundCall = [Call: Int]()
		for (position, call) in calls.enumerated() where indexAroundByCall[call] != nil {
			positionByAroundCall[call] = position
		}
		work += declared.first.count + calls.count
		var positionsByIndex = [[Int]](repeatedly: [], count: declared.first.count)
		for (position, index) in indexAbove.enumerated() {
			if let index {
				positionsByIndex[index].append(position)
			}
		}
		for (index, first) in declared.first.enumerated() {
			let around = first.caller.flatMap { positionByAroundCall[Call(caller: $0, call: first.reaching)] }
			if let position = around ?? callBeneath[first.reaching], indexAbove[position] != index {
				positionsByIndex[index].append(position)
			}
		}
		let placesByIndex = placesLeading(to: declared, among: declared.first.indices.filter { !positionsByIndex[$0].isEmpty }, work: &work)
		var waysByCall = [DeclarationID: [DependencyTreeGenerator.DeclarationOnPathToReenteringCall]]()
		for (index, positions) in positionsByIndex.enumerated() {
			for call in positions.map({ calls[$0] }) {
				guard let property = world.property(of: call.call) else { continue }
				work += 1
				waysByCall[call.call, default: []].append(DependencyTreeGenerator.DeclarationOnPathToReenteringCall(
					declaration: declared.first[index].declaration,
					pathHoles: placesByIndex[index],
					callingType: world.scope(of: call.caller).instantiable.concreteInstantiable,
					callProperty: property,
					calledSeam: world.scope(of: call.call).instantiable.concreteInstantiable,
				))
			}
		}
		return waysByCall
	}

	/// The places named with each declaration of `declared.first` that `indices` holds: every place whose fill it is the
	/// nearest beneath, and the first place of the nearest fill above it.
	private func placesLeading(to declared: DeclarationsOfLabel, among indices: [Int], work: inout Int) -> [[SeamSignature.Hole]] {
		let declarationBeneath = Self.nearest(
			of: indices.map { (declaration: declared.first[$0].end, position: $0) },
			along: { declared.reachedFrom[$0] ?? [] },
			work: &work,
		)
		var placesByIndex = [[SeamSignature.Hole]](repeatedly: [], count: declared.first.count)
		for fill in fills {
			if let index = declarationBeneath[fill] {
				placesByIndex[index] += placesByFill[fill] ?? []
			}
		}
		for index in indices {
			if let position = declared.fillAbove[declared.first[index].end], declarationBeneath[fills[position]] != index {
				placesByIndex[index] += (placesByFill[fills[position]] ?? []).prefix(1)
			}
		}
		work += indices.count + placesByFill.values.reduce(0) { $0 + $1.count }
		return placesByIndex
	}

	/// The position of the nearest of `starts` to each declaration that the steps of `next` lead to from any of them, those
	/// included: of several equally near, the one whose way comes first in the order of the starts and of each step. Each
	/// declaration is met once and `next` is asked once for each, in the order they are met.
	private static func nearest(of starts: [(declaration: DeclarationID, position: Int)], along next: (DeclarationID) -> [DeclarationID], work: inout Int) -> [DeclarationID: Int] {
		var positionByDeclaration = [DeclarationID: Int]()
		var met = [DeclarationID]()
		work += starts.count
		for start in starts where positionByDeclaration[start.declaration] == nil {
			positionByDeclaration[start.declaration] = start.position
			met.append(start.declaration)
		}
		var read = 0
		while read < met.count {
			let reached = next(met[read])
			work += 1 + reached.count
			for declaration in reached where positionByDeclaration[declaration] == nil {
				positionByDeclaration[declaration] = positionByDeclaration[met[read]]
				met.append(declaration)
			}
			read += 1
		}
		return positionByDeclaration
	}
}
