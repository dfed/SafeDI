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

/// Census only (the everything copy): runs each graph of a corpus through the tool once, as the fuzzer's first run does,
/// so that `FallbackCensus` records the fallbacks of its build. `CENSUS_FEATURES` names the corpus's features
/// (comma-separated raw values, empty for the base corpus), `CENSUS_SEEDS` the seed range `start..<end`.
struct SafeDIToolFallbackCensusTests {
	@Test
	func census_runsEveryGraphOnce_whenCensusIsNamed() async throws {
		let environment = ProcessInfo.processInfo.environment
		guard environment["SAFEDI_FALLBACK_CENSUS"] != nil, let seedRange = environment["CENSUS_SEEDS"] else { return }
		let bounds = seedRange.components(separatedBy: "..<").compactMap { UInt64($0) }
		let features = Set((environment["CENSUS_FEATURES"] ?? "").split(separator: ",").compactMap { GraphFuzzerGeneratorFeature(rawValue: String($0)) })
		let seeds = environment["CENSUS_SEED_LIST"].map { $0.split(separator: ",").compactMap { UInt64($0) } } ?? Array(bounds[0]..<bounds[1])
		let concurrency = Int(environment["CENSUS_CONCURRENCY"] ?? "3") ?? 3
		try await withThrowingTaskGroup(of: Void.self) { group in
			var next = 0
			func addNext() {
				guard next < seeds.count else { return }
				let seed = seeds[next]
				next += 1
				group.addTask {
					let fixture = GraphFuzzerGenerator.fixture(forSeed: seed, features: features)
					_ = try? await GraphFuzzerOracle.toolRun(of: fixture)
				}
			}
			for _ in 0..<concurrency {
				addNext()
			}
			while try await group.next() != nil {
				addNext()
			}
		}
	}
}
