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

/// The parts of the structural keys of one partition of places into classes (`computeClasses`), each an id. A key was a
/// list of strings, each a part spelled out: a passed argument's type, value and flags spelled into one string, and a
/// value path spelled out again at each of its member reads. Two parts take one id exactly when they are alike in what
/// their strings spelled, so two keys are equal exactly when their strings were, and no class moves; a part's value path
/// is an id too, made of its base's id. Ids are handed out in the order parts are first met and are read only for
/// equality, never for order. It holds one entry per distinct part and path met, and dies with `computeClasses`.
struct StructuralKeyParts {
	/// A part of a structural key. Each case is a kind of string the key held, so no two kinds of part are alike.
	enum Part: Hashable {
		/// What the place builds and how, as `structuralKey(of:isInSendableFamily:parts:)` lists it.
		case header(
			concreteType: String,
			callee: String,
			isExtension: Bool,
			lineEnd: String,
			isInSendableFamily: Bool,
			forwardedProperties: [String],
			reads: [String],
		)
		case argument(argumentLabel: String, label: String, property: String)
		/// A part spelled as text: what a construction does besides calling its target, or an inline or alias statement.
		case text(String)
		case parameter(name: String, type: String)
		/// A parameter a variant of the per-type plan takes for a label its body's answers declare.
		case variantParameter(String)
		/// A call of a built place's function or a closer's, and the rename a closer rebinds of a loop member, if any; for a
		/// built place that declares only its function (`BuiltPlaceRecord.declaresOnlyItsFunction`), its declaration, which
		/// binds nothing; the value its binding reads first, if any (`BuiltPlaceRecord.wrapperValueTriedFirst`); and how it
		/// uses the re-entries its body holds (`ReentryUse.structuralKey`).
		case call(property: String, isErased: Bool, isExtension: Bool, rebindsRenameAs: String?, declaresOnlyItsFunction: Bool, triedFirst: String?, reentryUse: String?)
		/// A function a place written as text declares before its binding (`AliasPlaceRecord.function`): what its
		/// declaration spells besides its statements and its call, which the body's own parts hold.
		case callingFunction(name: String, isSendable: Bool, parameters: [String], typesDeclaredEscaping: [String], returnType: String)
		/// The statement of a place written as text that declares such a function: its binding and the function's name.
		case functionStatement(property: String, functionName: String, reads: [String], binding: String)
		case passedArgumentCount(Int)
		case passed(parameterName: String, type: String, value: Int, staysOutsideSendableFunctions: Bool)
		case passedRead(parameterName: String, type: String, label: String)
	}

	// MARK: Private

	private enum Node: Hashable {
		case rootDeclaration(String)
		case read(String)
		case passedArgument(String)
		case member(name: String, base: Int)
		case call(name: String, value: Int, arguments: [String], argumentsWrapper: String?)
		case implicitMemberCall(name: String, arguments: [String])
		case emptyInitialization(String)
		case spliced([Segment])
	}

	/// A segment of a spliced path: its text, its value's id, or the function's name, each a case of its own so no two
	/// kinds of segment are alike.
	private enum Segment: Hashable {
		case text(String)
		case value(Int)
		case declaredFunction(String)
	}

	private var idsByPart = [Part: Int]()
	private var idsByNode = [Node: Int]()

}

