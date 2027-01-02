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

/// A level of a library as a call reaches it: the enum, and whether the function that forms the level takes what its places
/// hold from its caller (`TypeBody.placeBuilder`).
struct LibraryLevel: Hashable, Sendable {
	let key: SeamSignature.ScopeEnum.Key
	let takesPlaceBuilder: Bool
	/// The levels the function builds at the level's places itself, the outermost first (`TypeBody.levelsHeldAtPlaces`).
	var levelsHeldAtPlaces = [SeamSignature.ScopeEnum.Key]()
}

/// What the function of a library's level is made of, as one call reaches the level: everything a level's body reads of the
/// call. Two calls that give a level the same facts, and each level beneath it, share its function, whatever the way
/// from each call to the level is (`LibraryLevelGroup`).
struct LibraryLevelFacts: Hashable {
	/// The enum the level is declared as, which its function's result spells.
	let enumType: TypeDescription
	/// What the level's places build, or those of the last of the levels it builds at them, as the call's builder of that hole
	/// type spells it; `nil` where the function is generic over it.
	let builtType: TypeDescription?
	/// Whether the closure the function takes for what the places hold is `@Sendable`.
	let isPlaceBuilderSendable: Bool
	let cases: [Case]

	/// One case of the enum: what the library hands at it, and what its member calls.
	struct Case: Hashable {
		let name: String
		/// The struct the member takes the case's values in, where it takes them in one.
		let memberValuesTypeName: String?
		/// Whether the carrier holds what the member forms as a constant.
		let isLetChildOfCarrier: Bool
		/// Whether the case is a place that an instantiator of the library holds.
		let isHeldInInstantiator: Bool
		/// How the member of a carrier takes the case's values.
		let carrierUse: SeamCarrierValues.Use?
		let fields: [Field]
		/// The labels whose reads by the case's fill pass wrappers (`TypeBody.Member.labelsPassingWrappers`).
		let labelsPassingWrappers: Set<String>
		/// `TypeBody.Member.labelBeingMade`.
		let labelBeingMade: String?
		/// The values among what the library hands at the case that a loop of its tree takes as parameters and the module may
		/// read as lazy wrappers. Which types' functions take them is no fact of the level: the library's file names those types
		/// without their modules, so what they are would follow the names on the way of each call (`CallsOfLibraryLevelGroup`).
		let loopParameters: Set<Property>
		/// What fills the case, where it is a place the call fills.
		let fill: Fill?
		/// The levels the case holds, the outermost first.
		let held: [Held]
	}

	/// A value the library hands at a case.
	struct Field: Hashable {
		let property: Property
		/// The type of the lazy wrapper the library hands the value in, where it defers it.
		let memoType: TypeDescription?
		/// `TypeBody.Member.handedWrappers`.
		let handedWrapper: TypeBody.HandedWrapper?
		/// `TypeBody.Member.boundByPublicMockRoot`.
		let isBoundByPublicMockRoot: Bool
	}

	/// The type the module fills a place with, and what the place says of it.
	struct Fill: Hashable {
		/// The record of the type that fills the place.
		let record: ObjectIdentifier
		let property: Property
		let isErased: Bool
		/// The type that declares the place.
		let ownerType: TypeDescription
		/// Whether a mock builds the type with its hand-written mock method.
		let usesHandWrittenMock: Bool
		/// Whether the library hands the place a value under the place's own label.
		let isHandedItsOwnLabel: Bool
		/// The library whose own tree makes the call, where the type leads to an open place of it.
		let library: TypeDescription?
	}

	/// A level a case holds.
	enum Held: Hashable {
		/// A level that leads back to the one that holds it, so one of the same group.
		case inGroup(LibraryLevel)
		case inOtherGroup(Int, LibraryLevel)
	}
}

/// The facts of levels that lead back to one another, by level: of one level alone where it doesn't lead back to itself. A
/// level is the same for two calls where its group is.
struct LibraryLevelGroup: Hashable {
	let factsByLevel: [LibraryLevel: LibraryLevelFacts]
}

/// The calls that give a group of levels the same facts, as far as the levels' function, or a check of it, reads them.
struct CallsOfLibraryLevelGroup {
	/// The call whose tree reaches the most levels, which tells the order of the levels around the group: where one
	/// library calls another that reaches the group too, the caller's.
	var widest: LibraryCallReach
	/// The call whose tree reaches the fewest, which names the group's functions: a library added above it renames none.
	var narrowest: LibraryCallReach
	/// `TypeBody.Member.loopParameters` of each level of the group, by case, over every call.
	var loopParametersByLevel: [LibraryLevel: [Set<TypeBody.LoopParameter>]]
}

/// A library's call, by how many levels it reaches, then by where the module's declarations first reach it: what no type's
/// name and no label decides (`TypeBodies.positionsAsFirstReached(in:)`).
struct LibraryCallReach {
	let levelCount: Int
	let calledType: TypeDescription
	let declaration: Int
	/// The declaration's position as a walk from the module's roots first reaches it.
	let position: Int

	/// Whether the call reaches more levels than `other`, or as many and is reached first.
	func isWider(than other: LibraryCallReach) -> Bool {
		(other.levelCount, position) < (levelCount, other.position)
	}

	/// Whether the call reaches fewer levels than `other`, or as many and is reached first.
	func isNarrower(than other: LibraryCallReach) -> Bool {
		(levelCount, position) < (other.levelCount, other.position)
	}
}
