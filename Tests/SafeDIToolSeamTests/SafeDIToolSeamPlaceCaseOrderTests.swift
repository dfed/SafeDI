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

/// The cases of a seam's place graph drafted from its facts world (`SeamPlacesDrafts`) come in the order of its stored
/// cases: `Hub`, a seam in `Feature`, builds types that hold `api: any Api`, which only `App` fulfills, along routes whose
/// labels join with `_` into one string, or in line and inside a `@Sendable` function, and the cases go by their routes in
/// source order, as the tree's walk reaches their sites.
struct SafeDIToolSeamPlaceCaseOrderTests: ~Copyable {
	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	@Test(arguments: [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func drafts_orderCasesAsStored_whenThreeRoutesWhoseLabelsJoinAlikeReachOneVariantInEachSourceOrder(order: [Int]) async throws {
		// `a_b_c`, `a` then `b_c`, and `a` then `b` then `c` all join to `a_b_c`, and `a_b` then `c` reaches the variant of
		// `Z` the route through `a` and `b` does, so the routes that reach one variant tie on their labels.
		let hubDeclarations = ["@Instantiated public let a: Y", "@Instantiated public let a_b_c: X", "@Instantiated public let a_b: Z"]
		let feature = [
			"public protocol Api {}",
			seamFixtureType(named: "X", declarations: ["@Instantiated public let api: any Api"]),
			seamFixtureType(named: "Z", declarations: ["@Instantiated public let c: X"]),
			seamFixtureType(named: "Y", declarations: ["@Instantiated public let b_c: X", "@Instantiated public let b: Z"]),
			seamFixtureType(named: "Hub", isSeam: true, declarations: order.map { hubDeclarations[$0] }),
		]
		#expect(try await assembledCasesOfHub(feature: feature) == "report: assembled cases: 3 stored, 3 assembled, 3 alike, 0 unassembled, 0 stored with additions, same order; laps: 0 of 0 looped places, 0 labels read apart, 0 read otherwise, 0 named by a later lap")
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func drafts_orderCasesAsStored_whenOneHoleIsReachedPlainAndInSendableFunctionByRoutesOfOtherLabels(sendableRouteFirst: Bool) async throws {
		// `x` builds `X` in line and `makeX` inside the `@Sendable` function its `SendableInstantiator` opens, so `api` is a
		// case of each family: they go by source order, whichever label sorts first.
		let hubDeclarations = ["@Instantiated public let x: X", "@Instantiated public let makeX: SendableInstantiator<X>"]
		let feature = [
			"public protocol Api {}",
			seamFixtureType(named: "X", declarations: ["@Instantiated public let api: any Api"]),
			seamFixtureType(named: "Hub", isSeam: true, declarations: sendableRouteFirst ? hubDeclarations.reversed() : hubDeclarations),
		]
		#expect(try await assembledCasesOfHub(feature: feature) == "report: assembled cases: 2 stored, 2 assembled, 2 alike, 0 unassembled, 0 stored with additions, same order; laps: 0 of 0 looped places, 0 labels read apart, 0 read otherwise, 0 named by a later lap")
	}

	@Test(arguments: [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func drafts_orderCasesAsStored_whenTwoPlainCasesOfOneLabelAndOneSendableCaseOfItAreDeclaredInEachSourceOrder(order: [Int]) async throws {
		// The plain cases of `api`, in `X` and `W`, are named apart by their owners and the `@Sendable` one is not, and the
		// three go by source order whatever their names.
		let hubDeclarations = ["@Instantiated public let x: X", "@Instantiated public let w: W", "@Instantiated public let makeX: SendableInstantiator<X>"]
		let feature = [
			"public protocol Api {}",
			seamFixtureType(named: "X", declarations: ["@Instantiated public let api: any Api"]),
			seamFixtureType(named: "W", declarations: ["@Instantiated public let api: any Api"]),
			seamFixtureType(named: "Hub", isSeam: true, declarations: order.map { hubDeclarations[$0] }),
		]
		#expect(try await assembledCasesOfHub(feature: feature) == "report: assembled cases: 3 stored, 3 assembled, 3 alike, 0 unassembled, 0 stored with additions, same order; laps: 0 of 0 looped places, 0 labels read apart, 0 read otherwise, 0 named by a later lap")
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func drafts_orderCasesAsStored_whenTwoHolesAreBuiltInFunctionACycleMakesSendable(backupFirst: Bool) async throws {
		// `X`, which a `SendableInstantiator` builds, instantiates `K` again, so `K`'s builder function is `@Sendable` and
		// both its holes are cases of that family alone: each case's naming route reaches `K` through that function.
		let holeDeclarations = ["@Instantiated public let api: any Api", "@Instantiated public let backup: any Api"]
		let feature = [
			"public protocol Api: Sendable {}",
			seamFixtureType(named: "K", declarations: (backupFirst ? holeDeclarations.reversed() : holeDeclarations) + ["@Instantiated public let xBuilder: SendableInstantiator<X>"], conformances: ", Sendable"),
			seamFixtureType(named: "X", declarations: ["@Instantiated public let k: K"], conformances: ", Sendable"),
			seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let k: K"]),
		]
		#expect(try await assembledCasesOfHub(feature: feature) == "report: assembled cases: 2 stored, 2 assembled, 2 alike, 0 unassembled, 0 stored with additions, same order; laps: 0 of 0 looped places, 0 labels read apart, 0 read otherwise, 0 named by a later lap")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func drafts_orderCasesAsStored_whenFillBuildsItsTreeHoldingThePlaceInSendableFunction() async throws {
		// `DefaultFirst` builds `SubB` again in a `SendableInstantiator`'s `@Sendable` function, which refers to the fill of
		// `second`, so `Host` fills `second` in a `@Sendable` function: `DefaultSecond`'s `api` is a case of that family
		// alone, whose naming route reaches it through the fill.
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
		#expect(try await assembledCases(ofSeam: "Host", modules: modules) == "report: assembled cases: 1 stored, 1 assembled, 1 alike, 0 unassembled, 1 stored with additions, same order; laps: 0 of 0 looped places, 0 labels read apart, 0 read otherwise, 0 named by a later lap")
	}

	/// The assembled-cases line of the drafts report of `Hub`, a seam in `Feature` whose `api: any Api` `App` fulfills
	/// (`SeamPlacesCaseAssembly`).
	private mutating func assembledCasesOfHub(feature: [String]) async throws -> String {
		let liveApi = seamFixtureType(named: "LiveApi", declarations: [], conformances: ", Api")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Api.self])\n")
		let root = seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let hub: Hub"])
		return try await assembledCases(ofSeam: "Hub", modules: [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [liveApi, root].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		])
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
