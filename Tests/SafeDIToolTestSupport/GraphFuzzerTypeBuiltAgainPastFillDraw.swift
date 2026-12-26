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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type that calls another library's and fills its place with
/// a type that leaves a place open for the app, where the app's type for that place builds again what stands above it.
///
/// `Lib`'s library type `Table` builds a `Side`, which holds the place `seat`. `Feature`'s library type `Room` builds a
/// `Corner`, which holds a `Table` and whose `seat` `Feature`'s `Chair` fills. `Chair` holds the place `cushion`, which the
/// app's `Pillow` fills, and `Pillow` opens one of the types above it again (`Again`). `Root` builds a `tag`, which `Pillow`
/// reads, and a type between may build a nearer one (`TagOwner`). Every type's name starts with `P<seed>_`, so that the
/// comparator compiles many seeds' graphs into one batch.
///
/// SafeDI has to refuse a graph in two cases alone (`isRefused`). Where `Pillow` opens `Side`, the app would have to fill the
/// `seat` of the `Side` it builds, and what fills that place is `Feature`'s to say, at its own call alone. Where `Corner` builds
/// the `tag` and holds `Table` by a `Sendable` builder, `Pillow` reads a value from outside that builder's function. What each
/// probe of another graph reads: whether the first `Pillow`, and those of the next two rounds, hold the `tag` nearest above
/// them. A graph that should be refused has the same probes.
///
/// Without the ways past a fill (`SeamPlaceWays`), SafeDI refuses every graph in which `Pillow` opens `Corner`.
///
/// The axes of the shape matrix the draw draws:
/// - Which type the app's type opens again: drawn, the calling library type, the type between, the called library type and
///   the type that holds the filled place.
/// - Which type builds the value nearest the app's type: drawn, the root, the type above the call, the type beneath it, or the
///   type that fills the place.
/// - Declaration order: drawn, of the properties of the type that builds the nearest value and of the app's type.
/// - How the value is read: drawn, required or only if available.
/// - How `Room` holds `Corner`, `Corner` holds `Table`, and `Pillow` what it opens: drawn.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A second way to the open place: the three tests of a type built above a library's call in
///   `SafeDIToolSeamPlaceReachedOverSeveralWaysTests` hold what is refused then.
/// - A library between `Feature` and `Lib` that passes `seat` up: the same suite holds it.
/// - A lazy value: what a loop's function takes is the subject of `SafeDIToolSeamLoopLabelInOneFormTests`.
/// - A mock: `mock()` takes a library type's places as its own parameters, and hands them nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerTypeBuiltAgainPastFillDraw {
	/// "PastFill" in ASCII.
	static let randomSeedMask: UInt64 = 0x5061737446696C6C

	/// The type that the app's type opens again.
	enum Again: String, CaseIterable, Equatable {
		case callingLibraryType = "Room"
		case typeAboveTheCall = "Corner"
		case calledLibraryType = "Table"
		case holderOfTheFilledPlace = "Side"
	}

	/// The type that builds the `tag` nearest the app's type.
	enum TagOwner: String, CaseIterable, Equatable {
		case root = "Root"
		case typeAboveTheCall = "Corner"
		case typeBeneathTheCall = "Side"
		case typeThatFillsThePlace = "Chair"
	}

	typealias Holder = GraphFuzzerPlaceBuiltAgainInLoopDraw.Holder

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let again: Again
		let tagOwner: TagOwner
		/// How `Room` holds its `Corner`.
		let cornerHolder: Holder
		/// How `Corner` holds its `Table`.
		let tableHolder: Holder
		/// How `Pillow` holds what it opens again: a builder.
		let againHolder: Holder
		let readIsOnlyIfAvailable: Bool
		let tagIsBuiltFirst: Bool
		let pillowReadsFirst: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"P\(seed)_"
		}

		/// Whether SafeDI has to refuse the graph: the app can't build a type of `Lib` whose place it has nothing to fill with,
		/// and a library hands a place beneath its `@Sendable` function no value that it builds outside that function.
		var isRefused: Bool {
			again == .holderOfTheFilledPlace || (tagOwner == .typeAboveTheCall && tableHolder == .sendableInstantiator)
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			again: random.element(of: Again.allCases),
			tagOwner: random.element(of: TagOwner.allCases),
			cornerHolder: random.element(of: Holder.allCases),
			tableHolder: random.element(of: Holder.allCases),
			againHolder: random.percentChance(50) ? .instantiator : .sendableInstantiator,
			readIsOnlyIfAvailable: random.percentChance(50),
			tagIsBuiltFirst: random.percentChance(50),
			pillowReadsFirst: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "type built again past a fill seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Lib`, `Feature` above it and `App` above both, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let seam = "@Instantiable(generateDependencyTree: true)"
		func instantiated(_ label: String, _ holder: Holder, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: holder.spelling(of: "\(prefix)\(type)"))
		}
		func members(of owner: TagOwner, _ member: Member) -> [Member] {
			guard draw.tagOwner == owner else { return [member] }
			let tag = instantiated("tag", .value, "Tag")
			return draw.tagIsBuiltFirst ? [tag, member] : [member, tag]
		}
		func fulfilling(_ type: String) -> String {
			"@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\(type)).self])"
		}
		let lib = [
			"import SafeDI\n",
			"public protocol \(prefix)Seat: Sendable {}\n",
			"public protocol \(prefix)Cushion: Sendable {}\n",
			declaration(of: "\(prefix)Tag"),
			declaration(of: "\(prefix)Table", macro: seam, members: [instantiated("side", .value, "Side")]),
			declaration(of: "\(prefix)Side", members: members(of: .typeBeneathTheCall, Member(attribute: "@Instantiated", label: "seat", type: "any \(prefix)Seat"))),
		]
		let feature = [
			"import Lib\nimport SafeDI\n",
			declaration(of: "\(prefix)Room", macro: seam, members: [instantiated("corner", draw.cornerHolder, "Corner")]),
			declaration(of: "\(prefix)Corner", members: members(of: .typeAboveTheCall, instantiated("table", draw.tableHolder, "Table"))),
			declaration(
				of: "\(prefix)Chair",
				macro: fulfilling("Seat"),
				conformances: ", \(prefix)Seat",
				members: members(of: .typeThatFillsThePlace, Member(attribute: "@Instantiated", label: "cushion", type: "any \(prefix)Cushion")),
			),
		]
		let read = draw.readIsOnlyIfAvailable
			? Member(attribute: "@Received(onlyIfAvailable: true)", label: "tag", type: "\(prefix)Tag?")
			: Member(attribute: "@Received", label: "tag", type: "\(prefix)Tag")
		let again = instantiated("again", draw.againHolder, draw.again.rawValue)
		let app = [
			"import Feature\nimport Lib\nimport SafeDI\n",
			declaration(of: "\(prefix)Root", macro: "@Instantiable(isRoot: true)", members: [instantiated("tag", .value, "Tag"), instantiated("room", .value, "Room")]),
			declaration(of: "\(prefix)Pillow", macro: fulfilling("Cushion"), conformances: ", \(prefix)Cushion", members: draw.pillowReadsFirst ? [read, again] : [again, read]),
		]
		return [
			ModuleFixture(name: "Lib", packageName: "libpackage", swiftFileContentByFilePath: ["Lib.swift": lib.joined(separator: "\n")]),
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": feature.joined(separator: "\n")], dependencies: ["Lib"]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Feature", "Lib"]),
		]
	}

	/// The probes of `draw`'s graph: whether the first `Pillow`, and those of the next two rounds, hold the `tag` nearest above
	/// them.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		/// The statements that go from what `start` names to the `Pillow` beneath it, naming each type on the way.
		func way(from start: Again) -> String {
			let steps: [(type: Again, statement: String)] = [
				(.typeAboveTheCall, "let corner = room.corner\(draw.cornerHolder.step); "),
				(.calledLibraryType, "let table = corner.table\(draw.tableHolder.step); "),
				(.holderOfTheFilledPlace, "let side = table.side; "),
			]
			let first = steps.firstIndex { $0.type == start }.map { $0 + 1 } ?? 0
			let nearestTag = switch draw.tagOwner {
			case .root:
				""
			case .typeAboveTheCall:
				start == .callingLibraryType || start == .typeAboveTheCall ? "tag = corner.tag; " : ""
			case .typeBeneathTheCall:
				"tag = side.tag; "
			case .typeThatFillsThePlace:
				"tag = chair.tag; "
			}
			return steps[first...].map(\.statement).joined()
				+ "guard let chair = side.seat as? \(prefix)Chair, let next = chair.cushion as? \(prefix)Pillow else { return \"no pillow\" }; pillow = next; \(nearestTag)"
		}
		func probe(_ name: String, rounds: Int) -> GraphFuzzerTemplateDraw.ProbePath {
			let label = draw.again.rawValue.lowercased()
			let laterRounds = (0..<rounds).map { _ in
				"do { let \(label) = pillow.again.instantiate(); \(way(from: draw.again)) }; "
			}.joined()
			return GraphFuzzerTemplateDraw.ProbePath(
				name: name,
				expression: "{ (root: \(prefix)Root) -> String in var tag = root.tag; var pillow: \(prefix)Pillow; do { let room = root.room; \(way(from: .callingLibraryType)) }; \(laterRounds)return pillow.tag === tag ? \"the nearest tag\" : \"another tag\" }(\(prefix)Root())",
				expected: "the nearest tag",
			)
		}
		return [probe("first round", rounds: 0), probe("second round", rounds: 1), probe("third round", rounds: 2)]
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String = "@Instantiable", conformances: String = "", members: [Member] = []) -> String {
		"""
		\(macro)
		public final class \(type): Instantiable, @unchecked Sendable\(conformances) {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
