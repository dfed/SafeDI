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

/// A name the code of a root invents, beside the labels the app's types give their values.
///
/// An app may give a value any label that does not begin with `__safeDI_`, which the macro reserves, so an invented name can
/// be spelled like a label and hide its value: the code still compiles where the types match, and hands on another
/// instance. So every name is taken here, each time apart from the names in use where it stands (`free(where:)`,
/// `GeneratedNameAllocator.claim(_:)`), and a new kind of name is a new case of `Kind`, for which
/// `generate_givesEachTypeItsOwnValues_whenLabelIsSpelledLikeInventedName` needs an app that spells it as a label.
struct InventedName {
	enum Kind: CaseIterable {
		/// The function that builds a value.
		case function
		/// The function that makes a member of a loop of builders.
		case maker
		/// The two functions that give a builder to a child of an actor, of which Swift picks one.
		case giver
		/// The functions through which an object goes into a place that an actor keeps.
		case sharer
		/// The types of the children of actors that take a builder, where there are several.
		case takers
		/// A parameter that takes a value from above a function whose body has the label for another value.
		case fromAbove
		/// A value a loop of a mock's types was entered with, where the places entered don't hide it (`TypeBodies.valuesKeptByLoops(_:)`).
		case keptByLoop
		/// What types beneath a type of a public mock get for a place that nothing in the module builds: a value a test sets for
		/// them, or else what the place holds (`TypeBody.Item.Kind.besidePlace`).
		case besidePlace
		/// A parameter of a closure that takes a value a library type hands it, where the label is in use around the closure.
		case handed
		/// The struct of values a library type hands a closure, and the values taken by themselves or captured out of it:
		/// every name that begins with this one, a number, `Instance` or both, and `_` (`isName(_:amongThoseOf:)`).
		case values
		/// A level a library type's function reads before the closure that takes it, named for the level and its member.
		case level
		/// The struct of a run of values (`SeamCarrierValues`) that a library type declares, and the name its function binds one
		/// under before it hands it to members of its levels.
		case run
	}

	/// The name of the kind `kind` for the value labeled `label`.
	init(_ kind: Kind, of label: String = "") {
		self.kind = kind
		self.label = label
	}

	let kind: Kind
	/// The label of the value the name is of, or for a level or a run what names it; empty for `values`, which is of all a
	/// closure takes, and for `giver` and `sharer`.
	let label: String

	/// The first of the name's spellings that is not taken, tried in a fixed order.
	func free(where isTaken: (String) -> Bool) -> String {
		var attempts = 0
		return free(after: &attempts, where: isTaken)
	}

	/// The first of the name's spellings after `attempts` ones, all taken, that is not taken. `attempts` is then how many come
	/// before it, so that a search for another name of the same label goes on from there.
	func free(after attempts: inout Int, where isTaken: (String) -> Bool) -> String {
		while isTaken(spelling(attempts)) {
			attempts += 1
		}
		return spelling(attempts)
	}

	/// The name's spelling after `attempt` spellings were taken.
	func spelling(_ attempt: Int) -> String {
		let number = attempt == 0 ? "" : "\(attempt + 1)"
		// A root may hold any number of functions for one label, so what tells them apart can't grow by a character with each.
		let copy = attempt < 2 ? String(repeating: "_", count: attempt) : "_\(number)"
		return switch kind {
		case .function: "\(ScopeGenerator.functionName(toBuildPropertyNamed: label))\(copy)".spelledAsJoinedIdentifier
		case .maker: "\(ReservedName.builderFunctionNamePrefix)make_\(label)\(copy)".spelledAsJoinedIdentifier
		case .giver: "\(ReservedName.builderFunctionNamePrefix)giveAway\(copy)"
		case .sharer: "\(ReservedName.builderFunctionNamePrefix)shared\(copy)"
		case .takers: "\(ReservedName.builderFunctionNamePrefix)takersOf_\(label)\(copy)".spelledAsJoinedIdentifier
		case .fromAbove: "\(label)_above\(number)".spelledAsJoinedIdentifier
		case .keptByLoop: "\(label)_unlessHidden\(number)".spelledAsJoinedIdentifier
		case .besidePlace: "\(label)_beneath\(number)".spelledAsJoinedIdentifier
		case .handed: "\(label)_handed\(number)".spelledAsJoinedIdentifier
		case .values: "values\(String(repeating: "_", count: attempt))"
		case .level: "\(label)\(number)".spelledAsJoinedIdentifier
		case .run: "\(label)\(String(repeating: "_", count: attempt))"
		}
	}

	/// Whether `name` is one of the names that begin with `values`, a spelling of the kind `values`: that name, or that name,
	/// the number of a run of values and `Instance`, where it has them, and a label after an underscore.
	///
	/// Two whole names are the same where their spellings are, since every label and every invented name is spelled as
	/// `spelledAsIdentifier` spells it. A part of a name is read here alone, without the backticks a raw identifier such as
	/// `` `values_my leaf` `` begins with.
	static func isName(_ name: String, amongThoseOf values: String) -> Bool {
		let name = name.spelledWithoutBackticks
		guard name.hasPrefix(values) else { return false }
		var rest = name.dropFirst(values.count).drop(while: \.isNumber)
		if rest.hasPrefix("Instance") {
			rest = rest.dropFirst("Instance".count)
		}
		return rest.isEmpty || rest.hasPrefix("_")
	}
}

extension GeneratedNameAllocator {
	/// Claims the first free spelling of `name`.
	mutating func claim(_ name: InventedName) -> String {
		claim(name.spelling(0), spelling: name.spelling)
	}
}
