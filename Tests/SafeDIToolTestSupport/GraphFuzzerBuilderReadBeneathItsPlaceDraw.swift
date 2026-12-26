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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a type beneath a library type’s place that reads the builder which
/// built the library type.
///
/// `House`, a library type of `Home`, holds `doorBuilder`, a builder of `Core`’s library type `Door`. A `Passage` fills
/// `Door`’s place `hall`, and the reader receives `doorBuilder`: the `Passage` itself, the `Attic` it builds, or the `Pane`
/// that the app puts in the `Passage`’s own place `window`. The reader opens a `Door` with it, whose reader opens the next.
/// Every type’s name starts with `S<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// A probe goes three rounds, and names the instance whose `Lamp` the last round’s reader reads, or says that the reader was
/// handed no builder. `expectations_areWhatOneModuleReads_inTheFloorsSeeds` holds these expectations against the same types
/// in one module.
///
/// The axes of the shape matrix the draw draws:
/// - Which type reads the builder (`Reader`), and whether required or only if available.
/// - The builder’s form: an `Instantiator` or a `SendableInstantiator`.
/// - Which module fills `hall`: `House`’s own, or the app.
/// - Whether the type that owns the place which the app fills receives the builder too, so that its library knows the label.
/// - Who declares the `Lamp`, and how the reader reads it.
/// - Whether `Root` holds a `doorBuilder` too, a farther one.
/// - Whether a library stands between `Root` and `House`.
/// - Declaration order: every type’s properties as listed or reversed.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A lazy `Door`: SafeDI refuses a loop that only lazy values close.
/// - Spellings of the builder’s type: the libraries hand it on under the label and the type that they declare themselves.
/// - A mock: `mock()` takes a library type’s places as parameters, so SafeDI generates no fill for them.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 60 seeds (`SafeDIToolGraphFuzzerBuilderReadBeneathItsPlaceDrawTests`), with its other tests
/// about 115 s of processor time in a debug build, most of it in the test that compares the two property orders of 150 seeds.
enum GraphFuzzerBuilderReadBeneathItsPlaceDraw {
	/// "BuiltBy_" in ASCII.
	static let randomSeedMask: UInt64 = 0x4275696C7442795F

	/// The type that receives `doorBuilder`.
	enum Reader: CaseIterable {
		/// Fills `Door`’s place.
		case passage
		/// Is built by what fills `Door`’s place.
		case attic
		/// Fills a place of what fills `Door`’s place.
		case pane
	}

	/// Who declares the `Lamp`.
	enum LampOwner: CaseIterable {
		case nobody
		case root
		case house
		case door
		case passage
	}

	/// How the reader receives a label.
	enum Read: CaseIterable {
		case required
		case onlyIfAvailable
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let reader: Reader
		let builderRead: Read
		let builderForm: GraphFuzzerDrawnType.Opening
		let appFillsHall: Bool
		/// Whether `Door`, where the app fills `hall`, and the `Passage`, where the reader fills its `window`, receive the
		/// builder too, and how.
		let ownerRead: Read?
		let lampOwner: LampOwner
		let lampRead: Read
		let rootHoldsBuilder: Bool
		let hasLibraryBetween: Bool
		var propertiesAreReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// Whether the reader receives a `Lamp`: where nobody declares one, or the `Passage` does and is the reader, it can’t.
		var readerReceivesLamp: Bool {
			switch lampOwner {
			case .nobody: false
			case .root, .house, .door: true
			case .passage: reader != .passage
			}
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let lampOwner = random.element(of: LampOwner.allCases)
		let lampRead = random.element(of: Read.allCases)
		// Where the library doesn’t know the label, SafeDI can only refuse the app, so few graphs are of that kind.
		let ownerRead = random.percentChance(85) ? random.element(of: Read.allCases) : nil
		return Draw(
			seed: seed,
			reader: random.element(of: Reader.allCases),
			builderRead: random.element(of: Read.allCases),
			builderForm: random.percentChance(70) ? .builder : .sendableBuilder,
			appFillsHall: random.percentChance(40),
			ownerRead: ownerRead,
			lampOwner: lampOwner,
			lampRead: lampRead,
			// Beneath `Root`’s own `Door` nobody declares a `Lamp` that `House` declares, so a required read would fail.
			rootHoldsBuilder: random.percentChance(25) && !(lampOwner == .house && lampRead == .required),
			hasLibraryBetween: random.percentChance(33),
			propertiesAreReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template’s oracle, or, for `inOneModule`, of the same types in one module without library
	/// types.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, inOneModule: Bool = false) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "builder read beneath its place seed \(draw.seed)\(inOneModule ? " in one module" : "")",
			modules: inOneModule ? [GraphFuzzerDrawnType.module("App", declarations(of: draw, inOneModule: true).flatMap(\.declarations))] : modules(of: draw),
			integration: draw.integration,
			probePaths: probePaths(of: draw),
		)
	}

	/// The modules of `draw`, each after those it depends on, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		var earlier = [String]()
		return declarations(of: draw, inOneModule: false).map { name, declarations in
			defer { earlier.append(name) }
			return GraphFuzzerDrawnType.module(name, declarations, dependencies: earlier)
		}
	}

	/// The probes of `draw`’s graph: what the reader of each of the first four rounds reads.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let form = draw.builderForm == .sendableBuilder ? "SendableInstantiator" : "Instantiator"
		let reader = "(door.hall as! \(prefix)Passage)" + { () -> String in
			switch draw.reader {
			case .passage: ""
			case .attic: ".attic"
			case .pane: ".window"
			}
		}() + (draw.reader == .pane ? " as! \(prefix)Pane" : "")
		let owner = switch draw.lampOwner {
		case .nobody: ""
		case .root: "root"
		case .house: "house"
		case .door: "door"
		case .passage: "(door.hall as! \(prefix)Passage)"
		}
		let reads = draw.readerReceivesLamp
			? "let lamp: \(prefix)Lamp? = (\(reader)).lamp; return lamp === \(owner).lamp ? \"the \(draw.lampOwner)’s lamp\" : lamp == nil ? \"no lamp\" : \"another lamp\""
			: "return \"a reader\""
		return ["first", "second", "third", "fourth"].enumerated().map { roundsBefore, round in
			GraphFuzzerTemplateDraw.ProbePath(
				name: "\(round) round’s reader",
				expression: "{ () -> String in let root = \(prefix)Root(); let house = \(draw.hasLibraryBetween ? "root.town.house" : "root.house"); var door = house.doorBuilder.instantiate(); for _ in 0..<\(roundsBefore) { let next: \(form)<\(prefix)Door>? = (\(reader)).doorBuilder; guard let next else { return \"no builder\" }; door = next.instantiate() }; \(reads) }()",
				expected: draw.readerReceivesLamp ? "the \(draw.lampOwner)’s lamp" : "a reader",
			)
		}
	}

	// MARK: Private

	/// The modules of `draw` with their declarations, or, for `inOneModule`, the same without library types.
	private static func declarations(of draw: Draw, inOneModule: Bool) -> [(name: String, declarations: [String])] {
		let prefix = draw.typePrefix
		let library = inOneModule ? GraphFuzzerDrawnType.Role.plain : .library
		func type(_ name: String, _ role: GraphFuzzerDrawnType.Role = .plain, fulfilling fulfilled: String? = nil, declaresLamp: Bool = false, _ properties: [GraphFuzzerDrawnType.Property] = []) -> String {
			let properties = (declaresLamp ? [.instantiated("lamp", "\(prefix)Lamp")] : []) + properties
			return GraphFuzzerDrawnType(name: "\(prefix)\(name)", role: role, fulfilled: fulfilled.map { "\(prefix)\($0)" }, properties: draw.propertiesAreReversed ? properties.reversed() : properties).source
		}
		let doorBuilder = draw.builderForm.property("door", "\(prefix)Door")
		func received(_ label: String, _ type: String, _ read: Read) -> GraphFuzzerDrawnType.Property {
			switch read {
			case .required: .received(label, type)
			case .onlyIfAvailable: .receivedOnlyIfAvailable(label, "\(type)?")
			}
		}
		func ownerReads(isOwner: Bool) -> [GraphFuzzerDrawnType.Property] {
			guard isOwner, let read = draw.ownerRead else { return [] }
			return [received(doorBuilder.label, doorBuilder.type, read)]
		}
		func reads(_ type: Reader) -> [GraphFuzzerDrawnType.Property] {
			guard type == draw.reader else { return [] }
			return (draw.readerReceivesLamp ? [received("lamp", "\(prefix)Lamp", draw.lampRead)] : [])
				+ [received(doorBuilder.label, doorBuilder.type, draw.builderRead)]
		}
		let beneathPassage: [GraphFuzzerDrawnType.Property] = switch draw.reader {
		case .passage: []
		case .attic: [.instantiated("attic", "\(prefix)Attic")]
		case .pane: [.instantiated("window", "any \(prefix)Window")]
		}
		let passage = (draw.reader == .attic ? [type("Attic", .plain, reads(.attic))] : [])
			+ [type("Passage", fulfilling: "Hall", declaresLamp: draw.lampOwner == .passage, reads(.passage) + ownerReads(isOwner: draw.reader == .pane) + beneathPassage)]
		let core = ["public protocol \(prefix)Hall: AnyObject, Sendable {}\n", type("Lamp"), type("Door", library, declaresLamp: draw.lampOwner == .door, ownerReads(isOwner: draw.appFillsHall) + [.instantiated("hall", "any \(prefix)Hall")])]
		let home = ["public protocol \(prefix)Window: AnyObject, Sendable {}\n"] + (draw.appFillsHall ? [] : passage)
			+ [type("House", library, declaresLamp: draw.lampOwner == .house, [doorBuilder])]
		let town = draw.hasLibraryBetween ? [type("TownHall", library, [.instantiated("house", "\(prefix)House")])] : []
		let app = (draw.appFillsHall ? passage : [])
			+ (draw.reader == .pane ? [type("Pane", fulfilling: "Window", reads(.pane))] : [])
			+ [type("Root", .root, declaresLamp: draw.lampOwner == .root, (draw.rootHoldsBuilder ? [doorBuilder] : []) + [draw.hasLibraryBetween ? .instantiated("town", "\(prefix)TownHall") : .instantiated("house", "\(prefix)House")])]
		return [("Core", core), ("Home", home), ("Town", town), ("App", app)].filter { !$0.1.isEmpty }
	}
}
