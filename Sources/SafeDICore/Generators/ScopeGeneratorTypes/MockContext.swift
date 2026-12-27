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

/// Context for mock code generation, consumed by the mock root when emitting the
/// `mock()` method and its conditional-compilation wrapper.
struct MockContext {
	/// The conditional compilation flag for wrapping mock output (e.g. "DEBUG").
	let mockConditionalCompilation: String?
	/// The hand-written mock a flat parameter of `mock()` of each type defaults to (see `FlatParameterMockDefault`).
	let flatParameterMockDefaults: [TypeDescription: FlatParameterMockDefault]
	/// The concrete types whose `SafeDIMockConfiguration` is `@Sendable`-typed, from
	/// `TypeFactsSendableConfigurations` across every root. Such a struct stores each labeled
	/// default-valued parameter as a `@Sendable` closure, which the mock body calls where it builds the type,
	/// so the body must know which structs do (`resolveBuilderArguments`).
	let sendableConfigurationTypeNames: Set<String>
	/// What the module's public mocks share, when the module generates one (`generateMock: .public`).
	let publicMockContext: PublicMockContext?
	/// The bodies of the types the module's mocks build, which every mock root is written from; `nil` where the module
	/// holds something they do not build yet, and each root is laid out from its node records.
	let typeBodies: MockTypeBodies
}
