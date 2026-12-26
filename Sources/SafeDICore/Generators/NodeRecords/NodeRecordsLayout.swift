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

/// A production root's code laid out from its node records, and the facts the checks of its tree read instead of it.
struct NodeRecordsLayout: Sendable {
	/// The extension that declares the root's generated initializer.
	let code: String
	/// Whether a seam call of the root's world omits a value the world holds (`NodeRecords.seamCallOmitsProvidedValue`),
	/// which the tier omission check judges from the world.
	let seamCallOmitsProvidedValue: Bool
	/// The layout `code` writes, of a root laid out from the module's bodies (`TypeBodies`), whose world is judged for the
	/// values the tiers its seam calls omit where `seamCallOmitsProvidedValue`.
	init(code: String, seamCallOmitsProvidedValue: Bool = false) {
		self.code = code
		self.seamCallOmitsProvidedValue = seamCallOmitsProvidedValue
	}
}
