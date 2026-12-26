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
extension NodeRecords {

	/// The binding of `property`, a place of a seam's own mock `declaration`'s type instantiates, from its builder: where
	/// `mock()` also takes a flat parameter for `property` outside its fills, only a fill binds it from the builder
	/// (`MockRootNames.fillPlaceBuilderBinding(of:)`), as the walk does. It is read of the world's own names, which no row
	/// logs, a deliberate gap: a row's names answer `nil` (`MockWorldsRows`), so a world that takes rows keeps refusing
	/// such a fill, and its world is laid out built whole.
	static func placeBuilderBinding(of property: Property, at declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> MockPlaceBuilderBinding? {
		world.mockRootNames.placeBuilderBinding(of: property) ?? (world.construction(of: declaration) == .fill ? world.rootLevelNames.fillPlaceBuilderBinding(of: property) : nil)
	}

}
