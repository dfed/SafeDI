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

/// The edges between the children of one scope that decide their order, and the receives only if available among them
/// that the order leaves `nil`.
struct SiblingGraph {
	/// The first child declaring each property, with the property that receives its instance when it is lazily
	/// instantiated, and its index among the children.
	var siblings = [(property: Property, instanceProperty: Property?, index: Int)]()
	/// For each child, the siblings it is built after: those its tree requires, and those it receives only if available
	/// where that closes no cycle among the siblings, considered in sibling order. Never the child itself.
	var dependencies = [Set<Int>]()
	/// The receives only if available that the order leaves `nil` because the sibling received already waits on the
	/// receiver, in the order they were considered, with a child's receive of its own property, which is still being
	/// built inside its tree.
	var receivesLeftNil = [(receiver: Int, sibling: Int)]()
	/// The children whose tree requires the child's own property.
	var childrenRequiringThemselves = Set<Int>()
}
