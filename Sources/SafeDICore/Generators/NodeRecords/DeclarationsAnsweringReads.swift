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
/// The declarations that answer each read of a world, followed through what each call hands its callee
/// (`TypeFactsWorld.sources(ofCall:of:)`), which no record reads: a check that refuses a world, never an input of a
/// record. Each variant is resolved from the first call a walk from the root meets, and read again where a later call
/// answers a read only if available that it left unanswered, as rule 1 keys such a read alike either way.
///
/// What a `@Sendable` function captures is folded from the world elsewhere (`WorldCaptureFold`); the module's fold that
/// clears a mock root's capture check reads the declarations' types (`Declaration`, `MockRoot`, `isNonSendableWrapper(_:)`).
///
/// It also folds the by-value properties each variant's whole tree reads as the instance of a wrapper declared above it
/// (`lazilyInstantiatedInstanceProperties(readBy:)`), which a call that closes a cycle passes its function's parameters;
/// a record reads its own type's from its key instead (`NodeRecords.lazilyInstantiatedInstanceProperties(of:variant:in:)`).
///
/// The same walk finds whether a seam call drops a value its world holds (`seamCallOmitsProvidedValue`), which the tree
/// check reports as an error too (`TierOmissionsFromFacts`): a read of a parameter the
/// tier the call reaches omits, or no tier takes, which the call's leaf declares a receive only if available, that a
/// declaration of the world or what the root is handed answers, but for a read passed `nil` (`isPassedNil`). A value a
/// function a lazy cycle closes on takes as a parameter, which the tree judges per call of the function, is none here:
/// node records refuse such a world where a later place reads it apart from the first call
/// (`NodeRecordRefusal.cycleTakesParameters`).
///
/// Memory: a set per variant, each empty unless the variant's tree reads a wrapper's instance, for as long as the records
/// are made, and the declaration that answers each read, one ID per key of every variant, while the walk runs; none in a
/// world that declares no lazily instantiated property, whose root is handed none, and that holds no seam call that omits
/// a parameter.
struct DeclarationsAnsweringReads: Sendable {
	/// A declaration a receive resolves to, as the tree looks it up: the property, and
	/// the by-value property with which a receive reads its instance where it is a lazy wrapper that offers one.
	struct Declaration: Equatable, Sendable {
		let property: Property
		let instanceProperty: Property?

		/// Whether a receive of `unwrappedProperty`, or of its optional form, reads this declaration.
		func provides(_ unwrappedProperty: Property) -> Bool {
			property.asUnwrappedProperty == unwrappedProperty || instanceProperty?.asUnwrappedProperty == unwrappedProperty
		}
	}

	/// What a mock root's `mock()` binds above its tree, which a receive reads where the root declares no form of its
	/// label (`TypeFactsWorldAnswersFold`).
	struct MockRoot: Sendable {
		/// The labels of what `mock()` binds for the receives its tree makes that nothing in the tree declares, once
		/// promotion is final: a read of any other label that nothing above binds is passed `nil`.
		let boundLabels: Set<String>
		/// The lazy wrappers a public mock takes whose instances its tree reads by value, each with that instance
		/// (`ScopeGenerator.instancesReadThroughPublicMockWrapperParameters(of:mockDefaults:)`); empty for every other mock.
		let wrapperParameters: [Declaration]
	}

	/// Whether a seam call of the world passes `nil` for a parameter its tier omits, or no tier takes, where the world
	/// holds a value for it.
	let seamCallOmitsProvidedValue: Bool

	/// By variant; empty in a world that declares no lazily instantiated property, whose root is handed none, and that
	/// opens no `@Sendable` function.
	private let lazilyInstantiatedInstancePropertiesByVariant: [Set<Property>]

	/// Whether `property` is a wrapper that is not `Sendable`, read as itself or through its instance.
	static func isNonSendableWrapper(_ property: Property) -> Bool {
		!property.asUnwrappedProperty.propertyType.isConstant && !property.asUnwrappedProperty.propertyType.isSendable
	}

}
