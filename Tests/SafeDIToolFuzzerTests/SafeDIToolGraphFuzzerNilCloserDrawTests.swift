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
@testable import SafeDIToolTestSupport

/// The base corpus's draw of a loop of builders whose closer calls a function that reads a label only as `nil`, below a
/// type that forwards the label as another type (`addingLoopCloserOverNilReceiveBelowForwardedLabel`): `NilCloserReader`
/// receives `nilCloserHub` only if available as a type no declaration gives, inside the loops `NilCloserHub` closes
/// through `NilCloserReader` and `NilCloserMate`, and `NilCloserForwarder`, which `NilCloserReader` builds, forwards
/// `nilCloserHub` as the `NilCloserHub` it is. The corpora draw no `NilCloserRoot`
/// (`drawsLoopCloserOverNilReceiveBelowForwardedLabel`), so these tests switch the draw on.
struct SafeDIToolGraphFuzzerNilCloserDrawTests {
	@Test
	func baseCorpus_drawsLoopCloserOverNilReceiveBelowForwardedLabel_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		var erasedReader = 0
		var lazyRoot = 0
		var closerFirst = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = Self.source(ofSeed: seed)
			guard source.contains("_NilCloserRoot") else { continue }
			drawn += 1
			if source.contains("ErasedInstantiator<(), S\(seed)_AnyNilCloserReader>") {
				erasedReader += 1
			}
			if source.contains("LazilyInstantiated<S\(seed)_NilCloserHub>") {
				lazyRoot += 1
			}
			if Self.readerDeclaresCloserFirst(in: source, seed: seed) {
				closerFirst += 1
			}
		}
		let counts: [Int] = [drawn, erasedReader, lazyRoot, closerFirst]
		#expect(counts == [278, 126, 100, 134])
		// The roll's seeds declare `NilCloserReader`'s closer both before and after the builder of the forwarding child.
		#expect(Set(Self.rollSeeds.map { Self.readerDeclaresCloserFirst(in: Self.source(ofSeed: $0), seed: $0) }) == [true, false])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func baseCorpus_acceptsTenOrMoreDrawnGraphs_whenTheFirstThirtyDrawnSeedsAreGenerated() async throws {
		// The draw stands in for unit tests of its shape only while the tool accepts ten or more of its graphs. The first
		// thirty drawn seeds are generated, without compiling, as their corpus would generate them.
		let drawnSeeds = (0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount)).lazy.filter { Self.source(ofSeed: $0).contains("_NilCloserRoot") }.prefix(30)
		var accepted = 0
		for seed in drawnSeeds {
			let fixture = GraphFuzzerGenerator.$drawsLoopCloserOverNilReceiveBelowForwardedLabel.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed) }
			if case .accepted = try await GraphFuzzerOracle.toolOutcome(of: fixture) {
				accepted += 1
			}
		}
		#expect(accepted >= 10, "\(accepted) of the first thirty drawn graphs are accepted")
	}

	@Test(arguments: rollSeeds)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_acceptsNilCloserRoot_whenLoopCloserCallsFunctionReadingLabelOnlyAsNil(seed: UInt64) async throws {
		// Each graph's `NilCloserHub` builds `NilCloserReader` through a builder erased to `AnyNilCloserReader`; 15 and 153
		// build `NilCloserHub` lazily from the root and 18 and 819 do not, and 153 and 819 erase `NilCloserMate`'s builder
		// too. The tool accepts each graph. Without the closer handing its function only the labels it reads a value of, the
		// closer of a loop through `NilCloserReader` hands that function `NilCloserForwarder`'s `nilCloserHub` for the
		// receive it reads only as `nil`, a variant of the reader's function then reads a declaration it takes no parameter
		// of, and the tool refuses the root ("production root tree (kind notLaidOut)").
		let fixture = GraphFuzzerGenerator.$drawsLoopCloserOverNilReceiveBelowForwardedLabel.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed) }
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_NilCloserRoot"))
		let outcome = try await GraphFuzzerOracle.toolOutcome(of: fixture)
		guard case .accepted = outcome else {
			Issue.record("seed \(seed) is refused: \(outcome)")
			return
		}
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The roll's graphs are compiled and their values compared only when compile verification is enabled"), arguments: rollSeeds)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_compilesNilCloserRootWithTheValueOraclesValues_whenLoopCloserCallsFunctionReadingLabelOnlyAsNil(seed: UInt64) async throws {
		// The graphs above compile, and the base corpus's value oracle finds every mock building the values production
		// builds. The value oracle's fixture of each graph is generated, so the comparison judges something.
		let fixture = GraphFuzzerGenerator.$drawsLoopCloserOverNilReceiveBelowForwardedLabel.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed) }
		let toolRuns = try await GraphFuzzerOracle.toolRuns(of: fixture, renamings: [])
		guard case .accepted = toolRuns.firstOutcome else {
			Issue.record("seed \(seed) is refused: \(toolRuns.firstOutcome)")
			return
		}
		let compilationFailures = try await GraphFuzzerOracle.compilationFailures(of: [toolRuns])
		#expect(compilationFailures.isEmpty, "\(compilationFailures.values.map { String(describing: $0) }.joined(separator: "\n"))")
		#expect(toolRuns.valueOracle?.outcome != nil)
		let valueFailures = try await GraphFuzzerOracle.valueFailures(of: [toolRuns])
		#expect(valueFailures.isEmpty, "\(valueFailures.values.joined().map(\.details).joined(separator: "\n"))")
	}

	/// Seeds the tool refuses where a loop's closer hands the function it calls every label that function reads, even one
	/// it reads only as `nil`, rather than only the labels it reads a value of.
	private static let rollSeeds: [UInt64] = [15, 18, 153, 819]

	/// Whether `NilCloserReader` declares `nilCloserHubBuilder`, the builder that closes the loop through the hub, before
	/// `nilCloserForwarderBuilder`, the builder of the child that forwards `nilCloserHub`.
	private static func readerDeclaresCloserFirst(in source: String, seed: UInt64) -> Bool {
		guard let reader = source.range(of: "class S\(seed)_NilCloserReader") else { return false }
		let rest = source[reader.upperBound...]
		// The class's own declaration ends at its closing brace, at the start of a line.
		let declaration = rest[..<(rest.range(of: "\n}")?.lowerBound ?? rest.endIndex)]
		let closer = declaration.range(of: "@Instantiated let nilCloserHubBuilder")
		let forwarder = declaration.range(of: "@Instantiated let nilCloserForwarderBuilder")
		guard let closer, let forwarder else { return false }
		return closer.lowerBound < forwarder.lowerBound
	}

	private static func source(ofSeed seed: UInt64) -> String {
		GraphFuzzerGenerator.$drawsLoopCloserOverNilReceiveBelowForwardedLabel.withValueInItsOwnFrame(true) {
			GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
		}
	}
}
