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

/// A library’s `Profile` opens the library’s `List` again, and leaves a badge in each `Detail` and a banner of its own to the app.
/// Each `Detail` hands its badge the item it was opened with, so the app’s functions and levels that lead to the banner need no
/// item, and the way into the loop has none to give. SafeDI took the badge’s receive of the item for one of theirs, so they
/// required it and were passed `nil`, which Swift refuses.
struct SafeDIToolLibraryLoopPlaceReadsValueOfItsOwnScreenTests: ~Copyable {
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

	/// `Cart`, which a `Detail` opens and which leads back to the list, may read the item only if available: the one of the `Detail`
	/// that opened it.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenEachScreenOfLoopHandsPlaceItsOwnValue(isItemProtocol: Bool, cartReadsItem: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.app(isItemProtocol: isItemProtocol, cartReadsItem: cartReadsItem))
	}

	/// The mock of `Shell` calls the public mock of `ProfileScreen`, whose helper the app can’t name, and so hands it the badge as the
	/// app’s code hands it to the initializer.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWhatOneModuleBuilds_whenEachScreenOfLoopHandsPlaceOfPublicMockItsOwnValue(cartReadsItem: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.app(isItemProtocol: false, cartReadsItem: cartReadsItem, isMock: true))
	}

	/// Each screen’s function leads to every other screen, so their bodies are walked in 10n² + 26n + 24 steps for n of them. What
	/// the library hands each place, which counts the builders of the screens before it, is read once for each place, in n² + 9n
	/// more, and not again for each function that leads there.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsWhatEachPlaceIsHandedOnce_whenFunctionOfEachScreenLeadsToEveryPlace() async throws {
		var steps = [Int]()
		for detailCount in [2, 4, 8, 16] {
			let modules = Self.app(isItemProtocol: false, cartReadsItem: false, detailCount: detailCount).modules(reversed: false)
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .walkingCycleFunctionBodies ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [138, 340, 1_008, 3_400])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects `app` to build what its code builds in one module, in both orders of its properties.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectSameValuesAsOneModule(_ app: LibraryOwnTreeApp) async throws {
		for reversed in [false, true] {
			var files = [URL]()
			defer { filesToDelete += files }
			try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
				name: app.name,
				modules: app.modules(reversed: reversed),
				oneModule: app.oneModule(reversed: reversed),
				probe: app.probe,
				filesToDelete: &files,
			)
		}
	}

	/// `Shell`, a library type of the app, opens the `List`, whose `Profile`, `Detail`s and `Cart` each lead back to it.
	private static func app(isItemProtocol: Bool, cartReadsItem: Bool, isMock: Bool = false, detailCount: Int = 1) -> LibraryOwnTreeApp {
		let item = isItemProtocol ? "any Item" : "Item"
		let optionalItem = isItemProtocol ? "(any Item)?" : "Item?"
		let publicMock = isMock ? ", generateMock: .public" : ""
		let details = (0..<detailCount).map { $0 == 0 ? "Detail" : "Detail\($0)" }
		return LibraryOwnTreeApp(
			name: "place-reads-value-of-its-own-screen",
			text: """
			// module: Names package: shop
			public protocol Badge: AnyObject, Sendable {}
			public protocol Banner: AnyObject, Sendable {}
			public protocol Profile: AnyObject, Sendable {}
			\(isItemProtocol ? "public protocol Item: AnyObject, Sendable {}\npublic final class Product: Item {\n\tpublic init() {}\n}" : "public final class Item: Sendable {\n\tpublic init() {}\n}")
			public final class User: Sendable {
				public init() {}
			}
			// module: Screens package: shop
			import Names
			\(type("List", ["@Instantiated(fulfilledByType: \"ProfileScreen\") public let profileBuilder: ErasedInstantiator<User, any Profile>"] + details.map { "@Instantiated public let \($0.lowercased())Builder: Instantiator<\($0)>" } + ["@Instantiated public let cartBuilder: Instantiator<Cart>"]))
			\(details.map { type($0, ["@Instantiated public let cartBuilder: Instantiator<Cart>", "@Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?", "@Forwarded public let item: \(item)"]) }.joined(separator: "\n"))
			\(type("Cart", ["@Instantiated public let listBuilder: Instantiator<List>"] + (cartReadsItem ? ["@Received(onlyIfAvailable: true) public let item: \(optionalItem)"] : [])))
			\(isMock ? "@Instantiable\nfinal class Helper: Instantiable, Sendable {\n\tinit() {}\n}" : "")
			\(type("ProfileScreen", attribute: "@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Profile).self]\(publicMock))", conformance: "Profile", isInitializerPublic: !isMock, (isMock ? ["@Instantiated let helper: Helper"] : []) + ["@Forwarded public let user: User", "@Instantiated public let listBuilder: Instantiator<List>", "@Instantiated(onlyIfAvailable: true) public let banner: (any Banner)?"]))
			// module: App package: shop
			import Names
			import Screens
			\(type("BadgeView", attribute: "@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])", conformance: "Badge", ["@Received public let item: \(item)"]))
			\(type("Shell", attribute: "@Instantiable(generateDependencyTree: true\(publicMock))", ["@Instantiated public let list: List"]))
			\(type("Root", attribute: "@Instantiable(isRoot: true\(isMock ? ", generateMock: true" : ""))", ["@Instantiated public let shell: Shell"]))
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			openedValues: """
			{
				let list = Root\(isMock ? ".mock" : "")().shell.list
				let profile = list.profileBuilder.instantiate(User()) as! ProfileScreen
				let detail = list.detailBuilder.instantiate(\(isItemProtocol ? "Product" : "Item")())
				let lists = [list, profile.listBuilder.instantiate(), detail.cartBuilder.instantiate().listBuilder.instantiate()]
				return (detail, lists.map { $0.detailBuilder.instantiate(\(isItemProtocol ? "Product" : "Item")()) })
			}()
			""",
		)
	}

	/// A class whose initializer takes `properties` in their order.
	private static func type(_ name: String, attribute: String = "@Instantiable", conformance: String? = nil, isInitializerPublic: Bool = true, _ properties: [String]) -> String {
		let parameters = properties.map { $0.components(separatedBy: " let ")[1] }
		return """
		\(attribute)
		public final class \(name): Instantiable\(conformance.map { ", \($0)" } ?? ""), @unchecked Sendable {
			\(isInitializerPublic ? "public " : "")init(\(parameters.joined(separator: ", "))) {
				\(parameters.map { $0.components(separatedBy: ": ")[0] }.map { "self.\($0) = \($0)" }.joined(separator: "\n\t\t"))
			}
			\(properties.joined(separator: "\n\t"))
		}
		"""
	}
}
