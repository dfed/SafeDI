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
/// its calls and places at once: which declarations are above which calls, and which fills lead to those (`ends(reachedFrom:of:along:work:)`).
/// What is left for each call and place is what the error names. All of it is held until the call is judged.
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

	/// Each declaration of `label` that is the first on some way from a fill to one of `calls`, once for each place whose fill
	/// leads to it and for each of the calls that it leads to. The calls are among those of the label that this was made with.
	mutating func declarations(of label: String, before calls: [DeclarationID], work: inout Int) -> [DependencyTreeGenerator.DeclarationOnPathToReenteringCall] {
		let ways = waysOfLabel(label, work: &work)
		work += calls.count
		var callsByIndex = [Int: [Call]]()
		for call in calls.uniqued() {
			for (index, made) in ways.callsAndIndicesByCall[call] ?? [] {
				work += 1
				callsByIndex[index, default: []].append(made)
			}
		}
		return callsByIndex.sorted { $0.key < $1.key }.flatMap { index, calls in
			work += calls.count * ways.placesByIndex[index].count
			return calls.flatMap { call in
				ways.placesByIndex[index].map { place in
					DependencyTreeGenerator.DeclarationOnPathToReenteringCall(
						declaration: ways.first[index].declaration,
						pathHole: place,
						callingType: world.scope(of: call.caller).instantiable.concreteInstantiable,
						callProperty: call.property,
						calledSeam: world.scope(of: call.call).instantiable.concreteInstantiable,
					)
				}
			}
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

	/// The calls beneath each declaration of a label that no other is above, and the places whose fills lead to it, the
	/// declarations named by their index in `first`.
	private struct WaysOfLabel {
		var first = [FirstDeclaration]()
		/// Each caller of a call and an index of a declaration above it, for the calls that have any above.
		var callsAndIndicesByCall = [DeclarationID: [(index: Int, call: Call)]]()
		/// The places whose fills lead to each that is above some call, in the order the places are declared.
		var placesByIndex = [[SeamSignature.Hole]]()
	}

	private let world: ModuleFillJudgeWorld
	private let callsByLabel: [String: Set<DeclarationID>]
	/// What the call's own fills build, in the order their places are declared.
	private var fills = [DeclarationID]()
	/// The places that each of `fills` fills, the first of each function that a fill forms.
	private var placesByFill = [DeclarationID: [SeamSignature.Hole]]()
	private var childrenByDeclaration = [DeclarationID: [Child]]()
	private var parentsByDeclaration = [DeclarationID: [DeclarationID]]()
	private var waysByLabel = [String: WaysOfLabel]()

	private func declarationsOfLabel(_ label: String, work: inout Int) -> DeclarationsOfLabel {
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
		return DeclarationsOfLabel(first: first, beneath: beneath, reachedFrom: reachedFrom)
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
		var ways = WaysOfLabel()
		let declared = declarationsOfLabel(label, work: &work)
		guard !declared.first.isEmpty else { return ways }
		// Sorted, since the order of a set would reach how much work is counted.
		let calls = (callsByLabel[label] ?? []).sorted().filter { declared.beneath.contains($0) }
		work += calls.count
		guard !calls.isEmpty else { return ways }
		ways.first = declared.first
		let indicesByReaching = Dictionary(grouping: declared.first.indices) { declared.first[$0].reaching }
		var callersByCall = [DeclarationID: [DeclarationID]]()
		for call in calls {
			let callers = (parentsByDeclaration[call] ?? []).uniqued()
			work += callers.count
			callersByCall[call] = callers
		}
		// Only what lies beneath a declaration, or makes one, is on a way from it.
		let reachingByCaller = Self.ends(
			reachedFrom: Set(callersByCall.values.joined()).filter { declared.beneath.contains($0) || indicesByReaching[$0] != nil },
			of: Set(indicesByReaching.keys),
			along: { declaration in
				(parentsByDeclaration[declaration] ?? []).filter { declared.beneath.contains($0) || indicesByReaching[$0] != nil }
			},
			work: &work,
		)
		var indicesAboveCalls = Set<Int>()
		for call in calls {
			guard let property = world.property(of: call) else { continue }
			let indicesAroundByCaller = Dictionary(grouping: indicesByReaching[call] ?? []) { declared.first[$0].caller }
			for caller in callersByCall[call] ?? [] {
				let made = Call(caller: caller, call: call, property: property)
				var indices = Set(indicesAroundByCaller[caller] ?? [])
				for reaching in reachingByCaller[caller] ?? [] {
					indices.formUnion(indicesByReaching[reaching] ?? [])
				}
				work += indices.count
				if !indices.isEmpty {
					// The indices are told apart again where they are read, so the set's order reaches nothing.
					ways.callsAndIndicesByCall[call, default: []] += indices.map { ($0, made) }
					indicesAboveCalls.formUnion(indices)
				}
			}
		}
		let indicesByEnd = Dictionary(grouping: indicesAboveCalls) { declared.first[$0].end }
		let fillsByEnd = Self.ends(
			reachedFrom: Set(indicesByEnd.keys),
			of: Set(fills),
			along: { declared.reachedFrom[$0] ?? [] },
			work: &work,
		)
		var positionByFill = [DeclarationID: Int]()
		for (position, fill) in fills.enumerated() {
			positionByFill[fill] = position
		}
		ways.placesByIndex = [[SeamSignature.Hole]](repeatedly: [], count: declared.first.count)
		for (end, indices) in indicesByEnd {
			let places = (fillsByEnd[end] ?? []).sorted { (positionByFill[$0] ?? 0) < (positionByFill[$1] ?? 0) }.flatMap { placesByFill[$0] ?? [] }
			work += places.count
			for index in indices {
				ways.placesByIndex[index] = places
			}
		}
		return ways
	}

	/// Those of `ends` that the steps of `next` lead to from each of `starts`, itself included.
	///
	/// What the steps lead to is met once, whatever the counts of starts and ends. Then the fewer of the two are handed along
	/// the steps, so that one call beneath many declarations, or one declaration above many calls, costs a walk. Declarations of
	/// one loop share a set, and so does one that is handed nothing beyond the largest set that leads to it: that costs the
	/// smaller ones. A set is made only where sets meet and none holds the others, at the cost of what they hold. So where
	/// declarations and calls grow together over types that lead to ever other mixes of them, a type costs the fewer of the two.
	private static func ends(reachedFrom starts: Set<DeclarationID>, of ends: Set<DeclarationID>, along next: (DeclarationID) -> [DeclarationID], work: inout Int) -> [DeclarationID: [DeclarationID]] {
		var numberByDeclaration = [DeclarationID: Int]()
		var declarations = [DeclarationID]()
		// Sorted, as `arrows` are where they are followed, so the work is the same on every run.
		var pending = starts.sorted()
		while let declaration = pending.popLast() {
			work += 1
			guard numberByDeclaration[declaration] == nil else { continue }
			numberByDeclaration[declaration] = declarations.count
			declarations.append(declaration)
			pending += next(declaration)
		}
		let endsReached = declarations.filter { ends.contains($0) }
		var arrows = declarations.map { Set(next($0).compactMap { numberByDeclaration[$0] }) }
		let handsEnds = endsReached.count <= starts.count
		if !handsEnds {
			var reversed = [Set<Int>](repeating: [], count: arrows.count)
			for (number, targets) in arrows.enumerated() {
				for target in targets {
					reversed[target].insert(number)
				}
			}
			arrows = reversed
		}
		let handed = handsEnds ? ends : starts
		let componentByNumber = ScopeGenerator.stronglyConnectedComponents(of: arrows)
		let numbersByComponent = Dictionary(grouping: declarations.indices) { componentByNumber[$0] }
		var sets = [Set<DeclarationID>]()
		var positionBySet = [Set<DeclarationID>: Int]()
		var positionByComponent = [Int: Int]()
		// A component is numbered after every one that it leads to.
		for (component, numbers) in numbersByComponent.sorted(by: { $0.key < $1.key }) {
			let own = Set(numbers.map { declarations[$0] }.filter { handed.contains($0) })
			let positions = Set(numbers.flatMap { arrows[$0] }.compactMap { positionByComponent[componentByNumber[$0]] })
			let largest = positions.max { (sets[$0].count, $0) < (sets[$1].count, $1) }
			let smaller = own.union(positions.filter { $0 != largest }.flatMap { sets[$0] })
			work += own.count + positions.reduce(0) { $0 + ($1 == largest ? 0 : sets[$1].count) }
			if let largest, smaller.isSubset(of: sets[largest]) {
				positionByComponent[component] = largest
			} else {
				let met = largest.map { smaller.union(sets[$0]) } ?? smaller
				work += met.count
				if let position = positionBySet[met] {
					positionByComponent[component] = position
				} else {
					positionBySet[met] = sets.count
					positionByComponent[component] = sets.count
					sets.append(met)
				}
			}
		}
		var endsByStart = [DeclarationID: [DeclarationID]]()
		for declaration in handsEnds ? Array(starts) : endsReached {
			guard let number = numberByDeclaration[declaration], let position = positionByComponent[componentByNumber[number]] else { continue }
			work += sets[position].count
			if handsEnds {
				endsByStart[declaration] = Array(sets[position])
			} else {
				for start in sets[position] {
					endsByStart[start, default: []].append(declaration)
				}
			}
		}
		return endsByStart
	}
}
