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

// The production gate's reader of approved differences: gate.sh's judge of a graph whose two tools wrote different
// production code. It is compiled with Tests/SafeDIToolTestSupport/ApprovedDifferences.swift and nothing else
// (build-approved-production-differences.sh), so the gate approves exactly what the tests' registry does.
//
// usage: approved-production-differences ON_FILE OFF_FILE
// ON_FILE is the generated file of the tool under test, OFF_FILE the base tool's. Prints
// `equal after rewrite (entries: 13, 52)` and exits 0 where the registry's rewrites turn the first text into the
// second; prints `left by the rewrite` and exits 1 where they do not. Exits 2 for a file it cannot read.
@main
enum ApprovedProductionDifferences {
	static func main() {
		let arguments = CommandLine.arguments
		guard arguments.count == 3,
		      let onText = try? String(contentsOfFile: arguments[1], encoding: .utf8),
		      let offText = try? String(contentsOfFile: arguments[2], encoding: .utf8)
		else {
			FileHandle.standardError.write(Data("usage: approved-production-differences ON_FILE OFF_FILE\n".utf8))
			exit(2)
		}
		if onText == offText {
			print("equal")
			exit(0)
		} else if let normalized = ApprovedDifferences.normalized(nodeRecordsText: onText, treeText: offText) {
			print("equal after rewrite (entries: " + normalized.entries.map(String.init).joined(separator: ", ") + ")")
			exit(0)
		} else {
			print("left by the rewrite")
			exit(1)
		}
	}
}
