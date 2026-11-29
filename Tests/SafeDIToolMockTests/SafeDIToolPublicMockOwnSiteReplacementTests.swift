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

/// The declarations of a public mock's own sites that are bound from its caller's argument
/// (`UncarriedDeclaration.isBoundFromCallersArgument`), which a call's presentation of a site could put another
/// declaration in place of (`SiteAdditions.presenting`). The shape that comes closest to a call presenting such a site:
/// `Outer`'s mock builds its own site `gadget` inside the `@Sendable` function of `screenBuilder`, where the `token` it
/// promotes for its own receive is bound outside that function, and fills the hole of `Inner`'s mock, which it calls,
/// with `Outer` itself, built again inside the fill with every site of its own. The call presents none of `Outer`'s
/// sites, so no declaration is replaced.
struct SafeDIToolPublicMockOwnSiteReplacementTests: ~Copyable {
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_replacesNoOwnSiteDeclarationBoundFromCallersArgument_whenPublicMockBuildsOwnSiteInSendableFunctionAndFillsCalledMocksPlaceWithMockedType() async throws {
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Service: Sendable {}\npublic protocol Gadget: Sendable {}",
				seamFixtureType(named: "Token", isFinalClass: true, declarations: [], conformances: ", Sendable"),
				Self.publicMockType(named: "Inner", declarations: ["@Instantiated public let service: any Service"]),
			]),
			ModuleFixture(name: "Middle", packageName: "Mid", swiftFileContent: [
				"import Feature\n\n" + seamFixtureType(named: "Screen", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
				"import Feature\n\n" + Self.publicMockType(named: "Outer", declarations: ["@Received public let token: Token", "@Instantiated public let gadget: any Gadget", "@Instantiated public let screenBuilder: SendableInstantiator<Screen>", "@Instantiated public let innerBuilder: SendableInstantiator<Inner>"], conformances: ", Service")
					.replacingOccurrences(of: "@Instantiable(generateMock: .public)\n", with: "@Instantiable(fulfillingAdditionalTypes: [Service.self], generateMock: .public)\n"),
			], dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				"import Feature\nimport Middle\n\n" + seamFixtureType(named: "LiveGadget", declarations: [], conformances: ", Gadget, Sendable")
					.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Gadget.self])\n"),
				"import Feature\nimport Middle\n\n" + seamFixtureType(named: "Root", declarations: ["@Received public let token: Token", "@Instantiated public let outer: Outer"])
					.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n"),
			], dependencies: ["Feature", "Middle"]),
		]
		let (stream, continuation) = AsyncStream.makeStream(of: SeamPlaceLevels.self)
		_ = try await SeamPlaceLevels.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		continuation.finish()
		var boundFromCallersArgument = 0
		var replaced = 0
		for await placeLevels in stream where placeLevels.isPublicMock && placeLevels.seamType.asSource == "Outer" {
			boundFromCallersArgument += placeLevels.ownSiteDeclarationsBoundFromCallersArgument
			replaced += placeLevels.ownSiteDeclarationsReplacedOnPathsToCalls
		}
		#expect(boundFromCallersArgument > 0)
		#expect(replaced == 0)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A public struct named `name` that generates a public mock, whose initializer is `package`: no module of another
	/// package can build it inline, so each calls its mock.
	private static func publicMockType(named name: String, declarations: [String], conformances: String = "") -> String {
		seamFixtureType(named: name, declarations: declarations, conformances: conformances + ", Sendable")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n")
			.replacingOccurrences(of: "    public init(", with: "    package init(")
	}
}
