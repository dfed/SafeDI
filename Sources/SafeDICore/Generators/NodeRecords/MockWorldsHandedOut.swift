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

/// Each mock world handed out of the shared graph (`MockWorldsSharing.takingWorlds()`), by its index in the sharing's
/// worlds, until its root's lowering takes it: the world's top graph, frontiers and calls. Each root takes its own world
/// once, holds it while it is lowered and its own imports are read, and drops it then, so the module holds the top graphs
/// of the roots not yet lowered and those being lowered, never every world's while the last roots are lowered. Holds one
/// slot per world, emptied as each root takes its own; it dies with the lowering of the module's mock roots.
actor MockWorldsHandedOut {
	init(worlds: [MockWorldsSharedGraph.World?]) {
		self.worlds = worlds
	}

	/// The world at `index`, which no later call is handed: `nil` for a world handed out with none, and for one taken.
	func taking(world index: Int) -> MockWorldsSharedGraph.World? {
		let world = worlds[index]
		worlds[index] = nil
		return world
	}

	private var worlds: [MockWorldsSharedGraph.World?]
}

/// A mock root's lowering (`UnbuiltMockRootLowering`), with what its world's own declarations need imported, read while
/// the root held the world it was handed (`MockWorldsSharing.ownImportsOfTopGraph(of:)`): `nil` where it was handed none,
/// or its imports read no top graph.
struct HandedOutWorldLowering: Sendable {
	let lowering: UnbuiltMockRootLowering
	let ownImportsOfTopGraph: MockWorldsSharing.OwnImportsOfTopGraph?
	/// What the root's lowerings spelled and built whole.
	var records: MockLoweringRecords
}
