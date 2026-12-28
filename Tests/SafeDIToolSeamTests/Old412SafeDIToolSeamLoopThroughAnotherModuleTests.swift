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

/// An app whose dependency loop runs through seams of another module: `App`'s types fill the places of `Feature`'s seams
/// and build those seams again, so a call inside a fill names the functions of the calls around it. Each function a
/// `@Sendable` one names is `@Sendable` or declared inside it, whichever route reaches the call, and in either order of
/// the declarations.
struct Old412SafeDIToolSeamLoopThroughAnotherModuleTests: ~Copyable {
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

	@Test(arguments: Old412LoopShape.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	fileprivate mutating func generate_findsRoutesOfFilledCallsInWorkThatGrowsNoFasterThanTheGraph_whenOneDimensionDoubles(shape: Old412LoopShape) async throws {
		// Were the functions above each call searched for or copied at each, or every call looked at again for each that changes,
		// the work would grow with the square of the dimension, fourfold where that doubles.
		var work = [Int]()
		var workPerLine = [Double]()
		for size in [8, 16, 32, 64] {
			let workLog = GenerationWorkLog(of: [.findingRoutesOfFilledCalls])
			let output = try await GenerationWork.$observer.withValue(workLog.observer) {
				try await executeSafeDIToolMultiModuleTest(
					modules: shape.modules(size: size),
					integration: .moduleInfo,
					compileVerification: size == 8 ? .recordingIssues : .skipped,
					filesToDelete: &filesToDelete,
				)
			}
			let workOfSize = workLog.recorded.map(\.elementCount).reduce(0, +)
			work.append(workOfSize)
			let lines = try #require(output.modules["App"]).generatedFiles.values.reduce(0) { $0 + $1.split(separator: "\n").count }
			workPerLine.append(Double(workOfSize) / Double(lines))
		}
		#expect(work.allSatisfy { $0 > 0 }, "\(work)")
		// Twice where a dimension doubles, and a little for the sets of keys, whose height, the logarithm of the keys, grows by
		// one.
		#expect(zip(work, work.dropFirst()).allSatisfy { Double($1) <= 2.2 * Double($0) }, "\(work)")
		// A root's work follows the code written for it: a few passes over the calls it writes.
		#expect(workPerLine.allSatisfy { $0 < 4 }, "\(workPerLine)")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects `Root()` to hold what it holds where every tree of `modules` is built inline.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectInlineValues(of modules: [ModuleFixture]) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		guard compileVerificationIsEnabled else { return }
		let inlineModules = modules.map { ModuleFixture(name: $0.name, packageName: $0.packageName, swiftFileContent: inlineFixture($0.swiftFileContent), dependencies: $0.dependencies) }
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: output, modules: modules),
			knownRight: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: inlineOutput, modules: inlineModules),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
	}
}

/// What doubles in the graphs whose work is counted. In each, types of `App` fill the places of `Feature`’s seams, which
/// build each other and seams above them again, and a `@Sendable` builder lies on a loop.
private enum Old412LoopShape: CaseIterable {
	/// The depth of seams, each in a fill of the one before, where every fill builds the topmost seam again.
	case depthReenteringTopmostSeam
	/// The depth, where every fill builds the seam it fills again.
	case depthReenteringOwnSeam
	/// The depth, where the last fill builds every seam again.
	case depthReenteringEverySeamFromLast
	/// The depth, where every fill builds a seam beside the next whose fill builds the seam before again, so that what the
	/// last fill’s `@Sendable` builder adds climbs the depth one seam at a time.
	case depthOfStairs
	/// The depth of two chains of seams that share none, each of whose fills builds a seam the other’s at its depth does.
	case depthOfTwoRoutesMeetingAtEachDepth
	/// The depth of two such chains, whose last fills build as many seams both.
	case depthOfTwoRoutesMeetingAtTheirEnds
	/// The depth, where every fill builds one type of a loop of as many types of `App`, each of which builds both its
	/// neighbours, before it builds the next seam: each depth enters the loop with one more call above it.
	case depthEnteringLoopBeforeNextSeam
	/// The depth, where every fill builds the next seam before it builds its type of such a loop.
	case depthEnteringLoopAfterNextSeam
	/// The depth, where every fill enters such a loop, whose types build their neighbours with `@Sendable` builders.
	case depthEnteringLoopOfSendableBuilders
	/// The depth, where every fill enters such a loop, each of whose types builds the topmost seam again too, so that the
	/// loop holds every seam.
	case depthEnteringLoopReenteringTopmostSeam
	/// The places of one seam, each of whose fills calls another.
	case places
	/// The roots, each above eight seams.
	case roots
	/// The seams of `App` beneath one root, each above eight seams.
	case seamsOfOwnModule
	/// The builders each fill holds of its seam, beneath eight seams.
	case builders
	/// The loops beneath one root, each with types of `App` whose routes pass less once its `@Sendable` builder is followed.
	case loopsFollowedTwice

	func modules(size: Int) -> [ModuleFixture] {
		var feature = [String]()
		var app = [String]()
		/// Adds a seam of `name` with one place, which a type of `App` that holds `declarations` fills.
		func addSeam(named name: String, declarations: [String]) {
			let label = name.prefix(1).lowercased() + name.dropFirst()
			feature.append("public protocol \(name)Service {}")
			feature.append(seamFixtureType(named: name, isSeam: true, declarations: ["@Instantiated let \(label)Service: any \(name)Service"]))
			app.append(SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "Default\(name)Service", fulfilling: "\(name)Service", declarations: declarations))
		}
		/// Adds `depth` seams, `Shelf0` and on, each in a fill of the one before.
		func addShelves(depth: Int, declarationsOfFill: (Int) -> [String]) {
			for index in 0..<depth {
				let next = index + 1 < depth ? ["@Instantiated let shelf\(index + 1): Shelf\(index + 1)"] : []
				addSeam(named: "Shelf\(index)", declarations: next + declarationsOfFill(index))
			}
		}
		/// A builder of the shelf at `index`, `@Sendable` in the last fill of `depth`.
		func builder(ofShelf index: Int, inFill fill: Int, depth: Int, number: Int = 0) -> String {
			"@Instantiated let shelf\(index)Builder\(number): \(fill + 1 == depth ? "Sendable" : "")Instantiator<Shelf\(index)>"
		}
		func addRoot(named name: String = "Root", isSeam: Bool = false, declarations: [String]) {
			app.append(seamFixtureType(named: name, isSeam: isSeam, isRoot: !isSeam, declarations: declarations))
		}
		switch self {
		case .depthReenteringTopmostSeam:
			addShelves(depth: size) { [builder(ofShelf: 0, inFill: $0, depth: size)] }
			addRoot(declarations: ["@Instantiated let shelf0: Shelf0"])
		case .depthReenteringOwnSeam:
			addShelves(depth: size) { [builder(ofShelf: $0, inFill: $0, depth: size)] }
			addRoot(declarations: ["@Instantiated let shelf0: Shelf0"])
		case .depthReenteringEverySeamFromLast:
			addShelves(depth: size) { fill in
				fill + 1 < size ? [] : (0..<size).map { builder(ofShelf: $0, inFill: fill, depth: size) }
			}
			addRoot(declarations: ["@Instantiated let shelf0: Shelf0"])
		case .depthOfStairs:
			for index in 1..<size {
				addSeam(named: "Stair\(index)", declarations: [builder(ofShelf: index - 1, inFill: index, depth: size)])
			}
			addShelves(depth: size) { $0 == 0 ? [] : ["@Instantiated let stair\($0): Stair\($0)"] }
			addRoot(declarations: ["@Instantiated let shelf0: Shelf0"])
		case .depthOfTwoRoutesMeetingAtEachDepth, .depthOfTwoRoutesMeetingAtTheirEnds:
			for index in 0..<size {
				let panels = switch self {
				case .depthOfTwoRoutesMeetingAtEachDepth: ["@Instantiated let panel\(index): Panel\(index)"]
				case .depthOfTwoRoutesMeetingAtTheirEnds: index + 1 < size ? [] : (0..<size).map { "@Instantiated let panel\($0): Panel\($0)" }
				case .depthReenteringTopmostSeam, .depthReenteringOwnSeam, .depthReenteringEverySeamFromLast, .depthOfStairs, .depthEnteringLoopBeforeNextSeam, .depthEnteringLoopAfterNextSeam, .depthEnteringLoopOfSendableBuilders, .depthEnteringLoopReenteringTopmostSeam, .places, .roots, .seamsOfOwnModule, .builders, .loopsFollowedTwice: [String]()
				}
				addSeam(named: "Panel\(index)", declarations: ["@Instantiated let panel\(index)Builder: Instantiator<Panel\(index)>"])
				for side in ["Left", "Right"] {
					addSeam(named: "\(side)\(index)", declarations: (index + 1 < size ? ["@Instantiated let \(side.lowercased())\(index + 1): \(side)\(index + 1)"] : []) + panels)
				}
			}
			addRoot(declarations: ["@Instantiated let left0Builder: SendableInstantiator<Left0>", "@Instantiated let right0Builder: SendableInstantiator<Right0>"])
		case .depthEnteringLoopBeforeNextSeam, .depthEnteringLoopAfterNextSeam, .depthEnteringLoopOfSendableBuilders, .depthEnteringLoopReenteringTopmostSeam:
			for index in 0..<size {
				let nextSeam = index + 1 < size ? ["@Instantiated let shelf\(index + 1): Shelf\(index + 1)"] : []
				let rung = ["@Instantiated let rung\(size - 1 - index): Rung\(size - 1 - index)"]
				addSeam(named: "Shelf\(index)", declarations: self == .depthEnteringLoopAfterNextSeam ? nextSeam + rung : rung + nextSeam)
				let builder = self == .depthEnteringLoopOfSendableBuilders ? "SendableInstantiator" : "Instantiator"
				let neighbours = [index + 1, index - 1].filter((0..<size).contains)
				let topmostSeam = self == .depthEnteringLoopReenteringTopmostSeam ? ["@Instantiated let shelf0Builder: Instantiator<Shelf0>"] : []
				let declarationsOfRung = neighbours.map { "@Instantiated let rung\($0)Builder: \(builder)<Rung\($0)>" } + topmostSeam
				app.append(seamFixtureType(named: "Rung\(index)", declarations: declarationsOfRung))
			}
			addRoot(declarations: ["@Instantiated let shelf0Builder: SendableInstantiator<Shelf0>"])
		case .places:
			for index in 0..<size {
				feature.append("public protocol Book\(index) {}")
				app.append(SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultBook\(index)", fulfilling: "Book\(index)", declarations: ["@Instantiated let panel: Panel"]))
			}
			addSeam(named: "Panel", declarations: ["@Instantiated let panelBuilder: SendableInstantiator<Panel>"])
			feature.append(seamFixtureType(named: "Cabinet", isSeam: true, declarations: (0..<size).map { "@Instantiated let book\($0): any Book\($0)" }))
			addRoot(declarations: ["@Instantiated let cabinet: Cabinet"])
		case .roots:
			addShelves(depth: 8) { [builder(ofShelf: $0, inFill: $0, depth: 8)] }
			for index in 0..<size {
				addRoot(named: "Root\(index)", declarations: ["@Instantiated let shelf0: Shelf0"])
			}
		case .seamsOfOwnModule:
			addShelves(depth: 8) { [builder(ofShelf: $0, inFill: $0, depth: 8)] }
			for index in 0..<size {
				addRoot(named: "Case\(index)", isSeam: true, declarations: ["@Instantiated let shelf0: Shelf0"])
			}
			addRoot(declarations: (0..<size).map { "@Instantiated let case\($0): Case\($0)" })
		case .builders:
			addShelves(depth: 8) { fill in
				(0..<size).map { builder(ofShelf: fill, inFill: fill, depth: 8, number: $0) }
			}
			addRoot(declarations: ["@Instantiated let shelf0: Shelf0"])
		case .loopsFollowedTwice:
			for index in 0..<size {
				addSeam(named: "Drawer\(index)", declarations: ["@Instantiated let lid: LazilyInstantiated<Lid\(index)>"])
				addSeam(named: "Panel\(index)", declarations: ["@Instantiated let rowBuilder: Instantiator<Row\(index)>"])
				app += [
					seamFixtureType(named: "Box\(index)", declarations: ["@Instantiated let row: LazilyInstantiated<Row\(index)>", "@Instantiated let panel: LazilyInstantiated<Panel\(index)>"]),
					seamFixtureType(named: "Row\(index)", declarations: ["@Instantiated let drawer: Drawer\(index)", "@Instantiated let trayBuilder: SendableInstantiator<Tray\(index)>", "@Instantiated let boxBuilder: Instantiator<Box\(index)>"]),
					seamFixtureType(named: "Tray\(index)", declarations: ["@Instantiated let box: Box\(index)"]),
					seamFixtureType(named: "Lid\(index)", declarations: ["@Instantiated let panel: LazilyInstantiated<Panel\(index)>"]),
				]
			}
			addRoot(declarations: (0..<size).map { "@Instantiated let lid\($0): LazilyInstantiated<Lid\($0)>" })
		}
		// The library type keeps `App`’s roots laid out from node records, whose work this counts.
		return SafeDIToolSeamBuilderParameterTests.modules(feature: feature, app: app + [unrelatedLibraryType])
	}
}
