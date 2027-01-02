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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library’s place that is reached both inside and outside a `@Sendable`
/// function and filled by another library, whose type has a place of its own that the app fills: the shape of a fault where SafeDI
/// stopped the app, and of three where its repair handed on a value that only some of the ways make, or stopped apps that built.
///
/// `Kit`’s library type `House` opens two or three rooms, each through a builder, a `Sendable` builder or a lazy value. A room holds the place
/// `light`, or a `Shelf` that holds it, and may make a `Lock` or receive one. `Feature`’s `Lamp` fills `light` and leaves the place
/// `shade` open. It may lead back to the `House`, itself, through a `Hall` that may make a `Lock` too, or through `Dens`’s library
/// type `Den`. `Feature`’s library type `Shop` opens the `House`, or the `Den` where there is one. `App`’s `Shade` fills `shade` and
/// receives the `lock`, only if it’s available where `Root` doesn’t make one. `Root` opens the `Shop`. Every type’s name starts with `D<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// SafeDI may refuse a graph, but never build one that reads another `Lock` or none.
/// What the probe reads: which `Lock` the `Shade` holds on every way of up to two rooms: the nearest one made on the way.
///
/// The axes of the shape matrix the draw draws:
/// - Declaration order: drawn, for the properties of each type.
/// - Wrappers: drawn for each property, and the rooms’ builders are mostly of both kinds.
/// - Which rooms make a `Lock`: drawn, for each room alone.
/// - Whether the way leads back, and through what: drawn.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A required `Lock` that some way lacks: such a graph is rightly refused.
/// - Values taken as `@Forwarded`: their caller hands them on again, so no way loses them.
/// - A mock: `mock()` takes a library type’s places as its own parameters, and hands them nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerPlaceBehindBothBuildersDraw {
	/// "Doors" in ASCII.
	static let randomSeedMask: UInt64 = 0x446F6F7273

	/// How a type holds another one.
	enum Holding: CaseIterable {
		case value
		case builder
		case sendableBuilder
		case lazyValue

		func type(of name: String) -> String {
			switch self {
			case .value: name
			case .builder: "Instantiator<\(name)>"
			case .sendableBuilder: "SendableInstantiator<\(name)>"
			case .lazyValue: "LazilyInstantiated<\(name)>"
			}
		}

		/// What a probe writes after the property to reach the object.
		var access: String {
			switch self {
			case .value: ""
			case .builder, .sendableBuilder: ".instantiate()"
			case .lazyValue: ".instance"
			}
		}
	}

	/// What a type does with the `lock`.
	enum LockUse {
		case makes
		case receivesIfAvailable
		case receives
		case none
	}

	/// The type that a `Lamp` opens, which leads back to the `House`.
	enum WayBack: CaseIterable {
		case none
		case house
		case hall
		/// A library type of a module of its own, which the `Shop` opens too in place of the `House`.
		case den
	}

	enum Property: Equatable {
		case child(label: String, type: String, holding: Holding)
		/// A place, and the type that fills it.
		case place(label: String, protocolName: String, type: String)
		case lock(LockUse)
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let rooms: [String]
		/// The properties of each type in its declaration order, by the type's name without its prefix.
		let propertiesByType: [String: [Property]]
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"D\(seed)_"
		}

		/// Whether the `House` opens its rooms through builders of both kinds, the shape that SafeDI stopped.
		var opensRoomsThroughBothBuilders: Bool {
			let holdings = (propertiesByType["House"] ?? []).compactMap { property -> Holding? in
				if case let .child(_, _, holding) = property {
					holding
				} else {
					nil
				}
			}
			return holdings.contains(.builder) && holdings.contains(.sendableBuilder)
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let rooms = ["Attic", "Cellar", "Study"].prefix(random.integer(in: 2...3))
		let builders = [Holding.builder, .sendableBuilder]
		let wayBack = random.element(of: WayBack.allCases + [.den])
		let holdsShelf = random.percentChance(40)
		let light = Property.place(label: "light", protocolName: "Light", type: "Lamp")
		var propertiesByType = [String: [Property]]()
		/// The type's properties in a drawn order.
		func declare(_ type: String, _ properties: [Property], _ lockUse: LockUse) {
			var ordered = [Property]()
			for property in properties + (lockUse == .none ? [] : [.lock(lockUse)]) {
				ordered.insert(property, at: random.integer(in: 0...ordered.count))
			}
			propertiesByType[type] = ordered
		}
		for room in rooms {
			let content = holdsShelf ? Property.child(label: "shelf", type: "Shelf", holding: random.element(of: Holding.allCases)) : light
			declare(room, [content], random.element(of: [.makes, .makes, .receivesIfAvailable, .none, .none]))
		}
		if holdsShelf {
			declare("Shelf", [light], .none)
		}
		let holdings = rooms.map { _ in random.element(of: builders + builders + [.lazyValue]) }
		declare("House", zip(rooms, holdings).map { .child(label: $0.lowercased(), type: $0, holding: $1) }, random.element(of: [.none, .none, .none, .makes, .receivesIfAvailable]))
		let shade = Property.place(label: "shade", protocolName: "Shading", type: "Shade")
		let back: [Property] = switch wayBack {
		case .none: []
		case .house: [.child(label: "house", type: "House", holding: random.element(of: builders))]
		case .hall: [.child(label: "hall", type: "Hall", holding: random.element(of: builders))]
		case .den: [.child(label: "den", type: "Den", holding: random.element(of: builders))]
		}
		declare("Lamp", [shade] + back, random.element(of: [.none, .none, .none, .makes]))
		if wayBack == .hall {
			declare("Hall", [.child(label: "house", type: "House", holding: random.element(of: Holding.allCases))], random.element(of: [.none, .makes]))
		}
		if wayBack == .den {
			declare("Den", [.child(label: "house", type: "House", holding: random.element(of: builders))], .none)
		}
		let ofShop = Property.child(label: wayBack == .den ? "den" : "house", type: wayBack == .den ? "Den" : "House", holding: random.element(of: Holding.allCases))
		declare("Shop", [ofShop], random.element(of: [.none, .none, .makes]))
		let rootMakesLock = random.percentChance(50)
		declare("Shade", [], rootMakesLock && random.percentChance(50) ? .receives : .receivesIfAvailable)
		declare("Root", [.child(label: "shop", type: "Shop", holding: .value)], rootMakesLock ? .makes : .none)
		return Draw(
			seed: seed,
			rooms: Array(rooms),
			propertiesByType: propertiesByType,
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "place behind both builders seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: [probePath(of: draw)])
	}

	/// The modules of `draw`: `Kit`, `Feature` above it and `App` above both, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func type(_ name: String, macro: String = "@Instantiable") -> String {
			declaration(of: name, macro: macro, draw: draw)
		}
		func filling(_ protocolName: String) -> String {
			"@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\(protocolName)).self])"
		}
		let seam = "@Instantiable(generateDependencyTree: true)"
		let kit = [
			"import SafeDI\n",
			"public protocol \(prefix)Light: Sendable {}\n",
			type("Lock"),
		] + (draw.propertiesByType["Shelf"] == nil ? [] : [type("Shelf")]) + draw.rooms.map { type($0) } + [type("House", macro: seam)]
		let feature = [
			"import Kit\nimport SafeDI\n",
			"public protocol \(prefix)Shading: Sendable {}\n",
			type("Lamp", macro: filling("Light")),
		] + (draw.propertiesByType["Hall"] == nil ? [] : [type("Hall")]) + [type("Shop", macro: seam)]
		let app = [
			"import Feature\nimport Kit\nimport SafeDI\n",
			type("Shade", macro: filling("Shading")),
			type("Root", macro: "@Instantiable(isRoot: true)"),
		]
		let dens = draw.propertiesByType["Den"] == nil ? [] : [
			ModuleFixture(name: "Dens", packageName: "denspackage", swiftFileContentByFilePath: ["Dens.swift": ["import Kit\nimport SafeDI\n", type("Den", macro: seam)].joined(separator: "\n")], dependencies: ["Kit"]),
		]
		let imports = dens.map { "import \($0.name)\n" }.joined()
		return [
			ModuleFixture(name: "Kit", packageName: "kitpackage", swiftFileContentByFilePath: ["Kit.swift": kit.joined(separator: "\n")]),
		] + dens + [
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": imports + feature.joined(separator: "\n")], dependencies: ["Kit"] + dens.map(\.name)),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": imports + app.joined(separator: "\n")], dependencies: ["Kit"] + dens.map(\.name) + ["Feature"]),
		]
	}

	/// The probe of `draw`'s graph: how many steps above the `Shade` of each way the `Lock` it holds is made.
	static func probePath(of draw: Draw) -> GraphFuzzerTemplateDraw.ProbePath {
		let prefix = draw.typePrefix
		var answers = [String]()
		var expected = [String]()
		/// - Parameters:
		///   - steps: What the way opened so far, one constant for each object.
		///   - locks: The constants on the way that make a `Lock`, the nearest first.
		func walk(_ type: String, _ steps: [String], _ locks: [String], roomsLeft: Int) {
			let object = "o\(steps.count - 1)"
			let properties = draw.propertiesByType[type] ?? []
			if type == "Shade" {
				answers.append("{ \(steps.joined(separator: "; ")); return answer(\(object).lock, [\(locks.joined(separator: ", "))]) }()")
				expected.append(locks.isEmpty ? "none" : "0")
				return
			}
			let locks = (properties.contains(.lock(.makes)) ? ["\(object).lock"] : []) + locks
			for property in properties {
				switch property {
				case let .child(label, child, holding):
					let isRoom = draw.rooms.contains(child)
					guard !isRoom || roomsLeft > 0 else { continue }
					walk(child, steps + ["let o\(steps.count) = \(object).\(label)\(holding.access)"], locks, roomsLeft: isRoom ? roomsLeft - 1 : roomsLeft)
				case let .place(label, _, filling):
					walk(filling, steps + ["let o\(steps.count) = \(object).\(label) as! \(prefix)\(filling)"], locks, roomsLeft: roomsLeft)
				case .lock:
					continue
				}
			}
		}
		walk("Root", ["let o0 = root"], [], roomsLeft: 2)
		return GraphFuzzerTemplateDraw.ProbePath(
			name: "locks",
			expression: """
			{ (root: \(prefix)Root) -> String in func answer(_ lock: \(prefix)Lock?, _ nearestFirst: [\(prefix)Lock]) -> String { guard let lock else { return "none" }; return nearestFirst.firstIndex { $0 === lock }.map { "\\($0)" } ?? "another" }; var answers = [String](); \(answers.map { "answers.append(\($0))" }.joined(separator: "; ")); return answers.joined(separator: ", ") }(\(prefix)Root())
			""",
			expected: expected.joined(separator: ", "),
		)
	}

	private static func declaration(of name: String, macro: String, draw: Draw) -> String {
		let prefix = draw.typePrefix
		let members = (draw.propertiesByType[name] ?? []).compactMap { property -> (attribute: String, label: String, type: String)? in
			switch property {
			case let .child(label, type, holding): ("@Instantiated", label, holding.type(of: "\(prefix)\(type)"))
			case let .place(label, protocolName, _): ("@Instantiated", label, "any \(prefix)\(protocolName)")
			case .lock(.makes): ("@Instantiated", "lock", "\(prefix)Lock")
			case .lock(.receivesIfAvailable): ("@Received(onlyIfAvailable: true)", "lock", "\(prefix)Lock?")
			case .lock(.receives): ("@Received", "lock", "\(prefix)Lock")
			case .lock(.none): nil
			}
		}
		let conformance = ["Lamp": ", \(prefix)Light", "Shade": ", \(prefix)Shading"][name] ?? ""
		return """
		\(macro)
		public final class \(prefix)\(name): Instantiable, @unchecked Sendable\(conformance) {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
