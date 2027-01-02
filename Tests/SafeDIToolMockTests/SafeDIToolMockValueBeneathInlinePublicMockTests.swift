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

/// What the types beneath a public mock hold for a value that nothing in the app provides, and that a test passes `mock()` a
/// builder for. `Shop`’s mock calls the public mock of `Kit`’s `Front` and fills its place with `App`’s `Clerk`, which holds
/// `Kit`’s `Shelf`. The mock builds the `Shelf` inline, and its place for a `Store` with the builder that `Counter`’s public
/// mock gives `mock()`. A finished app that provides the `Store` hands the `Shelf`’s to the types beneath the `Shelf`.
struct SafeDIToolMockValueBeneathInlinePublicMockTests: ~Copyable {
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

	/// A `@Sendable` function builds the reader of a `SendableInstantiator`, so there the `Store` is `Sendable`, without which `Kit`’s
	/// own mock of `Shelf` doesn’t compile either.
	@Test(arguments: ["Instantiator", "SendableInstantiator"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsReaderTheStoreThePassedBuilderMakes_whenInlinePublicMockBuildsReader(wrapper: String, reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.modules(reversed: reversed, readerDeclaration: "@Instantiated public let readerBuilder: \(wrapper)<Reader>", storeConformance: wrapper == "SendableInstantiator" ? "Sendable" : "AnyObject"),
			showing: """
			let shelf = (Shop.mock(storeOptionalBuilder: { Cellar() }).front.service as! Clerk).shelf
			walk.show("the shelf’s", shelf.store as Any)
			walk.show("the reader’s", shelf.readerBuilder.instantiate().store as Any)
			""",
			printed: """
			the shelf’s = Cellar#1
			the reader’s = Cellar#1
			""",
			filesToDelete: &filesToDelete,
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsReaderTheStoreThePassedBuilderMakes_whenTypeBetweenDoesNotReadIt(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.modules(reversed: reversed, readerDeclaration: "@Instantiated public let panel: Panel"),
			showing: """
			let shelf = (Shop.mock(storeOptionalBuilder: { Cellar() }).front.service as! Clerk).shelf
			walk.show("the shelf’s", shelf.store as Any)
			walk.show("the reader’s", shelf.panel.reader.store as Any)
			""",
			printed: """
			the shelf’s = Cellar#1
			the reader’s = Cellar#1
			""",
			filesToDelete: &filesToDelete,
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsReaderTheStoreThePassedBuilderMakes_whenMockThatTakesBuilderIsPublic(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.modules(reversed: reversed, readerDeclaration: "@Instantiated public let reader: Reader", generateMock: ".public"),
			showing: """
			let shelf = (Shop.mock(storeOptionalBuilder: { Cellar() }).front.service as! Clerk).shelf
			walk.show("the shelf’s", shelf.store as Any)
			walk.show("the reader’s", shelf.reader.store as Any)
			""",
			printed: """
			the shelf’s = Cellar#1
			the reader’s = Cellar#1
			""",
			filesToDelete: &filesToDelete,
		)
	}

	/// `Shop` also holds a `Shelf` of its own, whose place the mock offers an override for: the builder is for the other alone.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsPlaceInsideFillWithThePassedBuilder_whenMockedTypeHoldsTheSameTypeItself(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.modules(reversed: reversed, readerDeclaration: "@Instantiated public let reader: Reader", holdsShelf: true),
			showing: """
			let shop = Shop.mock(storeOptionalBuilder: { Cellar() }, safeDIOverrides: .init(store: Attic()))
			let shelf = (shop.front.service as! Clerk).shelf
			walk.show("the clerk’s shelf’s", shelf.store as Any)
			walk.show("its reader’s", shelf.reader.store as Any)
			walk.show("the shop’s shelf’s", shop.shelf.store as Any)
			walk.show("its reader’s", shop.shelf.reader.store as Any)
			""",
			printed: """
			the clerk’s shelf’s = Cellar#1
			its reader’s = Cellar#1
			the shop’s shelf’s = Attic#1
			its reader’s = Attic#1
			""",
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func modules(reversed: Bool, readerDeclaration: String, generateMock: String = "true", holdsShelf: Bool = false, storeConformance: String = "AnyObject") -> [ModuleFixture] {
		func ordered(_ declarations: [String]) -> [String] {
			reversed ? declarations.reversed() : declarations
		}
		/// A type whose initializer another module can’t call, so its mocks call the type’s public mock.
		func calledType(named name: String, holding declaration: String) -> String {
			releasedValueType(named: name, attribute: "generateMock: .public", declarations: [declaration]).replacingOccurrences(of: "public init(", with: "init(")
		}
		let store = "@Instantiated(onlyIfAvailable: true) public let store: (any Store)?"
		return [
			ModuleFixture(name: "Kit", packageName: "KitPackage", swiftFileContentByFilePath: ["Shelf.swift": """
			public protocol Service: AnyObject {}

			public protocol Store: \(storeConformance) {}

			\(calledType(named: "Front", holding: "@Instantiated public let service: any Service"))

			\(calledType(named: "Counter", holding: store))

			\(releasedValueType(named: "Shelf", attribute: "generateMock: .public", declarations: ordered([store, readerDeclaration])))

			\(releasedValueType(named: "Panel", declarations: ["@Instantiated public let reader: Reader"]))

			\(releasedValueType(named: "Reader", declarations: ["@Received(onlyIfAvailable: true) public let store: (any Store)?"]))
			"""]),
			ModuleFixture(name: "App", packageName: "AppPackage", swiftFileContentByFilePath: ["Shop.swift": """
			import Kit

			\(releasedValueType(named: "Clerk", attribute: "fulfillingAdditionalTypes: [(any Service).self]", conformances: ", Service", declarations: ["@Instantiated public let shelf: Shelf"]))

			\(releasedValueType(named: "Shop", attribute: "generateMock: \(generateMock)", declarations: ordered(["@Instantiated public let front: Front", "@Instantiated public let counter: Counter"] + (holdsShelf ? ["@Instantiated public let shelf: Shelf"] : []))))
			"""], dependencies: ["Kit"]),
			ModuleFixture(name: "Checks", packageName: "ChecksPackage", swiftFileContentByFilePath: ["Stores.swift": """
			import Kit

			public final class Cellar: Store { public init() {} }

			public final class Attic: Store { public init() {} }
			"""], dependencies: ["Kit"]),
		]
	}
}
