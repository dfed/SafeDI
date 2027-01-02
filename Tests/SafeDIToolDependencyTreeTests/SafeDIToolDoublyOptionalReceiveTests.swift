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
@testable import SafeDIToolTestSupport

/// `Panel` receives `db: Db??` only if available. A declaration of `db: Db` gives it that value, as it gives a receive of `Db?`.
struct SafeDIToolDoublyOptionalReceiveTests: ~Copyable {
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

	/// `Panel` gets the object that `Reader` gets, not `nil`, which nothing but its value would tell of.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsOverDeclaredValue_whenSiblingRequiresItAndReceiveIsDoublyOptional() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				seamFixtureType(named: "Db", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Panel", declarations: ["@Received(onlyIfAvailable: true) let db: Db??"]),
				seamFixtureType(named: "Reader", declarations: ["@Received let db: Db"]),
				seamFixtureType(named: "Hall", declarations: ["@Instantiated let reader: Reader", "@Instantiated let panel: Panel"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let db: Db", "@Instantiated let hall: Hall"]),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public init() {
		        let db = Db()
		        func __safeDI_hall() -> Hall {
		            let reader = Reader(db: db)
		            let panel = Panel(db: db)
		            return Hall(reader: reader, panel: panel)
		        }
		        let hall: Hall = __safeDI_hall()
		        self.init(db: db, hall: hall)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsDeclaredValueFirst_whenDoublyOptionalReceiverIsDeclaredBeforeIt() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				seamFixtureType(named: "Db", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Panel", declarations: ["@Received(onlyIfAvailable: true) let db: Db??"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let panel: Panel", "@Instantiated let db: Db"]),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public init() {
		        let db = Db()
		        let panel = Panel(db: db)
		        self.init(panel: panel, db: db)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsOverInstance_whenDoublyOptionalReceiverIsDeclaredBeforeLazyValue() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				seamFixtureType(named: "Db", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Panel", declarations: ["@Received(onlyIfAvailable: true) let db: Db??"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let panel: Panel", "@Instantiated let db: LazilyInstantiated<Db>"]),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public init() {
		        func __safeDI_db() -> Db {
		            Db()
		        }
		        let db = LazilyInstantiated<Db>(__safeDI_db)
		        let panel = Panel(db: db.instance)
		        self.init(panel: panel, db: db)
		    }
		}
		"""])
	}

	/// What is forwarded as `Db?` or `Db??` was handed over before, and is still.
	@Test(arguments: ["Db", "Db?", "Db??"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsOverForwardedValue_whenReceiveIsDoublyOptional(forwardedType: String) async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				seamFixtureType(named: "Db", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Panel", declarations: ["@Received(onlyIfAvailable: true) let db: Db??"]),
				seamFixtureType(named: "Page", declarations: ["@Forwarded let db: \(forwardedType)", "@Instantiated let panel: Panel"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let pageBuilder: Instantiator<Page>"]),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public init() {
		        func __safeDI_pageBuilder(db: \(forwardedType)) -> Page {
		            let panel = Panel(db: db)
		            return Page(db: db, panel: panel)
		        }
		        let pageBuilder = Instantiator<Page> {
		            __safeDI_pageBuilder(db: $0)
		        }
		        self.init(pageBuilder: pageBuilder)
		    }
		}
		"""])
	}

	/// `Panel` gets `nil`, not `.some(nil)`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsNil_whenNothingDeclaresWhatIsReceivedDoublyOptional() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				seamFixtureType(named: "Db", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Panel", declarations: ["@Received(onlyIfAvailable: true) let db: Db??"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let panel: Panel"]),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public init() {
		        let panel = Panel(db: nil)
		        self.init(panel: panel)
		    }
		}
		"""])
	}

	/// `Row` takes the lazy `db` of `Mid` in the wrapper it is declared in, for what its `RowIn` reads.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsInstance_whenLazyValueIsDeclaredBeneathRootBesideDoublyOptionalReceiver() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				seamFixtureType(named: "Db", isFinalClass: true, declarations: []),
				seamFixtureType(named: "RowIn", declarations: ["@Received(onlyIfAvailable: true) let db: Db??"]),
				seamFixtureType(named: "Row", declarations: ["@Instantiated let rowIn: RowIn"]),
				seamFixtureType(named: "Mid", declarations: ["@Instantiated let row: Row", "@Instantiated let db: LazilyInstantiated<Db>"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let mid: Mid"]),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public init() {
		        func __safeDI_db() -> Db {
		            Db()
		        }
		        func __safeDI_row(db: LazilyInstantiated<Db>) -> Row {
		            let rowIn = RowIn(db: db.instance)
		            return Row(rowIn: rowIn)
		        }
		        func __safeDI_mid() -> Mid {
		            let db = LazilyInstantiated<Db>(__safeDI_db)
		            let row: Row = __safeDI_row(db: db)
		            return Mid(row: row, db: db)
		        }
		        let mid: Mid = __safeDI_mid()
		        self.init(mid: mid)
		    }
		}
		"""])
	}

	/// `Root` has no `db` for `hall`, and `Page` has one. Where the function of `Hall` is handed `nil`, its `Panel` gets `nil`, which
	/// Swift alone would make `.some(nil)` of.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsNilThatOnePlaceHands_whenTwoPlacesShareFunctionOfDoublyOptionalReceiver() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				seamFixtureType(named: "Db", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Panel", declarations: ["@Received(onlyIfAvailable: true) let db: Db??"]),
				seamFixtureType(named: "Page", declarations: ["@Forwarded let db: Db", "@Instantiated let hall: Hall"]),
				seamFixtureType(named: "Hall", declarations: ["@Instantiated let panel: Panel", "@Instantiated let pageBuilder: Instantiator<Page>"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let hall: Hall"]),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public init() {
		        func __safeDI_hall(db: Db?) -> Hall {
		            let panel = Panel(db: db.map { $0 })
		            let pageBuilder = Instantiator<Page> {
		                __safeDI_pageBuilder(db: $0)
		            }
		            return Hall(panel: panel, pageBuilder: pageBuilder)
		        }
		        func __safeDI_pageBuilder(db: Db) -> Page {
		            let hall: Hall = __safeDI_hall(db: db)
		            return Page(db: db, hall: hall)
		        }
		        let hall: Hall = __safeDI_hall(db: nil)
		        self.init(hall: hall)
		    }
		}
		"""])
	}

	/// `Panel` receives `store` as its `db`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsOverValueOfOtherName_whenRenamedReceiveIsDoublyOptional() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				seamFixtureType(named: "Db", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Panel", declarations: ["@Received(fulfilledByDependencyNamed: \"store\", ofType: Db??.self, onlyIfAvailable: true) let db: Db??"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let store: Db", "@Instantiated let panel: Panel"]),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public init() {
		        let store = Db()
		        func __safeDI_panel() -> Panel {
		            let db: Db? = store // Declared as Panel.db
		            return Panel(db: db.map { $0 })
		        }
		        let panel: Panel = __safeDI_panel()
		        self.init(store: store, panel: panel)
		    }
		}
		"""])
	}

	/// `Panel` receives `store`, which nothing declares, as its `db`, and gets `nil`, not `.some(nil)`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsNil_whenNothingDeclaresRenamedDoublyOptionalReceive() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				seamFixtureType(named: "Db", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Panel", declarations: ["@Received(fulfilledByDependencyNamed: \"store\", ofType: Db??.self, onlyIfAvailable: true) let db: Db??"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let panel: Panel"]),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public init() {
		        func __safeDI_panel() -> Panel {
		            let db: Db? = nil // Declared as Panel.db
		            return Panel(db: db.map { $0 })
		        }
		        let panel: Panel = __safeDI_panel()
		        self.init(panel: panel)
		    }
		}
		"""])
	}

	/// `Page` is forwarded a `Db??` of the same name, but no `Panel` stands beneath it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsOverDeclaredValue_whenTypeElsewhereIsForwardedDoubleOptionalOfItsName() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				seamFixtureType(named: "Db", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Panel", declarations: ["@Received(onlyIfAvailable: true) let db: Db??"]),
				seamFixtureType(named: "Page", declarations: ["@Forwarded let db: Db??"]),
				seamFixtureType(named: "Hall", declarations: ["@Instantiated let db: Db", "@Instantiated let panel: Panel"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let hall: Hall", "@Instantiated let pageBuilder: Instantiator<Page>"]),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public init() {
		        func __safeDI_hall() -> Hall {
		            let db = Db()
		            let panel = Panel(db: db)
		            return Hall(db: db, panel: panel)
		        }
		        let hall: Hall = __safeDI_hall()
		        func __safeDI_pageBuilder(db: Db??) -> Page {
		            Page(db: db)
		        }
		        let pageBuilder = Instantiator<Page> {
		            __safeDI_pageBuilder(db: $0)
		        }
		        self.init(hall: hall, pageBuilder: pageBuilder)
		    }
		}
		"""])
	}

	/// `Panel` can take the `Db??` that `Page` is forwarded or the `Db` that `Hall` makes, not both.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsHiddenReceive_whenDoublyOptionalReceiverStandsBeneathDoubleOptionalAndPlainValue() async {
		await assertThrowsError(diagnostics: { fixtures in
			"""
			\(fixtures["Panel.swift"]):7:5: error: @Received property `db: Db??` is hidden in chain: Root -> Hall -> Panel. `Hall` declares `db: Db` with the same label, so the types below `Hall` receive `db: Db` instead. Spell the type of `db` as `Db?` wherever it is declared or received as `Db??` to fix.
			\(fixtures["Hall.swift"]):8:5: note: `db: Db` is declared here
			"""
		}) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					seamFixtureType(named: "Db", isFinalClass: true, declarations: []),
					seamFixtureType(named: "Panel", declarations: ["@Received(onlyIfAvailable: true) let db: Db??"]),
					seamFixtureType(named: "Page", declarations: ["@Forwarded let db: Db??", "@Instantiated let panel: Panel"]),
					seamFixtureType(named: "Hall", declarations: ["@Instantiated let db: Db", "@Instantiated let panel: Panel"]),
					seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let hall: Hall", "@Instantiated let pageBuilder: Instantiator<Page>"]),
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsHiddenReceive_whenDoublyOptionalReceiverStandsBeneathDoubleOptionalAndLazyValue() async {
		await assertThrowsError(diagnostics: { fixtures in
			"""
			\(fixtures["Panel.swift"]):7:5: error: @Received property `db: Db??` is hidden in chain: Root -> Hall -> Panel. `Hall` declares `db: LazilyInstantiated<Db>` with the same label, so the types below `Hall` receive `db: LazilyInstantiated<Db>` instead. Spell the type of `db` as `Db?` wherever it is declared or received as `Db??` to fix.
			\(fixtures["Hall.swift"]):8:5: note: `db: LazilyInstantiated<Db>` is declared here
			"""
		}) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					seamFixtureType(named: "Db", isFinalClass: true, declarations: []),
					seamFixtureType(named: "Panel", declarations: ["@Received(onlyIfAvailable: true) let db: Db??"]),
					seamFixtureType(named: "Page", declarations: ["@Forwarded let db: Db??", "@Instantiated let panel: Panel"]),
					seamFixtureType(named: "Hall", declarations: ["@Instantiated let db: LazilyInstantiated<Db>", "@Instantiated let panel: Panel"]),
					seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let hall: Hall", "@Instantiated let pageBuilder: Instantiator<Page>"]),
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	/// The error’s way out, in the graph of the test above: each `Panel` gets what its parent holds.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsOverEachValue_whenDoubleOptionalsOfHiddenReceiveAreSpelledWithOneOptional() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				seamFixtureType(named: "Db", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Panel", declarations: ["@Received(onlyIfAvailable: true) let db: Db?"]),
				seamFixtureType(named: "Page", declarations: ["@Forwarded let db: Db?", "@Instantiated let panel: Panel"]),
				seamFixtureType(named: "Hall", declarations: ["@Instantiated let db: Db", "@Instantiated let panel: Panel"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let hall: Hall", "@Instantiated let pageBuilder: Instantiator<Page>"]),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public init() {
		        func __safeDI_hall() -> Hall {
		            let db = Db()
		            let panel = Panel(db: db)
		            return Hall(db: db, panel: panel)
		        }
		        let hall: Hall = __safeDI_hall()
		        func __safeDI_pageBuilder(db: Db?) -> Page {
		            let panel = Panel(db: db)
		            return Page(db: db, panel: panel)
		        }
		        let pageBuilder = Instantiator<Page> {
		            __safeDI_pageBuilder(db: $0)
		        }
		        self.init(hall: hall, pageBuilder: pageBuilder)
		    }
		}
		"""])
	}

	/// What fills the `slot` may hold a `Panel`, which SafeDI can’t know where a module list leaves out the type that fills it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsHiddenReceive_whenTypeBeneathForwardedDoubleOptionalIsUnknown() async {
		await assertThrowsError(diagnostics: { fixtures in
			"""
			\(fixtures["Panel.swift"]):7:5: error: @Received property `db: Db??` is hidden in chain: Root -> Hall -> Panel. `Hall` declares `db: Db` with the same label, so the types below `Hall` receive `db: Db` instead. Spell the type of `db` as `Db?` wherever it is declared or received as `Db??` to fix.
			\(fixtures["Hall.swift"]):8:5: note: `db: Db` is declared here
			"""
		}) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					seamFixtureType(named: "Db", isFinalClass: true, declarations: []),
					"protocol Slot {}",
					seamFixtureType(named: "Panel", declarations: ["@Received(onlyIfAvailable: true) let db: Db??"]),
					seamFixtureType(named: "Page", declarations: ["@Forwarded let db: Db??", "@Instantiated(onlyIfAvailable: true) let slot: (any Slot)?"]),
					seamFixtureType(named: "Hall", declarations: ["@Instantiated let db: Db", "@Instantiated let panel: Panel"]),
					seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let hall: Hall", "@Instantiated let pageBuilder: Instantiator<Page>"]),
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	/// `mock()` offers one `db` for `Reader` and `Panel`, and hands `Panel` a `nil` that stays `nil`. The closure that builds `Panel` takes
	/// a `Db??`, as `Panel` does.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesOneOverride_whenReceivesAreOptionalAndDoublyOptional() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				seamFixtureType(named: "Db", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Panel", declarations: ["@Received(onlyIfAvailable: true) let db: Db??"]),
				seamFixtureType(named: "Reader", declarations: ["@Received(onlyIfAvailable: true) let db: Db?"]),
				seamFixtureType(named: "Hall", declarations: ["@Instantiated let reader: Reader", "@Instantiated let panel: Panel"]).replacingOccurrences(of: "@Instantiable", with: "@Instantiable(generateMock: true)"),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles == ["Hall+SafeDIMock.swift": generatedFileHeader + """
		#if DEBUG
		extension Hall {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            reader: ((Db?) -> Reader)? = nil,
		            panel: ((Db??) -> Panel)? = nil,
		            db: Db? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                reader: reader,
		                panel: panel
		            )
		            self.db = db
		        }

		        var reader: ((Db?) -> Reader)? { __safeDI_storage.reader }
		        var panel: ((Db??) -> Panel)? { __safeDI_storage.panel }
		        let db: Db?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                reader: ((Db?) -> Reader)?,
		                panel: ((Db??) -> Panel)?
		            ) {
		                self.reader = reader
		                self.panel = panel
		            }

		            let reader: ((Db?) -> Reader)?
		            let panel: ((Db??) -> Panel)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Hall {
		        let db: Db? = safeDIOverrides.db
		        let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(db) } else { Reader(db: db) }
		        let panel = if let safeDIBuilder = safeDIOverrides.panel { safeDIBuilder(db.map { $0 }) } else { Panel(db: db.map { $0 }) }
		        return Hall(reader: reader, panel: panel)
		    }
		}
		#endif
		"""])
	}

	/// A public `mock()` takes one `db` for both.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesOneParameter_whenMockIsPublicAndReceivesAreOptionalAndDoublyOptional() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				seamFixtureType(named: "Db", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Panel", declarations: ["@Received(onlyIfAvailable: true) let db: Db??"]),
				seamFixtureType(named: "Reader", declarations: ["@Received(onlyIfAvailable: true) let db: Db?"]),
				seamFixtureType(named: "Hall", declarations: ["@Instantiated let reader: Reader", "@Instantiated let panel: Panel"]).replacingOccurrences(of: "@Instantiable", with: "@Instantiable(generateMock: .public)"),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles == ["Hall+SafeDIMock.swift": generatedFileHeader + """
		#if DEBUG
		extension Hall {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            reader: ((Db?) -> Reader)? = nil,
		            panel: ((Db??) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                reader: reader,
		                panel: panel
		            )
		        }

		        public var reader: ((Db?) -> Reader)? { __safeDI_storage.reader }
		        public var panel: ((Db??) -> Panel)? { __safeDI_storage.panel }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                reader: ((Db?) -> Reader)?,
		                panel: ((Db??) -> Panel)?
		            ) {
		                self.reader = reader
		                self.panel = panel
		            }

		            let reader: ((Db?) -> Reader)?
		            let panel: ((Db??) -> Panel)?
		        }
		    }

		    public static func mock(
		        db: Db? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Hall {
		        Hall.__safeDI_mock(db: db, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        db: Db? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Hall {
		        let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(db) } else { Reader(db: db) }
		        let panel = if let safeDIBuilder = safeDIOverrides.panel { safeDIBuilder(db.map { $0 }) } else { Panel(db: db.map { $0 }) }
		        return Hall(reader: reader, panel: panel)
		    }
		}

		extension Hall {
		    public enum __safeDI_Hall_mock_390431D92A794C77 {}
		}
		#endif
		"""])
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
