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

extension TypeFactsBuildOrderObservation {
	/// The distinct orders the production declarations of `operation` build each type's children in, by type.
	static func orders(in operation: () async throws -> Void) async throws -> [String: Set<[String]>] {
		var orders = [String: Set<[String]>]()
		for observation in try await observations(in: operation) {
			orders[observation.type, default: []].insert(observation.order)
		}
		return orders
	}

	/// Each order `operation` sorts the children of a production declaration in, in no order between threads.
	static func observations(in operation: () async throws -> Void) async throws -> [Self] {
		let (stream, continuation) = AsyncStream.makeStream(of: Self.self)
		try await $observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await operation()
		}
		continuation.finish()
		var observations = [Self]()
		for await observation in stream {
			observations.append(observation)
		}
		return observations
	}
}
