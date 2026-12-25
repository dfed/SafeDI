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

/// Text transforms the generator runs at every node of a tree, over UTF-8 bytes. Splitting a `String` into `Character`s,
/// or rewriting it through Foundation, at every node made them a quarter or more of `generate`’s time on deep or
/// mock-heavy trees.
enum GeneratedCodeText {
	/// `code` with `whitespace` before each of its lines, and without its empty lines: the same bytes as
	/// `code.split(separator: "\n").map { whitespace + $0 }.joined(separator: "\n")`.
	static func indentingNonEmptyLines(of code: String, by whitespace: String) -> String {
		let lineFeed = UInt8(ascii: "\n")
		let carriageReturn = UInt8(ascii: "\r")
		let indentation = Array(whitespace.utf8)
		var code = code
		let result = code.withUTF8 { bytes in
			// Splitting on `"\n"` compares `Character`s, and `"\r\n"` is one `Character`, which is no `"\n"`: its line feed
			// ends no line. A line feed is a `Character` of its own everywhere else.
			let lineEnds = bytes.indices.filter { index in
				bytes[index] == lineFeed && (index == bytes.startIndex || bytes[index - 1] != carriageReturn)
			}
			var result = [UInt8]()
			result.reserveCapacity(bytes.count + (lineEnds.count + 1) * indentation.count)
			let lineStarts = [bytes.startIndex] + lineEnds.map { $0 + 1 }
			let lines = zip(lineStarts, lineEnds + [bytes.endIndex]).map { lineStart, lineEnd in lineStart..<lineEnd }
			for line in lines where !line.isEmpty {
				// A line written before this one ends with the separator `joined` puts between lines.
				if !result.isEmpty {
					result.append(lineFeed)
				}
				result.append(contentsOf: indentation)
				result.append(contentsOf: UnsafeBufferPointer(rebasing: bytes[line]))
			}
			return result
		}
		return String(decoding: result, as: UTF8.self)
	}

	/// The lines of `code`, empty ones included: the same strings as
	/// `code.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)`.
	static func lines(of code: String) -> [String] {
		var code = code
		return code.withUTF8 { bytes in
			lineRanges(in: bytes).map { line in String(decoding: UnsafeBufferPointer(rebasing: bytes[line]), as: UTF8.self) }
		}
	}

	/// The range of each line of `bytes`, empty ones included, as splitting on `"\n"` finds them: `"\r\n"` is one
	/// `Character`, which is no `"\n"`, so its line feed ends no line. A line feed is a `Character` of its own everywhere else.
	private static func lineRanges(in bytes: UnsafeBufferPointer<UInt8>) -> [Range<Int>] {
		let lineFeed = UInt8(ascii: "\n")
		let carriageReturn = UInt8(ascii: "\r")
		var ranges = [Range<Int>]()
		var lineStart = bytes.startIndex
		for index in bytes.indices where bytes[index] == lineFeed && (index == bytes.startIndex || bytes[index - 1] != carriageReturn) {
			ranges.append(lineStart..<index)
			lineStart = index + 1
		}
		ranges.append(lineStart..<bytes.endIndex)
		return ranges
	}

}
