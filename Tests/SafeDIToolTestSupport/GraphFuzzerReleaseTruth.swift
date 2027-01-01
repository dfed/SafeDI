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

/// What an app that can hold a graph says of the graph’s differences from the older release.
///
/// The truth is the same app in one module, or, for a generated mock, the finished app that the mock stands for, where both
/// releases build it alike: an app that they build differently in one module says nothing. This tree is right where it builds
/// that app’s values at every place and calls the builder that a caller supplied for the very place. The order in which
/// objects are created, and how many, are the older release’s, or else exactly one module’s. What a caller can pass, and what
/// is kept alive, are the older release’s, whatever one module does.
enum GraphFuzzerReleaseTruth: Equatable {
	/// This tree builds every value of the app.
	/// - Parameters:
	///   - onlyThisTree: Whether the older release doesn’t, or calls a builder supplied for another place.
	///   - onlyAsInOneModule: Whether this tree creates objects in another order than the older release, or more or fewer of
	///     them, and exactly as one module does.
	case right(onlyThisTree: Bool, onlyAsInOneModule: Bool)
	/// This tree builds another value than the app’s, or calls a builder supplied for another place.
	case thisTreeIsWrong(String)
	/// The values are right, and something else changes that a person can notice.
	case somethingElseChanges(String)
	/// No app, or none that both releases build alike in one module, stands for the graph, or a part of it wasn’t read.
	case unclear(String)

	/// What this says together with `other`, of another part of the graph: the first that isn’t right, if one isn’t.
	func and(_ other: Self) -> Self {
		switch (self, other) {
		case (.thisTreeIsWrong, _), (.somethingElseChanges, _), (.unclear, _):
			self
		case (_, .thisTreeIsWrong), (_, .somethingElseChanges), (_, .unclear):
			other
		case let (.right(onlyThisTree, onlyAsInOneModule), .right(otherOnlyThisTree, otherOnlyAsInOneModule)):
			.right(onlyThisTree: onlyThisTree || otherOnlyThisTree, onlyAsInOneModule: onlyAsInOneModule || otherOnlyAsInOneModule)
		}
	}

	/// Whether the graph’s differences are no break.
	var isRight: Bool {
		switch self {
		case .right:
			true
		case .thisTreeIsWrong, .somethingElseChanges, .unclear:
			false
		}
	}

	/// How a report names it.
	var name: String {
		switch self {
		case let .right(onlyThisTree, onlyAsInOneModule):
			(onlyThisTree ? "only-this-tree-is-right" : "both-are-right") + (onlyAsInOneModule ? " passes-only-because-one-module-does-the-same" : "")
		case let .thisTreeIsWrong(reason):
			"this-tree-is-wrong: \(reason)"
		case let .somethingElseChanges(reason):
			"something-else-changes: \(reason)"
		case let .unclear(reason):
			"unclear: \(reason)"
		}
	}
}

@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
extension GraphFuzzerReleaseAcceptance {
	/// What the truth says of every difference of `fixture`, a graph that both releases build and that differs in values
	/// alone, with its properties in the order they’re declared in and in the reverse one.
	static func truth(
		of fixture: GraphFuzzerFixture,
		corpus: GraphFuzzerReleaseAcceptanceCorpus,
		older: GraphFuzzerRelease,
		current: GraphFuzzerRelease,
		filesToDelete: inout [URL],
	) async throws -> GraphFuzzerReleaseTruth {
		var judge = TruthJudge(corpus: corpus, older: older, current: current, callsToldApart: corpus.callsToldApartBySeedOfHubs[fixture.seed] ?? corpus.isolatedTraversalContextLength(ofGraphWithSameGeneratedCode: false))
		defer { filesToDelete += judge.filesToDelete }
		let truth = try await judge.truth(ofOneOrder: fixture)
		let reversed = GraphFuzzerReleaseRule.fixture(reversingPropertiesOf: fixture)
		guard truth.isRight, reversed != fixture else { return truth }
		return try await truth.and(judge.truth(ofOneOrder: reversed))
	}

	/// Runs the apps of a graph through both releases.
	private struct TruthJudge {
		let corpus: GraphFuzzerReleaseAcceptanceCorpus
		let older: GraphFuzzerRelease
		let current: GraphFuzzerRelease
		/// How many calls above a wrapper tell its meetings apart, as where the graph itself is compared on its own.
		let callsToldApart: Int?
		var filesToDelete = [URL]()
		/// What the last refusal of a release’s tool said.
		var lastRefusal = ""
		/// Why the last comparison that couldn’t be made couldn’t.
		var lastComparisonError = ""

		/// A difference that stands for an app: its root’s own build, a generated mock’s, or one of a library type that an app
		/// around it opens.
		enum Entry: Hashable {
			case root(typeName: String)
			case mock(typeName: String)
			case libraryType(typeName: String, isMock: Bool)
		}

		mutating func truth(ofOneOrder fixture: GraphFuzzerFixture) async throws -> GraphFuzzerReleaseTruth {
			let (classification, graph) = try await GraphFuzzerReleaseAcceptance.classification(of: fixture, corpus: corpus, older: older, current: current, filesToDelete: &filesToDelete)
			switch classification {
			case let .decided(verdict):
				return verdict.verdictClass == .currentDrawsNewGeneratedWarning ? .somethingElseChanges("the generated code draws a new warning") : .unclear("a release doesn’t build the graph")
			case let .comparesValues(verdict, _):
				guard verdict.verdictClass == .valuesAgree, verdict.lostParameters.isEmpty else { return .somethingElseChanges("the generated code draws a new warning or takes less of a caller") }
			}
			guard let graph else { return .unclear("the graph has no values to compare") }
			guard let files = try await generatedFiles(of: fixture, by: current), let olderFiles = try await generatedFiles(of: fixture, by: older) else { return .unclear("a release doesn’t build the graph") }
			if let addition = GraphFuzzerOfferedParameters(generatedFiles: files).additions(since: GraphFuzzerOfferedParameters(generatedFiles: olderFiles)).first {
				return .somethingElseChanges("the older release’s \(addition)")
			}
			guard let comparison = try await comparison(of: DifferentialValueGraph(name: graph.name, feature: graph.feature, knownRight: graph.knownRight, probes: graph.probes, samples: graph.samples)) else {
				return .unclear("the graph can’t be compared: \(lastComparisonError)")
			}
			if let partNotRead = Self.partNotRead(in: comparison) {
				return .unclear("the graph isn’t read in full: \(partNotRead)")
			}
			let differences = comparison.differencesBeyondLaterLazyInstances
			var truth = GraphFuzzerReleaseTruth.right(onlyThisTree: false, onlyAsInOneModule: false)
			let labelsOfReceivedBuilders = GraphFuzzerCalledBuilder.labelsOfReceivedBuilders(in: fixture)
			var descriptions = [String: GraphFuzzerCalledBuilder.Description]()
			var differencesAnAppHasToShow = [Entry: [DifferentialValueDifference]]()
			for difference in differences {
				let entry = Self.entry(ofProbe: difference.probe, in: fixture)
				differencesAnAppHasToShow[entry, default: []] += []
				guard let supplied = GraphFuzzerCalledBuilder.Supplied(line: difference.feature),
				      let olderSupplied = GraphFuzzerCalledBuilder.Supplied(line: difference.knownRight),
				      supplied != olderSupplied
				else {
					// What the older release hands no builder of a place shows in what the types in the app’s places hold.
					if difference.knownRight != "(absent)" || !difference.path.contains("handed") {
						differencesAnAppHasToShow[entry, default: []].append(difference)
					}
					continue
				}
				let description = descriptions[difference.probe] ?? GraphFuzzerCalledBuilder.Description(ofProbe: difference.probe, in: comparison.featureDescription)
				descriptions[difference.probe] = description
				let place = "`\(difference.probe)` at \(difference.path.joined(separator: " > ")), where this tree’s is `\(difference.feature)` and the older release’s `\(difference.knownRight)`"
				guard let standing = GraphFuzzerCalledBuilder.standing(of: difference, in: description, labelsOfReceivedBuilders: labelsOfReceivedBuilders) else { return .unclear("no way leads to the place of \(place)") }
				guard let isRight = GraphFuzzerCalledBuilder.isOnlyRightInThisTree(difference, standing: standing)
				else { return .unclear("neither builder that the releases call is known to be supplied for the place, reached by \(standing.levels.joined(separator: " > ")), of \(place)") }
				guard isRight else { return .thisTreeIsWrong("it calls a builder supplied for another place than that of \(place)") }
				truth = .right(onlyThisTree: true, onlyAsInOneModule: false)
			}
			for (entry, differences) in differencesAnAppHasToShow.sorted(by: { "\($0.key)" < "\($1.key)" }) {
				truth = try await truth.and(self.truth(of: entry, showing: differences, in: fixture))
				guard truth.isRight else { return truth }
			}
			return truth
		}

		private static func entry(ofProbe probe: String, in fixture: GraphFuzzerFixture) -> Entry {
			let typeName = String(probe.prefix { $0 != "(" && $0 != "." })
			let isMock = probe.hasPrefix("\(typeName).mock(") || probe.hasPrefix("\(typeName).__safeDI_mock(")
			if fixture.seamTypeNames.contains(typeName) || (fixture.modules != nil && isMock) {
				return .libraryType(typeName: typeName, isMock: isMock)
			} else {
				return isMock ? .mock(typeName: typeName) : .root(typeName: typeName)
			}
		}

		/// What the app of `entry` says, which has to show each of `differences`, those that aren’t about a supplied builder.
		private mutating func truth(of entry: Entry, showing differences: [DifferentialValueDifference], in fixture: GraphFuzzerFixture) async throws -> GraphFuzzerReleaseTruth {
			switch entry {
			case let .root(typeName):
				guard fixture.modules != nil else { return .unclear("`\(typeName)` stands in one module already, which the releases build differently") }
				return try await truth(ofApp: fixture, root: typeName, isMock: false, showing: differences)
			case let .mock(typeName):
				return try await truth(ofMockOf: typeName, showing: differences, in: fixture)
			case let .libraryType(typeName, isMock):
				let library = GraphFuzzerFinishedApp.library(holding: typeName, of: fixture)
				guard let app = try await finishedApp(around: typeName, of: library, makesOptionalValues: false, generatesMock: isMock),
				      let appWithOptionalValues = try await finishedApp(around: typeName, of: library, makesOptionalValues: true, generatesMock: isMock)
				else { return .unclear("no finished app around `\(typeName)` builds: \(lastRefusal)") }
				guard app.fixture != appWithOptionalValues.fixture else {
					return try await truth(ofApp: app.fixture, root: app.rootTypeName, isMock: isMock, showing: differences)
				}
				let truth = try await truth(ofApp: app.fixture, root: app.rootTypeName, isMock: isMock, showing: [])
				guard truth.isRight else { return truth }
				return try await truth.and(self.truth(ofApp: appWithOptionalValues.fixture, root: appWithOptionalValues.rootTypeName, isMock: isMock, showing: differences))
			}
		}

		/// What `app`, whose root is `root`, says: its production build, or its mock where `isMock`, beside its production build
		/// in one module.
		private mutating func truth(ofApp app: GraphFuzzerFixture, root: String, isMock: Bool, showing differences: [DifferentialValueDifference]) async throws -> GraphFuzzerReleaseTruth {
			let inOneModule = app.inOneModule
			guard let files = try await generatedFiles(of: app, by: current) else { return .thisTreeIsWrong("it doesn’t build the app of `\(root)`") }
			guard let filesInOneModule = try await generatedFiles(of: inOneModule, by: current),
			      let olderFilesInOneModule = try await generatedFiles(of: inOneModule, by: older)
			else { return .unclear("a release doesn’t build the app of `\(root)` in one module") }
			let olderFiles = try await generatedFiles(of: app, by: older)
			return try await truth(
				ofApp: "the app of `\(root)`",
				expression: isMock ? "\(root).mock()" : "\(root)()",
				truthExpression: "\(root)()",
				app: path(of: app, files, in: current),
				olderApp: olderFiles.map { path(of: app, $0, in: older) },
				truth: path(of: inOneModule, filesInOneModule, in: current),
				olderTruth: path(of: inOneModule, olderFilesInOneModule, in: older),
				samples: corpus.forwardedPropertiesSamples(of: app),
				showing: differences,
			)
		}

		/// What the finished app that the fuzzer writes for a mock of `typeName` says (`GraphFuzzerValueOraclePlan`).
		private mutating func truth(ofMockOf typeName: String, showing differences: [DifferentialValueDifference], in fixture: GraphFuzzerFixture) async throws -> GraphFuzzerReleaseTruth {
			guard let files = try await generatedFiles(of: fixture, by: current) else { return .thisTreeIsWrong("it doesn’t build the graph") }
			let plan = GraphFuzzerValueOraclePlan(fixture: fixture, generatedFiles: files, storingFixture: fixture)
			guard plan.modelFailures.isEmpty else { return .unclear("the fuzzer can’t write the finished app of a mock: \(plan.modelFailures[0])") }
			let pairs = plan.probePairs.filter { $0.name.hasPrefix("\(typeName).mock(") }
			guard !pairs.isEmpty else {
				// The fuzzer writes one only for a mock whose type is a root of its own.
				return try await self.truth(of: .libraryType(typeName: typeName, isMock: true), showing: differences, in: fixture)
			}
			let fixtureWithApps = plan.valueOracleFixture(storingEveryParameter: true)
			guard let filesWithApps = try await generatedFiles(of: fixtureWithApps, by: current),
			      let olderFilesWithApps = try await generatedFiles(of: fixtureWithApps, by: older)
			else { return .unclear("a release doesn’t build the finished app of `\(typeName).mock()`") }
			var truth = GraphFuzzerReleaseTruth.right(onlyThisTree: false, onlyAsInOneModule: false)
			for pair in pairs {
				truth = try await truth.and(self.truth(
					ofApp: "the finished app of `\(pair.name)`",
					expression: pair.featureExpression,
					truthExpression: pair.knownRightExpression,
					app: path(of: fixtureWithApps, filesWithApps, in: current),
					olderApp: path(of: fixtureWithApps, olderFilesWithApps, in: older),
					truth: path(of: fixtureWithApps, filesWithApps, in: current),
					olderTruth: path(of: fixtureWithApps, olderFilesWithApps, in: older),
					samples: plan.forwardedPropertiesSamples,
					showing: differences,
				))
			}
			return truth
		}

		/// What an app says: both releases have to build `truth` alike, this tree’s `app` has to hold its values, each object
		/// made as often, and `differences` have to show between the two releases’ apps, where this tree keeps nothing more
		/// alive. `olderApp` is `nil` where the older release refuses the app.
		private mutating func truth(
			ofApp name: String,
			expression: String,
			truthExpression: String,
			app: DifferentialValuePath,
			olderApp: DifferentialValuePath?,
			truth: DifferentialValuePath,
			olderTruth: DifferentialValuePath,
			samples: [DifferentialValueSample],
			showing differences: [DifferentialValueDifference],
		) async throws -> GraphFuzzerReleaseTruth {
			func graph(_ path: DifferentialValuePath, with otherPath: DifferentialValuePath, expression: String, otherExpression: String, judgesRetention: Bool = false) -> DifferentialValueGraph {
				DifferentialValueGraph(name: name, feature: path, knownRight: otherPath, probes: [DifferentialValueProbe(name: truthExpression, expression: expression, knownRightExpression: otherExpression)], samples: samples, judgesRetention: judgesRetention)
			}
			guard let comparisonWithTruth = try await comparison(of: graph(app, with: truth, expression: expression, otherExpression: truthExpression), countingInstancesNotMet: true) else {
				return .unclear("\(name) can’t be compared with the truth: \(lastComparisonError)")
			}
			if let partNotRead = Self.partNotRead(in: comparisonWithTruth) {
				return .unclear("\(name) isn’t read in full: \(partNotRead)")
			}
			if let difference = comparisonWithTruth.differencesBeyondLaterLazyInstances.first(where: { !Self.isOfOrderOrNumber($0) }) {
				return .thisTreeIsWrong("\(name) holds another value than the truth: \(difference)")
			}
			let isBuiltAsInOneModule = comparisonWithTruth.differencesBeyondLaterLazyInstances.isEmpty
			guard let comparisonOfTruths = try await comparison(of: graph(truth, with: olderTruth, expression: truthExpression, otherExpression: truthExpression), countingInstancesNotMet: true) else {
				return .unclear("the releases’ truth of \(name) can’t be compared: \(lastComparisonError)")
			}
			guard comparisonOfTruths.differencesBeyondLaterLazyInstances.isEmpty else { return .unclear("the releases disagree on the truth of \(name)") }
			guard let olderApp else {
				return isBuiltAsInOneModule ? .right(onlyThisTree: true, onlyAsInOneModule: false) : .somethingElseChanges("\(name), which the older release refuses, creates its objects in another order, or more or fewer of them, than one module")
			}
			guard let comparisonOfReleases = try await comparison(of: graph(app, with: olderApp, expression: expression, otherExpression: expression, judgesRetention: true), countingInstancesNotMet: true) else {
				return .unclear("\(name) can’t be compared with the older release’s: \(lastComparisonError)")
			}
			if let keptAlive = comparisonOfReleases.retentionDifferences.first {
				return .somethingElseChanges("\(name) keeps more alive: \(keptAlive)")
			}
			let shownDifferences = comparisonOfReleases.differencesBeyondLaterLazyInstances
			let isBuiltOtherwise = shownDifferences.contains(where: Self.isOfOrderOrNumber)
			guard !isBuiltOtherwise || isBuiltAsInOneModule else {
				return .somethingElseChanges("\(name) creates its objects in another order, or more or fewer of them, than the older release and than one module")
			}
			if let hiddenDifference = differences.first(where: { difference in !shownDifferences.contains { $0.path.last == difference.path.last } }) {
				return .unclear("\(name) doesn’t show the difference at \(hiddenDifference)")
			}
			return .right(onlyThisTree: !shownDifferences.allSatisfy(Self.isOfOrderOrNumber), onlyAsInOneModule: isBuiltOtherwise)
		}

		/// The app around `typeName` with types in the open places that would like every value this tree can hand them in an app
		/// of several modules and in one module alike.
		private mutating func finishedApp(around typeName: String, of library: GraphFuzzerFixture, makesOptionalValues: Bool, generatesMock: Bool) async throws -> GraphFuzzerFinishedApp? {
			func app(_ values: [GraphFuzzerFinishedApp.WantedValue]) -> GraphFuzzerFinishedApp? {
				GraphFuzzerFinishedApp(around: typeName, of: library, wantedValues: values, makesOptionalValues: makesOptionalValues, generatesMock: generatesMock)
			}
			let values = GraphFuzzerFinishedApp.wantedValues(of: library)
			if let everyValue = app(values), try await builds(everyValue) {
				return everyValue
			}
			var possibleValues = [GraphFuzzerFinishedApp.WantedValue]()
			for value in values {
				guard let appWithValue = app(possibleValues + [value]) else { return nil }
				if try await builds(appWithValue) {
					possibleValues.append(value)
				}
			}
			guard let appOfPossibleValues = app(possibleValues), try await builds(appOfPossibleValues) else { return nil }
			return appOfPossibleValues
		}

		/// Whether this tree’s tool accepts `app`, in its modules and in one.
		private mutating func builds(_ app: GraphFuzzerFinishedApp) async throws -> Bool {
			for fixture in [app.fixture, app.fixture.inOneModule] {
				guard try await generatedFiles(of: fixture, by: current) != nil else { return false }
			}
			return true
		}

		/// What `release` generates for `fixture`, or `nil` where it refuses it. The comparison compiles it.
		private mutating func generatedFiles(of fixture: GraphFuzzerFixture, by release: GraphFuzzerRelease) async throws -> [String: String]? {
			switch try await GraphFuzzerReleaseAcceptance.toolOutcome(of: fixture, by: release, filesToDelete: &filesToDelete) {
			case let .accepted(generatedFiles, _):
				return generatedFiles
			case let .rejected(diagnostics):
				lastRefusal = diagnostics
				return nil
			}
		}

		private func path(of fixture: GraphFuzzerFixture, _ generatedFiles: [String: String], in release: GraphFuzzerRelease) -> DifferentialValuePath {
			DifferentialValuePath(modules: DifferentialValuePath(fixture: fixture, generatedFiles: generatedFiles).modules, runtimeSource: release.runtimeSource)
		}

		private mutating func comparison(of graph: DifferentialValueGraph, countingInstancesNotMet: Bool = false) async throws -> DifferentialValueComparison? {
			let limits = DifferentialValueLimits(
				probeTimeLimitInSeconds: DifferentialValueLimits.isolatedFuzzerGraph.probeTimeLimitInSeconds,
				traversalsPerProbe: DifferentialValueLimits.isolatedFuzzerGraph.traversalsPerProbe,
				traversalContextLength: callsToldApart,
				countsInstancesNotMet: countingInstancesNotMet,
				handedArgumentTraversalsPerProbe: 100_000,
			)
			let result = try await DifferentialValueOracle.compare(graphs: [graph], limits: limits, filesToDelete: &filesToDelete)?.first?.result
			switch result {
			case let .success(comparison):
				return comparison
			case let .failure(error):
				lastComparisonError = "\(error)"
				return nil
			case nil:
				lastComparisonError = "nothing was compared"
				return nil
			}
		}

		/// Whether `difference` is of the order in which objects are created, or of how many a probe doesn’t meet.
		private static func isOfOrderOrNumber(_ difference: DifferentialValueDifference) -> Bool {
			[DifferentialValueDifference.creationOrderPath, DifferentialValueDifference.instancesNotMetPath].contains(difference.path)
		}

		/// What `comparison` left unread, or `nil` where it read everything.
		private static func partNotRead(in comparison: DifferentialValueComparison) -> String? {
			if let type = comparison.unopenedBuilderTypes.first {
				"nothing calls the builder `\(type)`"
			} else if comparison.spendsHandedArgumentTraversals {
				"what the builders were handed"
			} else {
				nil
			}
		}
	}
}
