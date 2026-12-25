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

/// A class of the module's pass of rows (`TypeKeyBody.prelaidRows(of:outerDeclarations:namesInScope:rootPassedArgumentNames:)`),
/// as a world that reads a row as a leaf names it without reading it: what the world's layout of the class's body would
/// claim and key, said of the pass's classes.
struct PrelaidClass: Sendable {
	/// The row the class's representative builds, `nil` for a class that is no row's.
	let row: Int32?
	/// The rows the class's members build, each once, in the order its members first build them: the representative's
	/// first. A row the module's pass reaches at two places is two members of one class.
	let rows: [Int32]
	/// The name the class's function is claimed under before the allocator names it apart.
	let functionBaseName: String
	/// The names of the parameters the representative's calls hand it, which every layout reserves.
	let reservedParameterNames: [String]
	/// Whether a member's function is `@Sendable` of itself.
	let isSendableOfItself: Bool
	/// What the row's function text depends on beyond its row and its mark (`RowTextKey.parameters`).
	let parameters: [String]
	/// The labels the class's function takes as parameters of what it reads from above, in its reads' order: the pass
	/// decides this over every call of the class, so a label a row's own reads say it captures can be one of them.
	let passedReadLabels: [String]
	/// The class each statement of the class's body calls, by statement, `nil` for a statement that calls none.
	let calleeClasses: [Int?]
	/// What the class's structural key starts with: a body a world reads itself that starts alike may share its class.
	let header: StructuralKeyParts.Part?
}

/// A class a world names without reading it, beneath a row it reads as a leaf: which class of the module's pass it is, and
/// what the world names and marks of it.
struct LeafDescendantClass {
	let passClass: Int
	/// Where the class stands among the world's classes in the order the walk would first reach a member.
	let position: Int
	var isDecorated = false
	var functionName = ""
	/// The statement of the world's root body the class's function is declared before.
	var placementIndex = Int.max
}

