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

extension NodeRecords {
	/// The variant of a production world's cycle that is laid out as one `@Sendable` function, where a place built in a
	/// `@Sendable` function and one built in plain code each hold a place of it (approved difference 24). Today's tree
	/// writes a set of the cycle's functions per family, each closing its cycle on its own; the per-type plan writes one
	/// `@Sendable` set, which every call that closes the cycle makes, the plain family's included, since a plain caller
	/// can call a `@Sendable` function. The records write what the plan writes: each place of the variant and each call
	/// that closes the cycle on it are calls of the variant by index (`ClosingPlaceRecord.targetVariant`), whose function
	/// the layout declares and names. Where the places holding the variant are of its own type (a type holds a plain and a
	/// `@Sendable` builder of the cycle's entry), the `@Sendable` one is a call of the variant too, and the plain one keeps
	/// its own function, which calls the shared one; where they are of other types (each family reaches the cycle through
	/// another type), each calls the shared function.
	struct VariantSharedAcrossFamilies {
		/// The variant whose record is the one function's body.
		let sharedVariant: VariantID
		/// The place built in a `@Sendable` function, which builds the shared variant's type as the shared variant does and
		/// so calls its function; `nil` where the places holding the shared variant are of other types.
		let sendablePlace: VariantID?
		/// The first of the places that call the function in the order the root's walk reaches them, whose record the
		/// function is laid out from, so that the layout names it after that place, as the plan does: the `@Sendable` place
		/// where the root builds it before every plain place, else the shared variant's place in the first plain place.
		let variantNamingFunction: VariantID

		/// The shared variant of the world whose bodies hold `entries`, or `nil` where no variant a call closes a cycle on
		/// has its place held both in a `@Sendable` function and outside every one.
		/// - Throws: `cycleSharedAcrossFamilies` where one has, in a shape other than those this lays out: one such
		///   variant, outside a seam's tree, whose function takes no cycle parameter, held either by places of its concrete
		///   type, one of them built in a `@Sendable` function whose body is the variant's own, or by places of other types.
		init?(entries: [[BodyEntry]], isInSeamTree: Bool, arrivals: @autoclosure () -> TypeFactsReadArrivals, in world: some NodeRecordSources) throws(NodeRecordRefusal) {
			var closedOn = Set<VariantID>()
			for case let .closer(closingOn: callee, building: _) in entries.joined() {
				closedOn.insert(callee)
			}
			// Whether each variant's place is held inside a `@Sendable` function, outside every one, or both, by a walk of the
			// places from the root that visits each variant once per family.
			var isHeldInFamily = [[Bool]](repeating: [false, false], count: entries.count)
			var holders = [[VariantID]](repeating: [], count: entries.count)
			var pending: [(variant: VariantID, isInSendableFunction: Bool)] = [(world.rootVariant, false)]
			while let (variant, isInSendableFunction) = pending.popLast() {
				let bodyIsInSendableFunction = isInSendableFunction || variant != world.rootVariant && buildsInSendableFunction(world.declaration(of: variant), in: world)
				for case let .place(callee) in entries[Int(variant)] {
					holders[Int(callee)].append(variant)
					if !isHeldInFamily[Int(callee)][bodyIsInSendableFunction ? 1 : 0] {
						isHeldInFamily[Int(callee)][bodyIsInSendableFunction ? 1 : 0] = true
						pending.append((callee, bodyIsInSendableFunction))
					}
				}
			}
			let sharedVariants = (0..<VariantID(entries.count)).filter { closedOn.contains($0) && isHeldInFamily[Int($0)] == [true, true] }
			guard let sharedVariant = sharedVariants.first else { return nil }
			let concreteType = world.scope(of: world.declaration(of: sharedVariant)).instantiable.concreteInstantiable
			let sendableHolders = holders[Int(sharedVariant)].filter { buildsInSendableFunction(world.declaration(of: $0), in: world) }
			// The `@Sendable` place's body is the shared variant's, its place of the shared variant where the shared
			// variant's own closes the cycle on it.
			let sendableHolder = sendableHolders.count == 1 ? sendableHolders.first : nil
			let bodiesAgree = sendableHolder.map { entries[Int($0)] } == entries[Int(sharedVariant)].map { entry in
				if case .closer(closingOn: sharedVariant, building: _) = entry {
					.place(sharedVariant)
				} else {
					entry
				}
			}
			// Either every place holding the shared variant is of its type, so the shared variant is the cycle's entry and the
			// `@Sendable` place's body is its own, or none is, so each family reaches the cycle from another type and calls
			// the one function.
			let holdersAreOfItsType = holders[Int(sharedVariant)].allSatisfy { world.scope(of: world.declaration(of: $0)).instantiable.concreteInstantiable == concreteType }
			let holdersAreOfOtherTypes = holders[Int(sharedVariant)].allSatisfy { world.scope(of: world.declaration(of: $0)).instantiable.concreteInstantiable != concreteType }
			guard !isInSeamTree,
			      sharedVariants.count == 1,
			      // A world that holds no cycle takes no parameter (`cycleFacts`).
			      world.cycleFacts.map({ world.parameters(of: sharedVariant, arrivals: arrivals(), in: $0).isEmpty }) != false,
			      holdersAreOfItsType && bodiesAgree || holdersAreOfOtherTypes
			else { throw .cycleSharedAcrossFamilies }
			self.sharedVariant = sharedVariant
			sendablePlace = holdersAreOfItsType ? sendableHolder : nil
			var firstHolder: VariantID?
			for case let .place(callee) in entries[Int(world.rootVariant)] where firstHolder == nil && holders[Int(sharedVariant)].contains(callee) {
				firstHolder = callee
			}
			variantNamingFunction = sendablePlace.map { firstHolder == $0 ? $0 : sharedVariant } ?? sharedVariant
		}

		/// Whether the place of `variant` is a call of the shared variant's function.
		func callsSharedVariant(_ variant: VariantID) -> Bool {
			variant == sharedVariant || variant == sendablePlace
		}

		/// `record`, a call closing a cycle on `callee`'s place, as a call of the shared variant where `callee` is the shared
		/// variant; otherwise `record` as it is.
		func callingSharedVariant(_ record: PlaceRecord, closingOn callee: VariantID) -> PlaceRecord {
			guard callee == sharedVariant || callee == sendablePlace, case var .closer(closer) = record else { return record }
			closer.targetVariant = 0
			return .closer(closer)
		}
	}
}
