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

/// The checks of a world's graph against itself (`TypeFactsReport`), which every test and fuzzer graph runs on each world
/// the tool lays out (`TypeFactsReportObservation`):
///
/// 22. Two nodes share a cycle identity exactly when they share a cycle key.
/// 30. A node holds a hole beneath exactly when a hole is reachable from it along edges that are not fills.
/// 32. Oracle B: each member a variant makes again is called as the variant that each body calling the maker calls for
///     it at its edge.
///
/// `SAFEDI_TYPE_FACTS_STRICT` records an issue for each finding; `SAFEDI_TYPE_FACTS_LOG` appends a line per world.
enum TypeFactsChecks {
	/// An observer that runs the checks on each report, then hands it to `enclosingObserver`.
	static func checking(handingOn enclosingObserver: TaskLocalFunction<@Sendable (TypeFactsReport) -> Void>?) -> TaskLocalFunction<@Sendable (TypeFactsReport) -> Void> {
		TaskLocalFunction { report in
			check(report)
			enclosingObserver?(report)
		}
	}

	static func check(_ report: TypeFactsReport) {
		let result = findings(of: report)
		let environment = ProcessInfo.processInfo.environment
		if environment["SAFEDI_TYPE_FACTS_STRICT"] != nil {
			for (check, findings) in result.findingsByCheck.sorted(by: { $0.key < $1.key }) {
				for finding in findings.prefix(3) {
					Issue.record(Comment(rawValue: "Type facts check \(check), root \(report.root): \(finding)"))
				}
			}
		}
		if let path = environment["SAFEDI_TYPE_FACTS_LOG"], !path.isEmpty {
			let findings = result.findingsByCheck.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value.count)" }.joined(separator: " ")
			append("type facts \(report.root) \(findings.isEmpty ? "clean" : findings)\n", toFileAt: path)
		}
	}

	struct Result {
		var findingsByCheck = [Int: [String]]()
		/// How many comparisons each check made, so a check that never fires shows.
		var comparedByCheck = [Int: Int]()
	}

	static func findings(of report: TypeFactsReport) -> Result {
		var result = Result()
		let nodes = report.nodes
		func add(_ check: Int, _ finding: String) {
			result.findingsByCheck[check, default: []].append(finding)
		}
		func count(_ check: Int) {
			result.comparedByCheck[check, default: 0] += 1
		}
		// Checks 22 and 30 read every node; check 32 returns early from a world that makes nothing again.
		func graphChecks() {
			// Check 22. Keys compare by their bytes: Swift reads two encodings of one label as two names, which `String` equates.
			var identityByKey = [[UInt8]: Int]()
			var keyByIdentity = [Int: [UInt8]]()
			for (index, node) in nodes.enumerated() where !node.isLeaf {
				count(22)
				let key = Array(node.cycleKey.utf8)
				if let identity = identityByKey[key], identity != node.cycleKeyID {
					add(22, "node \(index) \(node.description) has identity \(node.cycleKeyID) where another of key \(node.cycleKey) has \(identity)")
				} else if let otherKey = keyByIdentity[node.cycleKeyID], otherKey != key {
					add(22, "node \(index) \(node.description) shares identity \(node.cycleKeyID) with key \(String(decoding: otherKey, as: UTF8.self))")
				}
				identityByKey[key] = node.cycleKeyID
				keyByIdentity[node.cycleKeyID] = key
			}
			// Check 30.
			var holdsHole = nodes.map { $0.kind == "hole" }
			var changed = true
			while changed {
				changed = false
				for index in nodes.indices.reversed() where !holdsHole[index] {
					for (target, edge) in zip(nodes[index].edges, nodes[index].edgeFacts) where !edge.isFill && holdsHole[target] {
						holdsHole[index] = true
						changed = true
					}
				}
			}
			for (index, node) in nodes.enumerated() {
				count(30)
				if node.holdsHoleBeneath != holdsHole[index] {
					add(30, "node \(index) \(node.description) holds a hole beneath \(node.holdsHoleBeneath) where its edges reach one \(holdsHole[index])")
				}
			}
			// Check 32.
			guard report.variantMadeAgainCalls.contains(where: { !$0.isEmpty }) else { return }
			var edgeCallersByVariant = [[Int]](repeating: [], count: report.variantCalls.count)
			for (caller, calls) in report.variantCalls.enumerated() {
				for callee in calls {
					edgeCallersByVariant[callee].append(caller)
				}
			}
			for (maker, calls) in report.variantMadeAgainCalls.enumerated() {
				let makerNode = nodes[report.variantNodes[maker]]
				for (member, callee) in zip(report.variantMadeAgain[maker], calls) {
					count(32)
					let parents = edgeCallersByVariant[maker]
					if parents.isEmpty {
						add(32, "v\(maker) of \(makerNode.description) makes again v\(callee) and no body calls it at an edge")
					}
					for parent in parents {
						let parentNode = nodes[report.variantNodes[parent]]
						for (edge, target) in parentNode.edges.enumerated() where target == member && report.variantCalls[parent][edge] != callee {
							add(32, "v\(maker) of \(makerNode.description) makes again v\(callee) of node \(member), where its parent v\(parent) calls v\(report.variantCalls[parent][edge])")
						}
					}
				}
			}
		}
		graphChecks()
		return result
	}

	/// Appends `line` to the file at `path`, creating it, for a sweep's log.
	static func append(_ line: String, toFileAt path: String) {
		let descriptor = open(path, O_WRONLY | O_APPEND | O_CREAT, 0o644)
		guard descriptor >= 0 else { return }
		defer { close(descriptor) }
		let bytes = Array(line.utf8)
		_ = bytes.withUnsafeBufferPointer { write(descriptor, $0.baseAddress, $0.count) }
	}
}
