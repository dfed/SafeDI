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

/// The draw of a call that is forwarded a value which its own fill reads. `Root` (module `App`) makes `House`, another module’s
/// type, through a builder that forwards it a `Log`, by value or as a `LazilyInstantiated`. `App`’s `Shade` fills a place that
/// `House` or a `Desk` beneath it leaves open, and receives that `Log`, required or only if available. In two of three graphs
/// `Root` declares a `log` of its own beside the builder, by value or lazily, which must never reach the `Shade`.
///
/// The probe calls the libraries from `Root()`, from `Root.mock()`, and from a mock with every entry of `SafeDIOverrides`, in SafeDI
/// 2.4.6’s order, so an entry that moved doesn’t compile. Each time it reads the order in which `Root`’s values and the
/// `House`’s are created, and that the `Shade` holds the `Log` that was forwarded. `expected(of:)` says what SafeDI 2.4.6
/// gives at each, for all 204 mixes of the fields that the draw makes.
///
/// Every type’s name starts with `Y<seed>_`, so that the comparator compiles many seeds’ graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. The draw takes a stream of its own (`randomSeedMask`), so no corpus graph
/// changes with it.
///
/// Cells not drawn, each with its reason:
/// - A required `Log` read two modules down where `Root` declares none: `Root`’s mock then makes one and offers an entry for it,
///   which nothing reads, as in SafeDI 2.4.6, so the generated code draws a warning that a value was never used.
/// - A fill that makes types through builders or loops of its own: `GraphFuzzerEntryOrderBesidePublicMockDraw` lists those.
/// - A `House` that `Root` holds by value or lazily: nothing can forward it a `Log`.
/// - A `Shade` that reads the other form of the `Log` than the one forwarded: `SafeDIToolMockCallsPublicMockReleasedValueTests`
///   has it.
/// - Declaration order: three orders are drawn (`PropertyOrder`), not every permutation.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerForwardedValueInFillDraw {
	/// "ForwFill" in ASCII.
	static let randomSeedMask: UInt64 = 0x466F727746696C6C

	/// Which type has the place that `Shade` fills.
	enum Place: CaseIterable, Equatable {
		case ofHouse
		/// `House` builds the `Desk`, of the same module, whose place it is.
		case ofDesk
		/// The same, with the `Desk` in a module beneath `House`’s.
		case ofDeskInAnotherModule
	}

	/// What `Root` declares beside the builder.
	enum OwnLog: CaseIterable, Equatable {
		case none
		case value
		case lazy
	}

	/// The order in which the types declare their properties.
	enum PropertyOrder: CaseIterable, Equatable {
		/// `Root` declares its builder, its own `log` and its `Mate`.
		case asWritten
		/// `Root` declares its own `log` after its `Mate`.
		case ownLogLast
		/// Every type declares its properties in the reverse of `asWritten`.
		case reversed
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Hashable {
		let seed: UInt64
		let place: Place
		let ownLog: OwnLog
		/// Whether `Root`’s builder of the `House` is `Sendable`.
		let isBuilderSendable: Bool
		/// Whether the `Log` is forwarded as a `LazilyInstantiated`.
		let isForwardedLazily: Bool
		/// Whether `Shade` receives the `Log` only if available.
		let isReadOnlyIfAvailable: Bool
		let order: PropertyOrder
		let integration: MultiModuleIntegration

		var typePrefix: String {
			"Y\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let place = random.element(of: Place.allCases)
		let isReadOnlyIfAvailable = random.percentChance(50)
		return Draw(
			seed: seed,
			place: place,
			ownLog: random.element(of: place == .ofDeskInAnotherModule && !isReadOnlyIfAvailable ? [.value, .lazy] : OwnLog.allCases),
			isBuilderSendable: random.percentChance(50),
			isForwardedLazily: random.percentChance(50),
			isReadOnlyIfAvailable: isReadOnlyIfAvailable,
			order: random.element(of: PropertyOrder.allCases),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The modules of `draw`: `Kit`, `Homes` above it where the `Desk` is in another module, and `App` above both.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func type(_ name: String, arguments: String = "", conformances: String = "", initializerAccess: String = "public ", _ properties: [(attribute: String, label: String, type: String)] = []) -> String {
			let properties = draw.order == .reversed ? properties.reversed() : properties
			return """
			@Instantiable\(arguments)
			public final class \(prefix)\(name): Instantiable\(conformances), @unchecked Sendable {
			    \(initializerAccess)init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())        \(prefix)Created.note("\(name)")
			    }
			\(properties.map { "\n    \($0.attribute) public let \($0.label): \($0.type)" }.joined())
			}

			"""
		}
		let instantiated = "@Instantiated"
		let log = "\(prefix)Log"
		let lazyLog = "LazilyInstantiated<\(log)>"
		let forwardedLog = draw.isForwardedLazily ? lazyLog : log
		let library = "(generateDependencyTree: true, generateMock: .public)"
		let place = (attribute: instantiated, label: "shade", type: "any \(prefix)Shading")
		let desk = (attribute: instantiated, label: "desk", type: "\(prefix)Desk")
		let house = type("House", arguments: library, initializerAccess: "", [
			("@Forwarded", "log", forwardedLog),
			(instantiated, "lamp", "\(prefix)Lamp"),
			draw.place == .ofHouse ? place : desk,
		])
		let kit = [
			"""
			public enum \(prefix)Created {
			    nonisolated(unsafe) public static var names = [String]()
			    public static func note(_ name: String) { names.append(name) }
			}

			public protocol \(prefix)Shading {}

			""",
			type("Log"),
			type("Lamp"),
		] + (draw.place == .ofHouse ? [] : [type("Desk", arguments: library, initializerAccess: "", [place])])
		let ownLog: [(attribute: String, label: String, type: String)] = switch draw.ownLog {
		case .none: []
		case .value: [(instantiated, "log", log)]
		case .lazy: [(instantiated, "log", lazyLog)]
		}
		let mate: [(attribute: String, label: String, type: String)] = [(instantiated, "mate", "\(prefix)Mate")]
		let app = [
			type("Shade", arguments: "(fulfillingAdditionalTypes: [(any \(prefix)Shading).self])", conformances: ", \(prefix)Shading", [
				draw.isReadOnlyIfAvailable ? ("@Received(onlyIfAvailable: true)", "log", "\(forwardedLog)?") : ("@Received", "log", forwardedLog),
				(instantiated, "bulb", "\(prefix)Bulb"),
			]),
			type("Bulb"),
			type("Mate"),
			type("Root", arguments: "(isRoot: true, generateMock: true)", [
				(instantiated, "houseBuilder", "\(draw.isBuilderSendable ? "Sendable" : "")Instantiator<\(prefix)House>"),
			] + (draw.order == .ownLogLast ? mate + ownLog : ownLog + mate)),
		]
		func source(importing modules: [String], _ declarations: [String]) -> String {
			(modules + ["SafeDI"]).map { "import \($0)\n" }.joined() + "\n" + declarations.joined(separator: "\n")
		}
		return switch draw.place {
		case .ofHouse, .ofDesk:
			[
				ModuleFixture(name: "Kit", packageName: "kitpkg", swiftFileContentByFilePath: ["Kit.swift": source(importing: [], kit + [house])]),
				ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": source(importing: ["Kit"], app)], dependencies: ["Kit"]),
			]
		case .ofDeskInAnotherModule:
			[
				ModuleFixture(name: "Kit", packageName: "kitpkg", swiftFileContentByFilePath: ["Kit.swift": source(importing: [], kit)]),
				ModuleFixture(name: "Homes", packageName: "kitpkg", swiftFileContentByFilePath: ["Homes.swift": source(importing: ["Kit"], [house])], dependencies: ["Kit"]),
				ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": source(importing: ["Kit", "Homes"], app)], dependencies: ["Kit", "Homes"]),
			]
		}
	}

	/// The labels of the entries of `Root`’s `SafeDIOverrides`, in SafeDI 2.4.6’s order: that of `Root`’s properties, but for a `log`
	/// that a fill two modules down requires, which stands before a builder that isn’t `Sendable`.
	static func entries(of draw: Draw) -> [String] {
		let ownLog = draw.ownLog == .none ? [] : ["log"]
		let inOrder = switch draw.order {
		case .asWritten: ["houseBuilder"] + ownLog + ["mate"]
		case .ownLogLast: ["houseBuilder", "mate"] + ownLog
		case .reversed: ["mate"] + ownLog + ["houseBuilder"]
		}
		guard draw.place == .ofDeskInAnotherModule, !draw.isReadOnlyIfAvailable, !draw.isBuilderSendable else { return inOrder }
		return draw.order == .reversed ? ["mate", "log", "houseBuilder"] : ["log", "houseBuilder", "mate"]
	}

	/// What SafeDI 2.4.6 gives at the three calls of the probe of `draw`.
	static func expected(of draw: Draw) -> String {
		/// The names of the types that a call of the `House`’s builder creates, after the `Log` that the probe forwards it.
		func createdByBuilder(inMock: Bool) -> [String] {
			let lamp = ["Lamp"]
			let shade = ["Bulb", "Shade"] + (draw.place == .ofHouse ? [] : ["Desk"])
			let readsPlaceFirst = switch draw.place {
			case .ofHouse: false
			// The mock of `House` builds what stands at no place first.
			case .ofDesk: draw.order == .reversed && !inMock
			case .ofDeskInAnotherModule: draw.order == .reversed
			}
			return (readsPlaceFirst ? shade + lamp : lamp + shade) + ["House"]
		}
		func call(createdByRoot: [String], inMock: Bool, ownLogIsMade: Bool) -> String {
			let read = (draw.isForwardedLazily ? ["Log"] : []) + (ownLogIsMade ? ["Log"] : [])
			let forwarded = draw.isForwardedLazily ? [] : ["Log"]
			let phases: [[String]] = [createdByRoot, ["Root", "|"], forwarded, createdByBuilder(inMock: inMock), ["|"], read, ["true"]]
			return phases.joined().joined(separator: " ")
		}
		let mate = ["Mate"]
		let productionRoot = draw.ownLog == .value ? (draw.order == .asWritten ? ["Log"] + mate : mate + ["Log"]) : mate
		let mockRoot = if draw.ownLog == .value, draw.isForwardedLazily, draw.place == .ofDeskInAnotherModule {
			mate + ["Log"]
		} else if draw.ownLog == .value, entries(of: draw).first == "log" {
			// The mock creates its values in the order of its entries here.
			["Log"] + mate
		} else {
			productionRoot
		}
		let makesOwnLogLater = draw.ownLog == .lazy
		return [
			call(createdByRoot: productionRoot, inMock: false, ownLogIsMade: makesOwnLogLater),
			call(createdByRoot: mockRoot, inMock: true, ownLogIsMade: makesOwnLogLater),
			call(createdByRoot: mate, inMock: true, ownLogIsMade: false),
		].joined(separator: "; ")
	}

	/// The only probe of `draw`’s graph.
	static func probePath(of draw: Draw) -> GraphFuzzerNilMockArgumentsDraw.ProbePath {
		let prefix = draw.typePrefix
		let instance = draw.isForwardedLazily ? ".instance" : ""
		let entries = entries(of: draw).map { label in
			switch label {
			case "houseBuilder": "houseBuilder: \(draw.isBuilderSendable ? "{ .init() }" : ".init()")"
			case "log": "log: { ownLog }"
			default: "\(label): { \(prefix)Mate() }"
			}
		}
		let shade = "(house\(draw.place == .ofHouse ? "" : ".desk").shade as! \(prefix)Shade)"
		let readOfShade = "\(shade).log\(draw.isReadOnlyIfAvailable && draw.isForwardedLazily ? "?" : "")\(instance)"
		let readOfRoot = switch draw.ownLog {
		case .none: ""
		case .value: ", \(readOfShade) !== root.log"
		case .lazy: ", \(readOfShade) !== root.log.instance"
		}
		let statements = [
			"let ownLog = \(prefix)Log()",
			"""
			func created(_ make: () -> \(prefix)Root) -> String { \(prefix)Created.names = []; let root = make(); \(prefix)Created.note("|"); \
			let log = \(draw.isForwardedLazily ? "LazilyInstantiated { \(prefix)Log() }" : "\(prefix)Log()"); let house = root.houseBuilder.instantiate(log); \(prefix)Created.note("|"); \
			let isRight = [\(readOfShade) === log\(instance)\(readOfRoot)].allSatisfy { $0 }; return (\(prefix)Created.names + ["\\(isRight)"]).joined(separator: " ") }
			""",
			"return [created { \(prefix)Root() }, created { \(prefix)Root.mock() }, created { \(prefix)Root.mock(safeDIOverrides: .init(\(entries.joined(separator: ", ")))) }].joined(separator: \"; \")",
		]
		return .init(
			name: "created",
			expression: "{ () -> String in \(statements.joined(separator: "; ")) }()",
			expected: expected(of: draw),
		)
	}

	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "forwarded value in a fill, seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: [probePath(of: draw)])
	}
}
