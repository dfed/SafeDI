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
import SafeDICore
import Testing

/// The oracle of each laid-out mock root's own imports (`MockFileImportsObservation`), on every test and fuzzer graph:
/// no root's file imports what its file imported before it imported only what its own text uses, and a root's file
/// with the files that host the homes it reaches imports at least that. With the hosts' imports of their homes left
/// out, the second fails on both tests of `SafeDIToolMockFileImportsTests`; with every home's imports given to every
/// root's file, the first fails there at `GammaScreen`, which reaches no home.
enum MockFileImportsChecks {
	/// Runs `operation` while observing the imports of every laid-out mock root it generates, handing each report to
	/// `enclosingObserver` too, and records an issue for each root that breaks either rule.
	static func checking<Result>(handingOn enclosingObserver: TaskLocalFunction<@Sendable ([MockFileImports]) -> Void>?, _ operation: () async throws -> Result) async throws -> Result {
		let (reports, continuation) = AsyncStream.makeStream(of: [MockFileImports].self)
		let result = try await MockFileImportsObservation.$observer.withValue(TaskLocalFunction { report in
			continuation.yield(report)
			enclosingObserver?(report)
		}) {
			try await operation()
		}
		continuation.finish()
		for await report in reports {
			for root in report {
				let gained = root.after.subtracting(root.before)
				if !gained.isEmpty {
					Issue.record(Comment(rawValue: "The file of \(root.mockedType) imports what its walk did not: \(gained.sorted())"))
				}
				let lost = root.before.subtracting(root.hosts.reduce(root.after) { $0.union($1.imports) })
				if !lost.isEmpty {
					Issue.record(Comment(rawValue: "The file of \(root.mockedType), with the files of the homes it reaches (\(root.hosts.map(\.type))), lacks what its walk imported: \(lost.sorted())"))
				}
			}
		}
		return result
	}
}
