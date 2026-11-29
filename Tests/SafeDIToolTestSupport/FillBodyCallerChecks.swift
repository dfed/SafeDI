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

/// The shared bodies of seam and public mock fills a generated file declares (`ReservedName.fillBodyFunctionName(hash:)`)
/// that fewer than two fills call: a root declares a fill's body as a function of its own only where two or more of its
/// fills call it, and writes a body one fill calls in that fill, as a fill that shares no body writes it. Each name is
/// counted in each file: every declaration of it, one per root that declares it, must be called at least twice.
enum FillBodyCallerChecks {
	static let declarationPrefix = "func __safeDI_fillBody_"

	/// Each body declared in `generatedFiles` that its file calls fewer than twice per declaration, as
	/// `<file>: <name> declared <n>, called <m>`, in file then name order.
	static func bodiesCalledFewerThanTwice(in generatedFiles: [String: String]) -> [String] {
		var findings = [String]()
		for (fileName, content) in generatedFiles.sorted(by: { $0.key < $1.key }) {
			var declarationCountByName = [String: Int]()
			var remaining = content[...]
			while let range = remaining.range(of: declarationPrefix) {
				let nameStart = content.index(range.lowerBound, offsetBy: "func ".count)
				let nameEnd = content[nameStart...].firstIndex(of: "(") ?? content.endIndex
				declarationCountByName[String(content[nameStart..<nameEnd]), default: 0] += 1
				remaining = content[nameEnd...]
			}
			for (name, declarationCount) in declarationCountByName.sorted(by: { $0.key < $1.key }) {
				let callCount = content.components(separatedBy: "\(name)(").count - 1 - declarationCount
				if callCount < 2 * declarationCount {
					findings.append("\(fileName): \(name) declared \(declarationCount), called \(callCount)")
				}
			}
		}
		return findings
	}
}
