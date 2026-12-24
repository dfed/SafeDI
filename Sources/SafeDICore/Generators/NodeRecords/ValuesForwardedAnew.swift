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
/// with the value nearest the library's call. A type of this module that declares the label between the fill and that call
/// gives the place a value where it should read the library's, which SafeDI reports, whichever of the call's fills holds
/// the way, and whichever library type forwards the value.
///
/// A deliberate gap: where no type on the way declares the label, the place holds the value forwarded a round earlier, and
/// SafeDI reports nothing, as before. Both go once a library publishes such a place as a function of what it forwards.
///
/// The declarations beneath the fills are walked once for the call, once more for each label, and once back from each set of
/// calls that build the same places again: linear in the declarations beneath the fills, whatever the number of places that
/// share a fill.
struct ValuesForwardedAnew {
	/// A value a library forwards anew: its label, and the key of the fill that misses it.
	struct Value: Hashable {
		let key: String
		let label: String
	}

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
			let built = world.edges(from: declaration).dropLast(fillEdges.count).filter { !world.isLeaf($0) }.map { Child(declaration: $0, filledHole: nil) }
			let children = built + fillEdges.filter { !keysPassedOn.contains($0.key) }.map { Child(declaration: $0.target, filledHole: $0.hole) }
			work += 1 + children.count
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
		let firstCalls = firstCallByDeclaration(reaching: calls, work: &work)
		return firstDeclarations(of: label, work: &work).compactMap { first in
			firstCalls[first.reaching].map { call in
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
		/// The place the child fills, `nil` for a child its parent builds.
		let filledHole: SeamSignature.Hole?
	}

	/// A declaration of a label that no other is above, on the way from the fill of `pathHole` to `reaching`.
	private struct FirstDeclaration {
		let declaration: SeamSignature.Hole.UncarriedDeclaration
		let reaching: DeclarationID
		let pathHole: SeamSignature.Hole
	}

	/// A call of a library and the declaration whose scope makes it.
	private struct Call {
		let caller: DeclarationID
		let call: DeclarationID
		let property: Property
		let declarationLocation: Dependency.DeclarationLocation?
	}

	private let world: ModuleFillJudgeWorld
	/// One of the call's fills for each type that fills a place, in the order the places are declared.
	private let fills: [TypeFactsGraph.ReentryFillEdge]
	private var childrenByDeclaration = [DeclarationID: [Child]]()
	private var parentsByDeclaration = [DeclarationID: [DeclarationID]]()
	private var firstDeclarationsByLabel = [String: [FirstDeclaration]]()
	private var firstCallsByCalls = [[DeclarationID]: [DeclarationID: Call]]()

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
							if let handed = child.filledHole.flatMap({ Self.declaration(of: label, besideFillOf: $0) }) {
								found.append(FirstDeclaration(declaration: handed, reaching: child.declaration, pathHole: fill.hole))
							} else {
								pending.append(child.declaration)
							}
						}
						continue
					}
					found.append(FirstDeclaration(declaration: own, reaching: declaration, pathHole: fill.hole))
				}
			}
			let inSourceOrder = Self.inSourceOrder(found, by: \.declaration.declarationLocation)
			firstDeclarationsByLabel[label] = inSourceOrder
			return inSourceOrder
		}
	}

	/// What a library declares of `label` around the fill of `hole`, a place of a call beneath the call's fills: a value it
	/// hands the fill, or one it leaves out.
	private static func declaration(of label: String, besideFillOf hole: SeamSignature.Hole) -> SeamSignature.Hole.UncarriedDeclaration? {
		hole.uncarriedDeclarations.first { $0.property.label == label } ?? hole.fields.first { $0.property.label == label }.map {
			SeamSignature.Hole.UncarriedDeclaration(property: $0.property, declaringType: $0.declaringType, declarationLocation: $0.declarationLocation, parameterTakingType: $0.parameterTakingType, builtAfter: nil, reason: .other)
		}
	}

	/// The first of `calls`, in source order, that each declaration beneath the fills leads to.
	private mutating func firstCallByDeclaration(reaching calls: [DeclarationID], work: inout Int) -> [DeclarationID: Call] {
		if let made = firstCallsByCalls[calls] {
			return made
		} else {
			var firstCalls = [DeclarationID: Call]()
			let made = calls.flatMap { call -> [Call] in
				guard let property = world.property(of: call) else { return [] }
				return (parentsByDeclaration[call] ?? []).map { caller in
					Call(caller: caller, call: call, property: property, declarationLocation: world.scope(of: caller).instantiable.dependencies.first { $0.property == property }?.declarationLocation)
				}
			}
			for call in Self.inSourceOrder(made, by: \.declarationLocation) {
				var pending = [call.caller]
				while let declaration = pending.popLast() {
					work += 1
					guard firstCalls[declaration] == nil else { continue }
					firstCalls[declaration] = call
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
