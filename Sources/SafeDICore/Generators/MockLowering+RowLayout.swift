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

/// What a clean world's lowering reads in place of laying its records out whole: the module's pass of rows, made before
/// any root is lowered (`TypeKeyBody.modulePassOfRows(_:)`), and the world's place among the sharing's worlds, whose clean
/// records its lowering makes. Where the world is built whole or its layout reading the rows refuses, its lowering lays
/// it out whole, world by world.
struct CleanWorldRowLayout: Sendable {
	let sharing: MockWorldsSharing
	let world: Int
	let prelaid: PrelaidRows

	/// The statements of the world's mock root, `leadingStatements` and then the nodes its clean records build, read with
	/// `names`, the names its root's lowering reads, declared inside `outerDeclarations`, reading each row the module's
	/// pass laid out; `nil` where the world is laid out whole.
	func spelledStatements(names: MockRootNames, leadingStatements: [GeneratedCode], outerDeclarations: [Property]) -> String? {
		guard let records = sharing.cleanWorldRecords(ofWorld: world, names: names, outerDeclarations: outerDeclarations) else { return nil }
		return TypeKeyBody.spelledStatementsReadingPrelaidRows(ofRootBody: records.rootBody, leadingStatements: leadingStatements, outerDeclarations: outerDeclarations, prelaid: prelaid)
	}
}
