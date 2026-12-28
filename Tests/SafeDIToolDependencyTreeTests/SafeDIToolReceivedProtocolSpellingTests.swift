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

/// A function takes a value it reads from above as the declaration spells it, `any Readable`, where the only type that
/// receives the value renames it with `ofType: Readable.self`, which has no `any` to spell, and a rename that maps over an
/// optional value names its type the same way. So generated code compiles without a warning in a module that enables the
/// `ExistentialAny` upcoming feature, as every compile of these tests does.
struct SafeDIToolReceivedProtocolSpellingTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Fixtures

	private static let readable = """
	public protocol Readable: Sendable {}

	@Instantiable(fulfillingAdditionalTypes: [Readable.self])
	public struct Book: Readable, Instantiable {
	    public init() {}
	}

	public struct AnyReadable: Readable {
	    public init(_ readable: some Readable) {
	        self.readable = readable
	    }

	    private let readable: any Readable
	}
	"""

	/// Receives `item`, a `Readable`, erased and under its own label, which hides the declaration from the body it is in.
	private static let erasedReceive = "@Received(fulfilledByDependencyNamed: \"item\", ofType: Readable.self, erasedToConcreteExistential: true) let item: AnyReadable"

	// MARK: Tests

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_spellsParameterAsDeclared_whenOnlyAnErasingRenameReadsIt() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				Self.readable,
				seamFixtureType(named: "Subject", declarations: [Self.erasedReceive]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let item: any Readable", "@Instantiated let subject: Subject"]),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public init() {
		        let item: any Readable = Book()
		        func __safeDI_subject(item_above: any Readable) -> Subject {
		            let item: AnyReadable = AnyReadable(item_above) // Declared as Subject.item
		            return Subject(item: item)
		        }
		        let subject: Subject = __safeDI_subject(item_above: item)
		        self.init(item: item, subject: subject)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_spellsParameterAsDeclared_whenOnlyAnErasingRenameReadsAComposition() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public protocol Readable {}
				public protocol Titled {}

				@Instantiable(fulfillingAdditionalTypes: [(Readable & Titled).self])
				public struct Book: Readable, Titled, Instantiable {
				    public init() {}
				}

				public struct AnyTitledReadable: Readable, Titled {
				    public init(_ readable: some Readable & Titled) {
				        self.readable = readable
				    }

				    private let readable: any Readable & Titled
				}
				""",
				seamFixtureType(named: "Subject", declarations: ["@Received(fulfilledByDependencyNamed: \"item\", ofType: (Readable & Titled).self, erasedToConcreteExistential: true) let item: AnyTitledReadable"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let item: any Readable & Titled", "@Instantiated let subject: Subject"]),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public init() {
		        let item: any (Readable & Titled) = Book()
		        func __safeDI_subject(item_above: any (Readable & Titled)) -> Subject {
		            let item: AnyTitledReadable = AnyTitledReadable(item_above) // Declared as Subject.item
		            return Subject(item: item)
		        }
		        let subject: Subject = __safeDI_subject(item_above: item)
		        self.init(item: item, subject: subject)
		    }
		}
		""")
	}

	@Test(arguments: ["LazilyInstantiated", "SendableLazilyInstantiated"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_spellsParameterOfEveryFunctionOnTheWayAsDeclared_whenALazyValueIsReadBeneathTwoFunctions(wrapper: String) async throws {
		// `Left` and `Right` each declare the value, so the function that builds `Branch` takes it as a parameter too, and only
		// `Leaf`, beneath both functions, reads it.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				Self.readable,
				seamFixtureType(named: "Leaf", declarations: [Self.erasedReceive]),
				seamFixtureType(named: "Branch", declarations: ["@Instantiated let leaf: Leaf"]),
				seamFixtureType(named: "Left", isFinalClass: true, declarations: ["@Instantiated let item: \(wrapper)<any Readable>", "@Instantiated let branch: Branch"]),
				seamFixtureType(named: "Right", isFinalClass: true, declarations: ["@Instantiated let item: \(wrapper)<any Readable>", "@Instantiated let branch: Branch"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let left: Left", "@Instantiated let right: Right"]),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public init() {
		        \(wrapper == "LazilyInstantiated" ? "" : "@Sendable nonisolated ")func __safeDI_item() -> Book {
		            Book()
		        }
		        func __safeDI_branch(item: \(wrapper)<any Readable>) -> Branch {
		            let leaf: Leaf = __safeDI_leaf(item_above: item)
		            return Branch(leaf: leaf)
		        }
		        func __safeDI_leaf(item_above: \(wrapper)<any Readable>) -> Leaf {
		            let item: AnyReadable = AnyReadable(item_above.instance) // Declared as Leaf.item
		            return Leaf(item: item)
		        }
		        func __safeDI_left() -> Left {
		            let item = \(wrapper)<any Readable>(__safeDI_item)
		            let branch: Branch = __safeDI_branch(item: item)
		            return Left(item: item, branch: branch)
		        }
		        let left: Left = __safeDI_left()
		        func __safeDI_right() -> Right {
		            let item = \(wrapper)<any Readable>(__safeDI_item)
		            let branch: Branch = __safeDI_branch(item: item)
		            return Right(item: item, branch: branch)
		        }
		        let right: Right = __safeDI_right()
		        self.init(left: left, right: right)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_mapsOverTheTypeAsDeclared_whenAnErasingRenameReadsIfAvailable() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				Self.readable,
				seamFixtureType(named: "Subject", declarations: ["@Received(fulfilledByDependencyNamed: \"item\", ofType: Readable.self, erasedToConcreteExistential: true, onlyIfAvailable: true) let item: AnyReadable?"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let item: any Readable", "@Instantiated let subject: Subject"]),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public init() {
		        let item: any Readable = Book()
		        func __safeDI_subject(item_above: (any Readable)?) -> Subject {
		            let item: AnyReadable? = (item_above as (any Readable)?).map { AnyReadable($0) } // Declared as Subject.item
		            return Subject(item: item)
		        }
		        let subject: Subject = __safeDI_subject(item_above: item)
		        self.init(item: item, subject: subject)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_mapsOverTheTypeAsDeclared_whenErasingRenamesReadAForwardedOptional() async throws {
		// `title` reads the value `Page` is forwarded, and `Leaf`'s `item` what the function that builds `Leaf` takes.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				Self.readable,
				seamFixtureType(named: "Leaf", declarations: ["@Received(fulfilledByDependencyNamed: \"item\", ofType: Readable?.self, erasedToConcreteExistential: true) let item: AnyReadable?"]),
				seamFixtureType(named: "Page", declarations: [
					"@Forwarded let item: (any Readable)?",
					"@Received(fulfilledByDependencyNamed: \"item\", ofType: Readable?.self, erasedToConcreteExistential: true) let title: AnyReadable?",
					"@Instantiated let leaf: Leaf",
				]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let pageBuilder: Instantiator<Page>"]),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public init() {
		        func __safeDI_leaf(item_above: (any Readable)?) -> Leaf {
		            let item: AnyReadable? = (item_above as (any Readable)?).map { AnyReadable($0) } // Declared as Leaf.item
		            return Leaf(item: item)
		        }
		        func __safeDI_pageBuilder(item: (any Readable)?) -> Page {
		            let title: AnyReadable? = (item as (any Readable)?).map { AnyReadable($0) } // Declared as Page.title
		            let leaf: Leaf = __safeDI_leaf(item_above: item)
		            return Page(item: item, title: title, leaf: leaf)
		        }
		        let pageBuilder = Instantiator<Page> {
		            __safeDI_pageBuilder(item: $0)
		        }
		        self.init(pageBuilder: pageBuilder)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_spellsParameterAsLibraryDeclares_whenAFillErasesAValueTheLibraryHandsIt() async throws {
		let modules = [
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: [
				Self.readable,
				"public protocol Page {}",
				seamFixtureType(named: "Shelf", isSeam: true, declarations: ["@Instantiated let item: any Readable", "@Instantiated let page: any Page"]),
			]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				"""
				import Kit

				@Instantiable(fulfillingAdditionalTypes: [Page.self])
				public struct Subject: Page, Instantiable {
				    public init(item: AnyReadable) {
				        self.item = item
				    }

				    \(Self.erasedReceive)
				}
				""",
				"import Kit\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let shelf: Shelf"]),
			], dependencies: ["Kit"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		#if canImport(Kit)
		import Kit
		#endif

		extension Root {
		    public init() {
		        func __safeDI_pageBuilder() -> __safeDI_Kit_Shelf.__safeDI_PageCarrier<__safeDI_Kit_Shelf.__safeDI_PageBuilt> {
		            .init(page: { values_item in __safeDI_page(item_above: values_item) })
		        }
		        func __safeDI_page(item_above: any Readable) -> Subject {
		            let item: AnyReadable = AnyReadable(item_above) // Declared as Subject.item
		            return Subject(item: item)
		        }
		        func __safeDI_shelf() -> Shelf {
		            _ = Shelf.__safeDI_Shelf_1289E93A68814175.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Shelf(__safeDI_pageBuilder: __safeDI_pageBuilder())
		        }
		        let shelf: Shelf = __safeDI_shelf()
		        self.init(shelf: shelf)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_spellsEveryFunctionBetweenLibrariesAsDeclared_whenAFillErasesAValueOfTheLibraryBeneath() async throws {
		// `Room` fills `Shelf`'s place with a type that keeps one of its own, so the value goes from `Shelf`'s level through the
		// closure its function takes, and through the function of the place `NotedPage` keeps, to the app's `Subject`.
		let modules = [
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: [
				Self.readable,
				"public protocol Page {}",
				seamFixtureType(named: "Shelf", isSeam: true, declarations: ["@Instantiated let item: any Readable", "@Instantiated let page: any Page"]),
			]),
			ModuleFixture(name: "Mid", packageName: "Shop", swiftFileContent: [
				"public protocol Note {}",
				"""
				import Kit

				@Instantiable(fulfillingAdditionalTypes: [Page.self])
				public struct NotedPage: Page, Instantiable {
				    public init(note: any Note) {
				        self.note = note
				    }

				    @Instantiated let note: any Note
				}
				""",
				"import Kit\n\n" + seamFixtureType(named: "Room", isSeam: true, declarations: ["@Instantiated let shelf: Shelf"]),
			], dependencies: ["Kit"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				"""
				import Kit
				import Mid

				@Instantiable(fulfillingAdditionalTypes: [Note.self])
				public struct Subject: Note, Instantiable {
				    public init(item: AnyReadable) {
				        self.item = item
				    }

				    \(Self.erasedReceive)
				}
				""",
				"import Mid\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let room: Room"]),
			], dependencies: ["Kit", "Mid"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		#if canImport(Kit)
		import Kit
		#endif
		#if canImport(Mid)
		import Mid
		#endif

		nonisolated func __safeDI_level_Shelf_8B730D8718850CB7<__safeDI_Built>(__safeDI_placeBuilder: @escaping (any Readable) -> __safeDI_Built) -> __safeDI_Kit_Shelf.__safeDI_PageCarrier<__safeDI_Built> {
		    .init(page: { values_item in __safeDI_placeBuilder(values_item) })
		}

		extension Root {
		    public init() {
		        func __safeDI_noteBuilder() -> __safeDI_Mid_Room.SafeDIScope_Note.__safeDI_Builder<__safeDI_Mid_Room.__safeDI_NoteBuilt> {
		            .init(shelf_pageBuilder: { _ in __safeDI_level_Shelf_8B730D8718850CB7(__safeDI_placeBuilder: { item in __safeDI_shelf_pageBuilder(item: item) }) })
		        }
		        func __safeDI_shelf_pageBuilder(item: any Readable) -> __safeDI_Mid_Room.SafeDIScope_Note.NotedPage_Scope.__safeDI_Builder<__safeDI_Mid_Room.__safeDI_NoteBuilt> {
		            .init(note: { _ in __safeDI_note(item_above: item) })
		        }
		        func __safeDI_note(item_above: any Readable) -> Subject {
		            let item: AnyReadable = AnyReadable(item_above) // Declared as Subject.item
		            return Subject(item: item)
		        }
		        func __safeDI_room() -> Room {
		            _ = Room.__safeDI_Room_AEB211EEB41303E8.self // If this line does not compile, compile the code SafeDI generates for module Mid into Mid: under Bazel, add Mid’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Room(__safeDI_noteBuilder: __safeDI_noteBuilder())
		        }
		        let room: Room = __safeDI_room()
		        self.init(room: room)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_spellsEveryUseAsDeclared_whenOnlyAnErasingRenameReadsIt() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				Self.readable,
				seamFixtureType(named: "Subject", declarations: [Self.erasedReceive]),
				"""
				@Instantiable(isRoot: true, generateMock: true)
				public struct Root: Instantiable {
				    public init(item: any Readable, subject: Subject) {
				        self.item = item
				        self.subject = subject
				    }

				    @Instantiated let item: any Readable
				    @Instantiated let subject: Subject
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            item: (() -> any Readable)? = nil,
		            subject: ((AnyReadable) -> Subject)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                item: item,
		                subject: subject
		            )
		        }

		        var item: (() -> any Readable)? { __safeDI_storage.item }
		        var subject: ((AnyReadable) -> Subject)? { __safeDI_storage.subject }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                item: (() -> any Readable)?,
		                subject: ((AnyReadable) -> Subject)?
		            ) {
		                self.item = item
		                self.subject = subject
		            }

		            let item: (() -> any Readable)?
		            let subject: ((AnyReadable) -> Subject)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let item: any Readable = if let safeDIBuilder = safeDIOverrides.item { safeDIBuilder() } else { Book() }
		        func __safeDI_subject(item_above: any Readable, safeDIBuilder: ((AnyReadable) -> Subject)?) -> Subject {
		            let item: AnyReadable = AnyReadable(item_above) // Declared as Subject.item
		            return if let safeDIBuilder { safeDIBuilder(item) } else { Subject(item: item) }
		        }
		        let subject: Subject = __safeDI_subject(item_above: item, safeDIBuilder: safeDIOverrides.subject)
		        return Root(item: item, subject: subject)
		    }
		}
		#endif
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
