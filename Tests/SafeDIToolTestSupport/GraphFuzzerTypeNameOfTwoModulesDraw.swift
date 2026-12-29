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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of two types of one name in two modules that stand between a value
/// and a library type’s place: the look-up that tells an app’s filled place which level above it holds a label keys the
/// levels by declaration (`FillFindingsFromFacts.LevelsToPlaces`), never by name.
///
/// `Core` declares the seams `House` and `Hall`, and `House`’s internal `Nook`, which builds `lamp` and opens `Room` through
/// a place. `Rooms` declares the seam `Room`, its internal `Nook` (or `Recess`) that opens the seam `Corner`, and `Corner`,
/// whose place `viewBuilder` the app fills. `Towns` declares `Town`, which opens `House` and `Hall`. `App`’s `View` fills
/// `viewBuilder` and opens `Hall`, whose place `wallBuilder` `Picture` fills, and `Picture` receives `lamp`. Every type’s
/// name starts with `T<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// What each probe reads: whether the `Picture` beneath a `View` holds the `lamp` nearest above it.
///
/// The axes of the shape matrix the draw draws:
/// - Who hands the nearer value: drawn for `Room` and for `Corner`, which forward `lamp`, build it, or have none
///   (`Source`), so that `Nook` hands it from two levels further up.
/// - A second way to the place that hands on nothing: drawn (`hasAttic`), a second library type that `Nook` builds and whose
///   place the app fills too.
/// - The wrapper of the openers: drawn, `Sendable` or not.
/// - The type name: drawn, one in two modules or two names.
/// - How the value is read: drawn, required or only if available.
/// - Declaration order: drawn, for all types at once.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - Two public types of one name: SafeDI refuses a module that sees both, and `SafeDIToolDuplicateTypeNameTests` holds it.
/// - One module: it cannot declare two types of one name. `outcomes_pass…` judges against the nearest `lamp` instead.
/// - A mock: `mock()` takes a library type’s places as its own parameters.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerTypeNameOfTwoModulesDraw {
	/// "TwoNooks" in ASCII.
	static let randomSeedMask: UInt64 = 0x54776F4E6F6F6B73

	/// Where a level’s `lamp` comes from.
	enum Source: CaseIterable, Equatable {
		case forwarded
		case built
		case none
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let lampOfRoom: Source
		let lampOfCorner: Source
		let wrappersAreSendable: Bool
		let hasAttic: Bool
		let modulesShareTheName: Bool
		let readIsOnlyIfAvailable: Bool
		let declaresLampFirst: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// Whether SafeDI stops with an error that names a value on its way to `Picture`: `Hall`’s builder is made outside
		/// `Town`’s functions, so a level can hand on only what each of its openings can pass.
		var isRefused: Bool {
			switch lampOfCorner {
			case .built:
				wrappersAreSendable
			case .forwarded:
				wrappersAreSendable && hasAttic
			case .none:
				switch lampOfRoom {
				case .built:
					// `Room` makes what opens `Corner` before its own `lamp` where it declares it first.
					wrappersAreSendable || !declaresLampFirst
				case .forwarded:
					// The two types of one name can’t both hand on a value.
					modulesShareTheName || wrappersAreSendable && hasAttic
				case .none:
					modulesShareTheName || wrappersAreSendable
				}
			}
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			lampOfRoom: random.element(of: Source.allCases),
			lampOfCorner: random.element(of: Source.allCases),
			wrappersAreSendable: random.percentChance(50),
			hasAttic: random.percentChance(50),
			modulesShareTheName: random.percentChance(70),
			readIsOnlyIfAvailable: random.percentChance(50),
			declaresLampFirst: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "type name of two modules seed \(draw.seed)",
			modules: modules(of: draw),
			integration: draw.integration,
			probePaths: probePaths(of: draw),
		)
	}

	/// The modules of `draw`, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = "T\(draw.seed)_"
		let library = "@Instantiable(generateDependencyTree: true)"
		let erased = draw.wrappersAreSendable ? "SendableErasedInstantiator" : "ErasedInstantiator"
		let instantiator = draw.wrappersAreSendable ? "SendableInstantiator" : "Instantiator"
		let builtLamp = Member(attribute: "@Instantiated", label: "lamp", type: "\(prefix)Lamp")
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		func lamp(from source: Source) -> [Member] {
			switch source {
			case .forwarded: [Member(attribute: "@Forwarded", label: "lamp", type: "\(prefix)Lamp")]
			case .built: [builtLamp]
			case .none: []
			}
		}
		func fulfilling(_ type: String, isLibrary: Bool = false) -> String {
			"@Instantiable(\(isLibrary ? "generateDependencyTree: true, " : "")fulfillingAdditionalTypes: [(any \(prefix)\(type)).self])"
		}
		/// - Parameters:
		///   - access: What the type and its properties start with: `public ` or nothing.
		///   - initializerAccess: What the initializer starts with: nothing where it takes a type that isn’t public.
		func declaration(of type: String, macro: String = "@Instantiable", access: String = "public ", initializerAccess: String = "public ", conformance: String? = nil, _ members: [Member] = []) -> String {
			let ordered = draw.declaresLampFirst ? members : members.reversed()
			return """
			\(macro)
			\(access)final class \(prefix)\(type): Instantiable\(conformance.map { ", \(prefix)\($0)" } ?? ""), @unchecked Sendable {
			    \(initializerAccess)init(\(ordered.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(ordered.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(ordered.map { "    \($0.attribute) \(initializerAccess)let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func protocolDeclaration(_ name: String) -> String {
			"public protocol \(prefix)\(name): AnyObject, Sendable {}\n"
		}
		let viewBuilder = Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)View\")", label: "viewBuilder", type: "\(erased)<(), any \(prefix)Viewing>")
		let nameInRooms = draw.modulesShareTheName ? "Nook" : "Recess"
		let forwardedOfRoom = switch draw.lampOfRoom {
		case .forwarded: "\(prefix)Lamp"
		case .built, .none: "()"
		}
		let core = [
			["Resting", "Lofting", "Viewing", "Hanging"].map(protocolDeclaration).joined(),
			declaration(of: "Lamp"),
			declaration(of: "Nook", access: "", initializerAccess: "", [
				builtLamp,
				Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Room\")", label: "denBuilder", type: "ErasedInstantiator<\(forwardedOfRoom), any \(prefix)Resting>"),
			] + (draw.hasAttic ? [instantiated("loft", "any \(prefix)Lofting")] : [])),
			declaration(of: "House", macro: library, initializerAccess: "", [instantiated("nook", "\(prefix)Nook")]),
			declaration(of: "Hall", macro: library, [
				Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Picture\")", label: "wallBuilder", type: "ErasedInstantiator<(), any \(prefix)Hanging>"),
			]),
		]
		let rooms = [
			declaration(of: "Corner", macro: library, lamp(from: draw.lampOfCorner) + [viewBuilder]),
			declaration(of: nameInRooms, access: "", initializerAccess: "", [instantiated("cornerBuilder", "\(instantiator)<\(prefix)Corner>")]),
			declaration(of: "Room", macro: fulfilling("Resting", isLibrary: true), initializerAccess: "", conformance: "Resting", lamp(from: draw.lampOfRoom) + [instantiated("recess", "\(prefix)\(nameInRooms)")]),
		] + (draw.hasAttic ? [declaration(of: "Attic", macro: fulfilling("Lofting", isLibrary: true), conformance: "Lofting", [viewBuilder])] : [])
		let hallBuilder = instantiated("hallBuilder", "Instantiator<\(prefix)Hall>")
		let towns = [
			declaration(of: "Town", macro: library, [instantiated("houseBuilder", "\(instantiator)<\(prefix)House>"), hallBuilder]),
		]
		let app = [
			declaration(of: "Picture", macro: fulfilling("Hanging"), conformance: "Hanging", [
				draw.readIsOnlyIfAvailable
					? Member(attribute: "@Received(onlyIfAvailable: true)", label: "lamp", type: "\(prefix)Lamp?")
					: Member(attribute: "@Received", label: "lamp", type: "\(prefix)Lamp"),
			]),
			declaration(of: "View", macro: fulfilling("Viewing"), conformance: "Viewing", [hallBuilder]),
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", [builtLamp, instantiated("town", "\(prefix)Town")]),
		]
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			let imports = (dependencies + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "\(name.lowercased())package", swiftFileContentByFilePath: ["\(name).swift": ([imports] + content).joined(separator: "\n")], dependencies: dependencies)
		}
		return [
			module("Core", core, dependencies: []),
			module("Rooms", rooms, dependencies: ["Core"]),
			module("Towns", towns, dependencies: ["Core", "Rooms"]),
			module("App", app, dependencies: ["Core", "Rooms", "Towns"]),
		]
	}

	/// The probes of `draw`’s graph: one for each way to the place. They read the types that aren’t public by their labels.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = "T\(draw.seed)_"
		let erased = draw.wrappersAreSendable ? "SendableErasedInstantiator" : "ErasedInstantiator"
		let instantiator = draw.wrappersAreSendable ? "SendableInstantiator" : "Instantiator"
		let lampOfNook = "(child(nook, \"lamp\") as! \(prefix)Lamp)"
		let (forwardedOfRoom, handedToRoom, lampOfRoom) = switch draw.lampOfRoom {
		case .forwarded: ("\(prefix)Lamp", "handedToRoom", "handedToRoom")
		case .built: ("()", "", "(child(room, \"lamp\") as! \(prefix)Lamp)")
		case .none: ("()", "", lampOfNook)
		}
		let (handedToCorner, lampOfCorner) = switch draw.lampOfCorner {
		case .forwarded: ("handedToCorner", "handedToCorner")
		case .built: ("", "corner.lamp")
		case .none: ("", lampOfRoom)
		}
		let start = "{ (root: \(prefix)Root) -> String in "
			+ "func child(_ value: Any, _ label: String) -> Any { Mirror(reflecting: value).children.first { $0.label == label }!.value }; "
			+ "func lamp(_ builder: \(erased)<(), any \(prefix)Viewing>) -> \(prefix)Lamp? { ((builder.instantiate() as! \(prefix)View).hallBuilder.instantiate().wallBuilder.instantiate() as! \(prefix)Picture).lamp }; "
			+ "let nook = child(root.town.houseBuilder.instantiate(), \"nook\"); "
		let corner = GraphFuzzerTemplateDraw.ProbePath(
			name: "the corner’s view",
			expression: start
				+ "let handedToRoom = \(prefix)Lamp(); let handedToCorner = \(prefix)Lamp(); _ = (handedToRoom, handedToCorner); "
				+ "let room = (child(nook, \"denBuilder\") as! ErasedInstantiator<\(forwardedOfRoom), any \(prefix)Resting>).instantiate(\(handedToRoom)); "
				+ "let corner = (child(child(room, \"recess\"), \"cornerBuilder\") as! \(instantiator)<\(prefix)Corner>).instantiate(\(handedToCorner)); "
				+ "return lamp(corner.viewBuilder) === \(lampOfCorner) ? \"the nearest lamp\" : \"another lamp\" }(\(prefix)Root())",
			expected: "the nearest lamp",
		)
		let attic = GraphFuzzerTemplateDraw.ProbePath(
			name: "the attic’s view",
			expression: start
				+ "return lamp((child(nook, \"loft\") as! \(prefix)Attic).viewBuilder) === \(lampOfNook) ? \"the nearest lamp\" : \"another lamp\" }(\(prefix)Root())",
			expected: "the nearest lamp",
		)
		return draw.hasAttic ? [corner, attic] : [corner]
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
