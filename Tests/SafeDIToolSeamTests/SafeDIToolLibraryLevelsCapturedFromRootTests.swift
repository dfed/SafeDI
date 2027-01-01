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

/// The levels that a library's initializer is handed and that each function around a loop reads: a function captures the one
/// the initializer binds where every call would hand it that one, and takes it as a parameter wherever a call hands another.
struct SafeDIToolLibraryLevelsCapturedFromRootTests: ~Copyable {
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

	/// Each page of `Shelf` leads back to it, so the functions around the loop need both levels in every round, and every round has
	/// the ones that the initializer was handed.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsEachLevelOnceBesideTheFunctions_whenEveryRoundOfALoopReadsTheInitializersOwn() async throws {
		try await expectLibraryCode(of: Self.shelves(2), """
		extension Library {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_Cover1Carrier<__safeDI_Built> {
		        public let shelfBuilder: __safeDI_Cover1Carrier_Shelf<__safeDI_Built>

		        public init(shelfBuilder: __safeDI_Cover1Carrier_Shelf<__safeDI_Built>) {
		            self.shelfBuilder = shelfBuilder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_Cover1Carrier_Shelf<__safeDI_Built> {
		        public let page1Builder: __safeDI_Cover1Carrier_Page1<__safeDI_Built>

		        public init(page1Builder: __safeDI_Cover1Carrier_Page1<__safeDI_Built>) {
		            self.page1Builder = page1Builder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_Cover1Carrier_Page1<__safeDI_Built> {
		        public let cover1: (Instantiator<Shelf>) -> __safeDI_Built

		        public init(cover1: @escaping (Instantiator<Shelf>) -> __safeDI_Built) {
		            self.cover1 = cover1
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_Cover2Carrier<__safeDI_Built> {
		        public let shelfBuilder: __safeDI_Cover2Carrier_Shelf<__safeDI_Built>

		        public init(shelfBuilder: __safeDI_Cover2Carrier_Shelf<__safeDI_Built>) {
		            self.shelfBuilder = shelfBuilder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_Cover2Carrier_Shelf<__safeDI_Built> {
		        public let page2Builder: (Instantiator<Page1>) -> __safeDI_Cover2Carrier_Page2<__safeDI_Built>

		        public init(page2Builder: @escaping (Instantiator<Page1>) -> __safeDI_Cover2Carrier_Page2<__safeDI_Built>) {
		            self.page2Builder = page2Builder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_Cover2Carrier_Page2<__safeDI_Built> {
		        public let cover2: (Instantiator<Shelf>) -> __safeDI_Built

		        public init(cover2: @escaping (Instantiator<Shelf>) -> __safeDI_Built) {
		            self.cover2 = cover2
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_cover1Builder: __safeDI_Cover1Carrier<any Cover1>, __safeDI_cover2Builder: __safeDI_Cover2Carrier<any Cover2>) {
		        let __safeDI_cover2Builder_shelfBuilder = __safeDI_cover2Builder.shelfBuilder
		        let __safeDI_cover1Builder_shelfBuilder = __safeDI_cover1Builder.shelfBuilder
		        @inline(never) func __safeDI_shelfBuilder() -> Shelf {
		            let page1Builder = Instantiator<Page1> {
		                __safeDI_page1Builder(up: __safeDI_cover1Builder_shelfBuilder.page1Builder)
		            }
		            let __safeDI_cover2Builder_shelfBuilder_page2Builder = __safeDI_cover2Builder_shelfBuilder.page2Builder(page1Builder)
		            let page2Builder = Instantiator<Page2> {
		                __safeDI_page2Builder(up: __safeDI_cover2Builder_shelfBuilder_page2Builder)
		            }
		            return Shelf(page1Builder: page1Builder, page2Builder: page2Builder)
		        }
		        @inline(never) func __safeDI_page1Builder(up: __safeDI_Cover1Carrier_Page1<any Cover1>) -> Page1 {
		            let shelfBuilder = Instantiator<Shelf>(__safeDI_shelfBuilder)
		            let cover1: any Cover1 = up.cover1(shelfBuilder)
		            return Page1(cover1: cover1, shelfBuilder: shelfBuilder)
		        }
		        @inline(never) func __safeDI_page2Builder(up: __safeDI_Cover2Carrier_Page2<any Cover2>) -> Page2 {
		            let shelfBuilder = Instantiator<Shelf>(__safeDI_shelfBuilder)
		            let cover2: any Cover2 = up.cover2(shelfBuilder)
		            return Page2(cover2: cover2, shelfBuilder: shelfBuilder)
		        }
		        let shelfBuilder = Instantiator<Shelf>(__safeDI_shelfBuilder)
		        self.init(shelfBuilder: shelfBuilder)
		    }
		}

		public typealias __safeDI_Lib_Library = Library

		extension Library {
		    public enum __safeDI_Library_F0B6D64006DAC96C {}
		}
		""")
	}

	/// Every function here is `@Sendable`, and so is the level of the shelf, which both of them read. A level is no value that the
	/// initializer declares, so what asks whether such a function captures a plain lazy wrapper must find none there.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_capturesLevelInSendableFunctions_whenEveryWayOfALoopOpensThroughASendableInstantiator() async throws {
		try await expectLibraryCode(of: Self.shelfOfSendableBuilders, """
		extension Library {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_Cover1Carrier_Page1<__safeDI_Built> {
		        public let cover1: (SendableInstantiator<Shelf>) -> __safeDI_Built

		        public init(cover1: @escaping (SendableInstantiator<Shelf>) -> __safeDI_Built) {
		            self.cover1 = cover1
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_Cover1SendableCarrier<__safeDI_Built>: Sendable {
		        public let shelfBuilder_Sendable: __safeDI_Cover1SendableCarrier_Shelf<__safeDI_Built>

		        public init(shelfBuilder_Sendable: __safeDI_Cover1SendableCarrier_Shelf<__safeDI_Built>) {
		            self.shelfBuilder_Sendable = shelfBuilder_Sendable
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_Cover1SendableCarrier_Shelf<__safeDI_Built>: Sendable {
		        public let page1Builder: @Sendable () -> __safeDI_Cover1Carrier_Page1<__safeDI_Built>

		        public init(page1Builder: @escaping @Sendable () -> __safeDI_Cover1Carrier_Page1<__safeDI_Built>) {
		            self.page1Builder = page1Builder
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_cover1SendableBuilder: __safeDI_Cover1SendableCarrier<any Cover1>) {
		        let __safeDI_cover1SendableBuilder_shelfBuilder_Sendable = __safeDI_cover1SendableBuilder.shelfBuilder_Sendable
		        @inline(never) @Sendable nonisolated func __safeDI_shelfBuilder() -> Shelf {
		            let page1Builder = SendableInstantiator<Page1> {
		                __safeDI_page1Builder(up: __safeDI_cover1SendableBuilder_shelfBuilder_Sendable.page1Builder())
		            }
		            return Shelf(page1Builder: page1Builder)
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_page1Builder(up: __safeDI_Cover1Carrier_Page1<any Cover1>) -> Page1 {
		            let shelfBuilder = SendableInstantiator<Shelf>(__safeDI_shelfBuilder)
		            let cover1: any Cover1 = up.cover1(shelfBuilder)
		            return Page1(cover1: cover1, shelfBuilder: shelfBuilder)
		        }
		        let shelfBuilder = SendableInstantiator<Shelf>(__safeDI_shelfBuilder)
		        self.init(shelfBuilder: shelfBuilder)
		    }
		}

		public typealias __safeDI_Lib_Library = Library

		extension Library {
		    public enum __safeDI_Library_E6D0645E8AF9AB61 {}
		}
		""")
	}

	/// `Shelf` hands its places the key that `Library` makes, so `Library` asks for each level with that key before it opens the
	/// shelf. Such a level is made by a call, and the functions around the loop go on taking it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsLevelOn_whenTheInitializerMakesItByACall() async throws {
		try await expectLibraryCode(of: Self.shelvesBehindKey, """
		extension Library {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_Cover1Carrier<__safeDI_Built> {
		        public let shelfBuilder: (Key) -> __safeDI_Cover1Carrier_Shelf<__safeDI_Built>

		        public init(shelfBuilder: @escaping (Key) -> __safeDI_Cover1Carrier_Shelf<__safeDI_Built>) {
		            self.shelfBuilder = shelfBuilder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_Cover1Carrier_Shelf<__safeDI_Built> {
		        public let page1Builder: __safeDI_Cover1Carrier_Page1<__safeDI_Built>

		        public init(page1Builder: __safeDI_Cover1Carrier_Page1<__safeDI_Built>) {
		            self.page1Builder = page1Builder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_Cover1Carrier_Page1<__safeDI_Built> {
		        public let cover1: (Instantiator<Shelf>) -> __safeDI_Built

		        public init(cover1: @escaping (Instantiator<Shelf>) -> __safeDI_Built) {
		            self.cover1 = cover1
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_cover1Builder: __safeDI_Cover1Carrier<any Cover1>) {
		        let key = Key()
		        @inline(never) func __safeDI_shelfBuilder(up: __safeDI_Cover1Carrier_Shelf<any Cover1>) -> Shelf {
		            let page1Builder = Instantiator<Page1> {
		                __safeDI_page1Builder(up: up.page1Builder, up_above: up)
		            }
		            return Shelf(page1Builder: page1Builder)
		        }
		        @inline(never) func __safeDI_page1Builder(up: __safeDI_Cover1Carrier_Page1<any Cover1>, up_above: __safeDI_Cover1Carrier_Shelf<any Cover1>) -> Page1 {
		            let shelfBuilder = Instantiator<Shelf> {
		                __safeDI_shelfBuilder(up: up_above)
		            }
		            let cover1: any Cover1 = up.cover1(shelfBuilder)
		            return Page1(cover1: cover1, shelfBuilder: shelfBuilder)
		        }
		        let __safeDI_cover1Builder_shelfBuilder = __safeDI_cover1Builder.shelfBuilder(key)
		        let shelfBuilder = Instantiator<Shelf> {
		            __safeDI_shelfBuilder(up: __safeDI_cover1Builder_shelfBuilder)
		        }
		        self.init(key: key, shelfBuilder: shelfBuilder)
		    }
		}

		public typealias __safeDI_Lib_Library = Library

		extension Library {
		    public enum __safeDI_Library_215BA699AF19530B {}
		}
		""")
	}

	/// `Hall` opens the shelf too, with a level of its own. So one call hands the function of the shelf the level that the
	/// initializer reads for `Library`, and another the level of `Hall`: each round keeps the one that its own way was opened with.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsLevelOn_whenOneOfSeveralCallsHandsAnotherOne() async throws {
		try await expectLibraryCode(of: Self.shelvesBesideHall, """
		extension Library {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_Cover1Carrier<__safeDI_Built> {
		        public let shelfBuilder: __safeDI_Cover1Carrier_Shelf<__safeDI_Built>
		        public let hall: (Instantiator<Shelf>) -> __safeDI_Cover1Carrier_Hall<__safeDI_Built>

		        public init(shelfBuilder: __safeDI_Cover1Carrier_Shelf<__safeDI_Built>, hall: @escaping (Instantiator<Shelf>) -> __safeDI_Cover1Carrier_Hall<__safeDI_Built>) {
		            self.shelfBuilder = shelfBuilder
		            self.hall = hall
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_Cover1Carrier_Shelf<__safeDI_Built> {
		        public let page1Builder: __safeDI_Cover1Carrier_Page1<__safeDI_Built>

		        public init(page1Builder: __safeDI_Cover1Carrier_Page1<__safeDI_Built>) {
		            self.page1Builder = page1Builder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_Cover1Carrier_Hall<__safeDI_Built> {
		        public let shelfBuilder: __safeDI_Cover1Carrier_Shelf<__safeDI_Built>

		        public init(shelfBuilder: __safeDI_Cover1Carrier_Shelf<__safeDI_Built>) {
		            self.shelfBuilder = shelfBuilder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_Cover1Carrier_Page1<__safeDI_Built> {
		        public let cover1: (Instantiator<Shelf>) -> __safeDI_Built

		        public init(cover1: @escaping (Instantiator<Shelf>) -> __safeDI_Built) {
		            self.cover1 = cover1
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_cover1Builder: __safeDI_Cover1Carrier<any Cover1>) {
		        @inline(never) func __safeDI_shelfBuilder(up: __safeDI_Cover1Carrier_Shelf<any Cover1>) -> Shelf {
		            let page1Builder = Instantiator<Page1> {
		                __safeDI_page1Builder(up: up.page1Builder, up_above: up)
		            }
		            return Shelf(page1Builder: page1Builder)
		        }
		        @inline(never) func __safeDI_page1Builder(up: __safeDI_Cover1Carrier_Page1<any Cover1>, up_above: __safeDI_Cover1Carrier_Shelf<any Cover1>) -> Page1 {
		            let shelfBuilder = Instantiator<Shelf> {
		                __safeDI_shelfBuilder(up: up_above)
		            }
		            let cover1: any Cover1 = up.cover1(shelfBuilder)
		            return Page1(cover1: cover1, shelfBuilder: shelfBuilder)
		        }
		        let __safeDI_cover1Builder_shelfBuilder = __safeDI_cover1Builder.shelfBuilder
		        let shelfBuilder = Instantiator<Shelf> {
		            __safeDI_shelfBuilder(up: __safeDI_cover1Builder_shelfBuilder)
		        }
		        @inline(never) func __safeDI_hall(up: __safeDI_Cover1Carrier_Hall<any Cover1>) -> Hall {
		            let shelfBuilder = Instantiator<Shelf> {
		                __safeDI_shelfBuilder(up: up.shelfBuilder)
		            }
		            return Hall(shelfBuilder: shelfBuilder)
		        }
		        let hall: Hall = __safeDI_hall(up: __safeDI_cover1Builder.hall(shelfBuilder))
		        self.init(shelfBuilder: shelfBuilder, hall: hall)
		    }
		}

		public typealias __safeDI_Lib_Library = Library

		extension Library {
		    public enum __safeDI_Library_30CE4AD6383037DF {}
		}
		""")
	}

	/// A page more brings a place, its functions and its level, and none of the functions before it takes the new level. With a
	/// parameter for each level, the code of `n` pages would grow with `n` times `n`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesAsMuchForEachFurtherPage_whenEveryPageLeadsBackToTheShelf() async throws {
		var sizes = [Int]()
		// The same number of digits in every label, so that each page is written in as many characters.
		for pages in [10, 20, 40] {
			try await sizes.append(libraryCode(of: Self.shelves(pages, from: 100), compiled: false).utf8.count)
		}
		// Twenty further pages after ten further ones, with a tenth more allowed.
		#expect((sizes[2] - sizes[1]) * 10 <= (sizes[1] - sizes[0]) * 22)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private mutating func expectLibraryCode(of types: [String], _ expected: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let code = try await libraryCode(of: types)
		#expect(code == generatedFileHeader + expected, sourceLocation: sourceLocation)
	}

	/// The code of a library module that declares `types`.
	private mutating func libraryCode(of types: [String], compiled: Bool = true) async throws -> String {
		let library = ModuleFixture(name: "Lib", packageName: "Shop", swiftFileContent: types)
		let output = try await executeSafeDIToolMultiModuleTest(modules: [library], integration: .moduleInfo, compileVerification: compiled ? .recordingIssues : .skipped, filesToDelete: &filesToDelete)
		let files = try #require(output.modules["Lib"]?.generatedFiles)
		return files.sorted { $0.key < $1.key }.map(\.value).joined()
	}

	/// A library that opens a shelf of `count` pages, each of which holds a place and opens the shelf again.
	private static func shelves(_ count: Int, from first: Int = 1) -> [String] {
		let pages = first..<(first + count)
		return pages.map { "public protocol Cover\($0): AnyObject {}" } + [
			seamFixtureType(named: "Library", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let shelfBuilder: Instantiator<Shelf>"]),
			seamFixtureType(named: "Shelf", isFinalClass: true, declarations: pages.map { "@Instantiated let page\($0)Builder: Instantiator<Page\($0)>" }),
		] + pages.map { page(number: $0) }
	}

	private static func page(number: Int) -> String {
		seamFixtureType(named: "Page\(number)", isFinalClass: true, declarations: ["@Instantiated let cover\(number): any Cover\(number)", "@Instantiated let shelfBuilder: Instantiator<Shelf>"])
	}

	private static let shelfOfSendableBuilders = [
		"public protocol Cover1: AnyObject {}",
		seamFixtureType(named: "Library", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let shelfBuilder: SendableInstantiator<Shelf>"]),
		seamFixtureType(named: "Shelf", isFinalClass: true, declarations: ["@Instantiated let page1Builder: SendableInstantiator<Page1>"], conformances: ", @unchecked Sendable"),
		seamFixtureType(named: "Page1", isFinalClass: true, declarations: ["@Instantiated let cover1: any Cover1", "@Instantiated let shelfBuilder: SendableInstantiator<Shelf>"], conformances: ", @unchecked Sendable"),
	]

	private static let shelvesBehindKey = [
		"public protocol Cover1: AnyObject {}",
		seamFixtureType(named: "Key", isFinalClass: true, declarations: []),
		seamFixtureType(named: "Library", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let key: Key", "@Instantiated let shelfBuilder: Instantiator<Shelf>"]),
		seamFixtureType(named: "Shelf", isFinalClass: true, declarations: ["@Instantiated let page1Builder: Instantiator<Page1>"]),
		page(number: 1),
	]

	private static let shelvesBesideHall = [
		"public protocol Cover1: AnyObject {}",
		seamFixtureType(named: "Library", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let shelfBuilder: Instantiator<Shelf>", "@Instantiated let hall: Hall"]),
		seamFixtureType(named: "Hall", isFinalClass: true, declarations: ["@Instantiated let shelfBuilder: Instantiator<Shelf>"]),
		seamFixtureType(named: "Shelf", isFinalClass: true, declarations: ["@Instantiated let page1Builder: Instantiator<Page1>"]),
		page(number: 1),
	]
}
