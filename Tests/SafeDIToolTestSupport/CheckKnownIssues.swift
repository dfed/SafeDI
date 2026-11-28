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

import Testing

/// The issues a check records that are known. Each entry names one graph fuzzer seed, the check, the one kind of issue
/// it masks, and why; a root of that seed's graph is one whose name begins `S<seed>_`. An issue of another kind, or of
/// another check, stays an issue, and a listed root that the check judges without recording its kind is reported as
/// stale, so an entry is deleted once its fix lands. Each entry's owner deletes it.
enum CheckKnownIssues {
	struct Entry {
		let seed: UInt64
		let check: Check
		let kind: String
		let reason: String
	}

	enum Check: String {
		case unpassableCycleLabels = "UnpassableCycleLabelChecks"
	}

	static let entries: [Entry] = [
		// Owner: the cycle fold, which deletes this entry.
		Entry(
			seed: 1201,
			check: .unpassableCycleLabels,
			kind: "CYCLE-FUNCTION-PARAMETERS",
			reason: "2.4.5’s: a mock of S1201_T1 with no fill. T1 is built for anyT1Builder, an ErasedInstantiator of T2? to AnyT1 that T0 declares, and forwards t2: T2?; the facts find that T3, beneath it through t3Builder, takes anyT1Builder and t2, both beneath T1 and beneath nothing. TypeFactsUnpassableCycleLabels skips calls only inside a fill.",
		),
	]

	/// Judges one root of `check`: records `comment` when `fails`, as a known issue where an entry lists the root's seed
	/// for the kind, and records a stale entry where one lists it and the check does not fail.
	static func judge(_ root: String, of check: Check, kind: String, fails: Bool, _ comment: @autoclosure () -> Comment) {
		let entry = entries.first { $0.check == check && $0.kind == kind && root.hasPrefix("S\($0.seed)_") }
		switch (fails, entry) {
		case let (true, .some(entry)):
			withKnownIssue(Comment(rawValue: "Seed \(entry.seed): \(entry.reason)")) {
				Issue.record(comment())
			}
		case (true, .none):
			Issue.record(comment())
		case let (false, .some(entry)):
			Issue.record(Comment(rawValue: "The known \(kind) issue of seed \(entry.seed) in \(check.rawValue) is stale: \(root) no longer records it. Delete its entry."))
		case (false, .none):
			break
		}
	}
}
