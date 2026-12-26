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

/// The line before a call of a seam's generated initializer: `_ = <calledType>.<guardTypeName>.self`, with the call's
/// comment, so that a call generated from another signature fails to compile there rather than pass `nil` where the
/// initializer expects a value (today `SeamCall.guardLine(for:)`).
struct CallGuard: Hashable, Sendable {
	/// The seam called.
	let calledType: TypeDescription
	/// The guard enum the seam's module declares for the signature the call was generated from
	/// (`SeamSignature.guardTypeName`): a name the call does not allocate.
	let guardTypeName: String
	/// What the line's comment says to do when the line does not compile.
	let comment: SeamCallComment

	/// The line.
	var spelled: String {
		"_ = \(calledType.asSource).\(guardTypeName).self\(comment.lineEnd(for: calledType))"
	}
}

/// A built closure's index in its call's record.
typealias BuiltClosureID = Int32

