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
@testable import SafeDICore
@testable import SafeDIToolLibrary
import Testing

/// Census only (the everything copy): where `SAFEDI_FALLBACK_CENSUS` names a file, each run of `generate` a test makes is
/// first made again as a build makes it, in a detached task that inherits no test's observer, and every fallback to the
/// place tree it reaches (`TreeFallback`) is appended to the file: `graph<tab>root<tab>kind<tab>reason`, then a line
/// `graph<tab>-<tab>outcome<tab>accepted|rejected` per run. Where `SAFEDI_UNIT_GRAPHS` names a directory, each accepted
/// run's module is added to the test's graph there (`UnitGraphs`).
enum FallbackCensus {
	static let path = ProcessInfo.processInfo.environment["SAFEDI_FALLBACK_CENSUS"]

	static func run(arguments: [String]) async {
		guard path != nil || UnitGraphs.directory != nil else { return }
		let graph = StoredBlockDecodeChecks.runDescription ?? Test.current.map { "test \($0.id)" } ?? "unknown"
		var plainArguments = [String]()
		var index = arguments.startIndex
		while index < arguments.endIndex {
			if arguments[index] == "--tree-forcers-output" {
				index += 2
			} else {
				plainArguments.append(arguments[index])
				index += 1
			}
		}
		let census = plainArguments
		let lines = await Task.detached { () -> [String] in
			let (stream, continuation) = AsyncStream.makeStream(of: (root: String, fallback: TreeFallback).self)
			let outcome: String
			do {
				_ = try await TreeFallbackObservation.$observer.withValue(TaskLocalFunction { root, fallback in continuation.yield((root, fallback)) }) {
					try await Generate.parse(census).generate()
				}
				outcome = "accepted"
			} catch {
				outcome = "rejected"
				let caseName = String(String(reflecting: error).prefix(200))
				let message = String(String(describing: error).prefix(300))
				continuation.yield((root: "-", fallback: .notLaidOutStep("REFUSAL\u{1}\(caseName)\u{1}\(message)")))
			}
			continuation.finish()
			var lines = [String]()
			for await (root, fallback) in stream {
				lines.append([graph, root, fallback.kind, fallback.reason].joined(separator: "\t"))
			}
			lines.append([graph, "-", "outcome", outcome].joined(separator: "\t"))
			return lines
		}.value
		if lines.last?.hasSuffix("\taccepted") == true {
			UnitGraphs.record(arguments: census)
		}
		guard let path else { return }
		let text = lines.map { $0.replacingOccurrences(of: "\n", with: " ") + "\n" }.joined()
		let descriptor = open(path, O_WRONLY | O_APPEND | O_CREAT, 0o644)
		guard descriptor >= 0 else { return }
		defer { close(descriptor) }
		_ = text.utf8CString.withUnsafeBufferPointer { buffer in
			write(descriptor, buffer.baseAddress, buffer.count - 1)
		}
	}
}
