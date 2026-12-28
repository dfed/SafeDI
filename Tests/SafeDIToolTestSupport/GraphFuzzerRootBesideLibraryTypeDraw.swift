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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of an app root that stands in a library type’s module and has nothing to
/// do with that type, the shape of a fault where the root changed the initializer that its module writes for the library type,
/// while the app that calls the initializer, run as the SwiftPM plugin runs it, still called the old one.
///
/// `Towns`’ library type `Town` leads by way of the library types `Street` and `Block`, and of a `House` where the graph has one, to
/// a `Room` with a place for a `Window`, which `Towns`’ `Pane` fills. `Alleys`’ library type `Alley` leads by way of `Yard`, and of a
/// `Shed` where the graph has one, to a `Stall` whose place for a `Vent` nothing in `Alleys` fills and `Towns`’ `Duct` does. The root
/// `Demo` builds an `Alley`. Every type’s name starts with `S<seed>_`, so that the comparator compiles many seeds’ graphs into
/// one batch.
///
/// What each probe reads: whether the room that the app’s root leads to has a window, with the app’s `Seal` where the pane
/// reads one, and whether the stall that `Demo` leads to has its vent.
///
/// The axes of the shape matrix the draw draws:
/// - Where `Demo` stands: drawn (`DemoModule`), beside `Town`, in the app, or in no module.
/// - Whether the window is built only if available: drawn (`windowIsOnlyIfAvailable`).
/// - Whether the pane needs a `Seal` that only the app has: drawn (`paneNeedsSeal`) but for the cells below.
/// - How `Demo` holds its `Alley`, and the `Room`’s owner its `Room`: drawn (`Form`).
/// - Whether another library type stands between, on each of the two ways: drawn (`hasHouse`, `hasShed`).
/// - Declaration order: drawn, each type’s properties and each module’s types as listed or in reverse.
/// - Integrations: both are drawn, the SwiftPM plugin’s three times in four, since only there a caller works out for itself
///   which initializer a library type has.
///
/// Cells not drawn, each with its reason:
/// - A pane that needs the app’s `Seal`, for a window built only if available, without `Demo` beside `Town`: SafeDI leaves that window
///   `nil`, a deliberate gap that no test pins.
/// - A mock: it builds the library’s types itself and hands their places nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerRootBesideLibraryTypeDraw {
	/// "RootBesi" in ASCII.
	static let randomSeedMask: UInt64 = 0x526F_6F74_4265_7369

	/// Where the root `Demo` stands.
	enum DemoModule: CaseIterable, Equatable {
		case townsModule
		case app
		case nowhere
	}

	/// How a type holds what it builds.
	enum Form: CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let demoModule: DemoModule
		let windowIsOnlyIfAvailable: Bool
		let paneNeedsSeal: Bool
		let alleyForm: Form
		let roomForm: Form
		let hasHouse: Bool
		let hasShed: Bool
		let isReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// Whether the graph has all that the fault needs: without the fix, the app calls an initializer that `Towns` doesn’t write.
		var hasShapeOfFault: Bool {
			demoModule == .townsModule && windowIsOnlyIfAvailable && paneNeedsSeal && integration == .swiftPackagePlugin
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let demoModule: DemoModule = random.percentChance(60) ? .townsModule : random.element(of: DemoModule.allCases)
		let windowIsOnlyIfAvailable = random.percentChance(75)
		let paneNeedsSeal = random.percentChance(75) && (demoModule == .townsModule || !windowIsOnlyIfAvailable)
		return Draw(
			seed: seed,
			demoModule: demoModule,
			windowIsOnlyIfAvailable: windowIsOnlyIfAvailable,
			paneNeedsSeal: paneNeedsSeal,
			alleyForm: random.element(of: Form.allCases),
			roomForm: random.element(of: Form.allCases),
			hasHouse: random.percentChance(50),
			hasShed: random.percentChance(50),
			isReversed: random.percentChance(50),
			integration: random.percentChance(75) ? .swiftPackagePlugin : .moduleInfo,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "root beside library type seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`, each above those before it and in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func value(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: prefix + type)
		}
		func protocolValue(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: "any \(prefix)\(type)")
		}
		func declaration(of type: String, macro: String = "@Instantiable", conformance: String? = nil, members: [Member] = []) -> String {
			Self.declaration(
				of: prefix + type,
				macro: macro,
				conformance: conformance.map { prefix + $0 },
				members: draw.isReversed ? members.reversed() : members,
			)
		}
		func protocols(_ names: String...) -> String {
			names.map { "public protocol \(prefix)\($0): Sendable {}\n" }.joined()
		}
		let library = "@Instantiable(generateDependencyTree: true)"
		let room = switch draw.roomForm {
		case .value: protocolValue("den", "Den")
		case .instantiator: Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Room\")", label: "den", type: "ErasedInstantiator<(), any \(prefix)Den>")
		case .sendableInstantiator: Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Room\")", label: "den", type: "SendableErasedInstantiator<(), any \(prefix)Den>")
		}
		let window = draw.windowIsOnlyIfAvailable
			? Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "window", type: "(any \(prefix)Window)?")
			: protocolValue("window", "Window")
		let alley = switch draw.alleyForm {
		case .value: value("alley", "Alley")
		case .instantiator: Member(attribute: "@Instantiated", label: "alley", type: "Instantiator<\(prefix)Alley>")
		case .sendableInstantiator: Member(attribute: "@Instantiated", label: "alley", type: "SendableInstantiator<\(prefix)Alley>")
		}
		let demo = declaration(of: "Demo", macro: "@Instantiable(isRoot: true)", members: [alley])
		let modules: [(name: String, protocols: String, types: [String])] = [
			("Plans", protocols("Home", "Den", "Window", "Seal", "Shelter", "Nook", "Vent"), [
				declaration(of: "Block", macro: library, members: [draw.hasHouse ? protocolValue("home", "Home") : room]),
				declaration(of: "Yard", macro: library, members: [draw.hasShed ? protocolValue("shelter", "Shelter") : protocolValue("nook", "Nook")]),
			]),
			("Rooms", "", [
				declaration(of: "Room", macro: library, conformance: "Den", members: [window]),
			]
				+ (draw.hasHouse ? [declaration(of: "House", macro: library, conformance: "Home", members: [room])] : [])
				+ (draw.hasShed ? [declaration(of: "Shed", macro: library, conformance: "Shelter", members: [protocolValue("nook", "Nook")])] : [])),
			("Alleys", "", [
				declaration(of: "Stall", conformance: "Nook", members: [protocolValue("vent", "Vent")]),
				declaration(of: "Alley", macro: library, members: [value("yard", "Yard")]),
			]),
			("Streets", "", [
				declaration(of: "Street", macro: library, members: [value("block", "Block")]),
			]),
			("Towns", "", [
				declaration(of: "Pane", conformance: "Window", members: draw.paneNeedsSeal ? [protocolValue("seal", "Seal")] : []),
				declaration(of: "Town", macro: library, members: [value("street", "Street")]),
				declaration(of: "Duct", conformance: "Vent"),
			] + (draw.demoModule == .townsModule ? [demo] : [])),
			("App", "", [
				declaration(of: "Root", macro: "@Instantiable(isRoot: true)", members: [value("town", "Town")]),
				declaration(of: "AppSeal", conformance: "Seal"),
			] + (draw.demoModule == .app ? [demo] : [])),
		]
		return modules.enumerated().map { index, module in
			let dependencies = modules.prefix(index).map(\.name)
			return ModuleFixture(
				name: module.name,
				packageName: "\(module.name.lowercased())package",
				swiftFileContentByFilePath: ["\(module.name).swift": (
					[(dependencies + ["SafeDI"]).map { "import \($0)\n" }.joined(), module.protocols]
						+ (draw.isReversed ? module.types.reversed() : module.types)
				).joined(separator: "\n")],
				dependencies: dependencies,
			)
		}
	}

	/// The probes of `draw`’s graph: what the window of the root’s room is, and what the vent of `Demo`’s stall is.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let owner = draw.hasHouse ? "(\(prefix)Root().town.street.block.home as! \(prefix)House)" : "\(prefix)Root().town.street.block"
		let room = "(\(owner).den\(draw.roomForm == .value ? "" : ".instantiate()") as! \(prefix)Room)"
		let yard = "\(prefix)Demo().alley\(draw.alleyForm == .value ? "" : ".instantiate()").yard"
		let nook = draw.hasShed ? "(\(yard).shelter as! \(prefix)Shed).nook" : "\(yard).nook"
		let window = GraphFuzzerTemplateDraw.ProbePath(
			name: "the root’s window",
			expression: "{ () -> String in guard let pane = Optional(\(room).window) as? \(prefix)Pane else { return \"no window\" }; _ = pane; return \(draw.paneNeedsSeal ? "pane.seal is \(prefix)AppSeal ? \"a window with the app’s seal\" : \"a window with another seal\"" : "\"a window\"") }()",
			expected: draw.paneNeedsSeal ? "a window with the app’s seal" : "a window",
		)
		let vent = GraphFuzzerTemplateDraw.ProbePath(
			name: "the demo’s vent",
			expression: "(\(nook) as! \(prefix)Stall).vent is \(prefix)Duct ? \"the duct\" : \"another vent\"",
			expected: "the duct",
		)
		return [window] + (draw.demoModule == .nowhere ? [] : [vent])
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String, conformance: String?, members: [Member]) -> String {
		let fulfilling = conformance.map { "fulfillingAdditionalTypes: [(any \($0)).self]" }
		let macroOfType = if let fulfilling {
			macro.hasSuffix(")") ? "\(macro.dropLast()), \(fulfilling))" : "\(macro)(\(fulfilling))"
		} else {
			macro
		}
		return """
		\(macroOfType)
		public final class \(type): Instantiable\(conformance.map { ", \($0)" } ?? ""), @unchecked Sendable {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
