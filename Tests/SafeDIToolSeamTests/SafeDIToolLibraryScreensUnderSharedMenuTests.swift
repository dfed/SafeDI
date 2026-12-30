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
import Testing
@testable import SafeDIToolTestSupport

/// Screens that lead back to one another, each a library type of its own module, of which some build a `Menu` from a shared
/// module that opens the home screen too.
struct SafeDIToolLibraryScreensUnderSharedMenuTests: ~Copyable {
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

	/// `Profile` holds a builder of `Home` and builds a `Menu` that holds one as well. Only the `Menu`’s stands on the way that
	/// SafeDI follows last, and an error that named it alone would send its reader to one of the two places.
	@Test(arguments: [false, true])
	mutating func generate_namesProfileAndMenu_whenBothDeclareTheBuilderOfHomeThatTheBannerReceives(reversed: Bool) async {
		let modules = Self.app(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			let place = "the builder for `Home`’s `newsBuilder: ErasedInstantiator<(), any Newsing>` (`newsBuilder` of `news_NewsingBuilder`) and the call by which `Home` instantiates `Home` again (`homeBuilder`)"
			return """
			\(fixtures["App"]!["AppBanner.swift"]):14:5: error: `AppBanner` receives `homeBuilder: ErasedInstantiator<(), any Homing>?`, which `Menu` declares between \(place) and `Profile` declares between \(place), but that call passes the builder on as module `Screens` fills it, which cannot hand it `Menu`’s and `Profile`’s values. Declare `@Received(onlyIfAvailable: true) let homeBuilder: ErasedInstantiator<(), any Homing>?` on `Home`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `News` in module `HomeScreen` or a module it lists among its SafeDI dependencies.
			\(fixtures["ProfileScreen"]!["Profile.swift"]):\(reversed ? 12 : 11):5: note: `Profile` declares `homeBuilder: ErasedInstantiator<(), any Homing>` here.
			\(fixtures["Shared"]!["Menu.swift"]):9:5: note: `Menu` declares `homeBuilder: ErasedInstantiator<(), any Homing>` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Home` opens the `News`, which open a `Profile`, which leads back to `Home` itself and through the `Menu`. The app fills
	/// the banner of the `News` with a type that receives the builder of `Home`.
	private static func app(reversed: Bool) -> [ModuleFixture] {
		func builder(of type: String, filling fulfilledType: String) -> String {
			"@Instantiated(fulfilledByType: \"\(type)\") let \(type.prefix(1).lowercased())\(type.dropFirst())Builder: ErasedInstantiator<(), any \(fulfilledType)>"
		}
		func module(_ name: String, dependencies: [String], _ types: String...) -> ModuleFixture {
			ModuleFixture(name: name, packageName: "Shop", swiftFileContent: [
				dependencies.map { "import \($0)\n" }.joined() + "\n" + types.joined(separator: "\n"),
			], dependencies: dependencies)
		}
		func screen(_ name: String, fulfilling type: String, _ declarations: [String]) -> String {
			seamFixtureType(named: name, isSeam: true, isFinalClass: true, declarations: reversed ? declarations.reversed() : declarations, conformances: ", \(type)")
		}
		let screenModules = ["Base", "Shared", "NewsScreen", "ProfileScreen", "HomeScreen"]
		return [
			module("Base", dependencies: [], ["Homing", "Newsing", "Profiling", "Banner"].map { "public protocol \($0): AnyObject {}" }.joined(separator: "\n")),
			module("Shared", dependencies: ["Base"], seamFixtureType(named: "Menu", isFinalClass: true, declarations: [builder(of: "Home", filling: "Homing")])),
			module("NewsScreen", dependencies: ["Base", "Shared"], screen("News", fulfilling: "Newsing", [
				builder(of: "Profile", filling: "Profiling"),
				"@Instantiated(onlyIfAvailable: true) let banner: (any Banner)?",
			])),
			module("ProfileScreen", dependencies: ["Base", "Shared"], screen("Profile", fulfilling: "Profiling", [
				builder(of: "Home", filling: "Homing"),
				"@Instantiated let menu: Menu",
			])),
			module("HomeScreen", dependencies: ["Base"], screen("Home", fulfilling: "Homing", [builder(of: "News", filling: "Newsing")])),
			module("Screens", dependencies: screenModules, seamFixtureType(named: "Entry", isSeam: true, isFinalClass: true, declarations: [
				"@Instantiated(fulfilledByType: \"Home\") let home: any Homing",
			])),
			module(
				"App",
				dependencies: screenModules + ["Screens"],
				"""
				@Instantiable(fulfillingAdditionalTypes: [Banner.self])
				public final class AppBanner: Instantiable, Banner {
				    public init(homeBuilder: ErasedInstantiator<(), any Homing>?) {
				        self.homeBuilder = homeBuilder
				    }

				    @Received(onlyIfAvailable: true) let homeBuilder: ErasedInstantiator<(), any Homing>?
				}
				""",
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let entry: Entry"]),
			),
		]
	}
}
