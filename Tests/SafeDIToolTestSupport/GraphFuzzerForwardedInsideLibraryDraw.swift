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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type that is handed a value inside another library
/// type, over a place that the app fills. The app’s module knows of the value only what the outer library type’s file says,
/// so a file that leaves it out gives the app’s type an older value.
///
/// `Houses` declares the seam `Kid`, which has a `lamp` and builds `House`, whose place `den` or `denBuilder` stands open, and
/// up to two seams around it: `Manor`, which holds the builder of `Kid`, and `Estate`, which builds `Manor`. Either stands in
/// the module of the type it holds or in a library of its own (`Manors`, `Estates`). The place is filled by the app’s `Picture`, or by the seam `Room` of `Rooms`, which leaves a builder of the app’s `View` open, and `View`
/// builds `Picture` or the seam `Hall` of `Halls`, whose place `Picture` fills. `Picture` receives `lamp`, and `Root` builds
/// a `lamp` of its own. Every type’s name starts with `K<seed>_`, so that the comparator compiles many seeds’ graphs into one
/// batch.
///
/// What each probe reads: whose `lamp` the `Picture` beneath a `Kid` holds. It is the nearest one above it: the one that the
/// call of `Kid`’s builder hands over, the one that `Kid` builds, or, where `Kid` receives it, the root’s. With `hasNeighbor`
/// a second probe reads the `Picture` beneath a `House` that stands beside `Kid`, which gets the root’s.
///
/// The axes of the shape matrix the draw draws:
/// - How `Kid` gets its `lamp`: drawn (`Source`).
/// - How many seams stand around `Kid`: drawn (`depth`), none, one or two.
/// - Whether each of them stands in a library of its own: drawn.
/// - The place: drawn (`Place`), a value or a builder, `Sendable` or not.
/// - What fills it: drawn (`Landing`).
/// - Who fills it with `Room`: drawn, the app, or the library of the outermost seam, which then leaves only `Room`’s place open.
/// - `Kid`’s builder: drawn, `Instantiator` or `SendableInstantiator`.
/// - How `Picture` reads the value: drawn, required or only if available.
/// - Whether `Manor` receives `lamp` itself: drawn.
/// - Whether a `House` stands beside `Kid` in `Manor`: drawn.
/// - Declaration order and integration: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A mock: `GraphFuzzerMockLoopEntryDraw` draws which types of a mock get a value.
/// - An actor, and a `lamp` that isn’t `Sendable`: Swift refuses the value in a `@Sendable` function, and no value is read.
/// - One module: nothing stands between the declaration of a value and its reader there.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerForwardedInsideLibraryDraw {
	/// "Forwards" in ASCII.
	static let randomSeedMask: UInt64 = 0x466F727761726473

	/// How `Kid` gets its `lamp`.
	enum Source: CaseIterable, Equatable {
		case forwarded
		case instantiated
		case received
	}

	/// The library’s place.
	enum Place: CaseIterable, Equatable {
		case value
		case builder
		case sendableBuilder
	}

	/// What fills the library’s place, down to the `Picture`.
	enum Landing: CaseIterable, Equatable {
		case picture
		case roomOfAnotherLibrary
		case roomThenHall
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let source: Source
		let depth: Int
		let manorStandsApart: Bool
		let estateStandsApart: Bool
		let place: Place
		let landing: Landing
		/// Whether the library of the outermost seam sees `Room`, and so fills the place with it.
		let outermostLibrarySeesRoom: Bool
		let kidBuilderIsSendable: Bool
		let readIsOnlyIfAvailable: Bool
		let manorReceivesLamp: Bool
		let hasNeighbor: Bool
		let declaresLampFirst: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// Whether SafeDI refuses the app, since a `@Sendable` function doesn’t capture a `lamp` declared outside it. It is the
		/// function that builds the place, where `Kid` instantiates its `lamp`, or the one that builds a `View`, where a library
		/// fills the place with `Room` and so leaves only that builder open.
		var sendableFunctionHidesLamp: Bool {
			switch source {
			case .forwarded: outermostLibrarySeesRoom && !losesForwardedLamp
			case .instantiated: outermostLibrarySeesRoom || place == .sendableBuilder
			case .received: false
			}
		}

		/// A known issue: whether the `Picture` beneath `Kid` holds the root’s `lamp`, silently. The library `Estates` fills the
		/// place of a `Kid` that another library calls, and neither library’s file says that the call forwards a nearer `lamp`.
		var losesForwardedLamp: Bool {
			source == .forwarded && place == .sendableBuilder && outermostLibrarySeesRoom && estateStandsApart
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let depth = random.element(of: [0, 1, 2, 2])
		let landing = random.element(of: Landing.allCases)
		let manorStandsApart = random.percentChance(50) && depth > 0
		let estateStandsApart = random.percentChance(70) && depth > 1
		return Draw(
			seed: seed,
			source: random.element(of: [.forwarded, .forwarded, .instantiated, .received]),
			depth: depth,
			manorStandsApart: manorStandsApart,
			estateStandsApart: estateStandsApart,
			place: random.element(of: [.value, .builder, .sendableBuilder, .sendableBuilder]),
			landing: landing,
			outermostLibrarySeesRoom: random.percentChance(80) && landing != .picture && (manorStandsApart || estateStandsApart),
			kidBuilderIsSendable: random.percentChance(40),
			readIsOnlyIfAvailable: random.percentChance(40),
			// Only `Manor` can receive a `lamp` or hold a `House`.
			manorReceivesLamp: random.percentChance(50) && depth > 0,
			hasNeighbor: random.percentChance(40) && depth > 0,
			declaresLampFirst: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "forwarded inside library seed \(draw.seed)",
			modules: modules(of: draw),
			integration: draw.integration,
			probePaths: probePaths(of: draw),
		)
	}

	/// The modules of `draw`, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = "K\(draw.seed)_"
		let library = "@Instantiable(generateDependencyTree: true)"
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		func filled(_ label: String, by type: String, _ builder: String, of existential: String) -> Member {
			Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)\(type)\")", label: label, type: "\(builder)<(), any \(prefix)\(existential)>")
		}
		func declaration(of type: String, macro: String = "@Instantiable", conformance: String? = nil, _ members: [Member] = []) -> String {
			let ordered = draw.declaresLampFirst ? members : members.reversed()
			return """
			\(macro)
			public final class \(prefix)\(type): Instantiable\(conformance.map { ", \(prefix)\($0)" } ?? ""), @unchecked Sendable {
			    public init(\(ordered.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(ordered.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(ordered.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func fulfilling(_ existential: String, isLibraryType: Bool = false) -> String {
			"@Instantiable(\(isLibraryType ? "generateDependencyTree: true, " : "")fulfillingAdditionalTypes: [(any \(prefix)\(existential)).self])"
		}
		let receivedLamp = Member(attribute: "@Received", label: "lamp", type: "\(prefix)Lamp")
		let place = switch draw.place {
		case .value: instantiated("den", "any \(prefix)Resting")
		case .builder: filled("denBuilder", by: draw.landing == .picture ? "Picture" : "Room", "ErasedInstantiator", of: "Resting")
		case .sendableBuilder: filled("denBuilder", by: draw.landing == .picture ? "Picture" : "Room", "SendableErasedInstantiator", of: "Resting")
		}
		let kidLamp = switch draw.source {
		case .forwarded: Member(attribute: "@Forwarded", label: "lamp", type: "\(prefix)Lamp")
		case .instantiated: instantiated("lamp", "\(prefix)Lamp")
		case .received: receivedLamp
		}
		let kidBuilder = instantiated("kidBuilder", "\(draw.kidBuilderIsSendable ? "SendableInstantiator" : "Instantiator")<\(prefix)Kid>")
		let houses = [
			declaration(of: "House", [place]),
			declaration(of: "Kid", macro: library, [kidLamp, instantiated("house", "\(prefix)House")]),
		]
		let manor = declaration(of: "Manor", macro: library, (draw.manorReceivesLamp ? [receivedLamp] : []) + [kidBuilder] + (draw.hasNeighbor ? [instantiated("house", "\(prefix)House")] : []))
		let estate = declaration(of: "Estate", macro: library, [instantiated("manor", "\(prefix)Manor")])
		let held = switch draw.depth {
		case 0: kidBuilder
		case 1: instantiated("manor", "\(prefix)Manor")
		default: instantiated("estate", "\(prefix)Estate")
		}
		let pictureExistential = switch draw.landing {
		case .picture: "Resting"
		case .roomOfAnotherLibrary, .roomThenHall: "Hanging"
		}
		var app = [
			declaration(of: "Picture", macro: fulfilling(pictureExistential), conformance: pictureExistential, [
				draw.readIsOnlyIfAvailable
					? Member(attribute: "@Received(onlyIfAvailable: true)", label: "lamp", type: "\(prefix)Lamp?")
					: receivedLamp,
			]),
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", [instantiated("lamp", "\(prefix)Lamp"), held]),
		]
		switch draw.landing {
		case .picture: break
		case .roomOfAnotherLibrary:
			app.append(declaration(of: "View", macro: fulfilling("Viewing"), conformance: "Viewing", [instantiated("picture", "\(prefix)Picture")]))
		case .roomThenHall:
			app.append(declaration(of: "View", macro: fulfilling("Viewing"), conformance: "Viewing", [instantiated("hall", "\(prefix)Hall")]))
		}
		let plans = ["Resting", "Viewing", "Hanging"].map { "public protocol \(prefix)\($0): AnyObject, Sendable {}\n" } + [declaration(of: "Lamp")]
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			let imports = (dependencies + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "\(name.lowercased())package", swiftFileContentByFilePath: ["\(name).swift": ([imports] + content).joined(separator: "\n")], dependencies: dependencies)
		}
		let manorModule = draw.manorStandsApart ? "Manors" : "Houses"
		let estateModule = draw.estateStandsApart ? "Estates" : manorModule
		func around(in name: String) -> [String] {
			(draw.depth > 0 && manorModule == name ? [manor] : []) + (draw.depth > 1 && estateModule == name ? [estate] : [])
		}
		// `Estates` imports `Manors`, so it lists each module that `Manors` does, also where it declares nothing itself.
		func rooms(for name: String) -> [String] {
			draw.outermostLibrarySeesRoom && ["Estates", draw.depth > 1 ? estateModule : manorModule].contains(name) ? ["Rooms"] : []
		}
		return [
			module("Plans", plans, dependencies: []),
			module("Houses", houses + around(in: "Houses"), dependencies: ["Plans"]),
			// With `Room` there, the app’s `Picture` would be the second type that fulfills `Resting`.
			module("Rooms", draw.landing == .picture ? [] : [declaration(of: "Room", macro: fulfilling("Resting", isLibraryType: true), conformance: "Resting", [filled("viewBuilder", by: "View", "SendableErasedInstantiator", of: "Viewing")])], dependencies: ["Plans"]),
			module("Manors", around(in: "Manors"), dependencies: ["Houses", "Plans"] + rooms(for: "Manors")),
			module("Estates", around(in: "Estates"), dependencies: ["Houses", "Manors", "Plans"] + rooms(for: "Estates")),
			module("Halls", [declaration(of: "Hall", macro: library, [filled("wallBuilder", by: "Picture", "ErasedInstantiator", of: "Hanging")])], dependencies: ["Plans"]),
			module("App", app, dependencies: ["Estates", "Halls", "Houses", "Manors", "Plans", "Rooms"]),
		]
	}

	/// The probes of `draw`’s graph: the `Picture` beneath a `Kid`, and the one beneath the `House` beside it.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = "K\(draw.seed)_"
		let den = switch draw.place {
		case .value: "house.den"
		case .builder, .sendableBuilder: "house.denBuilder.instantiate()"
		}
		let view = "((\(den) as! \(prefix)Room).viewBuilder.instantiate() as! \(prefix)View)"
		let picture = switch draw.landing {
		case .picture: "(\(den) as! \(prefix)Picture)"
		case .roomOfAnotherLibrary: "\(view).picture"
		case .roomThenHall: "(\(view).hall.wallBuilder.instantiate() as! \(prefix)Picture)"
		}
		let around = switch draw.depth {
		case 0: "root"
		case 1: "root.manor"
		default: "root.estate.manor"
		}
		let kid = "\(around).kidBuilder.instantiate(\(draw.source == .forwarded ? "\(prefix)Lamp()" : ""))"
		// An optional chain reads a required and an optional value alike.
		let owner = "let lamp: \(prefix)Lamp? = \(picture).lamp; return lamp == nil ? \"no lamp\" : lamp === kidLamp && lamp !== root.lamp ? \"the lamp of `Kid`\" : lamp === root.lamp ? \"the root’s lamp\" : \"another lamp\""
		let ofKid = GraphFuzzerTemplateDraw.ProbePath(
			name: "the picture beneath `Kid`",
			expression: "{ (root: \(prefix)Root) -> String in let kid = \(kid); let house = kid.house; let kidLamp: \(prefix)Lamp? = kid.lamp; \(owner) }(\(prefix)Root())",
			expected: draw.source == .received ? "the root’s lamp" : "the lamp of `Kid`",
		)
		guard draw.hasNeighbor else { return [ofKid] }
		return [ofKid, GraphFuzzerTemplateDraw.ProbePath(
			name: "the picture beneath the `House` beside `Kid`",
			expression: "{ (root: \(prefix)Root) -> String in let house = \(around).house; let kidLamp: \(prefix)Lamp? = nil; \(owner) }(\(prefix)Root())",
			expected: "the root’s lamp",
		)]
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
