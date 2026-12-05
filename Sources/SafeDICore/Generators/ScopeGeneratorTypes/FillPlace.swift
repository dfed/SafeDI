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

/// A place of an internal mock inside a fill of its tree's call of another module's public mock: an `@Instantiated`
/// dependency of a type the fill's tree builds that no scope builds, nothing the module sees fulfilling it, whose
/// spelling can be a hole (`DependencyTreeGenerator.canBeHole`). The mock binds it from a builder it takes
/// (`MockRootParameters.SeamMockBuilder`), as a seam's internal mock binds its hole, where the twin's fill calls the
/// builder its seam initializer takes.
struct FillPlace: Sendable {
	/// The generator of the type that instantiates the place, whose builder function binds it.
	let generator: ObjectIdentifier
	let dependency: Dependency
	/// Whether the place is bound inside a `@Sendable` function: the fill's, or a builder function in or around it.
	let isInsideSendableFunction: Bool
	/// The place's position in the walk that found it (`fillPlaces(insideSendableFunction:)`), which orders the bindings
	/// of one type as it declares the places.
	let order: Int
}
