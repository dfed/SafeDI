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

/// What the function that builds a type holds, for every root that builds it: what it binds, in build order, what it reads
/// and calls, and what it reads from above. A type has one body, and a second where a `@Sendable` function builds it.
///
/// Everything here depends on the module's declarations alone. What a root adds, whether its calls have a value for each
/// read from above and in which form, is the root's (`RootReads`).
struct TypeBody: Sendable {
	/// A value read by a label and a type, in any form of it that gives the value: the value itself, or the instance of a
	/// lazy wrapper of it.
	struct ReadValue: Hashable, Sendable {
		/// The property, its type unwrapped.
		let property: Property
		/// Whether a declaration of the optional type gives the value too: a read only if available, or of an optional.
		let acceptsOptional: Bool
	}

	/// One property the body binds.
	struct Item: Sendable {
		enum Kind: Sendable {
			/// Built by the body of the given index, by the call of the given index.
			case built(body: Int32, call: Int32, isErased: Bool)
			/// Another property under a new name, by the read of the given index.
			case alias(of: Property, read: Int32, isErased: Bool, reference: String)
			/// `nil`: a type only if available whose own tree cannot be built here.
			case unavailable
		}

		let property: Property
		let kind: Kind
		/// The dependency of the type the item binds, by its position in the type's declaration.
		let dependency: Int32
		/// The loop of builders the item is a member of, by the position of the loop's first member, or -1.
		let loop: Int32
		/// The position of the next member of the item's loop, or -1 where it is the last or in none.
		var nextInLoop: Int32 = -1
	}

	/// What a read finds where it is made.
	enum Answer: Equatable, Sendable {
		/// The body's item of the index, bound before the read.
		case item(Int32)
		/// The loop member of the index, made again at the read.
		case made(Int32)
		/// The body's forwarded property of the index.
		case forwarded(Int32)
		/// What the body itself reads from above, by the row's index.
		case row(Int32)
		/// What the loop of calls the body is in reads from above, by the row of the loop's value (`TypeBody.loopValue`).
		case loop(Int32)
		/// `nil`: the nearest declaration is bound after the read, which takes a value only if available: a read that
		/// needs one is an error before any body is made (`validateChildrenDoNotRequireEachOther`).
		case nothing
	}

	/// A read, with what answers it.
	struct Read: Sendable {
		/// The item the read is made for, or the number of items where the type's own initializer reads.
		let spot: Int32
		let value: Int32
		/// How the read spells the value (`TypeBodies.spellings`).
		let spelling: Int32
		let isRequired: Bool
		/// The dependency of the type the read is made for, by its position in the type's declaration.
		let dependency: Int32
		var answer = Answer.nothing
		var form = ReadForm()
	}

	/// A call of a type's body, for the item it builds.
	struct Call: Sendable {
		let spot: Int32
		let body: Int32
		/// What answers each row of the body called, by the row's index, and in which form.
		var answers = [Answer]()
		var forms = [ReadForm]()
		/// What answers each row of the value of the loop the call enters, and in which form: empty for a call that stays in its
		/// loop, which hands the value on whole, and for one of a body in no loop.
		var loopAnswers = [Answer]()
		var loopForms = [ReadForm]()
		/// Whether the call is written inside a `@Sendable` function or closure of the caller, which captures what it hands.
		var isInSendableFunction = false
		/// Whether the type is constructed where the item is bound, with no function: a constant of a type that binds nothing
		/// and is forwarded nothing.
		var isInPlace = false
	}

	/// What the body, or a body it calls, reads and no item of the body answers.
	struct Row: Sendable {
		let value: Int32
		/// The most explicit spelling of the value among the reads beneath the row (`TypeBodies.spellings`).
		var spelling: Int32
		var isRequired: Bool
		/// Whether a `@Sendable` function or closure in or beneath the body captures the value.
		var isCaptured = false
	}

	/// A row's use by one call: the body that makes the call, the call's index there, and the row it answers, of the called
	/// body or of the value of the loop that is in.
	struct RowUse: Sendable {
		let body: Int32
		let call: Int32
		let target: Int32
		let row: Int32
	}

	/// A row's use by a read: the body that reads, and the read's index there.
	struct RowRead: Sendable {
		let body: Int32
		let read: Int32
	}

	/// The value the bodies of one loop of calls hand each other: it binds nothing, and its rows are what they read from
	/// above and none of them declares.
	init(ofLoopOf member: TypeBody) {
		scope = member.scope
		isSendable = member.isSendable
		isRoot = false
		isLoopValue = true
		forwarded = []
		forwardedDependencies = []
		isInLoopOfCalls = true
	}

	init(scope: ConstructionScope, isSendable: Bool, isRoot: Bool) {
		self.scope = scope
		self.isSendable = isSendable
		self.isRoot = isRoot
		isLoopValue = false
		let dependencies = scope.instantiable.dependencies
		forwardedDependencies = isRoot ? [] : dependencies.indices.filter { dependencies[$0].source == .forwarded }.map(Int32.init)
		forwarded = forwardedDependencies.map { dependencies[Int($0)].property }
	}

	let scope: ConstructionScope
	let isSendable: Bool
	let isRoot: Bool
	let isLoopValue: Bool
	/// The value of the loop of calls the body is in, by its index among the bodies, or -1.
	var loopValue: Int32 = -1
	/// In a loop's value: whether a call that stays in the loop is made in a `@Sendable` function, which captures the value.
	var isCapturedInLoop = false
	/// What the type is forwarded, in the order it declares it.
	let forwarded: [Property]
	/// The dependency each of `forwarded` is, by its position in the type's declaration.
	let forwardedDependencies: [Int32]
	var items = [Item]()
	/// The type's own reads: an alias's, then its initializer's.
	var reads = [Read]()
	var calls = [Call]()
	var rows = [Row]()
	var arguments = [ConstructionArgument]()
	/// The rows in the order the body's function takes them.
	var rowsInParameterOrder = [Int32]()
	/// The loop of calls the body is in, which bodies that call one another, directly or through others, share: the first of
	/// their indexes.
	var loopOfCalls: Int32 = -1
	/// Whether the body calls itself, directly or through others.
	var isInLoopOfCalls = false
	/// The names the body binds or is forwarded, which hide the same names around its function.
	var ownNames = Set<String>()
	/// The uses of each row by a call, in the calls' order and each in the order the called function takes its rows: those of row `i` from `rowUseStarts[i]` on.
	var rowUses = [RowUse]()
	var rowUseStarts = [Int32]()
	/// The body's own reads that each row answers, by their index, those of row `i` from `rowReadStarts[i]` on.
	var rowReads = [RowRead]()
	var rowReadStarts = [Int32]()
	/// The first item the body builds through an erased instantiator that does not forward what its type is forwarded, which
	/// no root that reaches the body may.
	var erasedInstantiatorMismatch: ErasedInstantiatorForwardedPropertiesMismatchError?
	/// The modules a file that holds the body imports for the types the body builds (`TypeFactsImports`).
	var fulfillers = Set<FulfillerImports.Fulfiller>()
	/// The loop members made inside a `@Sendable` function, by item: empty in a body without a loop.
	var isMadeInSendableFunction = [Bool]()

	/// One argument of the type's initializer.
	enum ConstructionArgument: Sendable {
		/// Read where the type is constructed, by the read's index.
		case read(label: String, read: Int32)
		/// A property the body binds or is forwarded, spelled already.
		case spelled(String)
	}

	/// Whether a constant of the type is constructed in place: the type binds nothing and is forwarded nothing.
	var constructsConstantsInPlace: Bool {
		items.isEmpty && forwarded.isEmpty && !isRoot
	}

	func uses(ofRow row: Int) -> ArraySlice<RowUse> {
		rowUses[Int(rowUseStarts[row])..<Int(rowUseStarts[row + 1])]
	}

	func reads(ofRow row: Int) -> ArraySlice<RowRead> {
		rowReads[Int(rowReadStarts[row])..<Int(rowReadStarts[row + 1])]
	}
}

/// The form a read finds its value in.
struct ReadForm: OptionSet, Sendable {
	let rawValue: UInt8

	/// The read finds a value.
	static let exists = ReadForm(rawValue: 1)
	/// The value may be `nil`.
	static let mayBeNil = ReadForm(rawValue: 2)
	/// A lazy wrapper holds the value.
	static let isLazy = ReadForm(rawValue: 4)
	/// The wrapper is a plain `LazilyInstantiated` the user declares, which no `@Sendable` function captures.
	static let isDeclaredLazy = ReadForm(rawValue: 8)
	/// The value stands in no `Sendable` wrapper.
	static let isNotSendableWrapper = ReadForm(rawValue: 16)
}
