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

	/// The parameter types of the closure that overrides a call of a public mock, handed what the call passes the function
	/// that takes `arguments`, joined as the closure's type spells them.
	static func publicMockCallOverrideClosureParameterTypes(of arguments: [Initializer.Argument], typesDeclaredEscaping: Set<TypeDescription>) -> String {
		arguments.map { argument in
			(argument.typeDescription.strippingEscaping.autoclosureValueType ?? argument.typeDescription)
				.asFunctionParameter(amongTypesDeclaredEscaping: typesDeclaredEscaping)
				.asSource
		}.joined(separator: ", ")
	}

}

/// What the record of a call of another module's public mock reads of the root's world it is made in
/// (`NodeRecords.publicMockCallInputs`): the record is made from these alone
/// (`NodeRecords.publicMockCallRecord(from:filledBuilderValues:overrideFills:)`), so that a module's roots that make one
/// call with equal inputs make one record (`key`).
struct PublicMockCallInputs: Sendable {
	/// The call's scope, whose instantiable and call the record reads.
	let scope: ConstructionScope
	/// The property the call is built as.
	let property: Property
	let call: PublicMockCall
	/// The called mock's function the call calls.
	let initializer: Initializer
	/// The labels of the builders the call passes up that `mock()` binds by name, which the called mock takes a struct of.
	let passedUpBuilderLabels: Set<String>
	/// The name apart `mock()` binds each wrapper the call is passed under, by the called argument's inner label.
	let wrapperNameByArgument: [String: String]
	/// The inner labels of the called arguments the call passes `nil`, receives only if available that every caller passes
	/// `nil` though `mock()` takes a value of the label of another type
	/// (`NodeRecords.passedOnlyIfAvailable(_:by:variant:passesBuilder:isBuiltInSendableFunction:isInsideFillTree:in:)`).
	let labelsPassedNil: Set<String>
	/// What a public mock root passes up of its own struct for each builder the call passes up, by the builder's label.
	let passedUpMembers: [String: PassedUpMember]
	/// Whether the call declares a function of its own.
	let hasFunction: Bool
	/// Whether the call's function is `@Sendable`: the call is held in a `Sendable` wrapper (`NodeRecords.isBuiltInSendableFunction(_:in:)`).
	let isSendable: Bool
	/// The call's override, as its construction reads it and as each call of its function hands it, or `nil` where it has
	/// none.
	let slot: (value: ValuePath, passedArguments: [PassedArgument])?
	/// Whether the call calls its override, held as a `@Sendable` closure that makes the called mock's overrides.
	let callsField: Bool
	let isErased: Bool
	/// Whether the call's function returns the property's type (`NodeRecords.isMockErased(_:in:)`).
	let isMockErased: Bool
	let typesDeclaredEscaping: Set<TypeDescription>
	/// The code of the receives the call's function binds again.
	let children: [GeneratedCode]
	let isSpelledInPlace: Bool
	/// Whether the call is the node of a fill, which names no guard of the called mock and reads no override.
	let fillsAPlace: Bool
	/// The name of the parameter `mock()` takes for the call where the public mock's root promotes it, which the call reads
	/// first (`NodeRecords.publicMockPromotedAlternative(named:of:)`), or `nil` where it does not.
	let promotedParameterName: String?

	/// The projection `key` makes. The scope's record is held, so no other record takes its address while a key lives,
	/// and compared by identity.
	struct Key: Hashable, Sendable {
		let scope: ScopeRecord
		let propertyLabel: String
		let propertyType: String
		let passedUpBuilderLabels: Set<String>
		let wrapperNameByArgument: [String: String]
		let labelsPassedNil: Set<String>
		let hasFunction: Bool
		let isSendable: Bool
		let slotValue: ValuePath?
		let slotPassedArguments: [PassedArgument]?
		let callsField: Bool
		let isErased: Bool
		let isMockErased: Bool
		let typesDeclaredEscaping: Set<String>
		let isSpelledInPlace: Bool
		let fillsAPlace: Bool
		let promotedParameterName: String?

		static func == (lhs: Key, rhs: Key) -> Bool {
			lhs.scope === rhs.scope
				&& lhs.propertyLabel == rhs.propertyLabel
				&& lhs.propertyType == rhs.propertyType
				&& lhs.passedUpBuilderLabels == rhs.passedUpBuilderLabels
				&& lhs.wrapperNameByArgument == rhs.wrapperNameByArgument
				&& lhs.labelsPassedNil == rhs.labelsPassedNil
				&& lhs.hasFunction == rhs.hasFunction
				&& lhs.isSendable == rhs.isSendable
				&& lhs.slotValue == rhs.slotValue
				&& lhs.slotPassedArguments == rhs.slotPassedArguments
				&& lhs.callsField == rhs.callsField
				&& lhs.isErased == rhs.isErased
				&& lhs.isMockErased == rhs.isMockErased
				&& lhs.typesDeclaredEscaping == rhs.typesDeclaredEscaping
				&& lhs.isSpelledInPlace == rhs.isSpelledInPlace
				&& lhs.fillsAPlace == rhs.fillsAPlace
				&& lhs.promotedParameterName == rhs.promotedParameterName
		}

		func hash(into hasher: inout Hasher) {
			hasher.combine(ObjectIdentifier(scope))
			hasher.combine(propertyLabel)
			hasher.combine(propertyType)
			hasher.combine(passedUpBuilderLabels)
			hasher.combine(wrapperNameByArgument)
			hasher.combine(labelsPassedNil)
			hasher.combine(hasFunction)
			hasher.combine(isSendable)
			hasher.combine(slotValue)
			hasher.combine(slotPassedArguments)
			hasher.combine(callsField)
			hasher.combine(isErased)
			hasher.combine(isMockErased)
			hasher.combine(typesDeclaredEscaping)
			hasher.combine(isSpelledInPlace)
			hasher.combine(fillsAPlace)
			hasher.combine(promotedParameterName)
		}
	}
}

/// The member of a public mock root's own struct a call of another module's public mock passes a builder up as: the read of
/// the struct the root's tree binds on the call's route, and the member called on it.
struct PassedUpMember: Sendable {
	let structRead: PlaceRead
	let value: ValuePath
}

