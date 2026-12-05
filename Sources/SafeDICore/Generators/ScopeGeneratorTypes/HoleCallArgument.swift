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

import Foundation
import SwiftParser
import SwiftSyntax

/// A builder a seam call passes: the label the seam's generated initializer takes it under, and the function or
/// builder parameter passed.
struct HoleCallArgument: Sendable {
	init(label: String, value: String, hole: SeamSignature.Hole, enclosingFillKey: String? = nil) {
		self.label = label
		self.value = value
		self.hole = hole
		self.enclosingFillKey = enclosingFillKey
	}

	let label: String
	let value: String
	/// The called seam's hole the builder is passed for: a site of its own tree, or a site it passes up.
	let hole: SeamSignature.Hole
	/// The key of the enclosing fill passed, when the call is inside a fill of the same site.
	let enclosingFillKey: String?
}
