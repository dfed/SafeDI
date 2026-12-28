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

/// A hole's place made from a seam's world (`NodeRecords+SeamHole.swift`), with no tree of places: each test pins the seam's
/// whole generated file, or shows a seam world node records still refuse.
struct Old412SafeDIToolSeamHoleNodeRecordsTests: ~Copyable {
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
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_makesAPlaceForEachOfTheTreesSitesOfAHole_whenEachLayerBuildsThreeOfTheNext() async throws {
		for layerCount in [3, 4, 5] {
			let (reports, workByStep) = try await reportsAndWorkOfLayers(layerCount: layerCount)
			#expect(reports.map(\.refusal) == [nil])
			#expect(reports.map(\.differences) == [[]])
			// Each layer's every node declares the hole `api`, and the tree has a site of it for each of the
			// (3^layers - 1) / 2 nodes: one place for each but `layer0`'s, which one path reaches, so that its node's one
			// place holds it, and one for each node, on a route to the holes beneath it, as the tree builds each.
			let siteCount = (Int(pow(3, Double(layerCount))) - 1) / 2
			#expect(workByStep[.placingHolesOnSeveralPaths] == siteCount - 1, "\(layerCount) layers")
			#expect(workByStep[.placingRoutesToHolesOnSeveralPaths] == siteCount, "\(layerCount) layers")
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsEachCallsEdgeBindingsOncePerVariant_whenSeamEntersTanglesOfTwoAtBothMembersBesideAHole() async throws {
		// The seam builds both members of each tangle of two, and each member declares the hole `api` beside its call of the
		// other, so every member is built two ways and each call binds its own edge's members. Doubling the tangles doubles
		// the work of finding those bindings, never more.
		var work = [Int: Int]()
		for tangleCount in [8, 16] {
			var files = ["public protocol Api {}"]
			var hubDeclarations = [String]()
			for tangle in 0..<tangleCount {
				files.append(seamFixtureType(named: "T\(tangle)", isFinalClass: true, declarations: ["@Instantiated let api: any Api", "@Instantiated let c\(tangle)Builder: Instantiator<C\(tangle)>"]))
				files.append(seamFixtureType(named: "C\(tangle)", isFinalClass: true, declarations: ["@Instantiated let api: any Api", "@Instantiated let t\(tangle)Builder: Instantiator<T\(tangle)>"]))
				hubDeclarations += ["@Instantiated let t\(tangle)Builder: Instantiator<T\(tangle)>", "@Instantiated let c\(tangle)Builder: Instantiator<C\(tangle)>"]
			}
			files.append(seamFixtureType(named: "Hub", isSeam: true, isFinalClass: true, declarations: hubDeclarations))
			let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
			let workTotals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(workTotals.observer) {
				try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					try await executeSafeDIToolTest(
						swiftFileContent: files,
						buildSwiftOutputDirectory: true,
						filesToDelete: &filesToDelete,
						moduleMembershipArguments: ["--module-name", "Feature"],
					)
				}
			}
			continuation.finish()
			var refusals = [String?]()
			for await report in stream where report.root == "Hub" {
				refusals.append(report.refusal)
			}
			#expect(refusals == [nil], "\(tangleCount) tangles")
			for recorded in workTotals.recorded where recorded.step == .foldingEdgeBindingParameters {
				work[tangleCount, default: 0] += recorded.elementCount
			}
		}
		#expect(work[8, default: 0] > 0)
		#expect(Double(work[16, default: 0]) <= 2.25 * Double(work[8, default: 0]), "\(work)")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The node records reports of `Office`, a seam whose module cannot fill `Api`, which builds `layer0`, and the work of the
	/// run by step: `Layer0` to the last of `layerCount` layers each declare the hole `api`, and each but the last builds
	/// three of the next layer.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func reportsAndWorkOfLayers(layerCount: Int) async throws -> (reports: [NodeRecordsReport], workByStep: [GenerationWork.Step: Int]) {
		let layers = (0..<layerCount).map { layer in
			seamFixtureType(
				named: "Layer\(layer)",
				declarations: ["@Instantiated let api: any Api"] + (layer < layerCount - 1 ? ["first", "second", "third"].map { "@Instantiated let \($0): Layer\(layer + 1)" } : []),
			)
		}
		let modules = SafeDIToolSeamBuilderParameterTests.modules(
			feature: ["public protocol Api {}"] + layers + [seamFixtureType(named: "Office", isSeam: true, declarations: ["@Instantiated let layer0: Layer0"])],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultApi", fulfilling: "Api", declarations: []),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let office: Office"]),
			],
		)
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		let workTotals = GenerationWorkTotals()
		_ = try await GenerationWork.$observer.withValue(workTotals.observer) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream where report.root == "Office" {
			reports.append(report)
		}
		var workByStep = [GenerationWork.Step: Int]()
		for work in workTotals.recorded {
			workByStep[work.step, default: 0] += work.elementCount
		}
		return (reports, workByStep)
	}

	/// The node records reports of `Office`, a seam whose module cannot fill `Api`, which declares `officeDeclarations`, and
	/// the files its module generates.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func reportsOfOffice(officeDeclarations: [String]) async throws -> (reports: [NodeRecordsReport], generatedFiles: [String: String]) {
		let modules = SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol Api {}",
				seamFixtureType(named: "Panel", declarations: ["@Instantiated let api: any Api"]),
				seamFixtureType(named: "Other", declarations: ["@Instantiated let api: any Api"]),
				seamFixtureType(named: "First", declarations: ["@Instantiated let panel: Panel"]),
				seamFixtureType(named: "Second", declarations: ["@Instantiated let panel: Panel"]),
				seamFixtureType(named: "LazySecond", declarations: ["@Instantiated let panel: LazilyInstantiated<Panel>"]),
				"public protocol PanelScreen {}",
				seamFixtureType(named: "ScreenPanel", declarations: ["@Instantiated let api: any Api"], conformances: ", PanelScreen"),
				seamFixtureType(named: "PlainPanelHolder", declarations: ["@Instantiated let panel: ScreenPanel"]),
				seamFixtureType(named: "ErasedPanelHolder", declarations: [#"@Instantiated(fulfilledByType: "ScreenPanel") let panelBuilder: ErasedInstantiator<(), any PanelScreen>"#]),
				seamFixtureType(named: "Service", declarations: []),
				seamFixtureType(named: "Window", declarations: ["@Instantiated let service: Service", "@Instantiated let api: any Api"]),
				seamFixtureType(named: "Middle", declarations: ["@Instantiated let left: Left", "@Instantiated let right: Right"]),
				seamFixtureType(named: "Left", declarations: ["@Instantiated let window: Window"]),
				seamFixtureType(named: "Right", declarations: ["@Instantiated let window: Window"]),
				seamFixtureType(named: "Outer", declarations: ["@Instantiated let middle: Middle"]),
				seamFixtureType(named: "OtherOuter", declarations: ["@Instantiated let middle: Middle"]),
				seamFixtureType(named: "Cycling", declarations: ["@Instantiated let childBuilder: Instantiator<Child>"]),
				seamFixtureType(named: "Looping", declarations: ["@Instantiated let api: any Api", "@Instantiated let childBuilder: Instantiator<Child>"]),
				seamFixtureType(named: "Child", declarations: ["@Instantiated let grandBuilder: Instantiator<Grand>"]),
				seamFixtureType(named: "CycleHead", declarations: ["@Instantiated let panel: Panel", "@Instantiated let tailBuilder: Instantiator<CycleTail>"]),
				seamFixtureType(named: "CycleTail", declarations: ["@Instantiated let headBuilder: Instantiator<CycleHead>"]),
				seamFixtureType(named: "TailHead", declarations: ["@Instantiated let tailBuilder: Instantiator<PanelTail>"]),
				seamFixtureType(named: "EntryA", declarations: ["@Instantiated let stepBuilder: Instantiator<LoopStep>"]),
				seamFixtureType(named: "EntryB", declarations: ["@Instantiated let stepBuilder: Instantiator<LoopStep>"]),
				seamFixtureType(named: "LoopStep", declarations: ["@Instantiated let panel: Panel", "@Instantiated let backBuilder: Instantiator<LoopBack>"]),
				seamFixtureType(named: "LoopBack", declarations: ["@Instantiated let stepBuilder: Instantiator<LoopStep>"]),
				seamFixtureType(named: "PanelTail", declarations: ["@Instantiated let panel: Panel", "@Instantiated let headBuilder: Instantiator<TailHead>"]),
				seamFixtureType(named: "Grand", declarations: ["@Instantiated let childBuilder: Instantiator<Child>"]),
				seamFixtureType(named: "RingChild", declarations: ["@Instantiated let api: any Api", "@Instantiated let grandBuilder: Instantiator<RingGrand>"]),
				seamFixtureType(named: "RingGrand", declarations: ["@Instantiated let childBuilder: Instantiator<RingChild>"]),
				seamFixtureType(named: "SendableHolder", declarations: ["@Instantiated let panelBuilder: SendableInstantiator<Panel>"], conformances: ", Sendable"),
				seamFixtureType(named: "LazyPanel", declarations: ["@Instantiated let api: LazilyInstantiated<any Api>"]),
				seamFixtureType(named: "Watcher", declarations: ["@Received(onlyIfAvailable: true) let panel: Panel?", "@Instantiated let api: any Api"]),
				seamFixtureType(named: "Renamer", declarations: ["@Received(fulfilledByDependencyNamed: \"panel\", ofType: Panel.self) let renamedPanel: Panel", "@Instantiated let api: any Api"]),
				seamFixtureType(named: "Office", isSeam: true, declarations: officeDeclarations),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultApi", fulfilling: "Api", declarations: []),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let office: Office"]),
			],
		)
		return try await reports(ofRoot: "Office", in: modules)
	}

	/// The node records reports of the root named `root` in `modules`, and the files `Feature` generates.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func reports(ofRoot root: String, in modules: [ModuleFixture]) async throws -> (reports: [NodeRecordsReport], generatedFiles: [String: String]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		// A seam's own root also reports how its place graph's drafts differ from its places, which compares no records.
		for await report in stream where report.root == root {
			reports.append(report)
		}
		return (reports, output.modules["Feature"]?.generatedFiles ?? [:])
	}
}
