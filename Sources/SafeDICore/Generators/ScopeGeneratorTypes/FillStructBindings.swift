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

/// What a fill of `hole` that a call passes binds from the site's scope struct, and of that what hides the fill's
/// reads from the caller's scope, as the walk of what the call receives reads it.
struct FillStructBindings: Sendable {
	/// The forms of the fields the fill binds from the struct, and the property it builds.
	let bound: Set<Property>
	/// `bound` but for the fields of a label a level of an inner seam's enum holds on some route to the place and not
	/// on another, which the fill reads of the caller's scope on that other route
	/// (`InnerScopeReaders.labelsSomeInnerRouteLacks(of:)`), and of a label a level of the calling seam holds on some
	/// route to the place's case and none holds on another (`CaseFields.callerReadLabels`, as
	/// `fillLabelsReadOfCallerOnSomeRoute` drops them from the tree's fill).
	let hiddenFromCaller: Set<Property>
}
