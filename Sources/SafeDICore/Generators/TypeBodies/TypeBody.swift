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
		}

		enum Member: Sendable {
			/// What the last of `way` returns, members that take no values, read one after another from the level the type is
			/// handed: that level itself where there is none.
			case read(way: [LevelStep])
			/// The level at `part` in `parts`.
			case made(part: Int)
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
		/// What the body makes of the level it is handed, and hands on in its place (`Library.level(_:madeFrom:leadingOn:)`).
		var made: MadeLevel?
		/// The level the body makes for the read, where nothing hands it one: all its places hold the level that `answer` finds and
		/// `way` leads from, or nothing where that is `nothing`. The read is then of the made level.
		var levelMadeAround: Level?
		/// The level the body makes around what the member returns: that of a call whose places are filled, all of which hold
		/// the level that the member returns (`TypeBodies.levelUse(ofSendableMemberFor:returning:holeType:at:in:)`).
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
		let spot: Int32
		/// Whether the body hands on a closure that makes the read, not what it reads (`Level.isReturnedByClosure`).
		var isMadeInClosure = false
		/// Whether what the body is handed is a closure that returns the level.
		var callsClosure = false
		/// Whether what is read goes to an actor’s initializer, so that a closure makes the read each time it is called. Swift 6.2
		/// lets the initializer take no value that a closure captures ("sending 'up' risks causing data races").
		var isSentToActor = false
		var answer = Answer.nothing

		/// The member read of what the rest of the use reads: of the level of a library that fills the place the read is made for,
		/// and whose own places are filled too. It takes at most what that library is forwarded, where the body hands on a
		/// function of it (`valuesOfFunction`).
		var memberOfFillersLevel: LevelStep?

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
			/// Another property under a new name, by the read of the given index.
			case alias(of: Property, read: Int32, isErased: Bool, reference: String)
			/// `nil`: a type only if available whose own tree cannot be built here.
			case unavailable
			/// An open place of a library's own tree, by the given index among the body's uses of levels.
			case place(use: Int32)
		}

		let property: Property
		let kind: Kind
		/// The dependency of the type the item binds, by its position in the type's declaration; in the body of a library's
		/// call or level, which binds no dependency of a type, the item's position in place order, so that its calls keep it.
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
		let spot: Int32
		let value: Int32
		/// How the read spells the value (`TypeBodies.spellings`).
		let spelling: Int32
		let isRequired: Bool
		/// The dependency of the type the read is made for, by its position in the type's declaration.
		let dependency: Int32
		var answer = Answer.nothing
		var form = ReadForm()
		/// Whether a library's initializer takes the value as a `@Sendable` closure, which captures what the value is read from.
		var isInSendableClosure = false
		/// Whether an `actor` library type's initializer takes the value as a closure that isn't `@Sendable`, which captures the
		/// same.
		var isInClosureSentToActor = false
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
		/// Whether the call is on a way around a loop, some way around which goes through a `Sendable` builder.
		var isInLoopWithSendableWay = false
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
		/// The most explicit spelling of the value among the reads beneath the row and the declarations that answer it
		/// (`TypeBodies.spellings`).
		var spelling: Int32
		var isRequired: Bool
		/// Whether a `@Sendable` function or closure in or beneath the body captures the value.
		var isCaptured = false
		/// Whether a closure that an `actor`’s initializer takes captures the value, in or beneath the body. Nothing outside the
		/// actor may use what isn't `Sendable` and such a closure holds, so what it captures has to be `Sendable`.
		var isCapturedByActor = false
		/// Whether the value is a level that goes to the initializer of an `actor`, the body's own or one beneath it, and that
		/// every caller can give away (`TypeBodies.markLevelsSentToActors()`).
		var isSentToActor = false
		/// Whether the value is such a level that some caller can’t give away, since the member that returns it is handed values
		/// that may not be `Sendable`: the function takes a closure that reads the level, and calls it for each read.
		var isReadByClosureForActor = false
		/// Whether that closure’s result isn’t `sending`, since a caller reads the level from a member that doesn’t say so either:
		/// one of a loop (`SeamSignature.ScopeEnum.Case.isLevelOfLoopTakenByActor`), or one of another library, whose place holds
		/// the level (`SeamSignature.ScopeEnum.Case.isLevelInPlaceTakenByActor`).
		var isReadUncheckedForActor = false
	}

	/// A row's use by one call of the body: the call's index, and the called body's row it answers.
	struct RowUse: Sendable {
		let call: Int32
		let row: Int32
	}

	/// What the generated initializer of a library’s own type binds before the type’s tree. A root of an app binds nothing.
	struct RootBindings: Sendable {
		/// What the initializer takes, which answers reads as a type’s forwarded properties do.
		var values = [Property]()
		/// What reads each of `values` that the initializer takes as a closure and calls: its parameter’s name and a call.
		/// A rename of the library type's that keeps its label is bound to the label itself.
		var callsByValue = [Property: String]()
		/// The library whose own tree the root is, whose initializer takes what the root reads from above.
		var library: Library?
	}

	/// A library type whose own tree a root builds, as its signature describes it.
	struct Library: Sendable {
		init(of seamRoot: ScopeGenerator.SeamRoot, type: TypeDescription, positionByBuilder: [SeamSignature.ScopeEnum.Key: Int32], labelsOfMemos: Set<String>) {
			self.type = type
			self.positionByBuilder = positionByBuilder
			self.labelsOfMemos = labelsOfMemos
			let signature = seamRoot.signature
			scopeEnums = signature.scopeEnums
			enumsByKey = Dictionary(signature.scopeEnums.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
			var chainsToVisit = [[SeamSignature.ScopeEnum.Key]]()
			for scopeEnum in signature.scopeEnums where scopeEnum.key.seamType == type {
				for (position, enumCase) in scopeEnum.cases.enumerated() {
					if case let .fill(innerKey, _?, heldKey, _, _) = enumCase.kind {
						chainsToVisit.append([innerKey, heldKey])
						levelsReturned.insert([innerKey, heldKey])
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
			holes = signature.holes
			var steps = 0
			while let chain = chainsToVisit.popLast() {
				steps += 1
				// A chain holds each level once, as the bodies of the levels' functions do.
				guard Set(chain).count == chain.count, levelsHolding.insert(chain).inserted else { continue }
				chainsToVisit += (enumsByKey[chain[0]]?.cases ?? []).lazy.map(\.levelsHeld).filter { !$0.isEmpty }.map { $0 + chain.dropFirst() }
			}
			GenerationWork.record(steps, by: .answeringReadsFromAbove)
			carrierValues = SeamCarrierValues(scopeEnums: signature.scopeEnums.filter { $0.key.seamType == type })
			parameterNames = Set(signature.parameters.map(\.internalName) + signature.builders.map(\.internalName))
			for builder in signature.builders {
				read(builtTypeOf: builder)
			}
		}

		/// By the hole type of a place, the labels whose readers the signature has refused among what fills it: those that it lists for
		/// some place of the hole type as bound outside a `@Sendable` function, or made anew on the way round a loop.
		///
		/// Each place is read once.
		func labelsRefusedByHoleType() -> [SeamSignature.HoleType: Set<String>] {
			var labelsByHoleType = [SeamSignature.HoleType: Set<String>]()
			var steps = 0
			func note(_ uncarriedDeclarations: [SeamSignature.Hole.UncarriedDeclaration], _ cycleReentryDeclarations: [SeamSignature.Hole.CycleReentryDeclaration], at holeType: SeamSignature.HoleType) {
				steps += 1 + uncarriedDeclarations.count + cycleReentryDeclarations.count
				for declaration in uncarriedDeclarations {
					if case .boundOutsideSendableFunction = declaration.reason {
						labelsByHoleType[holeType, default: []].insert(declaration.property.label)
					}
				}
				for declaration in cycleReentryDeclarations {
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
		/// The places that the library’s signature lists.
		private let holes: [SeamSignature.Hole]
		/// What each type hands at each property that holds an open place or leads to one, `nil` being the library type itself:
		/// the labels of its values, all bound before the property. What a library type that the property opens is forwarded isn't
		/// among them.
		private(set) var labelsHandedByLabel = [TypeDescription?: [String: Set<String>]]()
		/// The properties of each type that start after their siblings in the library's own tree
		/// (`WaysToPlaces.propertiesStartingLast(beneath:)`).
		var propertiesStartingLast = [TypeDescription: [Property: SiblingOrder.Start]]()
		/// The libraries of other modules whose levels the library's own hold (`takesNothingToRead(_:of:)`).
		var librariesOfOtherModules = Set<TypeDescription>()
		/// The levels of other libraries whose places the library fills, each with the levels that its places hold, the library's
		/// own last: those the library's own levels return, and those that these lead to.
		private(set) var levelsHolding = Set<[SeamSignature.ScopeEnum.Key]>()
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

		/// The plain levels that lead to a place of `holeType` on some way whose types declare no value `label`, so that what
		/// fills the place reads the one that stands above the level. The work is the library’s cases for `holeType`.
		func plainLevels(readingFromAbove label: String, forPlacesOf holeType: SeamSignature.HoleType) -> Set<SeamSignature.ScopeEnum.Key> {
			var holders = [SeamSignature.ScopeEnum.Key: [SeamSignature.ScopeEnum.Key]]()
			var levelsLeft = [SeamSignature.ScopeEnum.Key]()
			var steps = 0
			for scopeEnum in scopeEnums where scopeEnum.key.holeType == holeType && !scopeEnum.key.isSendable {
				steps += scopeEnum.cases.count
				for enumCase in scopeEnum.cases where enumCase.values.map({ values in values.labelsBoundLater.contains(label) || values.fields.contains { $0.property.label == label } }) != true {
					if let levelHeld = enumCase.levelsHeld.last {
						holders[levelHeld, default: []].append(scopeEnum.key)
					} else {
						levelsLeft.append(scopeEnum.key)
					}
				}
			}
			GenerationWork.record(steps, by: .answeringReadsFromAbove)
			var levels = Set<SeamSignature.ScopeEnum.Key>()
			while let level = levelsLeft.popLast() {
				guard levels.insert(level).inserted else { continue }
				levelsLeft += holders[level] ?? []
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

		/// The shortest way from the level `key` to each level that it leads to through members that take no values, the levels of
		/// other libraries whose places the library fills included: the first found in the order of the enums' cases.
		///
		/// Every level of one enum fills the same places, whichever way leads to it. The ways hold one entry for each list of
		/// levels that a way ends at, as `levelsHolding` does, and a list holds each level once.
		///
		/// With `includingValuesOfOtherModules`, a member counts too that only the module which declares its values’ struct can
		/// call: such ways tell why no other leads to a level.
		func waysThroughFills(from key: SeamSignature.ScopeEnum.Key, includingValuesOfOtherModules: Bool = false) -> WaysThroughFills {
			var ways = WaysThroughFills(from: key)
			var next = 0
			var steps = 0
			while next < ways.count {
				let levels = ways.levels(at: next)
				let scopeEnum = enumsByKey[levels[0]]
				for (position, enumCase) in (scopeEnum?.cases ?? []).enumerated() {
					steps += 1
					let levelsHeld = enumCase.levelsHeld
					// What a place of a called library holds is the level that the library's fill is called with.
					let isPlace = if case .place = enumCase.kind {
						true
					} else {
						false
					}
					let levelsReached = isPlace || !levelsHeld.isEmpty ? levelsHeld + levels.dropFirst() : []
					guard !levelsReached.isEmpty, let scopeEnum, takesNothingToRead(enumCase, of: scopeEnum) || includingValuesOfOtherModules && isReadOnlyByItsModule(enumCase, of: scopeEnum), Set(levelsReached).count == levelsReached.count else { continue }
					ways.append(levelsReached, reachedFrom: next, position: position)
				}
				next += 1
			}
			GenerationWork.record(steps, by: includingValuesOfOtherModules ? .findingPlacesAskedForBefore : .answeringReadsFromAbove)
			return ways
		}

		/// The levels that a library's own level leads to, each with the member that leads to it first
		/// (`waysThroughFills(from:)`), so that a level's way is as long to spell as it is.
		struct WaysThroughFills {
			init(from key: SeamSignature.ScopeEnum.Key) {
				reached = [(levels: [key], from: nil, position: 0)]
				indexByLevels = [[key]: 0]
			}

			var count: Int {
				reached.count
			}

			func levels(at index: Int) -> [SeamSignature.ScopeEnum.Key] {
				reached[index].levels
			}

			/// Notes that the member at `position` of the level at `index` leads to `levels`, unless another does already.
			mutating func append(_ levels: [SeamSignature.ScopeEnum.Key], reachedFrom index: Int, position: Int) {
				guard indexByLevels[levels] == nil else { return }
				indexByLevels[levels] = reached.count
				reached.append((levels, index, position))
			}

			/// Whether some way leads to `level`: one look, however long the way is.
			func reaches(_ level: Level) -> Bool {
				indexByLevels[level.keys] != nil
			}

			/// The members read one after another to `level`, of `library`'s enums, or `nil` where every way takes some value.
			func way(to level: Level, in library: Library) -> [LevelStep]? {
				guard var index = indexByLevels[level.keys] else { return nil }
				var way = [LevelStep]()
				while let from = reached[index].from {
					guard let scopeEnum = library.enumsByKey[reached[from].levels[0]] else { return nil }
					way.append((scopeEnum, reached[index].position))
					index = from
				}
				return way.reversed()
			}

			private var reached: [(levels: [SeamSignature.ScopeEnum.Key], from: Int?, position: Int)]
			private var indexByLevels: [[SeamSignature.ScopeEnum.Key]: Int]
		}

		/// Whether code of the library's module can read the member of `enumCase` with no value at hand.
		private func takesNothingToRead(_ enumCase: SeamSignature.ScopeEnum.Case, of scopeEnum: SeamSignature.ScopeEnum) -> Bool {
			enumCase.values?.fields.isEmpty ?? true && !isReadOnlyByItsModule(enumCase, of: scopeEnum)
		}

		/// Whether another module alone can read the member of `enumCase`, whatever values the member takes, if any. The member
		/// of a level that is no carrier's takes a struct even with no value to hand, and only the module that declares the
		/// struct can make it: its initializer is `internal`.
		private func isReadOnlyByItsModule(_ enumCase: SeamSignature.ScopeEnum.Case, of scopeEnum: SeamSignature.ScopeEnum) -> Bool {
			librariesOfOtherModules.contains(scopeEnum.key.seamType) && enumCase.memberValuesTypeName != nil && ReservedName.seamCarrier(ofEnum: scopeEnum.type) == nil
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
						members.append(.made(part: keys.count))
						keys.append(heldKey)
					}
				}
				parts.append(MadeLevel.Part(scopeEnum: scopeEnum, members: members))
			}
			return MadeLevel(parts: parts)
		}

		/// The library's own level that a root hands on around it at the places of `level`, or `nil` where the library is handed no
		/// such level. No enum of the library publishes a way there: only a library that fills a place of another one it calls
		/// builds it again.
		func ownLevel(of describedType: TypeDescription?, heldAtPlacesOf level: Level) -> Level? {
			guard level.keys.count > 1, !level.isReturnedByClosure, let ownKey = level.keys.last, ownKey.seamType == type, ownKey.describedType == describedType, enumsByKey[ownKey] != nil,
			      // No member of a level of the `Sendable` family can capture a plain one.
			      ownKey.isSendable || level.keys.allSatisfy({ !$0.isSendable })
			else { return nil }
			return Level(keys: [ownKey])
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

		/// The library's enums and those of each library the tree calls, for the levels of `keys`.
		func scopeEnums(for keys: [SeamSignature.ScopeEnum.Key]) -> [SeamSignature.ScopeEnum] {
			var seen = Set<TypeDescription>()
			return keys.lazy.map(\.seamType).filter { seen.insert($0).inserted }.flatMap { library in
				library == type ? scopeEnums : enumsOfCalledLibraries[library] ?? []
			}
		}

		/// The type of `level`, as the library's extension spells it.
		func type(of level: Level) -> TypeDescription {
			let type = typeOfHeldLevel(level)
			guard level.isReturnedByClosure || !level.forwarded.isEmpty else { return type }
			let function = TypeDescription.closure(arguments: level.forwarded, isAsync: false, doesThrow: false, returnType: type)
			return level.isReturnedByClosure || level.isFunctionOfForwardedSendable ? .attributed(function, specifiers: [], attributes: ["Sendable"]) : function
		}

		private func typeOfHeldLevel(_ level: Level) -> TypeDescription {
			let holeType = level.keys[level.keys.count - 1].holeType
			return level.keys.reversed().reduce(builtTypeByHoleType[holeType] ?? holeType.builtType) { built, key in
				guard let scopeEnum = enumsByKey[key] else { return typeOfEnumOfCalledLibrary[key].map { ReservedName.levelType(ofEnum: $0, built: built) } ?? built }
				let enumType = key.seamType == type ? SeamSignature.ScopeEnum.nestedType(named: scopeEnum.typeName, in: scopeEnum.rootTypeName) : scopeEnum.type
				return ReservedName.levelType(ofEnum: enumType, built: built)
			}
		}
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
		/// Whether each field holds, at every place of the case, what the library's caller hands its initializer: a parameter of
		/// the library whose level the member is of.
		var fieldsAreParameters = [Bool]()
		/// The labels whose reads by the case's fill pass wrappers (`ReadValue.passesWrappers`), at every place of the case.
		let labelsPassingWrappers: Set<String>
		/// The labels a loop of the library's tree hands the case as parameters of its functions, above some place
		/// of the case, in any call that shares the level's function.
		var loopParameters = Set<LoopParameter>()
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

	init(scope: ConstructionScope, isSendable: Bool, isRoot: Bool, kind: Kind = .type, boundByRoot: RootBindings = RootBindings(), leadsToPlaceOf library: TypeDescription? = nil) {
		self.scope = scope
		self.isSendable = isSendable
		self.isRoot = isRoot
		self.kind = kind
		self.library = library
		labelsOfMemos = boundByRoot.library?.labelsOfMemos ?? []
		positionByBuilder = boundByRoot.library?.positionByBuilder ?? [:]
		callsByForwarded = boundByRoot.callsByValue
		namingType = scope.instantiable.concreteInstantiable
		let dependencies = scope.instantiable.dependencies
		forwardedDependencies = switch kind {
		case .type, .libraryCall:
			if isRoot {
				Self.dependencies(declaring: boundByRoot.values, among: dependencies)
			} else {
				dependencies.indices.filter { dependencies[$0].source == .forwarded }.map(Int32.init)
			}
		case .level, .placeBuilder:
			[]
		}
		forwarded = isRoot ? boundByRoot.values : forwardedDependencies.map { dependencies[Int($0)].property }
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

	/// The type's scope, or, for a level of a library, that of the call which reaches the most levels among those that share
	/// the level's function (`CallsOfLibraryLevelGroup.widest`).
	var scope: ConstructionScope
	/// The type the name of a level's function names beside the level (`CallsOfLibraryLevelGroup.narrowest`): the scope's own for
	/// any other body.
	var namingType: TypeDescription
	var kind: Kind
	/// The library whose own tree the body is built in, where the body leads to an open place of it.
	let library: TypeDescription?
	/// For a library's own root, the labels of the values it takes in a wrapper the library makes around what its caller
	/// hands it, and where each of its builders is among what it takes.
	let labelsOfMemos: Set<String>
	let positionByBuilder: [SeamSignature.ScopeEnum.Key: Int32]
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
	/// For a level without a `placeBuilder`, whether nothing fills any of its places, nor any place of a level that it holds
	/// (`TypeBodies.markLevelsOfOpenPlaces(steps:)`). Its function hands the library `nil` alone, so it is generic over what the places
	/// build, as Swift knows that from the library's initializer: no name of the library's place type is written into the module,
	/// which can declare another type of that name.
	var isOfOpenPlaces = false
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
	/// function it calls: then the module's file scope declares it once, for every root.
	var isDeclaredOncePerModule = false
	let isSendable: Bool
	let isRoot: Bool
	/// What the type is forwarded, in the order it declares it.
	let forwarded: [Property]
	/// The dependency each of `forwarded` is, by its position in the type's declaration.
	let forwardedDependencies: [Int32]
	/// What reads those of `forwarded` that a library's initializer calls (`RootBindings`).
	private let callsByForwarded: [Property: String]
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
	/// The modules a file that holds the body imports for the types the body builds (`TypeFactsImports`).
	var fulfillers = Set<FulfillerImports.Fulfiller>()
	/// For a level of a library, whether an `actor` keeps what its places hold: the level's own type is one, or a level that leads
	/// here is such a level (`TypeBodies.markLevelsBeneathActors()`).
	var isBeneathActor = false
	/// Whether the level is one that a library gives an `actor` as `sending`: its own type is that `actor`.
	var isLevelOfActor = false
	/// For a level beneath an `actor`, whether its own type is that `actor` or a further one.
	var isLevelOfActorsPlaces = false
	/// Whether the function hands the initializer of an `actor` something: its own type's, or that of a type it constructs in
	/// place. An extension’s `instantiate` method is no initializer of the type.
	var handsValuesToActor = false
	/// The loop members made inside a `@Sendable` function, by item: empty in a body without a loop.
	var isMadeInSendableFunction = [Bool]()

	/// One argument of the type's initializer.
	enum ConstructionArgument: Sendable {
		/// Read where the type is constructed, by the read's index.
		case read(label: String, read: Int32)
		/// A property the body binds or is forwarded, spelled already.
		case spelled(String)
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

	/// Whether a constant of the type is constructed in place: the type binds nothing and is forwarded nothing.
	var constructsConstantsInPlace: Bool {
		switch kind {
		case .type: items.isEmpty && forwarded.isEmpty && !isRoot
		// The call's function says first which generated code the call needs (`SeamCall.callGuard`).
		case .libraryCall, .level, .placeBuilder: false
		}
	}

	/// What reads `property`, one of `forwarded`.
	func name(ofForwarded property: Property) -> String {
		callsByForwarded[property] ?? property.label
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
