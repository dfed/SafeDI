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

/// The distinct elements added, in the order first added.
struct UnionOfDistinct<Element: Hashable> {
	private(set) var elements = [Element]()
	private var seen = Set<Element>()

	mutating func add(_ newElements: [Element]) {
		for element in newElements where seen.insert(element).inserted {
			elements.append(element)
		}
	}
}

extension SeamSignature.Places.Declaration {
	/// The declaration with `buildability` in place of its own.
	func withBuildability(_ buildability: SeamSignature.Places.Buildability) -> Self {
		Self(
			field: field,
			isBoundBeforeNextProperty: isBoundBeforeNextProperty,
			builtAfter: builtAfter,
			reason: reason,
			isForwarded: isForwarded,
			cycleParameterOrigin: cycleParameterOrigin,
			alias: alias,
			isBoundFromCallersArgument: isBoundFromCallersArgument,
			isCycleParameter: isCycleParameter,
			isReboundByBuilderFunction: isReboundByBuilderFunction,
			isFieldOfSeamParameter: isFieldOfSeamParameter,
			fillFieldHiding: fillFieldHiding,
			buildability: buildability,
		).keepingChild(of: self)
	}

	/// The declaration with `other`'s child facts, if it has any.
	private func keepingChild(of other: Self) -> Self {
		other.child.map(asChild) ?? self
	}
}
