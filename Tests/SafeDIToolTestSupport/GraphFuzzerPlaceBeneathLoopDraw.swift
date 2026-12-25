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
/// fill reads outside a `@Sendable` function: whether SafeDI accepts the app.
///
/// `Library`’s library type `Home` builds `Album`, `Settings` and `Widget`. `Album` and `Photo` build each other, `Settings`
/// builds `Photo`, and `Album` and `Widget` build `Avatar`, which has the place `api`. `Reader` in `App` fills it and reads
/// `tag`. A way into the loop that is met last can build a type in a `@Sendable` function that no way before it did, so a
/// library that tells too little of that way accepts an app it has to refuse, and the fill gets another way’s value.
///
/// Its judge needs no compiler: SafeDI accepts an app or refuses it whatever order each type declares its properties in
/// (`Draw.isReversed`). The values of accepted apps are `GraphFuzzerPlaceOverSeveralWaysDraw`’s to judge.
///
/// The axes of the shape matrix the draw draws:
/// - Without a loop and with one: only with one, which the ways enter at either of its types.
/// - Declaration order: every order of `Home`’s three ways, each type’s properties as drawn and in reverse.
/// - Which types of the ways, and whether the app’s root, declare the value: drawn for each.
/// - How the value is read: drawn, required or only if available.
/// - How the ways are held: drawn, by value, through an instantiator and through a `Sendable` one.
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

	struct Member: Equatable {
		let attribute: String
		let label: String
		let type: String
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let declarers: [Declarer]
		/// `Home`’s ways, in the order it declares them.
		let ways: [Member]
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
		let album = (random.percentChance(80) ? Wrapper.instantiator : .sendableInstantiator).declaration(of: "album", "Album")
		let settings = random.element(of: Wrapper.allCases).declaration(of: "settings", "Settings")
		let widget = (random.percentChance(70) ? Wrapper.sendableInstantiator : .value).declaration(of: "widget", "Widget")
		return Draw(
			seed: seed,
			declarers: declarers,
			ways: random.element(of: [
				[album, settings, widget], [album, widget, settings], [settings, album, widget],
				[settings, widget, album], [widget, album, settings], [widget, settings, album],
			]),
			photoInSettings: random.percentChance(80) ? .sendableInstantiator : .instantiator,
			photoInAlbum: random.percentChance(80) ? .sendableInstantiator : .instantiator,
			albumInPhoto: random.percentChance(80) ? .instantiator : .sendableInstantiator,
			avatarInAlbum: random.element(of: [.value, .instantiator]),
			avatarInWidget: random.element(of: [.value, .instantiator]),
			readIsOnlyIfAvailable: random.percentChance(60),
		)
	}

	/// The modules of `draw`: `Library`, and `App` above it, with each type’s properties in reverse where `isReversed`.
	static func modules(of draw: Draw, isReversed: Bool) -> [ModuleFixture] {
		func type(_ name: String, declaring declarer: Declarer? = nil, macro: String = "@Instantiable", conformances: String = "", _ members: [Member]) -> String {
			let declared = declarer.map(draw.declarers.contains) == true ? [Member(attribute: "@Instantiated", label: "tag", type: "Tag")] : []
			let members = isReversed ? (declared + members).reversed() : declared + members
			return """
			\(macro)
			public final class \(name): Instantiable\(conformances) {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		let library = [
			"import SafeDI\n",
			"public protocol Api: AnyObject {}\n",
			type("Tag", []),
			type("Home", declaring: .home, macro: "@Instantiable(generateDependencyTree: true)", draw.ways),
			type("Settings", declaring: .settings, [draw.photoInSettings.declaration(of: "photo", "Photo")]),
			type("Album", declaring: .album, [draw.avatarInAlbum.declaration(of: "avatar", "Avatar"), draw.photoInAlbum.declaration(of: "photo", "Photo")]),
			type("Photo", declaring: .photo, [draw.albumInPhoto.declaration(of: "album", "Album")]),
			type("Widget", declaring: .widget, [draw.avatarInWidget.declaration(of: "avatar", "Avatar")]),
			type("Avatar", [Member(attribute: "@Instantiated", label: "api", type: "any Api")]),
		]
		let app = [
			"import Library\nimport SafeDI\n",
			type("Reader", macro: "@Instantiable(fulfillingAdditionalTypes: [(any Api).self])", conformances: ", Api", [
				draw.readIsOnlyIfAvailable
					? Member(attribute: "@Received(onlyIfAvailable: true)", label: "tag", type: "Tag?")
					: Member(attribute: "@Received", label: "tag", type: "Tag"),
			]),
			type("Root", declaring: .root, macro: "@Instantiable(isRoot: true)", [Member(attribute: "@Instantiated", label: "home", type: "Home")]),
		]
		return [
			ModuleFixture(name: "Library", packageName: "Shop", swiftFileContentByFilePath: ["Library.swift": library.joined(separator: "\n")]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Library"]),
		]
	}
}
