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
@testable import SafeDIToolTestSupport

/// A loop of builders whose members a cycle closes on, laid out from node records: one function per member, which makes
/// its mates again where the tree did. What the code builds is checked by the value harness against 2.4.5; this suite
/// counts the functions written.
struct SafeDIToolNodeRecordsLoopMatesTests: ~Copyable {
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

	@Test(arguments: 2...6)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesFiveFunctionsForEachLoopMember_whenLoopMembersTakeTheirMatesAsCycleParameters(memberCount: Int) async throws {
		// Each member's function, its step's, the root's `_received` function of it, and the step's two: linear in the
		// members, where the tree nested the rest of the loop inside each member's function, once for each member. Of two
		// members, each step's `_received` functions read nothing of the step, which takes no parameter, so they are the
		// root's.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [],
			swiftFileContentByFilePath: ["R.swift": Self.loopOfMembersWithMates(memberCount: memberCount)],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		let file = try #require(output.generatedFiles?["R+SafeDI.swift"])
		let extensionText = try #require(file.range(of: "extension ").map { String(file[$0.lowerBound...]) })
		#expect(ConstructionText(extensionText.trimmingCharacters(in: .newlines))?.functionCount == (memberCount == 2 ? 3 : 5) * memberCount)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Growth shape a7f: `R` declares the builders of `memberCount` members, each with a `Detail` that receives the next
	/// member's builder and a `Step` that declares the next member's builder and its own.
	private static func loopOfMembersWithMates(memberCount: Int) -> String {
		var fixture = ""
		for index in 0..<memberCount {
			let next = (index + 1) % memberCount
			fixture += """
			@Instantiable
			public final class A\(index): Instantiable {
			    public init(detail: Detail\(index), stepBuilder: Instantiator<Step\(index)>) {
			        self.detail = detail
			        self.stepBuilder = stepBuilder
			    }

			    @Instantiated let detail: Detail\(index)
			    @Instantiated let stepBuilder: Instantiator<Step\(index)>
			}

			@Instantiable
			public final class Step\(index): Instantiable {
			    public init(a\(next)Builder: Instantiator<A\(next)>, a\(index)Builder: Instantiator<A\(index)>) {
			        self.a\(next)Builder = a\(next)Builder
			        self.a\(index)Builder = a\(index)Builder
			    }

			    @Instantiated let a\(next)Builder: Instantiator<A\(next)>
			    @Instantiated let a\(index)Builder: Instantiator<A\(index)>
			}

			@Instantiable
			public final class Detail\(index): Instantiable {
			    public init(a\(next)Builder: Instantiator<A\(next)>) {
			        self.a\(next)Builder = a\(next)Builder
			    }

			    @Received let a\(next)Builder: Instantiator<A\(next)>
			}


			"""
		}
		let members = (0..<memberCount).map { "a\($0)Builder" }
		fixture += """
		@Instantiable(isRoot: true)
		public final class R: Instantiable {
		    public init(\(members.enumerated().map { "\($1): Instantiator<A\($0)>" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0) = \($0)" }.joined(separator: "\n"))
		    }

		\(members.enumerated().map { "    @Instantiated let \($1): Instantiator<A\($0)>" }.joined(separator: "\n"))
		}

		"""
		return fixture
	}
}
