import Foundation
import Testing
@testable import SafeDIToolTestSupport

/// Loops of screens as apps have them: a day opens an event, which opens a day again. Every screen is a library type of a
/// feature module that sees only `Base`, one module joins the features, and the app fills the `skin` that a screen holds
/// only if available. So neither a screen’s module nor the joining one can build the screen’s `Skin`, and every round has to be
/// handed the app’s. The first two rounds had it, and later ones were left `nil` without a word.
struct SafeDIToolLibraryScreensOpenEachOtherTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test(arguments: Loop.withSkin, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsScreenTheAppsSkinInEveryRound_whenFeaturesSideBySideOpenEachOther(loop: Loop, isInSecondOrder: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		let app = loop.app(isInSecondOrder: isInSecondOrder)
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: false),
			oneModule: app.oneModule(reversed: false),
			probe: app.probe,
			filesToDelete: &files,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// What a screen, or the type that joins the features, declares.
	struct Screen {
		init(_ name: String, forwarding forwarded: String? = nil, makes made: [String] = [], reads: [String] = [], opens: [String]) {
			self.name = name
			self.forwarded = forwarded
			self.made = made
			self.reads = reads
			self.opens = opens
		}

		let name: String
		/// The property its builder is forwarded, with its type.
		let forwarded: String?
		/// The services it instantiates, and those it receives.
		let made: [String]
		let reads: [String]
		/// The screens that it holds a builder of.
		let opens: [String]
	}

	struct Loop: CustomTestStringConvertible {
		init(_ name: String, of screens: [Screen], joinedBy joint: Screen, servicesOfApp: [String] = [], servicesOfFeatures: [String] = [], isOnMainActor: Bool = false) {
			self.name = name
			self.screens = screens
			self.joint = joint
			self.servicesOfApp = servicesOfApp
			self.servicesOfFeatures = servicesOfFeatures
			self.isOnMainActor = isOnMainActor
		}

		let name: String
		let screens: [Screen]
		/// The type of the module that sees every feature.
		let joint: Screen
		/// The services that the app’s module fulfills, and those that each stand in a module of their own.
		let servicesOfApp: [String]
		let servicesOfFeatures: [String]
		let isOnMainActor: Bool
		/// The screen that holds the skin.
		var screenWithSkin = ""

		var testDescription: String {
			"\(name), \(screenWithSkin)"
		}

		/// Each loop, once for each of its screens that holds the skin.
		static var withSkin: [Loop] {
			all.flatMap { loop in
				loop.screens.map { screen in
					var loop = loop
					loop.screenWithSkin = screen.name
					return loop
				}
			}
		}

		private static let all = [
			Loop(
				"calendar",
				of: [
					Screen("Day", forwarding: "date: String", makes: ["EventStore"], opens: ["Event"]),
					Screen("Event", forwarding: "eventNumber: Int", reads: ["EventStore"], opens: ["Day"]),
				],
				joinedBy: Screen("Planner", opens: ["Day"]),
				servicesOfFeatures: ["EventStore"],
			),
			Loop(
				"cart",
				of: [
					Screen("Product", forwarding: "productNumber: Int", reads: ["CartModel"], opens: ["CartPage"]),
					Screen("CartPage", reads: ["CartModel"], opens: ["Checkout", "Product"]),
					Screen("Checkout", reads: ["CartModel"], opens: []),
				],
				joinedBy: Screen("Store", makes: ["CartModel"], opens: ["Product"]),
				servicesOfFeatures: ["CartModel"],
			),
			Loop(
				"recipes",
				of: [
					Screen("RecipeList", forwarding: "tag: String", reads: ["RecipeStore"], opens: ["RecipeDetail"]),
					Screen("RecipeDetail", forwarding: "recipeNumber: Int", reads: ["RecipeStore"], opens: ["RecipeList"]),
				],
				joinedBy: Screen("Cookbook", makes: ["RecipeStore"], opens: ["RecipeList"]),
				servicesOfApp: ["RecipeStore"],
			),
			Loop(
				"folders",
				of: [
					Screen("Folder", forwarding: "path: String", reads: ["FileStore"], opens: ["Folder", "Preview"]),
					Screen("Preview", forwarding: "name: String", reads: ["FileStore"], opens: []),
				],
				joinedBy: Screen("Files", makes: ["FileStore"], opens: ["Folder"]),
				servicesOfFeatures: ["FileStore"],
			),
			Loop(
				"login and sign-up",
				of: [
					Screen("Login", reads: ["AccountServer"], opens: ["SignUp"]),
					Screen("SignUp", reads: ["AccountServer"], opens: ["Login"]),
				],
				joinedBy: Screen("Onboarding", makes: ["AccountServer"], opens: ["Login"]),
				servicesOfApp: ["AccountServer"],
			),
			Loop(
				"music on the main actor",
				of: [
					Screen("AlbumModel", forwarding: "albumNumber: Int", reads: ["Player"], opens: ["ArtistModel"]),
					Screen("ArtistModel", forwarding: "artistNumber: Int", reads: ["Player"], opens: ["AlbumModel"]),
				],
				joinedBy: Screen("Browse", makes: ["Player"], opens: ["AlbumModel"]),
				servicesOfApp: ["Player"],
				isOnMainActor: true,
			),
			Loop(
				"profiles and posts",
				of: [
					Screen("ProfileScreen", forwarding: "userNumber: Int", reads: ["Server"], opens: ["PostScreen"]),
					Screen("PostScreen", forwarding: "postName: String", reads: ["Server", "userNumber: Int"], opens: ["ProfileScreen"]),
				],
				joinedBy: Screen("Social", makes: ["Server"], opens: ["ProfileScreen"]),
				servicesOfApp: ["Server"],
			),
			Loop(
				"paywall",
				of: [
					Screen("Story", forwarding: "storyNumber: Int", reads: ["Purchases"], opens: ["Paywall"]),
					Screen("Paywall", reads: ["Purchases"], opens: ["Story", "Terms"]),
					Screen("Terms", opens: ["Paywall"]),
				],
				joinedBy: Screen("Magazine", makes: ["Purchases"], opens: ["Story"]),
				servicesOfFeatures: ["Purchases"],
			),
			Loop(
				"expired session",
				of: [
					Screen("Dashboard", opens: ["SignIn"]),
					Screen("SignIn", opens: ["Dashboard"]),
				],
				joinedBy: Screen("Shell", opens: ["Dashboard"]),
			),
			Loop(
				"settings everywhere",
				of: [
					Screen("Inbox", reads: ["Session"], opens: ["Letter", "SettingsPage"]),
					Screen("Letter", forwarding: "letterNumber: Int", reads: ["Session"], opens: ["SettingsPage"]),
					Screen("SettingsPage", reads: ["Session"], opens: ["Help", "Inbox"]),
					Screen("Help", opens: ["SettingsPage"]),
				],
				joinedBy: Screen("Mail", makes: ["Session"], opens: ["Inbox"]),
				servicesOfFeatures: ["Session"],
			),
			Loop(
				"tabs",
				of: [
					Screen("HomeTab", reads: ["Session"], opens: ["SearchTab", "ProfileTab"]),
					Screen("SearchTab", reads: ["Session"], opens: ["HomeTab"]),
					Screen("ProfileTab", reads: ["Session"], opens: ["HomeTab"]),
				],
				joinedBy: Screen("TabBar", makes: ["Session"], opens: ["HomeTab", "SearchTab", "ProfileTab"]),
				servicesOfFeatures: ["Session"],
			),
			Loop(
				"followers",
				of: [
					Screen("UserPage", forwarding: "userNumber: Int", makes: ["Server"], opens: ["FollowerList"]),
					Screen("FollowerList", reads: ["userNumber: Int", "Server"], opens: ["UserPage"]),
				],
				joinedBy: Screen("Community", opens: ["UserPage"]),
				servicesOfApp: ["Server"],
			),
		]

		/// The app, with its properties in one of two orders. In both a screen makes a service before it holds the builder of the
		/// screen that receives it, which SafeDI requires.
		func app(isInSecondOrder: Bool) -> LibraryOwnTreeApp {
			LibraryOwnTreeApp(name: "side-by-side", text: text(isInSecondOrder: isInSecondOrder), openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true)
		}

		private func text(isInSecondOrder: Bool) -> String {
			let features = servicesOfFeatures.map { type("Shared\($0)", isLibraryType: true, fulfilling: $0, []) }
				+ screens.map { type($0.name, isLibraryType: true, fulfilling: "\($0.name)Protocol", declarations(of: $0, isInSecondOrder: isInSecondOrder)) }
			let modules = features.enumerated().map { "// module: Feature\($0) package: shop\nimport Base\n\($1)" }
			let imports = "import Base\n" + features.indices.map { "import Feature\($0)\n" }.joined()
			return """
			// module: Base package: shop
			\((screens.map { "\($0.name)Protocol" } + servicesOfFeatures + servicesOfApp + ["Skin"]).map { "public protocol \($0): AnyObject, Sendable {}" }.joined(separator: "\n"))
			\(modules.joined(separator: "\n"))
			// module: Joined package: shop
			\(imports)\(type(joint.name, isLibraryType: true, declarations(of: joint, isInSecondOrder: isInSecondOrder)))
			// module: App package: shop
			\(imports)import Joined
			\(type("DarkSkin", fulfilling: "Skin", []))
			\(servicesOfApp.map { type("Live\($0)", fulfilling: $0, []) }.joined(separator: "\n"))
			\(type("Root", isRoot: true, ["@Instantiated let joint: \(joint.name)"]))
			"""
		}

		private func type(_ name: String, isLibraryType: Bool = false, isRoot: Bool = false, fulfilling type: String? = nil, _ declarations: [String]) -> String {
			SafeDIToolLibraryLoopInsideLoopTests.Loops.type(name, isLibraryType: isLibraryType, isRoot: isRoot, conformance: type, fulfilling: type, declarations)
				.replacingOccurrences(of: "\npublic final class", with: isOnMainActor && type != "Skin" && !servicesOfApp.contains(type ?? "") ? "\n@MainActor public final class" : "\npublic final class")
		}

		private func declarations(of screen: Screen, isInSecondOrder: Bool) -> [String] {
			func declaration(_ property: String) -> String {
				property.contains(": ") ? property : "\(property.prefix(1).lowercased() + property.dropFirst()): any \(property)"
			}
			let skin = screen.name == screenWithSkin ? ["@Instantiated(onlyIfAvailable: true) let skin: (any Skin)?"] : []
			let forwarded = [screen.forwarded].compactMap(\.self).map { "@Forwarded let \($0)" }
			let made = screen.made.map { "@Instantiated let \(declaration($0))" }
			let reads = screen.reads.map { "@Received let \(declaration($0))" }
			let builders = screen.opens.map { name in
				let forwardedType = screens.first { $0.name == name }?.forwarded?.components(separatedBy: ": ")[1] ?? "()"
				let label = "\(name.prefix(1).lowercased() + name.dropFirst())Builder"
				return "@Instantiated(fulfilledByType: \"\(name)\") let \(label): ErasedInstantiator<\(forwardedType), any \(name)Protocol>"
			}
			let groups = isInSecondOrder ? [made, Array(builders.reversed()), reads, forwarded, skin] : [skin, forwarded, made, reads, builders]
			return groups.flatMap(\.self)
		}
	}
}
