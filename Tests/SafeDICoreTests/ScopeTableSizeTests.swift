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
import Testing
@testable import SafeDICore

/// Every `ConstructionScope` holds its `ScopeTable`, and the mock worlds' shared graph copies a scope into each node it
/// keeps, so a copy of the table is paid once per node: a table that held its interner's chunked tables and its records
/// by value retained and released each of them on every copy. A field added to `ScopeTable` itself rather than to its
/// box fails here.
struct ScopeTableSizeTests {
	@Test
	func scopeTable_holdsOneReference_whenItsFieldsAreBoxed() {
		#expect(MemoryLayout<ScopeTable>.size == MemoryLayout<AnyObject>.size)
	}
}
