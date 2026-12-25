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
/// whichever of these calls forwards the label. That is every
/// declaration `TypeFactsGraph.fillReentryHidings` reports for the label, the rule of a layout that passes fills on by name:
/// telling which of the calls a later round comes through would take the library's own calls, which its file doesn't hold.
///
/// A deliberate gap: where no type on the way declares the label, the place holds the value forwarded a round earlier, and
/// SafeDI reports nothing, as before. Both go once a library publishes such a place as a function of what it forwards.
///
/// The declarations beneath the fills are walked once for the call, once more for each label, and once back from each set of
/// calls that build the same places again: linear in the declarations beneath the fills, whatever the number of places that
/// share a fill.
struct ValuesForwardedAnew {
	/// - Parameters:
	///   - fills: The call's own fills.
	///   - keysPassedOn: The keys of the fills a call beneath them passes on without making their trees again.
	init(world: ModuleFillJudgeWorld, fills: [TypeFactsGraph.ReentryFillEdge], keysPassedOn: Set<String>, work: inout Int) {
		self.world = world
		var targets = Set<DeclarationID>()
		self.fills = SeamSignature.Hole.inDeclarationOrder(fills.map(\.hole)).map { fills[$0] }.filter { targets.insert($0.target).inserted }
		var pending = self.fills.map(\.target)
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

	/// Each declaration of `label` that is the first on some way from a fill to one of `calls`, once, in source order, each with
	/// the first of the calls, in source order, that it leads to.
	mutating func declarations(of label: String, before calls: [DeclarationID], work: inout Int) -> [DependencyTreeGenerator.DeclarationOnPathToReenteringCall] {
		let firstDeclarations = firstDeclarations(of: label, work: &work)
		guard !firstDeclarations.isEmpty else { return [] }
		let firstCalls = firstCallByDeclaration(reaching: calls, work: &work)
		return firstDeclarations.compactMap { first in
			let call = first.isAroundFill ? firstCalls.making[first.reaching] ?? firstCalls.beneath[first.reaching] : firstCalls.beneath[first.reaching]
			return call.map { call in
				DependencyTreeGenerator.DeclarationOnPathToReenteringCall(
					declaration: first.declaration,
					pathHole: first.pathHole,
					callingType: world.scope(of: call.caller).instantiable.concreteInstantiable,
					callProperty: call.property,
					calledSeam: world.scope(of: call.call).instantiable.concreteInstantiable,
				)
			}
		}
	}

	private struct Child {
		let declaration: DeclarationID
		/// What the library declares around the place the child fills, without the values it takes from the caller; none for a
		/// child its parent builds.
		let declaredAround: [SeamSignature.Hole.UncarriedDeclaration]
	}

	/// A declaration of a label that no other is above, on the way from the fill of `pathHole` to `reaching`: by `reaching`
	/// itself, for what is beneath it, or by a library around the place that `reaching` fills.
	private struct FirstDeclaration {
		let declaration: SeamSignature.Hole.UncarriedDeclaration
		let reaching: DeclarationID
		let isAroundFill: Bool
		let pathHole: SeamSignature.Hole
	}

	/// A call of a library and the declaration whose scope makes it.
	private struct Call {
		let caller: DeclarationID
		let call: DeclarationID
		let property: Property
		let declarationLocation: Dependency.DeclarationLocation?
	}

	/// The first of some calls, in source order, that each declaration leads to.
	private struct FirstCalls {
		/// By a declaration whose scope makes one or leads to one.
		var beneath = [DeclarationID: Call]()
		/// By the called declaration itself.
		var making = [DeclarationID: Call]()
	}

	private let world: ModuleFillJudgeWorld
	/// One of the call's fills for each type that fills a place, in the order the places are declared.
	private let fills: [TypeFactsGraph.ReentryFillEdge]
	private var childrenByDeclaration = [DeclarationID: [Child]]()
	private var parentsByDeclaration = [DeclarationID: [DeclarationID]]()
	private var firstDeclarationsByLabel = [String: [FirstDeclaration]]()
	private var firstCallsByCalls = [[DeclarationID]: FirstCalls]()

	private mutating func firstDeclarations(of label: String, work: inout Int) -> [FirstDeclaration] {
		if let made = firstDeclarationsByLabel[label] {
			return made
		} else {
			var found = [FirstDeclaration]()
			var met = Set<DeclarationID>()
			for fill in fills {
				var pending = [fill.target]
				while let declaration = pending.popLast() {
					guard met.insert(declaration).inserted else { continue }
					work += 1
					guard let own = world.reentryScopeDeclarations(of: declaration).first(where: { $0.property.label == label }) else {
						for child in childrenByDeclaration[declaration] ?? [] {
							if let around = child.declaredAround.first(where: { $0.property.label == label }) {
								found.append(FirstDeclaration(declaration: around, reaching: child.declaration, isAroundFill: true, pathHole: fill.hole))
							} else {
								pending.append(child.declaration)
							}
						}
						continue
					}
					found.append(FirstDeclaration(declaration: own, reaching: declaration, isAroundFill: false, pathHole: fill.hole))
				}
			}
			let inSourceOrder = Self.inSourceOrder(found, by: \.declaration.declarationLocation)
			firstDeclarationsByLabel[label] = inSourceOrder
			return inSourceOrder
		}
	}

	/// The first of `calls`, in source order, that each declaration beneath the fills leads to.
	private mutating func firstCallByDeclaration(reaching calls: [DeclarationID], work: inout Int) -> FirstCalls {
		if let made = firstCallsByCalls[calls] {
			return made
		} else {
			var firstCalls = FirstCalls()
			let made = calls.flatMap { call -> [Call] in
				guard let property = world.property(of: call) else { return [] }
				return (parentsByDeclaration[call] ?? []).map { caller in
					Call(caller: caller, call: call, property: property, declarationLocation: world.scope(of: caller).instantiable.dependencies.first { $0.property == property }?.declarationLocation)
				}
			}
			for call in Self.inSourceOrder(made, by: \.declarationLocation) {
				firstCalls.making[call.call] = firstCalls.making[call.call] ?? call
				var pending = [call.caller]
				while let declaration = pending.popLast() {
					work += 1
					guard firstCalls.beneath[declaration] == nil else { continue }
					firstCalls.beneath[declaration] = call
					pending += parentsByDeclaration[declaration] ?? []
				}
			}
			firstCallsByCalls[calls] = firstCalls
			return firstCalls
		}
	}

	/// `elements` by where each is declared, equal ones as listed.
	private static func inSourceOrder<Element>(_ elements: [Element], by location: (Element) -> Dependency.DeclarationLocation?) -> [Element] {
		elements.enumerated().sorted { first, second in
			let (firstLocation, secondLocation) = (location(first.element), location(second.element))
			return firstLocation == secondLocation ? first.offset < second.offset : Dependency.DeclarationLocation.precedesInSourceOrder(firstLocation, secondLocation)
		}.map(\.element)
	}
}
