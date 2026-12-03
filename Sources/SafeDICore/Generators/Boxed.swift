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

/// A stored value held behind one reference, for a large aggregate that a struct holds once and never changes: held
/// inline, every copy of the struct copies each field of the aggregate's flattened layout, which the binary spells out
/// in the struct's value witnesses and in every function that copies it. Boxed, a copy is one retain. The property is
/// set once, in its type's initializer, by assigning its backing storage (`_name = Boxed(wrappedValue: value)`).
@propertyWrapper
struct Boxed<Value: Sendable>: Sendable {
	init(wrappedValue: Value) {
		storage = Storage(value: wrappedValue)
	}

	var wrappedValue: Value {
		storage.value
	}

	private let storage: Storage

	private final class Storage: Sendable {
		init(value: Value) {
			self.value = value
		}

		let value: Value
	}
}
