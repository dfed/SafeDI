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

/// A public mock whose type a library builds again as what fills its place. `App`’s `Harbor` holds a `Desk`, which opens
/// `Kit`’s `Queue`, whose place `Harbor` fills. `Desk` has the place `window`, which nothing in `App` provides, so `mock()`
/// takes a builder for it. `Queue` has an `internal` initializer, so `Harbor`’s mock calls `Queue`’s.
struct SafeDIToolPublicMockPlaceInLaterRoundTests: ~Copyable {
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

	/// SafeDI 2.4.6 leaves a window read only if available `nil` in every `Desk` but the first, and the code that it writes
	/// for a required one doesn’t compile.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWindowOfEveryRoundWithPassedBuilder_whenLibraryBuildsTheMockedTypeAgain(isWindowRequired: Bool, reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.modules(isWindowRequired: isWindowRequired, reversed: reversed),
			showing: """
			func next(_ harbor: Harbor) -> Harbor { harbor.desk.queueBuilder.instantiate().beacon as! Harbor }
			let harbor = Harbor.mock(\(isWindowRequired ? "windowBuilder" : "windowOptionalBuilder"): { Pane() })
			walk.show("the first window", harbor.desk.window as Any)
			walk.show("the second round’s", next(harbor).desk.window as Any)
			walk.show("the third round’s", next(next(harbor)).desk.window as Any)
			""",
			printed: """
			the first window = Pane#1
			the second round’s = Pane#2
			the third round’s = Pane#3
			""",
			filesToDelete: &filesToDelete,
		)
	}

	/// The `@Sendable` function that builds every later `Desk` can’t capture the plain builder that `mock()` takes, so these
	/// have no window, as in 2.4.6. An app that provides none has none either.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWindowOfFirstRoundAlone_whenLibraryBuildsTheMockedTypeAgainInsideSendableFunction(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.modules(isWindowRequired: false, reversed: reversed, queueInstantiator: "SendableInstantiator"),
			showing: """
			func next(_ harbor: Harbor) -> Harbor { harbor.desk.queueBuilder.instantiate().beacon as! Harbor }
			let harbor = Harbor.mock(windowOptionalBuilder: { Pane() })
			walk.show("the first window", harbor.desk.window as Any)
			walk.show("the second round’s", next(harbor).desk.window as Any)
			""",
			printed: """
			the first window = Pane#1
			the second round’s = nil
			""",
			filesToDelete: &filesToDelete,
		)
	}

	@Test(arguments: [false, true])
	mutating func generate_namesTheTypeBuiltAgainAndTheBuilder_whenLibraryBuildsTheMockedTypeAgainInsideSendableFunctionAndTheWindowIsRequired(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["Harbor.swift"]):3:1: error: SafeDI cannot hand every `Harbor` in `Harbor`’s public mock the builder that `mock()` takes for `Window`: the mock builds `Harbor` again inside a `@Sendable` function, which cannot read it. To fix this, use `generateMock: true` on `Harbor`, whose mock then takes no builder, or declare an @Instantiable type that fulfills `Window` in this module or a module it lists among its SafeDI dependencies.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.modules(isWindowRequired: true, reversed: reversed, queueInstantiator: "SendableInstantiator"), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func modules(isWindowRequired: Bool, reversed: Bool, queueInstantiator: String = "Instantiator") -> [ModuleFixture] {
		let deskDeclarations = [
			"@Instantiated public let queueBuilder: \(queueInstantiator)<Queue>",
			isWindowRequired ? "@Instantiated public let window: any Window" : "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?",
		]
		return [
			ModuleFixture(name: "Kit", packageName: "KitPackage", swiftFileContentByFilePath: ["Queue.swift": """
			public protocol Beacon: AnyObject {}

			public protocol Window: AnyObject {}

			\(releasedValueType(named: "Queue", attribute: "generateDependencyTree: true, generateMock: .public", declarations: ["@Instantiated public let beacon: any Beacon"]).replacingOccurrences(of: "public init(", with: "init("))
			"""]),
			ModuleFixture(name: "App", packageName: "AppPackage", swiftFileContentByFilePath: ["Harbor.swift": """
			import Kit

			\(releasedValueType(named: "Harbor", attribute: "fulfillingAdditionalTypes: [(any Beacon).self], generateMock: .public", conformances: ", Beacon", declarations: ["@Instantiated public let desk: Desk"]))

			\(releasedValueType(named: "Desk", declarations: reversed ? deskDeclarations.reversed() : deskDeclarations))
			"""], dependencies: ["Kit"]),
			ModuleFixture(name: "Checks", packageName: "ChecksPackage", swiftFileContentByFilePath: ["Pane.swift": """
			import App
			import Kit

			public final class Pane: Window { public init() {} }
			"""], dependencies: ["Kit", "App"]),
		]
	}
}
