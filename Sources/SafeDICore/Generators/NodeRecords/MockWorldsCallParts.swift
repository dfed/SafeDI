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

	private var partsByKey = [PublicMockCallKey: Part]()
	private var spelledFillsByCall = [SpelledCallKey: [SpelledFillKey: GeneratedCode]]()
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
	typealias Spelling = (call: SpelledCallKey, fill: SpelledFillKey, code: GeneratedCode)
	@TaskLocal static var continuation: AsyncStream<Spelling>.Continuation?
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
