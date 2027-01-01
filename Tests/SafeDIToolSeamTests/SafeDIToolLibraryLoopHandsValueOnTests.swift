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

/// Three library screens that open one another, of which only the last receives `session`. The library type `CartScreen` takes
/// the session for the `SearchScreen` it builds and hands it to the app's builder of `HomeScreen` in a lazy wrapper. An app
/// that handed the wrapper on would put a new one around it each time a person goes from the cart to the home screen and back,
/// until freeing them overflows the stack.
struct SafeDIToolLibraryLoopHandsValueOnTests: ~Copyable {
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

	/// A wrapper more in each round would overflow the thread's stack of half a megabyte after about 2,000 rounds.
	@Test(arguments: ["ErasedInstantiator", "LazilyInstantiated"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsTheAppsValueOnAsItIs_whenLibraryScreensOpenOneAnotherTwentyThousandTimes(homeOfCart: String, reversed: Bool) async throws {
		let isLazy = homeOfCart == "LazilyInstantiated"
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let modules = try LibraryOwnTreeApp(
			name: "loop-hands-value-on",
			text: """
			// module: Base package: shop
			public protocol Screening: AnyObject {}
			\(type.type("Session", []))
			// module: HomeFeature package: shop
			import Base
			\(type.type("HomeScreen", isLibraryType: true, conformance: "Screening", fulfilling: nil, ["@Instantiated(fulfilledByType: \"CartScreen\") let cartBuilder: ErasedInstantiator<(), any Screening>"]))
			// module: SearchFeature package: shop
			import Base
			import HomeFeature
			\(type.type("SearchScreen", isLibraryType: true, conformance: "Screening", fulfilling: nil, ["@Instantiated let homeBuilder: Instantiator<HomeScreen>", "@Received let session: Session"]))
			// module: CartFeature package: shop
			import Base
			import SearchFeature
			\(type.type("CartScreen", isLibraryType: true, conformance: "Screening", fulfilling: nil, ["@Instantiated let searchBuilder: Instantiator<SearchScreen>", "@Instantiated(fulfilledByType: \"HomeScreen\") let home: \(homeOfCart)<\(isLazy ? "" : "(), ")any Screening>"]))
			// module: App package: shop
			import Base
			import HomeFeature
			import SearchFeature
			import CartFeature
			\(type.type("Root", isRoot: true, ["@Instantiated let session: Session", "@Instantiated let homeBuilder: Instantiator<HomeScreen>"]))
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			dependsOnlyOnImports: true,
		).modules(reversed: reversed)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(of: DifferentialValuePath(output: output, modules: modules), running: """
		import Foundation

		let thread = Thread {
		    let root = Root()
		    var home = root.homeBuilder.instantiate()
		    for _ in 0..<20_000 {
		        let cart = home.cartBuilder.instantiate() as! CartScreen
		        home = cart.home.\(isLazy ? "instance" : "instantiate()") as! HomeScreen
		    }
		    let search = (home.cartBuilder.instantiate() as! CartScreen).searchBuilder.instantiate()
		    print("the search reads the session of the root: \\(search.session === root.session)")
		    home = root.homeBuilder.instantiate()
		    print("the last screens are freed")
		    exit(0)
		}
		thread.stackSize = 512 * 1_024
		thread.start()
		while true {
		    sleep(1)
		}
		""", filesToDelete: &filesToDelete)
		guard let printed else { return }
		#expect(printed == """
		the search reads the session of the root: true
		the last screens are freed

		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
