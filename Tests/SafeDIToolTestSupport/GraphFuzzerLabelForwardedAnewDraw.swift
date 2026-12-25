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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type that forwards a label and is opened again by the
/// fill of one of its places, while the fill of another reads the label: the shape of a fault where every round after the
/// first silently read the first round's value.
///
/// `Room`, in `Library`, has a dependency tree of its own, forwards `pass` and holds the places `guest` and `host`. `Door`,
/// a library type too, builds `Room`. In `App`, `LiveGuest` fills `guest` and reads `pass`, `LiveHost` fills `host` and
/// holds `Door`, itself or through a `Desk`, and `Root` builds `Room`. `LiveHost`, `Desk` or nobody in the app declares a
/// `pass`. Every type's name starts with `S<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// What each probe reads, in each of three rounds, a `Room` built with a `pass` of its own: `guest` holds that round's
/// `pass`, since `Room` forwards it and is the nearest that declares it.
///
/// The axes of the shape matrix the draw draws:
/// - The wrapper: `guest` and `host` by either lazy wrapper or a builder of either kind, drawn apart. `Room`'s builder in
///   `Root` and in `Door`, of either kind, drawn apart.
/// - The type's own property versus the tree's: who declares `pass` between two rounds, drawn.
/// - Declaration order: drawn, `Room`'s and `LiveHost`'s properties as listed or reversed.
/// - Optional or only if available: `LiveGuest`'s read, required or only if available, drawn.
/// - Integrations: both are drawn.
/// - A type under two parents: `Room` in each graph, which `Root` and `Door` build.
///
/// Cells not drawn, each with its reason:
/// - `guest` by value: its fill then holds the round's own value on every version, and the fault needs a form that builds it
///   later.
/// - Another type under the label: the tool goes by the label alone, which
///   `SafeDIToolSeamValueForwardedAnewTests` states.
/// - A module between: `Door` and `Room` are both the library's, which hands on what the app filled.
/// - A mock: `mock()` takes a library type’s places as parameters, so SafeDI generates no fill for them.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerLabelForwardedAnewDraw {
	/// "PassAnew" in ASCII.
	static let randomSeedMask: UInt64 = 0x50617373416E6577

	/// How `Room` declares a place.
	enum PlaceForm: CaseIterable, Equatable {
		case lazy
		case sendableLazy
		case builder
		case sendableBuilder

		/// Whether the fill is built by a function that captures nothing of the round.
		var isSendable: Bool {
			switch self {
			case .lazy, .builder:
				false
			case .sendableLazy, .sendableBuilder:
				true
			}
		}

		/// The place labelled `label` for a `type`, which `fill` fills.
		func property(_ label: String, _ type: String, filledBy fill: String) -> GraphFuzzerDrawnType.Property {
			switch self {
			case .lazy:
				.instantiated(label, "LazilyInstantiated<any \(type)>")
			case .sendableLazy:
				.instantiated(label, "SendableLazilyInstantiated<any \(type)>")
			case .builder:
				GraphFuzzerDrawnType.Property(attribute: "@Instantiated(fulfilledByType: \"\(fill)\")", label: "\(label)Builder", type: "ErasedInstantiator<(), any \(type)>")
			case .sendableBuilder:
				GraphFuzzerDrawnType.Property(attribute: "@Instantiated(fulfilledByType: \"\(fill)\")", label: "\(label)Builder", type: "SendableErasedInstantiator<(), any \(type)>")
			}
		}

		func step(_ label: String) -> String {
			switch self {
			case .lazy, .sendableLazy:
				".\(label).instance"
			case .builder, .sendableBuilder:
				".\(label)Builder.instantiate()"
			}
		}
	}

	/// Who declares `pass` in the app, between one round and the next.
	enum Declaring: CaseIterable, Equatable {
		case nobody
		case host
		case desk
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let guest: PlaceForm
		let host: PlaceForm
		let rootsBuilderIsSendable: Bool
		let doorsBuilderIsSendable: Bool
		let declaring: Declaring
		/// Whether `LiveHost` holds `Door` through a `Desk`, which it always does where `Desk` declares `pass`.
		let hasDesk: Bool
		let readIsOnlyIfAvailable: Bool
		let roomsPropertiesAreReversed: Bool
		let hostsPropertiesAreReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// Whether the draw is of the fault's own shape: `guest` hands its fill no value of the round.
		var isTheFixShape: Bool {
			guest.isSendable
		}

		/// Whether the tool refuses the graph: `LiveGuest` would read another round's `pass`, and a type of the app
		/// declares one on the way. The tool that hands `guest` the round's `pass` accepts the graph.
		var isRefused: Bool {
			switch declaring {
			case .nobody:
				false
			case .host, .desk:
				isTheFixShape
			}
		}

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let declaring = random.element(of: Declaring.allCases)
		return Draw(
			seed: seed,
			guest: random.element(of: PlaceForm.allCases),
			host: random.element(of: PlaceForm.allCases),
			rootsBuilderIsSendable: random.percentChance(50),
			doorsBuilderIsSendable: random.percentChance(50),
			declaring: declaring,
			hasDesk: random.percentChance(30) || declaring == .desk,
			readIsOnlyIfAvailable: random.percentChance(30),
			roomsPropertiesAreReversed: random.percentChance(50),
			hostsPropertiesAreReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "label forwarded anew seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`, each after those it depends on, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func type(_ name: String, _ role: GraphFuzzerDrawnType.Role = .plain, fulfilling fulfilled: String? = nil, isReversed: Bool = false, _ properties: [GraphFuzzerDrawnType.Property?] = []) -> String {
			let properties = properties.compactMap(\.self)
			return GraphFuzzerDrawnType(name: "\(prefix)\(name)", role: role, fulfilled: fulfilled.map { "\(prefix)\($0)" }, properties: isReversed ? properties.reversed() : properties).source
		}
		func room(isSendable: Bool) -> GraphFuzzerDrawnType.Property {
			(isSendable ? GraphFuzzerDrawnType.Opening.sendableBuilder : .builder).property("room", "\(prefix)Room")
		}
		let pass = GraphFuzzerDrawnType.Property.instantiated("pass", "\(prefix)Pass")
		let door = GraphFuzzerDrawnType.Property.instantiated("door", "\(prefix)Door")
		return [
			GraphFuzzerDrawnType.module("Library", [
				"public protocol \(prefix)Guest: AnyObject, Sendable {}\n",
				"public protocol \(prefix)Host: AnyObject, Sendable {}\n",
				type("Pass"),
				type("Room", .library, isReversed: draw.roomsPropertiesAreReversed, [.forwarded("pass", "\(prefix)Pass"), draw.guest.property("guest", "\(prefix)Guest", filledBy: "\(prefix)LiveGuest"), draw.host.property("host", "\(prefix)Host", filledBy: "\(prefix)LiveHost")]),
				type("Door", .library, [room(isSendable: draw.doorsBuilderIsSendable)]),
			]),
			GraphFuzzerDrawnType.module("App", [
				type("LiveGuest", fulfilling: "Guest", [draw.readIsOnlyIfAvailable ? .receivedOnlyIfAvailable("pass", "\(prefix)Pass?") : .received("pass", "\(prefix)Pass")]),
				type("LiveHost", fulfilling: "Host", isReversed: draw.hostsPropertiesAreReversed, [draw.declaring == .host ? pass : nil, draw.hasDesk ? .instantiated("desk", "\(prefix)Desk") : door]),
				draw.hasDesk ? type("Desk", isReversed: draw.hostsPropertiesAreReversed, [draw.declaring == .desk ? pass : nil, door]) : nil,
				type("Root", .root, [room(isSendable: draw.rootsBuilderIsSendable)]),
			].compactMap(\.self), dependencies: ["Library"]),
		]
	}

	/// The probe of `draw`'s graph: whether `guest` reads the round's `pass`, in each of three rounds.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let next = "\(draw.host.step("host")) as! \(prefix)LiveHost)\(draw.hasDesk ? ".desk" : "").door.roomBuilder"
		return [GraphFuzzerTemplateDraw.ProbePath(
			name: "three rounds",
			expression: """
			{ () -> String in
				let root = \(prefix)Root()
				let passes = [\(prefix)Pass(), \(prefix)Pass(), \(prefix)Pass()]
				let first = root.roomBuilder.instantiate(passes[0])
				let second = (first\(next).instantiate(passes[1])
				let third = (second\(next).instantiate(passes[2])
				return withExtendedLifetime((root, first, second, third)) {
					[first, second, third].map { room in
						let read: \(prefix)Pass? = (room\(draw.guest.step("guest")) as! \(prefix)LiveGuest).pass
						return read.map { read in passes.firstIndex { $0 === read }.map { "\\($0 + 1)" } ?? "another" } ?? "nil"
					}.joined(separator: " ")
				}
			}()
			""",
			expected: "1 2 3",
		)]
	}
}
