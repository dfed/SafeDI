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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// An app that calls a library and fails for a mistake of its own. A run that read what the library’s file stores throws
/// that error away and runs again computing the library’s signature, so the error has to come out the same both ways, also
/// where the app’s module declares a library type itself.
struct SafeDIToolSeamCallerOwnErrorTests: ~Copyable {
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

	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsAppsOwnUnfulfilledProperty_whenAppCallsLibraryType(declaresLibraryType: Bool, computesLibrarySignature: Bool) async {
		let modules = Self.modules(settingsDeclaration: "@Received let theme: Theme", declaresLibraryType: declaresLibraryType)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["Settings.swift"]):9:5: error: @Received property `theme: Theme` is not @Instantiated or @Forwarded in chain: Root -> Settings. Declare `@Instantiated let theme: Theme` on `Root` or on another type in the chain to fix.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, discardsStoredSeamSignatures: computesLibrarySignature, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsAppsOwnUnfulfilledType_whenAppCallsLibraryType(declaresLibraryType: Bool, computesLibrarySignature: Bool) async {
		let modules = Self.modules(settingsDeclaration: "@Instantiated let theme: any Themed", declaresLibraryType: declaresLibraryType)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["Settings.swift"]):9:5: error: No @Instantiable type or extension fulfills `Themed`, which @Instantiated property `theme: any Themed` instantiates. Decorate `Themed`, or an extension of it, with @Instantiable, or list `Themed` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, discardsStoredSeamSignatures: computesLibrarySignature, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_generatesCodeThatCompiles_whenAppInstantiatesItsOwnProperty(declaresLibraryType: Bool) async throws {
		_ = try await executeSafeDIToolMultiModuleTest(modules: Self.modules(settingsDeclaration: "@Instantiated let theme: Theme", declaresLibraryType: declaresLibraryType), integration: .moduleInfo, compileVerification: .recordingIssues, filesToDelete: &filesToDelete)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The library type `Home`, whose `Screen` holds a place `App` fills, and `App`, whose `Settings` declares
	/// `settingsDeclaration` and which, where `declaresLibraryType`, declares the library type `Panel` over `Home`.
	private static func modules(settingsDeclaration: String, declaresLibraryType: Bool) -> [ModuleFixture] {
		let feature = [
			"public protocol Place {}",
			seamFixtureType(named: "Service", declarations: []),
			seamFixtureType(named: "Screen", declarations: ["@Received let service: Service", "@Instantiated let place: any Place"]),
			seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated let service: Service", "@Instantiated let screen: Screen"]),
		]
		let app = [
			"public protocol Themed {}",
			seamFixtureType(named: "Theme", declarations: []),
			seamFixtureType(named: "Settings", declarations: [settingsDeclaration]),
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let home: Home", "@Instantiated let settings: Settings"]),
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LivePlace", fulfilling: "Place", declarations: ["@Received let service: Service"]),
		] + (declaresLibraryType ? [seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let home: Home"])] : [])
		return SafeDIToolSeamBuilderParameterTests.modules(feature: feature, app: app)
	}
}
