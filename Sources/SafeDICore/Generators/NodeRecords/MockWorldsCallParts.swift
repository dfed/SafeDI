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
/// lowered (`DependencyTreeGenerator+MockOrchestration`), through `part(for:make:)`; from then on it is read only
/// (`part(for:)`), by every root's lowering, through the graph each task is handed. A value type, so the copy a task holds
/// takes no part made after it was handed. It holds every part for as long as the graph does: one module's mock
/// generation. A module that builds no mock worlds' graph (sharing off, or fewer than two mock roots) has no store, and
/// its roots make their call parts as they did.
struct MockWorldsCallParts: Sendable {
	init() {}

	/// The call part of one call: its records, or the refusal of the call. Retargeted to the call part alone when node
	/// records split the records into the call part and the caller's part.
	typealias Part = Result<PublicMockFilledCallRecords, NodeRecordRefusal>

	/// The part made for `key`, or `nil` where the driver made none.
	func part(for key: PublicMockCallKey) -> Part? {
		partsByKey[key]
	}

	/// The part for `key`, made now by `make` unless the store holds it already: calls of one key, however many roots
	/// make them, make it once for the module. Called only in the driver's serial phase.
	@discardableResult
	mutating func part(for key: PublicMockCallKey, make: () -> Part) -> Part {
		if let part = partsByKey[key] {
			return part
		} else {
			let part = make()
			partsByKey[key] = part
			return part
		}
	}

	private var partsByKey = [PublicMockCallKey: Part]()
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
