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

/// The function a mocked type's extension declares to build one of the module's rows (`MockWorldsRows.Row`) once for
/// every world that calls it, in place of each world declaring the row as a local function of its `mock()`: its home.
/// What the module's pass decides of a row alone, before any world is lowered; whether a call uses the home is the
/// calling world's to decide.
struct MockBuilderHome: Equatable, Sendable {

	/// The row's type, whose extension declares the home.
	let type: TypeDescription
	/// The type's `mockAttributes`, which the home spells, and which a caller's must equal, as written.
	let mockAttributes: String
	/// The labels the row's function captures from above, each with the type of the declaration it captures, in the
	/// order of the row's reads (`MockWorldsRows.Row.reads`), which is every world's: the home takes each as a parameter,
	/// before the row's own.
	let capturedParameters: [Property]
	/// The names the row's function spells `@escaping` (`ConstructionScope.typesDeclaredEscaping`), as the home that stands
	/// in for it does.
	let typesDeclaredEscaping: Set<TypeDescription>
	/// The parameters the row's function takes, in the order it declares them (`TypeKeyBody`'s spelling of a class): what
	/// its wrapper forwards, the labels it is passed from above, then its passed arguments, its configuration among them.
	let ownParameters: [Property]
}

