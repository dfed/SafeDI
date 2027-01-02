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

/// The errors a generated `mock()` reports for a module of one module's types, compared in full with what published
/// SafeDI 2.4.6 reported for the same fixture. Each fixture is reached only by a mock, so the
/// error is the mock’s own: no app root builds its types.
struct SafeDIToolMockReleasedErrorTests: ~Copyable {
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

	/// The mocked type receives two dependencies nothing builds, each of which receives the other.
	@Test
	mutating func mock_throwsReleasedCycleError_whenMockedTypesPromotedChildrenRequireEachOther() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Types.swift"]):15:5: error: Dependency cycle: @Instantiated `left: Left` -> @Received `right: Right` -> @Received `left: Left`. `left: Left` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: [
					"Types.swift": #"""
					@Instantiable(generateMock: true)
					public final class Page: Instantiable {
					    public init(left: Left, right: Right) { self.left = left; self.right = right }
					    @Received let left: Left
					    @Received let right: Right
					}
					@Instantiable
					public final class Left: Instantiable {
					    public init(right: Right) { self.right = right }
					    @Received let right: Right
					}
					@Instantiable
					public final class Right: Instantiable {
					    public init(left: Left) { self.left = left }
					    @Received let left: Left
					}
					"""#,
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	/// Only the mock reaches `Shelf`, whose two children each receive the other.
	@Test
	mutating func mock_throwsReleasedCycleError_whenPromotedDependencysChildrenRequireEachOther() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Types.swift"]):20:5: error: Dependency cycle: @Instantiated `left: Instantiator<Left>` -> @Received `right: Right` -> @Received `left: Instantiator<Left>`. `left: Instantiator<Left>` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: [
					"Types.swift": #"""
					@Instantiable(generateMock: true)
					public final class Page: Instantiable {
					    public init(shelf: Shelf) { self.shelf = shelf }
					    @Received let shelf: Shelf
					}
					@Instantiable
					public final class Shelf: Instantiable {
					    public init(left: Instantiator<Left>, right: Right) { self.left = left; self.right = right }
					    @Instantiated let left: Instantiator<Left>
					    @Instantiated let right: Right
					}
					@Instantiable
					public final class Left: Instantiable {
					    public init(right: Right) { self.right = right }
					    @Received let right: Right
					}
					@Instantiable
					public final class Right: Instantiable {
					    public init(left: Instantiator<Left>) { self.left = left }
					    @Received let left: Instantiator<Left>
					}
					"""#,
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	/// Only the mock reaches `Reader`, whose rename names another type than `Reader`'s own property of that label.
	@Test
	mutating func mock_throwsReleasedRenameError_whenPromotedTreeRenamesLabelItsTypeDeclaresAsOtherType() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Types.swift"]):10:5: error: @Received(fulfilledByDependencyNamed:ofType:) property `source: Source` renames `feed: Feed2`, but `Reader` declares `feed: Feed`, and a rename refers to the property of that name on its own type. Write `ofType: Feed.self` to rename `feed: Feed`, or give `feed: Feed` on `Reader` a different label to rename `feed: Feed2` from further up the tree.
				\(fixtures["Types.swift"]):9:5: note: `feed: Feed` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: [
					"Types.swift": #"""
					public protocol Source {}
					@Instantiable
					public final class Feed: Source, Instantiable { public init() {} }
					@Instantiable
					public final class Feed2: Source, Instantiable { public init() {} }
					@Instantiable
					public final class Reader: Instantiable {
					    public init(feed: Feed, source: Source) { self.feed = feed; self.source = source }
					    @Instantiated let feed: Feed
					    @Received(fulfilledByDependencyNamed: "feed", ofType: Feed2.self) let source: Source
					}
					@Instantiable
					public final class Shelf: Instantiable {
					    public init(reader: Reader) { self.reader = reader }
					    @Instantiated let reader: Reader
					}
					@Instantiable(generateMock: true)
					public final class Page: Instantiable {
					    public init(shelf: Shelf) { self.shelf = shelf }
					    @Received let shelf: Shelf
					}
					"""#,
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	/// The mocked type receives `account: Account`, and the dependency it promotes receives `account` as an instantiator above a type that receives `Account`.
	@Test
	mutating func mock_throwsReleasedHiddenReceiveError_whenPromotedDependencyReceivesLabelInOtherForm() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Types.swift"]):17:5: error: @Received property `account: Account` is hidden in chain: List -> Item. In the mock of `Page`, `List` stands for a dependency built above `Page`, and `List` receives `account: Instantiator<Account>` with the same label, so the types below `List` receive `account: Instantiator<Account>` instead, as they do wherever `List` is built. Receive `account: Account` and `account: Instantiator<Account>` under different labels to fix.
				\(fixtures["Types.swift"]):10:5: note: `account: Instantiator<Account>` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: [
					"Types.swift": #"""
					@Instantiable(generateMock: true)
					public final class Page: Instantiable {
					    public init(account: Account, list: List) { self.account = account; self.list = list }
					    @Received let account: Account
					    @Received let list: List
					}
					@Instantiable
					public final class List: Instantiable {
					    public init(account: Instantiator<Account>, item: Item) { self.account = account; self.item = item }
					    @Received let account: Instantiator<Account>
					    @Instantiated let item: Item
					}
					@Instantiable
					public final class Item: Instantiable {
					    public init(mark: Mark, account: Account) { self.mark = mark; self.account = account }
					    @Instantiated let mark: Mark
					    @Received let account: Account
					}
					@Instantiable
					public final class Mark: Instantiable { public init() {} }
					@Instantiable
					public final class Account: Instantiable { public init() {} }
					"""#,
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	/// A child of the mocked type receives `account` as an instantiator above a type that receives `Account`.
	@Test
	mutating func mock_throwsReleasedHiddenReceiveError_whenMockedTypesChildReceivesLabelInOtherForm() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Types.swift"]):15:5: error: @Received property `account: Account` is hidden in chain: Page -> List -> Item. In the mock of `Page`, `List` receives `account: Instantiator<Account>` with the same label, so the types below `List` receive `account: Instantiator<Account>` instead, as they do wherever `Page` is built. Receive `account: Account` and `account: Instantiator<Account>` under different labels to fix.
				\(fixtures["Types.swift"]):9:5: note: `account: Instantiator<Account>` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: [
					"Types.swift": #"""
					@Instantiable(generateMock: true)
					public final class Page: Instantiable {
					    public init(list: List) { self.list = list }
					    @Instantiated let list: List
					}
					@Instantiable
					public final class List: Instantiable {
					    public init(account: Instantiator<Account>, item: Item) { self.account = account; self.item = item }
					    @Received let account: Instantiator<Account>
					    @Instantiated let item: Item
					}
					@Instantiable
					public final class Item: Instantiable {
					    public init(account: Account) { self.account = account }
					    @Received let account: Account
					}
					@Instantiable
					public final class Account: Instantiable { public init() {} }
					"""#,
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	/// The mocked type forwards `account: Account`, and the dependency it promotes receives `account` as an instantiator above a type that receives `Account`.
	/// 2.4.6 refuses it in other words, which name the forwarded value: no app hands that one to `List`.
	@Test
	mutating func mock_throwsHiddenReceiveError_whenPromotedDependencyReceivesForwardedLabelInOtherForm() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Types.swift"]):17:5: error: @Received property `account: Account` is hidden in chain: List -> Item. In the mock of `Page`, `List` stands for a dependency built above `Page`, and `List` receives `account: Instantiator<Account>` with the same label, so the types below `List` receive `account: Instantiator<Account>` instead, as they do wherever `List` is built. Receive `account: Account` and `account: Instantiator<Account>` under different labels to fix.
				\(fixtures["Types.swift"]):10:5: note: `account: Instantiator<Account>` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: [
					"Types.swift": #"""
					@Instantiable(generateMock: true)
					public final class Page: Instantiable {
					    public init(account: Account, list: List) { self.account = account; self.list = list }
					    @Forwarded let account: Account
					    @Received let list: List
					}
					@Instantiable
					public final class List: Instantiable {
					    public init(account: Instantiator<Account>, item: Item) { self.account = account; self.item = item }
					    @Received let account: Instantiator<Account>
					    @Instantiated let item: Item
					}
					@Instantiable
					public final class Item: Instantiable {
					    public init(mark: Mark, account: Account) { self.mark = mark; self.account = account }
					    @Instantiated let mark: Mark
					    @Received let account: Account
					}
					@Instantiable
					public final class Mark: Instantiable { public init() {} }
					@Instantiable
					public final class Account: Instantiable { public init() {} }
					"""#,
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	/// Only the mock reaches a loop of two types that build each other without an instantiator.
	@Test
	mutating func mock_throwsReleasedCycleError_whenMockReachesLoopWithoutInstantiator() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Types.swift"]):14:5: error: Dependency cycle: `Shelf` -> `Book` -> `Shelf`. SafeDI accepts a dependency cycle when one of the dependencies that instantiate along it is an @Instantiated instantiator, such as an `Instantiator` or `ErasedInstantiator`, which builds its type each time it is called. Change one of `shelf: Shelf`, `book: Book` to an instantiator.
				\(fixtures["Types.swift"]):6:1: note: `Shelf` is part of the cycle
				\(fixtures["Types.swift"]):11:1: note: `Book` is part of the cycle
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: [
					"Types.swift": #"""
					@Instantiable(generateMock: true)
					public final class Page: Instantiable {
					    public init(shelf: Shelf) { self.shelf = shelf }
					    @Received let shelf: Shelf
					}
					@Instantiable
					public final class Shelf: Instantiable {
					    public init(book: Book) { self.book = book }
					    @Instantiated let book: Book
					}
					@Instantiable
					public final class Book: Instantiable {
					    public init(shelf: Shelf) { self.shelf = shelf }
					    @Instantiated let shelf: Shelf
					}
					"""#,
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	/// Only the mock reaches a type that receives the type that builds it.
	@Test
	mutating func mock_throwsReleasedCycleError_whenMockReachesTypeReceivingTypeThatBuildsIt() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Types.swift"]):14:5: error: Dependency cycle: `Shelf` -> `Book` -> `Shelf`. `Book` receives `shelf: Shelf`, which is still being built when `Book` is built. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				\(fixtures["Types.swift"]):6:1: note: `Shelf` is part of the cycle
				\(fixtures["Types.swift"]):11:1: note: `Book` is part of the cycle
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: [
					"Types.swift": #"""
					@Instantiable(generateMock: true)
					public final class Page: Instantiable {
					    public init(shelf: Shelf) { self.shelf = shelf }
					    @Received let shelf: Shelf
					}
					@Instantiable
					public final class Shelf: Instantiable {
					    public init(book: Book) { self.book = book }
					    @Instantiated let book: Book
					}
					@Instantiable
					public final class Book: Instantiable {
					    public init(shelf: Shelf) { self.shelf = shelf }
					    @Received let shelf: Shelf
					}
					"""#,
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	/// The mock builds a `fileprivate` type declared in another file.
	@Test
	mutating func mock_throwsReleasedAccessError_whenMockBuildsFileprivateType() async {
		// macro-check: rejected on purpose, so that a type no other file can name reaches the error
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Book.swift"]):2:1: error: `Book` is `fileprivate`, so the mock of `Page`, which SafeDI generates in another file of this module, cannot construct it. Make `Book` `internal` to fix.
				\(fixtures["Book.swift"]):2:1-2:12: fixit: internal
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: [
					"Book.swift": #"""
					@Instantiable
					fileprivate final class Book: Instantiable {
					    fileprivate init() {}
					}
					"""#,
					"Types.swift": #"""
					@Instantiable(generateMock: true)
					public final class Page: Instantiable {
					    public init(shelf: Shelf) { self.shelf = shelf }
					    @Instantiated let shelf: Shelf
					}
					@Instantiable
					public final class Shelf: Instantiable {
					    public init(book: Book) { self.book = book }
					    @Instantiated let book: Book
					}
					"""#,
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
