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
	// MARK: Reading the path key's plan

	/// A function a statement of a body declares that a closer's function can resolve to: a place's, at its index among the
	/// body's statements, or one a place written as text declares and the engine plans. A function only the text declares
	/// is `nil` in `declaredFunctionsByBody`.
	enum DeclaredFunction: Sendable {
		case statement(index: Int, record: BuiltPlaceRecord)
		/// The function a place written as text declares and the engine plans (`AliasPlaceRecord.function`), which only a
		/// member of a loop of builders made again in such a function calls (`CallingFunction.rebindings`).
		case callingFunction(index: Int, function: CallingFunction)
		/// The function of a call written where its place is (`InPlaceCall`), which the call names as its record does
		/// (`spelledInPlace(_:inClass:at:)`), so a rebinding of a member of a loop of builders calls it by that name.
		case inPlaceCall(InPlaceCall)

	}

	// MARK: The path key's declarations

}
