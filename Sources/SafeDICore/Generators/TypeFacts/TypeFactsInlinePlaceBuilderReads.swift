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

/// The reads a mock root's world adds where places of one hole type are reached beneath other modules' public mocks built
/// inline and outside them, so that each route reads the builder `mock()` takes, or none, as 2.4.5's walk reads it
/// (`MockLowering.inlinePlaceBuilders(in:builders:foreignPublicMocks:)`): each such place reads its hole type's builder from
/// above (`ReadChannel.inlinePlaceBuilder`), each public mock of another module built inline binds it, and the variant
/// worklist tells the routes apart by what they read. Only the root's world built again for that root reads them: every
/// other world reads none, and holds no read, label or answer more.
struct TypeFactsInlinePlaceBuilderReads: Sendable {
	/// The label each place reads its builder by, by declaration: its hole type's (`label(of:)`).
	let labelByReader: [DeclarationID: String]
	/// Each public mock of another module the world builds inline, by declaration, with each label it binds at its edges:
	/// `true` where its module sees no instantiable of the type the hole type instantiates, so its places read `mock()`'s
	/// builder, and `false` where it sees one, so they read none, as beneath no public mock. Either way it declares the label,
	/// and hides it from above.
	let answersByBinder: [DeclarationID: [String: Bool]]

	/// The label of a hole type's builder: one no property can be labeled, since no identifier, raw or not, holds a line
	/// break, so it never meets a label the module declares.
	static func label(of holeType: SeamSignature.HoleType) -> String {
		"\n#builderOf(\(holeType.instantiatedType.asSource), \(holeType.builtType.asSource))"
	}
}
