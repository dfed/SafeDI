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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type that fills two places of one label and of different
/// types, the shape of a fault where the level that the enclosing library publishes for it declared one member twice, so that
/// the generated code didn’t compile.
///
/// `Feature`’s seams `ShortList` and `LongList` each have a place `row`, which `Middle`’s seam `TitledRow` fills. `TitledRow`
/// has the places `badge` and `label`. `Upper`’s seam `Home` builds both lists, and its `BadgedLabel` fills `label` and has a
/// place `badge` of its own. `App`’s `Star` fills every `badge` and receives `user`. Every type’s name starts with
/// `S<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// What each probe reads: whether the four stars beneath a home, two beneath each list’s row, hold the user that this home,
/// or that row, was opened with, in the first home and in the two opened after it. The two rows of a home hold equal values, so
/// a place that read the other place’s member would pass: the draw guards that the members have names of their own, and
/// `SafeDIToolLibraryNestedFillValueTests` which one each place reads.
///
/// The axes of the shape matrix the draw draws:
/// - Without a loop and with one: drawn (`starOpensHome`), the star of the long list’s label opens the next `Home`.
/// - How the two places hold their rows: drawn (`Rows`).
/// - What forwards the value: `Home`, or the row itself.
/// - Declaration order: drawn, the short list before or after the long one, and the user before or after the lists.
/// - How the value is read: drawn, required or only if available.
/// - Integrations: both are drawn.
/// - A type under two parents: `TitledRow` in every app, which fills the place `row` of `ShortList` and of `LongList`.
///
/// Cells not drawn, each with its reason:
/// - A row beneath a `Sendable` wrapper that reads `Home`’s user: SafeDI refuses a fill that reads a value bound outside the
///   `@Sendable` function that builds it.
/// - Two places of one label and of one type: the library’s level has one member for both.
/// - Spellings of the value’s type: the libraries hand it on under the label and the type that they declare themselves.
/// - A mock: it builds the library’s types itself and hands their places nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 40 seeds (`SafeDIToolGraphFuzzerTwoPlacesOfOneLabelDrawTests`), with its other
/// tests about 50 s of processor time in a debug build.
enum GraphFuzzerTwoPlacesOfOneLabelDraw {
	/// "TwoPlace" in ASCII.
	static let randomSeedMask: UInt64 = 0x54776F506C616365

	/// How `ShortList` and `LongList` hold their rows.
	enum Rows: CaseIterable, Equatable {
		/// By value and lazily.
		case valueAndLazy
		/// By value and through an instantiator.
		case valueAndBuilder
		/// By value and only if available.
		case valueAndOptional
		/// Through a plain and a `Sendable` instantiator, each of which the row’s user is forwarded to.
		case forwardingBuilders

		var rowForwardsUser: Bool {
			switch self {
			case .valueAndLazy, .valueAndBuilder, .valueAndOptional:
				false
			case .forwardingBuilders:
				true
			}
		}
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let rows: Rows
		/// Whether `Star` opens the next `Home`.
		let starOpensHome: Bool
		let longListIsDeclaredFirst: Bool
		let userIsDeclaredFirst: Bool
		let readIsOnlyIfAvailable: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"S\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			rows: random.element(of: Rows.allCases),
			starOpensHome: random.percentChance(60),
			longListIsDeclaredFirst: random.percentChance(50),
			userIsDeclaredFirst: random.percentChance(50),
			readIsOnlyIfAvailable: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "two places of one label seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Feature`, `Middle`, `Upper` and `App`, each above those before it and in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		func row(_ type: String) -> Member {
			Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)TitledRow\")", label: "row", type: type)
		}
		let anyRow = "any \(prefix)Row"
		let (shortRow, longRow) = switch draw.rows {
		case .valueAndLazy:
			(instantiated("row", anyRow), instantiated("row", "LazilyInstantiated<\(anyRow)>"))
		case .valueAndBuilder:
			(instantiated("row", anyRow), row("ErasedInstantiator<(), \(anyRow)>"))
		case .valueAndOptional:
			(instantiated("row", anyRow), Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "row", type: "(\(anyRow))?"))
		case .forwardingBuilders:
			(row("ErasedInstantiator<\(prefix)User, \(anyRow)>"), row("SendableErasedInstantiator<\(prefix)User, \(anyRow)>"))
		}
		let user = Member(attribute: "@Forwarded", label: "user", type: "\(prefix)User")
		let badge = instantiated("badge", "any \(prefix)Badge")
		let shortList = instantiated("shortList", "\(prefix)ShortList")
		let longList = instantiated("longList", "\(prefix)LongList")
		func withUser(_ members: [Member], if forwardsUser: Bool) -> [Member] {
			guard forwardsUser else { return members }
			return draw.userIsDeclaredFirst ? [user] + members : members + [user]
		}
		let received = draw.readIsOnlyIfAvailable
			? Member(attribute: "@Received(onlyIfAvailable: true)", label: "user", type: "\(prefix)User?")
			: Member(attribute: "@Received", label: "user", type: "\(prefix)User")
		let feature = [
			"import SafeDI\n",
			"public protocol \(prefix)Row: Sendable {}\n",
			declaration(of: "\(prefix)User"),
			declaration(of: "\(prefix)ShortList", macro: "@Instantiable(generateDependencyTree: true)", members: [shortRow]),
			declaration(of: "\(prefix)LongList", macro: "@Instantiable(generateDependencyTree: true)", members: [longRow]),
		]
		let middle = [
			"import Feature\nimport SafeDI\n",
			"public protocol \(prefix)Badge: Sendable {}\n",
			"public protocol \(prefix)Label: Sendable {}\n",
			declaration(
				of: "\(prefix)TitledRow",
				macro: "@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any \(prefix)Row).self])",
				conformances: ", \(prefix)Row",
				members: withUser([badge, instantiated("label", "any \(prefix)Label")], if: draw.rows.rowForwardsUser),
			),
		]
		let upper = [
			"import Feature\nimport Middle\nimport SafeDI\n",
			declaration(
				of: "\(prefix)BadgedLabel",
				macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Label).self])",
				conformances: ", \(prefix)Label",
				members: [badge],
			),
			declaration(
				of: "\(prefix)Home",
				macro: "@Instantiable(generateDependencyTree: true)",
				members: withUser(draw.longListIsDeclaredFirst ? [longList, shortList] : [shortList, longList], if: !draw.rows.rowForwardsUser),
			),
		]
		let app = [
			"import Feature\nimport Middle\nimport SafeDI\nimport Upper\n",
			declaration(
				of: "\(prefix)Star",
				macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Badge).self])",
				conformances: ", \(prefix)Badge",
				members: [received] + (draw.starOpensHome ? [instantiated("homeBuilder", "SendableInstantiator<\(prefix)Home>")] : []),
			),
			declaration(of: "\(prefix)Root", macro: "@Instantiable(isRoot: true)", members: [instantiated("homeBuilder", "Instantiator<\(prefix)Home>")]),
		]
		return [("Feature", feature), ("Middle", middle), ("Upper", upper), ("App", app)].enumerated().map { index, module in
			ModuleFixture(
				name: module.0,
				packageName: "\(module.0.lowercased())package",
				swiftFileContentByFilePath: ["\(module.0).swift": module.1.joined(separator: "\n")],
				dependencies: Array(["Feature", "Middle", "Upper"].prefix(index)),
			)
		}
	}

	/// The probes of `draw`’s graph: whether each star of a home holds the user that its home or its row was opened with.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let (openShortRow, openLongRow) = switch draw.rows {
		case .valueAndLazy:
			("", ".instance")
		case .valueAndBuilder:
			("", ".instantiate()")
		case .valueAndOptional:
			("", "!")
		case .forwardingBuilders:
			(".instantiate(user)", ".instantiate(user)")
		}
		let shortRow = "(home.shortList.row\(openShortRow) as! \(prefix)TitledRow)"
		let longRow = "(home.longList.row\(openLongRow) as! \(prefix)TitledRow)"
		func star(ofLabelIn row: String) -> String {
			"((\(row).label as! \(prefix)BadgedLabel).badge as! \(prefix)Star)"
		}
		let openHome = "homeBuilder.instantiate(\(draw.rows.rowForwardsUser ? "" : "user"))"
		let openNextHome = "user = \(prefix)User(); home = nextHomeBuilder.instantiate(\(draw.rows.rowForwardsUser ? "" : "user"))"
		let homes = draw.starOpensHome ? ["first", "second", "third"] : ["first"]
		return homes.enumerated().flatMap { homesBefore, home in
			[
				("short row’s badge", "(\(shortRow).badge as! \(prefix)Star)"),
				("short row’s label", star(ofLabelIn: shortRow)),
				("long row’s badge", "(\(longRow).badge as! \(prefix)Star)"),
				("long row’s label", star(ofLabelIn: longRow)),
			].map { place, starOfPlace in
				let rounds = homesBefore == 0 ? "" : "for _ in 0..<\(homesBefore) { let nextHomeBuilder = \(star(ofLabelIn: longRow)).homeBuilder; \(openNextHome) }; "
				return GraphFuzzerTemplateDraw.ProbePath(
					name: "\(home) home’s \(place)",
					expression: "{ (root: \(prefix)Root) -> String in \(homesBefore == 0 ? "let" : "var") user = \(prefix)User(); \(homesBefore == 0 ? "let" : "var") home = root.\(openHome); \(rounds)return \(starOfPlace).user === user ? \"its own user\" : \"another user or none\" }(\(prefix)Root())",
					expected: "its own user",
				)
			}
		}
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String = "@Instantiable", conformances: String = "", members: [Member] = []) -> String {
		"""
		\(macro)
		public final class \(type): Instantiable\(conformances), @unchecked Sendable {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
