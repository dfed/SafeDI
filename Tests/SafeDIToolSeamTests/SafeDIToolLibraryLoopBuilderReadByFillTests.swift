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

/// A loop of a library whose types never read the builder it closes on: only what an app's library type above it fills one
/// of its places with does, only if available, since nothing declares the builder before the loop's first round. That library
/// type leaves the library's second place open, so its levels hand the builder on, in the form every round has.
///
/// `Courier` and `Cache`, which holds `courierBuilder`, build each other, and `Courier` builds the `Editor` that opens the
/// library type `Loader`. `Mixer`, in a module above, builds `Courier` and fills `Loader`'s `providing` with `Monitor`, which
/// receives `courierBuilder`; the app above both fills `detecting`.
struct SafeDIToolLibraryLoopBuilderReadByFillTests: ~Copyable {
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

	@Test(arguments: LoaderDeclaration.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheBuilderFromTheSecondRoundOn_whenOnlyAFillReceivesTheBuilderALibrarysLoopClosesOn(loader: LoaderDeclaration, reversed: Bool) async throws {
		let app = Self.app(loader: loader)
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			filesToDelete: &filesToDelete,
		)
	}

	/// How `Editor` declares the library type `Loader`.
	enum LoaderDeclaration: CaseIterable {
		case value
		case instantiator
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func app(loader: LoaderDeclaration) -> LibraryOwnTreeApp {
		let (declaration, opened) = switch loader {
		case .value:
			("@Instantiated public let loader: Loader", "loader")
		case .instantiator:
			("@Instantiated public let loaderBuilder: Instantiator<Loader>", "loaderBuilder.instantiate()")
		}
		let modules = [
			"// module: Library package: Shop\npublic protocol Detecting: Sendable {}\npublic protocol Providing {}",
			seamFixtureType(named: "Loader", isSeam: true, declarations: ["@Instantiated public let providing: any Providing", "@Instantiated public let detecting: any Detecting"]),
			seamFixtureType(named: "Editor", isFinalClass: true, declarations: [declaration]),
			seamFixtureType(named: "Courier", isFinalClass: true, declarations: ["@Instantiated public let editor: Editor", "@Instantiated public let cache: Cache"]),
			seamFixtureType(named: "Cache", isFinalClass: true, declarations: ["@Instantiated public let courierBuilder: Instantiator<Courier>"]),
			"// module: Middle package: Shop\nimport Library",
			seamFixtureType(named: "Mixer", isSeam: true, declarations: ["@Instantiated public let courier: Courier"]),
			fulfillingType(named: "Monitor", fulfilling: "Providing", declarations: ["@Received(onlyIfAvailable: true) public let courierBuilder: Instantiator<Courier>?"]),
			"// module: App package: Shop\nimport Library\nimport Middle",
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let mixer: Mixer"]),
			fulfillingType(named: "Detector", fulfilling: "Detecting", declarations: []),
		]
		return LibraryOwnTreeApp(
			name: "library-loop-builder-read-by-fill-\(loader)",
			text: modules.joined(separator: "\n\n"),
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			openedValues: "{ let first = Root().mixer.courier; let second = first.cache.courierBuilder.instantiate(); let third = second.cache.courierBuilder.instantiate(); let monitors = [first, second, third].map { $0.editor.\(opened).providing as! Monitor }; return (monitors, monitors.map { $0.courierBuilder == nil }) }()",
		)
	}

	private static func fulfillingType(named name: String, fulfilling fulfilledType: String, declarations: [String]) -> String {
		seamFixtureType(named: name, isFinalClass: true, declarations: declarations, conformances: ", \(fulfilledType), @unchecked Sendable")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [\(fulfilledType).self])\n")
	}
}
