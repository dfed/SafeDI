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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of two library screens that open each other from modules side by side, one
/// of them with a place that is built only if available, beneath a scene with a dependency tree of its own. The scene’s own code has
/// no way to the place in a later round, which matters only where a module fills the place. SafeDI once refused the scene’s module
/// for it, so that no app could be built above it, although no module filled the place and `nil` was right in every round.
///
/// `Base` declares the protocols. `Posts`’ `PostScreen` opens its author’s profile, and `Profiles`’ `ProfileScreen` opens a post and
/// has the place `banner`. `Homes`’ `HomeScreen` holds `Chats`’ `ChatScreen`, which opens the sender’s profile, and, where drawn,
/// `Feeds`’ `FeedScreen`, which opens posts, and a way to a profile of its own. `MainScene` holds the `HomeScreen`, and `Root` the
/// scene. Every type’s name starts with `S<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// What the probe reads: how many profiles of four rounds have a banner, from each way that leads to a first profile. It is all of
/// them where a module fills the place, and none where none does.
///
/// SafeDI refused the scene’s module where the loop’s two builders are plain, `Homes` doesn’t import `Posts`, and a plain builder of
/// `HomeScreen` or `ChatScreen` opens a profile beside a `FeedScreen` or a `Sendable` builder. The draw draws most graphs so.
///
/// The axes of the shape matrix the draw draws:
/// - Which module fills the place: drawn (`Filler`), none in half of the draws.
/// - How `ProfileScreen` opens a post, and how `PostScreen` and `ChatScreen` open a profile: drawn, one by one, by a plain and by a
///   `Sendable` builder.
/// - Whether there is a `FeedScreen`, and whether `HomeScreen` opens a profile itself: drawn.
/// - Whether `Homes` imports `Posts`, one of the loop’s two modules: drawn. It always imports the other.
/// - How `Root` holds the scene: drawn (`Hold`).
/// - Whether the scene stands in a module beneath the app’s: drawn where nobody or the scene’s module fills the place.
/// - Declaration order of every type’s properties: drawn.
/// - Build tool: drawn (`BuildTool`).
///
/// Cells not drawn, each with its reason:
/// - A required place: the scene’s own module is refused whatever stands above it, which
///   `SafeDIToolLibraryPlaceNobodyFillsTests` tests.
/// - A `Banner` that reads a value of its round: `GraphFuzzerLampMadeOnLoopDraw` and `GraphFuzzerSideBySideModulesDraw` draw those.
/// - A library type that fills another one’s place, with an optional place beneath it: `GraphFuzzerPlaceNothingCanFillDraw`.
/// - A mock: `mock()` takes the place as a parameter of its own, which `SafeDIToolLibraryPlaceNobodyFillsTests` tests.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerPlaceNobodyFillsDraw {
	/// "NoFiller" in ASCII.
	static let randomSeedMask: UInt64 = 0x4E6F46696C6C6572

	/// The module that declares the type which fills the place.
	enum Filler: CaseIterable {
		case nobody
		case moduleOfScene
		/// A module between the scene’s and the app’s that sees neither of the loop’s modules.
		case moduleBetween
		case app
	}

	/// How `Root` holds the scene.
	enum Hold: CaseIterable {
		case value
		case lazy
		case instantiator
	}

	/// The build tool whose form the graph is generated in.
	enum BuildTool: CaseIterable {
		/// The plugin’s run reads the source files of every module beneath.
		case swiftPackageManager
		/// The rule hands a run the module info of every module beneath, and says which of them the module imports.
		case bazel
		/// The script hands a run the module info of the modules that it imports.
		case tuist
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let filler: Filler
		let opensPostAsSendable: Bool
		let opensAuthorAsSendable: Bool
		let opensSenderAsSendable: Bool
		let hasFeed: Bool
		let homeOpensProfile: Bool
		let homeSeesPosts: Bool
		let scene: Hold
		let isSceneBeneathApp: Bool
		let isReversed: Bool
		let buildTool: BuildTool
	}

	/// Which modules a graph of a draw has.
	enum Tree {
		/// The modules that the draw’s description names.
		case production
		/// One module declares all of the types, none of them a library’s.
		case oneModule
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let filler: Filler = random.percentChance(50) ? .nobody : random.element(of: [.moduleOfScene, .moduleBetween, .app])
		return Draw(
			seed: seed,
			filler: filler,
			opensPostAsSendable: random.percentChance(15),
			opensAuthorAsSendable: random.percentChance(15),
			opensSenderAsSendable: random.percentChance(50),
			hasFeed: random.percentChance(50),
			homeOpensProfile: random.percentChance(75),
			homeSeesPosts: random.percentChance(15),
			scene: random.element(of: Hold.allCases),
			isSceneBeneathApp: random.percentChance(67) || filler == .moduleBetween || filler == .app,
			isReversed: random.percentChance(50),
			buildTool: random.element(of: BuildTool.allCases),
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, as tree: Tree = .production) -> GraphFuzzerTemplateOracle.Graph {
		let integration: MultiModuleIntegration = switch draw.buildTool {
		case .swiftPackageManager: .swiftPackagePlugin
		case .bazel, .tuist: .moduleInfo
		}
		return GraphFuzzerTemplateOracle.Graph(
			name: "place nobody fills seed \(draw.seed)\(nameSuffix(of: tree))",
			modules: modules(of: draw, as: tree),
			integration: integration,
			isToldOfModulesBeneath: draw.buildTool == .bazel,
			probePaths: probePaths(of: draw, as: tree),
		)
	}

	/// The modules of `draw`, each after those that it imports.
	static func modules(of draw: Draw, as tree: Tree = .production) -> [ModuleFixture] {
		let prefix = typePrefix(of: draw, as: tree)
		func library(fulfilling type: String?) -> String {
			let arguments = [
				tree == .production ? "generateDependencyTree: true" : nil,
				type.map { "fulfillingAdditionalTypes: [(any \(prefix)\($0)).self]" },
			].compactMap(\.self)
			return arguments.isEmpty ? "@Instantiable" : "@Instantiable(\(arguments.joined(separator: ", ")))"
		}
		func declaration(of type: String, macro: String, fulfilling protocolName: String? = nil, _ members: [Member] = []) -> String {
			let members = draw.isReversed ? members.reversed() : members
			return """
			\(macro)
			public final class \(prefix)\(type): Instantiable\(protocolName.map { ", \(prefix)\($0)" } ?? ""), @unchecked Sendable {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func screen(_ type: String, fulfilling protocolName: String, _ members: [Member]) -> String {
			declaration(of: type, macro: library(fulfilling: protocolName), fulfilling: protocolName, members)
		}
		func opened(_ label: String, _ protocolName: String, by type: String, isSendable: Bool) -> Member {
			Member(
				attribute: "@Instantiated(fulfilledByType: \"\(prefix)\(type)\")",
				label: label,
				type: "\(isSendable ? "SendableErasedInstantiator" : "ErasedInstantiator")<(), any \(prefix)\(protocolName)>",
			)
		}
		func held(_ label: String, _ protocolName: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: "any \(prefix)\(protocolName)")
		}
		let base = ["Banner", "Chat", "Feed", "Home", "Post", "Profile"].map { "public protocol \(prefix)\($0): AnyObject, Sendable {}\n" }
		let posts = [screen("PostScreen", fulfilling: "Post", [
			opened("author", "Profile", by: "ProfileScreen", isSendable: draw.opensAuthorAsSendable),
		])]
		let profiles = [screen("ProfileScreen", fulfilling: "Profile", [
			opened("post", "Post", by: "PostScreen", isSendable: draw.opensPostAsSendable),
			Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "banner", type: "(any \(prefix)Banner)?"),
		])]
		let feeds = [screen("FeedScreen", fulfilling: "Feed", [opened("post", "Post", by: "PostScreen", isSendable: false)])]
		let chats = [screen("ChatScreen", fulfilling: "Chat", [
			opened("sender", "Profile", by: "ProfileScreen", isSendable: draw.opensSenderAsSendable),
		])]
		let homes = [screen("HomeScreen", fulfilling: "Home", [
			draw.hasFeed ? held("feed", "Feed") : nil,
			held("chat", "Chat"),
			draw.homeOpensProfile ? opened("profile", "Profile", by: "ProfileScreen", isSendable: false) : nil,
		].compactMap(\.self))]
		let banner = [declaration(of: "SaleBanner", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Banner).self])", fulfilling: "Banner")]
		let scene = [declaration(of: "MainScene", macro: library(fulfilling: nil), [held("home", "Home")])] + (draw.filler == .moduleOfScene ? banner : [])
		let heldScene = switch draw.scene {
		case .value: "\(prefix)MainScene"
		case .lazy: "LazilyInstantiated<\(prefix)MainScene>"
		case .instantiator: "Instantiator<\(prefix)MainScene>"
		}
		let app = [
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", [Member(attribute: "@Instantiated", label: "scene", type: heldScene)]),
		] + (draw.filler == .app ? banner : [])
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			let imports = (dependencies + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "shop", swiftFileContentByFilePath: ["\(name).swift": ([imports] + content).joined(separator: "\n")], dependencies: dependencies)
		}
		switch tree {
		case .production:
			let screens = ["Base", "Chats"] + (draw.hasFeed ? ["Feeds"] : []) + ["Homes", "Posts", "Profiles"]
			return [
				module("Base", base, dependencies: []),
				module("Posts", posts, dependencies: ["Base"]),
				module("Profiles", profiles, dependencies: ["Base"]),
				draw.hasFeed ? module("Feeds", feeds, dependencies: ["Base"]) : nil,
				module("Chats", chats, dependencies: ["Base"]),
				module("Homes", homes, dependencies: ["Base", "Chats"] + (draw.homeSeesPosts ? ["Posts"] : []) + ["Profiles"]),
				draw.isSceneBeneathApp ? module("Scenes", scene, dependencies: screens) : nil,
				draw.filler == .moduleBetween ? module("Sales", banner, dependencies: ["Base", "Scenes"]) : nil,
				module(
					"App",
					draw.isSceneBeneathApp ? app : scene + app,
					dependencies: screens + (draw.isSceneBeneathApp ? ["Scenes"] : []) + (draw.filler == .moduleBetween ? ["Sales"] : []),
				),
			].compactMap(\.self)
		case .oneModule:
			let content = base + posts + profiles + (draw.hasFeed ? feeds : []) + chats + homes + scene
			return [module("App", content + (draw.filler == .moduleBetween ? banner : []) + app, dependencies: [])]
		}
	}

	/// The probe of `draw`'s graph: every way to a first profile, and four rounds from there.
	static func probePaths(of draw: Draw, as tree: Tree = .production) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, as: tree)
		let scene = switch draw.scene {
		case .value: "root.scene"
		case .lazy: "root.scene.instance"
		case .instantiator: "root.scene.instantiate()"
		}
		func author(of post: String) -> String {
			"(\(post).instantiate() as! \(prefix)PostScreen).author.instantiate()"
		}
		let firstProfiles = [
			"(home.chat as! \(prefix)ChatScreen).sender.instantiate()",
			draw.hasFeed ? author(of: "(home.feed as! \(prefix)FeedScreen).post") : nil,
			draw.homeOpensProfile ? "home.profile.instantiate()" : nil,
		].compactMap(\.self)
		let statements = [
			"let home = \(scene).home as! \(prefix)HomeScreen",
			"let firstProfiles: [any \(prefix)Profile] = [\(firstProfiles.joined(separator: ", "))]",
			"var profiles = [\(prefix)ProfileScreen]()",
			"for firstProfile in firstProfiles { var profile = firstProfile as! \(prefix)ProfileScreen; for _ in 0..<4 { profiles.append(profile); profile = \(author(of: "profile.post")) as! \(prefix)ProfileScreen } }",
			"return \"\\(Set(profiles.compactMap { $0.banner.map(ObjectIdentifier.init) }).count) banners in \\(Set(profiles.map(ObjectIdentifier.init)).count) profiles\"",
		]
		let profileCount = firstProfiles.count * 4
		return [
			GraphFuzzerTemplateDraw.ProbePath(
				name: "the banners of four rounds",
				expression: "{ (root: \(prefix)Root) -> String in \(statements.joined(separator: "; ")) }(\(prefix)Root())",
				expected: "\(draw.filler == .nobody ? 0 : profileCount) banners in \(profileCount) profiles",
			),
		]
	}

	/// What starts the name of each of the graph's types.
	private static func typePrefix(of draw: Draw, as tree: Tree) -> String {
		switch tree {
		case .production: "S\(draw.seed)_"
		case .oneModule: "M\(draw.seed)_"
		}
	}

	/// What a graph’s name says of its tree.
	private static func nameSuffix(of tree: Tree) -> String {
		switch tree {
		case .production: ""
		case .oneModule: " in one module"
		}
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
