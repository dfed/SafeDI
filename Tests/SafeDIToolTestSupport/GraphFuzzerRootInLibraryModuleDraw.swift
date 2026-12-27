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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of an app's root, `Demo`, in the module of a library's own types,
/// beside `Town`, which the app's module opens from its `Root`.
///
/// `Demo` alone calls the library `Alley`, beneath which a `Stall` holds a required place, so the module's own run makes more
/// than the app's `Root` ever asks for. As the SwiftPM plugin runs the tool, the app's run works `Town`'s initializer out
/// again without `Demo` and must arrive at the one that the module's run wrote.
///
/// Every type's name starts with `D<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// Each probe reads one place by the draw: whether the window beneath `Town` holds a `Pane`, what stands in that one's own
/// window, and whose `Lamp` it reads, from `Root` and, where `Demo` holds a `Town` too, from `Demo`; and the `Duct` beneath
/// `Alley`. `expectations_areWhatOneModuleReads_inTheFloorsSeeds` holds them against the same types in one module.
///
/// The axes of the shape matrix the draw draws:
/// - The form of each step on the way: by value, a builder or a `Sendable` one.
/// - The window of `Pane`: required in each form, or only if available, and then now and then with no type that fills it.
/// - Whether the library's module or the app's declares `Pane`, and whether `House` or `Town` makes the `Lamp` it reads.
/// - Whether `Demo` calls `Alley` itself, through a plain type or beside `Town`, which calls it too; whether it holds a
///   `Town`; and whether the app opens the `Town` through a second library type.
/// - Declaration order: drawn, and the draw's tests turn it round.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A loop: `GraphFuzzerRingOfLibraryTypesDraw` and `GraphFuzzerSeveralWaysRoundDraw` draw them.
/// - A `Demo` that holds a `Town` whose `Pane` or its required window only the app's module declares: nothing in the
///   module's run can fill them, which is an error, or `nil` for the window of `Room`.
/// - A mock: `mock()` takes a library type’s places as parameters, so SafeDI generates no fill for them.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 60 seeds (`SafeDIToolGraphFuzzerRootInLibraryModuleDrawTests`), with its other tests in
/// about 580 s of processor time in a debug build.
enum GraphFuzzerRootInLibraryModuleDraw {
	/// "DemoRoot" in ASCII.
	static let randomSeedMask: UInt64 = 0x44656D6F526F6F74

	/// How a type holds the next.
	enum Form: CaseIterable {
		case value
		case builder
		case sendableBuilder
	}

	/// How `Pane` holds the window that only the app's module can fill.
	enum PaneWindow: Equatable {
		case required(Form)
		case onlyIfAvailable(isFilled: Bool)
	}

	/// Which type makes the `Lamp` that `Pane` reads.
	enum LampMaker: CaseIterable {
		case house
		case town
	}

	/// How `Demo` comes to `Alley`.
	enum AlleyCaller: CaseIterable {
		case demo
		case plainType
		case demoAndTown
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let houseForm: Form
		let shedForm: Form
		let ventForm: Form
		let streetForm: Form
		let paneWindow: PaneWindow
		let paneIsInApp: Bool
		let lampMaker: LampMaker?
		let alleyCaller: AlleyCaller
		let demoHoldsTown: Bool
		let appOpensTownThroughMall: Bool
		var propertiesAreReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"D\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let paneWindow: PaneWindow = random.percentChance(60) ? .required(random.element(of: [.value, .value, .builder, .sendableBuilder])) : .onlyIfAvailable(isFilled: random.percentChance(65))
		let paneIsInApp = random.percentChance(25)
		let paneIsMadeInLibrary = switch paneWindow {
		case .required: false
		case .onlyIfAvailable: !paneIsInApp
		}
		return Draw(
			seed: seed,
			houseForm: random.element(of: Form.allCases),
			shedForm: random.element(of: [.builder, .builder, .sendableBuilder]),
			ventForm: random.element(of: Form.allCases),
			streetForm: random.element(of: Form.allCases),
			paneWindow: paneWindow,
			paneIsInApp: paneIsInApp,
			lampMaker: random.percentChance(40) ? random.element(of: LampMaker.allCases) : nil,
			alleyCaller: random.element(of: AlleyCaller.allCases),
			demoHoldsTown: paneIsMadeInLibrary && random.percentChance(60),
			appOpensTownThroughMall: random.percentChance(40),
			propertiesAreReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle, or, for `inOneModule`, of the same types in one module without library
	/// types.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, inOneModule: Bool = false) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "app root in a library's module seed \(draw.seed)\(inOneModule ? " in one module" : "")",
			modules: inOneModule ? [GraphFuzzerDrawnType.module("App", declarations(of: draw, inOneModule: true).flatMap(\.declarations))] : modules(of: draw),
			integration: draw.integration,
			probePaths: probePaths(of: draw, inOneModule: inOneModule),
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

	/// The probes of `draw`'s graph. In one module `Demo` finds the type that fills the pane's window too.
	static func probePaths(of draw: Draw, inOneModule: Bool) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		func read(_ name: String, _ townPath: String, windowIsFilled: Bool) -> [GraphFuzzerTemplateDraw.ProbePath] {
			let house = "let town = \(townPath); let house = town\(draw.streetForm.step(to: "street")).block\(draw.houseForm.step(to: "house")) as! \(prefix)House; let window = (house.den as! \(prefix)Room).window1; guard let pane = window as? \(prefix)Pane1 else { return \"nil\" }; "
			let paneWindow = switch draw.paneWindow {
			case let .required(form): "pane\(form.step(to: "window2"))"
			case .onlyIfAvailable: "pane.window2"
			}
			let window = GraphFuzzerTemplateDraw.ProbePath(
				name: "\(name) window",
				expression: "{ () -> String in \(house)let window2: (any \(prefix)Window2)? = \(paneWindow); return withExtendedLifetime((town, house)) { window2 is \(prefix)Pane2 ? \"a pane\" : \"nil\" } }()",
				expected: windowIsFilled ? "a pane" : "nil",
			)
			let holder: String? = switch draw.lampMaker {
			case nil: nil
			case .house: "house"
			case .town: "town"
			}
			let lamp = holder.map { holder in
				[GraphFuzzerTemplateDraw.ProbePath(
					name: "\(name) lamp",
					expression: "{ () -> String in \(house)return withExtendedLifetime((town, house)) { pane.lamp === \(holder).lamp ? \"lamp of \(holder)\" : \"another lamp\" } }()",
					expected: "lamp of \(holder)",
				)]
			} ?? []
			return [window] + lamp
		}
		let appFillsWindow = draw.paneWindow != .onlyIfAvailable(isFilled: false)
		let duct = GraphFuzzerTemplateDraw.ProbePath(
			name: "duct",
			expression: "\"\\(type(of: ((\(prefix)Demo()\(draw.alleyCaller == .plainType ? ".path" : "").alley.yard\(draw.shedForm.step(to: "shed")) as! \(prefix)Shed).nook as! \(prefix)Stall)\(draw.ventForm.step(to: "vent"))))\"",
			expected: "\(prefix)Duct",
		)
		return read("root", "\(prefix)Root()\(draw.appOpensTownThroughMall ? ".mall" : "").town", windowIsFilled: appFillsWindow)
			+ (draw.demoHoldsTown ? read("demo", "\(prefix)Demo().town", windowIsFilled: inOneModule && appFillsWindow) : [])
			+ [duct]
	}

	// MARK: Private

	/// The modules of `draw` with their declarations, or, for `inOneModule`, the same without library types.
	private static func declarations(of draw: Draw, inOneModule: Bool) -> [(name: String, declarations: [String])] {
		let prefix = draw.typePrefix
		let library = inOneModule ? GraphFuzzerDrawnType.Role.plain : .library
		func type(_ name: String, _ role: GraphFuzzerDrawnType.Role = .plain, fulfilling fulfilled: String? = nil, _ properties: [GraphFuzzerDrawnType.Property] = []) -> String {
			GraphFuzzerDrawnType(name: "\(prefix)\(name)", role: role, fulfilled: fulfilled.map { "\(prefix)\($0)" }, properties: draw.propertiesAreReversed ? properties.reversed() : properties).source
		}
		func value(_ label: String, _ type: String) -> GraphFuzzerDrawnType.Property {
			.instantiated(label, "\(prefix)\(type)")
		}
		let lamp = [value("lamp", "Lamp")]
		let paneWindow: GraphFuzzerDrawnType.Property = switch draw.paneWindow {
		case let .required(form): form.property("window2", "\(prefix)Window2", isProtocol: true)
		case .onlyIfAvailable: .instantiatedOnlyIfAvailable("window2", "(any \(prefix)Window2)?")
		}
		let pane = [type("Pane1", fulfilling: "Window1", [paneWindow] + (draw.lampMaker == nil ? [] : [.received("lamp", "\(prefix)Lamp")]))]
		let plans = ["Window1", "Window2", "Home", "Den", "Vent", "Shelter", "Nook"].map { "public protocol \(prefix)\($0): Sendable {}" } + [
			type("Lamp"),
			type("Block", library, [draw.houseForm.property("house", "\(prefix)Home", isProtocol: true)]),
			type("Yard", library, [draw.shedForm.property("shed", "\(prefix)Shelter", isProtocol: true)]),
		]
		let houses = [
			type("House", library, fulfilling: "Home", (draw.lampMaker == .house ? lamp : []) + [.instantiated("den", "any \(prefix)Den")]),
			type("Shed", library, fulfilling: "Shelter", [.instantiated("nook", "any \(prefix)Nook")]),
		]
		let rooms = [
			type("Room", library, fulfilling: "Den", [.instantiatedOnlyIfAvailable("window1", "(any \(prefix)Window1)?")]),
			type("Stall", library, fulfilling: "Nook", [draw.ventForm.property("vent", "\(prefix)Vent", isProtocol: true)]),
		]
		let town = type("Town", library, [draw.streetForm.property("street", "\(prefix)Street", isProtocol: false)] + (draw.lampMaker == .town ? lamp : []) + (draw.alleyCaller == .demoAndTown ? [value("alley", "Alley")] : []))
		let demo = type("Demo", .root, [draw.alleyCaller == .plainType ? value("path", "Path") : value("alley", "Alley")] + (draw.demoHoldsTown ? [value("town", "Town")] : []))
		let towns = (draw.paneIsInApp ? [] : pane) + [type("Duct", fulfilling: "Vent"), town]
			+ (draw.appOpensTownThroughMall ? [type("Mall", library, [value("town", "Town")])] : [])
			+ (draw.alleyCaller == .plainType ? [type("Path", .plain, [value("alley", "Alley")])] : []) + [demo]
		let app = (draw.paneIsInApp ? pane : []) + (draw.paneWindow == .onlyIfAvailable(isFilled: false) ? ["public final class \(prefix)Pane2: \(prefix)Window2, Sendable {}\n"] : [type("Pane2", fulfilling: "Window2")])
			+ [type("Root", .root, [draw.appOpensTownThroughMall ? value("mall", "Mall") : value("town", "Town")])]
		return [
			("Plans", plans),
			("Houses", houses),
			("Rooms", rooms),
			("Alleys", [type("Alley", library, [value("yard", "Yard")])]),
			("Streets", [type("Street", library, [value("block", "Block")])]),
			("Towns", towns),
			("App", app),
		]
	}
}

extension GraphFuzzerRootInLibraryModuleDraw.Form {
	/// The property that holds `type`, labelled `label` and what the form adds to it.
	fileprivate func property(_ label: String, _ type: String, isProtocol: Bool) -> GraphFuzzerDrawnType.Property {
		let builder: String? = switch self {
		case .value: nil
		case .builder: isProtocol ? "ErasedInstantiator" : "Instantiator"
		case .sendableBuilder: isProtocol ? "SendableErasedInstantiator" : "SendableInstantiator"
		}
		guard let builder else { return .instantiated(label, isProtocol ? "any \(type)" : type) }
		return isProtocol
			? GraphFuzzerDrawnType.Property(attribute: "@Instantiated(fulfilledByType: \"\(type)\")", label: "\(label)Builder", type: "\(builder)<(), any \(type)>")
			: .instantiated("\(label)Builder", "\(builder)<\(type)>")
	}

	/// What follows a holder's expression to reach `label`.
	fileprivate func step(to label: String) -> String {
		switch self {
		case .value: ".\(label)"
		case .builder, .sendableBuilder: ".\(label)Builder.instantiate()"
		}
	}
}
