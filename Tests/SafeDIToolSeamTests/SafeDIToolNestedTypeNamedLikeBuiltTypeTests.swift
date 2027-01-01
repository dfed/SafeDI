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

/// A type that declares a nested type of the name of one that its tree builds: in the extension that SafeDI writes, the bare name is
/// the nested type, while the declarations of the tree mean the one at file scope. Each app is compared with the same types in one
/// module, where the nested type has a name of its own (`Style`).
struct SafeDIToolNestedTypeNamedLikeBuiltTypeTests: ~Copyable {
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

	/// `Row` of `Mid` takes the `Vent` of `Kit`, as `any Breeze`, which the nested type conforms to as well, or as itself. The library
	/// type `Home` or the app’s `Root` declares the nested type.
	@Test(arguments: NestedIn.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenTypeWithTreeNestsTypeOfNameOfTypeItsTreeBuilds(nestedIn: NestedIn, readsProtocol: Bool) async throws {
		try await expectSameValuesAsOneModule(nestedIn: nestedIn, readsProtocol: readsProtocol, mock: nil, probe: "Root()")
	}

	/// The app’s `Clip` fills the place of `List`, which `Screen` of the same library builds, so `Root` writes the closure that builds it without a body of
	/// `List`. `Root` nests a type of the name of `Clip`, or of the place’s protocol.
	@Test(arguments: ["Clip", "Badge"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenRootNestsTypeOfNameOfTypeInPlaceOfLibraryType(nestedName: String) async throws {
		try await expectSameValuesAsOneModule(probe: "Root()") { isOneModule in
			Self.textOfFilledPlace(nestedName: isOneModule ? "Style" : nestedName)
		}
	}

	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWhatOneModuleBuilds_whenMockedTypeNestsTypeOfNameOfTypeItsTreeBuilds(readsProtocol: Bool, isPublic: Bool) async throws {
		try await expectSameValuesAsOneModule(nestedIn: .libraryType, readsProtocol: readsProtocol, mock: isPublic ? "generateMock: .public" : "generateMock: true", probe: "Home.mock()")
	}

	/// The mocked type is an instance of a generic one, `Crate<Int>`, whose name Swift takes in no type alias’s name. The macro
	/// refuses a public mock of an extension.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWhatOneModuleBuilds_whenMockedGenericTypeNestsTypeOfNameOfTypeItsTreeBuilds() async throws {
		try await expectSameValuesAsOneModule(probe: "Crate<Int>.mock()") { isOneModule in
			"""
			// module: Kit package: shop
			public protocol Breeze {}
			@Instantiable(fulfillingAdditionalTypes: [(any Breeze).self])
			public final class Vent: Instantiable, Breeze {
				public init() {}
			}
			@Instantiable(generateMock: true)
			public final class Row: Instantiable {
				public init(vent: any Breeze) { self.vent = vent }
				@Instantiated public let vent: any Breeze
			}
			// module: App package: shop
			import Kit
			public final class Crate<Content> {
				public struct \(isOneModule ? "Style" : "Vent"): Breeze {
					public init() {}
				}
				public init(row: Row) { self.row = row }
				public let row: Row
			}
			@Instantiable(generateMock: true)
			extension Crate<Int>: Instantiable {
				public static func instantiate(row: Row) -> Crate<Int> { Crate<Int>(row: row) }
			}
			"""
		}
	}

	/// The nested `Lamp` has the name of no type at file scope, no type of the tree reads the `Knob` there, and code outside the file
	/// can’t name the nested `Row`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_namesApartOnlyNestedTypesWhoseNamesTheTreeWrites_whenRootNestsSeveral() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public protocol Breeze {}
				@Instantiable
				public final class Knob: Instantiable {
				    public init() {}
				}
				@Instantiable(fulfillingAdditionalTypes: [(any Breeze).self])
				public final class Vent: Instantiable, Breeze {
				    public init() {}
				}
				@Instantiable
				public final class Row: Instantiable {
				    public init(vent: any Breeze) { self.vent = vent }
				    @Instantiated let vent: any Breeze
				}
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public struct Vent: Breeze {}
				    public struct Lamp {}
				    public struct Knob {}
				    private struct Row {}
				    public init(rows: Rows) { self.rows = rows }
				    @Instantiated let rows: Rows
				}
				@Instantiable
				public final class Rows: Instantiable {
				    public init(row: Row) { self.row = row }
				    @Instantiated let row: Row
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(try #require(output.generatedFiles?["Knob+SafeDI.swift"]) == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		private typealias __safeDI_init_Root_Vent_ = Vent
		extension Root {
		    public convenience init() {
		        typealias Vent = __safeDI_init_Root_Vent_
		        func __safeDI_row() -> Row {
		            let vent: any Breeze = Vent()
		            return Row(vent: vent)
		        }
		        func __safeDI_rows() -> Rows {
		            let row: Row = __safeDI_row()
		            return Rows(row: row)
		        }
		        let rows: Rows = __safeDI_rows()
		        self.init(rows: rows)
		    }
		}
		""")
	}

	/// Each body that `Root`’s function writes is read once: the steps grow by the same number with every room. Nothing is read for a root that nests
	/// no type of a name at file scope.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_readsBodiesInProportionToRooms_whenRootNestsTypeOfNameOfTypeItsTreeBuilds() async throws {
		var steps = [Int]()
		for roomCount in [8, 16, 32] {
			try await steps.append(stepCount(nestedName: "Vent", roomCount: roomCount))
		}
		#expect(steps == [41, 81, 161])
		#expect(try await stepCount(nestedName: "Lamp", roomCount: 32) == 0)
	}

	// MARK: Private

	/// How often a run looks for the names that types nested in `Root` hide, where `Root` builds `roomCount` rooms, each with a `Vent`.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func stepCount(nestedName: String, roomCount: Int) async throws -> Int {
		let rooms = (0..<roomCount).map { index in
			"""
			@Instantiable
			public final class Room\(index): Instantiable {
			    public init(vent: Vent) { self.vent = vent }
			    @Instantiated let vent: Vent
			}
			"""
		}
		let members = (0..<roomCount).map { "room\($0): Room\($0)" }
		let root = """
		@Instantiable
		public final class Vent: Instantiable {
		    public init() {}
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public struct \(nestedName) {}
		    public init(\(members.joined(separator: ", "))) {
		\((0..<roomCount).map { "        self.room\($0) = room\($0)" }.joined(separator: "\n"))
		    }
		\(members.map { "    @Instantiated let \($0)" }.joined(separator: "\n"))
		}
		"""
		let work = GenerationWorkTotals()
		_ = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolTest(swiftFileContent: [(rooms + [root]).joined(separator: "\n")], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
		}
		return work.recorded.reduce(0) { $1.step == .findingNamesHiddenInExtensions ? $0 + $1.elementCount : $0 }
	}

	private var filesToDelete: [URL]

	enum NestedIn: CaseIterable, Sendable {
		case libraryType
		case rootOfApp
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectSameValuesAsOneModule(nestedIn: NestedIn, readsProtocol: Bool, mock: String?, probe: String) async throws {
		try await expectSameValuesAsOneModule(probe: probe) { isOneModule in
			Self.text(nestedIn: nestedIn, nestedName: isOneModule ? "Style" : "Vent", readsProtocol: readsProtocol, mock: mock)
		}
	}

	/// Expects `probe` to build in three modules what it builds in one, however the modules are listed and the properties ordered.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectSameValuesAsOneModule(probe: String, text: (_ isOneModule: Bool) -> String) async throws {
		func app(isOneModule: Bool) -> LibraryOwnTreeApp {
			LibraryOwnTreeApp(name: "nested-like-built-type", text: text(isOneModule), openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}
		for integration in MultiModuleIntegration.allCases {
			var files = [URL]()
			defer { filesToDelete += files }
			try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
				name: "nested-like-built-type",
				modules: app(isOneModule: false).modules(reversed: false),
				integration: integration,
				oneModule: app(isOneModule: true).oneModule(reversed: false),
				probe: probe,
				filesToDelete: &files,
			)
		}
	}

	private static func textOfFilledPlace(nestedName: String) -> String {
		"""
		// module: Plans package: shop
		public protocol Badge {}
		@Instantiable(generateDependencyTree: true)
		public final class List: Instantiable {
			public init(badge: any Badge) { self.badge = badge }
			@Instantiated public let badge: any Badge
		}
		@Instantiable(generateDependencyTree: true)
		public final class Screen: Instantiable {
			public init(list: List) { self.list = list }
			@Instantiated public let list: List
		}
		// module: App package: shop
		import Plans
		@Instantiable
		public final class Pin: Instantiable {
			public init() {}
		}
		@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
		public final class Clip: Instantiable, Badge {
			public init(pin: Pin) { self.pin = pin }
			@Received public let pin: Pin
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public struct \(nestedName) {}
			public init(pin: Pin, screen: Screen) {
				self.pin = pin
				self.screen = screen
			}
			@Instantiated public let pin: Pin
			@Instantiated public let screen: Screen
		}
		"""
	}

	private static func text(nestedIn: NestedIn, nestedName: String, readsProtocol: Bool, mock: String?) -> String {
		let nested = "public struct \(nestedName): Breeze {\n\t\tpublic init() {}\n\t}"
		let vent = readsProtocol ? "any Breeze" : "Vent"
		return """
		// module: Kit package: shop
		public protocol Breeze {}
		@Instantiable(fulfillingAdditionalTypes: [(any Breeze).self])
		public final class Vent: Instantiable, Breeze {
			public init() {}
		}
		// module: Mid package: shop
		import Kit
		@Instantiable
		public final class Row: Instantiable {
			public init(vent: \(vent)) { self.vent = vent }
			@Instantiated public let vent: \(vent)
		}
		@Instantiable(generateDependencyTree: true\(mock.map { ", \($0)" } ?? ""))
		public final class Home: Instantiable {
			\(nestedIn == .libraryType ? nested : "")
			public init(row: Row) { self.row = row }
			@Instantiated public let row: Row
		}
		// module: App package: shop
		import Kit
		import Mid
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			\(nestedIn == .rootOfApp ? nested : "")
			public init(home: Home, row: Row) {
				self.home = home
				self.row = row
			}
			@Instantiated public let home: Home
			@Instantiated public let row: Row
		}
		"""
	}
}
