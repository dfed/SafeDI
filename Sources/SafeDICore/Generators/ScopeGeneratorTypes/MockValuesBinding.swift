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

/// A payload bound before a mock node's builder function, inside the builder function of the node above
/// (`valuesBindingsBeforeBuilderFunction`).
struct MockValuesBinding: Sendable {
	let binding: SeamHoles.ValuesBinding
	/// The by-value properties whose fields read the instance of the `LazilyInstantiated` their label names.
	let lazilyInstantiatedInstanceProperties: Set<Property>

	/// The line that binds the payload. A label in `bindingNamesPassedByName`, the bindings the node above is passed
	/// by name (`receivedBindingNamesPassedByName(to:flatParameterDisambiguationMap:lazilyInstantiatedBindingNames:)`),
	/// is read under that name: its builder function does not bind the label again, so the label there names a
	/// farther declaration than the one the node above received, which its level carries.
	/// A field of a wrapper the mock binds apart from its instance's label is read under the name
	/// `lazilyInstantiatedBindingNames` gives it there.
	func line(bindingNamesPassedByName: [String: String], lazilyInstantiatedBindingNames: [String: [TypeDescription: String]]) -> String {
		binding.line(readingInstancesOf: lazilyInstantiatedInstanceProperties, bindingNamesPassedByName: bindingNamesPassedByName, lazilyInstantiatedBindingNames: lazilyInstantiatedBindingNames)
	}
}
