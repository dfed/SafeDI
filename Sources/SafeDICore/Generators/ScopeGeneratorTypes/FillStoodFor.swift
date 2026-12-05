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

/// For a seam call, by the key of each of its fills, the labels of the hole's fields bound from deferred parameters held
/// in a `LazilyInstantiated` that the fill binds from its struct and that its tree reads inside a `@Sendable` function,
/// which cannot capture the memo: the fill binds the struct's by-value member for them instead (see
/// `Scope.fillUnderConstruction`). Empty for nearly every scope.
/// A place of a seam call whose fill this call did not build, because the fill of another place of its case, built from
/// values equal to its own in everything that fill's tree reads, stands for it.
///
/// A caller generates one function per case, the first place's, and builds a fill for the other places only to judge
/// each (`DependencyTreeGenerator.validateFills`). A seam reached along thousands of paths has thousands of places in a
/// few hundred cases, and every place of a case nearly always hands its fill the same values, so the call builds the
/// fill of the first of them and judges the others against that fill's tree, each with its own hole.
struct FillStoodFor: Sendable {
	/// The place, which every judgement of it reads.
	let hole: SeamSignature.Hole
	/// The key of the fill the call did not build (`ScopeGenerator.fillKey(of:)`).
	let key: String
	/// The key of the fill that stands for it, a child of the call's generator.
	let standInKey: String
	/// How many fills the call built before this place, in the order of the call's arguments, which the judgement of a
	/// call's places follows.
	let builtFillCountBefore: Int
}
