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

	// MARK: Private

	private var filesToDelete: [URL]
}
