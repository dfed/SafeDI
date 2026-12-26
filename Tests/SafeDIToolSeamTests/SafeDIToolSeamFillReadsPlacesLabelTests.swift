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

/// A type that fills a library’s place and reads, only if available, a value of the place’s own label. The library declares
/// that value nearer than the app does, and is still building it, so the type reads `nil` there and never the app’s value of
/// the label.
struct SafeDIToolSeamFillReadsPlacesLabelTests: ~Copyable {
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

	/// The app builds a type that also fills the library’s place under the place’s own label, and reads the library type
	/// there. It waits on the library type, whichever of the two the root declares first.
	@Test(arguments: ["any Gone", "(any Gone)?", "LazilyInstantiated<any Gone>"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsRootsValueTheLibraryType_whenRootsValueHasTheLabelOfThePlaceItsTypeFills(place: String, isReversed: Bool) async throws {
		try await expectSeamBuildsInlineValues(
			placeDeclaration: "@Instantiated\(place.hasSuffix("?") ? "(onlyIfAvailable: true)" : "") public let gone: \(place)",
			isReversed: isReversed,
		)
	}

	/// Under another label the type does read the app’s value in the library’s place, so the root builds that value first.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheRootsValue_whenPlaceHasAnotherLabel(isReversed: Bool) async throws {
		try await expectSeamBuildsInlineValues(placeDeclaration: "@Instantiated public let other: any Gone", isReversed: isReversed)
	}

	/// A mock of the root calls the library type’s public mock, as only the library can call the initializer.
	@Test(arguments: ["any Gone", "(any Gone)?", "LazilyInstantiated<any Gone>"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsRootsValueTheLibraryType_whenRootsValueHasTheLabelOfThePlaceItsTypeFills(place: String, isReversed: Bool) async throws {
		try await expectSeamBuildsInlineValues(
			placeDeclaration: "@Instantiated\(place.hasSuffix("?") ? "(onlyIfAvailable: true)" : "") public let gone: \(place)",
			isReversed: isReversed,
			isMock: true,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects `Root`, which declares a library type with the place `placeDeclaration` and `gone`, whose type also fills the
	/// place, to build the values it builds where no type is a seam. `isMock` judges its mock, whose module can build the library
	/// type by its public mock alone.
	private mutating func expectSeamBuildsInlineValues(placeDeclaration: String, isReversed: Bool, isMock: Bool = false, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let rootDeclarations = ["@Instantiated let screen: Screen", "@Instantiated let gone: any Gone"]
		let screen = seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: [placeDeclaration])
		let root = seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: isReversed ? rootDeclarations.reversed() : rootDeclarations)
			.replacingOccurrences(of: "(isRoot: true)", with: isMock ? "(generateMock: true)" : "(isRoot: true)")
		func modules(screen: String) -> [ModuleFixture] {
			[
				ModuleFixture(name: "Library", packageName: "Shop", swiftFileContent: ["public protocol Gone: AnyObject {}", screen]),
				ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
					LibraryAppType("RealGone", .fulfilling("Gone"), ["@Received(onlyIfAvailable: true) let screen: Screen?", "@Received(onlyIfAvailable: true) let gone: (any Gone)?"]).source(reversed: false, isInOneModule: false, isSendable: false),
					root,
				].map { "import Library\n\n\($0)" }, dependencies: ["Library"]),
			]
		}
		let seamModules = modules(screen: isMock
			? screen.replacingOccurrences(of: "generateDependencyTree: true", with: "generateDependencyTree: true, generateMock: .public").replacingOccurrences(of: "public init", with: "init")
			: screen)
		let inlineModules = modules(screen: inlineFixture([screen])[0])
		let output = try await executeSafeDIToolMultiModuleTest(modules: seamModules, integration: .moduleInfo, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		guard compileVerificationIsEnabled else { return }
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: seamModules),
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: [DifferentialValueProbe(isMock ? "Root.mock()" : "Root()")],
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}
}
