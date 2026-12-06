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
	/// The names the mock root's level binds, read from its world: `renamesAbove`, what `mock()`'s signature names apart,
	/// with each node of the level the level names apart (`MockLowering.rootLevelNames(of:besideNamesTaken:renamesAbove:)`)
	/// in the order the root builds them (`MockLowering.rootLevelNodes(ofWorld:)`), as the walk names the level when it
	/// reaches it.
	static func mockRootLevelNames(
		in world: some NodeRecordVariantFacts & NodeRecordEdgeFacts,
		besideNamesTaken namesTaken: MockLowering.RootLevelNamesTaken,
		renamesAbove: [String: [TypeDescription: String]],
	) -> MockLowering.RootLevelNames {
		MockLowering.rootLevelNames(of: MockLowering.rootLevelNodes(ofWorld: world), besideNamesTaken: namesTaken, renamesAbove: renamesAbove)
	}
}
