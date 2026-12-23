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

/// Checks that every production world that reads the module's order of a declaration's children sorts them alike itself
/// (`TypeFactsModuleOrders`), whichever root first gave it: the children's order, the loops of builders among them, and
/// what each member of a loop makes again. Holding an order reversed, or a loop whose members make nothing again
/// (`TypeFactsModuleOrders.insert(_:of:)`), fails it in `SafeDIToolModuleBuildOrderTests`.
enum TypeFactsModuleOrdersChecks {
	/// Runs `operation`, recording an issue for each order a world sorts otherwise, and handing each to `enclosingObserver`
	/// too.
	static func comparing<Result>(
		handingOn enclosingObserver: TaskLocalFunction<@Sendable (TypeFactsModuleOrdersObservation) -> Void>?,
		_ operation: () async throws -> Result,
	) async throws -> Result {
		try await TypeFactsModuleOrdersObservation.$observer.withValue(TaskLocalFunction { observation in
			if observation.order != observation.sorted || observation.loopReads != observation.sortedLoopReads {
				Issue.record(Comment(rawValue: """
				The module's order of \(observation.type)'s children differs from a world's:
				taken: \(observation.order), \(observation.loopReads)
				sorted: \(observation.sorted), \(observation.sortedLoopReads)
				"""))
			}
			enclosingObserver?(observation)
		}) {
			try await operation()
		}
	}
}

extension TypeFactsModuleOrdersObservation {
	/// The distinct orders the production worlds of `operation` build each type's children in, by type.
	static func orders(in operation: () async throws -> Void) async throws -> [String: Set<[String]>] {
		let (stream, continuation) = AsyncStream.makeStream(of: Self.self)
		try await $observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await operation()
		}
		continuation.finish()
		var orders = [String: Set<[String]>]()
		for await observation in stream {
			orders[observation.type, default: []].insert(observation.order)
		}
		return orders
	}
}
