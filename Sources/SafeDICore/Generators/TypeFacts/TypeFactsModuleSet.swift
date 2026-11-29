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

/// The module's type facts: one set per module, keyed by each root's `ScopeRecord`, read through a view of one root
/// (`facts(of:forMockGeneration:)`). The driver builds every world the run reads, in its serial phase, through a
/// `Builder`, and freezes the set (`Builder.frozen()`) before any task of the parallel phase starts; the set is then
/// `Sendable` and takes no more worlds, so nothing is built on a reader's first ask and no reader decides what is built.
/// The worlds of mock roots are built only where the module has a mock root, so a module with none pays nothing for
/// them.
///
/// The rooted initializers of `TypeFactsGraph` (`init(root:…)`, `init(roots:…)`, `init(walk:…)`, `init(topOf:…)`) are
/// called only from this file: `SourceRuleTests`' `typeFactsRootedInitializer` fails on a call anywhere else, but in the
/// files it lists as pending, each with the lane that moves it onto the set.
///
/// Today each root's view holds the world its root reaches, built once however many readers ask for it, and what each
/// record gives a world's facts (`TypeFactsRecordFacts`) is made once for the module, however many worlds reach the
/// record. Each world still numbers its facts with IDs of its own (`TypeFactsWorldIDs`); module-wide dense IDs per
/// `ScopeRecord`, which every view reads with no translation, and the rows of the declarations several roots reach,
/// shared, come behind this API in later steps, which change no reader.
///
/// It holds each world it was built with, and the record of each root, for as long as its owner keeps it: the
/// production set lives as long as the module's dependency trees (`DependencyTreeGenerator.DependencyTrees`).
struct TypeFactsModuleSet: Sendable {
	/// What the set holds of one root in one mode.
	struct View: Sendable {
		/// The world the root builds: every declaration it reaches, and their facts.
		let world: TypeFactsGraph
	}

	/// The facts of the world `scope` roots, as a mock root's where `forMockGeneration` holds, or `nil` where the driver
	/// built no such world. Reads only: the set is frozen.
	func facts(of scope: ConstructionScope, forMockGeneration: Bool) -> View? {
		viewsByRoot[Key(scope: scope, forMockGeneration: forMockGeneration)]?.view
	}

	/// A root in a mode, by its record's identity, which the entry keeps alive so that no other record takes its address
	/// while the set lives. The identity orders nothing and reaches no output.
	fileprivate struct Key: Hashable, Sendable {
		init(scope: ConstructionScope, forMockGeneration: Bool) {
			record = ObjectIdentifier(scope.identity)
			self.forMockGeneration = forMockGeneration
		}

		let record: ObjectIdentifier
		let forMockGeneration: Bool
	}

	fileprivate struct Entry: Sendable {
		/// Held so that the key's identity stays the record's.
		let record: ScopeRecord
		let view: View
	}

	fileprivate let viewsByRoot: [Key: Entry]

	/// The call part of a call of another module's public mock that fills places of the mock it calls: what the call's
	/// records hold that no root's spelling decides, made once per module and key in the serial phase
	/// (`Builder.publicMockCallPart(for:make:)`), or the refusal of the call. Retargeted to `PublicMockCallFillRecords` when
	/// node records split the records into the call part and the caller's part.
	typealias PublicMockCallPart = Result<PublicMockFilledCallRecords, NodeRecordRefusal>

	/// The call part made for `key`, or `nil` where the driver made none. Reads only: the set is frozen.
	func publicMockCallPart(for key: PublicMockCallKey) -> PublicMockCallPart? {
		callPartsByKey[key]
	}

	/// What a call part reads of a call of another module's public mock, spelled so that two calls with equal keys make
	/// equal call parts whichever roots make them: the called mock's type, the call's fill arguments in their order (each
	/// fill's site and the declaration that fulfills it, each place passed up by its site), and the labels and forms the
	/// caller hands (`PublicMockCall.passedParameters`), in signature order. An explicit projection of what the parts read,
	/// never a synthesized `==` of a type that carries diagnostic payload.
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

	fileprivate let callPartsByKey: [PublicMockCallKey: PublicMockCallPart]

	/// The driver's builder of the set, used only in its serial phase.
	struct Builder {
		init() {}

		/// The view of the world `scope` roots, built now unless the builder holds it already: a root several of the
		/// driver's steps read is built once. `walk`, the walk of the world's declarations a step made to decide whether
		/// to build it, is handed to the world rather than walked again.
		@discardableResult
		mutating func build(rootedAt scope: ConstructionScope, forMockGeneration: Bool, walk: TypeFactsWalk? = nil) -> View {
			let key = Key(scope: scope, forMockGeneration: forMockGeneration)
			if let entry = viewsByRoot[key] {
				return entry.view
			}
			let view = View(world: TypeFactsGraph(
				walk: walk ?? TypeFactsWalk(root: scope),
				forMockGeneration: forMockGeneration,
				mockRootNames: MockRootNames(),
				seeds: nil,
				frontierRows: { _ in nil },
				recordFacts: &recordFacts,
			))
			viewsByRoot[key] = Entry(record: scope.identity, view: view)
			return view
		}

		/// The set, which takes no more worlds.
		func frozen() -> TypeFactsModuleSet {
			TypeFactsModuleSet(viewsByRoot: viewsByRoot, callPartsByKey: callPartsByKey)
		}

		/// The call part for `key`, made now by `make` unless the builder holds it already: calls of one key, however many
		/// roots make them, make it once for the module.
		@discardableResult
		mutating func publicMockCallPart(for key: PublicMockCallKey, make: () -> PublicMockCallPart) -> PublicMockCallPart {
			if let part = callPartsByKey[key] {
				return part
			} else {
				let part = make()
				callPartsByKey[key] = part
				return part
			}
		}

		private var viewsByRoot = [Key: Entry]()
		private var callPartsByKey = [PublicMockCallKey: PublicMockCallPart]()
		/// What each record gives the facts of every world built here, made once per record for the module.
		private var recordFacts = TypeFactsRecordFacts.ByRecord()
	}
}
