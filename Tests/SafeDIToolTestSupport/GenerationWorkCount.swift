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

import SafeDICore
import Synchronization

/// The elements the steps of `steps` count while a run is observed through `observer`, added as they are recorded, with
/// no stream and no lock. A test that drains an `AsyncStream` of `GenerationWork` once `generate` returns can spin
/// forever on Linux: Swift 6.2.3 hung in `AsyncStream._Storage.next()`, inside `removeFirst()`, in
/// `swift_getGenericMetadata`, on every run of the mock-of-mock growth tests of `SafeDIToolDeepTreeTests` at one commit.
@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
public final class GenerationWorkCount: Sendable {
	public init(of steps: Set<GenerationWork.Step>) {
		self.steps = steps
	}

	/// The observer to bind `GenerationWork.$observer` to.
	public var observer: TaskLocalFunction<@Sendable (GenerationWork) -> Void> {
		TaskLocalFunction { [self] work in
			if steps.contains(work.step) {
				count.add(work.elementCount, ordering: .relaxed)
			}
		}
	}

	/// The elements counted so far. Read it after the observed run returns.
	public var elementCount: Int {
		count.load(ordering: .sequentiallyConsistent)
	}

	private let steps: Set<GenerationWork.Step>
	private let count = Atomic<Int>(0)
}
