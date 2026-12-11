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

/// The constructions one mock root's tree has worked out so far, by concrete type and whether the hand-written mock
/// builds it, so that a node shares the construction of an earlier node of its type built the same way. A value,
/// handed down the tree's walk and back, so no task shares it.
struct MockConstructions: Sendable {
	private struct Key: Hashable {
		let concreteType: TypeDescription
		let useMockInitializer: Bool
	}

	private var constructionsByKey = [Key: [MockConstruction]]()

	/// The construction of `instantiable` built as `useMockInitializer` says, an earlier one where the declaration and
	/// the call's escaping types are equal to its, else a new one, which later nodes share.
	mutating func construction(
		of instantiable: Instantiable,
		useMockInitializer: Bool,
		builderTypesDeclaredEscaping: Set<TypeDescription>,
	) -> MockConstruction {
		let key = Key(concreteType: instantiable.concreteInstantiable, useMockInitializer: useMockInitializer)
		for construction in constructionsByKey[key, default: []] where construction.builderTypesDeclaredEscaping == builderTypesDeclaredEscaping && construction.instantiable == instantiable {
			return construction
		}
		let construction = MockConstruction(
			instantiable: instantiable,
			useMockInitializer: useMockInitializer,
			builderTypesDeclaredEscaping: builderTypesDeclaredEscaping,
		)
		constructionsByKey[key, default: []].append(construction)
		return construction
	}
}
