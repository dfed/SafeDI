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
		/// Whether a type built in a `@Sendable` function reads it for a dependency that nothing in the module provides. An
		/// app gives such a type `nil`, and a mock gives it an override only in some mocks (`MockUnprovidedValues`).
		var isUnprovidedInSendableFunction = false
	}

	/// One property the body binds.
	struct Item: Sendable {
		enum Kind: Sendable {
			/// Built by the body of the given index, by the call of the given index.
			case built(body: Int32, call: Int32, isErased: Bool)
			/// Another property under a new name, by the read of the given index, or, in a mock, what nothing in the module
			/// can build, read of the mock's overrides, with no declaration that renames it (`reference`).
			case alias(of: Property, read: Int32, isErased: Bool, reference: String?)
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
		/// Whether the type instantiates the value only if available, and nothing in the module provides it.
		let isUnprovided: Bool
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
		/// Whether a type that the body or one beneath it builds reads the value as one that nothing provides (`Read.isUnprovided`).
		var isUnprovided: Bool
		/// Whether a `@Sendable` function or closure in or beneath the body captures the value.
		var isCaptured = false
	}

	/// A row's use by one call of the body: the call's index, and the called body's row it answers.
	struct RowUse: Sendable {
		let call: Int32
		let row: Int32
	}

	/// What a root binds before its items: the values a mock root takes, which answer reads as a type's forwarded properties
	/// do, and the names it binds a value or an item under where that is not its label. A production root binds none.
	struct RootBindings: Sendable {
		var values = [Property]()
		/// Those of `values` that are overrides of what every reader beneath a mock receives only if available.
		var overridesOfOnlyIfAvailable = Set<Property>()
		/// Those of `values` that the root's type declares itself, which stand nearer to what it builds than the others.
		var declaredByType = Set<Property>()
		var namesApart = [Property: String]()
	}

	/// What a mock adds to how a type is built: the function that constructs it, the type its own function returns, and
	/// what the configuration of its type holds.
	struct MockConstruction: Sendable {
		/// Whether the type is built with its hand-written mock method in place of its initializer.
		var usesHandWrittenMock = false
		/// Whether the type's configuration overrides how it is built, rather than a closure alone.
		var hasConfiguration = false
		/// The arguments of the construction that are fields of the configuration, each with its position among the arguments.
		var fieldArguments = [(position: Int, argument: Initializer.Argument)]()
		/// The type the property asks for, where the type has no configuration and is built as another type: the closure that
		/// overrides it returns that type, so its own function does too.
		var builtAs: TypeDescription?
		/// Whether the type is wrapped in the eraser of `builtAs` where it is constructed.
		var isErasedToBuiltAs = false
	}

	init(scope: ConstructionScope, isSendable: Bool, isRoot: Bool, mockConstruction: MockConstruction, boundByRoot: RootBindings) {
		self.scope = scope
		self.isSendable = isSendable
		self.isRoot = isRoot
		self.mockConstruction = mockConstruction
		namesApart = boundByRoot.namesApart
		overridesOfOnlyIfAvailable = boundByRoot.overridesOfOnlyIfAvailable
		valuesDeclaredByType = boundByRoot.declaredByType
		let dependencies = scope.instantiable.dependencies
		forwardedDependencies = isRoot ? [] : dependencies.indices.filter { dependencies[$0].source == .forwarded }.map(Int32.init)
		forwarded = isRoot ? boundByRoot.values : forwardedDependencies.map { dependencies[Int($0)].property }
	}

	let scope: ConstructionScope
	let isSendable: Bool
	let isRoot: Bool
	/// What a mock adds to how the type is built; nothing for a production root's types.
	let mockConstruction: MockConstruction
	/// What the type is forwarded, in the order it declares it; for a root, the values it takes.
	let forwarded: [Property]
	/// The dependency each of `forwarded` is, by its position in the type's declaration; empty for a root, which is forwarded nothing.
	let forwardedDependencies: [Int32]
	/// The values a mock root takes as overrides of what is received only if available (`RootBindings`).
	let overridesOfOnlyIfAvailable: Set<Property>
	/// The values a mock root takes that its type declares itself (`RootBindings`).
	let valuesDeclaredByType: Set<Property>
	/// The names a root binds properties under in place of their labels (`RootBindings`).
	private let namesApart: [Property: String]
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
	/// Whether the type declares a dependency that nothing in the module provides, which a mock may hold an override for.
	var declaresUnprovidedValue = false
	/// The uses of each row by a call, in the calls' order and each in the order the called function takes its rows: those of row `i` from `rowUseStarts[i]` on.
	var rowUses = [RowUse]()
	var rowUseStarts = [Int32]()
	/// The body's own reads that each row answers, by their index, those of row `i` from `rowReadStarts[i]` on.
	var rowReads = [Int32]()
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
		/// A property the body binds or is forwarded, its value spelled already.
		case bound(label: String, value: String)
	}

	/// Whether a constant of the type is constructed in place: the type binds nothing and is forwarded nothing.
	var constructsConstantsInPlace: Bool {
		items.isEmpty && forwarded.isEmpty && !isRoot && mockConstruction.fieldArguments.isEmpty
	}

	/// Whether the type is built with its hand-written mock method in place of its initializer.
	var usesHandWrittenMock: Bool {
		mockConstruction.usesHandWrittenMock
	}

	/// What the function that builds the type returns.
	var returnedType: TypeDescription {
		mockConstruction.builtAs ?? (usesHandWrittenMock ? scope.instantiable.mockCallReturnType : nil) ?? scope.instantiable.concreteInstantiable
	}

	/// The function that constructs the type: its hand-written mock method or its initializer.
	var constructionFunction: Initializer? {
		usesHandWrittenMock ? scope.instantiable.mockInitializer : scope.instantiable.initializer
	}

	/// The name the body binds `property` under.
	func name(of property: Property) -> String {
		namesApart[property] ?? property.label
	}

	func uses(ofRow row: Int) -> ArraySlice<RowUse> {
		rowUses[Int(rowUseStarts[row])..<Int(rowUseStarts[row + 1])]
	}

	func reads(ofRow row: Int) -> ArraySlice<Int32> {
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
