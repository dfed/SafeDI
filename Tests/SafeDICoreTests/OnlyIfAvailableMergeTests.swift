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

import SwiftParser
import SwiftSyntax
import Testing
@testable import SafeDICore

/// The merge that folds what each call of a variant sees of a label into what the variant sees
/// (`OnlyIfAvailableAnswers.bindings(merging:with:)`). The walk that answers reads only if available reads a variant again
/// whenever its merged context changes, so it ends only if merging what a call already contributed changes nothing.
struct OnlyIfAvailableMergeTests {
	@Test
	func bindingsMerging_keepsEachDeclarationOnce_whenOtherCallSeesTheSameDeclarationsInAnotherOrder() {
		// Two calls of a member of a cycle see a lazily built `Tag` and a receive of `Tag?` in other orders. Matched by
		// position, `Tag?` met `SendableLazilyInstantiated<Tag>` and the merge kept `Tag?` twice, which a later merge undid,
		// so the walk read the cycle's members again forever.
		let optionalTag = Self.binding("Tag?")
		let lazyTag = Self.binding("SendableLazilyInstantiated<Tag>")

		let merged = OnlyIfAvailableAnswers.bindings(merging: [optionalTag, lazyTag], with: [lazyTag, optionalTag])

		#expect(merged == [optionalTag, lazyTag])
	}

	@Test
	func bindingsMerging_changesNothingWhenMergedAgain_whenCallsSeeSixDeclarationsInEveryOrder() {
		// Every order of six declarations of one label, split between two calls that each see four of them: whatever either
		// call sees and in whatever order, merging either call again into the merge changes nothing, and the merge keeps
		// everything the first call saw in its place.
		let declarations = ["Tag?", "SendableLazilyInstantiated<Tag>", "Instantiator<Tag>", "SendableInstantiator<Tag>", "Lazy", "Other"].map(Self.binding)
		for order in Self.permutations(of: Array(declarations.indices)) {
			let first = order.prefix(4).map { declarations[$0] }
			let second = order.suffix(4).map { declarations[$0] }

			let merged = OnlyIfAvailableAnswers.bindings(merging: first, with: second)

			#expect(OnlyIfAvailableAnswers.bindings(merging: merged, with: second) == merged)
			#expect(OnlyIfAvailableAnswers.bindings(merging: merged, with: first) == merged)
			#expect(Array(merged.prefix(first.count)) == first)
		}
	}

	@Test
	func bindingsMerging_takesOptionalFormAndKeepsIt_whenCallsSeeDeclarationAndItsOptionalForm() {
		// A call that sees the optional form of a declaration the variant holds makes it optional, and a later call that sees
		// the declaration again does not make it plain: each declaration changes at most once.
		let tag = Self.binding("Tag")
		let optionalTag = Self.binding("Tag?")

		let merged = OnlyIfAvailableAnswers.bindings(merging: [tag], with: [optionalTag])

		#expect(merged == [optionalTag])
		#expect(OnlyIfAvailableAnswers.bindings(merging: merged, with: [tag]) == [optionalTag])
	}

	private static func binding(_ type: String) -> OnlyIfAvailableAnswers.Binding {
		OnlyIfAvailableAnswers.Binding(property: Property(label: "tag", typeDescription: TypeSyntax(stringLiteral: type).typeDescription), state: .available)
	}

	private static func permutations(of elements: [Int]) -> [[Int]] {
		guard let first = elements.first else { return [[]] }
		return permutations(of: Array(elements.dropFirst())).flatMap { rest in
			(0...rest.count).map { index in
				var permutation = rest
				permutation.insert(first, at: index)
				return permutation
			}
		}
	}
}
