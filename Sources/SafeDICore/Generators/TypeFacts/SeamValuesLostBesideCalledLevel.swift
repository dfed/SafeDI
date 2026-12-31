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

/// The values of a called library that only some of its levels hand on to a further library's place. The called library opens a
/// place through a plain builder and, in a `Sendable` function of its own, through a `Sendable` one. The library type that fills
/// both publishes a case for the first builder alone, so for the second one it makes a level that holds nothing of the called
/// library. The place beneath is told, and a fill that reads such a value is an error.
struct SeamValuesLostBesideCalledLevel {
	init(scopeEnums: [SeamSignature.ScopeEnum], in world: TypeFactsGraph) {
		for node in world.graph.nodes {
			if let calledBuilders = node.scope.calledBuilders {
				calledBuildersByType[node.scope.instantiable.concreteInstantiable] = calledBuilders
			}
		}
		for scopeEnum in scopeEnums {
			for enumCase in scopeEnum.cases {
				if case let .fill(innerKey, .some, _, _, _) = enumCase.kind {
					keysWithCase.insert(innerKey)
				}
			}
		}
	}

	func tell(_ holes: inout [SeamSignature.Hole]) {
		for position in holes.indices where holes[position].innerSeamType == nil {
			let hole = holes[position]
			for step in hole.enumPlace?.route ?? [] {
				guard let innerKey = step.innerScope?.innerKey, let calledBuilders = calledBuildersByType[innerKey.seamType] else { continue }
				for calledHole in calledBuilders.holes where hole.fillPropertyStack.contains(calledHole.property) && calledBuilders.keyOfFirstBuilderReaching(calledHole) == innerKey {
					let site = calledBuilders.siteNumbers(of: [calledHole.site])
					guard calledBuilders.builders.contains(where: { builder in
						builder.enumKey.isSendable && builder.enumKey != innerKey && builder.enumKey.holeType == innerKey.holeType && !keysWithCase.contains(builder.enumKey)
							&& calledBuilders.reaches(anyOf: site, from: builder.enumKey, onRoutesOf: builder.enumKey)
					}), !Self.leadsWithoutValues(from: innerKey, to: calledHole.enumPlace?.levelKey, in: calledBuilders) else { continue }
					var labelsTold = Set(hole.uncarriedDeclarationsOfEveryWay.map(\.property.label))
					for field in hole.fieldsOfEveryWay where !field.isSeamParameter && field.seamParameterOrigin == nil && !field.isDeferredParameter && calledHole.fieldsOfEveryWay.contains(where: { $0.property.label == field.property.label && $0.declaringType == field.declaringType }) && labelsTold.insert(field.property.label).inserted {
						holes[position].cycleReentryDeclarations.append(.init(property: field.property, declaringType: field.declaringType, declarationLocation: field.declarationLocation, parameterTakingType: nil, closedOnProperty: calledHole.property, closedOnBuiltType: calledHole.instantiatedType, closedOnDeclaringType: calledHole.ownerType, reenteringType: calledHole.ownerType, placeIsInFurtherSendableFunction: true, isHandedToOptionalReads: false))
					}
				}
			}
		}
	}

	/// Whether steps that take no values lead from the level `start` to `target`.
	private static func leadsWithoutValues(from start: SeamSignature.ScopeEnum.Key, to target: SeamSignature.ScopeEnum.Key?, in calledBuilders: CalledBuilders) -> Bool {
		var met: Set = [start]
		var toVisit = [start]
		while let key = toVisit.popLast() {
			if key == target {
				return true
			}
			for enumCase in calledBuilders.enumsByKey[key]?.cases ?? [] where enumCase.values?.fields.isEmpty != false {
				switch enumCase.kind {
				case .place:
					continue
				case let .nested(next, _, _), let .inner(next, _, _), let .fill(_, _, next, _, _):
					if met.insert(next).inserted {
						toVisit.append(next)
					}
				}
			}
		}
		return false
	}

	private var calledBuildersByType = [TypeDescription: CalledBuilders]()
	private var keysWithCase = Set<SeamSignature.ScopeEnum.Key>()
}
