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
			await SafeDITool.runningAsExecutable {
				let error = await runOnce()
				if RareAnswers.foundRowOfKeptValue, CommandLine.arguments.dropFirst().first == "generate" {
					let written = files()
					RareAnswers.leavesOutRowsOfKeptValues = true
					let otherError = await runOnce()
					guard written == files(), error.map({ SafeDIToolCommandLine.rootCommand.fullMessage(for: $0) }) == otherError.map({ SafeDIToolCommandLine.rootCommand.fullMessage(for: $0) }) else {
						fatalError("RARE-ANSWER 9: what is written differs where a value that a loop keeps leads to no row")
					}
				}
				if let error {
					SafeDIToolCommandLine.rootCommand.exit(withError: error)
				}
			}
		}

		private static func runOnce() async -> (any Error)? {
			do {
				var command = try SafeDIToolCommandLine.rootCommand.parseAsRoot()
				if var asyncCommand = command as? any AsyncParsableCommand {
					try await asyncCommand.run()
				} else {
					try command.run()
				}
				return nil
			} catch {
				return error
			}
		}

		private static func files() -> [Data?] {
			zip(CommandLine.arguments, CommandLine.arguments.dropFirst()).filter { ["--combined-output", "--module-info-output"].contains($0.0) }.map { FileManager.default.contents(atPath: $0.1) }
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
