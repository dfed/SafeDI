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

/// How a closing place in a function of a public mock's loop uses the re-entries the function holds (`LoopReentryPlan`):
/// what it tries before it enters a function of the loop afresh, and which re-entries it hands that function. `nil` for
/// every other closing place.
struct ReentryUse: Sendable {
	/// A re-entry as a body reads it.
	struct Reentry: Sendable {
		let name: String
		var zzRewraps = false
		/// What the re-entry is handed, where it is a closure (`LoopReentryPlan.labelsHanded`).
		var labelsHanded = [HandedLabel]()

		var reads: [PlaceRead] {
			[PlaceRead(reentryValueNamed: name)] + labelsHanded.compactMap(\.read)
		}
	}

	/// A label a re-entry is handed.
	struct HandedLabel: Sendable {
		/// What the body reads for it, or `nil` where nothing answers it.
		let read: PlaceRead?
		/// The type the re-entry takes it as.
		let type: TypeDescription
	}

	/// When the place hands a function a re-entry it takes.
	enum Condition: Sendable {
		/// Where the body lacks the re-entry of this name.
		case missing(String)
		/// Where the body's value of this name, which says it lacks several, holds.
		case holds(String)

		var spelled: String {
			switch self {
			case let .missing(name): "\(name) == nil"
			case let .holds(name): name
			}
		}

		var name: String {
			switch self {
			case let .missing(name), let .holds(name): name
			}
		}
	}

	/// The re-entry the binding tries first.
	var tried: Reentry?
	/// The name of the value tried next: of the loop's second function, which takes no builder value, where the body may
	/// hold the re-entries that function takes (`bindsWhereHeld`).
	var valueOfSecondFunction: String?
	/// The names of the re-entries the place needs to be there, where it binds `valueOfSecondFunction`: the binding is `nil`
	/// where the body lacks one. Empty for every other place.
	var bindsWhereHeld = [String]()
	/// The name of a re-entry where the binding is `nil` too if the body has it: a constant's, which is built as it is bound.
	var bindsWhereMissing: String?
	/// When the place hands on each re-entry its function takes only beside the lack of others, by the parameter's label.
	var conditions = [String: Condition]()
	/// The labels of the re-entries the place hands `nil` because the body always holds one beside which they are unneeded.
	var labelsUnneeded = Set<String>()
	/// Set where the place binds the function's own re-entry: the labels the re-entry is handed, each the parameter of the
	/// closure that makes the wrapper.
	var labelsReentryTakes: [Property]?

	/// What the place reads besides what it hands the function.
	var reads: [PlaceRead] {
		let names = [valueOfSecondFunction, bindsWhereMissing].compactMap(\.self) + bindsWhereHeld + conditions.sorted { $0.key < $1.key }.map(\.value.name)
		return (tried?.reads ?? []) + names.map(PlaceRead.init(reentryValueNamed:))
	}

	/// What tells two uses apart, as their places' classes are told apart (`TypeKeyLayout.statementPart(_:parts:)`).
	var structuralKey: String {
		let labelsHanded = tried?.labelsHanded.map { "\($0.read?.label ?? "nil") as \($0.type.asSource)" } ?? []
		let conditions = conditions.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value.spelled)" }
		let labelsReentryTakes = labelsReentryTakes.map { ["binds"] + $0.map(\.asSource) } ?? []
		let names = [tried?.name ?? "", valueOfSecondFunction ?? "", bindsWhereMissing ?? ""]
		return ([names, labelsHanded, bindsWhereHeld, conditions, labelsUnneeded.sorted(), labelsReentryTakes] as [[String]])
			.map { $0.joined(separator: ",") }
			.joined(separator: "|")
	}
}

extension PlaceRead {
	/// The read of a re-entry, or of a value made of the re-entries a body holds, by its name.
	init(reentryValueNamed name: String) {
		self.init(argumentLabel: name, label: name, property: Property(label: name, typeDescription: .optional(.simple(name: name))), source: .binding(label: name))
	}
}

/// A value the body of a public mock's function binds only for the calls of its loop's functions that read it.
enum LoopFunctionValue: Sendable {
	/// A builder value, with the expression that makes it: where one call alone reads it, and that call tries a re-entry
	/// first, it is made in the branch that enters the function afresh, so that no member of a user's builder is called for
	/// a call that enters nothing.
	case madeWhereRead(String)
	/// The struct of a run of a carrier level's values, which the builder value after it reads.
	case run
}
