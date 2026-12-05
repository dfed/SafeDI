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

/// The loops among a scope's children, builders whose trees receive one another, and what each member's builder function
/// rebinds.
///
/// Arrows run from each child to each sibling its tree receives, and from a child whose tree receives its own property to
/// itself. A loop is a strongly connected set of builders – instantiators, and the renames the scope declares of them that
/// do not erase them – with an arrow inside it. A receive inside a loop is read from a wrapper the receiving member's
/// function makes again of the received member's function (a rebinding), so no wrapper holds itself and a tree released
/// by its owner is freed. Validation rejects a cycle of required receives with any other property on it.
///
/// A receive only if available is decided in two passes. The first is the order's (see `siblingGraph(of:)`), in sibling
/// order. The second takes every receive the first left `nil` whose receiver and received sibling are both builders. It
/// gives a child's receive of its own property always, since that closes no circle but the builder's own, and adds every
/// other one to the graph at once and gives each exactly when its strongly connected component holds only builders, so
/// it reads no order: renaming or reordering cannot change it. The loops are then found in the graph of the arrows
/// the order keeps and the receives the second pass gives, never with a receive it leaves `nil`, which reads nothing: a
/// loop of builders, one member included, beside a receive left `nil` that closes a circle through a value is still a loop.
struct ReceivedBuilderLoops: Equatable, Sendable {
	/// For each child on a loop, by its index among the children, the loop it is on, named by the index of its first
	/// member.
	var loopByChildIndex = [Int: Int]()
	/// For each child on a loop, by its index among the children, the properties of the siblings its tree receives
	/// inside the loop – its own among them when its tree receives it – which its builder function rebinds.
	var reboundPropertiesByChildIndex = [Int: Set<Property>]()
}
