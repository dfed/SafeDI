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

/// Library screens that open one another in a circle and hand on a value that none of them reads. Where a screen’s initializer
/// puts a new lazy value around that of the screen before, freeing the screens overflows the stack.
struct SafeDIToolLibraryLoopHandsUnreadValueOnTests: ~Copyable {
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

	/// A wrapper more in each round would overflow the thread's stack of half a megabyte after about 1,000 rounds.
	@Test(arguments: Circle.all, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsUnreadValueOnAsItIs_whenLibraryScreensOpenOneAnotherTwentyThousandTimes(circle: Circle, reversed: Bool) async throws {
		let modules = circle.app.modules(reversed: reversed)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(of: DifferentialValuePath(output: output, modules: modules), running: """
		import Foundation

		let thread = Thread {
		    let root = Root()
		    var feed = root.feedBuilder.instantiate()
		    for _ in 0..<20_000 {
		        feed = (feed.postBuilder.instantiate()\(circle.isClosedByApp ? " as! Post" : "")).feedBuilder.instantiate()
		    }
		    print("the last reader takes the draft of the root: \\(\(circle.comparison))")
		    feed = root.feedBuilder.instantiate()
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
		the last reader takes the draft of the root: true
		the last screens are freed

		""")
	}

	/// How the screens hand the value on.
	struct Circle: CustomTestStringConvertible {
		/// How the reader of the value declares it.
		let receive: String
		/// How the app declares the value, or `nil` where it has none.
		let declaration: String?
		/// The wrapper of each builder of a screen.
		let builder: String
		/// Whether a type of the app opens the feed again, in place of a library type.
		let isClosedByApp: Bool

		static let all = ["Instantiator", "SendableInstantiator"].flatMap { builder in
			[false, true].flatMap { isClosedByApp in
				[
					("@Received let draft: Draft", "@Instantiated let draft: Draft"),
					("@Received let draft: Draft", "@Instantiated let draft: SendableLazilyInstantiated<Draft>"),
					("@Received(onlyIfAvailable: true) let draft: Draft?", "@Instantiated let draft: Draft"),
					("@Received(onlyIfAvailable: true) let draft: Draft?", nil),
				].map { receive, declaration in
					Circle(receive: receive, declaration: declaration, builder: builder, isClosedByApp: isClosedByApp)
				}
			}
		}

		var testDescription: String {
			"\(receive), \(declaration ?? "no draft"), \(builder), \(isClosedByApp ? "closed by the app" : "closed by the library")"
		}

		/// Whether the last reader and the root hold the same draft, or both none.
		var comparison: String {
			let read = "feed.readerBuilder.instantiate().draft"
			return if let declaration {
				"\(read) === root.draft\(declaration.contains("LazilyInstantiated") ? ".instance" : "")"
			} else {
				"\(read) == nil"
			}
		}

		var app: LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let post = type.type("Post", isLibraryType: !isClosedByApp, conformance: isClosedByApp ? "Page" : nil, fulfilling: isClosedByApp ? "Page" : nil, ["@Instantiated let feedBuilder: \(builder)<Feed>"])
			return LibraryOwnTreeApp(
				name: "loop-hands-unread-value-on",
				text: """
				// module: Base package: shop
				public protocol Page: AnyObject, Sendable {}
				\(type.type("Draft", []))
				// module: Screens package: shop
				import Base
				\(type.type("Reader", [receive]))
				\(type.type("Feed", isLibraryType: true, ["\(isClosedByApp ? "@Instantiated(fulfilledByType: \"Page\") let postBuilder: \(builder == "Instantiator" ? "" : "Sendable")ErasedInstantiator<(), any Page>" : "@Instantiated let postBuilder: \(builder)<Post>")", "@Instantiated let readerBuilder: \(builder)<Reader>"]))
				\(isClosedByApp ? "" : post)
				// module: App package: shop
				import Base
				import Screens
				\(isClosedByApp ? post : "")
				\(type.type("Root", isRoot: true, (declaration.map { [$0] } ?? []) + ["@Instantiated let feedBuilder: Instantiator<Feed>"]))
				""",
				openAsWrittenUntil: nil,
				openReversedUntil: nil,
				rejection: nil,
				reversedRejection: nil,
			)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
