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
@testable import SafeDIToolTestSupport

/// Release acceptance graphs whose loop of builders holds a rename of one of its members: a type receives a member's
/// builder `fulfilledByDependencyNamed:` its label, and the member receives that rename only if available. Node records
/// refused each root that builds the loop both inside and outside it (`cycleMemberBuiltTwoWays`): a rename makes no
/// function of its own for a `_received` function to call. Each root is now laid out, and the graph is accepted.
struct SafeDIToolGraphFuzzerRenamedLoopMemberTests {
	@Test(arguments: [(seed: UInt64(1_067), drawsLargeGraphs: true), (seed: UInt64(21_179_777), drawsLargeGraphs: false)])
	func generate_acceptsGraph_whenLoopMemberReceivesRenameOfItsOwnBuilderOnlyIfAvailable(seed: UInt64, drawsLargeGraphs: Bool) async throws {
		let fixture = GraphFuzzerGenerator.releaseAcceptanceFixture(forSeed: seed, features: [], drawsLargeGraphs: drawsLargeGraphs)
		// The graph draws the shape: a rename of a builder, received only if available by the type the builder builds.
		let source = fixture.swiftFileContent.joined(separator: "\n")
		#expect(source.range(of: #"@Received\(fulfilledByDependencyNamed: "t\dBuilder""#, options: .regularExpression) != nil)
		#expect(source.range(of: #"@Received\(onlyIfAvailable: true\) let t\dBuilderAlias"#, options: .regularExpression) != nil)
		let outcome = try await GraphFuzzerOracle.toolOutcome(of: fixture)
		guard case .accepted = outcome else {
			Issue.record("seed \(seed): \(outcome)")
			return
		}
	}
}
