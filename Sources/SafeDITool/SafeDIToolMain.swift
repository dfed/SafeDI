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

#if os(macOS) || os(Linux) || os(Windows)
	import ArgumentParser
	import Foundation
	import SafeDICore
	import SafeDIToolLibrary

	@main
	@available(macOS 13.0, *)
	enum SafeDIToolMain {
		static func main() async {
			// TRIAL: many small apps in one process.
			if let batch = ProcessInfo.processInfo.environment["SAFEDI_VERDICT_BATCH"] {
				await runBatch(batch)
				return
			}
			await SafeDITool.runningAsExecutable {
				await SafeDIToolCommandLine.rootCommand.main()
			}
		}

		static func runBatch(_ batch: String) async {
			guard let text = try? String(contentsOfFile: batch, encoding: .utf8) else { return }
			let source = batch + ".swift", list = batch + ".csv"
			try? source.write(toFile: list, atomically: false, encoding: .utf8)
			for app in text.split(separator: "\0") {
				let parts = app.split(separator: "\n", maxSplits: 1)
				try? parts[1].write(toFile: source, atomically: false, encoding: .utf8)
				VerdictTrialTag.current = String(parts[0])
				var outcome = "accepted"
				do {
					var command = try SafeDIToolCommandLine.rootCommand.parseAsRoot(["generate", list, "--combined-output", batch + ".o.swift", "--module-info-output", batch + ".safedi", "--module-name", "App"])
					if var asynchronous = command as? any AsyncParsableCommand {
						try await asynchronous.run()
					} else {
						try command.run()
					}
				} catch {
					outcome = "refused"
				}
				if let handle = FileHandle(forWritingAtPath: batch + ".done") {
					handle.seekToEndOfFile()
					handle.write(Data("\(parts[0])\t\(outcome)\n".utf8))
					handle.closeFile()
				}
			}
		}
	}
#else
	// A device never runs the tool, but Xcode builds it for one with the rest of the package, without the commands
	// (see `whereSafeDIToolRuns` in Package.swift).
	@main
	enum SafeDIToolMain {
		static func main() {}
	}
#endif
