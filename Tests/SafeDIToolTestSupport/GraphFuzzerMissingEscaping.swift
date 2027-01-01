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

/// Writes the `@escaping` that the older release leaves out where it hands a closure on, so that its code compiles and can
/// stand beside this tree’s as the second witness of what an app holds.
///
/// Nothing else is repaired. Code that the compiler refuses for any other reason too is no witness.
enum GraphFuzzerMissingEscaping {
	/// `generatedFiles` with `@escaping` before the type of each parameter that an error of `compilerOutput` names, or `nil`
	/// where one of its errors is another, or names a parameter that no function around its line takes without it.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func repaired(_ generatedFiles: [String: String], compilerOutput: String) -> [String: String]? {
		let errors = compilerOutput.matches(of: #/(?m)^\S*?([^\/\n]+\.swift):(\d+):\d+: error: (.*)$/#)
		guard !errors.isEmpty else { return nil }
		var linesByFile = generatedFiles.mapValues { $0.components(separatedBy: "\n") }
		for error in errors {
			let fileName = String(error.output.1)
			guard let parameter = error.output.3.wholeMatch(of: #/passing non-escaping parameter '(\w+)' to function expecting an '@escaping' closure\s*/#)?.output.1,
			      // The compile writes `import SafeDI` above the file.
			      let line = Int(error.output.2).map({ $0 - 2 }),
			      let lines = linesByFile[fileName],
			      let (declaration, isRepaired) = declaration(of: String(parameter), around: line, in: lines)
			else { return nil }
			guard !isRepaired else { continue }
			linesByFile[fileName]?[declaration] = lines[declaration].replacing("\(parameter): ", with: "\(parameter): @escaping ", maxReplacements: 1)
		}
		return linesByFile.mapValues { $0.joined(separator: "\n") }
	}

	/// The line of the innermost function around `line` that takes `parameter`, and whether it takes it as `@escaping`
	/// already, as where an earlier error named it too.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func declaration(of parameter: String, around line: Int, in lines: [String]) -> (line: Int, isRepaired: Bool)? {
		guard lines.indices.contains(line) else { return nil }
		func indentation(_ index: Int) -> Int {
			lines[index].prefix { $0 == " " }.count
		}
		var innermostIndentation = indentation(line)
		for index in (0..<line).reversed() where !lines[index].isEmpty && indentation(index) < innermostIndentation {
			innermostIndentation = indentation(index)
			guard lines[index].contains(#/^ *(?:@\w+ )*func /#), let type = lines[index].firstRange(of: "(\(parameter): ") ?? lines[index].firstRange(of: ", \(parameter): ") else { continue }
			return (index, lines[index][type.upperBound...].hasPrefix("@escaping "))
		}
		return nil
	}
}
