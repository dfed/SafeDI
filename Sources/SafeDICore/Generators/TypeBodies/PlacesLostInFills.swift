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

/// A place that a mock hands `nil` in what it builds for a place of another module, though a type around it there reads the
/// builder that `mock()` takes for places of its kind, itself or in what it builds.
struct PlaceLostInFill: Hashable, Sendable {
	let holeType: SeamSignature.HoleType
	/// The type that holds the type with the place as a value.
	let holder: TypeDescription
	/// The type with the place.
	let heldType: TypeDescription
	let heldProperty: Property
	/// Whether `holder` names the type that fulfills `heldProperty` with `fulfilledByType`.
	let namesFulfillingType: Bool
	let declarationLocation: Dependency.DeclarationLocation?
}

/// The types inside a public mock’s fills that have a place, by the indexes of their bodies.
struct ReadersInFills: Sendable {
	/// The bodies that read the builder that `mock()` takes for such a place, by its hole type.
	private var reading = [SeamSignature.HoleType: [Int]]()
	/// The bodies that no way into their fill hands that builder, so that the place is `nil`.
	private var leftOut = [SeamSignature.HoleType: [Int]]()
	/// The keys of `leftOut`, in the order the bodies are bound.
	private var holeTypesLeftOut = [SeamSignature.HoleType]()

	mutating func append(_ body: Int, readingPlaceOf holeType: SeamSignature.HoleType) {
		reading[holeType, default: []].append(body)
	}

	mutating func append(_ body: Int, leavingOutPlaceOf holeType: SeamSignature.HoleType) {
		if leftOut[holeType] == nil {
			holeTypesLeftOut.append(holeType)
		}
		leftOut[holeType, default: []].append(body)
	}

	/// The places that are `nil` beside one that isn’t: a type of the fill reads the builder, itself or in what it builds, and
	/// leads to a type with a place of the same kind, held as a value, that nothing hands it. SafeDI 2.4.6 calls that type’s
	/// function without the level it takes there, which doesn’t compile. Where no type above the place in its fill reads the
	/// builder, 2.4.6 builds the mock with the same `nil`, and so does this.
	func placesLost(in bodies: [TypeBody]) -> [(body: Int, place: PlaceLostInFill)] {
		let holeTypesReadToo = holeTypesLeftOut.filter { reading[$0] != nil }
		guard !holeTypesReadToo.isEmpty else { return [] }
		var callers = [Int: [(body: Int, spot: Int)]]()
		var steps = bodies.count
		for (index, body) in bodies.enumerated() where body.isBuiltInFill {
			guard case .type = body.kind else { continue }
			steps += body.calls.count
			for call in body.calls {
				callers[Int(call.body), default: []].append((index, Int(call.spot)))
			}
		}
		/// The bodies that lead to one of `targets` inside a fill without passing a body of `excluded`, each met once.
		func bodiesLeading(to targets: [Int], past excluded: Set<Int>) -> Set<Int> {
			var leading = Set<Int>()
			var pending = targets
			while let body = pending.popLast() {
				let callersOfBody = callers[body] ?? []
				steps += 1 + callersOfBody.count
				for caller in callersOfBody where !excluded.contains(caller.body) && leading.insert(caller.body).inserted {
					pending.append(caller.body)
				}
			}
			return leading
		}
		var lost = [(body: Int, place: PlaceLostInFill)]()
		for holeType in holeTypesReadToo {
			let bodiesLeftOut = leftOut[holeType] ?? []
			let bodiesReading = reading[holeType] ?? []
			let excluded = Set(bodiesLeftOut)
			let leading = bodiesLeading(to: bodiesLeftOut, past: excluded)
			// What builds a reader is handed the builder for it.
			var beneathReader = bodiesLeading(to: bodiesReading, past: excluded).union(bodiesReading).intersection(leading)
			var pending = Array(beneathReader)
			while let body = pending.popLast() {
				steps += 1 + bodies[body].calls.count
				for call in bodies[body].calls where leading.contains(Int(call.body)) && beneathReader.insert(Int(call.body)).inserted {
					pending.append(Int(call.body))
				}
			}
			for body in bodiesLeftOut {
				let callersOfBody = callers[body] ?? []
				guard callersOfBody.contains(where: { beneathReader.contains($0.body) }) else { continue }
				// Every type of a fill that holds this one as a value gets one without the builder, and with only some of them
				// changed the mock would build it both ways.
				for caller in callersOfBody {
					let holder = bodies[caller.body].scope.instantiable
					let item = bodies[caller.body].items[caller.spot]
					guard item.property.propertyType.isConstant else { continue }
					let dependency = holder.dependencies[Int(item.dependency)]
					lost.append((body, PlaceLostInFill(
						holeType: holeType,
						holder: holder.concreteInstantiable,
						heldType: bodies[body].scope.instantiable.concreteInstantiable,
						heldProperty: item.property.asUnwrappedProperty,
						namesFulfillingType: dependency.namesFulfillingType,
						declarationLocation: dependency.declarationLocation,
					)))
				}
			}
		}
		GenerationWork.record(steps, by: .findingPlacesLostInFills)
		return lost
	}
}
