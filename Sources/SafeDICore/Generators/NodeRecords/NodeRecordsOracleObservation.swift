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

/// What a test learns of the oracle that compares code laid out from node records with code laid out another way (no
/// comparison with the walk is left, so a root taken without an exemption is never compared): every place that takes a root's code from records says so (`Event.taken`), and every comparison says it ran, also
/// where the texts are equal (`Event.compared`). A comparison that reports only differences cannot tell "compared and
/// equal" from "never compared", which is how a public mock laid out from records once read as no difference at all; a
/// count of both events can. The test support fails a test where a root is taken with no exemption and never compared.
/// Nothing is emitted in a run no test observes.
public enum NodeRecordsOracleObservation {
	/// Handed each event, where set. Only a test sets it.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (Event) -> Void>?

	public enum Event: Sendable, Hashable {
		/// A root's code was taken from node records, a clean world or a per-type plan on `path`. A root taken with an
		/// exemption owes no comparison; one taken without owes a comparison with the walk.
		case taken(root: String, path: TakenPath, exemption: Exemption?)
		/// A root's code from records was compared with code that came from `against`, whatever the comparison found.
		case compared(root: String, against: ComparedAgainst)
	}

	/// Where a root's code is taken from records.
	public enum TakenPath: String, Sendable, Hashable, CaseIterable {
		/// A mock root laid out from its records inside the walk's lowering (`MockLowering+Walk.swift`).
		case mockWalk
		/// A mock root left unbuilt, laid out from its records (`MockLowering+UnbuiltTree.swift`).
		case mockUnbuilt
		/// A mock root laid out in a clean world (`MockLowering+NodeRecords.swift`).
		case mockCleanWorld
		/// A production root laid out from its records (`plannedRootCode`'s `.nodeRecords`).
		case productionNodeRecords
		/// A production root laid out from the per-type plan of its cycles (`plannedRootCode`'s `.perType`).
		case perTypePlan
	}

	/// Why a root taken from records owes no comparison with the walk. Each case is counted and printed, so
	/// an exempt class is never an absent event.
	public enum Exemption: String, Sendable, Hashable, CaseIterable {
		/// The layout calls homes, whose text the tree restores only with the homes' claims.
		case callsHomes
		/// The root is past the tree limit, so no tree exists to compare with.
		case pastTreeLimit
		/// The text differs from the tree's by a difference the instructions state, compared by its own observers.
		case statedDifferenceFromTree
		/// A production root laid out from its node records, which no tree is built beside: the values its code builds,
		/// against the last release's, and the compile checks stand in for a comparison with a tree.
		case checkedByValuesAndCompiles
	}

	/// What code from records was compared with.
	public enum ComparedAgainst: String, Sendable, Hashable, CaseIterable {
		/// The same root's world built whole, laid out from records too.
		case worldBuiltWhole
	}

	/// Hands `event` to the observer, where a test set one (read only where a test binds observers, `TestObservation`).
	static func report(_ event: Event) {
		if TestObservation.bindsObservers {
			observer?(event)
		}
	}
}
