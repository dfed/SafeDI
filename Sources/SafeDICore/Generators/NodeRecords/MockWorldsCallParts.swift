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

/// The call parts of the calls of other modules' public mocks that fill places of the mocks they call, one per module
/// and key: what a call's records hold that no root's spelling decides, or the call's refusal. The mock worlds' graph
/// holds the store (`MockWorldsGraph.callParts`), so a call that many mock roots make is made once for the module, not
/// once per root's world.
///
/// The driver fills it in its serial phase, after the mock worlds' graph is built and before any root is named or
/// lowered (`DependencyTreeGenerator+MockOrchestration`), through `store(_:for:)`; from then on it is read only
/// (`part(for:)`), by every root's lowering, through the graph each task is handed. A value type, so the copy a task holds
/// takes no part made after it was handed. It holds every part for as long as the graph does: one module's mock
/// generation. A module that builds no mock worlds' graph (sharing off, or fewer than two mock roots) has no store, and
/// its roots make their call parts as they did.
struct MockWorldsCallParts: Sendable {
	init() {}

	/// The call part of one call (`PublicMockCallFillRecords`), what its records hold that no caller decides, or the
	/// refusal of the call.
	typealias Part = Result<PublicMockCallFillRecords, NodeRecordRefusal>

	private struct FilledFamiliesKey: Hashable {
		let record: ObjectIdentifier
		let isInsideSendableFunction: Bool
	}

	private var filledFamiliesByCall = [FilledFamiliesKey: (record: ScopeRecord, builders: SharedFilledCallBuilders)]()
	private var keysByCall = [ObjectIdentifier: (record: ScopeRecord, key: PublicMockCallKey)]()
	private var partsByKey = [PublicMockCallKey: Part]()
	private var spelledFillsByCall = [SpelledCallKey: [SpelledFillKey: GeneratedCode]]()
	private var closedStatementsByCall = [ClosedCallKey: [GeneratedCode]]()
	private var placeRecordsByKey = [FilledCallPlaceKey: AliasPlaceRecord]()
}

/// Everything the record of a shared call's place reads of the root it is made in
/// (`NodeRecords.publicMockFilledCallRecord`): the statements' key (`ClosedCallKey`: the call's key, the names in scope
/// where the call declares its fills, the call's record), what the call's own record reads of the root
/// (`PublicMockCallInputs.Key`: its property, the override it reads and its `@Sendable` form, the builders it passes up,
/// its erasure and the types it declares `@escaping`), and what the call hands each builder it fills (the call of the
/// root level function, the builder `mock()` takes for the places, and the fill the override closure is handed a
/// function over), and what its function reads of the caller's scope. An explicit projection: each property by its
/// label and spelling.
struct FilledCallPlaceKey: Hashable, Sendable {
	/// The key of the call the module's roots share.
	let sharedCall: PublicMockCallKey
	/// The names a fill's body sees where the call declares it, in the order the call's records give them: the call's
	/// function, its level functions and its fills. They decide the call's `SpelledCallKey`, whose set of them a hit need
	/// not build, and the call's record, in `call`, decides its `ClosedCallKey`.
	let functionNames: [String]
	let call: PublicMockCallInputs.Key
	let filledBuilders: [String: FilledBuilder]
	let callerReads: [String]

	/// What a call hands one builder it fills.
	struct FilledBuilder: Hashable, Sendable {
		/// The call of the root level function the fills make.
		let rootCall: String
		/// The name and optionality of the builder `mock()` takes for the places, where it takes one.
		let builderName: String?
		let builderIsOptional: Bool?
		/// The fill an override closure is handed a function over, where the call has one: its function's name, the
		/// labels it takes, and whether it returns a wrapper's builder and forwards nothing.
		let overrideFillFunctionName: String?
		let overrideFillParameterLabels: [String]?
		let overrideFillReturnsWrapperBuilder: Bool?
		let overrideFillForwardsNothing: Bool?
	}
}

/// What the statements a shared call declares before its guard read when a root spells them: the call's `SpelledCallKey`
/// and the call's own scope record, from which its fills' records, and so each fill's `SpelledFillKey`, follow. The
/// record is held, so no other record takes its address while the store lives, and compared by identity.
struct ClosedCallKey: Hashable, Sendable {

	static func == (lhs: ClosedCallKey, rhs: ClosedCallKey) -> Bool {
		lhs.callRecord === rhs.callRecord && lhs.spelledCall == rhs.spelledCall
	}

	func hash(into hasher: inout Hasher) {
		hasher.combine(ObjectIdentifier(callRecord))
		hasher.combine(spelledCall)
	}

	private let spelledCall: SpelledCallKey
	private let callRecord: ScopeRecord
}

/// What a call's fills' functions read of the call when a root spells them
/// (`FilledCallRecords.Fill.functionCode(place:typesDeclaredEscaping:namesInScope:)`): the call's key, which decides the
/// fills' records, and the names in scope where the call declares them. With `SpelledFillKey`, everything a fill's function
/// reads. A fill's place is its node's records, made from the fill's scope record and those beneath it, which every world
/// of the module shares, and from nothing of the root's: a fill of another module's public mock reads nothing of its
/// caller here (`MockWorldsCallParts` holds no such call), and declares no override of its root. So two roots whose inputs
/// are equal spell equal functions, and one spelling serves every root of the module that makes the call with them.
struct SpelledCallKey: Hashable, Sendable {
	let call: PublicMockCallKey
	let namesInScope: Set<String>
}

/// What one fill's function reads of the fill when a root spells it, beside its call's `SpelledCallKey`: the fill's own
/// key, the scope record its place is built from, and the types its tree declares `@escaping`. The record is held, so no
/// other record takes its address while the store lives, and compared by identity, never by a synthesized `==`.
struct SpelledFillKey: Hashable, Sendable {

	static func == (lhs: SpelledFillKey, rhs: SpelledFillKey) -> Bool {
		lhs.fill == rhs.fill && lhs.fillRecord === rhs.fillRecord && lhs.typesDeclaredEscaping == rhs.typesDeclaredEscaping
	}

	func hash(into hasher: inout Hasher) {
		hasher.combine(fill)
		hasher.combine(ObjectIdentifier(fillRecord))
		hasher.combine(typesDeclaredEscaping)
	}

	private let fill: String
	private let fillRecord: ScopeRecord
	private let typesDeclaredEscaping: Set<TypeDescription>
}

/// What a call part reads of a call of another module's public mock, spelled so that two calls with equal keys make equal
/// call parts whichever roots make them: the called mock's type, the call's fill arguments in their order (each fill's
/// site and the declaration that fulfills it, each place passed up by its site), and the labels and forms the caller
/// hands (`PublicMockCall.passedParameters`), in signature order. An explicit projection of what the parts read, never a
/// synthesized `==` of a type that carries diagnostic payload. Its contents are the fills lane's to extend: a part that
/// reads more of the call adds it here in the same change.
struct PublicMockCallKey: Hashable, Sendable {

	struct Site: Hashable, Sendable {

		let seamType: String
		let path: [String]
	}

	/// A fill argument: a place the call fills, with the type of the declaration that fulfills it, or passes up.
	struct FillArgument: Hashable, Sendable {
		let site: Site
		let fulfillingType: String?
	}

	/// A parameter the caller hands, by name, with its type and the form of the dependency that stands for it.
	struct HandedParameter: Hashable, Sendable {
		let name: String
		let type: String
		let property: String
	}

	let calledType: String
	let fillArguments: [FillArgument]
	let handedParameters: [HandedParameter]
}
