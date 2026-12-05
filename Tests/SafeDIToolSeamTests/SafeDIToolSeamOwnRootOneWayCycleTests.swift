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
import Testing
@testable import SafeDICore
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// A seam whose own tree holds a cycle every member of which is built one way is laid out from its node records, as a
/// production root that holds such a cycle is, and builds no tree for its code: the text equals the tree's.
struct SafeDIToolSeamOwnRootOneWayCycleTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test(arguments: OneWayCycleCell.allCases)
	mutating func generate_laysSeamOutFromNodeRecords_whenItsTreeHoldsCycleBuiltOneWay(cell: OneWayCycleCell) async throws {
		let treeOutput = try await NodeRecordsObservation.$laysOutSeamWorldRoots.withValue(false) {
			try await executeSafeDIToolTest(swiftFileContent: cell.files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		let (stream, continuation) = AsyncStream.makeStream(of: TreeFallback.self)
		var filesMade = [URL]()
		let output = try await TreeFallbackObservation.$observer.withValue(TaskLocalFunction { root, fallback in
			if root == "Seam" {
				continuation.yield(fallback)
			}
		}) {
			try await executeSafeDIToolTest(swiftFileContent: cell.files, buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
		}
		filesToDelete += filesMade
		continuation.finish()
		var fallbacks = [TreeFallback]()
		for await fallback in stream {
			fallbacks.append(fallback)
		}
		#expect(fallbacks.isEmpty, "The seam's own root built a tree: \(fallbacks)")
		#expect(output.generatedFiles == treeOutput.generatedFiles)
	}

	// MARK: Private

	private var filesToDelete: [URL]
}

/// A seam `Seam` whose tree holds a cycle every member of which is built one way.
enum OneWayCycleCell: String, CaseIterable, CustomTestStringConvertible, Sendable {
	/// `A` holds an `Instantiator<B>`, and `B` builds `A` again by value.
	case closedByValue
	/// `A` holds an `Instantiator<B>`, and `B` holds an `Instantiator<A>`.
	case closedByInstantiator
	/// `A` holds a `LazilyInstantiated<B>`, and `B` holds an `Instantiator<A>`.
	case closedByInstantiatorBeneathLazyValue

	var testDescription: String {
		rawValue
	}

	var files: [String] {
		let bProperty = switch self {
		case .closedByValue:
			"@Instantiated let a: A"
		case .closedByInstantiator:
			"@Instantiated let aBuilder: Instantiator<A>"
		case .closedByInstantiatorBeneathLazyValue:
			"@Instantiated let aBuilder: Instantiator<A>"
		}
		let bParameter = switch self {
		case .closedByValue:
			"a: A"
		case .closedByInstantiator, .closedByInstantiatorBeneathLazyValue:
			"aBuilder: Instantiator<A>"
		}
		let bAssignment = switch self {
		case .closedByValue:
			"self.a = a"
		case .closedByInstantiator, .closedByInstantiatorBeneathLazyValue:
			"self.aBuilder = aBuilder"
		}
		let aProperty = self == .closedByInstantiatorBeneathLazyValue ? "@Instantiated let b: LazilyInstantiated<B>" : "@Instantiated let bBuilder: Instantiator<B>"
		let aParameter = self == .closedByInstantiatorBeneathLazyValue ? "b: LazilyInstantiated<B>" : "bBuilder: Instantiator<B>"
		let aAssignment = self == .closedByInstantiatorBeneathLazyValue ? "self.b = b" : "self.bBuilder = bBuilder"
		return [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
				public init(token: Token, seam: Seam) {
					self.token = token
					self.seam = seam
				}

				@Instantiated let token: Token
				@Instantiated let seam: Seam
			}
			""",
			"""
			@Instantiable(generateDependencyTree: true)
			public final class Seam: Instantiable {
				public init(a: A, token: Token) {
					self.a = a
					self.token = token
				}

				@Instantiated let a: A
				@Received let token: Token
			}
			""",
			"""
			@Instantiable
			public final class Token: Instantiable {
				public init() {}
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable {
				public init(\(aParameter), token: Token) {
					\(aAssignment)
					self.token = token
				}

				\(aProperty)
				@Received let token: Token
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
				public init(\(bParameter)) {
					\(bAssignment)
				}

				\(bProperty)
			}
			""",
		]
	}
}
