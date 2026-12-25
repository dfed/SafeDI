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

extension TypeKeyLayout {
	// MARK: Node shapes

	/// A plan node given a number of a shape of its own: the record of the first node of the shape, and its shape once it
	/// was made.
	struct NumberedNode {
		let number: Int
		let record: BuiltPlaceRecord
		var shape: RecordShape?
	}

	/// What two records of one shape hold alike, read before their shapes are made: the property, the function's name and
	/// whether there is one, and whether the place is `Sendable`, each a field of `RecordShape`.
	struct ShapeBucket: Hashable {

		let property: Property
		let functionName: String
		let hasFunction: Bool
		let isSendable: Bool
	}

	enum ShapePiece: Hashable {
		case text(String)
		case open(String)
		case close
		case place(Int)
		case closer(ClosingShape)
		case alias(AliasShape)
	}

	/// What a cycle-closing place's record holds, its types also by spelling.
	struct ClosingShape: Hashable {

		let property: Property
		let spellings: [String]
		let isErased: Bool
		let isExtension: Bool
		let closedOnFunctionName: String
		let forwardedProperties: [Property]
		let cycleArguments: [PlaceRead]
		let passedArguments: [PassedArgument]
		let targetVariant: Int?
		let rebindsLoopMember: Bool
		let rebindsRenameAs: Property?
		let wrapperValueTriedFirst: String?
	}

	/// What a place written as text records besides its text, its types also by spelling.
	struct AliasShape: Hashable {

		let property: Property
		let fulfillingProperty: Property?
		let spellings: [String]
		let text: String
		let reads: [PlaceRead]?
		let readsOnlyIfAvailable: Bool
	}

	/// What a built place's record holds, its types also by spelling, which `TypeDescription`'s `==` reads past `any`.
	struct RecordShape: Hashable {

		let property: Property
		let spellings: [String]
		let isErased: Bool
		let concreteType: TypeDescription
		let isExtension: Bool
		let target: ConstructionTarget
		let arguments: [PlaceRead]
		let forwardedProperties: [Property]
		let cycleParameters: [Property]
		let callCycleArguments: [PlaceRead]
		let functionName: String
		let isSendable: Bool
		let typesDeclaredEscaping: Set<TypeDescription>
		let lineEnd: String
		let hasFunction: Bool
		let passedArguments: [PassedArgument]
		let constructionValue: ConstructionValue?
		let argumentValues: [Int: ValuePath]
		let flags: [Bool]
		let wrapperValueTriedFirst: String?
		let row: Int32?
		let labelsCallPassesNil: Set<String>
		let leadingLineBefore: String?
		let body: [ShapePiece]
	}
}
