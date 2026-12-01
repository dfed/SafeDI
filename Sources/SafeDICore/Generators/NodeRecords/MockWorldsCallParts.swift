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

	/// The part made for `key`, or `nil` where the driver made none.
	func part(for key: PublicMockCallKey) -> Part? {
		partsByKey[key]
	}

	/// Stores `part` for `key`: calls of one key, however many roots make them, share one part, made once for the module.
	/// Called only in the driver's serial phase, once for each key.
	mutating func store(_ part: Part, for key: PublicMockCallKey) {
		partsByKey[key] = part
	}

	/// The key of the call `scope` makes of another module's public mock, `nil` where it makes none: the one the driver stored
	/// for the call's record (`store(key:ofCallWithRecord:)`), else made from the scope. A key spells every site of the call's
	/// places, so a root that asks for it at each of the call's records reads it, rather than making it each time.
	func key(ofCallOf scope: ConstructionScope) -> PublicMockCallKey? {
		if let stored = keysByCall[ObjectIdentifier(scope.identity)] {
			stored.key
		} else {
			PublicMockCallKey(callOf: scope)
		}
	}

	/// Stores `key` for the call of `record`, which every world's declaration of the call shares. The record is held, so no
	/// other record takes its address while the store lives. Called only in the driver's serial phase. Memory: one key per
	/// call record of the mock worlds' table, held as long as the mock worlds' graph.
	mutating func store(key: PublicMockCallKey, ofCallWithRecord record: ScopeRecord) {
		guard keysByCall[ObjectIdentifier(record)] == nil else { return }
		keysByCall[ObjectIdentifier(record)] = (record, key)
	}

	/// The functions the fills of a call spell (`FilledCallRecords.Fill.functionCode(place:typesDeclaredEscaping:namesInScope:)`)
	/// where the call's root spelled them with `call`'s inputs, by each fill's own inputs; empty where no root did yet. A
	/// root reads them once per call, so the call's key and its names in scope, which are large to hash, are hashed once
	/// per root and not once per fill.
	func spelledFills(of call: SpelledCallKey) -> [SpelledFillKey: GeneratedCode] {
		spelledFillsByCall[call, default: [:]]
	}

	/// Stores the function a fill spelled with `call`'s and `fill`'s inputs, which every other root that spells the fill
	/// with those inputs reads: the driver lowers the first root of each key shared by two or more roots in its serial
	/// phase, before the others, and stores what that root's fills spelled (`SpelledFillRecording`). Called only in that
	/// phase.
	mutating func store(fillFunctionCode code: GeneratedCode, for fill: SpelledFillKey, of call: SpelledCallKey) {
		spelledFillsByCall[call, default: [:]][fill] = code
	}

	/// Whether the store holds a part for `key` that two or more roots' calls share, whose root spelled first records the
	/// functions its fills spell for the others.
	func isShared(_ key: PublicMockCallKey) -> Bool {
		partsByKey[key] != nil
	}

	/// The statements a call spelled in place declares before its guard (each fill's function, then its level functions'
	/// declarations) where the call's root spelled them with `call`'s inputs, or `nil` where no root did yet. A root that
	/// reads them lays out no fill of the call and spells no level function: its work for the call is one look-up.
	func closedStatements(of call: ClosedCallKey) -> [GeneratedCode]? {
		closedStatementsByCall[call]
	}

	/// Stores the statements a call declares before its guard, which every other root that makes the call with `call`'s
	/// inputs reads whole. They are the statements the storing root wrote, whose fills' functions are the ones it stored
	/// per fill (`store(fillFunctionCode:for:of:)`), so the two never disagree. Called only in the driver's serial phase.
	/// Memory: one entry per shared call and set of names in scope, the text the module writes for the call once anyway,
	/// held as long as the mock worlds' graph.
	mutating func store(closedStatements statements: [GeneratedCode], for call: ClosedCallKey) {
		closedStatementsByCall[call] = statements
	}

	/// The families of hole type a shared call fills places of, with its builders of each
	/// (`FilledFamily.families(ofCallsFillingEveryBuilder:)`), and the builders `mock()` takes for them
	/// (`SharedFilledCallBuilders`), where the driver listed them for the call's scope record and for whether
	/// the call is made inside a `@Sendable` function, or `nil` where it did not. A root whose one filled call is such a
	/// call holds the stored lists, so the list, each family's builders and `mock()`'s builders are made once for the
	/// module, not once per root.
	func filledCallBuilders(ofCallWithRecord record: ObjectIdentifier, isInsideSendableFunction: Bool) -> SharedFilledCallBuilders? {
		filledFamiliesByCall[FilledFamiliesKey(record: record, isInsideSendableFunction: isInsideSendableFunction)]?.builders
	}

	/// Stores the families the call of `record` fills, inside a `@Sendable` function or outside one, with the builders
	/// `mock()` takes for them. The record is held, so no other record takes its address while the store lives. Called
	/// only in the driver's serial phase. Memory: two entries per shared call, each a family and a builder per builder
	/// the call fills, held as long as the mock worlds' graph.
	mutating func store(filledCallBuilders builders: SharedFilledCallBuilders, ofCallWithRecord record: ScopeRecord, isInsideSendableFunction: Bool) {
		filledFamiliesByCall[FilledFamiliesKey(record: ObjectIdentifier(record), isInsideSendableFunction: isInsideSendableFunction)] = (record, builders)
	}

	/// The record of a shared call's place where a root made it with `key`'s inputs, or `nil` where no root did yet
	/// (`NodeRecords.publicMockFilledCallRecord`). A root that reads it makes no record of the call: its work for the call's
	/// place is its key and one look-up.
	func placeRecord(of key: FilledCallPlaceKey) -> AliasPlaceRecord? {
		placeRecordsByKey[key]
	}

	/// Stores the record of a shared call's place that a root made with `key`'s inputs, which every other root that makes
	/// the call with those inputs reads. Called only in the driver's serial phase. Memory: one record per shared call and
	/// set of inputs, which holds the statements `closedStatements(of:)` holds for it, held as long as the mock worlds'
	/// graph.
	mutating func store(placeRecord record: AliasPlaceRecord, for key: FilledCallPlaceKey) {
		placeRecordsByKey[key] = record
	}

	/// The labels of the builders a shared call passes up (`PublicMockCall.passedUpBuilders`), where a root claimed a call of
	/// `key` already, or `nil` where none did yet. They read only the called mock's builders and routes and the places the
	/// call fills, which the key holds: the called type, which fixes the called mock's plan, and each argument's site and
	/// whether the call fills it.
	func passedUpBuilderLabels(of key: PublicMockCallKey) -> Set<String>? {
		passedUpBuilderLabelsByKey[key]
	}

	/// Stores the labels of the builders a call of `key` passes up. Called only in the driver's serial phase. Memory: one
	/// set of labels per shared call, held as long as the mock worlds' graph.
	mutating func store(passedUpBuilderLabels labels: Set<String>, for key: PublicMockCallKey) {
		passedUpBuilderLabelsByKey[key] = labels
	}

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
	private var passedUpBuilderLabelsByKey = [PublicMockCallKey: Set<String>]()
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
	init(spelledCall: SpelledCallKey, callRecord: ScopeRecord) {
		self.spelledCall = spelledCall
		self.callRecord = callRecord
	}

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
	init(fill: String, fillRecord: ScopeRecord, typesDeclaredEscaping: Set<TypeDescription>) {
		self.fill = fill
		self.fillRecord = fillRecord
		self.typesDeclaredEscaping = typesDeclaredEscaping
	}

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

/// The functions the fills of the first root of each shared call spell, which the driver collects in its serial phase
/// and stores (`MockWorldsCallParts.store(fillFunctionCode:for:of:)`): set only while those roots are lowered.
enum SpelledFillRecording {
	/// One thing a first root spelled: a fill's function, every statement its call declares before its guard, or the record
	/// of its call's place.
	enum Spelling: Sendable {
		case fill(call: SpelledCallKey, fill: SpelledFillKey, code: GeneratedCode)
		case closedCall(ClosedCallKey, statements: [GeneratedCode])
		case placeRecord(FilledCallPlaceKey, record: AliasPlaceRecord)
		case passedUpBuilderLabels(PublicMockCallKey, labels: Set<String>)
	}

	@TaskLocal static var continuation: AsyncStream<Spelling>.Continuation?
}

extension MockWorldsCallParts {
	/// Stores what a first root spelled (`SpelledFillRecording`).
	mutating func store(_ spelling: SpelledFillRecording.Spelling) {
		switch spelling {
		case let .fill(call, fill, code):
			store(fillFunctionCode: code, for: fill, of: call)
		case let .closedCall(call, statements):
			store(closedStatements: statements, for: call)
		case let .placeRecord(key, record):
			store(placeRecord: record, for: key)
		case let .passedUpBuilderLabels(key, labels):
			store(passedUpBuilderLabels: labels, for: key)
		}
	}
}

/// What a call part reads of a call of another module's public mock, spelled so that two calls with equal keys make equal
/// call parts whichever roots make them: the called mock's type, the call's fill arguments in their order (each fill's
/// site and the declaration that fulfills it, each place passed up by its site), and the labels and forms the caller
/// hands (`PublicMockCall.passedParameters`), in signature order. An explicit projection of what the parts read, never a
/// synthesized `==` of a type that carries diagnostic payload. Its contents are the fills lane's to extend: a part that
/// reads more of the call adds it here in the same change.
struct PublicMockCallKey: Hashable, Sendable {
	/// The key of `scope`'s call, or `nil` for a scope that calls no public mock.
	init?(callOf scope: ConstructionScope) {
		guard let call = scope.publicMockCall else { return nil }
		GenerationWork.record(scope.holeArguments.count, by: .makingPublicMockCallKey)
		calledType = call.type.asSource
		fillArguments = scope.holeArguments.map { argument in
			switch argument {
			case let .fill(hole, fill, _):
				FillArgument(site: Site(hole.site), fulfillingType: fill.instantiable.concreteInstantiable.asSource)
			case let .passUp(hole):
				FillArgument(site: Site(hole.site), fulfillingType: nil)
			}
		}
		handedParameters = call.passedParameters.map { parameter in
			HandedParameter(name: parameter.name, type: parameter.type.asSource, property: parameter.dependency.property.asSource)
		}
	}

	struct Site: Hashable, Sendable {
		init(_ site: SeamSignature.Hole.Site) {
			seamType = site.seamType.asSource
			path = site.path.map(\.asSource)
		}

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
