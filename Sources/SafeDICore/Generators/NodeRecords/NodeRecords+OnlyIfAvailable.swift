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

/// Which receives only if available each variant of a world is passed `nil` for: those whose label's nearest declaration
/// on the variant's path provides no form the receive reads, is still being built there, or is built after the branch
/// that leads to the variant (`TypeFactsEdge.buildPosition`), as `Property.formsReadByOnlyIfAvailableReceive` and the
/// `propertiesGeneratedLater` a scope's children are generated with find them for today's tree.
///
/// Rule 1 of the per-type facts keys a read only if available alike whether it is `nil` or a value, so one variant can be
/// called where the read is `nil` and where it is a value. Such a variant reads the value: its function takes the label
/// as one optional parameter, and the call that finds no declaration passes `nil` (`context(merging:with:isMockWorld:)`). A member of
/// a production cycle does so only where its function takes each such label as a parameter (`TypeFactsOutcome.parameter`);
/// a mock's, like any other, whose calls around the cycle hand the parameter on. So does a variant one call of which
/// sees a declaration and another that declaration's optional form, as beneath a mock root's override of a receive only
/// if available and beneath a type that instantiates the label. A world in which two calls of one variant see
/// declarations of one label that differ otherwise is refused (`onlyIfAvailableAnsweredApart`). Only the labels some
/// receive only if available reads are followed, so a world without one costs nothing.
///
/// Holds, per variant, the set of the properties it is passed `nil` for, for as long as the world's records are made.
///
/// A bridge: a private copy of the facts' rule of which declaration answers a read (the nearest above, bound before the
/// edge). Rule 1 keys a read only if available alike whether it is `nil` or a value, but the facts hand each call
/// whether it finds a value there: the call's source of the read (`TypeFactsWorld.sources(ofCall:of:)`) is none exactly
/// where this finds the receive unavailable (type facts check 37). It goes in the change that has records read those
/// sources instead.
struct OnlyIfAvailableAnswers: Sendable {

	/// How a rename only if available is bound where its scope is built.
	enum RenameBinding: Equatable {
		/// To `nil`: no declaration it reads is available.
		case boundToNil
		/// From the declaration it reads, which may be optional, may be a lazy wrapper, and may be a parameter a seam's root
		/// holds in a `LazilyInstantiated`, whose instance it reads; where the variant's function takes that wrapper from its
		/// calls, which pass `nil` where they see none (`readsWrapperFromOptionalParameter`), through an optional; where the
		/// declaration is itself an optional `LazilyInstantiated`, as a fill's parameter handed a wrapper only where its caller
		/// holds one (`readsOptionalWrapper`), through that optional, whose instance is the rename's optional value; where a
		/// cycle member's function takes the declaration as an optional cycle parameter (`readsOptionalCycleParameter`), from
		/// that parameter, which the rename then requires nothing of.
		case bound(fulfillingBindingIsOptional: Bool, fulfillingBindingIsLazyWrapper: Bool, readsRootWrappersInstance: Bool, readsWrapperFromOptionalParameter: Bool = false, readsOptionalWrapper: Bool = false, readsOptionalCycleParameter: Bool = false)
	}

	/// A declaration of a followed label that a call sees, and whether it is built where the call reads it.
	/// A declaration of a followed label a call sees, and how it is built where the call is made. The rows' walk above a
	/// read only if available makes them as the world built whole does (`MockWorldParents`).
	struct Binding: Hashable, Sendable {
		enum State: Hashable, Sendable {
			/// Built before the call's branch, or forwarded.
			case available
			/// The property the call's branch builds, or a property of a scope it is built inside.
			case beingBuilt
			/// Built after the call's branch.
			case builtLater
			/// Available above the node whose children hide it: no read is given it, and the engine's look-up would find it.
			case hiddenAvailable
		}

		let property: Property
		let state: State
		/// Where the property is a parameter a seam's root holds in a `LazilyInstantiated`, or a wrapper it is handed, the
		/// instance the tree reads through that wrapper.
		var rootWrappersInstance: Property?
		/// Whether the calls of a variant that see this declaration see `rootWrappersInstance` at some of them only, so that a
		/// read of the instance, which the tree reads through the root's wrapper at those calls and as a value at the others,
		/// is one the variant's one function cannot write.
		var readsRootWrappersInstanceAtSomeCalls = false
		/// Whether, for a declaration a call sees only hidden (`hiddenAvailable`), a scope that hides it is still being built
		/// around the call, rather than built after it: the type key's layout passes `nil` for a declaration a later sibling
		/// hides (`hidesDeclarationsAboveLaterOnes`), and has no such rule for one a scope being built hides.
		var isHiddenByScopeBeingBuilt = false
		/// Where the property is a `LazilyInstantiated` a fill takes optionally, the optional instance a receive only if
		/// available reads through it (`optionalWrappersInstancesRead(by:)`).
		var optionalWrappersInstance: Property?

	}

	/// The answers of the one variant a row is of, where these answer for a row (`init(answering:unavailableProperties:renameBinding:)`);
	/// `nil` for a world's, whose columns below are by variant.
	private let oneVariantsAnswers: (variant: VariantID, unavailableProperties: Set<Property>, renameBinding: RenameBinding?)?
	/// The labels some receive only if available reads, a rename's fulfilling label among them: the only labels a call
	/// can pass `nil` for.
	let followedLabels: Set<String>
	/// By variant.
	private let unavailablePropertiesByVariant: [Set<Property>]
	/// By variant: those of `unavailablePropertiesByVariant` no declaration answers anywhere on the variant's path.
	private let unavailablePropertiesAnsweredByNothingByVariant: [Set<Property>]
	/// By variant.
	private let receivesReadingRootWrappersInstanceByVariant: [Set<Property>]
	/// By variant: the receives only if available whose nearest declaration is a wrapper a fill takes optionally, each in
	/// the optional form the construction reads through it (`optionalWrappersInstancesRead(by:)`).
	private let optionalWrappersInstancesReadByVariant: [Set<Property>]
	/// By variant: set for a rename only if available.
	private let renameBindingByVariant: [RenameBinding?]
	/// In a mock's world with a cycle, the labels a scope being built around one call of a variant hides whose calls answer
	/// each read of them only if available `nil` or a value: the function of each variant that
	/// reads one so takes it as one optional parameter, which each call passes as its own answer spells it, `nil` at a call
	/// a scope being built hides it from (`NodeRecords.labelsPassedNil(byCallOf:from:atEdge:in:amongLabels:)`). Empty in any other
	/// world.
	let labelsAnsweredPerCall: Set<String>
	/// By variant, the receives only if available that only some calls of it are beneath a pin of, with the variants whose
	/// required receives pin them; empty where the world follows no label.
	private let variantsPinningReceiveByVariant: [[Property: Set<VariantID>]]
	/// By variant, the receives only if available the mock root's own pins reach at only its calls of some variants, with
	/// those variants (`rootCallsPinningReceives(of:)`); empty where the world follows no label.
	private let rootCallsPinningReceiveByVariant: [[Property: Set<VariantID>]]
	/// By variant, the labels each caller beneath a pin of them passes its one function `nil` (`labelsPassedNilByCall(of:from:)`);
	/// empty where the world follows no label.
	private let labelsPassedNilByCallByVariant: [[VariantID: Set<String>]]

	/// By rename variant, the variants whose required receives pin its fulfilling label at only some of its calls
	/// (`variantsPinningRename(of:)`); empty where the world follows no label.
	private let variantsPinningRenameByVariant: [Set<VariantID>]
}
