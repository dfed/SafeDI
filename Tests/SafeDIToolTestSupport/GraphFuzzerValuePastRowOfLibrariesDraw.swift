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

/// The draw of a value that a library type hands on, or not, to a place that lies behind several other library types: `Street` holds
/// a `Manor`, which holds one to three `Wing`s, each around a `House`, whose `den` is a `Room`. The app’s `View` fills the place of
/// `Room`, and the `Hall` that `View` holds has a place of its own, which the app’s `Picture` fills. `View` itself, a plain type
/// beneath it, or neither reads `lamp`, and `Picture` always does. Each gets the nearest `lamp` above it or an error, never one
/// further out: `Street` holds a `Hall` too, so the app fills `Picture`’s place where only `Street`’s `lamp` is known.
///
/// `Plans` declares the protocols and `Lamp`, and `Houses`, `Rooms`, `Halls` and `Streets` a library each, so that each library
/// passes the places of the ones beneath it up. Every type’s name starts with `R<seed>_`, so that the comparator compiles many
/// seeds’ graphs into one batch.
///
/// What each probe reads: whether the `View`, or the type beneath it, and the `Picture` at the end of each `Wing` hold the nearest
/// `lamp`.
///
/// The axes of the shape matrix the draw draws:
/// - The ways from `Manor` to `House`: drawn, one to three, each of any kind (`WingKind`), in any order of `Manor`’s properties.
/// - What each library type on the way does with `lamp`: drawn, for `Street`, `Manor`, `House` and `Room` too (`Link`).
/// - Whether a `Wing` is a library type itself, or a plain type of its module: drawn, for all at once.
/// - How `lamp` is read: drawn, required or only if available, with a `lamp` of `Root`’s always.
/// - How `Room`’s place is held, and whether `House` holds `Room` itself or a builder of it: drawn, `Sendable` or not.
/// - Whether the builder of a `Wing` that is forwarded its `lamp` is `Sendable`: drawn.
/// - Declaration order: drawn for each type.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A library type `Wing` that is forwarded its `lamp`, around a `House` that holds a builder of `Room`: `Picture` gets `Root`’s
///   `lamp`, as on SafeDI 2.4.6, since `Houses`’ stored file doesn’t name a value that `Manor`’s caller can’t see.
/// - Two modules’ types of one name: `GraphFuzzerTypeNameOfTwoModulesDraw` draws them.
/// - Mocks: `GraphFuzzerTwoValuesOnOneWayDraw` reads one beside its production root.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerValuePastRowOfLibrariesDraw {
	/// "LampRows" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C616D70526F7773

	/// What a library type on the way does with `lamp`.
	enum Link: CaseIterable, Equatable {
		case none
		case receives
		case receivesOnlyIfAvailable
		case builds
	}

	/// What stands between `Manor` and one `House`.
	enum WingKind: CaseIterable, Equatable {
		/// `Manor` holds the `House` itself.
		case none
		case receives
		case receivesOnlyIfAvailable
		case builds
		case buildsLazily
		case buildsLazilySendable
		/// It receives `Root`’s `light` as its `lamp`.
		case renames
		case isForwarded

		var isNearer: Bool {
			switch self {
			case .none, .receives, .receivesOnlyIfAvailable: false
			case .builds, .buildsLazily, .buildsLazilySendable, .renames, .isForwarded: true
			}
		}
	}

	/// What reads `lamp` in the place of `Room`, beside the `Picture` in the `Hall` there.
	enum ReaderInPlace: CaseIterable, Equatable {
		case none
		case view
		/// A plain type that `View` holds.
		case shelf
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let wings: [WingKind]
		let areWingsLibraryTypes: Bool
		let isForwardingBuilderSendable: Bool
		let manor: Link
		let street: Link
		/// `House` and `Room` never build a `lamp`, which would be the nearest on every way.
		let house: Link
		let room: Link
		let holdsBuilderOfRoom: Bool
		let isPlaceSendable: Bool
		let readsOnlyIfAvailable: Bool
		let readerInPlace: ReaderInPlace
		/// Whether the properties of the wings, `House`, `Manor`, `Room`, `Street`, `View` and `Root` stand in the reverse order.
		let isReversed: [Bool]
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// The same app with the properties of every type in the other order.
		var withPropertiesReversed: Draw {
			Draw(
				seed: seed,
				wings: wings,
				areWingsLibraryTypes: areWingsLibraryTypes,
				isForwardingBuilderSendable: isForwardingBuilderSendable,
				manor: manor,
				street: street,
				house: house,
				room: room,
				holdsBuilderOfRoom: holdsBuilderOfRoom,
				isPlaceSendable: isPlaceSendable,
				readsOnlyIfAvailable: readsOnlyIfAvailable,
				readerInPlace: readerInPlace,
				isReversed: isReversed.map { !$0 },
				integration: integration,
			)
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		// Most ways hand on a `lamp` from above, and `Street` and `Manor` seldom build one, since SafeDI refuses most apps in which
		// two nearer ones meet.
		let wings = (0..<random.element(of: [1, 2, 2, 3])).map { _ in
			random.element(of: random.percentChance(70) ? WingKind.allCases.filter { !$0.isNearer } : WingKind.allCases.filter(\.isNearer))
		}
		let areWingsLibraryTypes = random.percentChance(50)
		let manor = random.element(of: [Link.none, .none, .receives, .receives, .receives, .receives, .receivesOnlyIfAvailable, .builds])
		let house = random.element(of: [Link.none, .receives, .receives, .receives, .receivesOnlyIfAvailable])
		// A library type whose tree receives one label in two forms is refused unless it receives the required one itself, so what
		// stands beneath a type that receives `lamp` only if available receives it so too.
		let isOptionalForEachWing = manor == .receivesOnlyIfAvailable || (manor == .none && wings.contains(.receivesOnlyIfAvailable))
		let isOptionalForHouse = isOptionalForEachWing || wings.contains(.receivesOnlyIfAvailable)
		return Draw(
			seed: seed,
			wings: wings.map { isOptionalForEachWing && $0 == .receives ? .receivesOnlyIfAvailable : $0 },
			areWingsLibraryTypes: areWingsLibraryTypes,
			isForwardingBuilderSendable: random.percentChance(50),
			manor: manor,
			street: random.element(of: [.none, .none, .none, .receives, .receives, .receives, .receives, .receives, .receives, .builds]),
			house: isOptionalForHouse && house == .receives ? .receivesOnlyIfAvailable : house,
			room: random.element(of: [.none, .receives, .receives, .receivesOnlyIfAvailable]),
			holdsBuilderOfRoom: random.percentChance(20) && !(areWingsLibraryTypes && wings.contains(.isForwarded)),
			isPlaceSendable: random.percentChance(40),
			readsOnlyIfAvailable: random.percentChance(30),
			readerInPlace: random.element(of: ReaderInPlace.allCases),
			isReversed: (0..<7).map { _ in random.percentChance(50) },
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "value past a row of libraries seed \(draw.seed)",
			modules: modules(of: draw),
			integration: draw.integration,
			probePaths: probePaths(of: draw),
		)
	}

	/// The modules of `draw`, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = "R\(draw.seed)_"
		let library = "@Instantiable(generateDependencyTree: true)"
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		func lamp(onlyIfAvailable: Bool) -> Member {
			onlyIfAvailable
				? Member(attribute: "@Received(onlyIfAvailable: true)", label: "lamp", type: "\(prefix)Lamp?")
				: Member(attribute: "@Received", label: "lamp", type: "\(prefix)Lamp")
		}
		func lamp(of link: Link) -> [Member] {
			switch link {
			case .none: []
			case .receives: [lamp(onlyIfAvailable: false)]
			case .receivesOnlyIfAvailable: [lamp(onlyIfAvailable: true)]
			case .builds: [instantiated("lamp", "\(prefix)Lamp")]
			}
		}
		func lamp(of wing: WingKind) -> Member? {
			switch wing {
			case .none: nil
			case .receives: lamp(onlyIfAvailable: false)
			case .receivesOnlyIfAvailable: lamp(onlyIfAvailable: true)
			case .builds: instantiated("lamp", "\(prefix)Lamp")
			case .buildsLazily: instantiated("lamp", "LazilyInstantiated<\(prefix)Lamp>")
			case .buildsLazilySendable: instantiated("lamp", "SendableLazilyInstantiated<\(prefix)Lamp>")
			case .renames: Member(attribute: "@Received(fulfilledByDependencyNamed: \"light\", ofType: \(prefix)Lamp.self)", label: "lamp", type: "\(prefix)Lamp")
			case .isForwarded: Member(attribute: "@Forwarded", label: "lamp", type: "\(prefix)Lamp")
			}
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
		func fulfilling(_ type: String, isLibraryType: Bool = false) -> String {
			"@Instantiable(\(isLibraryType ? "generateDependencyTree: true, " : "")fulfillingAdditionalTypes: [(any \(prefix)\(type)).self])"
		}
		func place(_ label: String, filledBy type: String, of protocolName: String, isSendable: Bool) -> Member {
			Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)\(type)\")", label: label, type: "\(isSendable ? "Sendable" : "")ErasedInstantiator<(), any \(prefix)\(protocolName)>")
		}
		let plans = [
			["Resting", "Viewing", "Hanging"].map { "public protocol \(prefix)\($0): AnyObject, Sendable {}\n" }.joined(),
			declaration(of: "Lamp"),
		]
		let houses = [
			declaration(
				of: "House",
				isReversed: draw.isReversed[0],
				lamp(of: draw.house) + [draw.holdsBuilderOfRoom ? place("den", filledBy: "Room", of: "Resting", isSendable: true) : instantiated("den", "any \(prefix)Resting")],
			),
		] + draw.wings.enumerated().compactMap { index, wing in
			lamp(of: wing).map { declaration(of: "Wing\(index)", macro: draw.areWingsLibraryTypes ? library : "@Instantiable", isReversed: draw.isReversed[1], [$0, instantiated("house", "\(prefix)House")]) }
		} + [
			declaration(of: "Manor", macro: library, isReversed: draw.isReversed[2], lamp(of: draw.manor) + draw.wings.enumerated().map { index, wing in
				switch wing {
				case .none: instantiated("wing\(index)", "\(prefix)House")
				case .isForwarded: instantiated("wing\(index)", "\(draw.isForwardingBuilderSendable ? "Sendable" : "")Instantiator<\(prefix)Wing\(index)>")
				case .receives, .receivesOnlyIfAvailable, .builds, .buildsLazily, .buildsLazilySendable, .renames: instantiated("wing\(index)", "\(prefix)Wing\(index)")
				}
			}),
		]
		let rooms = [
			declaration(
				of: "Room",
				macro: fulfilling("Resting", isLibraryType: true),
				conformance: "Resting",
				isReversed: draw.isReversed[3],
				lamp(of: draw.room) + [place("viewBuilder", filledBy: "View", of: "Viewing", isSendable: draw.isPlaceSendable)],
			),
		]
		let halls = [declaration(of: "Hall", macro: library, [place("wallBuilder", filledBy: "Picture", of: "Hanging", isSendable: false)])]
		let hall = instantiated("hall", "\(prefix)Hall")
		let streets = [declaration(of: "Street", macro: library, isReversed: draw.isReversed[4], lamp(of: draw.street) + [instantiated("manor", "\(prefix)Manor"), hall])]
		let read = lamp(onlyIfAvailable: draw.readsOnlyIfAvailable)
		let partsOfView: [Member] = switch draw.readerInPlace {
		case .none: []
		case .view: [read]
		case .shelf: [instantiated("shelf", "\(prefix)Shelf")]
		}
		let app = [
			declaration(of: "Picture", macro: fulfilling("Hanging"), conformance: "Hanging", [read]),
			declaration(of: "Shelf", [read]),
			declaration(of: "View", macro: fulfilling("Viewing"), conformance: "Viewing", isReversed: draw.isReversed[5], partsOfView + [hall]),
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", isReversed: draw.isReversed[6], [
				instantiated("lamp", "\(prefix)Lamp"),
				instantiated("light", "\(prefix)Lamp"),
				instantiated("street", "\(prefix)Street"),
			]),
		]
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			let imports = (dependencies + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "\(name.lowercased())package", swiftFileContentByFilePath: ["\(name).swift": ([imports] + content).joined(separator: "\n")], dependencies: dependencies)
		}
		return [
			module("Plans", plans, dependencies: []),
			module("Houses", houses, dependencies: ["Plans"]),
			module("Rooms", rooms, dependencies: ["Plans"]),
			module("Halls", halls, dependencies: ["Plans"]),
			module("Streets", streets, dependencies: ["Halls", "Houses", "Plans", "Rooms"]),
			module("App", app, dependencies: ["Halls", "Houses", "Plans", "Rooms", "Streets"]),
		]
	}

	/// The probes of `draw`’s graph: one for each type that reads `lamp` at the end of each way.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = "R\(draw.seed)_"
		let nearestAboveWings = draw.manor == .builds ? "root.street.manor.lamp" : draw.street == .builds ? "root.street.lamp" : "root.lamp"
		return draw.wings.enumerated().flatMap { index, wing -> [GraphFuzzerTemplateDraw.ProbePath] in
			let isForwarded = wing == .isForwarded
			let nearest = switch wing {
			case .none, .receives, .receivesOnlyIfAvailable: nearestAboveWings
			case .builds: "wing.lamp"
			case .buildsLazily, .buildsLazilySendable: "wing.lamp.instance"
			case .renames: "root.light"
			case .isForwarded: "lampOfWing"
			}
			let statements = ["let root = \(prefix)Root()"]
				+ (isForwarded ? ["let lampOfWing = \(prefix)Lamp()"] : [])
				+ [
					"let wing = root.street.manor.wing\(index)\(isForwarded ? ".instantiate(lampOfWing)" : "")",
					"let room = wing\(wing == .none ? "" : ".house").den\(draw.holdsBuilderOfRoom ? ".instantiate()" : "") as! \(prefix)Room",
					"let view = room.viewBuilder.instantiate() as! \(prefix)View",
				]
			func probe(_ name: String, _ read: String) -> GraphFuzzerTemplateDraw.ProbePath {
				.init(
					name: "\(name) behind \(wing) (\(index))",
					expression: "{ () -> String in \(statements.joined(separator: "; ")); return \(read) === \(nearest) ? \"the nearest lamp\" : \"another lamp\" }()",
					expected: "the nearest lamp",
				)
			}
			let ofPlace = switch draw.readerInPlace {
			case .none: [GraphFuzzerTemplateDraw.ProbePath]()
			case .view: [probe("the view", "view.lamp")]
			case .shelf: [probe("the shelf", "view.shelf.lamp")]
			}
			return ofPlace + [probe("the picture", "(view.hall.wallBuilder.instantiate() as! \(prefix)Picture).lamp")]
		}
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
