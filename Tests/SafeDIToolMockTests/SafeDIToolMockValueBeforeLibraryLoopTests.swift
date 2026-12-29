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

/// What a test passes `mock()` for a window that nothing in the app provides, where a library type closes a loop: `App`’s
/// `Harbor` holds a `Desk`, which opens `Kit`’s `Queue` through a `SendableInstantiator`, and `Harbor` fills `Queue`’s place.
struct SafeDIToolMockValueBeforeLibraryLoopTests: ~Copyable {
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

	/// A `@Sendable` function builds every later `Desk`, and it can’t capture a window that isn’t known to be `Sendable`, so
	/// these have none, as in 2.4.6.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsFirstDeskThePassedWindow_whenLibraryTypeClosesLoopThroughSendableBuilder(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.modules(reversed: reversed),
			showing: """
			\(Self.nextHarbor)
			let harbor = Harbor.mock(safeDIOverrides: .init(window: Pane()))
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

	/// `House`’s mock builds `App`’s `Harbor` itself, and calls the public mock of `Queue`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsFirstDeskThePassedWindow_whenMockOfThirdModuleBuildsTheTypeThatFillsThePlace(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.modules(reversed: reversed, isHarborBuiltByHouse: true),
			showing: """
			\(Self.nextHarbor)
			let harbor = House.mock(safeDIOverrides: .init(window: Pane())).harbor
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

	// MARK: Private

	private var filesToDelete: [URL]

	private static let nextHarbor = "func next(_ harbor: Harbor) -> Harbor { harbor.desk.queueBuilder.instantiate().beacon as! Harbor }"

	private static func modules(reversed: Bool, isHarborBuiltByHouse: Bool = false) -> [ModuleFixture] {
		let deskDeclarations = [
			"@Instantiated public let queueBuilder: SendableInstantiator<Queue>",
			"@Instantiated(onlyIfAvailable: true) public let window: (any Window)?",
		]
		return [
			ModuleFixture(name: "Kit", packageName: "KitPackage", swiftFileContentByFilePath: ["Queue.swift": """
			public protocol Beacon: AnyObject {}

			public protocol Window: AnyObject {}

			\(releasedValueType(named: "Queue", attribute: "generateDependencyTree: true, generateMock: .public", declarations: ["@Instantiated public let beacon: any Beacon"]).replacingOccurrences(of: "public init(", with: "init("))
			"""]),
			ModuleFixture(name: "App", packageName: "AppPackage", swiftFileContentByFilePath: ["Harbor.swift": """
			import Kit

			\(releasedValueType(named: "Harbor", attribute: "fulfillingAdditionalTypes: [(any Beacon).self], generateMock: \(isHarborBuiltByHouse ? ".public" : "true")", conformances: ", Beacon", declarations: ["@Instantiated public let desk: Desk"]))

			\(releasedValueType(named: "Desk", declarations: reversed ? deskDeclarations.reversed() : deskDeclarations))
			"""], dependencies: ["Kit"]),
		] + (isHarborBuiltByHouse ? [
			ModuleFixture(name: "Town", packageName: "TownPackage", swiftFileContentByFilePath: ["House.swift": """
			import App
			import Kit

			\(releasedValueType(named: "House", attribute: "generateMock: true", declarations: ["@Instantiated public let harbor: Harbor"]))
			"""], dependencies: ["Kit", "App"]),
		] : []) + [
			ModuleFixture(name: "Checks", packageName: "ChecksPackage", swiftFileContentByFilePath: ["Pane.swift": """
			import Kit

			public final class Pane: Window { public init() {} }
			"""], dependencies: ["Kit"]),
		]
	}
}
