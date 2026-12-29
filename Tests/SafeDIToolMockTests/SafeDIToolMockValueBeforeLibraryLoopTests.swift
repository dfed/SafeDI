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

	/// `Peek` receives the window that `Desk` declares. Each round’s `Desk` hides the window of the round before, so the fill
	/// that a closure in place of `Queue`’s mock is handed reads none of it, and a test can pass the closure as in 2.4.6.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsPassedClosureForLibraryType_whenTypeBesideItReceivesTheWindow(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.modules(
				deskDeclarations: ["@Instantiated public let queueBuilder: SendableInstantiator<Queue>", "@Instantiated public let peek: Peek", Self.window],
				otherTypes: [releasedValueType(named: "Peek", declarations: ["@Received(onlyIfAvailable: true) public let window: (any Window)?"])],
				reversed: reversed,
			),
			showing: """
			\(Self.nextHarbor)
			nonisolated(unsafe) var calls = 0
			let harbor = Harbor.mock(safeDIOverrides: .init(desk: .init(queueBuilder: { beaconBuilder in calls += 1; return Queue(beacon: beaconBuilder()) }), window: Pane()))
			walk.show("the first window", harbor.desk.window as Any)
			walk.show("the first peek’s", harbor.desk.peek.window as Any)
			let second = next(harbor)
			walk.show("the second round’s", second.desk.window as Any)
			walk.show("the second peek’s", second.desk.peek.window as Any)
			walk.show("calls of the closure", calls)
			""",
			printed: """
			the first window = Pane#1
			the first peek’s = Pane#1
			the second round’s = nil
			the second peek’s = nil
			calls of the closure = 1
			""",
			filesToDelete: &filesToDelete,
		)
	}

	/// `App`’s own `Crate` stands behind the `SendableInstantiator`, and opens `Queue` through a plain builder.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsFirstDeskThePassedWindow_whenTypeOfTheModuleStandsBehindTheSendableBuilder(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.modules(
				deskDeclarations: ["@Instantiated public let crateBuilder: SendableInstantiator<Crate>", Self.window],
				otherTypes: [releasedValueType(named: "Crate", declarations: ["@Instantiated public let queueBuilder: Instantiator<Queue>"])],
				reversed: reversed,
			),
			showing: """
			let harbor = Harbor.mock(safeDIOverrides: .init(window: Pane()))
			walk.show("the first window", harbor.desk.window as Any)
			let second = harbor.desk.crateBuilder.instantiate().queueBuilder.instantiate().beacon as! Harbor
			walk.show("the second round’s", second.desk.window as Any)
			""",
			printed: """
			the first window = Pane#1
			the second round’s = nil
			""",
			filesToDelete: &filesToDelete,
		)
	}

	/// `Pier`’s mock enters the loop at `Desk`, and `Harbor` stands in later rounds alone.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsFirstDeskThePassedWindow_whenMockedTypeStandsOutsideTheLoop(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.modules(
				otherTypes: [releasedValueType(named: "Pier", attribute: "generateMock: true", declarations: ["@Instantiated public let desk: Desk"])],
				reversed: reversed,
			),
			showing: """
			\(Self.nextHarbor)
			let pier = Pier.mock(safeDIOverrides: .init(window: Pane()))
			walk.show("the first window", pier.desk.window as Any)
			walk.show("the second round’s", (pier.desk.queueBuilder.instantiate().beacon as! Harbor).desk.window as Any)
			""",
			printed: """
			the first window = Pane#1
			the second round’s = nil
			""",
			filesToDelete: &filesToDelete,
		)
	}

	/// `Desk` also opens `Harbor` through a plain builder of the module’s own, whose rounds get the window as in 2.4.6.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsDeskOfPlainLoopThePassedWindow_whenLibraryTypeClosesSecondLoopThroughSendableBuilder(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.modules(
				deskDeclarations: ["@Instantiated public let harborBuilder: Instantiator<Harbor>", "@Instantiated public let queueBuilder: SendableInstantiator<Queue>", Self.window],
				reversed: reversed,
			),
			showing: """
			\(Self.nextHarbor)
			let harbor = Harbor.mock(safeDIOverrides: .init(window: Pane()))
			walk.show("the first window", harbor.desk.window as Any)
			walk.show("the plain round’s", harbor.desk.harborBuilder.instantiate().desk.window as Any)
			walk.show("the library round’s", next(harbor).desk.window as Any)
			""",
			printed: """
			the first window = Pane#1
			the plain round’s = Pane#1
			the library round’s = nil
			""",
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let nextHarbor = "func next(_ harbor: Harbor) -> Harbor { harbor.desk.queueBuilder.instantiate().beacon as! Harbor }"

	private static let window = "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"

	private static func modules(
		deskDeclarations: [String] = ["@Instantiated public let queueBuilder: SendableInstantiator<Queue>", window],
		otherTypes: [String] = [],
		reversed: Bool,
		isHarborBuiltByHouse: Bool = false,
	) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Kit", packageName: "KitPackage", swiftFileContentByFilePath: ["Queue.swift": """
			public protocol Beacon: AnyObject {}

			public protocol Window: AnyObject {}

			\(releasedValueType(named: "Queue", attribute: "generateDependencyTree: true, generateMock: .public", declarations: ["@Instantiated public let beacon: any Beacon"]).replacingOccurrences(of: "public init(", with: "init("))
			"""]),
			ModuleFixture(name: "App", packageName: "AppPackage", swiftFileContentByFilePath: ["Harbor.swift": """
			import Kit

			\(releasedValueType(named: "Harbor", attribute: "fulfillingAdditionalTypes: [(any Beacon).self], generateMock: \(isHarborBuiltByHouse ? ".public" : "true")", conformances: ", Beacon", declarations: ["@Instantiated public let desk: Desk"]))

			\(releasedValueType(named: "Desk", declarations: reversed ? deskDeclarations.reversed() : deskDeclarations))

			\(otherTypes.joined(separator: "\n\n"))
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
