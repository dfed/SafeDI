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
	/// The variant of a production world's cycle that is laid out as one `@Sendable` function, where a place the root builds
	/// in a `@Sendable` function and one it builds in plain code each hold a place of it (approved difference 24). Today's
	/// tree writes a function per path, each closing its cycle on its own; the per-type plan writes one `@Sendable`
	/// function, which the `@Sendable` place hands its wrapper and every call that closes the cycle makes, the plain place's
	/// included, since a plain caller can call a `@Sendable` function. The records write what the plan writes: each place
	/// of the variant, each call that closes the cycle on it, and the `@Sendable` place are calls of the variant by index
	/// (`ClosingPlaceRecord.targetVariant`), whose function the layout declares and names; the plain place keeps its own.
	struct VariantSharedAcrossFamilies {
		/// The variant whose record is the one function's body.
		let sharedVariant: VariantID
		/// The place the root builds in a `@Sendable` function, which builds the shared variant's type as the shared
		/// variant does and so calls its function.
		let sendablePlace: VariantID
		/// The first of the places that call the function in the order the root's walk reaches them, whose record the
		/// function is laid out from, so that the layout names it after that place, as the plan does: the `@Sendable` place
		/// where the root builds it before every plain place, else the shared variant's place in the first plain place.
		let variantNamingFunction: VariantID

		/// How the records lay out the world whose bodies hold `entries`, where a variant a call closes a cycle on has its place
		/// held both in a `@Sendable` function and outside every one.
		enum Layout {
			/// No such variant: the world is laid out as any other.
			case unshared
			/// One such variant in the shape `VariantSharedAcrossFamilies` lays out as one function.
			case shared(VariantSharedAcrossFamilies)
			/// Any other shape: every variant on a cycle is one function of the per-type plan, called by index, `@Sendable`
			/// once any call builds it inside a `@Sendable` function, as in a world whose cycle members are built two ways.
			/// Today's tree writes a function per path instead, each closing its cycle on its own: other text, the same values.
			/// A place outside the cycle that makes a loop's mate again takes the mate as a parameter, each body making its own.
			case variantsByIndex
		}

		/// The layout of the world whose bodies hold `entries`.
		static func layout(entries: [[BodyEntry]], isInSeamTree: Bool, arrivals: @autoclosure () -> TypeFactsReadArrivals, in world: some NodeRecordWholeWorld) -> Layout {
			var isOtherShape = false
			let shared = VariantSharedAcrossFamilies(entries: entries, isInSeamTree: isInSeamTree, arrivals: arrivals(), in: world, isOtherShape: &isOtherShape)
			return if let shared {
				.shared(shared)
			} else if isOtherShape {
				.variantsByIndex
			} else {
				.unshared
			}
		}

		/// The shared variant of the world whose bodies hold `entries`, or `nil` where no variant a call closes a cycle on
		/// has its place held both in a `@Sendable` function and outside every one.
		/// - Parameter isOtherShape: Set where one has, in a shape other than the one this lays out: one such variant,
		///   outside a seam's tree, whose function takes no cycle parameter, held by places the root builds itself of its
		///   concrete type, one of them built in a `@Sendable` function whose body is the variant's own.
		private init?(entries: [[BodyEntry]], isInSeamTree: Bool, arrivals: @autoclosure () -> TypeFactsReadArrivals, in world: some NodeRecordWholeWorld, isOtherShape: inout Bool) {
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
			var placesOfRoot = Set<VariantID>()
			for case let .place(callee) in entries[Int(world.rootVariant)] {
				placesOfRoot.insert(callee)
			}
			// A seam call's fill is no such variant: each call declares its own fills, in its own family, which a call its tree
			// closes on again names in its place (`reenteredCalls`).
			let sharedVariants = (0..<VariantID(entries.count)).filter { closedOn.contains($0) && isHeldInFamily[Int($0)] == [true, true] && world.construction(of: world.declaration(of: $0)) != .fill }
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
			guard !isInSeamTree,
			      sharedVariants.count == 1,
			      bodiesAgree,
			      // A world that holds no cycle takes no parameter (`cycleFacts`).
			      world.cycleFacts.map({ world.parameters(of: sharedVariant, arrivals: arrivals(), in: $0).isEmpty }) != false,
			      holders[Int(sharedVariant)].allSatisfy({ placesOfRoot.contains($0) && world.scope(of: world.declaration(of: $0)).instantiable.concreteInstantiable == concreteType }),
			      // A lazily instantiated place's function keeps its own body, whose call that closes the cycle would call the
			      // `@Sendable` function, where today's tree closes it on the lazy place's own: the plan's text then differs from
			      // the tree's by more than the approved one function (base corpus seed 780, a back edge inside a lazy variant's
			      // function closing on its alike twin).
			      !holders[Int(sharedVariant)].contains(where: { [.lazy, .sendableLazy].contains(world.kind(of: world.declaration(of: $0))) }),
			      let sendableHolder
			else {
				isOtherShape = true
				return nil
			}
			self.sharedVariant = sharedVariant
			sendablePlace = sendableHolder
			var firstHolder: VariantID?
			for case let .place(callee) in entries[Int(world.rootVariant)] where firstHolder == nil && holders[Int(sharedVariant)].contains(callee) {
				firstHolder = callee
			}
			variantNamingFunction = firstHolder == sendablePlace ? sendablePlace : sharedVariant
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
