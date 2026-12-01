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
import Testing

enum TypeFactsVariantKeyChecks {
	/// Runs `operation`, recording an issue for each variant a later world keys alike with an earlier world's whose calls
	/// hand their callees something else, but for the classes rule A gives `nil` by each root's own fold, and for each key a
	/// world holds twice; handing each observation to `enclosingObserver` too.
	static func comparing<Result>(
		handingOn enclosingObserver: TaskLocalFunction<@Sendable (TypeFactsVariantKeyObservation) -> Void>?,
		_ operation: () async throws -> Result,
	) async throws -> Result {
		try await TypeFactsVariantKeyObservation.$observer.withValue(TaskLocalFunction { observation in
			if observation.isHeldTwiceInWorld {
				Issue.record(Comment(rawValue: "Two variants of one world share a key: \(observation.declaration)"))
			} else if !observation.agrees {
				Issue.record(Comment(rawValue: "The variant of \(observation.declaration) is keyed alike in two worlds whose calls of it hand their callees other answers."))
			}
			enclosingObserver?(observation)
		}) {
			try await operation()
		}
	}
}
