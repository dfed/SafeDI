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

/// A library page whose related strip, which another library fills, opens pages again: an app may go round such a loop for as
/// long as it runs. What a page holds must not depend on how many pages were open before it, so the generated code hands the
/// closure that fills the strip on as it is, and never inside a new closure for each page.
struct SafeDIToolLibraryLoopKeepsNothingPerRoundTests: ~Copyable {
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

	/// Each round that kept a closure would hold at least 32 bytes more, so 990 of them more than twice the limit.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_holdsAsMuchAfterThousandRoundsAsAfterTen_whenLoopHandsFillOfPlaceOn(swiftLanguageMode: String, reversed: Bool) async throws {
		let modules = LibraryOwnTreeApp(
			name: "pages",
			text: Self.pages,
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			swiftLanguageMode: swiftLanguageMode,
		).modules(reversed: reversed)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(of: DifferentialValuePath(output: output, modules: modules), running: """
		#if canImport(Darwin)
		import Darwin
		func bytesInUse() -> Int {
		    var statistics = malloc_statistics_t()
		    malloc_zone_statistics(nil, &statistics)
		    return Int(statistics.size_in_use)
		}
		#else
		import Glibc
		// Swift’s Glibc module leaves out malloc.h.
		@_silgen_name("malloc_info")
		func malloc_info(_ options: Int32, _ stream: UnsafeMutablePointer<FILE>) -> Int32
		/// What the last lines of the report add up to: the memory taken from the system less what is free in it.
		func bytesInUse() -> Int {
		    var text: UnsafeMutablePointer<CChar>?
		    var length = 0
		    let stream = open_memstream(&text, &length)!
		    _ = malloc_info(0, stream)
		    fclose(stream)
		    defer { free(text) }
		    let totals = String(cString: text!).split(separator: "\\n").suffix(8).map { line in Int(line.split(separator: "\\"").last { $0.allSatisfy(\\.isNumber) } ?? "0")! }
		    return totals[3] + totals[2] - totals[1] - totals[0]
		}
		#endif

		func openNext(after page: Page) -> Page {
		    let strip = page.readerBuilder.instantiate().contentBuilder.instantiate().related as! Strip
		    return strip.rowBuilder.instantiate().page
		}

		func walk() {
		    let root = Root()
		    var page = root.offers.shopBuilder.instantiate().pageBuilder.instantiate()
		    for _ in 0..<10 {
		        page = openNext(after: page)
		    }
		    let bytesAfterTen = bytesInUse()
		    for _ in 10..<1_000 {
		        page = openNext(after: page)
		    }
		    print("holds what it held after ten rounds: \\(bytesInUse() - bytesAfterTen < 990 * 16)")
		}

		walk()
		""", filesToDelete: &filesToDelete)
		guard let printed else { return }
		#expect(printed == """
		holds what it held after ten rounds: true

		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Badge`, of the app, reads the lamp nearest to it, so what fills a page’s strip takes a lamp: the one that `Reader` makes,
	/// or the app’s own where the page opens its content itself.
	private static let pages = """
	// module: Pages package: shop
	import SafeDI
	public protocol Related: AnyObject, Sendable {}
	public protocol Badge: AnyObject, Sendable {}
	@Instantiable
	public final class Lamp: Instantiable, @unchecked Sendable {
	    public init() {}
	}
	@Instantiable
	public final class Content: Instantiable, @unchecked Sendable {
	    public init(related: any Related) { self.related = related }
	    @Instantiated public let related: any Related
	}
	@Instantiable
	public final class Reader: Instantiable, @unchecked Sendable {
	    public init(contentBuilder: Instantiator<Content>, lamp: Lamp) { self.contentBuilder = contentBuilder; self.lamp = lamp }
	    @Instantiated public let contentBuilder: Instantiator<Content>
	    @Instantiated public let lamp: Lamp
	}
	@Instantiable(generateDependencyTree: true)
	public final class Page: Instantiable, @unchecked Sendable {
	    public init(readerBuilder: Instantiator<Reader>, contentBuilder: Instantiator<Content>) { self.readerBuilder = readerBuilder; self.contentBuilder = contentBuilder }
	    @Instantiated public let readerBuilder: Instantiator<Reader>
	    @Instantiated public let contentBuilder: Instantiator<Content>
	}
	// module: Shops package: shop
	import Pages
	import SafeDI
	@Instantiable
	public final class Row: Instantiable, @unchecked Sendable {
	    public init(page: Page) { self.page = page }
	    @Instantiated public let page: Page
	}
	@Instantiable(fulfillingAdditionalTypes: [(any Related).self])
	public final class Strip: Instantiable, Related, @unchecked Sendable {
	    public init(rowBuilder: Instantiator<Row>, badge: any Badge) { self.rowBuilder = rowBuilder; self.badge = badge }
	    @Instantiated public let rowBuilder: Instantiator<Row>
	    @Instantiated public let badge: any Badge
	}
	@Instantiable(generateDependencyTree: true)
	public final class Shop: Instantiable, @unchecked Sendable {
	    public init(pageBuilder: Instantiator<Page>) { self.pageBuilder = pageBuilder }
	    @Instantiated public let pageBuilder: Instantiator<Page>
	}
	// module: Offers package: shop
	import Pages
	import Shops
	import SafeDI
	public protocol Deal: AnyObject, Sendable {}
	@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
	public final class OfferBadge: Instantiable, Badge, @unchecked Sendable {
	    public init(deal: any Deal) { self.deal = deal }
	    @Instantiated public let deal: any Deal
	}
	@Instantiable(generateDependencyTree: true)
	public final class OfferList: Instantiable, @unchecked Sendable {
	    public init(shopBuilder: Instantiator<Shop>) { self.shopBuilder = shopBuilder }
	    @Instantiated public let shopBuilder: Instantiator<Shop>
	}
	// module: App package: shop
	import Pages
	import Shops
	import Offers
	import SafeDI
	@Instantiable(fulfillingAdditionalTypes: [(any Deal).self])
	final class AppBadge: Instantiable, Deal, @unchecked Sendable {
	    init(lamp: Lamp?) { self.lamp = lamp }
	    @Received(onlyIfAvailable: true) let lamp: Lamp?
	}
	@Instantiable(isRoot: true)
	final class Root: Instantiable, @unchecked Sendable {
	    init(offers: OfferList, lamp: Lamp) { self.offers = offers; self.lamp = lamp }
	    @Instantiated let offers: OfferList
	    @Instantiated let lamp: Lamp
	}
	"""
}
