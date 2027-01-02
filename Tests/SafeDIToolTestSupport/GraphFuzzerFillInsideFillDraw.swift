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

/// The draw of an app’s type that fills a library’s place inside another of the app’s fills, in a loop: `Suite`’s place `view`
/// holds a `View`, which opens a `Hall`, whose place `picture` holds a `Picture`, which opens the next `Suite`. `View` and, in half
/// of the graphs, `Picture` read `lamp`, which `Suite`, `Hall` and `Root` can have. Each gets the nearest above it or an error.
///
/// `Core` declares the library types `Suite` and `Hall`; `Door`, a library type between `Picture` and the next `Suite`, stands in
/// `Core` or in a module between (`Doors`). Every type’s name starts with `N<seed>_`, so that the comparator compiles many seeds’
/// graphs into one batch.
///
/// What each probe reads: whether the first `View`, the `Picture` in it and the `View` of the next `Suite` hold the nearest `lamp`.
///
/// The axes of the shape matrix the draw draws:
/// - Where `Suite`’s and `Hall`’s `lamp` comes from: drawn, forwarded or built, and for `Hall` none too.
/// - A `lamp` of `Root`’s: drawn.
/// - How each `lamp` is read: drawn, required or only if available.
/// - How each place is held: drawn, lazily or in an erased instantiator, each `Sendable` or not.
/// - What stands between `Picture` and the next `Suite`: drawn, nothing or a library type of the same or a third module.
/// - Declaration order: drawn for each type.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - Several ways to one place: `GraphFuzzerTwoValuesOnOneWayDraw` draws them.
/// - Mocks: `GraphFuzzerTwoValuesOnOneWayDraw` reads one beside its production root.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerFillInsideFillDraw {
	/// "FillFill" in ASCII.
	static let randomSeedMask: UInt64 = 0x46696C6C46696C6C

	/// Where a type’s `lamp` comes from.
	enum Source: CaseIterable, Equatable {
		case forwarded
		case built
		case none
	}

	/// How a library type holds its place.
	enum Holder: String, CaseIterable, Equatable {
		case lazy = "LazilyInstantiated"
		case sendableLazy = "SendableLazilyInstantiated"
		case instantiator = "ErasedInstantiator"
		case sendableInstantiator = "SendableErasedInstantiator"

		var isLazy: Bool {
			switch self {
			case .lazy, .sendableLazy: true
			case .instantiator, .sendableInstantiator: false
			}
		}

		/// What gives the instance.
		var read: String {
			isLazy ? "instance" : "instantiate()"
		}
	}

	/// What `Picture` opens the next `Suite` through.
	enum Between: CaseIterable, Equatable {
		case nothing
		case libraryType
		case libraryTypeOfThirdModule
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let suiteLamp: Source
		let hallLamp: Source
		let rootHasLamp: Bool
		let viewReadsOnlyIfAvailable: Bool
		/// Whether `Picture` reads `lamp` only if available; `nil` where it doesn’t read it.
		let pictureReadsOnlyIfAvailable: Bool?
		let viewHolder: Holder
		let pictureHolder: Holder
		let isHallBuiltAtOnce: Bool
		let isSuiteBuilderSendable: Bool
		let between: Between
		/// Whether the properties of `Suite`, `Hall`, `Picture`, `View` and `Root` stand in the reverse order.
		let isReversed: [Bool]
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// The same app with the properties of every type in the other order.
		var withPropertiesReversed: Draw {
			Draw(
				seed: seed,
				suiteLamp: suiteLamp,
				hallLamp: hallLamp,
				rootHasLamp: rootHasLamp,
				viewReadsOnlyIfAvailable: viewReadsOnlyIfAvailable,
				pictureReadsOnlyIfAvailable: pictureReadsOnlyIfAvailable,
				viewHolder: viewHolder,
				pictureHolder: pictureHolder,
				isHallBuiltAtOnce: isHallBuiltAtOnce,
				isSuiteBuilderSendable: isSuiteBuilderSendable,
				between: between,
				isReversed: isReversed.map { !$0 },
				integration: integration,
			)
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let hallLamp = random.element(of: [Source.built, .built, .built, .forwarded, .none])
		// The fault’s own shape has a `Sendable` holder at both places, a `View` that reads `lamp` only if available and a
		// `Picture` that reads none, so each of these is drawn in most graphs.
		func holder() -> Holder {
			random.element(of: random.percentChance(65) ? [.sendableLazy, .sendableInstantiator] : [.lazy, .instantiator])
		}
		return Draw(
			seed: seed,
			suiteLamp: random.element(of: [.forwarded, .forwarded, .forwarded, .built]),
			hallLamp: hallLamp,
			rootHasLamp: random.percentChance(50),
			viewReadsOnlyIfAvailable: random.percentChance(75),
			pictureReadsOnlyIfAvailable: random.percentChance(35) ? random.percentChance(65) : nil,
			viewHolder: holder(),
			pictureHolder: holder(),
			isHallBuiltAtOnce: random.percentChance(70) && hallLamp != .forwarded,
			isSuiteBuilderSendable: random.percentChance(50),
			between: random.element(of: Between.allCases),
			isReversed: (0..<5).map { _ in random.percentChance(50) },
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "fill inside fill seed \(draw.seed)",
			modules: modules(of: draw),
			integration: draw.integration,
			probePaths: probePaths(of: draw),
		)
	}

	/// The modules of `draw`, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = "N\(draw.seed)_"
		let library = "@Instantiable(generateDependencyTree: true)"
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		func lamp(from source: Source) -> [Member] {
			switch source {
			case .forwarded: [Member(attribute: "@Forwarded", label: "lamp", type: "\(prefix)Lamp")]
			case .built: [instantiated("lamp", "\(prefix)Lamp")]
			case .none: []
			}
		}
		func readLamp(onlyIfAvailable: Bool) -> Member {
			onlyIfAvailable
				? Member(attribute: "@Received(onlyIfAvailable: true)", label: "lamp", type: "\(prefix)Lamp?")
				: Member(attribute: "@Received", label: "lamp", type: "\(prefix)Lamp")
		}
		func place(_ label: String, of type: String, filledBy fill: String, in holder: Holder) -> Member {
			holder.isLazy
				? instantiated(label, "\(holder.rawValue)<any \(prefix)\(type)>")
				: Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)\(fill)\")", label: label, type: "\(holder.rawValue)<(), any \(prefix)\(type)>")
		}
		func declaration(of type: String, macro: String = "@Instantiable", conformance: String? = nil, isReversed: Bool = false, _ members: [Member] = []) -> String {
			let ordered = isReversed ? members.reversed() : members
			return """
			\(macro)
			public final class \(prefix)\(type): Instantiable\(conformance.map { ", \(prefix)\($0)" } ?? ""), @unchecked Sendable {
			    public init(\(ordered.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(ordered.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(ordered.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func fulfilling(_ type: String) -> String {
			"@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\(type)).self])"
		}
		let suiteBuilder = instantiated("suiteBuilder", "\(draw.isSuiteBuilderSendable ? "Sendable" : "")Instantiator<\(prefix)Suite>")
		let door = declaration(of: "Door", macro: library, [suiteBuilder])
		let core = [
			["Viewing", "Hanging"].map { "public protocol \(prefix)\($0): AnyObject, Sendable {}\n" }.joined(),
			declaration(of: "Lamp"),
			declaration(of: "Suite", macro: library, isReversed: draw.isReversed[0], lamp(from: draw.suiteLamp) + [place("view", of: "Viewing", filledBy: "View", in: draw.viewHolder)]),
			declaration(of: "Hall", macro: library, isReversed: draw.isReversed[1], lamp(from: draw.hallLamp) + [place("picture", of: "Hanging", filledBy: "Picture", in: draw.pictureHolder)]),
		] + (draw.between == .libraryType ? [door] : [])
		let app = [
			declaration(
				of: "Picture",
				macro: fulfilling("Hanging"),
				conformance: "Hanging",
				isReversed: draw.isReversed[2],
				[draw.between == .nothing ? suiteBuilder : instantiated("door", "\(prefix)Door")] + (draw.pictureReadsOnlyIfAvailable.map { [readLamp(onlyIfAvailable: $0)] } ?? []),
			),
			declaration(
				of: "View",
				macro: fulfilling("Viewing"),
				conformance: "Viewing",
				isReversed: draw.isReversed[3],
				[
					readLamp(onlyIfAvailable: draw.viewReadsOnlyIfAvailable),
					draw.isHallBuiltAtOnce ? instantiated("hall", "\(prefix)Hall") : instantiated("hallBuilder", "SendableInstantiator<\(prefix)Hall>"),
				],
			),
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", isReversed: draw.isReversed[4], (draw.rootHasLamp ? lamp(from: .built) : []) + [suiteBuilder]),
		]
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			let imports = (dependencies + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "\(name.lowercased())package", swiftFileContentByFilePath: ["\(name).swift": ([imports] + content).joined(separator: "\n")], dependencies: dependencies)
		}
		return [module("Core", core, dependencies: [])]
			+ (draw.between == .libraryTypeOfThirdModule ? [module("Doors", [door], dependencies: ["Core"])] : [])
			+ [module("App", app, dependencies: draw.between == .libraryTypeOfThirdModule ? ["Core", "Doors"] : ["Core"])]
	}

	/// The probes of `draw`’s graph: one for each type that reads `lamp`, on the way to the second `Suite`’s `View`.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = "N\(draw.seed)_"
		let lampOfSuite: (Int) -> String = { draw.suiteLamp == .forwarded ? "lampOfSuite\($0)" : "suite\($0).lamp" }
		func opening(suite: Int, from builder: String) -> [String] {
			(draw.suiteLamp == .forwarded ? ["let lampOfSuite\(suite) = \(prefix)Lamp()"] : [])
				+ [
					"let suite\(suite) = \(builder).instantiate(\(draw.suiteLamp == .forwarded ? "lampOfSuite\(suite)" : ""))",
					"let view\(suite) = suite\(suite).view.\(draw.viewHolder.read) as! \(prefix)View",
				]
		}
		let isHallForwardedLamp = draw.hallLamp == .forwarded
		let statements = ["let root = \(prefix)Root()"]
			+ opening(suite: 1, from: "root.suiteBuilder")
			+ (isHallForwardedLamp ? ["let lampOfHall = \(prefix)Lamp()"] : [])
			+ [
				"let hall = view1.\(draw.isHallBuiltAtOnce ? "hall" : "hallBuilder.instantiate(\(isHallForwardedLamp ? "lampOfHall" : ""))")",
				"let picture = hall.picture.\(draw.pictureHolder.read) as! \(prefix)Picture",
			]
			+ opening(suite: 2, from: "picture.\(draw.between == .nothing ? "" : "door.")suiteBuilder")
		let lampOfHall = switch draw.hallLamp {
		case .forwarded: "lampOfHall"
		case .built: "hall.lamp"
		case .none: lampOfSuite(1)
		}
		func probe(_ name: String, _ read: String, nearest: String) -> GraphFuzzerTemplateDraw.ProbePath {
			.init(
				name: name,
				expression: "{ () -> String in \(statements.joined(separator: "; ")); return \(read) === \(nearest) ? \"the nearest lamp\" : \"another lamp\" }()",
				expected: "the nearest lamp",
			)
		}
		return [probe("the first view", "view1.lamp", nearest: lampOfSuite(1))]
			+ (draw.pictureReadsOnlyIfAvailable == nil ? [] : [probe("the picture", "picture.lamp", nearest: lampOfHall)])
			+ [probe("the second view", "view2.lamp", nearest: lampOfSuite(2))]
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
