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

/// A draw of apps in which two modules declare a type of one name that have nothing to do with one another: the shape of a
/// fault where the app's code named a library's type without its module, so that Swift found the other type or neither.
///
/// The graph is another draw's (`Base`), with one more type under the name of a type of another module. The source of no module that
/// sees both mentions the name, so Swift compiles all of it as before, and neither do the probes. What the graph builds
/// doesn't change, so the probes are the other draw's.
///
/// The axes of the shape matrix the draw draws:
/// - What the name's first type is: a library type with a dependency tree of its own, a plain `@Instantiable` or a protocol.
/// - What the added type is (`AddedType`), whether it is `public`, and whether it stands in the app or in a library.
/// - The other draw's own axes, the order of properties among them.
/// - Integrations: both are drawn, but the graphs of `GraphFuzzerRootInLibraryModuleDraw` are run only as Bazel runs the tool.
///
/// Cells not drawn, each with its reason:
/// - A graph that reads a `Lamp`: SafeDI refuses many of them for another cause, which the other draws' suites list.
/// - Two `@Instantiable` types of one name, both known to one module's run: SafeDI refuses them, and
///   `SafeDIToolGraphFuzzerTypeNameInTwoModulesDrawTests` holds it to that.
/// - A module whose own source uses the name where it sees both types: Swift finds it ambiguous, which is no fault of
///   SafeDI's.
/// - A mock: `mock()` takes a library type’s places as parameters, so SafeDI generates no fill for them.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 60 seeds (`SafeDIToolGraphFuzzerTypeNameInTwoModulesDrawTests`), with its other tests in
/// about 520 s of processor time in a debug build.
enum GraphFuzzerTypeNameInTwoModulesDraw {
	/// "TwiceNam" in ASCII.
	static let randomSeedMask: UInt64 = 0x54776963654E616D

	/// The draw that the graph is from.
	enum Base: CaseIterable, Equatable {
		case severalWaysRound
		case rootInLibraryModule
	}

	/// What the type of the name that the graph uses is.
	enum NamedType: CaseIterable, Equatable {
		case libraryType
		case plainType
		case proto
	}

	/// The type that the draw adds.
	enum AddedType: CaseIterable, Equatable {
		case finalClass
		case structure
		case enumeration
		case actor
		case proto
		case typeAlias
		/// A class inside an enum of another name.
		case nestedClass
		case instantiableClass

		func source(_ name: String, isPublic: Bool, enclosing: String) -> String {
			let access = isPublic ? "public " : ""
			let initializer = "    \(access)init() {}\n"
			return switch self {
			case .finalClass: "\(access)final class \(name): Sendable {\n\(initializer)}\n"
			case .structure: "\(access)struct \(name): Sendable {\n\(initializer)}\n"
			case .enumeration: "\(access)enum \(name) {\n    case only\n}\n"
			case .actor: "\(access)actor \(name) {\n\(initializer)}\n"
			case .proto: "\(access)protocol \(name): Sendable {}\n"
			case .typeAlias: "\(access)typealias \(name) = Int\n"
			case .nestedClass: "\(access)enum \(enclosing) {\n    \(access)final class \(name): Sendable {\n    \(initializer)    }\n}\n"
			case .instantiableClass: GraphFuzzerDrawnType(name: name).source
			}
		}
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let base: Base
		let baseSeed: UInt64
		let added: AddedType
		let isPublic: Bool
		/// The name that two modules declare, what it is in the graph, and the module that declares it a second time.
		let name: String
		let named: NamedType
		let addingModule: String
		var propertiesAreReversed: Bool

		/// Whether SafeDI has to refuse the graph: it reads two `@Instantiable` types of the name.
		var declaresInstantiableTwice: Bool {
			added == .instantiableClass && named != .proto
		}
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let base = random.element(of: Base.allCases)
		let added = random.element(of: AddedType.allCases)
		// A library type is what the fault needs, so it is drawn as often as the others together.
		let wanted = random.element(of: [NamedType.libraryType, .libraryType, .plainType, .proto])
		// A graph of the other draw may have no name to declare again, or none of the wanted type.
		while true {
			let baseSeed = UInt64(random.integer(in: 0...9_999))
			guard !readsLamp(base, seed: baseSeed) else { continue }
			let isPublic = added == .instantiableClass || random.percentChance(70)
			let graph = graph(of: base, seed: baseSeed, propertiesAreReversed: false)
			let names = namesToDeclareAgain(in: graph, publicly: isPublic).filter { $0.named == wanted }
			guard !names.isEmpty else { continue }
			let (name, _, addingModules) = random.element(of: names)
			return Draw(seed: seed, base: base, baseSeed: baseSeed, added: added, isPublic: isPublic, name: name, named: wanted, addingModule: random.element(of: addingModules), propertiesAreReversed: random.percentChance(50))
		}
	}

	/// The graph of `draw` for the template's oracle, or, for `addingNothing`, without the second type of the name.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, addingNothing: Bool = false) -> GraphFuzzerTemplateOracle.Graph {
		let base = graph(of: draw.base, seed: draw.baseSeed, propertiesAreReversed: draw.propertiesAreReversed)
		// The comparator compiles many seeds' graphs into one batch, and two seeds may draw one graph.
		let prefix = "N\(draw.seed)_"
		func renamed(_ text: String) -> String {
			text.replacing(#/\b[SD]\d+_/#, with: prefix)
		}
		let name = renamed(draw.name)
		return GraphFuzzerTemplateOracle.Graph(
			name: "type name in two modules seed \(draw.seed)\(addingNothing ? " adding nothing" : "")",
			modules: base.modules.map { module in
				module.editingSwiftFiles { file in
					renamed(file) + (module.name == draw.addingModule && !addingNothing ? "\n" + draw.added.source(name, isPublic: draw.isPublic, enclosing: "\(prefix)Outskirts") : "")
				}
			},
			integration: base.integration,
			probePaths: base.probePaths.map { GraphFuzzerTemplateDraw.ProbePath(name: renamed($0.name), expression: renamed($0.expression), expected: renamed($0.expected)) },
		)
	}

	// MARK: Private

	/// Whether the graph of `seed` reads a `Lamp`. SafeDI refuses many of those for it, whatever their types' names.
	private static func readsLamp(_ base: Base, seed: UInt64) -> Bool {
		switch base {
		case .severalWaysRound: GraphFuzzerSeveralWaysRoundDraw.draw(seed: seed).lampRead != .none
		case .rootInLibraryModule: GraphFuzzerRootInLibraryModuleDraw.draw(seed: seed).lampMaker != nil
		}
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func graph(of base: Base, seed: UInt64, propertiesAreReversed: Bool) -> GraphFuzzerTemplateOracle.Graph {
		switch base {
		case .severalWaysRound:
			var draw = GraphFuzzerSeveralWaysRoundDraw.draw(seed: seed)
			draw.propertiesAreReversed = propertiesAreReversed
			return GraphFuzzerSeveralWaysRoundDraw.graph(of: draw)
		case .rootInLibraryModule:
			var draw = GraphFuzzerRootInLibraryModuleDraw.draw(seed: seed)
			draw.propertiesAreReversed = propertiesAreReversed
			// As the SwiftPM plugin runs the tool, some of these graphs don't compile, whatever their types' names.
			let graph = GraphFuzzerRootInLibraryModuleDraw.graph(of: draw)
			return GraphFuzzerTemplateOracle.Graph(name: graph.name, modules: graph.modules, integration: .moduleInfo, probePaths: graph.probePaths)
		}
	}

	/// The names that `graph` declares and doesn't spell in its probes, with the modules that can declare them again without a
	/// module that sees both mentioning them, in the order of their declarations.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func namesToDeclareAgain(in graph: GraphFuzzerTemplateOracle.Graph, publicly isPublic: Bool) -> [(name: String, named: NamedType, addingModules: [String])] {
		let sources = graph.modules.map { ($0, $0.swiftFileContentByFilePath.sorted { $0.key < $1.key }.map(\.value).joined()) }
		func mentions(_ text: String, _ name: Substring) -> Bool {
			text.firstRange(of: "\(name)") != nil && text.split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "_" }).contains(name)
		}
		return sources.flatMap { declaring, source in
			source.matches(of: /(@Instantiable[^\n]*\n)?public (?:final class|protocol) (\w+)/).compactMap { match in
				let name = match.output.2
				let named: NamedType = switch match.output.1 {
				case let attribute?: attribute.contains("generateDependencyTree: true") ? .libraryType : .plainType
				case nil: .proto
				}
				guard !graph.probePaths.contains(where: { mentions($0.expression, name) }) else { return nil }
				let addingModules = graph.modules.filter { adding in
					adding.name != declaring.name && !sources.contains { module, source in
						(module.name == adding.name || isPublic && module.dependencies.contains(adding.name)) && mentions(source, name)
					}
				}.map(\.name)
				return addingModules.isEmpty ? nil : (String(name), named, addingModules)
			}
		}
	}
}
