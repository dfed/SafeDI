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

/// What one fill binds for every place of a case nested by type: `fields`, one per label some place's struct carries, in
/// the order the places first carry them, and `callerReadLabels`.
struct CaseFields: Sendable {
	var fields = [SeamSignature.Hole.Field]()
	/// The labels a level holds on some route to the case and none holds on another, where inline reads the caller's
	/// declaration: the root dispatcher hands the fill the caller's.
	var callerReadLabels = Set<String>()
	/// By label, where a parameter of the called type gives the field of `fields`: the field that a type beneath the called
	/// one gives on another way, the first of them. One fill serves every way, so whether it can be handed that value has to be
	/// asked too.
	///
	/// Another way counts where it gives the same instance: the two properties are compared without a lazy wrapper and without
	/// optionality, which only say how each way hands the value on. A field of the same label and another type isn’t what the
	/// fill reads. Several ways may give one, but the error names one declaration, the first.
	var fieldsMadeBeneathByLabel = [String: SeamSignature.Hole.Field]()
}
