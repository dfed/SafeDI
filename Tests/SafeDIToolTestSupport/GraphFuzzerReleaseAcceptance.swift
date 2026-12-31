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

// MARK: - Release acceptance

/// A SafeDI release that release acceptance runs a graph through: its tool, and the runtime and macros its generated
/// code compiles against. SafeDI measures breaking changes from its last stable release, so release acceptance runs
/// each graph through an older release and through this tree, and judges what this tree builds against what the older
/// release built (`GraphFuzzerReleaseAcceptance`). The older release is a parameter, so a later release candidate can
/// be compared with a beta the same way.
struct GraphFuzzerRelease: Hashable, Sendable {
	/// How a release's tool runs over a graph.
	enum Tool: Hashable, Sendable {
		/// This tree's generator, in the test process, as the corpus runs it (`GraphFuzzerOracle.toolOutcome(of:)`).
		case inProcess
		/// A release's built `SafeDITool`, as that release's SwiftPM plugin runs it: `scan`, then `generate` with the
		/// manifest `scan` wrote.
		case executable(URL)
	}

	/// - Parameters:
	///   - name: The release's name in reports, such as `2.3.0`.
	///   - tool: How its tool runs.
	///   - runtimeSource: Its runtime and macros, or `nil` for this tree's.
	init(name: String, tool: Tool, runtimeSource: DifferentialValueRuntimeSource?) {
		self.name = name
		self.tool = tool
		self.runtimeSource = runtimeSource
	}

	let name: String
	let tool: Tool
	let runtimeSource: DifferentialValueRuntimeSource?

	/// This tree: its generator in the test process, compiled against its own runtime and macros.
	static let currentTree = GraphFuzzerRelease(name: "this tree", tool: .inProcess, runtimeSource: nil)

	/// This tree with its generator in a process of its own, the `SafeDITool` built beside the tests, whose crash cannot end
	/// the tests' process.
	static func currentTreeInItsOwnProcess() throws -> GraphFuzzerRelease {
		try GraphFuzzerRelease(name: currentTree.name, tool: .executable(GraphFuzzerBaseComparison.builtTool()), runtimeSource: currentTree.runtimeSource)
	}
}

/// A corpus release acceptance draws its graphs from: the base corpus, the seam corpus (`generateDependencyTree`) or the
/// public mock corpus (`generateMockPublic`), each drawn as the graph fuzzer draws it, or the base corpus's graphs drawn
/// with six or seven types (`base-large`), as the refusal hunts drew the graphs the corpora missed. The `loop-matrix`
/// corpus draws nothing: its seeds number the graphs `GraphFuzzerLoopMatrix.graphs` lists, and the `cross-module-filled` and
/// `cross-module-fills` corpora's number the graphs `GraphFuzzerCrossModuleMatrix.graphs(of:)` lists of its family, and the
/// `cross-module-connect`, `cross-module-above`, `cross-module-openapp`, `cross-module-types`, `cross-module-manual`,
/// `cross-module-closures`, `cross-module-reentry`, `cross-module-recv`, `cross-module-formmock`, `cross-module-landings`
/// and `cross-module-former-tests` corpora's the apps
/// `GraphFuzzerCrossModuleListedSet` lists of its set.
enum GraphFuzzerReleaseAcceptanceCorpus: String, CaseIterable, Sendable {
	case base
	case baseLarge = "base-large"
	case seam
	case publicMock = "public-mock"
	case loopMatrix = "loop-matrix"
	case crossModuleFilled = "cross-module-filled"
	case crossModuleFills = "cross-module-fills"
	case crossModuleConnect = "cross-module-connect"
	case crossModuleAbove = "cross-module-above"
	case crossModuleOpenApp = "cross-module-openapp"
	case crossModuleTypes = "cross-module-types"
	case crossModuleManual = "cross-module-manual"
	case crossModuleClosures = "cross-module-closures"
	case crossModuleReentry = "cross-module-reentry"
	case crossModuleReceived = "cross-module-recv"
	case crossModuleFormMock = "cross-module-formmock"
	case crossModuleLandings = "cross-module-landings"
	case crossModuleFormerTests = "cross-module-former-tests"

	/// The corpora that draw a graph for every seed.
	static let drawnCorpora: [Self] = [.base, .baseLarge, .seam, .publicMock]

	/// The generator features that draw the corpus's graphs.
	var features: Set<GraphFuzzerGeneratorFeature> {
		switch self {
		case .base, .baseLarge, .loopMatrix, .crossModuleFilled, .crossModuleFills, .crossModuleConnect, .crossModuleAbove, .crossModuleOpenApp, .crossModuleTypes, .crossModuleManual, .crossModuleClosures, .crossModuleReentry, .crossModuleReceived, .crossModuleFormMock, .crossModuleLandings, .crossModuleFormerTests:
			[]
		case .seam:
			[.generateDependencyTree]
		case .publicMock:
			[.generateMockPublic]
		}
	}

	/// How many calls above a wrapper tell its meetings apart when the corpus's values are compared
	/// (`DifferentialValueLimits`), or `nil` where every meeting is traversed. The loop matrix's types meet one another
	/// through every kind of builder in one loop, so its paths multiply at each lap. Five calls find every value known to
	/// differ that traversing each meeting finds in a loop of up to five types; three miss some. A loop of six types, as
	/// `landings` and the test matrix's random graphs have, needs six.
	var traversalContextLength: Int? {
		switch self {
		case .base, .baseLarge, .seam, .publicMock:
			nil
		case .loopMatrix:
			5
		case .crossModuleFilled, .crossModuleFills, .crossModuleConnect, .crossModuleAbove, .crossModuleOpenApp, .crossModuleTypes, .crossModuleManual, .crossModuleClosures, .crossModuleReentry, .crossModuleReceived, .crossModuleFormMock, .crossModuleLandings, .crossModuleFormerTests:
			6
		}
	}

	/// `traversalContextLength` of a graph compared on its own, since its probe spends the batch's traversals. Where both
	/// releases generate the same code, only their runtimes can build other values, which two calls show: some of these
	/// graphs' types open one another in so many orders that six calls spend the isolated budget too, after ten minutes.
	func isolatedTraversalContextLength(ofGraphWithSameGeneratedCode hasSameGeneratedCode: Bool) -> Int? {
		traversalContextLength.map { hasSameGeneratedCode ? 2 : $0 }
	}

	/// How many calls a comparison on its own tells apart for each seed whose app the usual six are too many for. These
	/// apps hold a type that builds ten others, each of which builds it again, or types that open one another in so many
	/// ways that it comes to the same: each two calls lead to ten times as many builders.
	///
	/// Three calls show a hub, one of its types and the hub again, so a second round is told from the first, whichever type
	/// leads to it. A difference that begins in a later round isn't seen with few calls, so each app is compared with the
	/// most calls that give an answer in the memory a runner can spare:
	/// - Five for seed 177 of `formerTests`, with 2 GB. Six take more than 6 GB. Its known difference from 2.4.6 shows with
	///   three, four, five and six.
	/// - Four for seeds 2092 and 2204 of `above`. With five, 2092 spends the probe's time and 2204 its traversals.
	/// - Five for seed 2922 of `above`. With six it spends its traversals, after ten minutes and with more than 4 GB. Its
	///   known difference from 2.4.6 shows with three, four and five.
	var callsToldApartBySeedOfHubs: [UInt64: Int] {
		switch self {
		case .crossModuleFormerTests:
			[177: 5]
		case .crossModuleAbove:
			[2_092: 4, 2_204: 4, 2_922: 5]
		case .base, .baseLarge, .seam, .publicMock, .loopMatrix, .crossModuleFilled, .crossModuleFills, .crossModuleConnect, .crossModuleOpenApp, .crossModuleTypes, .crossModuleManual, .crossModuleClosures, .crossModuleReentry, .crossModuleReceived, .crossModuleFormMock, .crossModuleLandings:
			[:]
		}
	}

	/// The limits of a last comparison, on its own, of a graph whose probe spends the isolated comparison's traversals too,
	/// or `nil` where the first comparison tells no more calls apart. A listed set's first comparison tells six calls apart,
	/// and seed 275 of `manual` spends its traversals with six and not with five. A seam's last comparison counts no
	/// instances that its probes did not meet: 2.4.6 builds one more of them than this tree in seam seed 391, whose values
	/// are equal, and a value nobody meets is not a promise.
	var lastComparisonLimits: DifferentialValueLimits? {
		switch self {
		case .base, .baseLarge:
			.loopsOfBuildersFuzzerGraph
		case .seam, .publicMock, .crossModuleFilled, .crossModuleFills, .crossModuleConnect, .crossModuleAbove, .crossModuleOpenApp, .crossModuleTypes, .crossModuleManual, .crossModuleClosures, .crossModuleReentry, .crossModuleReceived, .crossModuleFormMock, .crossModuleLandings, .crossModuleFormerTests:
			.isolatedFuzzerGraph.tellingContextsApart(byCalls: DifferentialValueLimits.loopsOfBuildersFuzzerGraph.traversalContextLength)
		case .loopMatrix:
			nil
		}
	}

	/// Whether the corpus draws every graph with six or seven types (`GraphFuzzerGenerator.releaseAcceptanceFixture`).
	var drawsLargeGraphs: Bool {
		switch self {
		case .baseLarge:
			true
		case .base, .seam, .publicMock, .loopMatrix, .crossModuleFilled, .crossModuleFills, .crossModuleConnect, .crossModuleAbove, .crossModuleOpenApp, .crossModuleTypes, .crossModuleManual, .crossModuleClosures, .crossModuleReentry, .crossModuleReceived, .crossModuleFormMock, .crossModuleLandings, .crossModuleFormerTests:
			false
		}
	}

	/// The graph of `seed`: the one the corpus draws for it, or the one the loop matrix lists at that index.
	func fixture(forSeed seed: UInt64) throws -> GraphFuzzerFixture {
		switch self {
		case .base, .baseLarge, .seam, .publicMock:
			GraphFuzzerGenerator.releaseAcceptanceFixture(forSeed: seed, features: features, drawsLargeGraphs: drawsLargeGraphs)
		case .loopMatrix:
			try GraphFuzzerLoopMatrix.source(forSeed: seed).fixture(seed: seed)
		case .crossModuleFilled, .crossModuleFills:
			try crossModuleSource(forSeed: seed).crossModuleFixture(seed: seed)
		case .crossModuleConnect, .crossModuleAbove, .crossModuleOpenApp, .crossModuleTypes, .crossModuleManual, .crossModuleClosures, .crossModuleReentry, .crossModuleReceived, .crossModuleFormMock, .crossModuleLandings, .crossModuleFormerTests:
			try listedSource(forSeed: seed).fixture(seed: seed)
		}
	}

	/// The probes of `fixture`'s generated files, a graph of the corpus. A drawn corpus also calls each mock with a required
	/// parameter, with samples (`GraphFuzzerFixture.requiredParameterMockProbes(generatedFiles:)`).
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func probes(of fixture: GraphFuzzerFixture, generatedFiles: [String: String]) throws -> [DifferentialValueProbe] {
		switch self {
		case .base, .baseLarge:
			fixture.differentialValueProbes(generatedFiles: generatedFiles) + fixture.requiredParameterMockProbes(generatedFiles: generatedFiles).probes + fixture.optionalOverrideProbes(generatedFiles: generatedFiles)
		case .seam, .publicMock:
			fixture.differentialValueProbes(generatedFiles: generatedFiles) + fixture.requiredParameterMockProbes(generatedFiles: generatedFiles).probes
		case .loopMatrix:
			try GraphFuzzerLoopMatrix.source(forSeed: fixture.seed).probes(generatedFiles: generatedFiles, seed: fixture.seed)
		case .crossModuleFilled, .crossModuleFills:
			try crossModuleSource(forSeed: fixture.seed).probes(generatedFiles: generatedFiles, seed: fixture.seed)
		case .crossModuleConnect, .crossModuleAbove, .crossModuleOpenApp, .crossModuleTypes, .crossModuleManual, .crossModuleClosures, .crossModuleReentry, .crossModuleReceived, .crossModuleFormMock, .crossModuleLandings, .crossModuleFormerTests:
			try listedSource(forSeed: fixture.seed).source.probes(generatedFiles: generatedFiles, seed: fixture.seed)
		}
	}

	/// The names of the probes that call each entry of a release's generated files for `fixture`: none for an entry that takes
	/// a value nothing writes. A listed corpus names an entry with its labels and each probe as it is; a drawn corpus names a
	/// mock by its type alone, whose one name says only that a probe calls it, since a mock's required parameters may change.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func probeNamesByEntry(of fixture: GraphFuzzerFixture) throws -> (_ generatedFiles: [String: String]) -> [String: Set<String>] {
		guard let source = try loopMatrixSource(of: fixture) else {
			return { generatedFiles in
				let requiredParameterProbes = fixture.requiredParameterMockProbes(generatedFiles: generatedFiles)
				let calledMocks = (fixture.differentialValueProbes(generatedFiles: generatedFiles) + requiredParameterProbes.probes).filter(GraphFuzzerReleaseAcceptance.isMockProbe).map { String($0.name.prefix { $0 != "(" }) }
				return Dictionary(calledMocks.map { ($0, [$0]) } + requiredParameterProbes.mocksWithoutSamples.map { ("\($0).mock", []) }, uniquingKeysWith: { $0.union($1) })
			}
		}
		return { source.probeNamesByEntry(generatedFiles: $0, seed: fixture.seed) }
	}

	/// The source that a listed corpus writes `fixture` from, or `nil` for a drawn corpus.
	private func loopMatrixSource(of fixture: GraphFuzzerFixture) throws -> GraphFuzzerLoopMatrixSource? {
		switch self {
		case .base, .baseLarge, .seam, .publicMock:
			nil
		case .loopMatrix:
			try GraphFuzzerLoopMatrix.source(forSeed: fixture.seed)
		case .crossModuleFilled, .crossModuleFills:
			try crossModuleSource(forSeed: fixture.seed)
		case .crossModuleConnect, .crossModuleAbove, .crossModuleOpenApp, .crossModuleTypes, .crossModuleManual, .crossModuleClosures, .crossModuleReentry, .crossModuleReceived, .crossModuleFormMock, .crossModuleLandings, .crossModuleFormerTests:
			try listedSource(forSeed: fixture.seed).source
		}
	}

	/// The samples each instantiator with forwarded properties is called with in `fixture`, a graph of the corpus drawn
	/// storing every parameter: the base corpus value oracle's, or those the seam and public mock corpora's value
	/// oracles register for the draws whose instantiators forward a value.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func forwardedPropertiesSamples(of fixture: GraphFuzzerFixture) throws -> [DifferentialValueSample] {
		switch self {
		case .base, .baseLarge:
			GraphFuzzerSampleValues(fixture: fixture, model: GraphFuzzerMockMirrorModel(fixture: fixture)).forwardedPropertiesSamples
		case .seam:
			fixture.holeDrawForwardedPropertiesSamples + fixture.forwardedLabelAcrossSeamCallSamples
		case .publicMock:
			fixture.placeInFillInnerScreenSamples
		case .loopMatrix:
			try GraphFuzzerLoopMatrix.source(forSeed: fixture.seed).forwardedPropertiesSamples(seed: fixture.seed)
		case .crossModuleFilled, .crossModuleFills:
			try crossModuleSource(forSeed: fixture.seed).forwardedPropertiesSamples(seed: fixture.seed)
		case .crossModuleConnect, .crossModuleAbove, .crossModuleOpenApp, .crossModuleTypes, .crossModuleManual, .crossModuleClosures, .crossModuleReentry, .crossModuleReceived, .crossModuleFormMock, .crossModuleLandings, .crossModuleFormerTests:
			try listedSource(forSeed: fixture.seed).source.forwardedPropertiesSamples(seed: fixture.seed)
		}
	}

	/// The cross-module matrix family the corpus lists, or `nil` for a corpus of another kind.
	var crossModuleFamily: GraphFuzzerCrossModuleMatrixFamily? {
		switch self {
		case .base, .baseLarge, .seam, .publicMock, .loopMatrix, .crossModuleConnect, .crossModuleAbove, .crossModuleOpenApp, .crossModuleTypes, .crossModuleManual, .crossModuleClosures, .crossModuleReentry, .crossModuleReceived, .crossModuleFormMock, .crossModuleLandings, .crossModuleFormerTests:
			nil
		case .crossModuleFilled:
			.filled
		case .crossModuleFills:
			.fills
		}
	}

	/// The seeds of the corpus's listed graphs on which this tree's generator traps, which release acceptance gives to this
	/// tree's built `SafeDITool` in a process of its own rather than to the generator in the test process.
	var seedsTrappingThisTree: Set<UInt64> {
		switch self {
		case .base, .baseLarge, .seam, .publicMock, .loopMatrix:
			[]
		case .crossModuleFilled:
			GraphFuzzerCrossModuleMatrix.seedsTrappingThisTree(of: .filled)
		case .crossModuleFills:
			GraphFuzzerCrossModuleMatrix.seedsTrappingThisTree(of: .fills)
		case .crossModuleConnect, .crossModuleAbove, .crossModuleOpenApp, .crossModuleTypes, .crossModuleManual, .crossModuleClosures, .crossModuleReentry, .crossModuleReceived, .crossModuleFormMock, .crossModuleLandings, .crossModuleFormerTests:
			listedSet?.seedsTrappingThisTree ?? []
		}
	}

	/// The cross-module matrix's listed set the corpus judges, or `nil` for a corpus of another kind.
	var listedSet: GraphFuzzerCrossModuleListedSet? {
		switch self {
		case .base, .baseLarge, .seam, .publicMock, .loopMatrix, .crossModuleFilled, .crossModuleFills:
			nil
		case .crossModuleConnect:
			.connect
		case .crossModuleAbove:
			.above
		case .crossModuleOpenApp:
			.openApp
		case .crossModuleTypes:
			.types
		case .crossModuleManual:
			.manual
		case .crossModuleClosures:
			.closures
		case .crossModuleReentry:
			.reentry
		case .crossModuleReceived:
			.received
		case .crossModuleFormMock:
			.formMock
		case .crossModuleLandings:
			.landings
		case .crossModuleFormerTests:
			.formerTests
		}
	}

	private func listedSource(forSeed seed: UInt64) throws -> GraphFuzzerCrossModuleListedApp {
		guard let listedSet else {
			throw GraphFuzzerInfrastructureError(description: "The \(rawValue) corpus lists no app of a listed set.")
		}
		return try listedSet.source(forSeed: seed)
	}

	private func crossModuleSource(forSeed seed: UInt64) throws -> GraphFuzzerLoopMatrixSource {
		guard let family = crossModuleFamily else {
			throw GraphFuzzerInfrastructureError(description: "The \(rawValue) corpus lists no cross-module matrix graph.")
		}
		return try GraphFuzzerCrossModuleMatrix.source(forSeed: seed, of: family)
	}
}

/// What a release did with a graph: the tool rejected it, or it generated files, which were compiled with the fixture
/// against the release's runtime and macros.
struct GraphFuzzerReleaseRun: Equatable {
	enum Outcome: Equatable {
		case rejected(diagnostics: String)
		/// The tool crashed: a signal ended its process.
		case trapped(description: String)
		case compiled(generatedFiles: [String: String], toolWarnings: [String], compilation: GraphFuzzerReleaseCompilation)
	}

	let outcome: Outcome

	/// Whether the tool crashed.
	var isTrapped: Bool {
		switch outcome {
		case .trapped:
			true
		case .rejected, .compiled:
			false
		}
	}
}

/// The compile of a graph's fixture and generated files: its exit status and what the compiler reported, the fixture's
/// files under `fixtureDirectoryName` and the generated files under `generatedDirectoryName`, so that each diagnostic
/// tells by its path which it is about. Generated code a `#sourceLocation` directive attributes to a fixture's line is
/// located under `sourceLocationDirectoryName`, and is generated code too.
struct GraphFuzzerReleaseCompilation: Equatable {
	let exitCode: Int32
	let stderr: String

	static let fixtureDirectoryName = "Fixture"
	static let generatedDirectoryName = "Generated"
	static let sourceLocationDirectoryName = "SourceLocation"
	/// What precedes each fixture file's name in the compile, so that a `#sourceLocation` directive naming the fixture
	/// file produces a `#fileID` no compiled file has.
	static let fixtureFileNamePrefix = "fixture_"

	/// The message of each error or warning the compiler located in a fixture file (`inGeneratedFiles: false`) or a
	/// generated file, without its path, line and column, which differ between compiles. A continuation line of a
	/// multi-line diagnostic names no path, so it is never counted.
	func messages(ofSeverity severity: GraphFuzzerReleaseDiagnosticSeverity, inGeneratedFiles: Bool) -> [String] {
		let directories = inGeneratedFiles ? [Self.generatedDirectoryName, Self.sourceLocationDirectoryName] : [Self.fixtureDirectoryName]
		let marker = ": \(severity.rawValue): "
		return stderr.split(separator: "\n").compactMap { line -> String? in
			guard line.hasPrefix("/"), directories.contains(where: { line.contains("/\($0)/") }), let range = line.range(of: marker) else { return nil }
			return String(line[range.upperBound...])
		}
	}
}

enum GraphFuzzerReleaseDiagnosticSeverity: String {
	case error
	case warning
}

/// Release acceptance's verdict on one graph. The classes are assigned first match in this order: A, T, C, D, E, then F
/// or B from the values.
enum GraphFuzzerReleaseAcceptanceClass: String, CaseIterable, Comparable, Sendable {
	/// A: the older release rejects the graph – its tool, its macros, or the compile of its generated code. A graph the
	/// older release rejects cannot be a break.
	case olderReleaseRejects = "A"
	/// B: both accept the graph and every probe builds equal values.
	case valuesAgree = "B"
	/// C: this tree's tool rejects a graph the older release accepts.
	case currentRejects = "C"
	/// D: this tree's generated code, or the fixture under its macros, does not compile where the older release's did.
	case currentDoesNotCompile = "D"
	/// E: this tree's generated code draws a warning the older release's did not.
	case currentDrawsNewGeneratedWarning = "E"
	/// F: a probe builds other values with this tree than with the older release.
	case valuesDiffer = "F"
	/// T: this tree's tool crashes on a graph the older release accepts.
	case currentTraps = "T"
	/// The comparator could not describe the graph's values on one path: a harness failure, never a verdict.
	case valuesNotCompared = "X"

	static func < (lhs: Self, rhs: Self) -> Bool {
		lhs.rawValue < rhs.rawValue
	}

	/// Whether the class is a break: a graph the older release accepts that this tree no longer accepts, compiles,
	/// compiles cleanly, or builds the same values for.
	var isBreak: Bool {
		switch self {
		case .currentRejects, .currentTraps, .currentDoesNotCompile, .currentDrawsNewGeneratedWarning, .valuesDiffer:
			true
		case .olderReleaseRejects, .valuesAgree, .valuesNotCompared:
			false
		}
	}
}

/// Why the older release rejected a graph (class A).
enum GraphFuzzerReleaseRejection: String, CaseIterable, Sendable {
	/// Its tool reported an error.
	case toolError = "tool"
	/// Its macros rejected the fixture: an error located in a fixture file.
	case macroError = "macro"
	/// Its generated code did not compile.
	case compileFailure = "compile"
}

/// A fact about a graph that is no break on its own.
enum GraphFuzzerReleaseAnnotation: String, CaseIterable, Comparable, Sendable {
	/// This tree's tool or macros report a warning about the fixture that the older release's did not, such as a
	/// deprecation: something a user sees and can act on in source they own.
	case newSourceDiagnostic = "new-source-diagnostic"
	/// Both releases' generated code draws a warning: no break, but a defect the older release shares.
	case sharedGeneratedWarning = "shared-generated-warning"
	/// This tree's generated code draws a warning the older release's did not, and its values differ too: class F, which
	/// a corpus that compares values past such a warning reports over E.
	case newGeneratedWarning = "new-generated-warning"
	/// The graph's mocks differ from the older release's and agree with the finished app (`GraphFuzzerReleaseRule`): class B.
	case mockMatchesFinishedApp = "mock-matches-finished-app"

	static func < (lhs: Self, rhs: Self) -> Bool {
		lhs.rawValue < rhs.rawValue
	}
}

/// Why a probe of one release's generated code was not compared: the other release generated no such probe, or nothing can
/// be handed to the mock it would call.
enum GraphFuzzerReleaseProbeSkip: String, CaseIterable, Comparable, Sendable {
	/// Only this tree generates the probe, such as a mock whose parameters all gained defaults.
	case onlyCurrentGenerates = "only-current"
	/// Only the older release generates the probe.
	case onlyOlderReleaseGenerates = "only-older-release"
	/// A mock this tree generates requires a parameter of a type without a sample (`GraphFuzzerSampleValues`).
	case requiresParameterWithoutSample = "no-sample"

	static func < (lhs: Self, rhs: Self) -> Bool {
		lhs.rawValue < rhs.rawValue
	}
}

/// Release acceptance's verdict on one graph, with what it compared.
struct GraphFuzzerReleaseVerdict: Equatable {
	var verdictClass: GraphFuzzerReleaseAcceptanceClass
	var rejection: GraphFuzzerReleaseRejection?
	var annotations: [GraphFuzzerReleaseAnnotation] = []
	/// The root probes and mock probes both releases generated, which the values compare.
	var rootProbeCount = 0
	var mockProbeCount = 0
	var skippedProbeCounts: [GraphFuzzerReleaseProbeSkip: Int] = [:]
	/// What the verdict rests on: the first diagnostics of a rejection or failed compile, the new warnings, or the
	/// differing values.
	var details = ""
	/// What a caller of the older release's generated code can write that this tree's doesn't take
	/// (`GraphFuzzerOfferedParameters.losses(since:)`): a break beside the class, whatever the class, since no probe can
	/// pass a parameter that only one release offers. Empty where one release rejects the graph.
	var lostParameters: [String] = []
	/// Whether the corpus lists the graph as one this tree's generator traps on (`seedsTrappingThisTree`), though this
	/// tree's tool did not crash on it.
	var isListedAsTrappingButDoesNot = false

	/// Whether the graph is a break only because its values differ: no new warning beside them, and no lost parameter.
	var isBreakOfValuesAlone: Bool {
		verdictClass == .valuesDiffer && lostParameters.isEmpty && !annotations.contains(.newGeneratedWarning)
	}

	/// The first 16 digits of the SHA-256 digest of `details`, which stands for a text too long for a list of seeds.
	var detailsDigest: String {
		String(sha256HexDigest(of: Data(details.utf8)).prefix(16))
	}

	/// `details` for a reader: the comparator calls the path it compares with the known right one, and here that is only the
	/// older release's own code, `releaseName`, which may be the wrong one of the two. The digest keeps the comparator's words.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func details(namingRelease releaseName: String) -> String {
		let knownRight = "\n  known right: "
		return details.replacing(knownRight, with: "\n  \(releaseName): ".padding(toLength: max(knownRight.count, releaseName.count + 5), withPad: " ", startingAt: 0))
	}

	/// Why the list of the graphs that trap this tree's generator is out of date for the graph of `seed`, or `nil` where it
	/// is not. It holds whatever the class is, so a listed graph the older release rejects is checked too.
	func trapListProblem(ofSeed seed: UInt64) -> String? {
		guard isListedAsTrappingButDoesNot else { return nil }
		return "Seed \(seed) is listed as trapping this tree’s generator (`seedsTrappingThisTree`), but its tool ends without a crash. Remove it from the list."
	}

	/// The verdict's class, with the older release's rejection reason after a slash.
	var classDescription: String {
		if let rejection {
			"\(verdictClass.rawValue)/\(rejection.rawValue)"
		} else {
			verdictClass.rawValue
		}
	}
}

/// A base corpus graph whose generated code captures a plain `LazilyInstantiated` in a `Sendable` builder's closure, which
/// SafeDI leaves to the compiler to report. The corpus accepts the compiler's message about this one value only because
/// the older release refuses the graph for the same value, 2.4.6 with an error of its tool: a graph the older release
/// builds is a break, whatever the message says. Release acceptance checks that refusal (`problem(in:)`) for each graph listed.
struct GraphFuzzerRefusedLazyCapture: Equatable, Sendable {
	let seed: UInt64
	/// The captured value's label.
	let label: String
	/// The type of the instance the value's `LazilyInstantiated` builds.
	let instanceTypeName: String

	/// The base corpus's graphs, in seed order.
	static let baseCorpusCaptures = [
		GraphFuzzerRefusedLazyCapture(seed: 3_548, label: "lazyT0", instanceTypeName: "S3548_T1"),
		GraphFuzzerRefusedLazyCapture(seed: 3_630, label: "lazyT2", instanceTypeName: "S3630_T2"),
		GraphFuzzerRefusedLazyCapture(seed: 4_312, label: "lazyT3", instanceTypeName: "S4312_T3"),
	]

	/// What the compiler reports of the capture.
	var compilerErrorText: String {
		"capture of '\(label)' with non-Sendable type 'LazilyInstantiated<\(instanceTypeName)>' in a '@Sendable' closure"
	}

	/// What each error of a release's tool that refuses the capture itself says of the capture.
	var olderReleaseErrorText: String {
		"which cannot capture `\(label): LazilyInstantiated<\(instanceTypeName)>`"
	}

	/// Why `verdict`, release acceptance's on the graph, doesn't allow the corpus to accept the compiler's message, or `nil`
	/// where the older release refuses the graph for the captured value alone: its tool does, or the compiler does as here.
	func problem(in verdict: GraphFuzzerReleaseVerdict) -> String? {
		let errors = verdict.details.split(separator: "\n")
		let refusalText: String? = switch verdict.rejection {
		case .toolError:
			olderReleaseErrorText
		case .compileFailure:
			compilerErrorText
		case .macroError, nil:
			nil
		}
		guard let refusalText, !errors.isEmpty, errors.allSatisfy({ $0.contains(refusalText) }) else {
			return "Seed \(seed) captures `\(label)` in a `@Sendable` closure, which the base corpus accepts only while the older release refuses the graph for it, but the older release does not (class \(verdict.classDescription)). Remove it from `GraphFuzzerRefusedLazyCapture.baseCorpusCaptures`."
		}
		return nil
	}
}

/// What release acceptance needs from both releases before it compares values: either the verdict, or the probes the
/// value comparison is to describe.
enum GraphFuzzerReleaseClassification: Equatable {
	case decided(GraphFuzzerReleaseVerdict)
	/// Both releases accept the graph and compile its code cleanly: the values decide between B and F. The verdict holds
	/// the annotations and probe counts so far. Where it is already E, a new generated warning, the values decide
	/// between E and F.
	case comparesValues(GraphFuzzerReleaseVerdict, probes: [DifferentialValueProbe])

	/// Marks the verdict, decided or not, as one of a graph listed as trapping this tree's generator that does not trap it.
	mutating func reportsAsListedTrapThatDoesNot() {
		switch self {
		case var .decided(verdict):
			verdict.isListedAsTrappingButDoesNot = true
			self = .decided(verdict)
		case .comparesValues(var verdict, let probes):
			verdict.isListedAsTrappingButDoesNot = true
			self = .comparesValues(verdict, probes: probes)
		}
	}
}

/// A tool's process that a signal ended.
struct GraphFuzzerToolTrap: Error, CustomStringConvertible {
	let signal: Int32

	var description: String {
		"The tool crashed: signal \(signal) ended its process."
	}
}

enum GraphFuzzerReleaseAcceptance {
	/// The number of diagnostic lines a verdict's details quote from each side.
	private static let quotedLineCount = 3

	/// Classifies a graph from what each release did with it, before values: A, T, C, D, E, or the probes to compare.
	/// - Parameters:
	///   - older: The older release's run.
	///   - current: This tree's run.
	///   - comparesValuesPastNewGeneratedWarnings: Whether a graph whose generated code draws a new warning still has its
	///     values compared, so that a wrong value is F rather than hidden behind E. The cross-module matrix's listed sets
	///     compare them, as the test matrix does: the warning about a builder generated and never called comes with wrong
	///     values in many of its apps.
	///   - probeNamesByEntry: The names of the probes that call each entry of a release's generated files. Where both releases
	///     generate an entry with the same labels, each probe that calls the older one's calls this tree's too, or the graph
	///     fails: what writes the probes then doesn't know a spelling of this tree's code, and the values that the probe
	///     compared would go unseen.
	///   - probes: The probes each release's generated files have (`GraphFuzzerFixture.differentialValueProbes`).
	static func classify(
		older: GraphFuzzerReleaseRun,
		current: GraphFuzzerReleaseRun,
		comparesValuesPastNewGeneratedWarnings: Bool = false,
		probeNamesByEntry: (_ generatedFiles: [String: String]) -> [String: Set<String>] = { _ in [:] },
		probes: (_ generatedFiles: [String: String]) throws -> [DifferentialValueProbe],
	) rethrows -> GraphFuzzerReleaseClassification {
		let olderGeneratedFiles: [String: String]
		let olderToolWarnings: [String]
		let olderCompilation: GraphFuzzerReleaseCompilation
		switch older.outcome {
		case let .rejected(diagnostics):
			return .decided(GraphFuzzerReleaseVerdict(verdictClass: .olderReleaseRejects, rejection: .toolError, details: quoted(errorLinesOf: diagnostics)))
		case let .trapped(description):
			return .decided(GraphFuzzerReleaseVerdict(verdictClass: .olderReleaseRejects, rejection: .toolError, details: description))
		case let .compiled(generatedFiles, toolWarnings, compilation):
			guard compilation.exitCode == 0 else {
				let fixtureErrors = compilation.messages(ofSeverity: .error, inGeneratedFiles: false)
				let generatedErrors = compilation.messages(ofSeverity: .error, inGeneratedFiles: true)
				return .decided(GraphFuzzerReleaseVerdict(
					verdictClass: .olderReleaseRejects,
					rejection: fixtureErrors.isEmpty ? .compileFailure : .macroError,
					details: quoted(fixtureErrors.isEmpty ? generatedErrors : fixtureErrors),
				))
			}
			olderGeneratedFiles = generatedFiles
			olderToolWarnings = toolWarnings
			olderCompilation = compilation
		}
		switch current.outcome {
		case let .rejected(diagnostics):
			return .decided(GraphFuzzerReleaseVerdict(verdictClass: .currentRejects, details: quoted(errorLinesOf: diagnostics)))
		case let .trapped(description):
			return .decided(GraphFuzzerReleaseVerdict(verdictClass: .currentTraps, details: description))
		case let .compiled(generatedFiles, toolWarnings, compilation):
			let lostParameters = GraphFuzzerOfferedParameters(generatedFiles: generatedFiles).losses(since: GraphFuzzerOfferedParameters(generatedFiles: olderGeneratedFiles))
			guard compilation.exitCode == 0 else {
				let errors = compilation.messages(ofSeverity: .error, inGeneratedFiles: false) + compilation.messages(ofSeverity: .error, inGeneratedFiles: true)
				return .decided(GraphFuzzerReleaseVerdict(
					verdictClass: .currentDoesNotCompile,
					details: quoted(errors.isEmpty ? ["The compiler located no error and exited with \(compilation.exitCode), as when it crashes."] : errors),
					lostParameters: lostParameters,
				))
			}
			var verdict = GraphFuzzerReleaseVerdict(verdictClass: .valuesAgree, lostParameters: lostParameters)
			let newSourceDiagnostics = messages(
				compilation.messages(ofSeverity: .warning, inGeneratedFiles: false) + toolWarnings.map(warningMessage(of:)),
				notIn: olderCompilation.messages(ofSeverity: .warning, inGeneratedFiles: false) + olderToolWarnings.map(warningMessage(of:)),
			)
			if !newSourceDiagnostics.isEmpty {
				verdict.annotations.append(.newSourceDiagnostic)
			}
			let generatedWarnings = compilation.messages(ofSeverity: .warning, inGeneratedFiles: true)
			let newGeneratedWarnings = messages(generatedWarnings, notIn: olderCompilation.messages(ofSeverity: .warning, inGeneratedFiles: true))
			if !newGeneratedWarnings.isEmpty {
				verdict.verdictClass = .currentDrawsNewGeneratedWarning
				verdict.details = quoted(newGeneratedWarnings)
				guard comparesValuesPastNewGeneratedWarnings else {
					return .decided(verdict)
				}
			}
			if newGeneratedWarnings.isEmpty, !generatedWarnings.isEmpty {
				verdict.annotations.append(.sharedGeneratedWarning)
			}
			let currentProbes = try probes(generatedFiles)
			let olderProbes = try probes(olderGeneratedFiles)
			let olderExpressionByName = Dictionary(olderProbes.map { ($0.name, $0.expression) }, uniquingKeysWith: { first, _ in first })
			let olderProbeNames = Set(olderExpressionByName.keys)
			let currentProbeNames = Set(currentProbes.map(\.name))
			// A probe's name says what it calls and with what; the two releases may spell the arguments' types otherwise.
			let comparedProbes = currentProbes.compactMap { probe in
				olderExpressionByName[probe.name].map { olderExpression in
					olderExpression == probe.expression ? probe : DifferentialValueProbe(name: probe.name, expression: probe.expression, knownRightExpression: olderExpression)
				}
			}
			let currentProbeNamesByEntry = probeNamesByEntry(generatedFiles)
			for skip in GraphFuzzerReleaseProbeSkip.allCases {
				let count = switch skip {
				case .onlyCurrentGenerates:
					currentProbeNames.subtracting(olderProbeNames).count
				case .onlyOlderReleaseGenerates:
					olderProbeNames.subtracting(currentProbeNames).count
				case .requiresParameterWithoutSample:
					currentProbeNamesByEntry.values.count(where: \.isEmpty)
				}
				if count > 0 {
					verdict.skippedProbeCounts[skip] = count
				}
			}
			verdict.mockProbeCount = comparedProbes.count(where: isMockProbe)
			verdict.rootProbeCount = comparedProbes.count - verdict.mockProbeCount
			let lostProbeNames = probeNamesByEntry(olderGeneratedFiles).flatMap { entry, olderNames in
				currentProbeNamesByEntry[entry].map { olderNames.subtracting($0) } ?? []
			}
			guard lostProbeNames.isEmpty else {
				return .decided(valuesNotCompared(verdict, because: "Nothing writes these probes for this tree’s generated code, which offers what they call as the older release does. The probes’ writer knows no value for a type as this tree spells it:\n\(lostProbeNames.sorted().joined(separator: "\n"))"))
			}
			return .comparesValues(verdict, probes: comparedProbes)
		}
	}

	/// Completes a verdict that compared values with the comparison's result: B when no probe differs, F when one does,
	/// and X when the comparator could not describe a path. A graph whose generated code draws a new warning stays E only
	/// where no probe differs. A probe that only creates the instance of a lazily instantiated wrapper later than the older
	/// release agrees with it: laziness is what the wrapper is for.
	static func verdict(
		_ verdict: GraphFuzzerReleaseVerdict,
		comparing result: Result<DifferentialValueComparison, DifferentialValueOracleError>,
	) -> GraphFuzzerReleaseVerdict {
		var verdict = verdict
		switch result {
		case let .success(comparison):
			let valuesAgree = comparison.differences.isEmpty || comparison.differsOnlyInLaterLazyInstances
			if valuesAgree, verdict.rootProbeCount + verdict.mockProbeCount == 0 {
				verdict = valuesNotCompared(verdict, because: "Both releases build the graph, but no probe compares a value of it.")
			} else if valuesAgree {
				if verdict.verdictClass != .currentDrawsNewGeneratedWarning {
					verdict.verdictClass = .valuesAgree
				}
			} else {
				if verdict.verdictClass == .currentDrawsNewGeneratedWarning {
					verdict.annotations.append(.newGeneratedWarning)
				}
				verdict.verdictClass = .valuesDiffer
				verdict.details = comparison.differences.map(\.description).joined(separator: "\n")
			}
		case let .failure(error):
			return valuesNotCompared(verdict, because: "\(error)")
		}
		return verdict
	}

	/// The verdict X on a graph whose values were to be compared and were not. A graph whose generated code draws a new
	/// warning is X too, with that warning as an annotation, so that its listing as class E does not hide the failure.
	static func valuesNotCompared(_ verdict: GraphFuzzerReleaseVerdict, because reason: String) -> GraphFuzzerReleaseVerdict {
		var verdict = verdict
		if verdict.verdictClass == .currentDrawsNewGeneratedWarning {
			verdict.annotations.append(.newGeneratedWarning)
		}
		verdict.verdictClass = .valuesNotCompared
		verdict.details = reason
		return verdict
	}

	/// Whether a probe calls a generated mock rather than building a root.
	static func isMockProbe(_ probe: DifferentialValueProbe) -> Bool {
		probe.name.contains(".mock(") || probe.name.contains(".__safeDI_mock(")
	}

	/// Runs `release` over `fixture` and, when its tool accepts the graph, compiles the fixture and the generated files
	/// against the release's runtime and macros.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func run(
		_ release: GraphFuzzerRelease,
		over fixture: GraphFuzzerFixture,
		filesToDelete: inout [URL],
	) async throws -> GraphFuzzerReleaseRun {
		let toolOutcome: GraphFuzzerToolOutcome
		do {
			toolOutcome = switch release.tool {
			case .inProcess:
				try await GraphFuzzerOracle.toolOutcome(of: fixture)
			case let .executable(toolURL):
				if let modules = fixture.modules {
					try await executableSplitToolOutcome(of: fixture, modules: modules, toolURL: toolURL, filesToDelete: &filesToDelete)
				} else {
					try await executableToolOutcome(of: fixture, toolURL: toolURL, filesToDelete: &filesToDelete)
				}
			}
		} catch let trap as GraphFuzzerToolTrap {
			return GraphFuzzerReleaseRun(outcome: .trapped(description: trap.description))
		}
		switch toolOutcome {
		case let .rejected(diagnostics):
			return GraphFuzzerReleaseRun(outcome: .rejected(diagnostics: diagnostics))
		case let .accepted(generatedFiles, warnings):
			let compilation = try await compile(fixture, generatedFiles: generatedFiles, runtimeSource: release.runtimeSource, filesToDelete: &filesToDelete)
			return GraphFuzzerReleaseRun(outcome: .compiled(generatedFiles: generatedFiles, toolWarnings: warnings, compilation: compilation))
		}
	}

	/// The value graph of a graph both releases accept: this tree's generated code as the feature path, the older
	/// release's, compiled against its runtime, as the known-right path, and the samples each instantiator with
	/// forwarded properties is called with.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func valueGraph(
		of fixture: GraphFuzzerFixture,
		corpus: GraphFuzzerReleaseAcceptanceCorpus = .base,
		older: (release: GraphFuzzerRelease, generatedFiles: [String: String]),
		current: (release: GraphFuzzerRelease, generatedFiles: [String: String]),
		probes: [DifferentialValueProbe],
	) throws -> DifferentialValueGraph {
		func path(_ side: (release: GraphFuzzerRelease, generatedFiles: [String: String])) -> DifferentialValuePath {
			DifferentialValuePath(modules: DifferentialValuePath(fixture: fixture, generatedFiles: side.generatedFiles).modules, runtimeSource: side.release.runtimeSource)
		}
		return try DifferentialValueGraph(
			name: "seed \(fixture.seed)",
			feature: path(current),
			knownRight: path(older),
			probes: probes,
			samples: corpus.forwardedPropertiesSamples(of: fixture),
			keepsDescriptions: false,
		)
	}

	/// Judges `seeds` of `corpus`, each graph drawn storing every parameter, `older` against `current`, running the
	/// graphs of each batch concurrently and comparing a batch's values in one comparison, under `batchLimits`; a graph
	/// whose probe spends those traversals is compared again on its own under `DifferentialValueLimits.isolatedFuzzerGraph`,
	/// and, where `lastComparisonLimits` tells fewer calls apart, a last time under those.
	/// A graph listed as trapping this tree's generator is given to this tree's built tool in a process of its own, which its
	/// crash ends rather than the run. The verdicts are in seed order.
	/// - Parameters:
	///   - trappingSeeds: The seeds listed as trapping this tree's generator, or `nil` for the corpus's own.
	///   - rules: The rules that may explain a graph's differences.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func verdicts(
		forSeeds seeds: [UInt64],
		of corpus: GraphFuzzerReleaseAcceptanceCorpus = .base,
		older: GraphFuzzerRelease,
		current: GraphFuzzerRelease = .currentTree,
		batchSize: Int = 25,
		batchLimits: DifferentialValueLimits = DifferentialValueLimits(),
		trappingSeeds: Set<UInt64>? = nil,
		rules: Set<GraphFuzzerReleaseRule> = GraphFuzzerReleaseRule.inForce,
	) async throws -> [(seed: UInt64, verdict: GraphFuzzerReleaseVerdict)] {
		await ProcessSlots.shared.takePlaceInLine(for: Test.current?.id)
		let batches = stride(from: 0, to: seeds.count, by: batchSize).map { Array(seeds[$0..<min($0 + batchSize, seeds.count)]) }
		var verdicts = [(seed: UInt64, verdict: GraphFuzzerReleaseVerdict)]()
		try await withThrowingTaskGroup(of: [(seed: UInt64, verdict: GraphFuzzerReleaseVerdict)].self) { group in
			for batch in batches {
				group.addTask {
					try await batchVerdicts(forSeeds: batch, of: corpus, older: older, current: current, limits: batchLimits.tellingContextsApart(byCalls: corpus.traversalContextLength), trappingSeeds: trappingSeeds ?? corpus.seedsTrappingThisTree, rules: rules)
				}
			}
			for try await batchVerdicts in group {
				verdicts += batchVerdicts
			}
		}
		return verdicts.sorted { $0.seed < $1.seed }
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func batchVerdicts(
		forSeeds seeds: [UInt64],
		of corpus: GraphFuzzerReleaseAcceptanceCorpus,
		older: GraphFuzzerRelease,
		current: GraphFuzzerRelease,
		limits: DifferentialValueLimits,
		trappingSeeds: Set<UInt64>,
		rules: Set<GraphFuzzerReleaseRule>,
	) async throws -> [(seed: UInt64, verdict: GraphFuzzerReleaseVerdict)] {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let classifications = try await withThrowingTaskGroup(of: (seed: UInt64, classification: GraphFuzzerReleaseClassification, graph: DifferentialValueGraph?, filesToDelete: [URL]).self) { group in
			for seed in seeds {
				group.addTask {
					var filesToDelete = [URL]()
					let fixture = try corpus.fixture(forSeed: seed)
					let (classification, graph) = try await classification(of: fixture, corpus: corpus, older: older, current: current, isListedAsTrapping: current.tool == .inProcess && trappingSeeds.contains(seed), filesToDelete: &filesToDelete)
					return (seed, classification, graph, filesToDelete)
				}
			}
			var classifications = [(seed: UInt64, classification: GraphFuzzerReleaseClassification, graph: DifferentialValueGraph?)]()
			for try await result in group {
				filesToDelete += result.filesToDelete
				classifications.append((result.seed, result.classification, result.graph))
			}
			return classifications.sorted { $0.seed < $1.seed }
		}
		let graphs = classifications.compactMap(\.graph)
		let comparisons = graphs.isEmpty ? [] : try await DifferentialValueOracle.compare(graphs: graphs, limits: limits, filesToDelete: &filesToDelete) ?? []
		var comparisonByName = [String: Result<DifferentialValueComparison, DifferentialValueOracleError>]()
		for comparison in comparisons {
			comparisonByName[comparison.name] = comparison.result
		}
		// A graph whose probe spent the batch's traversals is compared again on its own with the budget the corpora give
		// the seeds they isolate (`DifferentialValueLimits.isolatedFuzzerGraph`), so that its verdict is a comparison
		// rather than a harness failure, while every other graph keeps the batch's budget and speed.
		// One that spends those too is compared a last time, where that tells fewer calls apart, with each builder
		// called once beneath the same last calls (`DifferentialValueLimits.loopsOfBuildersFuzzerGraph`).
		func hasSameGeneratedCode(_ graph: DifferentialValueGraph) -> Bool {
			graph.feature.modules.map(\.generatedFiles) == graph.knownRight.modules.map(\.generatedFiles)
		}
		let callsToldApartByHubName = Dictionary(uniqueKeysWithValues: classifications.compactMap { classification in
			classification.graph.flatMap { graph in corpus.callsToldApartBySeedOfHubs[classification.seed].map { (graph.name, $0) } }
		})
		for lastLimits in [nil] + (corpus.lastComparisonLimits.map { [$0] } ?? []) {
			let graphsSpendingTraversals = graphs.filter { graph in
				guard case let .failure(error) = comparisonByName[graph.name] else { return false }
				// Where the corpus tells calls apart, a graph of the same generated code was compared with fewer calls already.
				// A hub's graph was too.
				return error.spentTraversals && (lastLimits == nil || corpus.traversalContextLength == nil || !(hasSameGeneratedCode(graph) || callsToldApartByHubName[graph.name] != nil))
			}
			guard !graphsSpendingTraversals.isEmpty else { break }
			let isolatedComparisons = try await withThrowingTaskGroup(of: (name: String, result: Result<DifferentialValueComparison, DifferentialValueOracleError>?, filesToDelete: [URL]).self) { group in
				for graph in graphsSpendingTraversals {
					let limits = lastLimits ?? .isolatedFuzzerGraph.tellingContextsApart(byCalls: callsToldApartByHubName[graph.name]
						?? corpus.isolatedTraversalContextLength(ofGraphWithSameGeneratedCode: hasSameGeneratedCode(graph)))
					group.addTask {
						var filesToDelete = [URL]()
						let comparison = try await DifferentialValueOracle.compare(graphs: [graph], limits: limits, filesToDelete: &filesToDelete)?.first
						return (graph.name, comparison?.result, filesToDelete)
					}
				}
				var isolatedComparisons = [(name: String, result: Result<DifferentialValueComparison, DifferentialValueOracleError>?)]()
				for try await isolated in group {
					filesToDelete += isolated.filesToDelete
					isolatedComparisons.append((isolated.name, isolated.result))
				}
				return isolatedComparisons
			}
			for (name, result) in isolatedComparisons {
				if let result {
					comparisonByName[name] = result
				}
			}
		}
		var verdicts = [(seed: UInt64, verdict: GraphFuzzerReleaseVerdict)]()
		for (seed, classification, graph) in classifications {
			switch classification {
			case let .decided(verdict):
				verdicts.append((seed, verdict))
			case let .comparesValues(verdict, probes):
				guard let graph, let result = comparisonByName[graph.name] else {
					verdicts.append((seed, valuesNotCompared(verdict, because: "The comparator returned no comparison: compile verification is off (SAFEDI_SKIP_COMPILE_CHECK).")))
					continue
				}
				let comparedVerdict = Self.verdict(verdict, comparing: result)
				let fixture = try corpus.fixture(forSeed: seed)
				if case let .success(comparison) = result, let explaining = try await rulesExplaining(comparison, ofGraphWith: comparedVerdict, fixture: fixture, graph: graph, corpus: corpus, probes: probes, older: older, current: current, among: rules, filesToDelete: &filesToDelete) {
					verdicts.append((seed, Self.verdict(comparedVerdict, explainedBy: explaining)))
				} else {
					verdicts.append((seed, comparedVerdict))
				}
			}
		}
		return verdicts
	}

	/// Classifies `fixture` from what each release does with it, with the graph of the values to compare where both build it.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func classification(
		of fixture: GraphFuzzerFixture,
		corpus: GraphFuzzerReleaseAcceptanceCorpus,
		older: GraphFuzzerRelease,
		current: GraphFuzzerRelease,
		isListedAsTrapping: Bool = false,
		filesToDelete: inout [URL],
	) async throws -> (classification: GraphFuzzerReleaseClassification, graph: DifferentialValueGraph?) {
		let olderRun = try await run(older, over: fixture, filesToDelete: &filesToDelete)
		let currentRun = try await run(isListedAsTrapping ? .currentTreeInItsOwnProcess() : current, over: fixture, filesToDelete: &filesToDelete)
		var classification = try classify(
			older: olderRun,
			current: currentRun,
			comparesValuesPastNewGeneratedWarnings: corpus.listedSet != nil,
			probeNamesByEntry: corpus.probeNamesByEntry(of: fixture),
			probes: { try corpus.probes(of: fixture, generatedFiles: $0) },
		)
		if isListedAsTrapping, !currentRun.isTrapped {
			classification.reportsAsListedTrapThatDoesNot()
		}
		guard case let .comparesValues(_, probes) = classification,
		      case let .compiled(olderGeneratedFiles, _, _) = olderRun.outcome,
		      case let .compiled(currentGeneratedFiles, _, _) = currentRun.outcome
		else {
			return (classification, nil)
		}
		return try (classification, valueGraph(of: fixture, corpus: corpus, older: (older, olderGeneratedFiles), current: (current, currentGeneratedFiles), probes: probes))
	}

	// MARK: Rules

	/// The rules that explain every difference of a graph, in the order its properties are declared in and in the reverse one,
	/// or `nil` where they don't, or where the graph is a break for another reason too.
	///
	/// Each difference must be one of a mock that a person calls, and none may be a value that this tree leaves out
	/// (`GraphFuzzerReleaseRule.leavesOutAValue(_:)`). The mocks that differ, in either order, must then match the finished app
	/// in both.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func rulesExplaining(
		_ comparison: DifferentialValueComparison,
		ofGraphWith verdict: GraphFuzzerReleaseVerdict,
		fixture: GraphFuzzerFixture,
		graph: DifferentialValueGraph,
		corpus: GraphFuzzerReleaseAcceptanceCorpus,
		probes: [DifferentialValueProbe],
		older: GraphFuzzerRelease,
		current: GraphFuzzerRelease,
		among rules: Set<GraphFuzzerReleaseRule>,
		filesToDelete: inout [URL],
	) async throws -> Set<GraphFuzzerReleaseRule>? {
		/// The probes that differ, or `nil` where one of the differences is of a kind that no finished app can speak for.
		func namesOfDifferingMockProbes(_ comparison: DifferentialValueComparison) -> Set<String>? {
			let differences = comparison.differencesBeyondLaterLazyInstances
			guard differences.allSatisfy({ GraphFuzzerReleaseRule.mockedType(ofProbe: $0.probe) != nil && !GraphFuzzerReleaseRule.leavesOutAValue($0) }) else { return nil }
			return Set(differences.map(\.probe))
		}
		guard rules.contains(.mockMatchesFinishedApp), verdict.isBreakOfValuesAlone, let differing = namesOfDifferingMockProbes(comparison) else { return nil }
		let reversed = GraphFuzzerReleaseRule.fixture(reversingPropertiesOf: fixture)
		var compared = [(fixture: fixture, graph: graph, probes: probes)]
		var differingInEitherOrder = differing
		if reversed != fixture {
			let (reversedClassification, reversedGraph) = try await classification(of: reversed, corpus: corpus, older: older, current: current, filesToDelete: &filesToDelete)
			guard case let .comparesValues(reversedVerdict, reversedProbes) = reversedClassification, let reversedGraph else { return nil }
			let limits = DifferentialValueLimits.isolatedFuzzerGraph.tellingContextsApart(byCalls: corpus.isolatedTraversalContextLength(ofGraphWithSameGeneratedCode: false))
			guard case let .success(reversedComparison) = try await DifferentialValueOracle.compare(graphs: [reversedGraph], limits: limits, filesToDelete: &filesToDelete)?.first?.result else { return nil }
			let comparedVerdict = Self.verdict(reversedVerdict, comparing: .success(reversedComparison))
			switch comparedVerdict.verdictClass {
			case .valuesAgree where comparedVerdict.lostParameters.isEmpty, .valuesDiffer where comparedVerdict.isBreakOfValuesAlone:
				guard let differingReversed = namesOfDifferingMockProbes(reversedComparison) else { return nil }
				differingInEitherOrder.formUnion(differingReversed)
				compared.append((reversed, reversedGraph, reversedProbes))
			case .valuesAgree, .valuesDiffer, .olderReleaseRejects, .currentRejects, .currentDoesNotCompile, .currentDrawsNewGeneratedWarning, .currentTraps, .valuesNotCompared:
				return nil
			}
		}
		for (fixture, graph, probes) in compared {
			guard differingInEitherOrder.isSubset(of: probes.map(\.name)),
			      try await mocksMatchFinishedApps(of: fixture, graph: graph, probes: probes.filter { differingInEitherOrder.contains($0.name) }, corpus: corpus, older: older, current: current, filesToDelete: &filesToDelete)
			else { return nil }
		}
		return [.mockMatchesFinishedApp]
	}

	/// How far a mock is compared with its finished app: seven calls of each builder on a path, the first value and six rounds of
	/// a loop of builders.
	static let finishedAppLimits = DifferentialValueLimits(probeTimeLimitInSeconds: 300, traversalsPerProbe: 200_000, traversalsOfOneWrapperOnAPath: 7)

	/// Whether each mock that `probes` call builds, with this tree’s generated code, what the finished app builds in its place.
	///
	/// The finished app is `fixture` with what nothing builds made buildable (`GraphFuzzerReleaseRule.fixture(completing:)`),
	/// and the root that builds the mocked type beside what its mock builds, a mirror of the value oracle’s
	/// (`GraphFuzzerMockMirror`). Both releases generate it, and it is compiled and run each time: no stored output is read.
	/// Where it can’t be built, a mirror is missing, a builder can’t be opened or a probe spends its traversals, nothing
	/// matches.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func mocksMatchFinishedApps(
		of fixture: GraphFuzzerFixture,
		graph: DifferentialValueGraph,
		probes: [DifferentialValueProbe],
		corpus: GraphFuzzerReleaseAcceptanceCorpus,
		older: GraphFuzzerRelease,
		current: GraphFuzzerRelease,
		filesToDelete: inout [URL],
	) async throws -> Bool {
		switch corpus {
		case .base, .baseLarge:
			break
		case .seam, .publicMock, .loopMatrix, .crossModuleFilled, .crossModuleFills, .crossModuleConnect, .crossModuleAbove, .crossModuleOpenApp, .crossModuleTypes, .crossModuleManual, .crossModuleClosures, .crossModuleReentry, .crossModuleReceived, .crossModuleFormMock, .crossModuleLandings, .crossModuleFormerTests:
			// The value oracle’s mirrors read graphs of one module.
			return false
		}
		let completed = GraphFuzzerReleaseRule.fixture(completing: fixture)
		guard case let .compiled(completedFiles, _, _) = try await run(current, over: completed, filesToDelete: &filesToDelete).outcome else { return false }
		let plan = GraphFuzzerValueOraclePlan(fixture: completed, generatedFiles: completedFiles, storingFixture: completed)
		guard plan.modelFailures.isEmpty else { return false }
		let mockFiles = graph.feature.modules.map(\.generatedFiles).reduce(into: [:]) { $0.merge($1) { first, _ in first } }
		var pairedProbes = [DifferentialValueProbe]()
		for probe in probes {
			guard let mockedType = GraphFuzzerReleaseRule.mockedType(ofProbe: probe.name),
			      let mockFile = mockFiles[mockedType + "+SafeDIMock.swift"],
			      let pairedProbe = plan.finishedAppProbe(for: probe, ofMockedType: mockedType, mockFile: mockFile)
			else { return false }
			pairedProbes.append(pairedProbe)
		}
		let app = plan.valueOracleFixture(storingEveryParameter: false)
		for release in [current, older] {
			guard case let .compiled(appFiles, _, compilation) = try await run(release, over: app, filesToDelete: &filesToDelete).outcome, compilation.exitCode == 0 else { return false }
			let finishedApp = DifferentialValueGraph(
				name: "\(graph.name), mocks beside the finished app",
				feature: graph.feature,
				knownRight: DifferentialValuePath(modules: DifferentialValuePath(fixture: app, generatedFiles: appFiles).modules, runtimeSource: release.runtimeSource),
				probes: pairedProbes,
				samples: plan.forwardedPropertiesSamples,
				creationOrderScope: plan.creationOrderScope,
				keepsDescriptions: false,
			)
			guard case let .success(comparison) = try await DifferentialValueOracle.compare(graphs: [finishedApp], limits: finishedAppLimits, memo: nil, filesToDelete: &filesToDelete)?.first?.result,
			      comparison.differencesBeyondLaterLazyInstances.isEmpty,
			      comparison.unopenedBuilderTypes.isEmpty
			else { return false }
		}
		return true
	}

	/// The verdict on a graph every difference of which `rules` explain: B, with a note of each rule.
	static func verdict(_ verdict: GraphFuzzerReleaseVerdict, explainedBy rules: Set<GraphFuzzerReleaseRule>) -> GraphFuzzerReleaseVerdict {
		var verdict = verdict
		verdict.verdictClass = .valuesAgree
		verdict.details = ""
		verdict.annotations += rules.sorted().map { rule in
			switch rule {
			case .mockMatchesFinishedApp:
				.mockMatchesFinishedApp
			}
		}
		return verdict
	}

	// MARK: Running a release

	/// Runs a release's built `SafeDITool` over `fixture` as that release's SwiftPM plugin runs it: `scan` over a CSV of
	/// the fixture's files, every file mock-scoped, then `generate` with the manifest `scan` wrote, which writes one
	/// file per root and per mock into the output directory.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func executableToolOutcome(of fixture: GraphFuzzerFixture, toolURL: URL, filesToDelete: inout [URL]) async throws -> GraphFuzzerToolOutcome {
		guard FileManager.default.isExecutableFile(atPath: toolURL.path) else {
			throw GraphFuzzerInfrastructureError(description: "No SafeDITool executable at \(toolURL.path).")
		}
		let directory = TestTemporaryDirectory.uniquePath(prefix: "safedi-release-acceptance-tool-")
		filesToDelete.append(directory)
		let fixtureDirectory = directory.appendingPathComponent(GraphFuzzerReleaseCompilation.fixtureDirectoryName)
		let outputDirectory = directory.appendingPathComponent("Output")
		try FileManager.default.createDirectory(at: fixtureDirectory, withIntermediateDirectories: true)
		try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
		var paths = [String]()
		for (fileName, content) in zip(fixture.fileNames, fixture.swiftFileContent) {
			let file = fixtureDirectory.appendingPathComponent(fileName)
			try content.write(to: file, atomically: true, encoding: .utf8)
			paths.append(file.path)
		}
		let inputsFile = directory.appendingPathComponent("inputs.csv")
		try paths.joined(separator: ",").write(to: inputsFile, atomically: true, encoding: .utf8)
		let manifestFile = directory.appendingPathComponent("manifest.json")
		let scan = try await runProcess(toolURL, arguments: [
			"scan",
			"--input-sources-file", inputsFile.path,
			"--project-root", directory.path,
			"--output-directory", outputDirectory.path,
			"--manifest-file", manifestFile.path,
			"--mock-scoped-files",
		] + paths)
		let normalize = GraphFuzzerOracle.normalizer(fixtureDirectory: fixtureDirectory.path)
		guard scan.exitCode == 0 else {
			return try rejection(by: scan, normalize: normalize)
		}
		let generate = try await runProcess(toolURL, arguments: ["generate", inputsFile.path, "--swift-manifest", manifestFile.path])
		guard generate.exitCode == 0 else {
			return try rejection(by: generate, normalize: normalize)
		}
		var generatedFiles = [String: String]()
		for fileName in try FileManager.default.contentsOfDirectory(atPath: outputDirectory.path).sorted() where fileName.hasSuffix(".swift") {
			generatedFiles[fileName] = try normalize(String(contentsOf: outputDirectory.appendingPathComponent(fileName), encoding: .utf8))
		}
		let warnings = (scan.stderr + generate.stderr).split(separator: "\n").filter { $0.contains("warning:") }.map { normalize(String($0)) }
		// The callers this tree's run adds (`GraphFuzzerOracle.toolRun(of:)`), so that both releases' code is compiled with
		// the same hand-written calls of what it generated.
		return .accepted(generatedFiles: GraphFuzzerOracle.addingSeamCallers(to: generatedFiles, seamTypeAccess: fixture.seamTypeAccess), warnings: warnings)
	}

	/// Runs a release's built `SafeDITool` over `fixture`, a graph split across modules, as Bazel runs it and as this
	/// tree's run does (`GraphFuzzerOracle.toolRun(of:)`, `.moduleInfo`): one `generate` per module, in dependency order,
	/// over a CSV of the module's files, naming its module and, unless the module has none, its package, writing one
	/// combined output and the module's `.safedi`, and reading the `.safedi` of each module the module lists
	/// (`GraphFuzzerFixture.dependencyLists(modules:integration:listsTransitiveDependencies:)`). Each combined output is
	/// decomposed into the files one module writes, keyed by the module's name and the file's (`FuzzFeature/Type+SafeDI.swift`),
	/// and given the callers this tree's run adds. The first module whose `generate` fails rejects the graph.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func executableSplitToolOutcome(of fixture: GraphFuzzerFixture, modules: [GraphFuzzerModule], toolURL: URL, filesToDelete: inout [URL]) async throws -> GraphFuzzerToolOutcome {
		guard FileManager.default.isExecutableFile(atPath: toolURL.path) else {
			throw GraphFuzzerInfrastructureError(description: "No SafeDITool executable at \(toolURL.path).")
		}
		let directory = TestTemporaryDirectory.uniquePath(prefix: "safedi-release-acceptance-tool-")
		filesToDelete.append(directory)
		let moduleInfoDirectory = directory.appendingPathComponent("ModuleInfo")
		let inputsDirectory = directory.appendingPathComponent("Inputs")
		let outputDirectory = directory.appendingPathComponent("Output")
		for subdirectory in [moduleInfoDirectory, inputsDirectory, outputDirectory] {
			try FileManager.default.createDirectory(at: subdirectory, withIntermediateDirectories: true)
		}
		let normalize = GraphFuzzerOracle.normalizer(fixtureDirectory: directory.path)
		let presentModules = Set(modules)
		let dependencyLists = fixture.dependencyLists(modules: modules, integration: .moduleInfo, listsTransitiveDependencies: false)
		let fileNames = fixture.fileNames
		var generatedFiles = [String: String]()
		var warnings = [String]()
		for module in GraphFuzzerModule.allCases where presentModules.contains(module) {
			// Laid out as the multi-module harness lays a module out, so that the paths the generated code cites are spelled
			// alike under both releases.
			let sourceDirectory = directory.appendingPathComponent(module.packageName).appendingPathComponent("Sources").appendingPathComponent(module.name)
			var paths = [String]()
			for index in modules.indices where modules[index] == module {
				let file = sourceDirectory.appendingPathComponent(fileNames[index])
				try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
				try fixture.swiftFileContent[index].write(to: file, atomically: true, encoding: .utf8)
				paths.append(file.path)
			}
			let inputsFile = inputsDirectory.appendingPathComponent("\(module.name).csv")
			try paths.joined(separator: ",").write(to: inputsFile, atomically: true, encoding: .utf8)
			let combinedOutput = outputDirectory.appendingPathComponent("\(module.name).swift")
			var arguments = [
				"generate", inputsFile.path,
				"--combined-output", combinedOutput.path,
				"--compiler-receives-input-paths-unchanged",
				"--module-info-output", moduleInfoDirectory.appendingPathComponent("\(module.name).safedi").path,
				"--module-name", module.name,
			]
			if !fixture.modulesOmittingPackageName.contains(module) {
				arguments += ["--package-name", module.packageName]
			}
			let conditions = GraphFuzzerModule.activeCompilationConditions(declaredIn: modules.indices.lazy.filter { modules[$0] == module }.map { fixture.swiftFileContent[$0] })
			if !conditions.isEmpty {
				arguments += ["--active-compilation-conditions"] + conditions
			}
			let dependencies = dependencyLists[module] ?? []
			if !dependencies.isEmpty {
				let dependenciesFile = moduleInfoDirectory.appendingPathComponent("\(module.name)-dependencies.csv")
				try dependencies
					.map { moduleInfoDirectory.appendingPathComponent("\($0.name).safedi").path }
					.joined(separator: ",")
					.write(to: dependenciesFile, atomically: true, encoding: .utf8)
				arguments += ["--dependent-module-info-file-path", dependenciesFile.path]
			}
			let generate = try await runProcess(toolURL, arguments: arguments)
			guard generate.exitCode == 0 else {
				return try rejection(by: generate, normalize: normalize)
			}
			for (fileName, contents) in GraphFuzzerOracle.decomposingCombinedOutput(normalize(try String(contentsOf: combinedOutput, encoding: .utf8))) {
				generatedFiles["\(module.name)/\(fileName)"] = contents
			}
			warnings += generate.stderr.split(separator: "\n").filter { $0.contains("warning:") }.map { normalize(String($0)) }
		}
		return .accepted(
			generatedFiles: GraphFuzzerOracle.addingOverrideClosureCallers(
				to: GraphFuzzerOracle.addingPublicMockCallers(
					to: GraphFuzzerOracle.addingSeamCallers(to: generatedFiles, seamTypeAccess: fixture.seamTypeAccess, modules: presentModules),
					of: fixture,
				),
				of: fixture,
			),
			warnings: warnings,
		)
	}

	/// The outcome of a graph on which the tool's process, `result`, failed: what it reported, or a thrown trap where a
	/// signal ended it, which is no answer about the graph.
	private static func rejection(by result: SwiftCompileResult, normalize: (String) -> String) throws -> GraphFuzzerToolOutcome {
		if let signal = result.terminatingSignal {
			throw GraphFuzzerToolTrap(signal: signal)
		} else {
			.rejected(diagnostics: normalize(result.stderr))
		}
	}

	/// Compiles `fixture` and `generatedFiles` against `runtimeSource`'s runtime and macros, the runtime the value
	/// comparator compiles, so that a release's code compiles against that release's `SafeDI`: each module of the graph
	/// as the value comparator compiles it (`DifferentialValuePath(fixture:generatedFiles:)`: its package, or none, its
	/// conditions, and the modules beneath it), in dependency order, into an object file, until one does not compile. A
	/// graph in one module is one module, in the seam module's package.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func compile(
		_ fixture: GraphFuzzerFixture,
		generatedFiles: [String: String],
		runtimeSource: DifferentialValueRuntimeSource?,
		filesToDelete: inout [URL],
	) async throws -> GraphFuzzerReleaseCompilation {
		let artifacts = try await DifferentialValueOracle.runtimeArtifacts(for: runtimeSource)
		let directory = TestTemporaryDirectory.uniquePath(prefix: "safedi-release-acceptance-compile-")
		filesToDelete.append(directory)
		// A generated file's `#sourceLocation` names the fixture file it was generated from, which the tool's run spelled
		// `<fixture-directory>/…`: spelled under a directory of its own, so that what the compiler reports there is told
		// apart as generated code, and under the fixture file's own name, which no compiled file has.
		let sourceLocationDirectory = directory.appendingPathComponent(GraphFuzzerReleaseCompilation.sourceLocationDirectoryName).path
		let path = DifferentialValuePath(fixture: fixture, generatedFiles: generatedFiles)
		var moduleDirectoriesByName = [String: URL]()
		var stderr = ""
		for module in path.modules {
			let moduleDirectory = directory.appendingPathComponent(module.name)
			var sources = [URL]()
			for (subdirectory, files) in [
				(GraphFuzzerReleaseCompilation.fixtureDirectoryName, module.fixtureFiles.sorted { $0.key < $1.key }.map { (GraphFuzzerReleaseCompilation.fixtureFileNamePrefix + $0.key, $0.value) }),
				(GraphFuzzerReleaseCompilation.generatedDirectoryName, module.generatedFiles.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }),
			] {
				let subdirectoryURL = moduleDirectory.appendingPathComponent(subdirectory)
				try FileManager.default.createDirectory(at: subdirectoryURL, withIntermediateDirectories: true)
				for (fileName, content) in files {
					let file = subdirectoryURL.appendingPathComponent(fileName.replacingOccurrences(of: "/", with: "_"))
					let resolvedContent = content.replacingOccurrences(of: "<fixture-directory>", with: sourceLocationDirectory)
					try ("import SafeDI\n" + resolvedContent).write(to: file, atomically: true, encoding: .utf8)
					sources.append(file)
				}
			}
			let result = try await compileSwift(
				sources: sources,
				outputDirectory: moduleDirectory,
				artifacts: artifacts,
				activeCompilationConditions: module.activeCompilationConditions + [module.mockConditionalCompilation].compactMap(\.self),
				moduleName: module.name,
				packageName: module.packageName,
				emitsModule: true,
				moduleSearchPaths: path.moduleNames(dependedOnBy: module).compactMap { moduleDirectoriesByName[$0] },
				parsesAsLibrary: true,
			)
			stderr += result.stderr
			// A module that does not compile leaves the modules above it nothing to import.
			guard result.exitCode == 0 else {
				return GraphFuzzerReleaseCompilation(exitCode: result.exitCode, stderr: stderr)
			}
			moduleDirectoriesByName[module.name] = moduleDirectory
		}
		return GraphFuzzerReleaseCompilation(exitCode: 0, stderr: stderr)
	}

	// MARK: Diagnostics

	/// `lines` without each line that is in `others`, counting repeats: the messages one compile reports more often.
	private static func messages(_ lines: [String], notIn others: [String]) -> [String] {
		var remaining = [String: Int]()
		for other in others {
			remaining[other, default: 0] += 1
		}
		return lines.filter { line in
			guard let count = remaining[line], count > 0 else { return true }
			remaining[line] = count - 1
			return false
		}
	}

	/// A tool warning's message: without the location before `warning: ` where a release's executable printed it, and
	/// the `message` of the `SourceDiagnostic` this tree's run describes (`SourceDiagnostic(severity: …, message: "…",
	/// fixIts: […])`), unescaped, so that a warning both releases report is one message.
	static func warningMessage(of warning: String) -> String {
		let messageMarker = "message: \""
		let fixItsMarker = "\", fixIts: "
		if warning.hasPrefix("SourceDiagnostic("), let messageStart = warning.range(of: messageMarker), let messageEnd = warning.range(of: fixItsMarker, options: .backwards), messageStart.upperBound <= messageEnd.lowerBound {
			return String(warning[messageStart.upperBound..<messageEnd.lowerBound])
				.replacingOccurrences(of: "\\\"", with: "\"")
				.replacingOccurrences(of: "\\\\", with: "\\")
		} else {
			return warning.range(of: "warning: ").map { String(warning[$0.upperBound...]) } ?? warning
		}
	}

	private static func quoted(errorLinesOf diagnostics: String) -> String {
		let errorLines = diagnostics.split(separator: "\n").filter { $0.contains("error") }.map(String.init)
		return quoted(errorLines.isEmpty ? diagnostics.split(separator: "\n").map(String.init) : errorLines)
	}

	private static func quoted(_ lines: [String]) -> String {
		lines.prefix(quotedLineCount).joined(separator: "\n")
	}
}
