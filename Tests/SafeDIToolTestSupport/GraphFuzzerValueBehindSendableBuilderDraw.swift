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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type’s loop on which a type makes a value and then opens
/// that library type again, the shape of a fault where an app’s type read `nil` instead of that value, without a word, since a
/// `Sendable` builder stood on the way to it and takes no value.
///
/// `Feature`’s library type `Shelf` holds a `Row`, whose place `service` `Middle`’s `Service` fills. A `Service` holds a `Helper`
/// with the place `label`, and leads back through a `Relay`, which makes a `Badge` and holds a `Shelf`. `App`’s `Label` fills
/// `label` and reads the `Badge`. Every type’s name starts with `B<seed>_`, so that the comparator compiles many seeds’ graphs
/// into one batch.
///
/// SafeDI may refuse a graph whose `Sendable` builder can’t take the value, but never build one whose `Label` lacks it or reads
/// another round’s. What each probe reads: whether the `Label` of each round holds the `Badge` nearest above it.
///
/// The axes of the shape matrix the draw draws:
/// - How each type on the way holds the next: drawn for each step (`Holding`), a value, a plain builder or a `Sendable` one.
///   The way back into the loop is always a builder.
/// - Declaration order: drawn, of what a `Relay` and a `Service` declare.
/// - Who fills the places: `Middle` and `App`, or in one graph of five `Feature` itself, as the error advises.
/// - Whether a value stands above the loop too: drawn (`screenMakesBadge`). How it is read: only if available, and where one
///   stands above the loop required too.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A lazy value: `GraphFuzzerLoopValueMadeLateDraw` draws it on a loop.
/// - Two entrances into the loop: `GraphFuzzerLoopValueMadeLateDraw` draws them.
/// - Two builders of one place: `SafeDIToolLibraryValueBehindSendableBuilderTests` tests a `Sendable` one beside a plain one.
/// - A mock: `mock()` takes a library type’s places as its own parameters, and hands them nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerValueBehindSendableBuilderDraw {
	/// "BadgeWay" in ASCII.
	static let randomSeedMask: UInt64 = 0x4261646765576179

	/// How a type holds the next one on the way.
	enum Holding: CaseIterable {
		case value
		case builder
		case sendableBuilder
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let row: Holding
		let service: Holding
		let helper: Holding
		let label: Holding
		/// How a `Service` holds the `Relay`, never as a value.
		let relay: Holding
		let shelfOfRelay: Holding
		/// Whether a `Relay` declares its `Badge` before its `Shelf`.
		let relayDeclaresBadgeFirst: Bool
		/// Whether a `Service` declares its `Helper` before its `Relay`.
		let serviceDeclaresHelperFirst: Bool
		let libraryFillsItsPlaces: Bool
		/// Whether `Middle`’s library type `Screen`, which holds the first `Shelf`, makes a `Badge` too.
		let screenMakesBadge: Bool
		let readIsOnlyIfAvailable: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"B\(seed)_"
		}

		/// Whether a `Sendable` builder stands between `Row`’s place and what reads the `Badge`.
		var hidesBadgeFromLabel: Bool {
			[service, helper, label].contains(.sendableBuilder)
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		// With each step at random, a graph without a `Sendable` builder beneath the filled place would be rare.
		func holding() -> Holding {
			random.percentChance(65) ? .value : random.element(of: [.builder, .sendableBuilder])
		}
		let screenMakesBadge = random.percentChance(30)
		return Draw(
			seed: seed,
			row: holding(),
			service: holding(),
			helper: holding(),
			label: holding(),
			relay: random.percentChance(60) ? .builder : .sendableBuilder,
			shelfOfRelay: holding(),
			// Most graphs whose `Relay` builds its `Shelf` first are refused, since no `Badge` exists yet.
			relayDeclaresBadgeFirst: random.percentChance(75),
			serviceDeclaresHelperFirst: random.percentChance(50),
			libraryFillsItsPlaces: random.percentChance(20),
			screenMakesBadge: screenMakesBadge,
			readIsOnlyIfAvailable: !screenMakesBadge || random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "value behind sendable builder seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Feature`, `Middle` and `App`, each above those before it and in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func instantiated(_ label: String, _ type: String, _ holding: Holding = .value) -> Member {
			let spelledType = switch holding {
			case .value: "\(prefix)\(type)"
			case .builder: "Instantiator<\(prefix)\(type)>"
			case .sendableBuilder: "SendableInstantiator<\(prefix)\(type)>"
			}
			return Member(attribute: "@Instantiated", label: label, type: spelledType)
		}
		func place(_ label: String, _ type: String, filledBy filler: String, _ holding: Holding) -> Member {
			switch holding {
			case .value: Member(attribute: "@Instantiated", label: label, type: "any \(prefix)\(type)")
			case .builder: Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)\(filler)\")", label: label, type: "ErasedInstantiator<(), any \(prefix)\(type)>")
			case .sendableBuilder: Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)\(filler)\")", label: label, type: "SendableErasedInstantiator<(), any \(prefix)\(type)>")
			}
		}
		func declaration(of type: String, macro: String = "@Instantiable", conformances: String = "", members: [Member] = []) -> String {
			Self.declaration(of: prefix + type, macro: macro, conformances: conformances, members: members)
		}
		func inOrder(_ first: Member, _ second: Member, asWritten: Bool) -> [Member] {
			asWritten ? [first, second] : [second, first]
		}
		let library = "@Instantiable(generateDependencyTree: true)"
		let badge = instantiated("badge", "Badge")
		let fillOfRow = [
			declaration(of: "Helper", members: [place("label", "Labeling", filledBy: "Label", draw.label)]),
			declaration(of: "Relay", members: inOrder(badge, instantiated("shelf", "Shelf", draw.shelfOfRelay), asWritten: draw.relayDeclaresBadgeFirst)),
			declaration(
				of: "Service",
				macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Serving).self])",
				conformances: ", \(prefix)Serving",
				members: inOrder(instantiated("helper", "Helper", draw.helper), instantiated("relay", "Relay", draw.relay), asWritten: draw.serviceDeclaresHelperFirst),
			),
		]
		let label = declaration(
			of: "Label",
			macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Labeling).self])",
			conformances: ", \(prefix)Labeling",
			members: [
				draw.readIsOnlyIfAvailable
					? Member(attribute: "@Received(onlyIfAvailable: true)", label: "badge", type: "\(prefix)Badge?")
					: Member(attribute: "@Received", label: "badge", type: "\(prefix)Badge"),
			],
		)
		let feature = [
			"import SafeDI\n",
			"public protocol \(prefix)Serving: Sendable {}\n",
			"public protocol \(prefix)Labeling: Sendable {}\n",
			declaration(of: "Badge"),
			declaration(of: "Row", members: [place("service", "Serving", filledBy: "Service", draw.service)]),
			declaration(of: "Shelf", macro: library, members: [instantiated("row", "Row", draw.row)]),
		] + (draw.libraryFillsItsPlaces ? fillOfRow + [label] : [])
		let middle = [
			"import Feature\nimport SafeDI\n",
			declaration(of: "Screen", macro: library, members: (draw.screenMakesBadge ? [badge] : []) + [instantiated("shelf", "Shelf")]),
		] + (draw.libraryFillsItsPlaces ? [] : fillOfRow)
		let app = [
			"import Feature\nimport Middle\nimport SafeDI\n",
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", members: [instantiated("screen", "Screen")]),
		] + (draw.libraryFillsItsPlaces ? [] : [label])
		return [("Feature", feature), ("Middle", middle), ("App", app)].enumerated().map { index, module in
			ModuleFixture(
				name: module.0,
				packageName: "\(module.0.lowercased())package",
				swiftFileContentByFilePath: ["\(module.0).swift": module.1.joined(separator: "\n")],
				dependencies: Array(["Feature", "Middle"].prefix(index)),
			)
		}
	}

	/// The probes of `draw`’s graph: whether the `Label` of each of the first three rounds holds the `Badge` nearest above it, or
	/// none where none stands above it.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		func opened(_ way: String, _ holding: Holding) -> String {
			switch holding {
			case .value: way
			case .builder, .sendableBuilder: "\(way).instantiate()"
			}
		}
		var statements = "let shelf0 = root.screen.shelf; "
		var nearestBadge = draw.screenMakesBadge ? "root.screen.badge" : "nil"
		return (0..<3).map { round in
			if round > 0 {
				statements += "let relay\(round) = service\(round - 1).relay.instantiate(); let shelf\(round) = \(opened("relay\(round).shelf", draw.shelfOfRelay)); "
				nearestBadge = "relay\(round).badge"
			}
			statements += "guard let service\(round) = \(opened("\(opened("shelf\(round).row", draw.row)).service", draw.service)) as? \(prefix)Service, "
			statements += "let label\(round) = \(opened("\(opened("service\(round).helper", draw.helper)).label", draw.label)) as? \(prefix)Label else { return \"no label\" }; "
			return GraphFuzzerTemplateDraw.ProbePath(
				name: "badge of round \(round)",
				expression: "{ (root: \(prefix)Root) -> String in \(statements)let nearest: \(prefix)Badge? = \(nearestBadge); return label\(round).badge === nearest ? \"the nearest badge\" : \"another badge or none\" }(\(prefix)Root())",
				expected: "the nearest badge",
			)
		}
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String, conformances: String, members: [Member]) -> String {
		"""
		\(macro)
		public final class \(type): Instantiable\(conformances), @unchecked Sendable {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
