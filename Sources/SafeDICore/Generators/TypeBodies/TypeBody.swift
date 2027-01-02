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
	/// The declaration that the body was bound as.
	var declaration: Int32 = -1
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
		/// Whether the type that reads the value needs the label in another form, itself or beneath it. An app gives such a type
		/// `nil`, and so does a public mock, whatever a test sets.
		var isHiddenFromReaderInPublicMocks = false
		/// The same for the mocks that are not public, where `loopEnteredFromOutside` is `nil`.
		var isHiddenFromReaderInOtherMocks = false
		/// The loop (`TypeBodies.loopsOfTypes()`) whose own types' mocks give the reader of such a value `nil`. The mock of a type
		/// that stands outside the loop hands the reader the value when it enters the loop, and does so in every later round. Says
		/// nothing about public mocks.
		var loopEnteredFromOutside: Int?
		/// The loop that hands such a value back to the type at which a public mock enters it, through the property by which the
		/// mocked type builds that type too. Such a mock hands the reader the value in every round
		/// (`TypeBody.loopsEnteredThroughOwnProperty`), and every other public mock does what `isHiddenFromReaderInPublicMocks` says.
		var loopEnteredThroughOwnProperty: Int?
		/// Whether a type between instantiates the value only if available, where nothing in the module builds it. What
		/// `mock()` takes or makes, and what a type is forwarded or declares itself, doesn’t reach the read past it, as in an app.
		/// An override may, where it has a name apart from the label (`TypeBodies.leaveOutOverridesOfDeclaredValues()`).
		var passesUnprovided = false
		/// Whether a type instantiates the value and nothing in the module builds it, so `mock()` takes it. The instance of a
		/// lazy wrapper that another type declares under the label is another value.
		var isTakenForItself = false
		/// Whether a type reads the value under a rename and receives it under its own label too, each only if available. A mock
		/// may hand it to the receive and not to the rename (`TypeBodies.answersWithoutValue()`).
		var isRenamedBesideReceive = false
		/// Whether a type renames the value as an optional (`ofType: Lamp?.self`), where a public mock's type may forward it as
		/// one. Such a rename names what is forwarded, and not the override that `mock()` takes in front of it
		/// (`TypeBody.ValueOrigin.declaredByTypeBesideOverride`).
		var isRenamedAsOptional = false
		/// Whether the value is a lazy wrapper a fill reads beside its instance, on its way out of the levels of a library's
		/// call: the wrapper a library made that gives the instance there gives the wrapper too, so that both are one.
		var isBesideInstance = false
		/// Whether the read goes on past each wrapper that a library made around a value it was handed, to the declaration the
		/// value was taken from. A fill reads so at a place that holds that declaration's value itself, where the wrapper is one
		/// another library makes further out, for the fill that holds the place (`Member.labelsPassingWrappers`).
		var passesWrappers = false
		/// What the value is where it is a level of a library's own tree, for a type of the tree that leads to an open place:
		/// what holds the places beneath the type, handed by the type's caller. No declaration gives it.
		var level: Level?

		/// Whether the value is a level that isn’t `Sendable`. One that is can be handed to any initializer, and so can the
		/// `@Sendable` closure that returns a level.
		var holdsPlainLevel: Bool {
			if let level {
				!level.isReturnedByClosure && level.keys.last?.isSendable == false
			} else {
				false
			}
		}
	}

	/// A level of the library whose own tree is built, as a function takes it: the level `keys` ends in, which each level
	/// before it, of a library this one calls, holds where its places are.
	struct Level: Hashable, Sendable {
		/// Never empty; the outermost first.
		let keys: [SeamSignature.ScopeEnum.Key]
		/// Whether a function takes a `@Sendable` closure that returns the level, and not the level: what a `@Sendable` function
		/// inside another library builds reads a level that isn't `Sendable`, which the function can't capture.
		var isReturnedByClosure = false
		/// The types of what a function takes that returns the level, each spelled as a parameter, where a function takes
		/// such a function and not the level: what the library whose level it is is forwarded. A level of the `Sendable`
		/// family is read outside the `@Sendable` function that a fill beneath it is built in, so each call of the library
		/// asks for the level of what it is forwarded itself. Empty where the library is forwarded nothing, and one struct where
		/// it is forwarded many values (`SeamCarrierValues.run(ofValuesForwardedTo:)`).
		var forwarded = [TypeDescription]()
		/// How many values the one struct in `forwarded` holds, or none where the function takes the values themselves.
		var valuesInForwardedStruct = 0
		/// Whether a function that returns the level for `forwarded` has to be `@Sendable`: where the library's call stands in a
		/// `@Sendable` function, which captures it. Elsewhere it is `@Sendable` too, unless some function handed there captures
		/// what doesn't have to be (`TypeBodies.capturesMoreThanSendableLevel(_:)`).
		var isFunctionOfForwardedSendable = false

		/// Whether the places in the level are built only if available. Such a place may hold nothing in a later round of a loop,
		/// as in SafeDI 2.4.6.
		var isOfPlacesBuiltOnlyIfAvailable: Bool {
			keys[keys.count - 1].holeType.builtType.isOptional
		}
	}

	/// A level a type makes for a type it builds, all of whose members return levels the type can read.
	struct MadeLevel: Sendable {
		/// A level written out: the one made, or one that a member of another holds.
		struct Part: Sendable {
			let scopeEnum: SeamSignature.ScopeEnum
			/// What the member of each case returns, in the cases' order.
			let members: [Member]
			/// The level that its places hold, where it is one of a library that the tree calls.
			var levelHeld: SeamSignature.ScopeEnum.Key?
		}

		enum Member: Sendable {
			/// What the last of `way` returns, members that take no values, read one after another from the level the type is
			/// handed: that level itself where there is none.
			case read(way: [LevelStep])
			/// The level at `part` in `parts`, held by the levels `outerLevels`, one within the other: none but in a level of a
			/// library that the tree calls, which can hold itself so.
			case made(part: Int, outerLevels: [SeamSignature.ScopeEnum.Key])
		}

		/// Never empty: the level made comes first, and each other one after the level whose member holds it. They are a list,
		/// since the levels of a long loop would nest as deep as the loop is long.
		let parts: [Part]

		/// Whether some member takes a value, which the level leaves out: what the member returns was read in the round before.
		var leavesOutValues: Bool {
			parts.contains { part in
				part.scopeEnum.cases.contains { !($0.values?.fields ?? []).isEmpty }
			}
		}
	}

	/// The member of a level for the case at `position` of its enum.
	typealias LevelStep = (scopeEnum: SeamSignature.ScopeEnum, position: Int)

	/// The shortest way from the levels a type is handed to each level of the library that members taking no values lead to:
	/// the first found in the order of the enums' cases. Every level of one enum fills the same places, whichever way leads to
	/// it.
	///
	/// Each level is reached once and keeps the member that returned it, so every row that asks for a way from the same levels
	/// shares one search, which goes only as far as the ways asked for. It lives while the levels of one module are answered.
	struct LevelWays {
		struct Start: Hashable {
			/// The level the ways start from.
			let key: SeamSignature.ScopeEnum.Key
			/// Whether a way leads through the fills of other libraries' places.
			let leadsThroughFills: Bool
		}

		private let leadsThroughFills: Bool
		private var reached: [(key: SeamSignature.ScopeEnum.Key, distance: Int, from: (position: Int, step: LevelStep)?)]
		private var positionByKey = [SeamSignature.ScopeEnum.Key: Int]()
		private var next = 0

		init(from start: Start) {
			leadsThroughFills = start.leadsThroughFills
			reached = [(start.key, 0, nil)]
			positionByKey[start.key] = 0
		}

		/// The way to the level `key`, or `nil` where every way takes values. Levels further than `distance` aren't searched for.
		mutating func way(to key: SeamSignature.ScopeEnum.Key, within distance: Int = .max, in library: Library) -> [LevelStep]? {
			var steps = 1
			defer { GenerationWork.record(steps, by: .answeringReadsFromAbove) }
			while positionByKey[key] == nil, next < reached.count, reached[next].distance < distance {
				let level = reached[next]
				for (heldKey, step) in library.levels(returnedByMembersOf: level.key, leadsThroughFills: leadsThroughFills) {
					steps += 1
					guard positionByKey[heldKey] == nil else { continue }
					positionByKey[heldKey] = reached.count
					reached.append((heldKey, level.distance + 1, (next, step)))
				}
				next += 1
			}
			guard var position = positionByKey[key] else { return nil }
			var way = [LevelStep]()
			while let from = reached[position].from {
				way.append(from.step)
				position = from.position
			}
			steps += way.count
			return way.reversed()
		}
	}

	/// A read of a level: of one the body is handed or, where `member` is a case of its enum, of what that member returns.
	struct LevelUse: Sendable {
		/// The level the body is handed, by its index among the values.
		let level: Int32
		/// The enum of that level and the case of it that is read; `nil` where the level itself is.
		var member: (scopeEnum: SeamSignature.ScopeEnum, position: Int)?
		/// The members read one after another before `member`, from the level the body is handed: none but where a library's own
		/// root finds what a loop needs beneath the loop's first types (`Library.wayFromHandedLevel(_:to:for:sharing:)`), and where
		/// a type reads the level of one that it builds. With `levelMadeAround`, they lead to what the made level holds.
		var way = [LevelStep]()
		/// What the body makes of the level it is handed, or of what `member` returns, and hands on in its place
		/// (`Library.level(_:madeFrom:leadingOn:)`).
		var made: MadeLevel?
		/// Whether every use of the body that makes this level makes it alike, so that the body binds it once where several do
		/// (`Library.plainLevel(_:leadingOn:)`).
		var isMadeForEveryUse = false
		/// The level the body makes for the read, where nothing hands it one: all its places hold the level that `answer` finds and
		/// `way` leads from, or nothing where that is `nothing`. The read is then of the made level.
		var levelMadeAround: Level?
		/// How many levels the places of `levelMadeAround` hold, one within the other: its last keys.
		var levelsHeldInMade = 1
		/// The level the body makes around what the member returns: that of a call whose places are filled, all of which hold
		/// the level that the member returns (`TypeBodies.levelUse(ofSendableMemberFor:returning:holeType:at:in:)`), or
		/// that `memberOfFillersLevel` returns where the body has no such `member`.
		var levelMadeAroundMember: Level?
		/// The body's reads of what the member is handed, in the case's order. A level's function, which has none, hands the
		/// member what its own member is handed.
		var fields = [Int32]()
		/// How many values the function takes that the body hands on in the level's place: what the library that the level is of
		/// is forwarded, which the function hands to the member as the last it takes (`Level.forwarded`). None where the body
		/// hands on the level.
		var valuesOfFunction = 0
		/// Whether that function takes the values in one struct (`Level.valuesInForwardedStruct`).
		var isFunctionOfStruct = false
		/// Whether what the body is handed is a function that returns the level, which the body calls with what it is forwarded
		/// itself (`Level.forwarded`).
		var callsWithForwarded = false
		/// The struct that the call hands over in place of what the body is forwarded, where the function takes that.
		var structOfForwarded: SeamCarrierValues.Run?
		/// The item the read is made for.
		var spot: Int32
		/// Whether the body hands on a closure that makes the read, not what it reads (`Level.isReturnedByClosure`).
		var isMadeInClosure = false
		/// Whether what the body is handed is a closure that returns the level.
		var callsClosure = false
		/// Whether what is read goes to an actor’s initializer. Swift 6.2 lets the initializer take no value that a closure captures
		/// ("sending 'up' risks causing data races"), so what is read before a builder’s closure is given through a function whose
		/// result is `sending` (`RootCode.isGivenAsNew(_:)`).
		var isSentToActor = false
		var answer = Answer.nothing

		/// The member read of what the rest of the use reads: of the level of a library that fills the place the read is made for,
		/// and whose own places are filled too. It takes at most what that library is forwarded, where the body hands on a
		/// function of it (`valuesOfFunction`).
		var memberOfFillersLevel: LevelStep?

		/// The row the body reads the level from, where the read is of that level or of what members that take no values
		/// return, so that a body which hands on what the row holds can make the read itself.
		var rowReadThroughMembersWithoutValues: Int32? {
			guard case let .row(row) = answer, made == nil, levelMadeAround == nil, memberOfFillersLevel == nil, valuesOfFunction == 0, !callsWithForwarded,
			      member.map({ $0.scopeEnum.cases[$0.position].values?.fields.isEmpty ?? true }) ?? true
			else { return nil }
			return row
		}

		/// The members that the use reads one after another, where each stores what it returns and the use makes nothing of it, so that
		/// reading them again finds the same.
		var storedMembersRead: [LevelStep]? {
			guard made == nil, levelMadeAround == nil, levelMadeAroundMember == nil, memberOfFillersLevel == nil, valuesOfFunction == 0, !callsWithForwarded, !callsClosure, !isMadeInClosure, !isSentToActor else { return nil }
			let steps = way + (member.map { [LevelStep(scopeEnum: $0.scopeEnum, position: $0.position)] } ?? [])
			return steps.allSatisfy { step in
				ReservedName.seamCarrier(ofEnum: step.scopeEnum.type) != nil && step.scopeEnum.cases[step.position].isLetChildOfCarrier(inSendableEnum: step.scopeEnum.key.isSendable)
			} ? steps : nil
		}

		/// Whether what is read holds the level it is read from: that level itself, what is made of it, a closure that reads it,
		/// or a level that it stores.
		var isOfLevelItself: Bool {
			if let member = memberOfFillersLevel ?? member, made == nil, levelMadeAroundMember == nil, !isMadeInClosure, valuesOfFunction == 0 {
				ReservedName.seamCarrier(ofEnum: member.scopeEnum.type) != nil && member.scopeEnum.cases[member.position].isLetChildOfCarrier(inSendableEnum: member.scopeEnum.key.isSendable)
			} else {
				true
			}
		}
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
			/// the closure `mock()` holds, by the read of the given index. Or a place inside a fill, built with the builder
			/// `mock()` takes for it, which a property that holds a wrapper keeps.
			case evaluated(of: Property, read: Int32, isBuilder: Bool)
			/// `nil`: a type only if available whose own tree cannot be built here.
			case unavailable
			/// An open place of a library's own tree, by the given index among the body's uses of levels.
			case place(use: Int32)
			/// The value that a loop of a mock's types was entered with, by the read of the given index, or `nil` where the places
			/// entered say that the value of the given number is hidden (`TypeBodies.valuesKeptByLoops(_:)`). It binds no
			/// dependency of the type.
			case keptByLoop(read: Int32, hiddenAs: Int32)
		}

		let property: Property
		let kind: Kind
		/// The dependency of the type the item binds, by its position in the type's declaration; in the body of a library's
		/// call or level, which binds no dependency of a type, the item's position in place order, so that its calls keep it.
		let dependency: Int32
		/// The loop of builders the item is a member of, by the position of the loop's first member, or -1.
		var loop: Int32
		/// The position of the next member of the item's loop, or -1 where it is the last or in none.
		var nextInLoop: Int32 = -1
		/// Whether the item is a value a mock builds for the types beneath it, one of which hands it to a place, or one a type
		/// builds for itself only if available: `property` may be optional, as the type declares it, and the value never is.
		var isNeverNil = false
		/// Whether a mock may build what nothing in the module builds here with a builder that `mock()` takes
		/// (`MockInlinePlaces`), which then hides every declaration further out.
		var mayBeBuiltByMock = false

		/// The property as the body binds it.
		var boundProperty: Property {
			isNeverNil ? property.asUnwrappedProperty : property
		}

		/// Where the item comes from: a mock root also makes values for types beneath its own.
		var origin = ValueOrigin.declaredByType
	}

	/// What a read finds where it is made.
	enum Answer: Hashable, Sendable {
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
		/// A level of a library's own tree, by its index among the body's uses of levels.
		case level(Int32)
		/// `nil`: the nearest declaration is bound after the read, which takes a value only if available.
		case nothing
		/// The nearest declaration is bound after a read that needs a value, which is an error before any body is made
		/// (`validateChildrenDoNotRequireEachOther`).
		case notBoundYet

		var isLevel: Bool {
			if case .level = self {
				true
			} else {
				false
			}
		}
	}

	/// A read, with what answers it.
	struct Read: Sendable {
		/// The item the read is made for, or the number of items where the type's own initializer reads.
		var spot: Int32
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
		/// Whether an `actor` library type's initializer takes the value as a closure that isn't `@Sendable`, which captures the
		/// same.
		var isInClosureSentToActor = false
		/// Whether another module's public mock, which the body calls, receives the value itself. A builder the call hands on
		/// for a place of that mock is no such value.
		var isReceivedByCalledMock = false
		/// Whether the type reads the value only to hand it to the builder of a place, which may read it and may not.
		var isHandedToPlace = false
		/// Whether the value is handed on in a `SendableLazilyInstantiated`, whatever the function holds it in, so that what takes
		/// it makes it only where it reads it.
		var isHandedLazily = false
		/// Whether the type takes the value as a `Db??` in which a `nil` that it is handed stays `nil`
		/// (`Instantiable.labelsWhoseNilIsNotAvailable`).
		var keepsNil = false
	}

	/// A call of a type's body, for the item it builds.
	///
	/// A member of a level's body that holds a level whose places hold other levels makes several calls: the first forms the
	/// level, and each after it is made in the closure the one before it takes for what its places hold.
	struct Call: Sendable {
		var spot: Int32
		let body: Int32
		/// The calls of the same member whose closures this one is made in, outermost first.
		var within = [Int32]()
		/// Whether the closure the call hands the function it calls, in which the member's later calls are made, is `@Sendable`.
		var handsSendableClosure = false
		/// Whether the call is on a way around a loop, some way around which goes through a `Sendable` builder.
		var isInLoopWithSendableWay = false
		/// Whether the call is on a way around a loop, so that what the caller is handed is what the loop was entered with.
		var isInLoop = false
		/// The numbers of the values that the caller hides from what the called body builds (`TypeBodies.valuesKeptByLoops(_:)`).
		var valuesHidden = [Int32]()
		/// Those of `valuesHidden` that stay hidden where the loop comes back to a place entered before, as in an app: the caller
		/// declares the label itself, and binds it after the call or with what the call builds.
		var valuesHiddenForGood = [Int32]()
		/// What answers each row of the body called, by the row's index, and in which form.
		var answers = [Answer]()
		var forms = [ReadForm]()
		/// Whether the call is written inside a `@Sendable` function or closure of the caller, which captures what it hands.
		var isInSendableFunction = false
		/// Whether the type is constructed where the item is bound, with no function: a constant of a type that binds nothing
		/// and is forwarded nothing.
		var isInPlace = false
		/// Whether a `@Sendable` function on the loop of types that the called one is on makes the call again, where the loop
		/// goes on around from here through a `Sendable` wrapper: a mock gives the types beneath the same of what nothing
		/// provides in both.
		var isRepeatedInSendableFunction = false

		/// Answers the row of the index `row`, and with nothing each row before it that has no answer yet.
		mutating func set(_ answer: Answer, _ form: ReadForm, atRow row: Int) {
			while answers.count <= row {
				answers.append(.nothing)
				forms.append([])
			}
			answers[row] = answer
			forms[row] = form
		}
	}

	/// How the types that a body builds, itself or through the bodies it calls, read a row's value.
	struct Readers: OptionSet, Sendable {
		let rawValue: UInt8

		/// One instantiates the value, and nothing in the module provides it.
		static let declaring = Readers(rawValue: 1 << 0)
		/// One receives the value.
		static let receiving = Readers(rawValue: 1 << 1)
		/// One that receives the value fills no place of another module's library type, nor is built beneath such a fill.
		static let receivingOutsideFills = Readers(rawValue: 1 << 2)
		/// Told in a mock alone: one takes the value that isn't a public mock the mock calls and that receives it itself.
		static let receivingButByCalledMock = Readers(rawValue: 1 << 3)
	}

	/// What the body, or a body it calls, reads and no item of the body answers.
	struct Row: Sendable {
		let value: Int32
		/// The most explicit spelling of the value among the reads beneath the row and the declarations that answer it
		/// (`TypeBodies.spellings`).
		var spelling: Int32
		var isRequired: Bool
		var readers: Readers
		/// Whether each type that reads the row instantiates its value only if available, where nothing in the module builds it.
		/// What a type instantiates otherwise and nothing builds is required: `mock()` takes it.
		var isDeclaredOnlyIfAvailable: Bool {
			!isRequired && !readers.contains(.receiving)
		}

		/// Whether a `@Sendable` function or closure in or beneath the body captures the value.
		var isCaptured = false
		/// Whether a closure that an `actor`’s initializer takes captures the value, in or beneath the body. Nothing outside the
		/// actor may use what isn't `Sendable` and such a closure holds, so what it captures has to be `Sendable`.
		var isCapturedByActor = false
		/// Whether the value is a level that goes to the initializer of an `actor`, the body's own or one beneath it, and that
		/// every caller can give away (`TypeBodies.markLevelsSentToActors()`).
		var isSentToActor = false
		/// Whether only types beneath the body's, or what fills its open places, read the value here, where the body's own type
		/// reads it through another row.
		var isReadOnlyBeneath = false
		/// Whether the row holds the value that the loop of the body was entered with (`TypeBodies.valuesKeptByLoops(_:)`).
		var isEnteredWithLoop = false
		/// Whether each type that reads the value through the row needs the label in another form, in its own body or beneath it.
		var isHiddenFromReaders = false
		/// Whether the value is such a level that some caller can’t give away, since the member that returns it is handed values
		/// that may not be `Sendable`, or any value where it is a loop’s: the function takes a closure that reads the level, and
		/// calls it for each read.
		var isReadByClosureForActor = false
		/// Whether that closure’s result isn’t `sending`: a caller reads the level once for every actor of a loop, from a member
		/// that is handed only values which SafeDI knows to be `Sendable`
		/// (`SeamSignature.ScopeEnum.Case.isLevelOfLoopTakenByActor`), or from a member of another library that doesn’t say so
		/// either, whose place holds the level (`SeamSignature.ScopeEnum.Case.isLevelInPlaceTakenByActor`).
		var isReadUncheckedForActor = false
		/// Whether the builders and lazy wrappers of the actor that the body builds call that closure themselves, so that Swift
		/// refuses the actor (`TypeBodies.actorsWithPlacesAppsMustFill(among:callers:countingStepsIn:)`).
		var isReadByWrappersOfActor = false
		/// Whether some caller’s closure reads the level from a member of a plain level, so that a lazy value which fills a place of
		/// the actor calls the closure itself and Swift refuses the actor (`TypeBodies.markLevelsSentToActors(forMockGeneration:)`).
		var isReadByLazyPlacesOfActor = false
	}

	/// A row's use by one call of the body: the call's index, and the called body's row it answers.
	struct RowUse: Sendable {
		let call: Int32
		let row: Int32
	}

	/// What a root binds before its items: the values a mock root or a library's initializer takes, which answer reads as a
	/// type's forwarded properties do, and the names it binds a value or an item under where that is not its label. A root of
	/// an app binds none.
	struct RootBindings: Sendable {
		var values = [Property]()
		/// Whether a dependency that the root's type declares is the declaration of the equal one among `values`, as for what a
		/// library's initializer takes. What a mock takes is no dependency its type is forwarded.
		var declaresValuesByDependencies = false
		/// Where each of `values` comes from, by its position.
		var origins = [ValueOrigin]()
		/// Those of `values` that the root takes for an item it otherwise builds, which what an item bound before that one
		/// builds reads in its place (`TypeBodies.readParametersOfItemsBoundLater()`).
		var parametersOfItems = Set<Property>()
		/// The name a mock binds each of `values` under, by its position, as two of them may be of one label and type; empty for
		/// a library's root, which binds each under its label.
		var namesOfValues = [String]()
		/// The name what a mock builds reads each of `values` under, by its position. It is another than the root's own
		/// construction reads where the mock hands on an override that stands in front of a value its type is forwarded.
		var namesOfValuesHandedOn = [String]()
		/// The names the root binds its items under where that is not their label.
		var namesApart = [Property: String]()
		/// What reads each of `values` that a library's initializer takes as a closure and calls: its parameter's name and a call.
		/// A rename of the library type's that keeps its label is bound to the label itself.
		var callsByValue = [Property: String]()
		/// The library whose own tree the root is, whose initializer takes what the root reads from above.
		var library: Library?
		/// The values of overrides that the mocked type receives itself only if available, each as the instance.
		var overridesReceived = Set<Property>()
		/// The place of each child of the root among its children, empty where the declarations' own order holds. A mock passes
		/// `nil` to a read only if available that a required read of the same label in another form rules out, so such a read
		/// orders no child of the root and closes no loop of its builders, which only the mock's own world tells.
		var placesOfChildren = [Property: ChildPlace]()

		/// Adds what a mock binds under `name`.
		mutating func append(_ value: Property, as name: String, from origin: ValueOrigin) {
			values.append(value)
			origins.append(origin)
			namesOfValues.append(name)
			namesOfValuesHandedOn.append(name)
		}
	}

	/// Where a root builds one of its children.
	struct ChildPlace: Sendable {
		let position: Int
		/// The loop of builders the child is a member of, or -1.
		let loop: Int32
		/// Its position in a tree without places, in which `SafeDIOverrides` lists it.
		let inlinePosition: Int32
	}

	/// A library type whose own tree a root builds, as its signature describes it.
	struct Library: Sendable {
		init(of seamRoot: ScopeGenerator.SeamRoot, type: TypeDescription, positionByBuilder: [SeamSignature.ScopeEnum.Key: Int32], labelsOfMemos: Set<String>) {
			let signature = seamRoot.signature
			self.init(
				type: type,
				scopeEnums: signature.scopeEnums,
				builders: signature.builders,
				positionByBuilder: positionByBuilder,
				holes: signature.holes,
				labelsOfMemos: labelsOfMemos,
				parameterNames: Set(signature.parameters.map(\.internalName) + signature.builders.map(\.internalName)),
			)
			propertiesStartingLast = seamRoot.propertiesStartingLast
		}

		/// The public mock of `type`, whose `mock()` takes `builders`, which hold what its places are built with.
		init(ofPublicMockOf type: TypeDescription, builders: DependencyTreeGenerator.ShapedBuilders, positionByBuilder: [SeamSignature.ScopeEnum.Key: Int32]) {
			self.init(
				type: type,
				scopeEnums: builders.scopeEnums,
				builders: builders.builders,
				positionByBuilder: positionByBuilder,
				holes: builders.holes,
				labelsOfMemos: [],
				parameterNames: Set(builders.builders.map(\.internalName)),
			)
			var levelsToRead = [SeamSignature.ScopeEnum.Key]()
			for scopeEnum in builders.scopeEnums where scopeEnum.key.seamType == type {
				for enumCase in scopeEnum.cases {
					guard case let .fill(_, _, heldKey, _, _) = enumCase.kind else { continue }
					levelsToRead.append(heldKey)
				}
			}
			while let key = levelsToRead.popLast() {
				guard levelsInFills.insert(key).inserted, let scopeEnum = enumsByKey[key] else { continue }
				for enumCase in scopeEnum.cases {
					switch enumCase.kind {
					case let .nested(heldKey, _, _),
					     let .inner(heldKey, _, _),
					     let .fill(_, _, heldKey, _, _):
						levelsToRead.append(heldKey)
					case .place:
						break
					}
				}
			}
		}

		private init(type: TypeDescription, scopeEnums: [SeamSignature.ScopeEnum], builders: [SeamSignature.Builder], positionByBuilder: [SeamSignature.ScopeEnum.Key: Int32], holes: [SeamSignature.Hole], labelsOfMemos: Set<String>, parameterNames: Set<String>) {
			self.type = type
			self.positionByBuilder = positionByBuilder
			self.holes = holes
			self.labelsOfMemos = labelsOfMemos
			self.parameterNames = parameterNames
			self.scopeEnums = scopeEnums
			enumsByKey = Dictionary(scopeEnums.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
			var chainsToVisit = [[SeamSignature.ScopeEnum.Key]]()
			for scopeEnum in scopeEnums where scopeEnum.key.seamType == type {
				for (position, enumCase) in scopeEnum.cases.enumerated() {
					if case let .fill(innerKey, _?, heldKey, _, _) = enumCase.kind {
						chainsToVisit.append([innerKey, heldKey])
						levelsReturned.insert([innerKey, heldKey])
						levelsHeldByOthers.insert(heldKey)
					}
					guard let property = enumCase.property else { continue }
					let label = property.label
					casesByLabel[LabelInEnum(key: scopeEnum.key, label: label), default: []].append(position)
					let levelReturned: [SeamSignature.ScopeEnum.Key]? = switch enumCase.kind {
					case .place:
						nil
					case let .nested(heldKey, _, _),
					     let .inner(heldKey, _, _):
						[heldKey]
					case let .fill(innerKey, innerEnumType, heldKey, _, _):
						innerEnumType == nil ? [heldKey] : [innerKey, heldKey]
					}
					for place in [nil, property] {
						let member = MemberInEnum(key: scopeEnum.key, label: label, place: place, levelReturned: levelReturned)
						if positionByMember[member] == nil {
							positionByMember.setValue(position, for: member)
						}
					}
					// What a library type that the property opens is forwarded, only its call has: the values of each `Sendable` case,
					// and of a plain case that holds the opened library's own level.
					let handsOnlyForwardedValues = switch enumCase.kind {
					case .inner:
						true
					case .place, .nested, .fill:
						scopeEnum.key.isSendable
					}
					if !handsOnlyForwardedValues {
						labelsHandedByLabel[scopeEnum.key.describedType, default: [:]][label, default: []].formUnion(enumCase.values?.fields.map(\.property.label) ?? [])
					}
				}
			}
			var steps = 0
			while let chain = chainsToVisit.popLast() {
				steps += 1
				// A chain holds each level once, as the bodies of the levels' functions do.
				guard Set(chain).count == chain.count, levelsHolding.insert(chain).inserted else { continue }
				if chain.count > 2 {
					// The level that the chain's first one holds is one of the library's too.
					chainsToVisit.append(Array(chain.dropFirst()))
				}
				chainsToVisit += (enumsByKey[chain[0]]?.cases ?? []).lazy.map(\.levelsHeld).filter { !$0.isEmpty }.map { $0 + chain.dropFirst() }
			}
			GenerationWork.record(steps, by: .answeringReadsFromAbove)
			carrierValues = SeamCarrierValues(scopeEnums: scopeEnums.filter { $0.key.seamType == type })
			for builder in builders {
				read(builtTypeOf: builder)
			}
		}

		/// By the hole type of a place, the labels whose readers the signature has refused among what fills it: those that it lists for
		/// some place of the hole type as bound outside a `@Sendable` function, as handed on by nothing on some way to the place, or as
		/// made anew on the way round a loop. One type fills all of the places, so a label refused at one is refused at each.
		///
		/// Each place is read once.
		func labelsRefusedByHoleType() -> [SeamSignature.HoleType: Set<String>] {
			var labelsByHoleType = [SeamSignature.HoleType: Set<String>]()
			var steps = 0
			func note(_ uncarriedDeclarations: [SeamSignature.Hole.UncarriedDeclaration], _ cycleReentryDeclarations: [SeamSignature.Hole.CycleReentryDeclaration], at holeType: SeamSignature.HoleType) {
				steps += 1 + uncarriedDeclarations.count + cycleReentryDeclarations.count
				for declaration in uncarriedDeclarations {
					let isRefused = if case .boundOutsideSendableFunction = declaration.reason {
						true
					} else {
						!declaration.isHandedOn
					}
					if isRefused {
						labelsByHoleType[holeType, default: []].insert(declaration.property.label)
					}
				}
				for declaration in cycleReentryDeclarations where !declaration.isHandedToOptionalReads {
					labelsByHoleType[holeType, default: []].insert(declaration.property.label)
				}
			}
			for hole in holes {
				note(hole.uncarriedDeclarations, hole.cycleReentryDeclarations, at: hole.holeType)
				for facts in hole.factsOfOtherWays {
					note(facts.uncarriedDeclarations, facts.cycleReentryDeclarations, at: hole.holeType)
				}
			}
			GenerationWork.record(steps, by: .answeringReadsFromAbove)
			return labelsByHoleType
		}

		let type: TypeDescription
		/// The names under which the library's generated initializer reads its parameters, which none of its functions takes.
		let parameterNames: Set<String>
		/// Where each builder the library's initializer takes is among the values the root binds.
		let positionByBuilder: [SeamSignature.ScopeEnum.Key: Int32]
		let labelsOfMemos: Set<String>
		/// The library's enums, and those of the libraries it calls that its own hold, in the signature's order.
		private let scopeEnums: [SeamSignature.ScopeEnum]
		/// `scopeEnums` by key.
		let enumsByKey: [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum]
		let carrierValues: SeamCarrierValues
		/// The places that the library’s signature or the public mock lists.
		private let holes: [SeamSignature.Hole]
		/// What each type hands at each property that holds an open place or leads to one, `nil` being the library type itself:
		/// the labels of its values, all bound before the property. What a library type that the property opens is forwarded isn't
		/// among them.
		private(set) var labelsHandedByLabel = [TypeDescription?: [String: Set<String>]]()
		/// The properties of each type that start after their siblings: in a library's own tree, as its signature's values were
		/// listed (`ScopeGenerator.SeamRoot.propertiesStartingLast`), and in a public mock's, as the module's declarations say
		/// (`WaysToPlaces.propertiesStartingLast(beneath:)`).
		var propertiesStartingLast = [TypeDescription: [Property: SiblingOrder.Start]]()
		/// The libraries of other modules whose levels the library's own hold (`takesNothingToRead(_:of:)`).
		var librariesOfOtherModules = Set<TypeDescription>()
		/// The levels of other libraries whose places the library fills, each with the levels that its places hold, the library's
		/// own last: those the library's own levels return, and those that these lead to.
		private(set) var levelsHolding = Set<[SeamSignature.ScopeEnum.Key]>()
		/// The library's own levels that `levelsHolding` has others around.
		private(set) var levelsHeldByOthers = Set<SeamSignature.ScopeEnum.Key>()
		/// The levels a public mock's builders hand the types inside the fills of its calls. What `mock()` takes for a place
		/// doesn't reach a type there on a way around a loop that a lazily instantiated property closes.
		private var levelsInFills = Set<SeamSignature.ScopeEnum.Key>()

		/// Those of `levelsHolding` that a member of the library's own levels returns, for a type of the tree to hand on. Only the
		/// function of a level of another library can read the rest, of the level it is handed itself.
		private(set) var levelsReturned = Set<[SeamSignature.ScopeEnum.Key]>()
		/// The enums of other libraries whose levels the tree's functions form, whether or not the library publishes a way there.
		private var enumsOfCalledLibraries = [TypeDescription: [SeamSignature.ScopeEnum]]()
		private var typeOfEnumOfCalledLibrary = [SeamSignature.ScopeEnum.Key: TypeDescription]()
		/// The positions of the cases of each label of an enum.
		private var casesByLabel = TableByKey<LabelInEnum, [Int]>()
		/// The position of the first case that each look-up of a member finds: at most two entries per case.
		private var positionByMember = TableByKey<MemberInEnum, Int>()
		private var builtTypeByHoleType = [SeamSignature.HoleType: TypeDescription]()

		/// The type whose own enums hold the places beneath `builtType`: none, for the enums that `type`'s caller is handed,
		/// where the body is the root's, and where `type` builds itself again beneath the level its caller hands.
		func describedType(ofBodyBuilding builtType: TypeDescription, isRoot: Bool) -> TypeDescription? {
			isRoot || builtType == type && labelsHandedByLabel[type] == nil ? nil : builtType
		}

		/// Whether some way into a fill of a public mock's calls hands `type` a level of `holeType`'s places.
		func handsLevelInFill(to type: TypeDescription, of holeType: SeamSignature.HoleType) -> Bool {
			[false, true].contains { levelsInFills.contains(SeamSignature.ScopeEnum.Key(seamType: self.type, holeType: holeType, isSendable: $0, describedType: describedType(ofBodyBuilding: type, isRoot: false))) }
		}

		private struct LabelInEnum: Hashable {
			let key: SeamSignature.ScopeEnum.Key
			let label: String
		}

		private struct MemberInEnum: Hashable {
			let key: SeamSignature.ScopeEnum.Key
			let label: String
			/// The property that has the label, or `nil` for every property that has it.
			let place: Property?
			/// What the member returns, or `nil` for a place.
			let levelReturned: [SeamSignature.ScopeEnum.Key]?
		}

		/// The first case of the enum `key`, for the property `label`, whose member returns `level`, or that is the place where
		/// `level` is `nil`. A library's own level has a case for each place that the library fills, of which two may share a
		/// label and differ in type: `place` says which.
		func member(returning level: Level?, for label: String, atPlace place: Property? = nil, of key: SeamSignature.ScopeEnum.Key) -> (scopeEnum: SeamSignature.ScopeEnum, position: Int)? {
			guard let scopeEnum = enumsByKey[key] else { return nil }
			return positionByMember[MemberInEnum(key: key, label: label, place: place, levelReturned: level?.keys)].map { (scopeEnum, $0) }
		}

		/// What each case of the library’s plain levels binds, by the hole type of the places that the levels lead to, for
		/// `plainLevels(readingFromAbove:among:)` to ask of each label. The work is the cases and the values they take.
		func casesOfPlainLevels() -> [SeamSignature.HoleType: [PlainCase]] {
			Self.casesOfPlainLevels(of: scopeEnums) { $0.labelsBoundLater.union($0.fields.map(\.property.label)) }
		}

		/// The same of the plain levels among `scopeEnums`, where `labels` says which labels a case’s values bind.
		static func casesOfPlainLevels(of scopeEnums: [SeamSignature.ScopeEnum], binding labels: (SeamSignature.ScopeEnum.Values) -> Set<String>) -> [SeamSignature.HoleType: [PlainCase]] {
			var cases = [SeamSignature.HoleType: [PlainCase]]()
			var steps = 0
			for scopeEnum in scopeEnums where !scopeEnum.key.isSendable {
				for enumCase in scopeEnum.cases {
					let labels = enumCase.values.map(labels) ?? []
					steps += 1 + labels.count
					cases[scopeEnum.key.holeType, default: []].append(PlainCase(level: scopeEnum.key, levelHeld: enumCase.levelsHeld.last, labels: labels))
				}
			}
			GenerationWork.record(steps, by: .answeringReadsFromAbove)
			return cases
		}

		/// A case of a plain level, by what `plainLevels(readingFromAbove:among:)` asks of it.
		struct PlainCase {
			let level: SeamSignature.ScopeEnum.Key
			/// The level that the case leads to, or `nil` for a place.
			let levelHeld: SeamSignature.ScopeEnum.Key?
			/// The labels whose values the case takes or its type binds later.
			let labels: Set<String>
		}

		/// The plain levels that lead to a place on some way whose types declare no value `label`, so that what fills the place
		/// reads the one that stands above the level. The work is the `cases` of the place’s hole type.
		static func plainLevels(readingFromAbove label: String, among cases: [PlainCase]) -> Set<SeamSignature.ScopeEnum.Key> {
			var holders = [SeamSignature.ScopeEnum.Key: [SeamSignature.ScopeEnum.Key]]()
			var levelsLeft = [SeamSignature.ScopeEnum.Key]()
			for enumCase in cases where !enumCase.labels.contains(label) {
				if let levelHeld = enumCase.levelHeld {
					holders[levelHeld, default: []].append(enumCase.level)
				} else {
					levelsLeft.append(enumCase.level)
				}
			}
			GenerationWork.record(cases.count, by: .answeringReadsFromAbove)
			var levels = Set<SeamSignature.ScopeEnum.Key>()
			while let level = levelsLeft.popLast() {
				guard levels.insert(level).inserted else { continue }
				levelsLeft += holders[level] ?? []
			}
			return levels
		}

		/// What each case on the ways that the library’s plain levels lead to places binds, for
		/// `levels(readingFromAbove:among:)` to ask of each label: the cases of the plain levels, and those of the libraries
		/// that they lead through, plain and `Sendable`. The work is the cases and the values they take.
		func casesOnWaysToPlaces() -> [CaseOnWay] {
			var cases = [CaseOnWay]()
			var steps = 0
			for scopeEnum in scopeEnums where !scopeEnum.key.isSendable || scopeEnum.key.seamType != type {
				for enumCase in scopeEnum.cases {
					let labels = (enumCase.values?.labelsBoundLater ?? []).union(enumCase.values?.fields.map(\.property.label) ?? [])
					steps += 1 + labels.count
					// A level of a library that the signature doesn’t hold counts as reading from above.
					cases.append(CaseOnWay(level: scopeEnum.key, levelsHeld: enumCase.levelsHeld.filter { enumsByKey[$0] != nil }, labels: labels))
				}
			}
			GenerationWork.record(steps, by: .answeringReadsFromAbove)
			return cases
		}

		/// A case on the ways to a library’s places, by what `levels(readingFromAbove:among:)` asks of it.
		struct CaseOnWay {
			let level: SeamSignature.ScopeEnum.Key
			/// The levels that the case leads through, in turn: those of the libraries that hand on its last. None for a place.
			let levelsHeld: [SeamSignature.ScopeEnum.Key]
			/// The labels whose values the case takes or its type binds later.
			let labels: Set<String>
		}

		/// Whether what the library hands on in `level`, which the libraries of the level lead to in turn, reads a value from
		/// above it, by the levels that do (`levels(readingFromAbove:among:)`). A type of a library on the way that declares the
		/// value on every way through hides the one above.
		func isRead(through level: Level, among levelsReading: Set<SeamSignature.ScopeEnum.Key>) -> Bool {
			level.keys.allSatisfy { levelsReading.contains($0) || enumsByKey[$0] == nil }
		}

		/// The levels that lead to a place on some way whose types declare no value `label`, those of the libraries on the way
		/// included, so that what fills the place reads the one that stands above the level. The work is the `cases` and the
		/// levels they hold.
		static func levels(readingFromAbove label: String, among cases: [CaseOnWay]) -> Set<SeamSignature.ScopeEnum.Key> {
			var casesByLevelHeld = [SeamSignature.ScopeEnum.Key: [Int]]()
			// How many of the levels that each case holds aren’t known to lead to a place yet.
			var levelsLeft = cases.map(\.levelsHeld.count)
			var pending = [SeamSignature.ScopeEnum.Key]()
			var steps = 0
			for (index, enumCase) in cases.enumerated() where !enumCase.labels.contains(label) {
				steps += enumCase.levelsHeld.count
				if enumCase.levelsHeld.isEmpty {
					pending.append(enumCase.level)
				} else {
					for level in enumCase.levelsHeld {
						casesByLevelHeld[level, default: []].append(index)
					}
				}
			}
			GenerationWork.record(cases.count + steps, by: .answeringReadsFromAbove)
			var levels = Set<SeamSignature.ScopeEnum.Key>()
			while let level = pending.popLast() {
				guard levels.insert(level).inserted else { continue }
				for index in casesByLevelHeld[level] ?? [] {
					levelsLeft[index] -= 1
					if levelsLeft[index] == 0 {
						pending.append(cases[index].level)
					}
				}
			}
			return levels
		}

		/// The member that returns `level` of the level that `fulfiller`, a library, has in this library's own tree where it fills
		/// `place` and its own places are filled too, which its enclosing call holds in `level`'s place; `nil` where
		/// it has none. The member of the family that holds `level`'s innermost level comes first.
		func member(ofLevelOf fulfiller: TypeDescription, returning level: Level, at place: Property) -> LevelStep? {
			guard fulfiller != type, let innermost = level.keys.last else { return nil }
			for isSendable in [innermost.isSendable, !innermost.isSendable] {
				let key = SeamSignature.ScopeEnum.Key(seamType: type, holeType: innermost.holeType, isSendable: isSendable, describedType: fulfiller)
				GenerationWork.record(1, by: .findingMembersOfFillersLevels)
				if let member = member(returning: level, for: place.label, atPlace: place, of: key) {
					return member
				}
			}
			return nil
		}

		/// The shortest way from `handedKey`, which the library is handed itself, to the level `key`, through members that take no
		/// values: the first found in the order of the enums' cases. `nil` where every way takes some.
		///
		/// Among equally short ways, one that starts at the property `label`, which the level is for, comes first. Otherwise the
		/// order the library declares its properties in would decide whether a loop's first round is built around the loop. Only
		/// levels no further from the property's than `key` is from the library's are looked at for one.
		func wayFromHandedLevel(_ handedKey: SeamSignature.ScopeEnum.Key, to key: SeamSignature.ScopeEnum.Key, for label: String, sharing waysByStart: inout [LevelWays.Start: LevelWays]) -> [LevelStep]? {
			let start = LevelWays.Start(key: handedKey, leadsThroughFills: true)
			guard let way = waysByStart[start, default: LevelWays(from: start)].way(to: key, in: self), let first = way.first else { return nil }
			for (heldKey, step) in levels(returnedAt: casesByLabel[LabelInEnum(key: first.scopeEnum.key, label: label)] ?? [], of: first.scopeEnum, leadsThroughFills: true) {
				let startOfProperty = LevelWays.Start(key: heldKey, leadsThroughFills: true)
				if let rest = waysByStart[startOfProperty, default: LevelWays(from: startOfProperty)].way(to: key, within: way.count - 1, in: self), rest.count == way.count - 1 {
					return [step] + rest
				}
			}
			return way
		}

		/// The shortest ways from the level `key` to the levels that it leads to through members that take no values, the levels of
		/// other libraries whose places the library fills included: of equally short ones, the first in the order of the enums'
		/// cases.
		///
		/// With `includingValuesOfOtherModules`, a member counts too that only the module which declares its values’ struct can
		/// call: such ways tell why no other leads to a level.
		func waysThroughFills(from key: SeamSignature.ScopeEnum.Key, includingValuesOfOtherModules: Bool = false) -> WaysThroughFills {
			WaysThroughFills(from: key, countedAs: includingValuesOfOtherModules ? .findingPlacesAskedForBefore : .answeringReadsFromAbove) { key in
				guard let scopeEnum = enumsByKey[key] else { return [] }
				return scopeEnum.cases.enumerated().compactMap { position, enumCase in
					let levelsHeld = enumCase.levelsHeld
					// What a place of a called library holds is the level that the library's fill is called with.
					let isPlace = if case .place = enumCase.kind {
						true
					} else {
						false
					}
					// A builder that is called with a value leads to no level that the library’s own code could read.
					guard isPlace && !enumCase.isHandedValueByInstantiator || !levelsHeld.isEmpty, takesNothingToRead(enumCase, of: scopeEnum) || includingValuesOfOtherModules && isReadOnlyByItsModule(enumCase, of: scopeEnum) else { return nil }
					return (position, levelsHeld)
				}
			}
		}

		/// The levels that the members of the enum `key` for the property `label` return, in the order of its cases.
		func levelsReturned(for label: String, of key: SeamSignature.ScopeEnum.Key) -> [SeamSignature.ScopeEnum.Key] {
			guard let scopeEnum = enumsByKey[key] else { return [] }
			return casesByLabel[LabelInEnum(key: key, label: label), default: []].compactMap { position in
				guard case let .nested(heldKey, _, _) = scopeEnum.cases[position].kind else { return nil }
				return heldKey
			}
		}

		/// The level `key` of a library that this one's tree calls, whose places hold the level `held`, made of
		/// levels that `ways` leads to: each of its members returns one, or a level made so itself. `nil` where some
		/// member would return what no way leads to.
		func level(_ key: SeamSignature.ScopeEnum.Key, holding held: SeamSignature.ScopeEnum.Key, madeOfLevelsOn ways: WaysThroughFills) -> MadeLevel? {
			var steps = 0
			defer { GenerationWork.record(steps, by: .answeringReadsFromAbove) }
			let calledEnums = scopeEnums(for: key)
			steps += calledEnums.count
			let calledEnumsByKey = Dictionary(calledEnums.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
			var keys = [key]
			var partByKey = [key: 0]
			var parts = [MadeLevel.Part]()
			while parts.count < keys.count {
				guard let scopeEnum = calledEnumsByKey[keys[parts.count]] else { return nil }
				var members = [MadeLevel.Member]()
				for enumCase in scopeEnum.cases {
					steps += 1
					let levelsOfMember = enumCase.levelsHeld
					guard let innermost = levelsOfMember.last else { return nil }
					if let way = ways.way(to: Level(keys: levelsOfMember + [held]), in: self) {
						members.append(.read(way: way))
					} else {
						let part = partByKey[innermost, default: keys.count]
						if part == keys.count {
							partByKey[innermost] = part
							keys.append(innermost)
						}
						members.append(.made(part: part, outerLevels: levelsOfMember.dropLast()))
					}
				}
				parts.append(MadeLevel.Part(scopeEnum: scopeEnum, members: members, levelHeld: held))
			}
			return MadeLevel(parts: parts)
		}

		/// Whether code of the library's module can read the member of `enumCase` with no value at hand.
		private func takesNothingToRead(_ enumCase: SeamSignature.ScopeEnum.Case, of scopeEnum: SeamSignature.ScopeEnum) -> Bool {
			enumCase.values?.fields.isEmpty ?? true && !isReadOnlyByItsModule(enumCase, of: scopeEnum)
		}

		/// Whether another module alone can read the member of `enumCase`, whatever values the member takes, if any. The member
		/// of a level that is no carrier's takes a struct even with no value to hand, and only the module that declares the
		/// struct can make it, unless its initializer is `public` (`isReadByOtherModules(inSendableEnum:)`).
		private func isReadOnlyByItsModule(_ enumCase: SeamSignature.ScopeEnum.Case, of scopeEnum: SeamSignature.ScopeEnum) -> Bool {
			librariesOfOtherModules.contains(scopeEnum.key.seamType) && enumCase.memberValuesTypeName != nil && !enumCase.isReadByOtherModules(inSendableEnum: scopeEnum.key.isSendable) && ReservedName.seamCarrier(ofEnum: scopeEnum.type) == nil
		}

		/// What the members at `positions` of `scopeEnum` return without taking values.
		private func levels(returnedAt positions: some Sequence<Int>, of scopeEnum: SeamSignature.ScopeEnum, leadsThroughFills: Bool) -> [(heldKey: SeamSignature.ScopeEnum.Key, step: LevelStep)] {
			var levels = [(heldKey: SeamSignature.ScopeEnum.Key, step: LevelStep)]()
			for position in positions where takesNothingToRead(scopeEnum.cases[position], of: scopeEnum) {
				switch scopeEnum.cases[position].kind {
				case let .nested(heldKey, _, _):
					levels.append((heldKey, (scopeEnum, position)))
				case let .fill(_, innerEnumType, heldKey, _, _) where leadsThroughFills && innerEnumType == nil:
					levels.append((heldKey, (scopeEnum, position)))
				case .place, .inner, .fill:
					continue
				}
			}
			return levels
		}

		/// What the members of the enum `key` return without taking values, in the order of the enum's cases.
		fileprivate func levels(returnedByMembersOf key: SeamSignature.ScopeEnum.Key, leadsThroughFills: Bool) -> [(heldKey: SeamSignature.ScopeEnum.Key, step: LevelStep)] {
			guard let scopeEnum = enumsByKey[key] else { return [] }
			return levels(returnedAt: scopeEnum.cases.indices, of: scopeEnum, leadsThroughFills: leadsThroughFills)
		}

		/// The level `key` as a type makes it that can read the levels `ways` lead to: where each way on from `key` comes to one
		/// of them before it comes to a place, the levels between are all the type has to make. `nil` where some way comes to a
		/// place first, and where the levels between, each written once for each way to it, are more than the library has.
		///
		/// Every level of one enum fills the same places, whichever way leads to it. The members of a level of the `Sendable`
		/// family are `@Sendable`, so none can read the plain level `ownKey`.
		func level(_ key: SeamSignature.ScopeEnum.Key, madeFrom ownKey: SeamSignature.ScopeEnum.Key, leadingOn ways: inout LevelWays) -> MadeLevel? {
			var keys = [key]
			var parts = [MadeLevel.Part]()
			defer { GenerationWork.record(parts.count, by: .answeringReadsFromAbove) }
			while parts.count < keys.count {
				let key = keys[parts.count]
				guard keys.count <= enumsByKey.count, ownKey.isSendable || !key.isSendable, let scopeEnum = enumsByKey[key] else { return nil }
				var members = [MadeLevel.Member]()
				for enumCase in scopeEnum.cases {
					guard case let .nested(heldKey, _, _) = enumCase.kind else { return nil }
					if let way = ways.way(to: heldKey, in: self) {
						members.append(.read(way: way))
					} else {
						members.append(.made(part: keys.count, outerLevels: []))
						keys.append(heldKey)
					}
				}
				parts.append(MadeLevel.Part(scopeEnum: scopeEnum, members: members))
			}
			return MadeLevel(parts: parts)
		}

		/// The plain level `key` as a type makes it of the `Sendable` family’s level for the same places, which `ways` lead to.
		/// Both name a member by the property it leads through and by the family of what it returns, so each member of the plain
		/// one returns what the member of that name does. `nil` where nothing leads to the `Sendable` level, and where a member
		/// of that name is missing or takes a value.
		func plainLevel(_ key: SeamSignature.ScopeEnum.Key, leadingOn ways: inout LevelWays) -> MadeLevel? {
			guard let scopeEnum = enumsByKey[key], let sendableEnum = enumsByKey[key.ofSendableFamily], let way = ways.way(to: sendableEnum.key, in: self) else { return nil }
			GenerationWork.record(scopeEnum.cases.count + sendableEnum.cases.count, by: .answeringReadsFromAbove)
			let steps = sendableEnum.cases.indices.filter { takesNothingToRead(sendableEnum.cases[$0], of: sendableEnum) }.map { (sendableEnum.cases[$0].name, (sendableEnum, $0)) }
			let stepByName = Dictionary(steps, uniquingKeysWith: { first, _ in first })
			let members = scopeEnum.cases.compactMap { stepByName[$0.name] }.map { MadeLevel.Member.read(way: way + [$0]) }
			return members.count == scopeEnum.cases.count ? MadeLevel(parts: [MadeLevel.Part(scopeEnum: scopeEnum, members: members)]) : nil
		}

		/// The library's own level, or that of a type of its tree, that the places of `level` hold, which a function hands on by
		/// forming the levels around it; `nil` where the library has no such level. A root (`isReadByRoot`) is handed only the
		/// library's own, and only a type of the tree that of a type. No enum of the library publishes a way there: only a library
		/// that fills a place of another one it calls builds it again.
		func levelOfTree(heldAtPlacesOf level: Level, isReadByRoot: Bool) -> Level? {
			guard level.keys.count > 1, let key = level.keys.last, key.seamType == type, (key.describedType == nil) == isReadByRoot, enumsByKey[key] != nil,
			      // No member of a level of the `Sendable` family can capture a plain one.
			      key.isSendable || level.keys.allSatisfy({ !$0.isSendable })
			else { return nil }
			return Level(keys: [key])
		}

		/// Notes the enums of the library `calledLibrary`, which the tree calls, itself or through others.
		mutating func read(_ scopeEnums: [SeamSignature.ScopeEnum], ofCalledLibrary calledLibrary: TypeDescription) {
			guard enumsOfCalledLibraries.updateValue(scopeEnums, forKey: calledLibrary) == nil else { return }
			for scopeEnum in scopeEnums where typeOfEnumOfCalledLibrary[scopeEnum.key] == nil {
				typeOfEnumOfCalledLibrary[scopeEnum.key] = scopeEnum.type
			}
		}

		/// Notes how `builder`, the library's own or one that a library the tree calls takes, spells what its places build.
		mutating func read(builtTypeOf builder: SeamSignature.Builder) {
			guard builtTypeByHoleType[builder.enumKey.holeType] == nil else { return }
			builtTypeByHoleType[builder.enumKey.holeType] = builder.parameterType.genericArgumentsOfThisAndEnclosingTypes.last
		}

		/// The enums of the library that the level of `key` is of: this one, or one that the tree calls.
		func scopeEnums(for key: SeamSignature.ScopeEnum.Key) -> [SeamSignature.ScopeEnum] {
			key.seamType == type ? scopeEnums : enumsOfCalledLibraries[key.seamType] ?? []
		}

		/// The type of `level`, as the library's extension spells it.
		func type(of level: Level) -> TypeDescription {
			var typesOfHeldLevels = TypesOfHeldLevels()
			return type(of: level, sharing: &typesOfHeldLevels)
		}

		/// The type of `level`, as `type(of:)` gives it, which shares the types within it with those that `typesOfHeldLevels`, the
		/// library's alone, has given before.
		func type(of level: Level, sharing typesOfHeldLevels: inout TypesOfHeldLevels) -> TypeDescription {
			let holeType = level.keys[level.keys.count - 1].holeType
			let type = typesOfHeldLevels.type(of: level.keys[...], building: builtTypeByHoleType[holeType] ?? holeType.builtType, typeOfEnum: typeOfEnum(of:))
			guard level.isReturnedByClosure || !level.forwarded.isEmpty else { return type }
			let function = TypeDescription.closure(arguments: level.forwarded, isAsync: false, doesThrow: false, returnType: type)
			return level.isReturnedByClosure || level.isFunctionOfForwardedSendable ? .attributed(function, specifiers: [], attributes: ["Sendable"]) : function
		}

		private func typeOfEnum(of key: SeamSignature.ScopeEnum.Key) -> TypeDescription? {
			guard let scopeEnum = enumsByKey[key] else { return typeOfEnumOfCalledLibrary[key] }
			return key.seamType == type ? SeamSignature.ScopeEnum.nestedType(named: scopeEnum.typeName, in: scopeEnum.rootTypeName) : scopeEnum.type
		}
	}

	/// What a mock adds to how a type is built: the function that constructs it, the type its own function returns, and
	/// what the configuration of its type holds.
	struct MockConstruction: Sendable {
		/// Whether the type is built with its hand-written mock method in place of its initializer.
		var usesHandWrittenMock = false
		/// What overrides how the type is built, which its function takes.
		var override = Override.none
		/// Whether the type's configuration overrides how it is built, rather than a closure alone.
		var hasConfiguration: Bool {
			override == .configuration
		}

		/// The arguments of the construction that are fields of the configuration, each with its position among the arguments.
		var fieldArguments = [(position: Int, argument: Initializer.Argument)]()
		/// The type the property asks for, where the type has no configuration and is built as another type: the closure that
		/// overrides it returns that type, so its own function does too.
		var builtAs: TypeDescription?
		/// Whether the type is wrapped in the eraser of `builtAs` where it is constructed.
		var isErasedToBuiltAs = false

		/// Has the function of `node`'s type return the type its property asks for, as the closure that overrides it does.
		mutating func returnPropertyType(of node: TypeFactsDeclaration) {
			guard let type = node.property?.typeDescription.asInstantiatedTypeSpelledAsDeclared, type != node.scope.instantiable.concreteInstantiable else { return }
			builtAs = type
			isErasedToBuiltAs = node.key.erasedToConcreteExistential
		}
	}

	/// A builder that a call hands a library's initializer, or another module's public mock.
	struct BuilderArgument: Sendable {
		/// Where it stands among all the call's arguments.
		let position: Int
		let label: String
		/// The enum of the level its closures are handed.
		let enumKey: SeamSignature.ScopeEnum.Key
		/// The item that forms the builder's level.
		let spot: Int32
	}

	/// What a mock's overrides hold for a type it builds.
	enum Override: Hashable, Sendable {
		/// Nothing: the type is built in a fill of a call, whose places no overrides describe, or nothing can be handed what
		/// its call passes.
		case none
		/// The one closure that builds the type.
		case closure
		/// The type's configuration.
		case configuration
		/// The overrides the called public mock takes itself.
		case overridesOfCalledMock
		/// The closure that takes the place of the call of a public mock that takes no overrides.
		case closureInPlaceOfCall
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
		/// A call of another module's library type, or of its public mock (`Scope.calledBuilders`): it reads the parameters
		/// of the tier it calls, and hands each builder the call passes the function of the builder's level, one item each,
		/// in the order the called signature lists its builders.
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
		/// The call whose level this is hands it, in the only round there is or in every one, so the call's own callers declare it.
		case ofCallersValue
		/// A library beneath the one the call calls is handed it, by the call another library makes, or a type of the called
		/// library hands it on where a loop opens the called type again, so no declaration the call's own callers bind need be
		/// it.
		case ofLibrarysValue
	}

	/// One member of a level's function: what the library hands its case, which the case's fill or held level reads first.
	struct Member: Sendable {
		init(fields: [Property], handedWrappers: [HandedWrapper?], boundByPublicMockRoot: [Bool], carriesSharedLazyValue: [Bool], labelsPassingWrappers: Set<String>, labelBeingMade: String?, place: SeamSignature.Hole?) {
			self.fields = fields
			self.handedWrappers = handedWrappers
			self.boundByPublicMockRoot = boundByPublicMockRoot
			self.carriesSharedLazyValue = carriesSharedLazyValue
			self.labelsPassingWrappers = labelsPassingWrappers
			self.labelBeingMade = labelBeingMade
			self.place = place
			positionsByLabel = Dictionary(grouping: fields.indices, by: { fields[$0].label })
		}

		/// The values the library hands at the case, as the case's struct holds them, in its order.
		let fields: [Property]
		/// The indices of the fields of each label, in order: a fill can read as many labels as the case has fields.
		let positionsByLabel: [String: [Int]]
		/// The value each field wraps, where the field is a lazy wrapper a library makes around a value its caller hands it, by
		/// the field's index: no type declares the wrapper. So is a field without a wrapper that holds the caller's value in every round.
		let handedWrappers: [HandedWrapper?]
		/// Whether a public mock's root binds each field before its tree, by the field's index: no type above the place need
		/// declare the label then (`SeamSignature.Hole.Field.isBoundByPublicMockRoot`).
		let boundByPublicMockRoot: [Bool]
		/// Whether each field is a lazy value whose wrapper carries what creates it for every thread, by the field's index
		/// (`SeamSignature.ScopeEnum.Case.labelsOfSharedLazyValues`).
		let carriesSharedLazyValue: [Bool]
		/// Where each field is declared: above the case's first place, then above each other place of the case that declares
		/// its label, in the order the library lists its places, each once. A remedy that changes the field's type names them
		/// all.
		var declarationsOfFields = [[FieldDeclaration]]()
		/// Whether each field holds, at every place of the case, what the library's caller hands its initializer: a parameter of
		/// the library whose level the member is of.
		var fieldsAreParameters = [Bool]()
		/// The labels whose reads by the case's fill pass wrappers (`ReadValue.passesWrappers`), at every place of the case.
		let labelsPassingWrappers: Set<String>
		/// The label of the value in whose own tree the places stand that the member leads to, or `nil` where there is none
		/// (`SeamSignature.ScopeEnum.Case.labelBeingMade`).
		let labelBeingMade: String?
		/// The labels a loop of the library's tree hands the case as parameters of its functions, above some place
		/// of the case, in any call that shares the level's function.
		var loopParameters = Set<LoopParameter>()
		/// The place the member fills, for a member that calls a fill: the case's first place.
		let place: SeamSignature.Hole?

		/// Whether what the library hands at the case under `label`, if anything, is what the library's caller hands it.
		func handsOnlyParameter(named label: String) -> Bool {
			!loopParameters.contains { $0.property.label == label }
				&& fields.indices.allSatisfy { fields[$0].label != label || fieldsAreParameters.indices.contains($0) && fieldsAreParameters[$0] }
		}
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

	init(scope: ConstructionScope, isSendable: Bool, isRoot: Bool, isBuiltInFill: Bool = false, kind: Kind = .type, mockConstruction: MockConstruction = MockConstruction(), boundByRoot: RootBindings = RootBindings(), leadsToPlaceOf library: TypeDescription? = nil) {
		self.scope = scope
		self.isSendable = isSendable
		self.isRoot = isRoot
		self.isBuiltInFill = isBuiltInFill
		self.kind = kind
		self.mockConstruction = mockConstruction
		namingType = scope.instantiable.concreteInstantiable
		let dependencies = scope.instantiable.dependencies
		let positionsOfForwarded = switch kind {
		case .type, .libraryCall:
			if isRoot {
				Self.dependencies(declaring: boundByRoot.values, among: boundByRoot.declaresValuesByDependencies ? dependencies : [])
			} else {
				dependencies.indices.filter { dependencies[$0].source == .forwarded }.map(Int32.init)
			}
		case .level, .placeBuilder:
			[Int32]()
		}
		given = Given(
			library: library,
			forwarded: isRoot ? boundByRoot.values : positionsOfForwarded.map { dependencies[Int($0)].property },
			forwardedDependencies: positionsOfForwarded,
			boundByRoot: boundByRoot,
		)
	}

	/// The dependency among `dependencies` that declares each of `values`, by its position, or -1 for a value that a library’s
	/// initializer takes and its type declares nowhere.
	private static func dependencies(declaring values: [Property], among dependencies: [Dependency]) -> [Int32] {
		guard !values.isEmpty else { return [] }
		var positionByProperty = [Property: Int32]()
		for (position, dependency) in dependencies.enumerated() where !dependency.source.isReceived {
			positionByProperty[dependency.property] = Int32(position)
		}
		return values.map { positionByProperty[$0] ?? -1 }
	}

	/// What a body is made with and keeps, which every copy of the body shares: a pass over the bodies copies each one it reads, and
	/// a copy holds one reference rather than each of these.
	private final class Given: Sendable {
		init(library: TypeDescription?, forwarded: [Property], forwardedDependencies: [Int32], boundByRoot: RootBindings) {
			self.library = library
			self.forwarded = forwarded
			self.forwardedDependencies = forwardedDependencies
			labelsOfMemos = boundByRoot.library?.labelsOfMemos ?? []
			positionByBuilder = boundByRoot.library?.positionByBuilder ?? [:]
			callsByForwarded = boundByRoot.callsByValue
			namesApart = boundByRoot.namesApart
			namesOfValues = boundByRoot.namesOfValues
			namesOfValuesHandedOn = boundByRoot.namesOfValuesHandedOn
			overridesReceivedByRoot = boundByRoot.overridesReceived
			originsOfValuesOfRoot = boundByRoot.origins
			parametersOfItems = boundByRoot.parametersOfItems
			placesOfChildren = boundByRoot.placesOfChildren
		}

		let library: TypeDescription?
		let labelsOfMemos: Set<String>
		let positionByBuilder: [SeamSignature.ScopeEnum.Key: Int32]
		let forwarded: [Property]
		let forwardedDependencies: [Int32]
		let callsByForwarded: [Property: String]
		let originsOfValuesOfRoot: [ValueOrigin]
		let parametersOfItems: Set<Property>
		let overridesReceivedByRoot: Set<Property>
		let placesOfChildren: [Property: ChildPlace]
		let namesApart: [Property: String]
		let namesOfValues: [String]
		let namesOfValuesHandedOn: [String]
	}

	private let given: Given
	/// The type's scope, or, for a level of a library, that of the call which reaches the most levels among those that share
	/// the level's function (`CallsOfLibraryLevelGroup.widest`).
	var scope: ConstructionScope
	/// The type the name of a level's function names beside the level (`CallsOfLibraryLevelGroup.narrowest`): the scope's own for
	/// any other body.
	var namingType: TypeDescription
	var kind: Kind
	/// The library whose own tree the body is built in, where the body leads to an open place of it.
	var library: TypeDescription? {
		given.library
	}

	/// For a library's own root, the labels of the values it takes in a wrapper the library makes around what its caller
	/// hands it, and where each of its builders is among what it takes.
	var labelsOfMemos: Set<String> {
		given.labelsOfMemos
	}

	var positionByBuilder: [SeamSignature.ScopeEnum.Key: Int32] {
		given.positionByBuilder
	}

	/// For a library's call, those of `TypeBodies.labelsReceivedByInnerLibraries` that the called library's tree declares on some
	/// way to a place. Under any other of them, a library that the called one calls gets what this call hands the called one.
	var labelsDeclaredAboveInnerLibraries = Set<String>()
	/// The levels of the library's tree the body reads.
	var levelUses = [LevelUse]()
	/// The members of a level's body, by item; empty for any other body.
	var members = [Member]()
	/// The carrier a level's function returns, spelled over what its places build as the call's builder spells it; `nil` for
	/// any other body.
	var carrierType: TypeDescription?
	/// For a level of a library the called library calls (`SeamSignature.ScopeEnum.Case.Kind.fill`), the body of the closure
	/// its function takes for what its places hold (`Kind.placeBuilder`); -1 for any other body. What the places hold is the
	/// caller's, so one function serves every level that holds this one, and is generic over it.
	var placeBuilder: Int32 = -1
	/// Whether a level's function is generic over what its places hold: its caller's closure makes that (`placeBuilder`), or
	/// nothing fills the places, whose type the function leaves for Swift to read from the library's own declaration. The
	/// module may have another type of the name that the library writes, or see one that SafeDI doesn't know of.
	var isGenericOverBuiltType = false
	/// For a level of a library the called library calls, in a library's own tree whose caller fills places beneath what the
	/// level's places hold: the levels that its places hold, the outermost first, which its function then builds itself.
	/// What leads to those open places is handed level by level, so no closure of the caller's can build what the places hold.
	var levelsHeldAtPlaces = [SeamSignature.ScopeEnum.Key]()
	/// The group of a level, by its index in `TypeBodies`; -1 for any other body.
	var levelGroup = -1
	/// The place of a level among those of its library call (`TypeBodies`' walk from the library's builders), after those of
	/// each call that reaches more levels; -1 for any other body.
	var levelPosition: Int32 = -1
	/// For a level with a `placeBuilder`, whether nothing the function writes is read from the code around it, by it or by a
	/// function it calls: then the module's file scope declares it once, for every root. Never in the bodies of mocks.
	var isDeclaredOncePerModule = false
	let isSendable: Bool
	let isRoot: Bool
	/// Whether a mock builds the type in a fill of a call, where no overrides reach it; `false` for a production root's types.
	let isBuiltInFill: Bool
	/// What a mock adds to how the type is built; nothing for a production root's types.
	var mockConstruction: MockConstruction
	/// What the type is forwarded, in the order it declares it; for a root, the values it takes.
	var forwarded: [Property] {
		given.forwarded
	}

	/// The dependency each of `forwarded` is, by its position in the type's declaration, or -1 for a root's value that
	/// is none (`RootBindings.declaresValuesByDependencies`).
	var forwardedDependencies: [Int32] {
		given.forwardedDependencies
	}

	/// What reads those of `forwarded` that a library's initializer calls (`RootBindings`).
	private var callsByForwarded: [Property: String] {
		given.callsByForwarded
	}

	/// Where each of `forwarded` comes from, for a mock root (`RootBindings.origins`); empty for every other body.
	var originsOfValuesOfRoot: [ValueOrigin] {
		given.originsOfValuesOfRoot
	}

	/// Those of a root's `forwarded` that it takes for an item it otherwise builds (`RootBindings.parametersOfItems`).
	var parametersOfItems: Set<Property> {
		given.parametersOfItems
	}

	/// The values of overrides that a mock’s root receives itself (`RootBindings.overridesReceived`), empty for every other body.
	var overridesReceivedByRoot: Set<Property> {
		given.overridesReceivedByRoot
	}

	/// The place of each child of a mock's root (`RootBindings.placesOfChildren`), empty for every other body.
	var placesOfChildren: [Property: ChildPlace] {
		given.placesOfChildren
	}

	/// The names a root binds its items under in place of their labels (`RootBindings`).
	private var namesApart: [Property: String] {
		given.namesApart
	}

	/// The names a mock's root binds each of `forwarded` under (`RootBindings`); empty for every other body.
	private var namesOfValues: [String] {
		given.namesOfValues
	}

	private var namesOfValuesHandedOn: [String] {
		given.namesOfValuesHandedOn
	}

	/// The values of a mock root's overrides that a type beneath reads under a rename
	/// (`TypeBodies.overridesReadUnderRename()`), empty for every other body.
	var overridesReadUnderRename = Set<Property>()
	/// By item of a mock's root that makes a value: which of the values handed to the root is the override that stands before it
	/// (`TypeBodies.valuesMadeBehindOverrides()`).
	var overridesBeforeMadeValues = [Int32: Int32]()
	/// The loops (`TypeBodies.loopsOfTypes()`) in which other types build a mock root's type again, empty for every other body
	/// and where no type reads a value only if available.
	var loopsOfMockedType = Set<Int>()
	/// The loops that a public mock's root enters from outside through a property by which a type in the loop builds the same
	/// type, empty for every other body and where no type reads a value only if available.
	var loopsEnteredThroughOwnProperty = Set<Int>()
	var items = [Item]()
	/// The type's own reads: an alias's, then its initializer's.
	var reads = [Read]()
	var calls = [Call]()
	var rows = [Row]()
	var arguments = [ConstructionArgument]()
	/// The builders a call hands the function it calls, in the function's order; empty for any other body.
	var builderArguments = [BuilderArgument]()
	/// The rows in the order the body's function takes them.
	var rowsInParameterOrder = [Int32]()
	/// The loop of calls the body is in, which bodies that call one another, directly or through others, share: the first of
	/// their indexes.
	var loopOfCalls: Int32 = -1
	/// Whether the body calls itself, directly or through others.
	var isInLoopOfCalls = false
	/// The names the body binds or is forwarded, which hide the same names around its function.
	var ownNames = Set<String>()
	/// The indexes of `calls` in the order a type’s configuration lists what they build: that of a tree without places, since
	/// a module’s mocks share the configuration, and a value stands before what reads it wherever a place makes it start later.
	var callsInConfigurationOrder: [Int] {
		reorderedCalls.isEmpty ? Array(calls.indices) : reorderedCalls
	}

	/// The index of the call at `position` among `callsInConfigurationOrder`.
	func call(atConfigurationPosition position: Int) -> Int {
		reorderedCalls.isEmpty ? position : reorderedCalls[position]
	}

	/// `callsInConfigurationOrder` of a body of a public mock that leads to a place; empty for any other body.
	var reorderedCalls = [Int]()
	/// Whether the type declares a dependency that nothing in the module provides, which a mock may hold an override for.
	var declaresUnprovidedValue = false
	/// The uses of each row by a call, in the calls' order and each in the order the called function takes its rows: those of row `i` from `rowUseStarts[i]` on.
	var rowUses = [RowUse]()
	var rowUseStarts = [Int32]()
	/// The uses of levels that the body makes one after another before an item, by the item’s position, where making them can
	/// create an object: as the types declare the places that the levels lead to (`TypeBodies.orderLevelsHandedLazyValues()`).
	var levelUsesInPlaceOrder = [Int32: [Int32]]()
	/// For the closure a level's function takes, the calls that read what the function hands it, by row.
	var handedUses = [[HandedUse]]()
	/// The body's own reads that each row answers, by their index, those of row `i` from `rowReadStarts[i]` on.
	var rowReads = [Int32]()
	var rowReadStarts = [Int32]()
	/// The positions in `forwarded` of the values that answer the body's own reads.
	var forwardedPositionsRead = Set<Int>()
	/// The first item the body builds through an erased instantiator that does not forward what its type is forwarded, which
	/// no root that reaches the body may.
	var erasedInstantiatorMismatch: ErasedInstantiatorForwardedPropertiesMismatchError?
	/// The body’s places that a public mock would hand `nil` though a type around the body reads the builder for them, which
	/// no mock that reaches the body may.
	var placesLostInFill = [PlaceLostInFill]()
	/// The modules a file that holds the body imports for the types the body builds (`TypeFactsImports`).
	var fulfillers = Set<FulfillerImports.Fulfiller>()
	/// For a level of a library, whether an `actor` keeps what its places hold: the level's own type is one, or a level that leads
	/// here is such a level (`TypeBodies.markLevelsBeneathActors()`).
	var isBeneathActor = false
	/// Whether the level is one that a library gives an `actor` as `sending`: its own type is that `actor`.
	var isLevelOfActor = false
	/// For a level beneath an `actor`, whether its own type is that `actor` or a further one.
	var isLevelOfActorsPlaces = false
	/// For a level beneath an `actor`, the members that are places which the library builds while it makes the `actor`: no builder
	/// and no lazy value stands between the two, so the `actor` keeps what such a member returns and never calls the member.
	var placesBuiltWithActor = Set<Int32>()
	/// Whether the function hands the initializer of an `actor` something: its own type's, or that of a type it constructs in
	/// place. An extension’s `instantiate` method is no initializer of the type.
	var handsValuesToActor = false
	/// The loop members made inside a `@Sendable` function, by item: empty in a body without a loop.
	var isMadeInSendableFunction = [Bool]()

	/// One argument of the type's initializer.
	enum ConstructionArgument: Sendable {
		/// Read where the type is constructed, by the read's index.
		case read(label: String, read: Int32)
		/// A builder that a mock takes for the places its call of another module's public mock fills with nothing, by the
		/// index of its read: a level without a scope of its own is made of it.
		case levelWithoutScope(label: String, read: Int32)
		/// A property the body binds or is forwarded, its value spelled already.
		case bound(label: String, value: String)
	}

	/// Whether a `@Sendable` function or closure stands between `call` and where `answer`, one of its answers, is bound.
	func captures(_ answer: Answer, for call: Call) -> Bool {
		switch answer {
		case let .handed(handing, _):
			// The closure of the call that hands the value binds it, and those within it capture it.
			call.within.contains { $0 > handing && calls[Int($0)].handsSendableClosure }
		case .item, .made, .forwarded, .field, .row, .level, .nothing, .notBoundYet:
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

	/// Whether the member at `spot` of a level gives the level that it returns to an `actor`
	/// (`SeamSignature.ScopeEnum.Case.isLevelSentToActor`).
	func givesLevelToActor(at spot: Int) -> Bool {
		guard case let .level(key) = kind, let level = scope.seamCall?.calledBuilders.enumsByKey[key], level.cases.indices.contains(spot) else { return false }
		return level.cases[spot].isLevelSentToActor
	}

	/// Whether the body calls another module's library type, or one of its own module's as another module would.
	var isLibraryCall: Bool {
		switch kind {
		case .libraryCall: true
		case .type, .level, .placeBuilder: false
		}
	}

	/// Whether the body’s own type is an `actor` that the body constructs by an initializer. An extension’s `instantiate`
	/// method is no initializer of the type.
	var constructsActor: Bool {
		switch kind {
		case .type, .libraryCall:
			!isRoot && scope.instantiable.declarationType == .actorType
		case .level, .placeBuilder:
			false
		}
	}

	/// Whether the body hands an `actor`’s initializer what it takes: that of an `actor` it constructs, or its own as a root.
	var buildsForActor: Bool {
		constructsActor || isRoot && scope.instantiable.declarationType == .actorType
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

	/// The call of the index `index`, with the item it builds and what the body is, read together: an array hands each reader of a
	/// body a copy of all that it holds.
	func call(at index: Int) -> (made: Call, item: Item, kind: Kind) {
		let made = calls[index]
		return (made, items[Int(made.spot)], kind)
	}

	/// The level that the use of the index `use` reads and where, read together as in `call(at:)`.
	func levelAndSpot(ofUse use: Int) -> (level: Int32, spot: Int32) {
		(levelUses[use].level, levelUses[use].spot)
	}

	/// Adds `use`, and returns its index.
	mutating func append(_ use: LevelUse) -> Int {
		levelUses.append(use)
		return levelUses.count - 1
	}

	/// The name the body binds the item of the index `item` under.
	func name(ofItem item: Int) -> String {
		name(of: items[item].property)
	}

	/// The name the body binds `property` under.
	func name(of property: Property) -> String {
		namesApart[property] ?? property.label
	}

	/// What reads the value `forwarded` holds at `position`: in the body's own code or, where `isHandedOn`, in that of a type
	/// the body builds.
	func name(ofForwarded position: Int, isHandedOn: Bool = false) -> String {
		callsByForwarded[forwarded[position]] ?? (isHandedOn && !namesOfValuesHandedOn.isEmpty ? namesOfValuesHandedOn[position] : boundName(ofForwarded: position))
	}

	/// The names a mock's root binds among `forwarded` that neither its own code nor what it builds reads. The mocked type's own
	/// initializer reads each label that it receives, which no read of the body says. Only a mock with an override that a type
	/// reads if available, or with a lazy wrapper around a value it takes, may have such names. The work grows with the root's
	/// reads, what its calls hand and its type's dependencies.
	/// - Parameter isHanded: Whether a call hands the type it builds what answers a row, which a `@Sendable` function may not be.
	func namesOfValuesUnread(where isHanded: (_ row: Int, _ call: Call) -> Bool) -> Set<String> {
		guard offersOverridesOfOnlyIfAvailable || wrapsValueInLazyWrapper else { return [] }
		let labelsReceived = Set(scope.instantiable.dependencies.compactMap { dependency -> String? in
			switch dependency.source {
			case let .aliased(fulfillingProperty, _, _): fulfillingProperty.label
			case .received, .forwarded: dependency.property.label
			case .instantiated: nil
			}
		})
		// Of a value that an override stands in front of, the initializer reads that binding, and not the override’s own.
		let valuesBehindOverrides = Set(forwarded.indices.lazy.filter { origin(ofForwarded: Int32($0)) == .declaredByTypeBehindOverride }.map { forwarded[$0] })
		let readByInitializer = forwarded.indices.lazy.filter { position in
			labelsReceived.contains(forwarded[position].label) && !(origin(ofForwarded: Int32(position)) == .overrideOfOnlyIfAvailable && valuesBehindOverrides.contains(forwarded[position]))
		}
		var read = Set(readByInitializer.map(boundName(ofForwarded:)))
		func readName(of answer: Answer) {
			guard case let .forwarded(position) = answer else { return }
			read.insert(boundName(ofForwarded: Int(position)))
			read.insert(name(ofForwarded: Int(position), isHandedOn: true))
		}
		for reading in reads {
			readName(of: reading.answer)
		}
		for call in calls {
			for (row, answer) in call.answers.enumerated() where isHanded(row, call) {
				readName(of: answer)
			}
		}
		GenerationWork.record(reads.count + calls.reduce(0) { $0 + $1.answers.count } + namesOfValues.count + scope.instantiable.dependencies.count, by: .answeringReadsFromAbove)
		return Set(namesOfValues).union(namesOfValuesHandedOn).subtracting(read)
	}

	/// Whether `mock()` wraps a value that it takes for a type that receives it lazily, which it binds under a name apart.
	private var wrapsValueInLazyWrapper: Bool {
		zip(forwarded, namesOfValues).contains { value, name in
			name != value.label && value.asLazilyInstantiatedInstanceProperty != nil
		}
	}

	/// The name the body binds the value `forwarded` holds at `position` under.
	func boundName(ofForwarded position: Int) -> String {
		namesOfValues.isEmpty ? forwarded[position].label : namesOfValues[position]
	}

	func uses(ofRow row: Int) -> ArraySlice<RowUse> {
		rowUses[Int(rowUseStarts[row])..<Int(rowUseStarts[row + 1])]
	}

	/// Whether what the item at `spot` is made of is read in a closure that the item keeps: `spot` is the number of items where
	/// the type's own initializer reads.
	func isReadLater(at spot: Int32) -> Bool {
		Int(spot) < items.count && (items[Int(spot)].loop >= 0 || !items[Int(spot)].property.propertyType.isConstant)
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
	/// The value is the instance of a lazy wrapper that a mock makes, and is there only where a test sets what makes it
	/// (`TypeBodies.instancesThatTestsSet()`). Only what a mock’s root hands has this form, never a row.
	static let isOnlyWhereSet = ReadForm(rawValue: 32)
	/// The value is one that a mock makes for a type that requires it, and an override that the mock also offers for it stands
	/// before it where a test sets one (`TypeBodies.valuesMadeBehindOverrides()`). Only what a mock’s root hands has this
	/// form, never a row.
	static let isBehindOverride = ReadForm(rawValue: 64)
	/// The wrapper is the one that generated code creates a lazy value in where a type declares a plain one
	/// (`Dependency.sharedLazyValueType`).
	static let isGeneratedWrapper = ReadForm(rawValue: 128)
}

extension TypeBody.ReadValue {
	/// The value a level of a library's own tree is.
	init(level: TypeBody.Level, type: TypeDescription) {
		self.init(property: Property(label: ReservedName.levelParameterName, typeDescription: type), acceptsOptional: false)
		self.level = level
	}
}

extension SeamSignature.ScopeEnum.Case {
	/// Whether the case is a call's for a builder it fills with what leads to a place.
	var isFillOfCall: Bool {
		switch kind {
		case .fill:
			true
		case .place, .nested, .inner:
			false
		}
	}

	/// The levels the case leads to, the outermost first: none for a place.
	var levelsHeld: [SeamSignature.ScopeEnum.Key] {
		switch kind {
		case .place:
			[]
		case let .nested(heldKey, _, _),
		     let .inner(heldKey, _, _):
			[heldKey]
		case let .fill(innerKey, innerEnumType, heldKey, _, _):
			// Where a `@Sendable` function inside the fill leads to the place, the case holds the fill's level alone.
			innerEnumType == nil ? [heldKey] : [innerKey, heldKey]
		}
	}
}
