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

/// A draw of a builder held beside a place of a library, where the fill of the place reads a value that the builder doesn’t
/// need: the shape of two faults. The builder’s closure captured the whole level, and with it the fill’s value, so that an
/// app that kept the builder kept the value alive. The repair of that first moved a level that isn’t `Sendable` into a
/// `Sendable` builder’s closure, which Swift 6 refuses.
///
/// `Library` declares `Token`, and `Row` where it is a library type. `Middle` declares the types that hold `rowBuilder` and
/// the place `gadget` side by side (`Holder`), beneath a type that forwards `token`, and its library type `Home` builds that
/// type with an `Instantiator`. `App` fills `gadget` with `LiveGadget`, which receives `token`. Every type’s name starts
/// with `L<seed>_`, or with `R<seed>_` where the properties are in reverse, so that the comparator compiles many seeds’ apps
/// into one batch.
///
/// The probes build the holder with a token, and read:
/// - whether `rowBuilder` alone keeps the token alive: only where `Row` receives it, not where `Row` forwards one of its own;
/// - whose token the holder’s gadget holds, and the gadget beneath a `Row` that the builder makes, where it has one.
///
/// The axes of the shape matrix the draw draws:
/// - What holds the builder beside the place: drawn, the library type that forwards the token, a type beneath a forwarding
///   one, and a type that fills a place of another library’s type, whose level is a struct of builders.
/// - What the builder makes: drawn, a type of `Middle`, a library type of `Library` with a place `Middle` fills, and that
///   library type where the fill holds a builder of it again.
/// - The builder’s wrapper, and whether the app’s types are `Sendable`: drawn.
/// - How the place’s fill reads the token: drawn, required or only if available.
/// - Whether `Row` forwards a token of its own, and whether the types beneath it have the same place: drawn.
/// - Declaration order: each type’s properties as drawn and in reverse.
/// - Two parents: in part of the graphs. Where the fill holds the library type’s builder again, `Holder` and `DefaultBadge`
///   both build `Row`.
///
/// Cells not drawn, each with its reason:
/// - A `Row` that receives the token beneath a `SendableInstantiator`: SafeDI refuses the app where a fill beneath the builder
///   reads the token, and Swift refuses the capture of a token that isn’t `Sendable`.
/// - `Sendable` types beside a plain `Instantiator`: the wrapper alone decides which family of levels a builder takes.
/// - The SwiftPM plugin’s integration, a mock and a lazy wrapper: other draws run them, and neither reaches this closure.
///
/// Cost: the ordinary suite judges 52 seeds (`SafeDIToolGraphFuzzerBuilderBesidePlaceDrawTests`), with its other tests
/// in less than 90 s of processor time in a debug build.
enum GraphFuzzerBuilderBesidePlaceDraw {
	/// "KeepLess" in ASCII.
	static let randomSeedMask: UInt64 = 0x4B6565704C657373

	/// From this seed on, every graph has a type that fills a place and holds a `Sendable` builder, which few seeds before draw,
	/// of each type a builder makes in turn.
	static let firstSeedOfSendableFills = 40

	/// What holds the builder beside the place.
	enum Holder: CaseIterable, Equatable {
		case libraryType
		case typeBeneathLibraryType
		case fillOfAnotherLibrary
	}

	/// What the builder makes.
	enum Built: CaseIterable, Equatable {
		case ownType
		case libraryType
		case libraryTypeBuiltAgain
	}

	/// The builder’s wrapper.
	enum Wrapper: CaseIterable, Equatable {
		case instantiator
		case sendableInstantiator
		/// A `SendableInstantiator` in an app whose types are all `Sendable`.
		case sendableInstantiatorOfSendableTypes
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let holder: Holder
		let built: Built
		let wrapper: Wrapper
		let rowForwardsToken: Bool
		/// Whether the types beneath the builder have a place whose fill reads the token.
		let rowReadsToken: Bool
		/// Whether the place’s fill reads the token only if it is available. It always is.
		let gadgetReadsOnlyIfAvailable: Bool
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		var holder = random.element(of: Holder.allCases)
		var built = random.element(of: Built.allCases)
		var wrapper = random.percentChance(50) ? Wrapper.instantiator : random.element(of: [.sendableInstantiator, .sendableInstantiatorOfSendableTypes])
		if let index = Int(exactly: seed)?.advanced(by: -firstSeedOfSendableFills), index >= 0 {
			holder = .fillOfAnotherLibrary
			wrapper = index.isMultiple(of: 2) ? .sendableInstantiator : .sendableInstantiatorOfSendableTypes
			built = Built.allCases[index / 2 % Built.allCases.count]
		}
		return Draw(
			seed: seed,
			holder: holder,
			built: built,
			wrapper: wrapper,
			rowForwardsToken: wrapper != .instantiator || random.percentChance(70),
			rowReadsToken: built == .libraryTypeBuiltAgain || random.percentChance(70),
			gadgetReadsOnlyIfAvailable: random.percentChance(50),
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, isReversed: Bool) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "builder beside a place seed \(draw.seed)\(isReversed ? " reversed" : "")", modules: modules(of: draw, isReversed: isReversed), integration: .moduleInfo, probePaths: probePaths(of: draw, isReversed: isReversed))
	}

	/// The probes of `draw`’s app.
	static func probePaths(of draw: Draw, isReversed: Bool) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		let holder = switch draw.holder {
		case .libraryType:
			"\(prefix)Root().home.screenBuilder.instantiate(token)"
		case .typeBeneathLibraryType:
			"\(prefix)Root().home.screenBuilder.instantiate(token).holder"
		case .fillOfAnotherLibrary:
			"(\(prefix)Root().home.innerBuilder.instantiate(token).widget as! \(prefix)Holder)"
		}
		let gadget = "gadget as! \(prefix)LiveGadget).token"
		let beneathRow = switch draw.built {
		case .ownType:
			"(row.\(gadget)"
		case .libraryType, .libraryTypeBuiltAgain:
			"((row.badge as! \(prefix)DefaultBadge).\(gadget)"
		}
		return [
			GraphFuzzerTemplateDraw.ProbePath(
				name: "token beside a kept builder",
				expression: "{ () -> String in weak var kept: \(prefix)Token?; func makeBuilder() -> Any { let token = \(prefix)Token(); kept = token; return \(holder).rowBuilder }; let builder = makeBuilder(); return withExtendedLifetime(builder) { kept == nil ? \"released\" : \"alive\" } }()",
				expected: draw.rowForwardsToken ? "released" : "alive",
			),
			GraphFuzzerTemplateDraw.ProbePath(
				name: "token of the holder’s gadget",
				expression: "{ () -> String in let token = \(prefix)Token(); return (\(holder).\(gadget) === token ? \"the token handed in\" : \"another token\" }()",
				expected: "the token handed in",
			),
		] + (draw.rowReadsToken ? [
			GraphFuzzerTemplateDraw.ProbePath(
				name: "token of the gadget beneath the builder",
				expression: "{ () -> String in let token = \(prefix)Token(); let rowToken = \(prefix)Token(); let row = \(holder).rowBuilder.instantiate(\(draw.rowForwardsToken ? "rowToken" : "")); let read = \(beneathRow); return read === token ? \"the holder’s token\" : read === rowToken ? \"the row’s token\" : \"another token\" }()",
				expected: draw.rowForwardsToken ? "the row’s token" : "the holder’s token",
			),
		] : [])
	}

	/// The modules of `draw`: `Library`, `Middle` above it and `App` above both, with each type’s properties in reverse where
	/// `isReversed`.
	static func modules(of draw: Draw, isReversed: Bool) -> [ModuleFixture] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		let sendable = switch draw.wrapper {
		case .instantiator, .sendableInstantiator:
			""
		case .sendableInstantiatorOfSendableTypes:
			", Sendable"
		}
		let wrapper = switch draw.wrapper {
		case .instantiator:
			"Instantiator"
		case .sendableInstantiator, .sendableInstantiatorOfSendableTypes:
			"SendableInstantiator"
		}
		func type(_ name: String, isSeam: Bool = false, isRoot: Bool = false, conformances: String = "", _ declarations: [String]) -> String {
			seamFixtureType(named: "\(prefix)\(name)", isSeam: isSeam, isRoot: isRoot, isFinalClass: true, declarations: isReversed ? declarations.reversed() : declarations, conformances: conformances)
		}
		func fill(_ name: String, of place: String, _ declarations: [String]) -> String {
			type(name, conformances: ", \(prefix)\(place)\(sendable)", declarations)
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\(place)).self])\n")
		}
		func placeProtocol(_ name: String) -> String {
			"public protocol \(prefix)\(name): AnyObject\(sendable) {}"
		}
		let gadget = "@Instantiated public let gadget: any \(prefix)Gadget"
		let trinket = "@Instantiated public let trinket: any \(prefix)Trinket"
		let forwardedToken = "@Forwarded public let token: \(prefix)Token"
		let rowBuilder = "@Instantiated public let rowBuilder: \(wrapper)<\(prefix)Row>"
		let rowToken = draw.rowForwardsToken ? forwardedToken : "@Received public let token: \(prefix)Token"
		let placeBeneathRow = draw.rowReadsToken ? gadget : trinket
		let librarysRow = type("Row", isSeam: true, conformances: sendable, [rowToken, "@Instantiated public let badge: any \(prefix)Badge"])
		let (rowOfLibrary, typesBeneathHolder): ([String], [String]) = switch draw.built {
		case .ownType:
			([], [type("Row", conformances: sendable, [rowToken, placeBeneathRow])])
		case .libraryType:
			([librarysRow], [fill("DefaultBadge", of: "Badge", [placeBeneathRow])])
		case .libraryTypeBuiltAgain:
			([librarysRow], [fill("DefaultBadge", of: "Badge", [rowBuilder, placeBeneathRow])])
		}
		let (innerOfLibrary, holders): ([String], [String]) = switch draw.holder {
		case .libraryType:
			([], [
				type("Holder", isSeam: true, [forwardedToken, rowBuilder, gadget]),
				type("Home", isSeam: true, ["@Instantiated public let screenBuilder: Instantiator<\(prefix)Holder>"]),
			])
		case .typeBeneathLibraryType:
			([], [
				type("Holder", [rowBuilder, gadget]),
				type("Screen", [forwardedToken, "@Instantiated public let holder: \(prefix)Holder"]),
				type("Home", isSeam: true, ["@Instantiated public let screenBuilder: Instantiator<\(prefix)Screen>"]),
			])
		case .fillOfAnotherLibrary:
			([type("Inner", isSeam: true, [forwardedToken, "@Instantiated public let widget: any \(prefix)Widget"])], [
				fill("Holder", of: "Widget", [rowBuilder, gadget]),
				type("Home", isSeam: true, ["@Instantiated public let innerBuilder: Instantiator<\(prefix)Inner>"]),
			])
		}
		let library: [String] = ["import SafeDI", type("Token", conformances: sendable, []), placeProtocol("Badge"), placeProtocol("Widget")] + rowOfLibrary + innerOfLibrary
		let middle: [String] = ["import Library\nimport SafeDI", placeProtocol("Gadget"), placeProtocol("Trinket")] + typesBeneathHolder + holders
		let app = [
			"import Library\nimport Middle\nimport SafeDI",
			fill("LiveGadget", of: "Gadget", [draw.gadgetReadsOnlyIfAvailable ? "@Received(onlyIfAvailable: true) public let token: \(prefix)Token?" : "@Received public let token: \(prefix)Token"]),
			fill("LiveTrinket", of: "Trinket", []),
			type("Root", isRoot: true, ["@Instantiated public let home: \(prefix)Home"]),
		]
		return [
			ModuleFixture(name: "Library", packageName: "Shop", swiftFileContentByFilePath: ["Library.swift": library.joined(separator: "\n\n")]),
			ModuleFixture(name: "Middle", packageName: "Shop", swiftFileContentByFilePath: ["Middle.swift": middle.joined(separator: "\n\n")], dependencies: ["Library"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n\n")], dependencies: ["Library", "Middle"]),
		]
	}

	/// What starts the name of each of the app’s types.
	private static func typePrefix(of draw: Draw, isReversed: Bool) -> String {
		"\(isReversed ? "R" : "L")\(draw.seed)_"
	}
}
