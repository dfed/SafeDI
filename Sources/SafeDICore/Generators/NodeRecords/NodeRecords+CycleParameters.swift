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
	/// What one call of `variant`'s function passes its parameters, a call that closes a cycle on it included, where the
	/// call holds the by-value properties of `lazilyInstantiatedInstanceProperties` only as a wrapper's instance: by
	/// parameter, for a parameter by value, the instance of the call's wrapper where it holds one; else the label's
	/// binding. Calls of one variant share its keys but not what declares each label at them, so each call passes its own.
	///
	/// No call passes a parameter `nil` here: a label today's function takes only if available that the facts take no
	/// parameter for keeps the world's tree (`labelsTodaysFunctionTakesOnlyIfAvailable(of:)` in `NodeRecords.init`). And a
	/// lazily instantiated parameter is bound at every call: while the records are compared with today's tree, a parameter
	/// whose fact is a wrapper answering a read by value takes the generator's by-value form (`cycleParameters(of:)`), so a
	/// wrapper parameter is one the body receives as the wrapper, which a call whose nearest declaration is the value would
	/// hide, the hidden-receive error. Once the tree goes, the records take the fact's wrapper, and a call holding the value
	/// passes a wrapper made of it.
	static func cycleArguments(
		of parameters: [TypeFactsParameter],
		lazilyInstantiatedInstanceProperties: Set<Property>,
	) -> [PlaceRead] {
		parameters.map { parameter in
			let property = parameter.property
			let source: ArgumentSource = if property.asUnwrappedProperty.propertyType.isLazilyInstantiated {
				.binding(label: property.label)
			} else if let instanceSource = lazilyInstantiatedInstanceProperties.lazilyInstantiatedInstanceSource(of: property, boundAs: property.label) {
				instanceSource
			} else {
				.binding(label: property.label)
			}
			return PlaceRead(argumentLabel: property.label, label: property.label, property: property, source: source)
		}
	}

	/// What a variant's cycle parameters read of no other variant's (`cycleParametersPlan(of:)` in `NodeRecords.init`).
	enum CycleParametersPlan {
		/// The parameters, which read no other variant's: the function takes none from the variants between it and its
		/// closers.
		case answered([TypeFactsParameter])
		/// The parameters still to take, where the labels the variants between take are known.
		case open(OpenCycleParameters)
	}

	/// The parameters a variant's function takes where their labels are taken, and what else its parameters read, made once
	/// per variant while it is settled (`settleCycleParameters(from:)` in `NodeRecords.init`).
	struct OpenCycleParameters {
		let cycleFacts: TypeFactsCycleFacts
		/// The facts' parameters of the variant, or the parameters solved for its place.
		let factsParameters: [TypeFactsParameter]
		/// Whether the function takes only those of `factsParameters` whose labels are taken: not where they are the
		/// parameters solved for its place, which it takes whole.
		let filtersFactsParameters: Bool
		/// The facts' parameters of the twins a call closes on this variant's place, in the twins' order.
		let twinsParameters: [TypeFactsParameter]
		let labelsSeenApart: Set<String>
		let labelsAnsweredPerCall: Set<String>
		/// The labels of the parameters above that neither a place between declares nor only a later call does: the
		/// function takes each where the function of a variant between takes it.
		let labelsLeftToVariantsBetween: Set<String>
		/// The variants between the variant's place and the calls that close on it, other than itself, in order, where
		/// some label is left to them; otherwise none, since their parameters decide nothing.
		let variantsBetween: [VariantID]
	}

	/// A variant whose cycle parameters wait for those of the variants between it and its closers
	/// (`settleCycleParameters(from:)` in `NodeRecords.init`).
	struct CycleParametersFrame {
		let variant: VariantID
		let plan: OpenCycleParameters
		/// The next of `plan.variantsBetween` to settle.
		var next = 0
	}
}
