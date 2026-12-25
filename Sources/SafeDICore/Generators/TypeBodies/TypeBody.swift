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
		/// Whether only an override that a mock offers for what is received only if available gives the value. A type
		/// instantiates it, and nothing in the module provides it, so no declaration above is that value. Or a type in a loop
		/// needs the label from above in another form, so an app has no value to give what it builds, but an override that a
		/// test sets reaches its reader in every round.
		var isGivenOnlyByOverride = false
		/// Whether such a value is one that a loop hands on to a type that receives it, and not one that a type instantiates: an
		/// override may reach the one and not the other.
		var isHandedOnInLoop = false
		/// Whether the type that reads the value needs the label in another form, itself or beneath it, in a module with a public
		/// mock. An app gives such a type `nil`, and so does a public mock, whose caller passes what an app has above the mocked
		/// type. The mocks that are not public hand it an override.
		var isHiddenFromReader = false
		/// Whether a type between instantiates the value only if available, where nothing in the module builds it. What
		/// `mock()` takes, and what a type is forwarded or declares itself, doesn’t reach the read past it, as in an app. What the
		/// mock makes for the types beneath the mocked type does, as in 2.4.6, and an override does where no other type receives it
		/// (`TypeBodies.leaveOutOverridesOfUnprovidedValues()`).
		var passesUnprovided = false
		/// Whether a type instantiates the value and nothing in the module builds it, so `mock()` takes it. The instance of a
		/// lazy wrapper that another type declares under the label is another value.
		var isTakenForItself = false
		/// Whether a type reads the value under a rename and receives it under its own label too, each only if available. A mock
		/// may hand it to the receive and not to the rename (`TypeBodies.answersWithoutValue()`).
		var isRenamedBesideReceive = false
		/// Whether the value is a lazy wrapper a fill reads beside its instance, on its way out of the levels of a library's
		/// call: the wrapper a library made that gives the instance there gives the wrapper too, so that both are one.
		var isBesideInstance = false
		/// Whether the read goes on past each wrapper that a library made around a value it was handed, to the declaration the
		/// value was taken from. A fill reads so at a place that holds that declaration's value itself, where the wrapper is one
		/// another library makes further out, for the fill that holds the place (`Member.labelsPassingWrappers`).
		var passesWrappers = false
	}

	/// One property the body binds.
	struct Item: Sendable {
		enum Kind: Sendable {
			/// Built by the body of the given index, by the call of the given index.
			case built(body: Int32, call: Int32, isErased: Bool)
			/// Another property under a new name, by the read of the given index, or, in a mock, what nothing in the module
			/// can build, read of the mock's overrides, with no declaration that renames it (`reference`).
			case alias(of: Property, read: Int32, isErased: Bool, reference: String?)
			/// What a mock takes as a `@Sendable` autoclosure, evaluated once by each function of a type that instantiates it:
			/// the closure `mock()` holds, by the read of the given index.
			case evaluated(of: Property, read: Int32)
			/// `nil`: a type only if available whose own tree cannot be built here.
			case unavailable
		}

		let property: Property
		let kind: Kind
		/// The dependency of the type the item binds, by its position in the type's declaration; in the body of a library's
		/// call or level, which binds no dependency of a type, the item's own position, so that its calls keep their order.
		let dependency: Int32
		/// The loop of builders the item is a member of, by the position of the loop's first member, or -1.
		let loop: Int32
		/// The position of the next member of the item's loop, or -1 where it is the last or in none.
		var nextInLoop: Int32 = -1
		/// Where the item comes from: a mock root also makes values for types beneath its own.
		var origin = ValueOrigin.declaredByType
	}

	/// What a read finds where it is made.
	enum Answer: Equatable, Sendable {
		/// The body's item of the index, bound before the read.
		case item(Int32)
		/// The loop member of the index, made again at the read.
		case made(Int32)
		/// The body's forwarded property of the index.
		case forwarded(Int32)
		/// What a library hands at a member of a level's body: the field of the index among the member's (`Member.fields`).
		case field(member: Int32, field: Int32)
		/// What the body itself reads from above, by the row's index.
		case row(Int32)
		/// What a level's function hands the closure that builds what its places hold (`Kind.placeBuilder`), in which a later
		/// call of the same member is made: the index of the call of that level's function, and the closure's row.
		case handed(call: Int32, row: Int32)
		/// `nil`: the nearest declaration is bound after the read, which takes a value only if available.
		case nothing
		/// The nearest declaration is bound after a read that needs a value, which is an error before any body is made
		/// (`validateChildrenDoNotRequireEachOther`).
		case notBoundYet
	}

	/// A read, with what answers it.
	struct Read: Sendable {
		/// The item the read is made for, or the number of items where the type's own initializer reads.
		let spot: Int32
		var value: Int32
		/// How the read spells the value (`TypeBodies.spellings`).
		let spelling: Int32
		let isRequired: Bool
		/// Whether the type instantiates the value only if available, and nothing in the module provides it.
		let isUnprovided: Bool
		/// The dependency of the type the read is made for, by its position in the type's declaration.
		let dependency: Int32
		var answer = Answer.nothing
		var form = ReadForm()
		/// Whether a library's initializer takes the value as a `@Sendable` closure, which captures what the value is read from.
		var isInSendableClosure = false
	}

	/// A call of a type's body, for the item it builds.
	///
	/// A member of a level's body that holds a level whose places hold other levels makes several calls: the first forms the
	/// level, and each after it is made in the closure the one before it takes for what its places hold.
	struct Call: Sendable {
		let spot: Int32
		let body: Int32
		/// The calls of the same member whose closures this one is made in, outermost first.
		var within = [Int32]()
		/// Whether the closure the call hands the function it calls, in which the member's later calls are made, is `@Sendable`.
		var handsSendableClosure = false
		/// What answers each row of the body called, by the row's index, and in which form.
		var answers = [Answer]()
		var forms = [ReadForm]()
		/// Whether the call is written inside a `@Sendable` function or closure of the caller, which captures what it hands.
		var isInSendableFunction = false
		/// Whether the type is constructed where the item is bound, with no function: a constant of a type that binds nothing
		/// and is forwarded nothing.
		var isInPlace = false
	}

	/// How the types that a body builds, itself or through the bodies it calls, read a row's value.
	struct Readers: OptionSet, Sendable {
		let rawValue: UInt8

		/// One instantiates the value, and nothing in the module provides it.
		static let declaring = Readers(rawValue: 1 << 0)
		/// One receives the value.
		static let receiving = Readers(rawValue: 1 << 1)
	}

	/// What the body, or a body it calls, reads and no item of the body answers.
	struct Row: Sendable {
		let value: Int32
		/// The most explicit spelling of the value among the reads beneath the row and the declarations that answer it
		/// (`TypeBodies.spellings`).
		var spelling: Int32
		var isRequired: Bool
		var readers: Readers
		/// Whether a `@Sendable` function or closure in or beneath the body captures the value.
		var isCaptured = false
		/// Whether only types beneath the body's read the value here, where the body's own type reads it through another row.
		var isReadOnlyBeneath = false
		/// Whether each type that reads the value through the row needs the label in another form, in its own body or beneath it.
		var isHiddenFromReaders = false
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
		/// Where each of `values` comes from, by its position.
		var origins = [ValueOrigin]()
		/// Those of `values` that the root takes for an item it otherwise builds, which what an item bound before that one
		/// builds reads in its place (`TypeBodies.readParametersOfItemsBoundLater()`).
		var parametersOfItems = Set<Property>()
		var namesApart = [Property: String]()
		/// The names what the root builds reads some of `values` under, where the root's own construction reads another: a mock
		/// hands on an override that stands in front of a value its type is forwarded.
		var namesHandedOn = [Property: String]()
		/// The values of overrides that the mocked type receives itself only if available, each as the instance.
		var overridesReceived = Set<Property>()
		/// The place of each child of the root among its children, empty where the declarations' own order holds. A mock passes
		/// `nil` to a read only if available that a required read of the same label in another form rules out, so such a read
		/// orders no child of the root and closes no loop of its builders, which only the mock's own world tells.
		var placesOfChildren = [Property: ChildPlace]()
	}

	/// Where a root builds one of its children.
	struct ChildPlace: Sendable {
		let position: Int
		/// The loop of builders the child is a member of, or -1.
		let loop: Int32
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

	/// A read of what a level's function hands its closure, by a call made in the closure: the body that makes the call, the
	/// call's index, and the called body's row it answers.
	struct HandedUse: Sendable {
		let body: Int32
		let call: Int32
		let row: Int32
	}

	/// What a body's function stands for.
	enum Kind: Sendable {
		/// A type the module builds, or a root.
		case type
		/// A call of another module's library type: it reads the parameters of the tier it calls, and hands each of the
		/// library's builders the function of the builder's level, one item each, in the order the library lists its
		/// builders.
		case libraryCall
		/// A level of a library a call reaches (`SeamSignature.ScopeEnum`), of the call's declaration: one item for each case
		/// of the level's enum, in the enum's order, which builds the case's fill or the level the case holds.
		case level(SeamSignature.ScopeEnum.Key)
		/// The closure a level's function takes for what the level's places hold, where a library the called library calls
		/// publishes the level: its rows are the values the function hands it, and what each caller's closure builds is the
		/// caller's (`Call.within`).
		case placeBuilder
	}

	/// The value a library's own lazy wrapper is made around, by who hands it to the library.
	enum HandedWrapper: Sendable {
		/// The call whose level this is hands it, so the call's own callers declare it.
		case ofCallersValue
		/// A library beneath the one the call calls is handed it, by the call another library makes, so no declaration
		/// the call's own callers bind need be it.
		case ofLibrarysValue
	}

	/// One member of a level's function: what the library hands its case, which the case's fill or held level reads first.
	struct Member: Sendable {
		/// The values the library hands at the case, as the case's struct holds them, in its order.
		let fields: [Property]
		/// The value each field wraps, where the field is a lazy wrapper a library makes around a value its caller hands it, by
		/// the field's index: no type declares the wrapper.
		let handedWrappers: [HandedWrapper?]
		/// Where each field is declared: above the case's first place, then above each other place of the case that declares
		/// its label, in the order the library lists its places, each once. A remedy that changes the field's type names them
		/// all.
		var declarationsOfFields = [[FieldDeclaration]]()
		/// The labels whose reads by the case's fill pass wrappers (`ReadValue.passesWrappers`), at every place of the case.
		let labelsPassingWrappers: Set<String>
		/// The labels a loop of the library's tree hands the case as parameters of its functions, above some place
		/// of the case.
		let loopParameters: [LoopParameter]
		/// The place the member fills, for a member that calls a fill: the case's first place (`SeamSignature.CasePlace.hole`).
		let place: SeamSignature.Hole?
	}

	/// A label that the function of `takingType`, which a loop of a library's tree closes on, takes as `property`.
	struct LoopParameter: Hashable, Sendable {
		let property: Property
		let takingType: TypeDescription
	}

	/// A declaration of a field a library hands at a case.
	struct FieldDeclaration: Hashable, Sendable {
		let declaringType: TypeDescription
		let declarationLocation: Dependency.DeclarationLocation?
	}

	init(scope: ConstructionScope, isSendable: Bool, isRoot: Bool, kind: Kind = .type, mockConstruction: MockConstruction = MockConstruction(), boundByRoot: RootBindings = RootBindings()) {
		self.scope = scope
		self.isSendable = isSendable
		self.isRoot = isRoot
		self.kind = kind
		namingType = scope.instantiable.concreteInstantiable
		self.mockConstruction = mockConstruction
		namesApart = boundByRoot.namesApart
		namesHandedOn = boundByRoot.namesHandedOn
		overridesReceivedByRoot = boundByRoot.overridesReceived
		originsOfValuesOfRoot = boundByRoot.origins
		parametersOfItems = boundByRoot.parametersOfItems
		placesOfChildren = boundByRoot.placesOfChildren
		let dependencies = scope.instantiable.dependencies
		forwardedDependencies = switch kind {
		case .type, .libraryCall:
			isRoot ? [] : dependencies.indices.filter { dependencies[$0].source == .forwarded }.map(Int32.init)
		case .level, .placeBuilder:
			[]
		}
		forwarded = isRoot ? boundByRoot.values : forwardedDependencies.map { dependencies[Int($0)].property }
	}

	/// The type's scope, or, for a level of a library, that of the call which reaches the most levels among those that share
	/// the level's function (`CallsOfLibraryLevelGroup.widest`).
	var scope: ConstructionScope
	/// The type the name of a level's function names beside the level (`CallsOfLibraryLevelGroup.narrowest`): the scope's own for
	/// any other body.
	var namingType: TypeDescription
	var kind: Kind
	/// The members of a level's body, by item; empty for any other body.
	var members = [Member]()
	/// The carrier a level's function returns, spelled over what its places build as the call's builder spells it; `nil` for
	/// any other body.
	var carrierType: TypeDescription?
	/// For a level of a library the called library calls (`SeamSignature.ScopeEnum.Case.Kind.fill`), the body of the closure
	/// its function takes for what its places hold (`Kind.placeBuilder`); -1 for any other body. What the places hold is the
	/// caller's, so one function serves every level that holds this one, and is generic over it.
	var placeBuilder: Int32 = -1
	/// The group of a level, by its index in `TypeBodies`; -1 for any other body.
	var levelGroup = -1
	/// The place of a level among those of its library call (`TypeBodies`' walk from the library's builders), after those of
	/// each call that reaches more levels; -1 for any other body.
	var levelPosition: Int32 = -1
	/// For a level with a `placeBuilder`, whether nothing the function writes is read from the code around it, by it or by a
	/// function it calls: then the module's file scope declares it once, for every root.
	var isDeclaredOncePerModule = false
	let isSendable: Bool
	let isRoot: Bool
	/// What a mock adds to how the type is built; nothing for a production root's types.
	let mockConstruction: MockConstruction
	/// What the type is forwarded, in the order it declares it; for a root, the values it takes.
	let forwarded: [Property]
	/// The dependency each of `forwarded` is, by its position in the type's declaration; empty for a root, which is forwarded nothing.
	let forwardedDependencies: [Int32]
	/// Where each of `forwarded` comes from, for a mock root (`RootBindings.origins`); empty for every other body.
	let originsOfValuesOfRoot: [ValueOrigin]
	/// Those of a root's `forwarded` that it takes for an item it otherwise builds (`RootBindings.parametersOfItems`).
	let parametersOfItems: Set<Property>
	/// The values of overrides that a mock’s root receives itself (`RootBindings.overridesReceived`), empty for every other body.
	let overridesReceivedByRoot: Set<Property>
	/// The place of each child of a mock's root (`RootBindings.placesOfChildren`), empty for every other body.
	let placesOfChildren: [Property: ChildPlace]
	/// The names a root binds properties under in place of their labels (`RootBindings`).
	private let namesApart: [Property: String]
	private let namesHandedOn: [Property: String]
	/// The values of a mock root's overrides that a type beneath reads under a rename
	/// (`TypeBodies.overridesReadUnderRename()`), empty for every other body.
	var overridesReadUnderRename = Set<Property>()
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
	/// For the closure a level's function takes, the calls that read what the function hands it, by row.
	var handedUses = [[HandedUse]]()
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

	/// Whether a `@Sendable` function or closure stands between `call` and where `answer`, one of its answers, is bound.
	func captures(_ answer: Answer, for call: Call) -> Bool {
		switch answer {
		case let .handed(handing, _):
			// The closure of the call that hands the value binds it, and those within it capture it.
			call.within.contains { $0 > handing && calls[Int($0)].handsSendableClosure }
		case .item, .made, .forwarded, .field, .row, .nothing, .notBoundYet:
			call.isInSendableFunction || call.within.contains { calls[Int($0)].handsSendableClosure }
		}
	}

	/// Whether the body forms a level of a library, or is what a level's function takes to form what its places hold.
	var formsLevel: Bool {
		switch kind {
		case .level, .placeBuilder: true
		case .type, .libraryCall: false
		}
	}

	/// Whether a constant of the type is constructed in place: the type binds nothing and is forwarded nothing.
	var constructsConstantsInPlace: Bool {
		switch kind {
		case .type: items.isEmpty && forwarded.isEmpty && !isRoot && mockConstruction.fieldArguments.isEmpty
		// The call's function says first which generated code the call needs (`SeamCall.callGuard`).
		case .libraryCall, .level, .placeBuilder: false
		}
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

	/// The name what the body builds reads `property` under.
	func nameHandedOn(of property: Property) -> String {
		namesHandedOn[property] ?? name(of: property)
	}

	/// The name the body binds the value `forwarded` holds at `position` under.
	func name(ofForwarded position: Int) -> String {
		name(of: forwarded[position])
	}

	/// The name what the body builds reads the value `forwarded` holds at `position` under.
	func nameHandedOn(ofForwarded position: Int) -> String {
		nameHandedOn(of: forwarded[position])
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
