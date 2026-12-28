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

/// A loop of builders inside a seam's tree whose members hold places: the seam's initializer binds each member's level
/// before the loop's first function, and each member's function names the functions of the members its tree receives, so
/// that, a local function capturing what the functions it names capture, every member's function would capture every
/// member's level and the compiled code would grow with the square of the loop. The levels are held in one box instead,
/// which each member's function captures and unboxes its own level from.
struct Old412SafeDIToolSeamLoopLevelsTests: ~Copyable {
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
	mutating func generate_capturesOneValueInEachLoopMembersFunction_whenSeamsLoopGrows() async throws {
		// Loops of 8, 16 and 32 screens, each holding a place and receiving the next screen's builder: each member's
		// builder function captures the box alone, however long the loop, where it captured every member's level.
		var captureCountsByLoopLength = [Int: Set<Int>]()
		for loopLength in [8, 16, 32] {
			let feature = ["public protocol Api {}"] + (0..<loopLength).map { index in
				seamFixtureType(named: "Screen\(index)", declarations: ["@Forwarded let id: Int", "@Instantiated let api: any Api", "@Received let screen\((index + 1) % loopLength)Builder: Instantiator<Screen\((index + 1) % loopLength)>"])
			} + [seamFixtureType(named: "Home", isSeam: true, declarations: (0..<loopLength).map { "@Instantiated let screen\($0)Builder: Instantiator<Screen\($0)>" })]
			let output = try await executeSafeDIToolMultiModuleTest(modules: Self.modules(feature: feature, app: [Self.defaultApi, Self.root]), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			let captures = try LocalFunctionCaptures.captures(inInitializerTaking: "__safeDI_apiBuilder", of: #require(output.modules["Feature"]?.generatedFiles["Feature.swift"]))
			captureCountsByLoopLength[loopLength] = Set((0..<loopLength).map { captures["__safeDI_screen\($0)Builder", default: []].count })
		}
		#expect(captureCountsByLoopLength == [8: [1], 16: [1], 32: [1]])
	}

	// MARK: Fixtures

	/// The feature module of `generate_sharesFunctionOfTypeBuiltBesideLoop_whenStatementOfSeamsRootHoldsLoopThatBindsPayloads`.
	private static let flowBesideShelvesFeature = [
		"public protocol Api {}",
		seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let flow: Flow", "@Instantiated let left: Left", "@Instantiated let right: Right"]),
		seamFixtureType(named: "Flow", isFinalClass: true, declarations: ["@Instantiated let screenABuilder: Instantiator<ScreenA>", "@Instantiated let screenBBuilder: Instantiator<ScreenB>"]),
		seamFixtureType(named: "ScreenA", isFinalClass: true, declarations: ["@Forwarded let id: Int", "@Instantiated let api: any Api", "@Received let screenBBuilder: Instantiator<ScreenB>"]),
		seamFixtureType(named: "ScreenB", isFinalClass: true, declarations: ["@Forwarded let id: Int", "@Instantiated let api: any Api", "@Received let screenABuilder: Instantiator<ScreenA>"]),
		seamFixtureType(named: "Left", isFinalClass: true, declarations: ["@Instantiated let shelf: Shelf"]),
		seamFixtureType(named: "Right", isFinalClass: true, declarations: ["@Instantiated let shelf: Shelf"]),
		seamFixtureType(named: "Shelf", isFinalClass: true, declarations: ["@Instantiated let api: any Api"]),
	]

	/// The feature module of `generate_declaresOneClassForBothBoxes_whenTwoLoopsBindTheSameLevels`.
	private static let twoFlowsFeature = [
		"public protocol Api {}",
		seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let flowA: Flow", "@Instantiated let flowB: Flow"]),
		seamFixtureType(named: "Flow", isFinalClass: true, declarations: ["@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"]),
		seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Instantiated let api: any Api", "@Received let bBuilder: Instantiator<B>"]),
		seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Instantiated let api: any Api", "@Received let aBuilder: Instantiator<A>"]),
	]

	// MARK: Private

	private var filesToDelete: [URL]

	/// A public final class named `name`, a seam with a public mock, whose initializer has `initializerAccess`: `package`
	/// keeps every module of another package from building it inline.
	private static func seamWithPublicMock(named name: String, declarations: [String], initializerAccess: String = "package") -> String {
		seamFixtureType(named: name, isSeam: true, isFinalClass: true, declarations: declarations)
			.replacingOccurrences(of: "@Instantiable(generateDependencyTree: true)", with: "@Instantiable(generateDependencyTree: true, generateMock: .public)")
			.replacingOccurrences(of: "    public init(", with: "    \(initializerAccess) init(")
	}

	private static func fulfillingType(named name: String, fulfilling fulfilledType: String, declarations: [String]) -> String {
		seamFixtureType(named: name, isFinalClass: true, declarations: declarations, conformances: ", \(fulfilledType)")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [\(fulfilledType).self])\n")
	}

	/// `Home`, a seam, and the three screens of its loop, each forwarding an `id`, holding a place of `Api` and receiving
	/// the next screen's builder.
	private static let ringFeature = [
		"public protocol Api {}",
		seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let screenABuilder: Instantiator<ScreenA>", "@Instantiated let screenBBuilder: Instantiator<ScreenB>", "@Instantiated let screenCBuilder: Instantiator<ScreenC>"]),
		seamFixtureType(named: "ScreenA", isFinalClass: true, declarations: ["@Forwarded let id: Int", "@Instantiated let api: any Api", "@Received let screenBBuilder: Instantiator<ScreenB>"]),
		seamFixtureType(named: "ScreenB", isFinalClass: true, declarations: ["@Forwarded let id: Int", "@Instantiated let api: any Api", "@Received let screenCBuilder: Instantiator<ScreenC>"]),
		seamFixtureType(named: "ScreenC", isFinalClass: true, declarations: ["@Forwarded let id: Int", "@Instantiated let api: any Api", "@Received let screenABuilder: Instantiator<ScreenA>"]),
	]

	/// What the comparator calls each screen's instantiator with: its forwarded `id`.
	private static let ringSamples = ["ScreenA", "ScreenB", "ScreenC"].map { DifferentialValueSample(type: "\($0).ForwardedProperties", expression: "7") }

	/// The type that fills each place of `Api`.
	private static let defaultApi = """
	@Instantiable(fulfillingAdditionalTypes: [Api.self])
	public final class DefaultApi: Instantiable, Api {
	    public init() {}
	}
	"""

	/// The root, which builds `Home`.
	private static let root = seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let home: Home"])

	/// The reports of node records of `Home`'s own root, laid out from them, in a run of `modules`. A seam's own root also
	/// reports how its place graph's drafts differ from its places, which compares no records and is left out.
	private static func homeReports(laidOutFrom modules: [ModuleFixture], filesToDelete: inout [URL]) async throws -> [NodeRecordsReport] {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		_ = try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream where report.root == "Home" {
			reports.append(report)
		}
		return reports
	}

	private static func modules(feature: [String], app: [String]) -> [ModuleFixture] {
		SafeDIToolSeamBuilderParameterTests.modules(feature: feature, app: app)
	}

	private static func callComment(module: String) -> String {
		MultiModuleIntegration.moduleInfo.seamCallComment(type: "", declaringModule: module)
	}

	/// Expects `output`, the run of `modules`, to build the values the run of `inlineModules`, the same graph built inline,
	/// builds for `Root()`, and to keep alive no more of them than the inline build keeps once the root is released, holding
	/// each wrapper the root's value holds and what one call of it builds, calling an instantiator that forwards a value with
	/// the sample of its type `samples` holds.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectValuesAndRetentionEqualInlineBuild(
		_ output: MultiModuleTestOutput,
		modules: [ModuleFixture],
		inlineModules: [ModuleFixture],
		samples: [DifferentialValueSample] = [],
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		guard compileVerificationIsEnabled else { return }
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		let graph = try DifferentialValueGraph(
			name: "loop levels",
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: [DifferentialValueProbe("Root()")],
			samples: samples,
			judgesRetention: true,
		)
		let comparison = try #require(try await DifferentialValueOracle.compare(graphs: [graph], filesToDelete: &filesToDelete)?.first?.result.get(), sourceLocation: sourceLocation)
		#expect(comparison.differences == [], sourceLocation: sourceLocation)
		#expect(comparison.retentionDifferences == [], sourceLocation: sourceLocation)
		#expect(comparison.retentionJudgedProbes == ["Root()"], sourceLocation: sourceLocation)
	}

	/// Expects `generatedFiles` to equal `expected`, recording the files generated when they do not, so a failure shows
	/// the output in full.
	private func expectGeneratedFiles(_ generatedFiles: [String: String]?, _ expected: [String: String], sourceLocation: SourceLocation = #_sourceLocation) {
		#expect(generatedFiles == expected, sourceLocation: sourceLocation)
		if let generatedFiles, generatedFiles != expected {
			Issue.record(Comment(rawValue: generatedFiles.sorted { $0.key < $1.key }.map { "=== \($0.key)\n\($0.value)" }.joined(separator: "\n")), sourceLocation: sourceLocation)
		}
	}
}
