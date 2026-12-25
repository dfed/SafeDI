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

// The columns the table side builds beside the frozen interface's (`TypeFactsWorld.swift`): what names properties, labels
// and types by the world's own IDs, until the run's snapshot can look them up.

/// One binding a declaration makes, by the world's IDs (`TypeFactsBinding` names the run's, which the graph cannot look
/// up yet), in the order its scope binds them: the forwarded properties, then each child as it is built. A seam's own
/// parameters are no binding yet: the graph's reads take them from above its root, as its caller hands them, so
/// `isSeamParameter` is set by no binding yet. Trivially copyable.
struct TypeFactsWorldBinding: Hashable, Sendable {
	let label: Int32
	/// The world's ID of the property bound.
	let property: Int32
	/// The world's ID of the type that declares the binding.
	let declaringType: Int32
	/// The index of the declaration's location in `TypeFactsGraph.declarationLocations`, or -1 for none.
	let declarationLocation: Int32
	/// The type whose builder function takes the binding as a parameter, or -1: the graph binds no cycle parameter, since
	/// every reference to a member of a cycle is a call, never a binding.
	let parameterTakingType: Int32
	/// The world's ID of the declaring type's module, or -1 where SafeDI knows none.
	let declaringModule: Int32
	let isReceivedOnlyIfAvailable: Bool
	let isSeamParameter: Bool
	let isCycleParameter: Bool
	/// Whether the binding is a loop member's wrapper its scope's builder functions make again.
	let isReboundByBuilderFunction: Bool
	let isForwarded: Bool
}

/// The fill an edge passes: the hole it fills in the called graph, and its fill path. Trivially copyable.
struct TypeFactsFill: Hashable, Sendable {
	/// The edge's position among the graph's edges.
	let edge: Int32
	/// The world's ID of the seam or public mock called.
	let calledType: Int32
	let isPublicMock: Bool
	/// The hole's position among the called signature's holes.
	let holeIndex: Int32
	/// The world's ID of the type that declares the hole's property.
	let filledHoleOwnerType: Int32
	/// The run of `TypeFactsGraph.fillPathEntries` the fill is built beneath, root first.
	let stackStart: Int32
	let stackCount: Int32
	/// The run of `TypeFactsGraph.fillFields` the fill binds: the fields of the place it fills, in their declared order.
	let fieldStart: Int32
	let fieldCount: Int32
	/// Why the fill channel does not model the fill yet, or `nil` where it does.
	let refusal: TypeFactsFillRefusal?
	/// The run of `TypeFactsGraph.fillSitePathLabels` that a site's path inside the fill holds before the hole's
	/// property (`SeamSignature.Hole.pathBeforePropertyInItsFill`), root first.
	let sitePathStart: Int32
	let sitePathCount: Int32
	/// Whether the seam the fill is passed to takes it `@Sendable`: one input of `buildsInSendableFunction`.
	let holeIsSendable: Bool
	/// Whether the fill builds its tree in a `@Sendable` function of its own, the tree's mark
	/// (`ScopeGenerator.buildsInSendableFunction(ofFill:)`): where the seam takes it `@Sendable`, a `@Sendable`-family
	/// dispatcher of its call reaches it, or a `@Sendable` function inside the call's fills refers to it, found by one fold
	/// up the call nesting (`TypeFactsFillSendability`).
	let buildsInSendableFunction: Bool
	/// The fill's key (`ScopeGenerator.fillKey(of:)`), which names its place, by its position in
	/// `TypeFactsGraph.fillKeyTexts`.
	let key: Int32
	/// The run of `TypeFactsGraph.fillHandedMemos` the fill takes: the memo it takes of each label some route hands it a
	/// memo of, as the tree's fill takes it (`ScopeGenerator.FillDispatcher.memosHanded(toFills:ofPublicMockCall:labelsReadOnlyAsPlaceField:readingSendableWrapper:among:)`,
	/// the `SendableLazilyInstantiated` its tree reads beside the value applied), by label. Empty for nearly every fill.
	let handedMemoStart: Int32
	let handedMemoCount: Int32
}

/// What tells a fill that a call takes beneath one of its fills from every other: a call there that takes the same one enters
/// it again. One type can fill the places of two libraries, which are two fills of one declaration, and a call of a public
/// mock inside a fill can fill the same place with a declaration of its own, which is a fill of its own too.
struct TypeFactsTakenFill: Hashable, Comparable, Sendable {
	/// The fill's key (`TypeFactsFill.key`).
	let key: Int32
	/// The declaration the fill builds.
	let declaration: DeclarationID

	static func < (left: Self, right: Self) -> Bool {
		(left.key, left.declaration) < (right.key, right.declaration)
	}
}

/// A field of the place a fill fills, which the fill binds for its tree (`TypeFactsFill.fieldStart`): by the world's IDs.
struct TypeFactsFillField: Hashable, Sendable {
	let label: Int32
	let property: Int32
	let declaringType: Int32
	/// Whether the fill declares the field as a deferred parameter's memo, a wrapper SafeDI makes, whose instance is read
	/// where the field is (`SeamSignature.Hole.Field.isDeferredParameter`).
	let isMemo: Bool
}

/// The memo a fill takes of one label some route hands it a memo of (`ScopeGenerator.FillDispatcher.HandedMemo`): the
/// label's and the memo's property's IDs, and the memo's deferral, which says whether it serves a
/// `SendableLazilyInstantiated`.
struct TypeFactsHandedMemo: Hashable, Sendable {
	let label: Int32
	let property: Int32
	let deferral: SeamSignature.Parameter.Deferral
}

/// A hole a call passes up: the caller's declarations hold no type that fulfills it, so the seam whose tree makes the call
/// takes the builder for it from its own caller. Trivially copyable.
struct TypeFactsPassUp: Hashable, Sendable {
	/// The hole's position among the called signature's holes.
	let holeIndex: Int32
	/// The case of the called signature's places that holds the hole, or -1 where the called graph names none.
	let calledCaseIndex: Int32
}

/// One entry of a fill's path: the property built and the concrete type built for it, by the world's IDs.
struct TypeFactsFillPathEntry: Hashable, Sendable {
	let property: Int32
	let concreteType: Int32
}

/// A world's dense IDs of one kind of value, in the order the graph's build first gives each.
struct TypeFactsInterner<Value: Hashable & Sendable>: Sendable {
	mutating func id(of value: Value) -> Int32 {
		if let id = idByValue[value] {
			return id
		}
		if values.isEmpty {
			// Most interners of a world hold a few values: room for several at the first spares the first growths.
			values.reserveCapacity(8)
			idByValue.reserveCapacity(8)
		}
		let id = Int32(values.count)
		idByValue[value] = id
		values.append(value)
		return id
	}

	func existingID(of value: Value) -> Int32? {
		idByValue[value]
	}

	/// The ID of `value`, and whether this call gave it.
	mutating func insertingID(of value: Value) -> (id: Int32, isNew: Bool) {
		if let id = idByValue[value] {
			(id, false)
		} else {
			(id(of: value), true)
		}
	}

	private(set) var values = [Value]()
	private var idByValue = [Value: Int32]()
}
