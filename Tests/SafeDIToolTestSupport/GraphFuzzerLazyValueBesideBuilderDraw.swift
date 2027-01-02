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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library’s `actor` that makes a value lazily and opens, through a
/// `SendableInstantiator`, a type that makes its own lazy value of the same type. The `actor` keeps code that reads its value
/// later, so the library shares that value between threads and creates it in place, while the builder’s type still creates its own
/// with a function of the library. SafeDI once left that function out, so the library’s code didn’t compile
/// (`cannot find '__safeDI_coupon' in scope`).
///
/// `Galleries` has the library type `Gallery`, whose place the `actor` `Saved` of `Pages` fills, and `Editor`, which has the place
/// `badge`. `Saved` makes a lazy `Coupon`, holds a `Corner` that receives it and opens the next `Gallery`, and makes `Feed`s, each
/// with a lazy `Coupon` of its own. It may hold an `Editor`, whose place the app may fill with a `Pin`. Every type’s name starts
/// with `S<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// What each probe reads: for the `actor` that the root holds and the one that fills the next `Gallery`, that what receives its
/// coupon has the same one, and that two feeds and the two `actor`s each have a coupon of their own.
///
/// The axes of the shape matrix the draw draws:
/// - Whether the `actor` holds an `Editor`, and how: drawn (`editor`). Only what it holds with an open place keeps code.
/// - What fills the editor’s place: drawn (`Filling`).
/// - Whether the wrapper of either coupon is a `SendableLazilyInstantiated`: both drawn.
/// - The builder that opens the next `Gallery`, and whether a type stands between: drawn.
/// - How the `actor` holds its `Corner`, and the root the `actor`: drawn (`Hold`).
/// - Whether a feed’s coupon is read by a type beneath it, and whether a `Coupon` has a value of its own: drawn.
/// - Declaration order of every type’s properties: drawn.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A lazy way to the next `Gallery`: with no builder on the loop, SafeDI refuses it as a dependency cycle.
/// - A `Saved` that is a class: nothing but an `actor` makes the library share a lazy value in place.
/// - A `Coupon` that isn’t `Sendable`: Swift refuses it, as `SafeDIToolSeamLazyValueSharedWithActorTests` checks.
/// - A mock: it builds the library’s types itself, in one function.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerLazyValueBesideBuilderDraw {
	/// "LazyBesi" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C617A7942657369

	/// How a type holds another that it builds.
	enum Hold: CaseIterable {
		case value
		case lazy
		case instantiator
	}

	/// What fills the editor’s place.
	enum Filling: CaseIterable {
		case nothing
		case pinThatReceivesNothing
		case pinThatReceivesCoupon
		case pinThatReceivesWrapper
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// How the `actor` holds an `Editor`, if it does.
		let editor: Hold?
		let filling: Filling
		let wrapperIsSendable: Bool
		let wrapperOfFeedIsSendable: Bool
		let galleryIsOpenedAsSendable: Bool
		let hasShelf: Bool
		let corner: Hold
		let saved: Hold
		let feedHasRow: Bool
		let couponHasSeal: Bool
		let isReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// Whether the library’s code called the function that SafeDI left out.
		var hasShapeOfFault: Bool {
			editor != nil && !wrapperIsSendable && !galleryIsOpenedAsSendable && !couponHasSeal
		}

		/// The wrapper in which the `actor` holds its coupon.
		var wrapper: String {
			"\(wrapperIsSendable ? "Sendable" : "")LazilyInstantiated<\(typePrefix)Coupon>"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			editor: random.percentChance(80) ? random.element(of: Hold.allCases) : nil,
			filling: random.element(of: Filling.allCases),
			wrapperIsSendable: random.percentChance(20),
			wrapperOfFeedIsSendable: random.percentChance(40),
			galleryIsOpenedAsSendable: random.percentChance(20),
			hasShelf: random.percentChance(40),
			corner: random.element(of: Hold.allCases),
			saved: random.element(of: Hold.allCases),
			feedHasRow: random.percentChance(50),
			couponHasSeal: random.percentChance(20),
			isReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "lazy value beside builder seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Galleries`, `Pages` above it, and `App` above both, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func type(_ name: String, attribute: String = "@Instantiable", kind: String = "public final class", fulfilling place: String? = nil, _ members: [Member] = []) -> String {
			let members = draw.isReversed ? members.reversed() : members
			let sendability = kind == "public actor" ? "" : ", @unchecked Sendable"
			return """
			\(attribute)
			\(kind) \(prefix)\(name): Instantiable\(place.map { ", \(prefix)\($0)" } ?? "")\(sendability) {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func built(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		func held(_ label: String, _ type: String, _ hold: Hold) -> Member {
			built(label, typeHeld(type: "\(prefix)\(type)", as: hold))
		}
		let received = Member(attribute: "@Received", label: "coupon", type: draw.wrapper)
		let wrapperOfFeed = "\(draw.wrapperOfFeedIsSendable ? "Sendable" : "")LazilyInstantiated<\(prefix)Coupon>"
		let nextGallery = built("gallery", "\(draw.galleryIsOpenedAsSendable ? "Sendable" : "")Instantiator<\(prefix)Gallery>")
		let galleries = [
			"public protocol \(prefix)SavedRole: AnyObject, Sendable {}\n",
			"public protocol \(prefix)Badge: AnyObject, Sendable {}\n",
			type("Gallery", [built("saved", "any \(prefix)SavedRole")]),
			type("Editor", [Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "badge", type: "(any \(prefix)Badge)?")]),
		]
		let pages = [
			type("Coupon", draw.couponHasSeal ? [built("seal", "\(prefix)Seal")] : []),
			type("Seal"),
			type("Corner", [draw.hasShelf ? built("shelf", "\(prefix)Shelf") : nextGallery, received]),
			type("Feed", [built("coupon", wrapperOfFeed)] + (draw.feedHasRow ? [built("row", "\(prefix)Row")] : [])),
			type(
				"Saved",
				attribute: "@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any \(prefix)SavedRole).self])",
				kind: "public actor",
				fulfilling: "SavedRole",
				[built("coupon", draw.wrapper), built("feedBuilder", "SendableInstantiator<\(prefix)Feed>"), held("corner", "Corner", draw.corner)]
					+ (draw.editor.map { [held("editor", "Editor", $0)] } ?? []),
			),
		]
			+ (draw.hasShelf ? [type("Shelf", [nextGallery])] : [])
			+ (draw.feedHasRow ? [type("Row", [Member(attribute: "@Received", label: "coupon", type: wrapperOfFeed)])] : [])
		let pin: [Member]? = switch draw.filling {
		case .nothing: nil
		case .pinThatReceivesNothing: []
		case .pinThatReceivesCoupon: [Member(attribute: "@Received", label: "coupon", type: "\(prefix)Coupon")]
		case .pinThatReceivesWrapper: [received]
		}
		let app = [type("Root", attribute: "@Instantiable(isRoot: true)", [held("saved", "Saved", draw.saved)])]
			+ (draw.editor == nil ? [] : pin.map { [type("Pin", attribute: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Badge).self])", fulfilling: "Badge", $0)] } ?? [])
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			let imports = (dependencies + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "\(name.lowercased())package", swiftFileContentByFilePath: ["\(name).swift": ([imports] + content).joined(separator: "\n")], dependencies: dependencies)
		}
		return [
			module("Galleries", galleries, dependencies: []),
			module("Pages", pages, dependencies: ["Galleries"]),
			module("App", app, dependencies: ["Galleries", "Pages"]),
		]
	}

	/// The probe of `draw`’s graph. A `Mirror` reads what an `actor` holds, which Swift lets no code outside of it name.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		func held(_ label: String, _ type: String, _ hold: Hold) -> String {
			read("(held(\"\(label)\", by: saved) as! \(typeHeld(type: "\(prefix)\(type)", as: hold)))", hold)
		}
		let pin: String? = switch draw.filling {
		case .nothing, .pinThatReceivesNothing: nil
		case .pinThatReceivesCoupon: "coupon"
		case .pinThatReceivesWrapper: "coupon.instance"
		}
		let sameCoupons = ["corner.coupon.instance === coupon"]
			+ (draw.feedHasRow ? ["feeds.allSatisfy { $0.row.coupon.instance === $0.coupon.instance }"] : [])
			+ (draw.editor.flatMap { editor in pin.map { ["(\(held("editor", "Editor", editor)).badge as? \(prefix)Pin)?.\($0) === coupon"] } } ?? [])
		let statements = [
			"func held(_ label: String, by object: Any) -> Any { Mirror(reflecting: object).children.first { $0.label == label }!.value }",
			"var saved: any \(prefix)SavedRole = \(read("\(prefix)Root().saved", draw.saved))",
			"var coupons = [\(prefix)Coupon]()",
			"var same = [Bool]()",
			"for _ in 0..<2 { let coupon = (held(\"coupon\", by: saved) as! \(draw.wrapper)).instance; let corner = \(held("corner", "Corner", draw.corner)); let feedBuilder = held(\"feedBuilder\", by: saved) as! SendableInstantiator<\(prefix)Feed>; let feeds = [feedBuilder.instantiate(), feedBuilder.instantiate()]; same += [\(sameCoupons.joined(separator: ", "))]; coupons += [coupon] + feeds.map(\\.coupon.instance); saved = corner.\(draw.hasShelf ? "shelf." : "")gallery.instantiate().saved }",
			"return \"\\(same.count { $0 }) the same, \\(Set(coupons.map(ObjectIdentifier.init)).count) coupons\"",
		]
		return [
			GraphFuzzerTemplateDraw.ProbePath(
				name: "coupons",
				expression: "{ () -> String in \(statements.joined(separator: "; ")) }()",
				expected: "\(2 * sameCoupons.count) the same, 6 coupons",
			),
		]
	}

	/// The type of a property that holds `type` as `hold` says.
	private static func typeHeld(type: String, as hold: Hold) -> String {
		switch hold {
		case .value: type
		case .lazy: "LazilyInstantiated<\(type)>"
		case .instantiator: "Instantiator<\(type)>"
		}
	}

	/// How a probe reads what such a property holds.
	private static func read(_ property: String, _ hold: Hold) -> String {
		switch hold {
		case .value: property
		case .lazy: "\(property).instance"
		case .instantiator: "\(property).instantiate()"
		}
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
