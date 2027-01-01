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

/// A page that an app opens again from itself as often as a person likes, and that reads `style`, an `AnyStyle`, from above
/// under its own label with `erasedToConcreteExistential: true`. A page that wrapped the `AnyStyle` of the page before it would
/// make each page hold one wrapper more than the last, and reading the style would take longer with each page.
struct SafeDIToolLoopWrapsValueOnceTests: ~Copyable {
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

	@Test(arguments: ["Root()", "Root.mock()"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_wrapsValueOnceAfterTenAndAfterThousandRounds_whenRenameKeepsItsLabelAndType(root: String, reversed: Bool) async throws {
		try await expectOutput(
			"""
			round 1: 1 wrapper, the style of the root
			round 10: 1 wrapper, the style of the root
			round 1000: 1 wrapper, the style of the root

			""",
			ofPages: """
			@Instantiable
			public final class Page: Instantiable {
			    public init(style: AnyStyle?, pageBuilder: Instantiator<Page>) { self.style = style; self.pageBuilder = pageBuilder }
			    @Received(fulfilledByDependencyNamed: "style", ofType: AnyStyle.self, erasedToConcreteExistential: true, onlyIfAvailable: true) public let style: AnyStyle?
			    @Instantiated public let pageBuilder: Instantiator<Page>
			}
			""",
			reversed: reversed,
			running: """
			let root = \(root)
			var page = root.pageBuilder.instantiate()
			for round in 1...1_000 {
			    if [1, 10, 1_000].contains(round) {
			        let count = wrappers(around: page.style!)
			        print("round \\(round): \\(count) wrapper\\(count == 1 ? "" : "s"), \\(page.style === root.style ? "the style of the root" : "another style")")
			    }
			    page = page.pageBuilder.instantiate()
			}
			""",
		)
	}

	/// The value that a page takes as it is has to be the nearest one above it: the one of the detail that opened the page, where
	/// one did, or else what the page before it holds.
	@Test(arguments: ["Root()", "Root.mock()"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsNearestValueOn_whenSomeRoundsPassTypeThatMakesItsOwn(root: String, reversed: Bool) async throws {
		try await expectOutput(
			"""
			each page holds the nearest style: true
			each style is wrapped once: true
			styles of 334 details and the root: 335

			""",
			ofPages: """
			@Instantiable
			public final class Page: Instantiable {
			    public init(style: AnyStyle?, pageBuilder: Instantiator<Page>, detailBuilder: Instantiator<Detail>) { self.style = style; self.pageBuilder = pageBuilder; self.detailBuilder = detailBuilder }
			    @Received(fulfilledByDependencyNamed: "style", ofType: AnyStyle.self, erasedToConcreteExistential: true, onlyIfAvailable: true) public let style: AnyStyle?
			    @Instantiated public let pageBuilder: Instantiator<Page>
			    @Instantiated public let detailBuilder: Instantiator<Detail>
			}
			@Instantiable
			public final class Detail: Instantiable {
			    public init(style: AnyStyle, pageBuilder: Instantiator<Page>) { self.style = style; self.pageBuilder = pageBuilder }
			    @Instantiated(fulfilledByType: "Ink", erasedToConcreteExistential: true) public let style: AnyStyle
			    @Instantiated public let pageBuilder: Instantiator<Page>
			}
			""",
			reversed: reversed,
			running: """
			let root = \(root)
			var page = root.pageBuilder.instantiate()
			var nearest = [root.style]
			var held = [page.style!]
			for round in 0..<1_000 {
			    if round.isMultiple(of: 3) {
			        let detail = page.detailBuilder.instantiate()
			        nearest.append(detail.style)
			        page = detail.pageBuilder.instantiate()
			    } else {
			        nearest.append(nearest.last!)
			        page = page.pageBuilder.instantiate()
			    }
			    held.append(page.style!)
			}
			print("each page holds the nearest style: \\(zip(held, nearest).allSatisfy { $0 === $1 })")
			print("each style is wrapped once: \\(held.allSatisfy { wrappers(around: $0) == 1 })")
			print("styles of 334 details and the root: \\(Set(held.map { ObjectIdentifier($0) }).count)")
			""",
		)
	}

	/// A wrapper that is right for one page isn’t for the next: each page makes its own `style`, so each needs its own `shown`.
	@Test(arguments: ["Root()", "Root.mock()"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_wrapsValueOfEachPageInItsOwnWrapper_whenPageMakesValueAndRenamesIt(root: String, reversed: Bool) async throws {
		try await expectOutput(
			"""
			each page’s wrapper wraps its own style: true
			its label reads the same wrapper: true
			wrappers of 1000 pages: 1000
			wrappers around the last: 2

			""",
			ofPages: """
			@Instantiable
			public final class Label: Instantiable {
			    public init(shown: AnyStyle?) { self.shown = shown }
			    @Received(onlyIfAvailable: true) public let shown: AnyStyle?
			}
			@Instantiable
			public final class Page: Instantiable {
			    public init(style: AnyStyle, shown: AnyStyle, label: Label, pageBuilder: Instantiator<Page>) { self.style = style; self.shown = shown; self.label = label; self.pageBuilder = pageBuilder }
			    @Instantiated(fulfilledByType: "Ink", erasedToConcreteExistential: true) public let style: AnyStyle
			    @Received(fulfilledByDependencyNamed: "style", ofType: AnyStyle.self, erasedToConcreteExistential: true) public let shown: AnyStyle
			    @Instantiated public let label: Label
			    @Instantiated public let pageBuilder: Instantiator<Page>
			}
			""",
			reversed: reversed,
			running: """
			var page = \(root).pageBuilder.instantiate()
			var pages = [page]
			for _ in 2...1_000 {
			    page = page.pageBuilder.instantiate()
			    pages.append(page)
			}
			print("each page’s wrapper wraps its own style: \\(pages.allSatisfy { $0.shown.wrapped === $0.style })")
			print("its label reads the same wrapper: \\(pages.allSatisfy { $0.label.shown === $0.shown })")
			print("wrappers of 1000 pages: \\(Set(pages.map { ObjectIdentifier($0.shown) }).count)")
			print("wrappers around the last: \\(wrappers(around: page.shown))")
			""",
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectOutput(
		_ expected: String,
		ofPages pages: String,
		reversed: Bool,
		running program: String,
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		let modules = LibraryOwnTreeApp(
			name: "pages",
			text: """
			// module: App package: app
			import SafeDI
			public protocol Style: AnyObject, Sendable {}
			public final class AnyStyle: Style {
			    public init(_ wrapped: any Style) { self.wrapped = wrapped }
			    public let wrapped: any Style
			}
			@Instantiable(fulfillingAdditionalTypes: [Style.self])
			public final class Ink: Style, Instantiable {
			    public init() {}
			}
			\(pages)
			@Instantiable(isRoot: true, generateMock: true)
			public final class Root: Instantiable {
			    public init(style: AnyStyle, pageBuilder: Instantiator<Page>) { self.style = style; self.pageBuilder = pageBuilder }
			    @Instantiated(fulfilledByType: "Ink", erasedToConcreteExistential: true) public let style: AnyStyle
			    @Instantiated public let pageBuilder: Instantiator<Page>
			}
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			swiftLanguageMode: "6",
		).modules(reversed: reversed)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(of: DifferentialValuePath(output: output, modules: modules), running: """
		func wrappers(around style: AnyStyle) -> Int {
		    var count = 1
		    var style = style
		    while let inner = style.wrapped as? AnyStyle {
		        count += 1
		        style = inner
		    }
		    return count
		}

		\(program)
		""", filesToDelete: &filesToDelete)
		guard let printed else { return }
		#expect(printed == expected, sourceLocation: sourceLocation)
	}
}
