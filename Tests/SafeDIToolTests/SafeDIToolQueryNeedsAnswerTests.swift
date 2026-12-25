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

/// What `query needs` reports of the parameters of a type’s `mock()`, over the shapes that decide their names, order and
/// types. Each expected text is what SafeDI 2.4.6 reports, so a mock call written against 2.4.6 keeps compiling, except
/// where a test says that 2.4.6 reports another name than its own `mock()` declares.
struct SafeDIToolQueryNeedsAnswerTests: ~Copyable {
	// MARK: Initialization

	init() throws {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func query_reportsOneParameterNamedAfterItsLabel_whenAnAliasBeneathRequiredReceiverReadsAnotherForm() async throws {
		let output = try await executeSafeDIToolQuery(
			typeName: "Screen",
			modules: [
				QueryTestModule("Feature", [
					"""
					public protocol Parsing {}
					""",
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(parser: (any Parsing)?, editorBuilder: Instantiator<Editor>) {
					        self.parser = parser
					        self.editorBuilder = editorBuilder
					    }
					    @Received let parser: (any Parsing)?
					    @Instantiated let editorBuilder: Instantiator<Editor>
					}
					""",
					"""
					@Instantiable
					public final class Editor: Instantiable {
					    public init(parser: (any Parsing)?) {
					        self.parser = parser
					    }
					    @Received(fulfilledByDependencyNamed: "parser", ofType: TextParser.self, onlyIfAvailable: true) let parser: (any Parsing)?
					}
					""",
					"""
					public final class TextParser: Parsing {}
					""",
				]),
			],
			filesToDelete: &filesToDelete,
		)

		#expect(output.formatted == """
		`Screen` is built from declarations in 1 module:

		Feature
		  @Instantiable Editor
		  @Instantiable Screen

		@Forwarded parameters of `Screen`:
		  (none)

		Dependencies of `Screen` no @Instantiable declaration fulfills:
		  parser: (any Parsing)?
		    No @Instantiable declaration fulfills `Parsing`.

		`Screen.mock()` is generated in Feature from the same declarations.

		Required @Forwarded parameters of `Screen.mock()`:
		  (none)

		Defaulted @Forwarded parameters of `Screen.mock()`:
		  (none)

		Required parameters of `Screen.mock()` that no @Instantiable declaration removes:
		  parser: (any Parsing)?
		    No @Instantiable declaration fulfills `Parsing`.

		Defaulted parameters of `Screen.mock()` that no @Instantiable declaration removes:
		  (none)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func query_reportsParametersNamedApart_whenSiblingsReceiveOneLabelInTwoTypes() async throws {
		let output = try await executeSafeDIToolQuery(
			typeName: "Screen",
			modules: [
				QueryTestModule("Feature", [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(title: Title, price: Price) {
					        self.title = title
					        self.price = price
					    }
					    @Instantiated let title: Title
					    @Instantiated let price: Price
					}
					""",
					"""
					@Instantiable
					public final class Title: Instantiable {
					    public init(value: String) {
					        self.value = value
					    }
					    @Instantiated let value: String
					}
					""",
					"""
					@Instantiable
					public final class Price: Instantiable {
					    public init(value: Int) {
					        self.value = value
					    }
					    @Instantiated let value: Int
					}
					""",
				]),
			],
			filesToDelete: &filesToDelete,
		)

		#expect(output.formatted == """
		`Screen` is built from declarations in 1 module:

		Feature
		  @Instantiable Price
		  @Instantiable Screen
		  @Instantiable Title

		@Forwarded parameters of `Screen`:
		  (none)

		Dependencies of `Screen` no @Instantiable declaration fulfills:
		  value_String: String
		    No @Instantiable declaration fulfills `String`.
		  value_Int: Int
		    No @Instantiable declaration fulfills `Int`.

		`Screen.mock()` is generated in Feature from the same declarations.

		Required @Forwarded parameters of `Screen.mock()`:
		  (none)

		Defaulted @Forwarded parameters of `Screen.mock()`:
		  (none)

		Required parameters of `Screen.mock()` that no @Instantiable declaration removes:
		  value_String: String
		    No @Instantiable declaration fulfills `String`.
		  value_Int: Int
		    No @Instantiable declaration fulfills `Int`.

		Defaulted parameters of `Screen.mock()` that no @Instantiable declaration removes:
		  (none)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func query_reportsTheNameMockDeclares_whenASiblingReadsAnotherFormOnlyIfAvailable() async throws {
		// SafeDI 2.4.6 reports `parser` here, though its `mock()` declares `parser_Parsing` as this one does.
		let output = try await executeSafeDIToolQuery(
			typeName: "Screen",
			modules: [
				QueryTestModule("Feature", [
					"""
					public protocol Parsing {}
					""",
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(reader: Reader, editor: Editor) {
					        self.reader = reader
					        self.editor = editor
					    }
					    @Instantiated let reader: Reader
					    @Instantiated let editor: Editor
					}
					""",
					"""
					@Instantiable
					public final class Reader: Instantiable {
					    public init(parser: (any Parsing)?) {
					        self.parser = parser
					    }
					    @Received let parser: (any Parsing)?
					}
					""",
					"""
					@Instantiable
					public final class Editor: Instantiable {
					    public init(parser: (any Parsing)?) {
					        self.parser = parser
					    }
					    @Received(fulfilledByDependencyNamed: "parser", ofType: TextParser.self, onlyIfAvailable: true) let parser: (any Parsing)?
					}
					""",
					"""
					public final class TextParser: Parsing {}
					""",
				]),
			],
			filesToDelete: &filesToDelete,
		)

		#expect(output.formatted == """
		`Screen` is built from declarations in 1 module:

		Feature
		  @Instantiable Editor
		  @Instantiable Reader
		  @Instantiable Screen

		@Forwarded parameters of `Screen`:
		  (none)

		Dependencies of `Screen` no @Instantiable declaration fulfills:
		  parser: (any Parsing)?
		    No @Instantiable declaration fulfills `Parsing`.

		`Screen.mock()` is generated in Feature from the same declarations.

		Required @Forwarded parameters of `Screen.mock()`:
		  (none)

		Defaulted @Forwarded parameters of `Screen.mock()`:
		  (none)

		Required parameters of `Screen.mock()` that no @Instantiable declaration removes:
		  parser_Parsing: (any Parsing)?
		    No @Instantiable declaration fulfills `Parsing`.

		Defaulted parameters of `Screen.mock()` that no @Instantiable declaration removes:
		  (none)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func query_reportsValuesNoTypeOfACycleBuilds_whenAnInstantiatorClosesTheCycle() async throws {
		let output = try await executeSafeDIToolQuery(
			typeName: "Screen",
			modules: [
				QueryTestModule("Feature", [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(pageBuilder: Instantiator<Page>) {
					        self.pageBuilder = pageBuilder
					    }
					    @Instantiated let pageBuilder: Instantiator<Page>
					}
					""",
					"""
					@Instantiable
					public final class Page: Instantiable {
					    public init(row: Row) {
					        self.row = row
					    }
					    @Instantiated let row: Row
					}
					""",
					"""
					@Instantiable
					public final class Row: Instantiable {
					    public init(pageBuilder: Instantiator<Page>, theme: Theme, locale: Locale) {
					        self.pageBuilder = pageBuilder
					        self.theme = theme
					        self.locale = locale
					    }
					    @Instantiated let pageBuilder: Instantiator<Page>
					    @Instantiated let theme: Theme
					    @Received let locale: Locale
					}
					""",
					"""
					public struct Theme {}
					""",
					"""
					public struct Locale {}
					""",
				]),
			],
			filesToDelete: &filesToDelete,
		)

		#expect(output.formatted == """
		`Screen` is built from declarations in 1 module:

		Feature
		  @Instantiable Page
		  @Instantiable Row
		  @Instantiable Screen

		@Forwarded parameters of `Screen`:
		  (none)

		Dependencies of `Screen` no @Instantiable declaration fulfills:
		  locale: Locale
		    No @Instantiable declaration fulfills `Locale`.
		  theme: Theme
		    No @Instantiable declaration fulfills `Theme`.

		`Screen.mock()` is generated in Feature from the same declarations.

		Required @Forwarded parameters of `Screen.mock()`:
		  (none)

		Defaulted @Forwarded parameters of `Screen.mock()`:
		  (none)

		Required parameters of `Screen.mock()` that no @Instantiable declaration removes:
		  locale: Locale
		    No @Instantiable declaration fulfills `Locale`.
		  theme: Theme
		    No @Instantiable declaration fulfills `Theme`.

		Defaulted parameters of `Screen.mock()` that no @Instantiable declaration removes:
		  (none)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func query_reportsValuesNoTypeOfACycleBuilds_whenASendableInstantiatorClosesTheCycle() async throws {
		let output = try await executeSafeDIToolQuery(
			typeName: "Screen",
			modules: [
				QueryTestModule("Feature", [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(pageBuilder: SendableInstantiator<Page>) {
					        self.pageBuilder = pageBuilder
					    }
					    @Instantiated let pageBuilder: SendableInstantiator<Page>
					}
					""",
					"""
					@Instantiable
					public final class Page: Instantiable {
					    public init(row: Row) {
					        self.row = row
					    }
					    @Instantiated let row: Row
					}
					""",
					"""
					@Instantiable
					public final class Row: Instantiable {
					    public init(pageBuilder: SendableInstantiator<Page>, theme: Theme, locale: Locale) {
					        self.pageBuilder = pageBuilder
					        self.theme = theme
					        self.locale = locale
					    }
					    @Instantiated let pageBuilder: SendableInstantiator<Page>
					    @Instantiated let theme: Theme
					    @Received let locale: Locale
					}
					""",
					"""
					public struct Theme {}
					""",
					"""
					public struct Locale {}
					""",
				]),
			],
			filesToDelete: &filesToDelete,
		)

		#expect(output.formatted == """
		`Screen` is built from declarations in 1 module:

		Feature
		  @Instantiable Page
		  @Instantiable Row
		  @Instantiable Screen

		@Forwarded parameters of `Screen`:
		  (none)

		Dependencies of `Screen` no @Instantiable declaration fulfills:
		  locale: Locale
		    No @Instantiable declaration fulfills `Locale`.
		  theme: Theme
		    No @Instantiable declaration fulfills `Theme`.

		`Screen.mock()` is generated in Feature from the same declarations.

		Required @Forwarded parameters of `Screen.mock()`:
		  (none)

		Defaulted @Forwarded parameters of `Screen.mock()`:
		  (none)

		Required parameters of `Screen.mock()` that no @Instantiable declaration removes:
		  locale: Locale
		    No @Instantiable declaration fulfills `Locale`.
		  theme: Theme
		    No @Instantiable declaration fulfills `Theme`.

		Defaulted parameters of `Screen.mock()` that no @Instantiable declaration removes:
		  (none)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func query_reportsParameterNamedApart_whenATypeOnACycleDeclaresItsLabel() async throws {
		let output = try await executeSafeDIToolQuery(
			typeName: "Screen",
			modules: [
				QueryTestModule("Feature", [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(pageBuilder: Instantiator<Page>) {
					        self.pageBuilder = pageBuilder
					    }
					    @Instantiated let pageBuilder: Instantiator<Page>
					}
					""",
					"""
					@Instantiable
					public final class Page: Instantiable {
					    public init(value: Theme, row: Row) {
					        self.value = value
					        self.row = row
					    }
					    @Instantiated let value: Theme
					    @Instantiated let row: Row
					}
					""",
					"""
					@Instantiable
					public final class Row: Instantiable {
					    public init(value: Locale, pageBuilder: Instantiator<Page>) {
					        self.value = value
					        self.pageBuilder = pageBuilder
					    }
					    @Instantiated let value: Locale
					    @Received let pageBuilder: Instantiator<Page>
					}
					""",
					"""
					public struct Locale {}
					""",
					"""
					@Instantiable
					public struct Theme: Instantiable {
					    public init() {
					    }
					}
					""",
				]),
			],
			filesToDelete: &filesToDelete,
		)

		#expect(output.formatted == """
		`Screen` is built from declarations in 1 module:

		Feature
		  @Instantiable Page
		  @Instantiable Row
		  @Instantiable Screen
		  @Instantiable Theme

		@Forwarded parameters of `Screen`:
		  (none)

		Dependencies of `Screen` no @Instantiable declaration fulfills:
		  value_Locale: Locale
		    No @Instantiable declaration fulfills `Locale`.

		`Screen.mock()` is generated in Feature from the same declarations.

		Required @Forwarded parameters of `Screen.mock()`:
		  (none)

		Defaulted @Forwarded parameters of `Screen.mock()`:
		  (none)

		Required parameters of `Screen.mock()` that no @Instantiable declaration removes:
		  value_Locale: Locale
		    No @Instantiable declaration fulfills `Locale`.

		Defaulted parameters of `Screen.mock()` that no @Instantiable declaration removes:
		  (none)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func query_throwsError_whenTypesOnACycleReceiveOneLabelInTwoForms() async {
		await assertThrowsQueryError(
			diagnostics: { moduleFiles in
				"""
				\(moduleFiles["Feature"]![2].path):7:5: error: @Received property `theme: any Theming` is hidden in chain: Screen -> Page -> Row. In the mock of `Screen`, `Page` receives `theme: Theme` with the same label, so the types below `Page` receive `theme: Theme` instead, as they do wherever `Screen` is built. Receive `theme: any Theming` and `theme: Theme` under different labels to fix.
				\(moduleFiles["Feature"]![1].path):7:5: note: `theme: Theme` is received here
				"""
			},
		) {
			try await executeSafeDIToolQuery(
				typeName: "Screen",
				modules: [
					QueryTestModule("Feature", [
						"""
						@Instantiable(generateMock: true)
						public final class Screen: Instantiable {
						    public init(pageBuilder: Instantiator<Page>) {
						        self.pageBuilder = pageBuilder
						    }
						    @Instantiated let pageBuilder: Instantiator<Page>
						}
						""",
						"""
						@Instantiable
						public final class Page: Instantiable {
						    public init(theme: Theme, row: Row) {
						        self.theme = theme
						        self.row = row
						    }
						    @Received let theme: Theme
						    @Instantiated let row: Row
						}
						""",
						"""
						@Instantiable
						public final class Row: Instantiable {
						    public init(theme: any Theming, pageBuilder: Instantiator<Page>) {
						        self.theme = theme
						        self.pageBuilder = pageBuilder
						    }
						    @Received let theme: any Theming
						    @Instantiated let pageBuilder: Instantiator<Page>
						}
						""",
						"""
						public protocol Theming {}
						""",
						"""
						public struct Theme: Theming {}
						""",
					]),
				],
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func query_throwsError_whenACycleHandsOnOneLabelInTwoFormsOneValueCannotCarry() async {
		await assertThrowsQueryError(
			diagnostics: { moduleFiles in
				"""
				\(moduleFiles["Feature"]![2].path):5:5: error: @Received property `tag: Tag` is received in chain: Editor -> Reader. A dependency cycle builds `Editor` again beneath `Screen`, which declares `tag: LazilyInstantiated<Tag>` with the same label, and SafeDI hands each `Editor` one value of `tag`. `Editor` and the types it builds receive `tag` as `tag: LazilyInstantiated<Tag>?` and `tag: Tag`, which one value cannot carry together. Receive `tag: LazilyInstantiated<Tag>?` and `tag: Tag` under different labels to fix.
				\(moduleFiles["Feature"]![0].path):8:5: note: `tag: LazilyInstantiated<Tag>` is declared here
				"""
			},
		) {
			try await executeSafeDIToolQuery(
				typeName: "Screen",
				modules: [
					QueryTestModule("Feature", [
						"""
						@Instantiable(generateMock: true)
						public final class Screen: Instantiable {
						    public init(tag: LazilyInstantiated<Tag>, editorBuilder: Instantiator<Editor>) {
						        self.tag = tag
						        self.editorBuilder = editorBuilder
						    }

						    @Instantiated let tag: LazilyInstantiated<Tag>
						    @Instantiated let editorBuilder: Instantiator<Editor>
						}
						""",
						"""
						@Instantiable
						public final class Editor: Instantiable {
						    public init(reader: Reader, other: Other, screenBuilder: Instantiator<Screen>) {
						        self.reader = reader
						        self.other = other
						        self.screenBuilder = screenBuilder
						    }

						    @Instantiated let reader: Reader
						    @Instantiated let other: Other
						    @Instantiated let screenBuilder: Instantiator<Screen>
						}
						""",
						"""
						@Instantiable
						public final class Reader: Instantiable {
						    public init(tag: Tag) { self.tag = tag }

						    @Received let tag: Tag
						}
						""",
						"""
						@Instantiable
						public final class Other: Instantiable {
						    public init(tag: LazilyInstantiated<Tag>?) { self.tag = tag }

						    @Received(onlyIfAvailable: true) let tag: LazilyInstantiated<Tag>?
						}
						""",
						"""
						@Instantiable
						public final class Tag: Instantiable {
						    public init() {}
						}
						""",
					]),
				],
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func query_throwsError_whenAPublicMocksTypeIsNestedInANarrowerType() async {
		await assertThrowsQueryError(
			diagnostics: { moduleFiles in
				"""
				\(moduleFiles["Feature"]![0].path):2:33: error: `Shelf.Store` cannot have a public mock because `Shelf` is `internal`. Make `Shelf` `public`, or use `generateMock: .internal`.
				\(moduleFiles["Feature"]![0].path):2:33-2:40: fixit: .internal
				"""
			},
		) {
			try await executeSafeDIToolQuery(
				typeName: "Shelf.Store",
				modules: [
					QueryTestModule("Feature", [
						"""
						enum Shelf {
						    @Instantiable(generateMock: .public)
						    public final class Store: Instantiable {
						        public init() {}
						    }
						}
						""",
					]),
				],
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func query_reportsNoArgumentThatDefaults_whenTypesDeclareThem() async throws {
		let output = try await executeSafeDIToolQuery(
			typeName: "Screen",
			modules: [
				QueryTestModule("Feature", [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(header: Header, retries: Int = 3) {
					        self.header = header
					    }
					    @Instantiated let header: Header
					}
					""",
					"""
					@Instantiable
					public final class Header: Instantiable {
					    public init(theme: Theme, animates: Bool = true) {
					        self.theme = theme
					    }
					    @Received let theme: Theme
					}
					""",
					"""
					public struct Theme {}
					""",
				]),
			],
			filesToDelete: &filesToDelete,
		)

		#expect(output.formatted == """
		`Screen` is built from declarations in 1 module:

		Feature
		  @Instantiable Header
		  @Instantiable Screen

		@Forwarded parameters of `Screen`:
		  (none)

		Dependencies of `Screen` no @Instantiable declaration fulfills:
		  theme: Theme
		    No @Instantiable declaration fulfills `Theme`.

		`Screen.mock()` is generated in Feature from the same declarations.

		Required @Forwarded parameters of `Screen.mock()`:
		  (none)

		Defaulted @Forwarded parameters of `Screen.mock()`:
		  (none)

		Required parameters of `Screen.mock()` that no @Instantiable declaration removes:
		  theme: Theme
		    No @Instantiable declaration fulfills `Theme`.

		Defaulted parameters of `Screen.mock()` that no @Instantiable declaration removes:
		  (none)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func query_reportsValuesAnotherModulesPublicMockRequires_whenItsTypeIsInstantiated() async throws {
		let output = try await executeSafeDIToolQuery(
			typeName: "Screen",
			modules: [
				QueryTestModule("Feature", [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(store: Store, locale: Locale?) {
					        self.store = store
					        self.locale = locale
					    }
					    @Instantiated let store: Store
					    @Received(onlyIfAvailable: true) let locale: Locale?
					}
					""",
				]),
				QueryTestModule("Storage", [
					"""
					@Instantiable(generateMock: .public)
					public final class Store: Instantiable {
					    public init(locale: Locale, theme: Theme?, disk: Disk) {
					        self.locale = locale
					        self.theme = theme
					        self.disk = disk
					    }
					    @Received let locale: Locale
					    @Received(onlyIfAvailable: true) let theme: Theme?
					    @Instantiated let disk: Disk
					}
					""",
					"""
					public final class Disk {}
					""",
					"""
					public struct Locale {}
					""",
					"""
					public struct Theme {}
					""",
				]),
			],
			filesToDelete: &filesToDelete,
		)

		#expect(output.formatted == """
		`Screen` is built from declarations in 2 modules:

		Feature
		  @Instantiable Screen

		Storage
		  @Instantiable Store

		@Forwarded parameters of `Screen`:
		  (none)

		Dependencies of `Screen` no @Instantiable declaration fulfills:
		  locale: Locale
		    No @Instantiable declaration fulfills `Locale`.
		  disk: Disk
		    No @Instantiable declaration fulfills `Disk`.

		`Screen.mock()` is generated in Feature from the same declarations.

		Required @Forwarded parameters of `Screen.mock()`:
		  (none)

		Defaulted @Forwarded parameters of `Screen.mock()`:
		  (none)

		Required parameters of `Screen.mock()` that no @Instantiable declaration removes:
		  locale: Locale
		    No @Instantiable declaration fulfills `Locale`.
		  disk: Disk
		    No @Instantiable declaration fulfills `Disk`.

		Defaulted parameters of `Screen.mock()` that no @Instantiable declaration removes:
		  (none)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func query_reportsWhatEveryCallerPasses_whenTheMockIsPublic() async throws {
		let output = try await executeSafeDIToolQuery(
			typeName: "Store",
			modules: [
				QueryTestModule("Storage", [
					"""
					@Instantiable(generateMock: .public)
					public final class Store: Instantiable {
					    public init(locale: Locale, theme: Theme?, disk: Disk) {
					        self.locale = locale
					        self.theme = theme
					        self.disk = disk
					    }
					    @Received let locale: Locale
					    @Received(onlyIfAvailable: true) let theme: Theme?
					    @Instantiated let disk: Disk
					}
					""",
					"""
					@Instantiable
					public final class Disk: Instantiable {
					    public init(cache: Cache) {
					        self.cache = cache
					    }
					    @Instantiated let cache: Cache
					}
					""",
					"""
					public struct Cache {}
					""",
					"""
					public struct Locale {}
					""",
					"""
					public struct Theme {}
					""",
				]),
			],
			filesToDelete: &filesToDelete,
		)

		#expect(output.formatted == """
		`Store` is built from declarations in 1 module:

		Storage
		  @Instantiable Disk
		  @Instantiable Store

		@Forwarded parameters of `Store`:
		  (none)

		Dependencies of `Store` no @Instantiable declaration fulfills:
		  locale: Locale
		    No @Instantiable declaration fulfills `Locale`.
		  cache: Cache
		    No @Instantiable declaration fulfills `Cache`.

		`Store.mock()` is generated in Storage from the same declarations.

		Required @Forwarded parameters of `Store.mock()`:
		  (none)

		Defaulted @Forwarded parameters of `Store.mock()`:
		  (none)

		Required parameters of `Store.mock()` that no @Instantiable declaration removes:
		  locale: Locale
		    No @Instantiable declaration fulfills `Locale`.
		  cache: Cache
		    No @Instantiable declaration fulfills `Cache`.

		Defaulted parameters of `Store.mock()` that no @Instantiable declaration removes:
		  (none)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func query_reportsTheValueARenameReads_whenNothingDeclaresIt() async throws {
		let output = try await executeSafeDIToolQuery(
			typeName: "Screen",
			modules: [
				QueryTestModule("Feature", [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(header: Header) {
					        self.header = header
					    }
					    @Instantiated let header: Header
					}
					""",
					"""
					@Instantiable
					public final class Header: Instantiable {
					    public init(theme: any Theming) {
					        self.theme = theme
					    }
					    @Received(fulfilledByDependencyNamed: "mainTheme", ofType: Theme.self) let theme: any Theming
					}
					""",
					"""
					public protocol Theming {}
					""",
					"""
					public struct Theme: Theming {}
					""",
				]),
			],
			filesToDelete: &filesToDelete,
		)

		#expect(output.formatted == """
		`Screen` is built from declarations in 1 module:

		Feature
		  @Instantiable Header
		  @Instantiable Screen

		@Forwarded parameters of `Screen`:
		  (none)

		Dependencies of `Screen` no @Instantiable declaration fulfills:
		  mainTheme: Theme
		    No @Instantiable declaration fulfills `Theme`.

		`Screen.mock()` is generated in Feature from the same declarations.

		Required @Forwarded parameters of `Screen.mock()`:
		  (none)

		Defaulted @Forwarded parameters of `Screen.mock()`:
		  (none)

		Required parameters of `Screen.mock()` that no @Instantiable declaration removes:
		  mainTheme: Theme
		    No @Instantiable declaration fulfills `Theme`.

		Defaulted parameters of `Screen.mock()` that no @Instantiable declaration removes:
		  (none)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func query_throwsError_whenReceivedDependenciesReceiveEachOther() async {
		await assertThrowsQueryError(
			diagnostics: { moduleFiles in
				"""
				\(moduleFiles["Feature"]![2].path):6:5: error: Dependency cycle: @Instantiated `header: Header` -> @Received `footer: Footer` -> @Received `header: Header`. `header: Header` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolQuery(
				typeName: "Screen",
				modules: [
					QueryTestModule("Feature", [
						"""
						@Instantiable(generateMock: true)
						public final class Screen: Instantiable {
						    public init(header: Header, footer: Footer) {
						        self.header = header
						        self.footer = footer
						    }
						    @Received let header: Header
						    @Received let footer: Footer
						}
						""",
						"""
						@Instantiable
						public final class Header: Instantiable {
						    public init(footer: Footer) {
						        self.footer = footer
						    }
						    @Received let footer: Footer
						}
						""",
						"""
						@Instantiable
						public final class Footer: Instantiable {
						    public init(header: Header) {
						        self.header = header
						    }
						    @Received let header: Header
						}
						""",
					]),
				],
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func query_throwsErrorOfTheFirstMismatch_whenALaterTypesErasedInstantiatorsNameAnotherForwardedType() async {
		await assertThrowsQueryError(
			diagnostics: { moduleFiles in
				"""
				\(moduleFiles["Feature"]![1].path):7:5: error: The first generic argument of `draftBuilder: ErasedInstantiator<Int, EditorBase>` on `Screen` must be the @Forwarded properties of `Editor`, which it builds. Declare it as `ErasedInstantiator<String, EditorBase>`.
				"""
			},
		) {
			try await executeSafeDIToolQuery(
				typeName: "Badge",
				additionalTypeNames: ["Screen"],
				modules: [
					QueryTestModule("Feature", [
						"""
						@Instantiable(generateMock: true)
						public final class Badge: Instantiable {
						    public init() {}
						}
						""",
						"""
						@Instantiable(generateMock: true)
						public final class Screen: Instantiable {
						    public init(draftBuilder: ErasedInstantiator<Int, EditorBase>, editorBuilder: ErasedInstantiator<Int, EditorBase>) {
						        self.draftBuilder = draftBuilder
						        self.editorBuilder = editorBuilder
						    }
						    @Instantiated(fulfilledByType: "Editor") let draftBuilder: ErasedInstantiator<Int, EditorBase>
						    @Instantiated(fulfilledByType: "Editor") let editorBuilder: ErasedInstantiator<Int, EditorBase>
						}
						""",
						"""
						open class EditorBase {}
						""",
						"""
						@Instantiable
						public final class Editor: EditorBase, Instantiable {
						    public init(title: String) {
						        self.title = title
						    }
						    @Forwarded let title: String
						}
						""",
					]),
				],
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func query_reportsLazyValueByItsInstance_whenNothingDeclaresIt() async throws {
		let output = try await executeSafeDIToolQuery(
			typeName: "Screen",
			modules: [
				QueryTestModule("Feature", [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(store: LazilyInstantiated<Store>, header: Header) {
					        self.store = store
					        self.header = header
					    }
					    @Received let store: LazilyInstantiated<Store>
					    @Instantiated let header: Header
					}
					""",
					"""
					@Instantiable
					public final class Header: Instantiable {
					    public init(store: Store) {
					        self.store = store
					    }
					    @Received let store: Store
					}
					""",
					"""
					public final class Store {}
					""",
				]),
			],
			filesToDelete: &filesToDelete,
		)

		#expect(output.formatted == """
		`Screen` is built from declarations in 1 module:

		Feature
		  @Instantiable Header
		  @Instantiable Screen

		@Forwarded parameters of `Screen`:
		  (none)

		Dependencies of `Screen` no @Instantiable declaration fulfills:
		  store: Store
		    No @Instantiable declaration fulfills `Store`.

		`Screen.mock()` is generated in Feature from the same declarations.

		Required @Forwarded parameters of `Screen.mock()`:
		  (none)

		Defaulted @Forwarded parameters of `Screen.mock()`:
		  (none)

		Required parameters of `Screen.mock()` that no @Instantiable declaration removes:
		  store: Store
		    No @Instantiable declaration fulfills `Store`.

		Defaulted parameters of `Screen.mock()` that no @Instantiable declaration removes:
		  (none)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func query_reportsForwardedParameterOnce_whenATypeBeneathForwardsItsLabel() async throws {
		let output = try await executeSafeDIToolQuery(
			typeName: "Screen",
			modules: [
				QueryTestModule("Feature", [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(user: User, profileBuilder: Instantiator<Profile>) {
					        self.user = user
					        self.profileBuilder = profileBuilder
					    }
					    @Forwarded let user: User
					    @Instantiated let profileBuilder: Instantiator<Profile>
					}
					""",
					"""
					@Instantiable
					public final class Profile: Instantiable {
					    public init(user: User, picture: Picture) {
					        self.user = user
					        self.picture = picture
					    }
					    @Forwarded let user: User
					    @Instantiated let picture: Picture
					}
					""",
					"""
					public struct User {}
					""",
					"""
					public final class Picture {}
					""",
				]),
			],
			filesToDelete: &filesToDelete,
		)

		#expect(output.formatted == """
		`Screen` is built from declarations in 1 module:

		Feature
		  @Instantiable Profile
		  @Instantiable Screen

		@Forwarded parameters of `Screen`:
		  user: User

		Dependencies of `Screen` no @Instantiable declaration fulfills:
		  picture: Picture
		    No @Instantiable declaration fulfills `Picture`.

		`Screen.mock()` is generated in Feature from the same declarations.

		Required @Forwarded parameters of `Screen.mock()`:
		  user: User

		Defaulted @Forwarded parameters of `Screen.mock()`:
		  (none)

		Required parameters of `Screen.mock()` that no @Instantiable declaration removes:
		  picture: Picture
		    No @Instantiable declaration fulfills `Picture`.

		Defaulted parameters of `Screen.mock()` that no @Instantiable declaration removes:
		  (none)
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func query_reportsValuesInTheOrderTheMockBuilds_whenAReceivedDependencyReceivesAnother() async throws {
		let output = try await executeSafeDIToolQuery(
			typeName: "Screen",
			modules: [
				QueryTestModule("Feature", [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(session: Session) {
					        self.session = session
					    }
					    @Received let session: Session
					}
					""",
					"""
					@Instantiable
					public final class Session: Instantiable {
					    public init(client: Client, token: Token) {
					        self.client = client
					        self.token = token
					    }
					    @Received let client: Client
					    @Instantiated let token: Token
					}
					""",
					"""
					@Instantiable
					public final class Client: Instantiable {
					    public init(endpoint: Endpoint) {
					        self.endpoint = endpoint
					    }
					    @Received let endpoint: Endpoint
					}
					""",
					"""
					public struct Token {}
					""",
					"""
					public struct Endpoint {}
					""",
				]),
			],
			filesToDelete: &filesToDelete,
		)

		#expect(output.formatted == """
		`Screen` is built from declarations in 1 module:

		Feature
		  @Instantiable Client
		  @Instantiable Screen
		  @Instantiable Session

		@Forwarded parameters of `Screen`:
		  (none)

		Dependencies of `Screen` no @Instantiable declaration fulfills:
		  endpoint: Endpoint
		    No @Instantiable declaration fulfills `Endpoint`.
		  token: Token
		    No @Instantiable declaration fulfills `Token`.

		`Screen.mock()` is generated in Feature from the same declarations.

		Required @Forwarded parameters of `Screen.mock()`:
		  (none)

		Defaulted @Forwarded parameters of `Screen.mock()`:
		  (none)

		Required parameters of `Screen.mock()` that no @Instantiable declaration removes:
		  endpoint: Endpoint
		    No @Instantiable declaration fulfills `Endpoint`.
		  token: Token
		    No @Instantiable declaration fulfills `Token`.

		Defaulted parameters of `Screen.mock()` that no @Instantiable declaration removes:
		  (none)
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
