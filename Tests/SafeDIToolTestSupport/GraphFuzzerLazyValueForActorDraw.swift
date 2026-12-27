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

import Foundation

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a value that an app holds in two forms and that an actor reads through
/// its children, the shape of a fault where one generated function built the actor for both places and took the value as a plain
/// `LazilyInstantiated`, which Swift 6 does not let it send into the actor's initializer.
///
/// `Root` and `Desk`, which a builder of `Root`'s makes, each hold a `configuration` of their own and a `Cache`, an actor. One of
/// the two holds it as a `SendableLazilyInstantiated` and the other as an instance, and `Cache` or what it builds receives the
/// instance. Every type's name starts with `S<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// What each probe reads: that every reader beneath a `Cache` holds the `configuration` of the `Root` or `Desk` that holds the
/// `Cache`, and that each `Desk` has made a `configuration` of its own.
///
/// The axes of the shape matrix the draw draws:
/// - What reads the value (`Cache` itself, and beneath it a lazy value, a builder, a child, another actor): one to three, drawn.
/// - Which of `Root` and `Desk`, the two parents of `Cache`, holds the wrapper: drawn.
/// - The builder of `Desk` (plain or `Sendable`): drawn. A `Sendable` one gets a function of its own, which had no fault.
/// - `Desk` in a loop with itself: drawn.
/// - Whether a library declares every type but `Root`: drawn.
/// - Declaration order: drawn, each type's properties as listed or reversed.
///
/// Cells not drawn, each with its reason:
/// - A `configuration` that is not `Sendable`: the wrapper that one of the two holds requires it to be.
/// - A plain `LazilyInstantiated` in the wrapper's place: the function takes a plain wrapper then, as it did before.
/// - A place of a library that the actor fills: `SafeDIToolLazyValueSentToActorTests` compares its whole text.
/// - A builder of a loop that the actor takes: `GraphFuzzerBuilderForActorDraw` draws it.
/// - An optional value, or one read only if available: `Cache` takes the value in the same two forms, each around the optional.
/// - A type spelled in several ways: which form a function takes is decided by the wrapper alone, whatever it wraps.
/// - The second module integration: both generate the same functions of a root.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 60 seeds (`SafeDIToolGraphFuzzerLazyValueForActorDrawTests`), with its other tests
/// about 35 s of processor time in a debug build.
enum GraphFuzzerLazyValueForActorDraw {
	/// "LzyActor" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C7A794163746F72

	/// What reads `configuration` in a `Cache`.
	enum Reader: CaseIterable, Equatable {
		case cacheItself
		case lazyCatalog
		case catalogBuilder
		case plainCatalog
		case actorItBuilds
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// In the order of `Reader.allCases`.
		let readers: [Reader]
		let rootHoldsWrapper: Bool
		let deskBuilderIsSendable: Bool
		let deskIsInLoop: Bool
		let typesAreInLibrary: Bool
		let propertiesAreReversed: Bool

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let drawnReaders = (0..<random.element(of: [1, 2, 3])).map { _ in random.element(of: Reader.allCases) }
		return Draw(
			seed: seed,
			readers: Reader.allCases.filter(drawnReaders.contains),
			rootHoldsWrapper: random.percentChance(50),
			deskBuilderIsSendable: random.percentChance(25),
			deskIsInLoop: random.percentChance(50),
			typesAreInLibrary: random.percentChance(50),
			propertiesAreReversed: random.percentChance(50),
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "lazy value for actor seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `App`, and beneath it `Library` where that declares the types (`typesAreInLibrary`).
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func declaration(of type: String, as kind: String = "final class", isRoot: Bool = false, conformances: String = "", _ members: [Member]) -> String {
			let members = draw.propertiesAreReversed ? members.reversed() : members
			return """
			@Instantiable\(isRoot ? "(isRoot: true)" : "")
			public \(kind) \(prefix)\(type): Instantiable\(conformances) {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public \(kind == "actor" ? "nonisolated(unsafe) " : "")let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		/// The value and the actor that `Root` and `Desk` each hold.
		func valueAndCache(isWrapped: Bool) -> [Member] {
			[
				Member(attribute: "@Instantiated", label: "configuration", type: isWrapped ? "SendableLazilyInstantiated<\(prefix)Configuration>" : "\(prefix)Configuration"),
				Member(attribute: "@Instantiated", label: "cache", type: "\(prefix)Cache"),
			]
		}
		let deskBuilder = Member(attribute: "@Instantiated", label: "deskBuilder", type: "\(draw.deskBuilderIsSendable ? "Sendable" : "")Instantiator<\(prefix)Desk>")
		let receivedConfiguration = Member(attribute: "@Received", label: "configuration", type: "\(prefix)Configuration")
		let lazyCatalog = Member(attribute: "@Instantiated", label: "lazyCatalog", type: "LazilyInstantiated<\(prefix)Catalog>")
		let root = declaration(of: "Root", isRoot: true, conformances: ", @unchecked Sendable", valueAndCache(isWrapped: draw.rootHoldsWrapper) + [deskBuilder])
		var types = [
			"""
			@Instantiable
			public final class \(prefix)Configuration: Instantiable, Sendable {
			    public init() {}
			}

			""",
			declaration(of: "Desk", conformances: ", @unchecked Sendable", valueAndCache(isWrapped: !draw.rootHoldsWrapper) + (draw.deskIsInLoop ? [deskBuilder] : [])),
			declaration(of: "Cache", as: "actor", draw.readers.map { reader in
				switch reader {
				case .cacheItself:
					receivedConfiguration
				case .lazyCatalog:
					lazyCatalog
				case .catalogBuilder:
					Member(attribute: "@Instantiated", label: "catalogBuilder", type: "Instantiator<\(prefix)Catalog>")
				case .plainCatalog:
					Member(attribute: "@Instantiated", label: "catalog", type: "\(prefix)Catalog")
				case .actorItBuilds:
					Member(attribute: "@Instantiated", label: "store", type: "\(prefix)Store")
				}
			}),
		]
		if draw.readers != [.cacheItself] {
			types.append(declaration(of: "Catalog", [receivedConfiguration]))
		}
		if draw.readers.contains(.actorItBuilds) {
			types.append(declaration(of: "Store", as: "actor", [lazyCatalog]))
		}
		guard draw.typesAreInLibrary else {
			return [ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": (["import SafeDI\n", root] + types).joined(separator: "\n")])]
		}
		return [
			ModuleFixture(name: "Library", packageName: "librarypackage", swiftFileContentByFilePath: ["Library.swift": (["import SafeDI\n"] + types).joined(separator: "\n")]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": ["import Library\nimport SafeDI\n", root].joined(separator: "\n")], dependencies: ["Library"]),
		]
	}

	/// The probes of `draw`'s graph: what each reader holds in `Root`'s `Cache`, in a `Desk`'s, and in that of a `Desk` a `Desk` made.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let rootConfiguration = "root.configuration\(draw.rootHoldsWrapper ? ".instance" : "")"
		let holders = [("root", "root", draw.rootHoldsWrapper), ("desk", "root.deskBuilder.instantiate()", !draw.rootHoldsWrapper)]
			+ (draw.deskIsInLoop ? [("desk of a desk", "root.deskBuilder.instantiate().deskBuilder.instantiate()", !draw.rootHoldsWrapper)] : [])
		return holders.map { name, holder, holdsWrapper in
			let configuration = "holder.configuration\(holdsWrapper ? ".instance" : "")"
			let comparisons = draw.readers.map { reader in
				let read = switch reader {
				case .cacheItself:
					"configuration"
				case .lazyCatalog:
					"lazyCatalog.instance.configuration"
				case .catalogBuilder:
					"catalogBuilder.instantiate().configuration"
				case .plainCatalog:
					"catalog.configuration"
				case .actorItBuilds:
					"store.lazyCatalog.instance.configuration"
				}
				return "holder.cache.\(read) === \(configuration)"
			} + ["\(configuration) === \(rootConfiguration)"]
			return GraphFuzzerTemplateDraw.ProbePath(
				name: name,
				expression: "{ () -> String in let root = \(draw.typePrefix)Root(); let holder = \(holder); return withExtendedLifetime(root) { [\(comparisons.joined(separator: ", "))].map(\\.description).joined(separator: \" \") } }()",
				expected: (draw.readers.map { _ in "true" } + ["\(name == "root")"]).joined(separator: " "),
			)
		}
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
