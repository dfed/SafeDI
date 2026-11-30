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
// production code. It is compiled with Tests/SafeDIToolTestSupport/ApprovedDifferences.swift and the `*Rewrite.swift`
// files beside it (build-approved-production-differences.sh), so the gate approves exactly what the tests' registry does.
//
// usage: approved-production-differences ON_FILE OFF_FILE [--write-rewritten FILE]
// ON_FILE is the generated file of the tool under test, OFF_FILE the base tool's. Each root's extension is judged on
// its own, as the tests' observer judges one root's text: the rewrites name functions across the text they are given,
// so a root that is equal in both files would otherwise take part in the judgment of another. Prints
// `equal after rewrite (entries: 13, 52)` and exits 0 where the registry's rewrites turn each differing extension of the
// first text into the second's; prints `left by the rewrite` and exits 1 where they do not. Exits 2 for a file it cannot
// read.
//
// With `--write-rewritten FILE`, which the mock gate passes, it also writes the first text after every rewrite of
// the registry that applies to it, extension by extension, whether or not that gives the second text, and where some
// applied without giving it prints `rewritten (entries: 52)` and exits 1: the graph's production code differs in an
// approved way and its mocks differ too, so the mock readers judge FILE against the second text.
@main
enum ApprovedProductionDifferences {
	static func main() {
		let arguments = CommandLine.arguments
		guard arguments.count == 3 || (arguments.count == 5 && arguments[3] == "--write-rewritten"),
		      let onText = try? String(contentsOfFile: arguments[1], encoding: .utf8),
		      let offText = try? String(contentsOfFile: arguments[2], encoding: .utf8)
		else {
			FileHandle.standardError.write(Data("usage: approved-production-differences ON_FILE OFF_FILE [--write-rewritten FILE]\n".utf8))
			exit(2)
		}
		guard onText != offText else {
			print("equal")
			exit(0)
		}
		if let entries = entriesApproving(onText, offText: offText) {
			print("equal after rewrite (entries: " + entries.map(String.init).joined(separator: ", ") + ")")
			exit(0)
		} else {
			guard arguments.count == 5 else {
				print("left by the rewrite")
				exit(1)
			}
			let result = rewritten(onText, offText: offText)
			guard !result.entries.isEmpty, (try? result.text.write(toFile: arguments[4], atomically: true, encoding: .utf8)) != nil else {
				print("left by the rewrite")
				exit(1)
			}
			print("rewritten (entries: " + result.entries.map(String.init).joined(separator: ", ") + ")")
			exit(1)
		}
	}

	/// `onText` after every rewrite of the registry that applies, with the entries that applied: each differing
	/// extension against `offText`'s, or the whole text where the two files' extensions do not pair up. It is the
	/// registry's own loop (`ApprovedDifferences.normalized`), kept where it does not end at the second text.
	static func rewritten(_ onText: String, offText: String) -> (text: String, entries: [Int]) {
		let onParts = parts(of: onText)
		let offParts = parts(of: offText)
		var entries = [Int]()
		func applying(_ text: String, _ target: String) -> String {
			var text = text
			for difference in ApprovedDifferences.all where text != target {
				guard let next = difference.rewrite(text, target) else { continue }
				text = next
				if !entries.contains(difference.entry) { entries.append(difference.entry) }
			}
			return text
		}
		guard onParts.count == offParts.count,
		      zip(onParts, offParts).allSatisfy({ $0.isExtension == $1.isExtension && ($0.isExtension ? $0.lines.first == $1.lines.first : $0.lines == $1.lines) })
		else {
			let text = applying(onText, offText)
			return (text, entries)
		}
		var texts = [String]()
		for (on, off) in zip(onParts, offParts) {
			let text = on.lines.joined(separator: "\n")
			texts.append(on.lines == off.lines ? text : applying(text, off.lines.joined(separator: "\n")))
		}
		return (texts.joined(separator: "\n"), entries)
	}

	/// The entries that turn each differing extension of `onText` into `offText`'s, or nil where one is left. Two files
	/// whose text outside the extensions differs, or whose extensions do not pair up, are judged whole.
	static func entriesApproving(_ onText: String, offText: String) -> [Int]? {
		let onParts = parts(of: onText)
		let offParts = parts(of: offText)
		guard onParts.count == offParts.count,
		      zip(onParts, offParts).allSatisfy({ $0.isExtension == $1.isExtension && ($0.isExtension ? $0.lines.first == $1.lines.first : $0.lines == $1.lines) })
		else { return ApprovedDifferences.normalized(nodeRecordsText: onText, treeText: offText)?.entries }
		var entries = [Int]()
		for (on, off) in zip(onParts, offParts) where on.lines != off.lines {
			guard let normalized = ApprovedDifferences.normalized(nodeRecordsText: on.lines.joined(separator: "\n"), treeText: off.lines.joined(separator: "\n")) else { return nil }
			entries.append(contentsOf: normalized.entries.filter { !entries.contains($0) })
		}
		return entries
	}

	/// `text` cut into its top-level extensions, each from its `extension` line to the `}` that closes it, and the text
	/// between them.
	static func parts(of text: String) -> [(isExtension: Bool, lines: [String])] {
		var parts = [(isExtension: Bool, lines: [String])]()
		for line in text.components(separatedBy: "\n") {
			if line.hasPrefix("extension ") {
				parts.append((true, [line]))
			} else if let last = parts.last, last.isExtension, last.lines.last != "}" {
				parts[parts.count - 1].lines.append(line)
			} else if let last = parts.last, !last.isExtension {
				parts[parts.count - 1].lines.append(line)
			} else {
				parts.append((false, [line]))
			}
		}
		return parts
	}
}
