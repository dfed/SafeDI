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
/// its calls and places at once. The error then doesn't name every pair of a declaration and a call, whose number grows with one
/// times the other: a declaration comes with the nearest call beneath it and a call with the nearest declaration above it, each
/// pair with one place that leads to the declaration. A walk that meets each type once finds each of these. Of several equally
/// near, the first that the walk from the call's fills meets counts, which follows the order of the places and properties and no
/// name. All of it is held until the call is judged.
///
/// A deliberate gap: the error of one place names each of the place's own calls with a declaration above it, but not each
/// declaration above them. One whose nearest call passes on only other places stands in the errors of those, and where another
/// error comes first there, it is named once the declarations nearer to this place's calls are gone. Finding it for each place
/// would take a walk for each.
struct ValuesForwardedAnew {
	/// - Parameters:
	///   - fills: The call's own fills.
	///   - keysPassedOn: The keys of the fills a call beneath them passes on without making their trees again.
	///   - callsByLabel: The calls to look above for each label.
	init(world: ModuleFillJudgeWorld, fills: [TypeFactsGraph.ReentryFillEdge], keysPassedOn: Set<String>, callsByLabel: [String: Set<DeclarationID>], work: inout Int) {
		self.world = world
		self.callsByLabel = callsByLabel
		var keys = Set<String>()
		var firstFillByType = [TypeDescription: DeclarationID]()
		for index in SeamSignature.Hole.inDeclarationOrder(fills.map(\.hole)) where keys.insert(fills[index].key).inserted {
			if placeByFill[fills[index].target] == nil {
				self.fills.append(fills[index].target)
				placeByFill[fills[index].target] = fills[index].hole
			}
			let type = world.scope(of: fills[index].target).instantiable.concreteInstantiable
			let firstFill = firstFillByType[type] ?? fills[index].target
			firstFillByType[type] = firstFill
			fillByKey[fills[index].key] = firstFill
		}
		var pending = self.fills
		var read = 0
		while read < pending.count {
			let declaration = pending[read]
			read += 1
			guard childrenByDeclaration[declaration] == nil else { continue }
			positionMet[declaration] = positionMet.count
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

	/// For the place whose fill has `key` and is passed on by `calls`: the declarations of `label` that are the first on some
	/// way from a fill to one of the calls, each with that call, and a number that only places with the same ones share; `nil`
	/// where there is none. The calls are among those of the label that this was made with. A declaration named only with a
	/// call that passes on other places is left out.
	mutating func declarations(of label: String, before calls: [DeclarationID], forFillOf key: String, work: inout Int) -> (declarations: [DependencyTreeGenerator.DeclarationOnPathToReenteringCall], number: Int)? {
		guard let fill = fillByKey[key] else { return nil }
		let ways = waysOfLabel(label, work: &work)
		work += calls.count
		let asked = Asked(label: label, fill: fill, calls: calls)
		if let number = numberByAsked[asked] {
			return (declarationsByNumber[number], number)
		} else {
			let declarations = calls.uniqued().flatMap { ways.byCall[$0] ?? [] }.compactMap { way in
				// A place of the type that reads the value where its fill leads to the declaration, and otherwise the nearest.
				(ways.indexBeneathFill[fill] == way.index ? placeByFill[fill] : ways.placeAbove[way.index]).map { place in
					DependencyTreeGenerator.DeclarationOnPathToReenteringCall(
						declaration: way.declaration,
						pathHole: place,
						callingType: world.scope(of: way.call.caller).instantiable.concreteInstantiable,
						callProperty: way.property,
						calledSeam: world.scope(of: way.call.call).instantiable.concreteInstantiable,
					)
				}
			}
			work += declarations.count
			guard !declarations.isEmpty else { return nil }
			let number = declarationsByNumber.count
			declarationsByNumber.append(declarations)
			numberByAsked[asked] = number
			return (declarations, number)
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

	/// A declaration named with a call.
	private struct Way {
		/// The declaration's position among the first of its label.
		let index: Int
		let declaration: SeamSignature.Hole.UncarriedDeclaration
		let call: Call
		let property: Property
	}

	/// The declarations of one label named with each call, and the places that lead to them.
	private struct WaysOfLabel {
		var byCall = [DeclarationID: [Way]]()
		/// For each fill that a named declaration lies beneath, the position of the nearest.
		var indexBeneathFill = [DeclarationID: Int]()
		/// For each named declaration, by its position, the place whose fill is the nearest above it.
		var placeAbove = [Int: SeamSignature.Hole]()
	}

	/// What the declarations of a place depend on.
	private struct Asked: Hashable {
		let label: String
		let fill: DeclarationID
		let calls: [DeclarationID]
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
	/// The first place that each of `fills` fills.
	private var placeByFill = [DeclarationID: SeamSignature.Hole]()
	/// For the key of each fill, the first of `fills` that builds the same type. The places that one type fills name the same
	/// place, so what a reader of that type misses stands in one error for all of them.
	private var fillByKey = [String: DeclarationID]()
	private var childrenByDeclaration = [DeclarationID: [Child]]()
	private var parentsByDeclaration = [DeclarationID: [DeclarationID]]()
	/// The order in which the walk from the fills met each declaration.
	private var positionMet = [DeclarationID: Int]()
	private var waysByLabel = [String: WaysOfLabel]()
	private var numberByAsked = [Asked: Int]()
	private var declarationsByNumber = [[DependencyTreeGenerator.DeclarationOnPathToReenteringCall]]()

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

	private mutating func waysOfLabel(_ label: String, work: inout Int) -> WaysOfLabel {
		if let made = waysByLabel[label] {
			return made
		} else {
			let made = makeWays(ofLabel: label, work: &work)
			waysByLabel[label] = made
			return made
		}
	}

	private func makeWays(ofLabel label: String, work: inout Int) -> WaysOfLabel {
		let declared = declarationsOfLabel(label, work: &work)
		guard !declared.first.isEmpty else { return WaysOfLabel() }
		let declarationAbove = Self.nearest(
			of: declared.first.enumerated().map { (declaration: $1.reaching, position: $0) },
			along: { (childrenByDeclaration[$0] ?? []).map(\.declaration) },
			work: &work,
		)
		// In the order the walk met them, which decides between two calls that are equally near: a declaration's own number
		// follows the names of the roots.
		let calls = (callsByLabel[label] ?? []).compactMap { call in
			positionMet[call].map { (position: $0, call: call) }
		}.sorted { $0.position < $1.position }.flatMap { met in
			(parentsByDeclaration[met.call] ?? []).uniqued().map { Call(caller: $0, call: met.call) }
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
		let named = declared.first.indices.filter { !positionsByIndex[$0].isEmpty }
		var ways = WaysOfLabel()
		ways.indexBeneathFill = Self.nearest(
			of: named.map { (declaration: declared.first[$0].end, position: $0) },
			along: { declared.reachedFrom[$0] ?? [] },
			work: &work,
		)
		for index in named {
			ways.placeAbove[index] = declared.fillAbove[declared.first[index].end].flatMap { placeByFill[fills[$0]] }
			for call in positionsByIndex[index].map({ calls[$0] }) {
				guard let property = world.property(of: call.call) else { continue }
				work += 1
				ways.byCall[call.call, default: []].append(Way(index: index, declaration: declared.first[index].declaration, call: call, property: property))
			}
		}
		return ways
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
