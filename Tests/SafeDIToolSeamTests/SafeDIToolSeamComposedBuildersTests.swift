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

/// The builders a seam's facts shape store the bytes the tree's do (`SeamComposedBuildersComparison`), the composed gate
/// the tests report: `Hub`, a seam in `Feature`, holds `api: any Api` in line and inside the `@Sendable` function a
/// `SendableInstantiator` opens, and `App` fulfills `Api`.
struct SafeDIToolSeamComposedBuildersTests: ~Copyable {
	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func shapedBuilders_storeTheTreesBytes_whenFactsShapeThemForPlainAndSendableCase() async throws {
		let feature = [
			"public protocol Api {}",
			seamFixtureType(named: "X", declarations: ["@Instantiated public let api: any Api"]),
			seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let x: X", "@Instantiated public let makeX: SendableInstantiator<X>"]),
		]
		let liveApi = seamFixtureType(named: "LiveApi", declarations: [], conformances: ", Api")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Api.self])\n")
		let root = seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let hub: Hub"])
		let (stream, continuation) = AsyncStream.makeStream(of: [String].self)
		try await SeamPlaceLevels.$observer.withValue(TaskLocalFunction { placeLevels in
			guard placeLevels.seamType.asSource == "Hub", let composed = placeLevels.composedFromFacts else { return }
			continuation.yield(composed.differingParts)
		}) {
			_ = try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
					ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [liveApi, root].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
				],
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
		continuation.finish()
		var differingParts = [[String]]()
		for await parts in stream {
			differingParts.append(parts)
		}
		try #require(!differingParts.isEmpty)
		#expect(differingParts.filter { !$0.isEmpty } == [])
	}

	private var filesToDelete: [URL]
}
