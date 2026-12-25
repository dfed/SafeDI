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
	func bound(_ value: String, at call: TypeCodeCall) -> String
	/// The names that begin as each function's name does and that what stands around the functions declares or spells: no
	/// function, which is named for a property's label, takes one.
	var namesAroundFunctions: Set<String> { get }
	/// Whether the form may give `name`, which begins as each function's name does, to a local that a call of a function may
	/// follow: a function whose property's label spells it is named apart.
	func mayNameLocal(_ name: String) -> Bool
}

extension TypeCodeForm {
	var namesAroundFunctions: Set<String> {
		[]
	}

	func mayNameLocal(_: String) -> Bool {
		false
	}

	func bound(_ value: String, at _: TypeCodeCall) -> String {
		value
	}
}

/// The form of code whose items a test may override.
protocol OverridableTypeCodeForm: TypeCodeForm {
	/// Whether a test overrides what `call` builds, as a condition the caller’s function evaluates, or `nil` where none can.
	func isOverridden(at call: TypeCodeCall) -> String?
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

		var spelled: String {
			"\(label): \(value)"
		}
	}

	let target: ConstructionTarget
	let arguments: [Argument]
	/// The type the construction is wrapped in the eraser of.
	let erasedType: TypeDescription?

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
