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

/// What the code of a root adds to the functions of the types it builds, and how it spells each construction. `RootCode`
/// decides everything else, so what a form adds never changes what a type binds or reads.
protocol TypeCodeForm {
	/// What the function of the body of the index `body` takes after what it reads from above.
	func parameters(ofBody body: Int) -> [Property]
	/// What `call` hands those parameters.
	func arguments(of call: TypeCodeCall) -> [TypeConstruction.Argument]
	/// What the caller's function writes before the item `call` builds.
	func lines(before call: TypeCodeCall) -> [String]
	/// How the function of the body of the index `body` constructs the type with `construction`: the lines it writes before,
	/// and the value it returns after them.
	func returning(_ construction: TypeConstruction, fromFunctionOfBody body: Int) -> (linesBefore: [String], value: String)
	/// How `construction`, of the type of the body of the index `body`, is spelled in place at `call`.
	func spelled(_ construction: TypeConstruction, ofBody body: Int, inPlaceAt call: TypeCodeCall) -> String
	/// How `value`, which `call` builds, is spelled where it is bound.
	/// `wrapper` is the type it is wrapped in where that isn’t the property’s.
	func bound(_ value: String, at call: TypeCodeCall, wrappedIn wrapper: TypeDescription?) -> String
	/// How the item at `spot` of the body of the index `body` is spelled where a builder of the root's may build it in place
	/// of `value`; `nil` where none does.
	func built(_ value: String, atPlace spot: Int, ofBody body: Int, wrappedIn wrapper: TypeDescription?) -> String?
	/// The names of what the root takes and its functions read by name, which no function of its own is named.
	var namesRead: Set<String> { get }
	/// What the library call of the body of the index `body` hands the called library for `builder`, given `level`, the
	/// carrier the call's own fills make.
	func handed(_ level: String, for builder: TypeBody.BuilderArgument, ofBody body: Int) -> String
	/// What a closure that takes the place of the call is handed for `builder`, given `fill`, the call of the function of its
	/// one fill; `nil` where no closure takes its place.
	func handedToClosureInPlaceOfCall(for builder: TypeBody.BuilderArgument, ofBody body: Int, calling fill: () -> (value: String, forwardsValue: Bool)?) -> String?
	/// The names that begin as each function's name does and that what stands around the functions declares or spells: no
	/// function, which is named for a property's label, takes one.
	/// Each set is asked in turn, never copied for a root.
	var namesAroundFunctions: [Set<String>] { get }
	/// Whether the form may give `name`, which begins as each function's name does, to a local that a call of a function may
	/// follow: a function whose property's label spells it is named apart.
	func mayNameLocal(_ name: String) -> Bool
	/// Whether the function of an `actor` that a loop of types builds again may read a level that isn’t `Sendable` before the
	/// closure of a wrapper that needs it.
	var readsPlainLevelsBeforeWrappersOfActorsInLoops: Bool { get }
	/// Whether the root’s function takes places’ builders and constructs the root’s type itself, as a public mock’s does, and
	/// doesn’t call `self.init`. Swift 6.2 checks what an `actor`’s initializer is handed only where another function calls it.
	var constructsTypeOfRoot: Bool { get }
	/// What says that no test set the override of what `call` builds; `nil` where the form has no such override.
	func conditionOfUnsetOverride(at call: TypeCodeCall) -> String?
	/// What the body of the index `body` hands on of the value of the number `value`, which its loop keeps
	/// (`TypeBodies.valuesKeptByLoops(_:)`).
	func valueHandedOn(_ value: Int32, fromBody body: Int) -> ValueHandedOnInLoop
}

/// What a function in a loop hands readers outside the loop of a value that the loop keeps.
enum ValueHandedOnInLoop: Equatable {
	/// The value that the loop was entered with.
	case asEntered
	/// Nothing: a type hides the value on every way to the function.
	case nothing
	/// The value, or nothing where `condition` holds.
	case unless(condition: String)
}

extension TypeCodeForm {
	var namesAroundFunctions: [Set<String>] {
		[]
	}

	func mayNameLocal(_: String) -> Bool {
		false
	}

	var readsPlainLevelsBeforeWrappersOfActorsInLoops: Bool {
		true
	}

	var constructsTypeOfRoot: Bool {
		false
	}

	func conditionOfUnsetOverride(at _: TypeCodeCall) -> String? {
		nil
	}

	func valueHandedOn(_: Int32, fromBody _: Int) -> ValueHandedOnInLoop {
		.asEntered
	}

	func bound(_ value: String, at _: TypeCodeCall, wrappedIn _: TypeDescription?) -> String {
		value
	}

	func built(_: String, atPlace _: Int, ofBody _: Int, wrappedIn _: TypeDescription?) -> String? {
		nil
	}

	var namesRead: Set<String> {
		[]
	}

	func handed(_ level: String, for _: TypeBody.BuilderArgument, ofBody _: Int) -> String {
		level
	}

	func handedToClosureInPlaceOfCall(for _: TypeBody.BuilderArgument, ofBody _: Int, calling _: () -> (value: String, forwardsValue: Bool)?) -> String? {
		nil
	}
}

/// A call one body makes of another, by the caller's index among the module's bodies and the call's among the caller's.
struct TypeCodeCall: Hashable {
	let caller: Int
	let call: Int32
}

/// The construction of a type: the function that is called and its arguments in the order its function takes them.
struct TypeConstruction {
	struct Argument {
		/// The label, spelled as a call spells it.
		let label: String
		let value: String
		/// What the closure that takes the construction's place is handed in place of `value`, where that differs.
		var valueInItsPlace: String?

		var spelled: String {
			"\(label): \(value)"
		}
	}

	let target: ConstructionTarget
	let arguments: [Argument]
	/// The type the construction is wrapped in the eraser of.
	let erasedType: TypeDescription?

	/// The construction with `argument` after its others.
	func adding(_ argument: Argument) -> Self {
		TypeConstruction(target: target, arguments: arguments + [argument], erasedType: erasedType)
	}

	var expression: Expression {
		let construction = Expression.construction(target, arguments: arguments.map(\.spelled).joined(separator: ", "))
		return erasedType.map { .erasure(construction, as: $0) } ?? construction
	}
}

/// A production root's form: nothing is added, and each type is constructed as it is.
struct ProductionTypeCodeForm: TypeCodeForm {
	func parameters(ofBody _: Int) -> [Property] {
		[]
	}

	func arguments(of _: TypeCodeCall) -> [TypeConstruction.Argument] {
		[]
	}

	func lines(before _: TypeCodeCall) -> [String] {
		[]
	}

	func returning(_ construction: TypeConstruction, fromFunctionOfBody _: Int) -> (linesBefore: [String], value: String) {
		([], construction.expression.spelled)
	}

	func spelled(_ construction: TypeConstruction, ofBody _: Int, inPlaceAt _: TypeCodeCall) -> String {
		construction.expression.spelled
	}
}
