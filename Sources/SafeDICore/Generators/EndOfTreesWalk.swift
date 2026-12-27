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

/// Tells the generator of a module's mocks when the generator of its roots' and seams' trees has done with the walk of
/// every route (`DependencyTreeGenerator.validateEveryRouteIsFulfillable`) and with the labels of foreign seams' loops
/// (`DependencyTreeGenerator.unpassableCycleLabelsOfForeignSeamsWithHoles(in:validatedWorld:foreignSeamRoots:)`), for the
/// mocks' own walk to start after them.
///
/// The two generators run beside each other. All three spend their time counting references to the declarations the
/// generators share, and a count takes longer where another core has just changed it, so on a module where both walk, the two
/// walks at once took 20.8 seconds of processor time for 12.2 seconds of work, and ended no sooner.
public struct EndOfTreesWalk: Sendable {
	public init() {
		(stream, continuation) = AsyncStream.makeStream()
	}

	/// Tells that the trees' walk and what follows it have ended, or that none is to come. Telling it again changes nothing.
	public func reach() {
		continuation.finish()
	}

	/// Returns once `reach()` was called, or once the task is cancelled.
	func wait() async {
		for await _ in stream {}
	}

	private let stream: AsyncStream<Void>
	private let continuation: AsyncStream<Void>.Continuation
}
