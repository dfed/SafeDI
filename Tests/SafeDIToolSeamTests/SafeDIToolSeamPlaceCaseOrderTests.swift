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

/// The cases of a seam's place graph assembled from its facts world (`SeamPlacesDrafts`), as the drafts report counts
/// them (`SeamPlacesCaseAssembly.caseReport(of:)`).
struct SafeDIToolSeamPlaceCaseOrderTests: ~Copyable {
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
	mutating func drafts_assembleOneCase_whenFillBuildsItsTreeHoldingThePlaceInSendableFunction() async throws {
		// `DefaultFirst` builds `SubB` again in a `SendableInstantiator`'s `@Sendable` function, which refers to the fill of
		// `second`, so `Host` fills `second` in a `@Sendable` function: `DefaultSecond`'s `api` is a case of that family
		// alone, whose naming route reaches it through the fill. The drafts assemble that one case.
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol First {}",
				"public protocol Second {}",
				"public protocol Api {}",
				seamFixtureType(named: "SubA", isSeam: true, declarations: ["@Instantiated let first: any First"]),
				seamFixtureType(named: "SubB", isSeam: true, declarations: ["@Instantiated let second: any Second"]),
				seamFixtureType(named: "Top", isSeam: true, declarations: ["@Instantiated let subA: SubA", "@Instantiated let subB: SubB"]),
			]),
			ModuleFixture(name: "Middle", packageName: "Mid", swiftFileContent: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultFirst", fulfilling: "First", declarations: ["@Instantiated let subBBuilder: SendableInstantiator<SubB>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultSecond", fulfilling: "Second", declarations: ["@Instantiated let api: any Api"]),
				seamFixtureType(named: "Host", isSeam: true, declarations: ["@Instantiated let top: Top"]),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: []),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let host: Host"]),
			].map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
		]
		#expect(try await assembledCases(ofSeam: "Host", modules: modules) == "report: assembled cases: 1 assembled")
	}

	@Test(arguments: [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func drafts_nameCaseByRouteFirstInSourceOrder_whenThreeRoutesWhoseLabelsJoinAlikeReachOneVariant(order: [Int]) async throws {
		// `a_b_c`, `a` then `b_c`, and `a` then `b` then `c` all join to `a_b_c`, and `a_b` then `c` reaches the variant of
		// `Z` the route through `a` and `b` does, so the routes that reach one variant tie on their labels: the case is named
		// by the one whose first parting step `Hub` declares first.
		let hubDeclarations = ["@Instantiated public let a: Y", "@Instantiated public let a_b_c: X", "@Instantiated public let a_b: Z"]
		let feature = [
			"public protocol Api {}",
			seamFixtureType(named: "X", declarations: ["@Instantiated public let api: any Api"]),
			seamFixtureType(named: "Z", declarations: ["@Instantiated public let c: X"]),
			seamFixtureType(named: "Y", declarations: ["@Instantiated public let b_c: X", "@Instantiated public let b: Z"]),
			seamFixtureType(named: "Hub", isSeam: true, declarations: order.map { hubDeclarations[$0] }),
		]
		// Each case is named by the route that first reaches its `X` in source order, and the cases come in that order: `Z`'s
		// `X` by `a` then `b` where `Hub` declares `a` before `a_b`, else by `a_b`.
		let aPrecedesAB = (order.firstIndex(of: 0) ?? 0) < (order.firstIndex(of: 2) ?? 0)
		let routes = order.flatMap { index in
			switch index {
			case 0: ["a / Y before b_c"] + (aPrecedesAB ? ["a / Y before b / Z before c"] : [])
			case 1: ["a_b_c"]
			default: aPrecedesAB ? [] : ["a_b / Z before c"]
			}
		}
		#expect(try await assembledCaseLinesOfHub(feature: feature) == ["report: assembled cases: 3 assembled"] + routes.map { "assembled cases: own, plain, owner X before api; route Hub before \($0) / X before api; first presenting none" })
	}

	/// Every assembled-cases line of the drafts report of `Hub`, a seam in `Feature` whose `api: any Api` `App` fulfills
	/// (`SeamPlacesCaseAssembly`): the count first, then each case's spelling.
	private mutating func assembledCaseLinesOfHub(feature: [String]) async throws -> [String] {
		let liveApi = seamFixtureType(named: "LiveApi", declarations: [], conformances: ", Api")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Api.self])\n")
		let root = seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let hub: Hub"])
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [liveApi, root].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
		let (stream, continuation) = AsyncStream.makeStream(of: String.self)
		try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { report in
			guard report.root == "Hub" else { return }
			for line in report.placesDraftDifferences ?? [] where line.hasPrefix("report: assembled cases: ") || line.hasPrefix("assembled cases: ") {
				continuation.yield(line)
			}
		}) {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		continuation.finish()
		var lines = [String]()
		for await line in stream {
			lines.append(line)
		}
		return lines
	}

	/// The assembled-cases line of `seam`'s drafts report (`SeamPlacesCaseAssembly`).
	private mutating func assembledCases(ofSeam seam: String, modules: [ModuleFixture]) async throws -> String {
		let (stream, continuation) = AsyncStream.makeStream(of: String.self)
		try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { report in
			guard report.root == seam else { return }
			for line in report.placesDraftDifferences ?? [] where line.hasPrefix("report: assembled cases: ") {
				continuation.yield(line)
			}
		}) {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		continuation.finish()
		var lines = [String]()
		for await line in stream {
			lines.append(line)
		}
		try #require(lines.count == 1)
		return lines[0]
	}

	private var filesToDelete: [URL]
}
