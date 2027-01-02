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

/// A draw of a library type that declares a place beside a property that leads back to the type itself through another library,
/// where the app’s type at the place receives that property: the shape of a fault where SafeDI built the place first, as
/// declared, and refused the app. Nothing before the place needs the property, so only the search for what leads to a place
/// nowhere but through the type itself (`BuildsOnEveryWayToPlaces`) puts it first.
///
/// `Library`’s library type `Screen` opens `Frame`, whose place `content` `Middle`’s `Page` fills. `Page` declares the place
/// `badge` and the way back to `Screen`. `Middle`’s library type `Shelf` enters the loop. `App` fills `badge` with
/// `LiveBadge`, which receives the way back. Every type’s name starts with `L<seed>_`, or with `R<seed>_` where the properties
/// are in reverse, so that the comparator compiles many seeds’ apps into one batch.
///
/// The probes read whether `LiveBadge` holds, on the loop’s first page and on the next two, a builder where the way back is one,
/// and `Page`’s own object where it is held by value, and whether what the way back opens holds `Page`’s own plain object where
/// it receives that. A further place opened on that way is read too, where `Screen` has one.
///
/// The axes of the shape matrix the draw draws:
/// - What leads back: drawn (`WayBack`), a builder of `Screen`, a `Screen`, or a type that holds the builder.
/// - Where `Shelf` enters the loop: drawn (`Entrance`), at `Frame`, at `Screen` or at both, in either order.
/// - The wrapper of the loop’s builders: drawn, `Instantiator` and `SendableInstantiator`.
/// - Whether the place is built only if available, and whether `LiveBadge` receives only if available: drawn.
/// - What else `Page` holds: drawn, a type that leads to no place, and a second place, whose fill receives nothing.
/// - Whether the type that holds the way back’s builder receives the type that leads to no place, and whether `Page` declares
///   that one before the way back or after it: drawn.
/// - Whether `Screen` has a place that `Middle` fills with a type whose own place `App` fills, with a type that receives only if
///   available what `Page` holds beside the way back: drawn, so that the way back leads to a place, and hands it a value.
/// - Declaration order: each type’s properties as drawn, with the place before the way back, and in reverse.
/// - Two parents: always. `Shelf` builds the type at which it enters the loop, and a type of the loop builds it too.
///
/// Cells not drawn, each with its reason:
/// - A way back held by value behind a `SendableInstantiator`: the `@Sendable` function can’t hand on a plain class.
/// - The SwiftPM plugin’s integration: a library’s stored file is read the same way under both, and other draws run both.
/// - That place of `Screen` where `Shelf` enters the loop at `Frame` too: SafeDI refuses the app in one of the two property
///   orders, since `Page` then holds two properties that lead to places.
/// - That place behind a `SendableInstantiator`: the `@Sendable` function can’t hand on a plain class.
/// - A mock: a public mock keeps the declared order (`BuildsOnEveryWayToPlaces`).
/// - A lazy value on the way: `GraphFuzzerLoopThroughAnotherLibraryDraw` draws a lazy place in such a loop.
enum GraphFuzzerPlaceBesideWayBackDraw {
	/// "WayBack!" in ASCII.
	static let randomSeedMask: UInt64 = 0x5761794261636B21

	/// What `Page` holds that leads back to it.
	enum WayBack: CaseIterable, Equatable {
		case builder
		case screen
		case corridor
	}

	/// The types of the loop that `Shelf` holds a builder of, in the order it declares them.
	enum Entrance: CaseIterable, Equatable {
		case frame
		case screen
		case frameThenScreen
		case screenThenFrame
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let wayBack: WayBack
		let entrance: Entrance
		let buildersAreSendable: Bool
		let placeIsOnlyIfAvailable: Bool
		let badgeReadsOnlyIfAvailable: Bool
		let pageHoldsPlainType: Bool
		let pageHoldsSecondPlace: Bool
		let wayBackReadsPlainType: Bool
		let plainTypeIsAfterWayBack: Bool
		let screenHasPlaceThatReadsPlainType: Bool

		var wrapper: String {
			buildersAreSendable ? "SendableInstantiator" : "Instantiator"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let wayBack = random.element(of: WayBack.allCases)
		let entrance = random.element(of: Entrance.allCases)
		let buildersAreSendable = random.percentChance(50) && wayBack == .builder
		let placeIsOnlyIfAvailable = random.percentChance(50)
		let badgeReadsOnlyIfAvailable = random.percentChance(30)
		let holdsPlainType = random.percentChance(50)
		let pageHoldsSecondPlace = random.percentChance(40)
		let wayBackReadsPlainType = random.percentChance(80) && wayBack == .corridor
		let plainTypeIsAfterWayBack = random.percentChance(50)
		let screenHasPlaceThatReadsPlainType = random.percentChance(80) && entrance == .screen && !buildersAreSendable
		let pageHoldsPlainType = holdsPlainType || wayBackReadsPlainType || screenHasPlaceThatReadsPlainType
		return Draw(
			seed: seed,
			wayBack: wayBack,
			entrance: entrance,
			buildersAreSendable: buildersAreSendable,
			placeIsOnlyIfAvailable: placeIsOnlyIfAvailable,
			badgeReadsOnlyIfAvailable: badgeReadsOnlyIfAvailable,
			pageHoldsPlainType: pageHoldsPlainType,
			pageHoldsSecondPlace: pageHoldsSecondPlace,
			wayBackReadsPlainType: wayBackReadsPlainType,
			plainTypeIsAfterWayBack: plainTypeIsAfterWayBack && pageHoldsPlainType,
			screenHasPlaceThatReadsPlainType: screenHasPlaceThatReadsPlainType,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, isReversed: Bool) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "place beside a way back seed \(draw.seed)\(isReversed ? " reversed" : "")", modules: modules(of: draw, isReversed: isReversed), integration: .moduleInfo, probePaths: probePaths(of: draw, isReversed: isReversed))
	}

	/// The probes of `draw`’s app: what `LiveBadge` and what the way back opens hold on each of the loop’s first three pages.
	static func probePaths(of draw: Draw, isReversed: Bool) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		func page(of frame: String) -> String {
			"(\(frame).contentBuilder.instantiate() as! \(prefix)Page)"
		}
		let firstPage = switch draw.entrance {
		case .frame, .frameThenScreen:
			page(of: "\(prefix)Root().shelf.frameEntrance.instantiate()")
		case .screen, .screenThenFrame:
			page(of: "\(prefix)Root().shelf.screenEntrance.instantiate().frameBuilder.instantiate()")
		}
		let nextScreen = switch draw.wayBack {
		case .builder:
			"page.screenBuilder.instantiate()"
		case .screen:
			"page.screen"
		case .corridor:
			"page.corridor.screenBuilder.instantiate()"
		}
		let nextPage = page(of: "\(nextScreen).frameBuilder.instantiate()")
		let (label, type) = wayBack(of: draw, prefix: prefix)
		let isHandedOn = draw.wayBack == .builder ? "wayBack != nil" : "wayBack === page.\(label)"
		return (0..<3).flatMap { round in
			[GraphFuzzerTemplateDraw.ProbePath(
				name: "the way back on page \(round + 1)",
				expression: "{ () -> String in var page = \(firstPage); for _ in 0..<\(round) { page = \(nextPage) }; let badge: (any \(prefix)Badge)? = page.badge; let wayBack: \(type)? = (badge as? \(prefix)LiveBadge)?.\(label); return \(isHandedOn) ? \"handed on\" : \"missing\" }()",
				expected: "handed on",
			)] + (draw.wayBackReadsPlainType ? [GraphFuzzerTemplateDraw.ProbePath(
				name: "the plain type on page \(round + 1)",
				expression: "{ () -> String in var page = \(firstPage); for _ in 0..<\(round) { page = \(nextPage) }; return page.corridor.plain === page.plain ? \"handed on\" : \"another\" }()",
				expected: "handed on",
			)] : []) + (draw.screenHasPlaceThatReadsPlainType ? [GraphFuzzerTemplateDraw.ProbePath(
				name: "the plain type in the screen that page \(round + 1) opens",
				expression: "{ () -> String in var page = \(firstPage); for _ in 0..<\(round) { page = \(nextPage) }; let plain: \(prefix)Plain? = ((\(nextScreen).alcove as! \(prefix)Nook).window as! \(prefix)LiveWindow).plain; return plain === page.plain ? \"handed on\" : \"another\" }()",
				expected: "handed on",
			)] : [])
		}
	}

	/// The modules of `draw`: `Library`, `Middle` above it and `App` above both, with each type’s properties in reverse where
	/// `isReversed`.
	static func modules(of draw: Draw, isReversed: Bool) -> [ModuleFixture] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		func type(_ name: String, isSeam: Bool = false, isRoot: Bool = false, _ declarations: [String]) -> String {
			seamFixtureType(named: "\(prefix)\(name)", isSeam: isSeam, isRoot: isRoot, isFinalClass: true, declarations: isReversed ? declarations.reversed() : declarations)
		}
		func fill(_ name: String, of place: String, _ declarations: [String]) -> String {
			seamFixtureType(named: "\(prefix)\(name)", isFinalClass: true, declarations: isReversed ? declarations.reversed() : declarations, conformances: ", \(prefix)\(place)")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\(place)).self])\n")
		}
		func builder(_ label: String, of type: String) -> String {
			"@Instantiated public let \(label): \(draw.wrapper)<\(prefix)\(type)>"
		}
		func place(_ label: String, _ type: String) -> String {
			draw.placeIsOnlyIfAvailable
				? "@Instantiated(onlyIfAvailable: true) public let \(label): (any \(prefix)\(type))?"
				: "@Instantiated public let \(label): any \(prefix)\(type)"
		}
		let wayBack = wayBack(of: draw, prefix: prefix)
		let frameEntrance = builder("frameEntrance", of: "Frame")
		let screenEntrance = builder("screenEntrance", of: "Screen")
		let entrances = switch draw.entrance {
		case .frame:
			[frameEntrance]
		case .screen:
			[screenEntrance]
		case .frameThenScreen:
			[frameEntrance, screenEntrance]
		case .screenThenFrame:
			[screenEntrance, frameEntrance]
		}
		let plain = "@Instantiated public let plain: \(prefix)Plain"
		let library = [
			"import SafeDI",
			"public protocol \(prefix)Content {}",
			"public protocol \(prefix)Alcove {}",
			type("Screen", isSeam: true, [builder("frameBuilder", of: "Frame")] + (draw.screenHasPlaceThatReadsPlainType ? ["@Instantiated public let alcove: any \(prefix)Alcove"] : [])),
			type("Frame", ["@Instantiated(fulfilledByType: \"\(prefix)Page\") public let contentBuilder: \(draw.buildersAreSendable ? "Sendable" : "")ErasedInstantiator<(), any \(prefix)Content>"]),
		]
		let middle = [
			"import Library\nimport SafeDI",
			"public protocol \(prefix)Badge {}",
			"public protocol \(prefix)Emblem {}",
			"public protocol \(prefix)Window {}",
			type("Shelf", isSeam: true, entrances),
			fill("Page", of: "Content", [place("badge", "Badge")]
				+ (draw.pageHoldsPlainType && !draw.plainTypeIsAfterWayBack ? [plain] : [])
				+ ["@Instantiated public let \(wayBack.label): \(wayBack.type)"]
				+ (draw.plainTypeIsAfterWayBack ? [plain] : [])
				+ (draw.pageHoldsSecondPlace ? [place("emblem", "Emblem")] : [])),
		]
			+ (draw.pageHoldsPlainType ? [type("Plain", [])] : [])
			+ (draw.wayBack == .corridor ? [type("Corridor", [builder("screenBuilder", of: "Screen")] + (draw.wayBackReadsPlainType ? ["@Received public let plain: \(prefix)Plain"] : []))] : [])
			+ (draw.screenHasPlaceThatReadsPlainType ? [fill("Nook", of: "Alcove", ["@Instantiated public let window: any \(prefix)Window"])] : [])
		let app = [
			"import Library\nimport Middle\nimport SafeDI",
			type("Root", isRoot: true, ["@Instantiated public let shelf: \(prefix)Shelf"]),
			fill("LiveBadge", of: "Badge", [draw.badgeReadsOnlyIfAvailable
					? "@Received(onlyIfAvailable: true) public let \(wayBack.label): \(wayBack.type)?"
					: "@Received public let \(wayBack.label): \(wayBack.type)"]),
		] + (draw.pageHoldsSecondPlace ? [fill("LiveEmblem", of: "Emblem", [])] : [])
			+ (draw.screenHasPlaceThatReadsPlainType ? [fill("LiveWindow", of: "Window", ["@Received(onlyIfAvailable: true) public let plain: \(prefix)Plain?"])] : [])
		return [
			ModuleFixture(name: "Library", packageName: "Shop", swiftFileContentByFilePath: ["Library.swift": library.joined(separator: "\n\n")]),
			ModuleFixture(name: "Middle", packageName: "Shop", swiftFileContentByFilePath: ["Middle.swift": middle.joined(separator: "\n\n")], dependencies: ["Library"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n\n")], dependencies: ["Library", "Middle"]),
		]
	}

	/// The label and the type of what leads back from `Page`.
	private static func wayBack(of draw: Draw, prefix: String) -> (label: String, type: String) {
		switch draw.wayBack {
		case .builder:
			("screenBuilder", "\(draw.wrapper)<\(prefix)Screen>")
		case .screen:
			("screen", "\(prefix)Screen")
		case .corridor:
			("corridor", "\(prefix)Corridor")
		}
	}

	/// What starts the name of each of the app’s types.
	private static func typePrefix(of draw: Draw, isReversed: Bool) -> String {
		"\(isReversed ? "R" : "L")\(draw.seed)_"
	}
}
