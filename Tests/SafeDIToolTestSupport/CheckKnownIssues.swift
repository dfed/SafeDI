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
/// it masks, and why; what the check judges is of that seed's graph where it names one of the graph's types, `S<seed>_`
/// or, under the rename oracle, `Z<seed>_`. An issue of another kind, or of another check, stays an issue. A check that
/// judges each root once reports a listed root it judges without recording the kind as stale, so the entry is deleted
/// once its fix lands; a check that judges each call of a plan judges passing calls of the seed too, so it reports no
/// stale entry, and its owner deletes the entry with the fix. Each entry's owner deletes it.
enum CheckKnownIssues {
	struct Entry {
		let seed: UInt64
		let check: Check
		let kind: String
		/// What the check judges that records the issue, exactly, where the check judges each root once: its other roots
		/// of the seed pass and are no stale entry. `nil` takes whatever names the seed.
		var judged: Set<String>?
		let reason: String

		func lists(_ judgedText: String) -> Bool {
			if let judged {
				judged.contains(judgedText)
			} else {
				// The rename oracle's runs name a seed's types with `Z` and `A` for `S`.
				judgedText.contains("S\(seed)_") || judgedText.contains("Z\(seed)_") || judgedText.contains("A\(seed)_")
			}
		}
	}

	enum Check: String {
		case unpassableCycleLabels = "UnpassableCycleLabelChecks"
		case planFactsKey = "PlanFactsKeyChecks"
		case nodeRecords = "NodeRecordsChecks"

		/// Whether the check judges each root once, so that a listed root it judges without the issue is stale.
		var judgesEachRootOnce: Bool {
			switch self {
			case .unpassableCycleLabels: true
			case .planFactsKey: false
			// Node records judge only roots whose records differ, so a passing root is never judged and no entry goes stale.
			case .nodeRecords: false
			}
		}
	}

	static let entries: [Entry] = [
		// Owner: C3’s registration of seed 16 (S16), accepted for 2.4.6 as a 2.4.5 defect that 2.4.6 fixes; the entry goes
		// with the tree’s mock walk in 2.4.7.
		Entry(
			seed: 16,
			check: .nodeRecords,
			kind: "other",
			judged: ["BadgeCycleHost", "S16_Root0", "S16_Root1"],
			reason: "Entry 78. The tree’s mock walk, as 2.4.5’s, hands a cycle’s function a lazy wrapper’s instance, so building the function’s type makes the wrapped value; node records hand the wrapper, as production does (SafeDIToolNodeRecordsMockLazyTests’ BadgeCycleHost, and the base corpus’s S16_Root0 and S16_Root1, where 2.4.5 makes S16_T5 before S16_T1 when the overridden builder builds S16_T3).",
		),
		// Owner: derisk (fact 1). Text only, which no longer gates a release (ruling of 2026-12-03); the entries go with the
		// tree's comparison.
		Entry(
			seed: 300,
			check: .nodeRecords,
			kind: "other",
			reason: "Base corpus: S300_T0's erased rename only if available of `t0` is answered apart by its two calls, one beneath S300_T1's forwarded `t0` and one beneath a root that declares none. The tree lays the function out once per call; node records lay it out once, taking `t0` as an optional parameter the second call passes `nil`, so their record of the rename reads `t0` where the tree's binds `nil`. The values and their order are the tree's and 2.4.5's (the corpus's value oracles pass).",
		),
		Entry(
			seed: 472,
			check: .nodeRecords,
			kind: "other",
			reason: "Base corpus: as seed 300's, for the renames only if available `t2BuilderAliasAlias` and `t7BuilderAliasAlias`, which node records read from an optional parameter where the tree binds `nil`. The values and their order are the tree's and 2.4.5's (the corpus's value oracles pass).",
		),
		// Owner: the facts core, which fixes it before declaresLoopOfBuilders lifts and deletes this entry.
		Entry(
			seed: 4_636,
			check: .planFactsKey,
			kind: "body",
			reason: "The plan/facts body comparison runs on roots refused as declaresLoopOfBuilders, where the facts give a loop member’s rebuilt erased builder a second variant.",
		),
		// Owner: seam calls, whose seam call record fix deletes this entry on the next train.
		Entry(
			seed: 1_902,
			check: .nodeRecords,
			kind: "holdsCall",
			reason: "Seam corpus: node records hold a seam call at root.t1Builder of S1902_Root0 and S1902_Root1 where the tree’s records hold none. Only the observer sees it: the generated text equals the tree’s and 2.4.5’s. The record comes back in line with loops’ redo of the seam call layout.",
		),
	]

	/// Judges one root, or one call, of `check`, described by `judged`: records `comment` when `fails`, as a known issue
	/// where an entry lists the seed `judged` names for the kind, and records a stale entry where one lists it, the check
	/// judges each root once, and it does not fail.
	static func judge(_ judged: String, of check: Check, kind: String, fails: Bool, _ comment: @autoclosure () -> Comment) {
		let entry = entries.first { $0.check == check && $0.kind == kind && $0.lists(judged) }
		switch (fails, entry) {
		case let (true, .some(entry)):
			withKnownIssue(Comment(rawValue: "Seed \(entry.seed): \(entry.reason)")) {
				Issue.record(comment())
			}
		case (true, .none):
			Issue.record(comment())
		case let (false, .some(entry)) where check.judgesEachRootOnce:
			Issue.record(Comment(rawValue: "The known \(kind) issue of seed \(entry.seed) in \(check.rawValue) is stale: \(judged) no longer records it. Delete its entry."))
		case (false, _):
			break
		}
	}
}
