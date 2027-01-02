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

/// Two numbers as the key of a dictionary or a set: positions, identities, or one of each. What they number is said where the
/// dictionary is declared.
///
/// Such keys share this one type because each type of key has a price that no size of a project lowers: the first time a run
/// makes a dictionary or a set of a type, Swift's runtime searches every conformance in the tool for the type's `Hashable`
/// (about 0.15 ms with Swift 6.2 on Linux), and `generate` runs once for every module.
struct NumberPair: Hashable, Sendable {
	init(_ first: Int, _ second: Int) {
		self.first = first
		self.second = second
	}

	init(_ first: Int32, _ second: Int32) {
		self.init(Int(first), Int(second))
	}

	init(_ first: Int, _ second: Int32) {
		self.init(first, Int(second))
	}

	init(_ first: Int32, _ second: Int) {
		self.init(Int(first), second)
	}

	let first: Int
	let second: Int
}
