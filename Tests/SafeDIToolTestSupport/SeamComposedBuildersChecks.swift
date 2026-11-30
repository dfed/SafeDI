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
@testable import SafeDIToolLibrary

extension SeamComposedBuildersComparison {
	/// The parts the builders shaped from the seam's facts hold otherwise than the tree's, each by name: those a signature
	/// stores compared byte for byte as a `.safedi` file writes them, the rest by their description.
	var differingParts: [String] {
		func bytes(of value: some BinaryCodable) -> [UInt8] {
			var writer = BinaryWriter.writingStringsInline()
			value.write(to: &writer)
			return writer.encoded
		}
		var parts = [String]()
		if bytes(of: tree.holes) != bytes(of: facts.holes) {
			parts.append("holes")
		}
		if bytes(of: tree.builders) != bytes(of: facts.builders) {
			parts.append("builders")
		}
		if bytes(of: tree.scopeEnums) != bytes(of: facts.scopeEnums) {
			parts.append("scopeEnums")
		}
		if tree.builderLabelByHole != facts.builderLabelByHole {
			parts.append("builderLabelByHole")
		}
		if String(describing: tree.callRoutes) != String(describing: facts.callRoutes) {
			parts.append("callRoutes")
		}
		if String(describing: tree.routeMembers) != String(describing: facts.routeMembers) {
			parts.append("routeMembers")
		}
		return parts
	}

	/// Appends one tab-separated line to the file `SAFEDI_SEAM_COMPOSED_REPORT` names, when it names one: the test, the seam,
	/// and the parts that differ, or `=` where none does. The composed gate of the signature shaped without the tree, a
	/// report until every seam's line is `=`.
	func appendReportLine(seamType: TypeDescription) {
		guard let path = ProcessInfo.processInfo.environment["SAFEDI_SEAM_COMPOSED_REPORT"], !path.isEmpty else { return }
		let parts = differingParts
		let line = [Test.current?.name ?? "", seamType.asSource, parts.isEmpty ? "=" : parts.joined(separator: ",")].joined(separator: "\t") + "\n"
		// Opened to append, so that the lines of tests running at once never overwrite each other.
		let descriptor = open(path, O_WRONLY | O_APPEND | O_CREAT, 0o644)
		guard descriptor >= 0 else { return }
		let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
		try? handle.write(contentsOf: Data(line.utf8))
		appendDetail(ofParts: parts, seamType: seamType)
	}

	/// Appends, to the file `SAFEDI_SEAM_COMPOSED_DETAIL` names, the first differing element of each part that differs, the
	/// tree's then the facts', for reading a class of the composed gate.
	private func appendDetail(ofParts parts: [String], seamType: TypeDescription) {
		guard let path = ProcessInfo.processInfo.environment["SAFEDI_SEAM_COMPOSED_DETAIL"], !path.isEmpty, !parts.isEmpty else { return }
		func firstDifference(_ tree: [some Any], _ facts: [some Any]) -> String {
			let treeLines = tree.map { String(describing: $0) }
			let factsLines = facts.map { String(describing: $0) }
			guard let index = zip(treeLines, factsLines).enumerated().first(where: { $0.element.0 != $0.element.1 })?.offset else {
				return "counts \(treeLines.count) / \(factsLines.count)"
			}
			return "at \(index)\n  tree:  \(treeLines[index])\n  facts: \(factsLines[index])"
		}
		var text = "== \(Test.current?.name ?? "") \(seamType.asSource)\n"
		for part in parts {
			let difference = switch part {
			case "holes": firstDifference(tree.holes, facts.holes)
			case "builders": firstDifference(tree.builders, facts.builders)
			case "scopeEnums": firstDifference(tree.scopeEnums, facts.scopeEnums)
			case "callRoutes": firstDifference(tree.callRoutes, facts.callRoutes)
			case "routeMembers": firstDifference(tree.routeMembers, facts.routeMembers)
			default: firstDifference(tree.builderLabelByHole, facts.builderLabelByHole)
			}
			text += "\(part) \(difference)\n"
		}
		let descriptor = open(path, O_WRONLY | O_APPEND | O_CREAT, 0o644)
		guard descriptor >= 0 else { return }
		let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
		try? handle.write(contentsOf: Data(text.utf8))
	}
}
