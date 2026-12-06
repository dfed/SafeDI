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

/// What `operation` returns, with each key a root reaches root functions of with two texts
/// (`RootFunctionHoisting.observer`), in the order the tool first reaches them: each root's functions of one key must have
/// one text, which the generator never compares.
func collectingRootFunctionKeyDisagreements<Result>(during operation: () async throws -> Result) async rethrows -> (result: Result, disagreements: [String]) {
	let (stream, continuation) = AsyncStream.makeStream(of: [RootFunctionHoisting.Occurrence].self)
	let enclosingObserver = RootFunctionHoisting.observer
	let result = try await RootFunctionHoisting.$observer.withValue(TaskLocalFunction { occurrences in
		continuation.yield(occurrences)
		enclosingObserver?(occurrences)
	}) {
		try await operation()
	}
	continuation.finish()
	var disagreements = [String]()
	for await occurrences in stream {
		var textByKey = [RootFunctionKey: RootFunctionHoisting.Occurrence]()
		for occurrence in occurrences {
			guard let first = textByKey[occurrence.key] else {
				textByKey[occurrence.key] = occurrence
				continue
			}
			let disagreement = "Root functions \(first.name) and \(occurrence.name) share a key with different text:\n\(first.text)\n---\n\(occurrence.text)"
			if first.text != occurrence.text, !disagreements.contains(disagreement) {
				disagreements.append(disagreement)
			}
		}
	}
	return (result, disagreements)
}
