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

/// A draw of a library whose place several ways lead to, some of them through a loop, where a way may declare the value the
/// fill reads outside a `@Sendable` function: whether SafeDI accepts the app, and which value each fill reads.
///
/// `Library`’s library type `Home` builds `Album`, `Settings` and `Widget`. `Album` and `Photo` build each other, `Settings`
/// builds `Photo`, and `Album` and `Widget` build `Avatar`, which has the place `api`. `Reader` in `App` fills it and reads
/// `tag`. Every type’s name starts with `L<seed>_`, or with `R<seed>_` where the properties are in reverse, so that the
/// comparator compiles many seeds’ apps into one batch.
///
/// A way into the loop that is met last can build a type in a `@Sendable` function that no way before it did, so a library
/// that tells too little of that way accepts an app it has to refuse, and the fill gets another way’s value.
///
/// It has two judges. SafeDI accepts an app or refuses it whatever order each type declares its properties in, which needs
/// no compiler. In an accepted app the fill at the end of each way, and of the loop’s next round, reads the `tag` nearest
/// above it on that way (`probePaths(of:isReversed:)`), which the template’s oracle compares (`GraphFuzzerTemplateOracle`).
///
/// The axes of the shape matrix the draw draws:
/// - Without a loop and with one: only with one, which the ways enter at either of its types.
/// - Declaration order: every order of `Home`’s three ways, each type’s properties as drawn and in reverse.
/// - Which types of the ways, and whether the app’s root, declare the value: drawn for each.
/// - How the value is read: drawn, required or only if available.
/// - How the ways are held: drawn, by value, through an instantiator and through a `Sendable` one.
/// - Two parents: `Photo` always has two, `Album` and `Settings`, and `Avatar` has `Album` and `Widget`.
///
/// Cells not drawn, each with its reason:
/// - An integration through a list of source files: whether SafeDI accepts the app is decided from the same facts, and the
///   draws of later rounds and forwarded values run both integrations.
/// - A mock: `mock()` takes a library type’s places as its own parameters.
///
/// Cost: the ordinary suite judges 80 seeds (`SafeDIToolGraphFuzzerPlaceBeneathLoopDrawTests`), with its other tests
/// about 100 s of processor time in a debug build.
enum GraphFuzzerPlaceBeneathLoopDraw {
	/// "LoopWay" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C6F6F70576179

	/// How a type holds the next one of a way.
	enum Wrapper: CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator

		func declaration(of label: String, _ type: String) -> Member {
			switch self {
			case .value:
				Member(attribute: "@Instantiated", label: label, type: type)
			case .instantiator:
				Member(attribute: "@Instantiated", label: "\(label)Builder", type: "Instantiator<\(type)>")
			case .sendableInstantiator:
				Member(attribute: "@Instantiated", label: "\(label)Builder", type: "SendableInstantiator<\(type)>")
			}
		}

		/// The steps a probe takes from the holder to the type it holds under `label`.
		func step(to label: String) -> String {
			switch self {
			case .value:
				".\(label)"
			case .instantiator, .sendableInstantiator:
				".\(label)Builder.instantiate()"
			}
		}
	}

	/// A type that may declare the value.
	enum Declarer: CaseIterable, Equatable {
		case home
		case settings
		case album
		case photo
		case widget
		case root
	}

	/// A type `Home` builds.
	enum Way: CaseIterable, Equatable {
		case album
		case settings
		case widget
	}

	struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let declarers: [Declarer]
		/// The types `Home` builds, in the order it declares them.
		let ways: [Way]
		let albumInHome: Wrapper
		let settingsInHome: Wrapper
		let widgetInHome: Wrapper
		let photoInSettings: Wrapper
		let photoInAlbum: Wrapper
		let albumInPhoto: Wrapper
		let avatarInAlbum: Wrapper
		let avatarInWidget: Wrapper
		let readIsOnlyIfAvailable: Bool
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		// Weighted to a value that `Settings` alone declares, above a `Sendable` way into the loop.
		let declarers = Declarer.allCases.filter { declarer in
			switch declarer {
			case .settings:
				random.percentChance(70)
			case .root, .widget:
				random.percentChance(40)
			case .album, .home, .photo:
				random.percentChance(10)
			}
		}
		let albumInHome = random.percentChance(80) ? Wrapper.instantiator : .sendableInstantiator
		let settingsInHome = random.element(of: Wrapper.allCases)
		let widgetInHome = random.percentChance(70) ? Wrapper.sendableInstantiator : .value
		return Draw(
			seed: seed,
			declarers: declarers,
			ways: random.element(of: [
				[.album, .settings, .widget], [.album, .widget, .settings], [.settings, .album, .widget],
				[.settings, .widget, .album], [.widget, .album, .settings], [.widget, .settings, .album],
			]),
			albumInHome: albumInHome,
			settingsInHome: settingsInHome,
			widgetInHome: widgetInHome,
			photoInSettings: random.percentChance(80) ? .sendableInstantiator : .instantiator,
			photoInAlbum: random.percentChance(80) ? .sendableInstantiator : .instantiator,
			albumInPhoto: random.percentChance(80) ? .instantiator : .sendableInstantiator,
			avatarInAlbum: random.element(of: [.value, .instantiator]),
			avatarInWidget: random.element(of: [.value, .instantiator]),
			readIsOnlyIfAvailable: random.percentChance(60),
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, isReversed: Bool) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "place beneath a loop seed \(draw.seed)\(isReversed ? " reversed" : "")", modules: modules(of: draw, isReversed: isReversed), integration: .moduleInfo, probePaths: probePaths(of: draw, isReversed: isReversed))
	}

	/// The probes of `draw`’s app: whether the fill at the end of each way holds the `tag` of the nearest type above it on
	/// that way that declares one, and none where no type does.
	static func probePaths(of draw: Draw, isReversed: Bool) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		/// The probe of the fill beneath the last type of `way`, each a type with the steps to it from the one before it.
		func probe(_ name: String, _ way: [(declarer: Declarer, step: String)], avatar: Wrapper) -> GraphFuzzerTemplateDraw.ProbePath {
			let types = [(declarer: Declarer.root, step: "\(prefix)Root()"), (.home, ".home")] + way
			let bindings = types.enumerated().map { index, type in "let type\(index) = \(index == 0 ? "" : "type\(index - 1)")\(type.step)" }
			let nearestDeclarer = types.lastIndex { draw.declarers.contains($0.declarer) }
			return GraphFuzzerTemplateDraw.ProbePath(
				name: name,
				expression: "{ () -> String in \(bindings.joined(separator: "; ")); guard let reader = type\(types.count - 1)\(avatar.step(to: "avatar")).api as? \(prefix)Reader else { return \"no reader\" }; return \(nearestDeclarer.map { "reader.tag === type\($0).tag" } ?? "reader.tag == nil") ? \"the nearest value\" : \"another value\" }()",
				expected: "the nearest value",
			)
		}
		let album = (declarer: Declarer.album, step: draw.albumInHome.step(to: "album"))
		let settings = (declarer: Declarer.settings, step: draw.settingsInHome.step(to: "settings"))
		let widget = (declarer: Declarer.widget, step: draw.widgetInHome.step(to: "widget"))
		let photoOfSettings = (declarer: Declarer.photo, step: draw.photoInSettings.step(to: "photo"))
		let nextRound = [(declarer: Declarer.photo, step: draw.photoInAlbum.step(to: "photo")), (.album, draw.albumInPhoto.step(to: "album"))]
		let albumOfPhoto = (declarer: Declarer.album, step: draw.albumInPhoto.step(to: "album"))
		return [
			probe("album", [album], avatar: draw.avatarInAlbum),
			probe("album built again beneath album", [album] + nextRound, avatar: draw.avatarInAlbum),
			probe("album beneath settings", [settings, photoOfSettings, albumOfPhoto], avatar: draw.avatarInAlbum),
			probe("album built again beneath settings", [settings, photoOfSettings, albumOfPhoto] + nextRound, avatar: draw.avatarInAlbum),
			probe("widget", [widget], avatar: draw.avatarInWidget),
		]
	}

	/// The modules of `draw`: `Library`, and `App` above it, with each type’s properties in reverse where `isReversed`.
	static func modules(of draw: Draw, isReversed: Bool) -> [ModuleFixture] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		func type(_ name: String, declaring declarer: Declarer? = nil, macro: String = "@Instantiable", conformances: String = "", _ members: [Member]) -> String {
			let declared = declarer.map(draw.declarers.contains) == true ? [Member(attribute: "@Instantiated", label: "tag", type: "\(prefix)Tag")] : []
			let members = isReversed ? (declared + members).reversed() : declared + members
			return """
			\(macro)
			public final class \(prefix)\(name): Instantiable\(conformances) {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		let ways = draw.ways.map { way in
			switch way {
			case .album:
				draw.albumInHome.declaration(of: "album", "\(prefix)Album")
			case .settings:
				draw.settingsInHome.declaration(of: "settings", "\(prefix)Settings")
			case .widget:
				draw.widgetInHome.declaration(of: "widget", "\(prefix)Widget")
			}
		}
		let library = [
			"import SafeDI\n",
			"public protocol \(prefix)Api: AnyObject {}\n",
			type("Tag", conformances: ", Sendable", []),
			type("Home", declaring: .home, macro: "@Instantiable(generateDependencyTree: true)", ways),
			type("Settings", declaring: .settings, [draw.photoInSettings.declaration(of: "photo", "\(prefix)Photo")]),
			type("Album", declaring: .album, [draw.avatarInAlbum.declaration(of: "avatar", "\(prefix)Avatar"), draw.photoInAlbum.declaration(of: "photo", "\(prefix)Photo")]),
			type("Photo", declaring: .photo, [draw.albumInPhoto.declaration(of: "album", "\(prefix)Album")]),
			type("Widget", declaring: .widget, [draw.avatarInWidget.declaration(of: "avatar", "\(prefix)Avatar")]),
			type("Avatar", [Member(attribute: "@Instantiated", label: "api", type: "any \(prefix)Api")]),
		]
		let app = [
			"import Library\nimport SafeDI\n",
			type("Reader", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Api).self])", conformances: ", \(prefix)Api", [
				draw.readIsOnlyIfAvailable
					? Member(attribute: "@Received(onlyIfAvailable: true)", label: "tag", type: "\(prefix)Tag?")
					: Member(attribute: "@Received", label: "tag", type: "\(prefix)Tag"),
			]),
			type("Root", declaring: .root, macro: "@Instantiable(isRoot: true)", [Member(attribute: "@Instantiated", label: "home", type: "\(prefix)Home")]),
		]
		return [
			ModuleFixture(name: "Library", packageName: "Shop", swiftFileContentByFilePath: ["Library.swift": library.joined(separator: "\n")]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Library"]),
		]
	}

	/// What starts the name of each of the app’s types.
	private static func typePrefix(of draw: Draw, isReversed: Bool) -> String {
		"\(isReversed ? "R" : "L")\(draw.seed)_"
	}
}
