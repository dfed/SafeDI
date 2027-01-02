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
import SafeDICore
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// A home feature leads to one library’s comment list in two ways: the article page holds it, and it fills the profile page’s place.
/// Both pages make a theme. The profile page’s place carries its theme to the list, and nothing hands the article page’s on, so
/// the footer that the app gives the list can’t ask for a theme. The home feature’s file tells of one value for each name.
struct SafeDIToolLibraryValueLostOnOneWayTests: ~Copyable {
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

	/// The article’s footer would show the theme of the app’s root without a word.
	@Test(arguments: ["Instantiator<ProfilePage>", "SendableInstantiator<ProfilePage>"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValueThatOneWayDoesNotHandOn_whenPlaceOnOtherWayCarriesOneOfTheSameName(profilePageBuilder: String, isArticleDeclaredFirst: Bool) async {
		let modules = Self.app(profilePageBuilder: profilePageBuilder, isArticleDeclaredFirst: isArticleDeclaredFirst).modules(reversed: false)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):\(Self.line(of: "@Received public let theme: Theme", in: "App", of: modules)):2: error: `AppAdvert` receives `theme: Theme`, which `ArticlePage` builds above `HomeFeature`’s call of `CommentList`, but `HomeFeature` passes the builder for `CommentList`’s `footer: any Footer` (`footer` of `footerBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let theme: Theme` on `CommentList`, so SafeDI hands it to the builder, or move `AppFooter` and the types it instantiates to module `Home` or a module that `Home` lists among its SafeDI dependencies, so `HomeFeature` fills the builder itself.
			\(fixtures["Home"]!["Home.swift"]):\(Self.line(of: "public let theme: Theme", in: "Home", of: modules)):2: note: `ArticlePage` declares `theme: Theme` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// What the error says to do first.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFooterTheThemeOfItsPage_whenCommentListReceivesTheme(isArticleDeclaredFirst: Bool) async throws {
		let app = Self.app(profilePageBuilder: "SendableInstantiator<ProfilePage>", isArticleDeclaredFirst: isArticleDeclaredFirst, commentListReceivesTheme: true)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: false), oneModule: app.oneModule(reversed: false), probe: app.probe, filesToDelete: &files)
	}

	// MARK: Apps

	private static func app(profilePageBuilder: String, isArticleDeclaredFirst: Bool, commentListReceivesTheme: Bool = false) -> LibraryOwnTreeApp {
		let profile = "@Instantiated public let profile: ProfileFeature"
		let article = "@Instantiated public let article: ArticlePage"
		let commentList = (commentListReceivesTheme ? ["@Received public let theme: Theme"] : []) + ["@Instantiated public let footer: any Footer"]
		let modules: [(name: String, imports: [String], types: [String])] = [
			("Base", [], [
				"public protocol Commenting: AnyObject, Sendable {}",
				"public protocol Footer: AnyObject, Sendable {}",
				"public protocol Advert: AnyObject, Sendable {}",
				type("Theme"),
				type("ProfilePage", holding: ["@Instantiated public let theme: Theme", "@Instantiated public let comments: any Commenting"]),
				type("Banner", "generateDependencyTree: true", holding: ["@Instantiated public let advert: any Advert"]),
			]),
			("Comments", ["Base"], [
				type("CommentList", "generateDependencyTree: true, fulfillingAdditionalTypes: [(any Commenting).self]", conformingTo: "Commenting", holding: commentList),
			]),
			("Profile", ["Base"], [
				type("ProfileFeature", "generateDependencyTree: true", holding: ["@Instantiated public let banner: Banner", "@Instantiated public let pageBuilder: \(profilePageBuilder)"]),
			]),
			("Home", ["Base", "Comments", "Profile"], [
				type("ArticlePage", holding: ["@Instantiated public let theme: Theme", "@Instantiated public let comments: CommentList"]),
				type("HomeFeature", "generateDependencyTree: true", holding: isArticleDeclaredFirst ? [article, profile] : [profile, article]),
			]),
			("App", ["Base", "Comments", "Profile", "Home"], [
				type("AppAdvert", "fulfillingAdditionalTypes: [(any Advert).self]", conformingTo: "Advert", holding: ["@Received public let theme: Theme"]),
				type("AppFooter", "fulfillingAdditionalTypes: [(any Footer).self]", conformingTo: "Footer", holding: ["@Instantiated public let banner: Banner"]),
				type("Root", "isRoot: true", holding: ["@Instantiated public let home: HomeFeature", "@Instantiated public let theme: Theme"]),
			]),
		]
		let text = modules.map { module in
			"// module: \(module.name) package: shop\n" + (module.imports.map { "import \($0)" } + ["import SafeDI"] + module.types).joined(separator: "\n")
		}.joined(separator: "\n")
		var app = LibraryOwnTreeApp(name: "comments-on-two-pages", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, openedValues: """
		{
			let root = Root()
			let page = root.home.profile.pageBuilder.instantiate()
			return [root.home.article as Any, page as Any]
		}()
		""")
		app.dependsOnlyOnImports = true
		return app
	}

	private static func type(_ name: String, _ arguments: String = "", conformingTo conformance: String = "", holding declarations: [String] = []) -> String {
		let properties = declarations.map { $0.split(separator: " let ", maxSplits: 1)[1].split(separator: ": ", maxSplits: 1) }
		let parameters = properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", ")
		let assignments = properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")
		return """
		@Instantiable\(arguments.isEmpty ? "" : "(\(arguments))")
		public final class \(name): Instantiable\(conformance.isEmpty ? "" : ", \(conformance)"), @unchecked Sendable {
			public init(\(parameters)) { \(assignments) }
		\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
		}
		"""
	}

	/// The number of the first line of `moduleName`’s file that holds `declaration`.
	private static func line(of declaration: String, in moduleName: String, of modules: [ModuleFixture]) -> Int {
		let content = modules.first { $0.name == moduleName }!.swiftFileContentByFilePath["\(moduleName).swift"]!
		return content.split(separator: "\n", omittingEmptySubsequences: false).firstIndex { $0.contains(declaration) }! + 1
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
