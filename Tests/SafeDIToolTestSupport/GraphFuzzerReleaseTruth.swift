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
		let truth = try await judge.truth(ofOneOrder: fixture, hasToDiffer: true)
		let reversed = GraphFuzzerReleaseRule.fixture(reversingPropertiesOf: fixture)
		guard truth.isRight, reversed != fixture else { return truth }
		return try await truth.and(judge.truth(ofOneOrder: reversed, hasToDiffer: false))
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
		/// Whether the apps stand for a part of the graph that wasn’t read: what its builders were handed.
		var appsHoldWhatBuildersAreHanded = false
		/// Whether the last app that was asked about hid a value that differs.
		var hidesDifference = false
		/// The module of this tree’s app whose code the compiler refused when the last comparison couldn’t be made.
		var moduleThatDoesNotCompile: String?
		/// What the compiler says of the older release’s code, where the last comparison couldn’t be made for it.
		var refusalOfOlderCode: (module: String, output: String)?
		/// The start of the call that an app around the type that is judged has to make, where the app’s own generated code is what
		/// calls the function that differs.
		var callThatAppsHaveToMake: String?
		/// What each probe of the graph runs, by the probe’s name.
		var expressionsByProbe = [String: String]()

		/// A difference that stands for an app: its root’s own build, a generated mock’s, or one of a library type that an app
		/// around it opens.
		enum Entry: Hashable {
			case root(typeName: String)
			case mock(typeName: String)
			case libraryType(typeName: String, isMock: Bool)
		}

		/// A difference of the graph, or of an app, and the labels that lead to it.
		struct ShownDifference {
			init(_ difference: DifferentialValueDifference, in description: GraphFuzzerCalledBuilder.Description) {
				self.difference = difference
				// A type in an open place takes a second value of one label under a label of its own.
				levels = GraphFuzzerCalledBuilder.standing(of: difference, in: description)?.levels.map { $0.replacing(#/AsOtherType\d+$/#, with: "") }
			}

			let difference: DifferentialValueDifference
			/// The labels from the probe’s value, or `nil` where no way leads to the difference.
			let levels: [String]?

			/// Whether an app that differs here shows `other`, a difference of the graph whose type it holds. An app’s type holds
			/// what a builder is handed under the same label.
			func shows(_ other: Self) -> Bool {
				guard !TruthJudge.isOfOrderOrNumber(other.difference) else { return difference.path == other.difference.path }
				// An app where the other release hands the value on shows another fault.
				guard Self.isNothing(difference.feature) == Self.isNothing(other.difference.feature), Self.isNothing(difference.knownRight) == Self.isNothing(other.difference.knownRight), let levels, let otherLevels = other.levels, !otherLevels.isEmpty else { return false }
				return levels.suffix(otherLevels.count).elementsEqual(otherLevels)
			}

			/// Whether `line`, one release’s side of a difference, holds no value.
			private static func isNothing(_ line: String) -> Bool {
				line == DifferentialValueDifference.absent || line.hasSuffix(": nil")
			}
		}

		/// What the truth says of `fixture` in one order of its properties. Compared on its own, a graph can differ in less than
		/// in the batch that found its difference: one that `hasToDiffer` and doesn’t is unclear.
		mutating func truth(ofOneOrder fixture: GraphFuzzerFixture, hasToDiffer: Bool) async throws -> GraphFuzzerReleaseTruth {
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
			expressionsByProbe = Dictionary(graph.probes.map { ($0.name, $0.expression) }) { first, _ in first }
			// What a place’s builder is handed beyond what was read is held, in an app, by what fills the place.
			appsHoldWhatBuildersAreHanded = comparison.spendsHandedArgumentTraversals
			if let partNotRead = Self.partNotRead(in: comparison), !appsHoldWhatBuildersAreHanded || !comparison.unopenedBuilderTypes.isEmpty {
				return .unclear("the graph isn’t read in full: \(partNotRead)")
			}
			guard !hasToDiffer || !comparison.differences.isEmpty else { return .unclear("the graph doesn’t differ when it is compared on its own") }
			let differences = comparison.differencesBeyondLaterLazyInstances
			var truth = GraphFuzzerReleaseTruth.right(onlyThisTree: false, onlyAsInOneModule: false)
			let labelsOfReceivedBuilders = GraphFuzzerCalledBuilder.labelsOfReceivedBuilders(in: fixture)
			var descriptionsByProbe = [String: GraphFuzzerCalledBuilder.Descriptions]()
			var differencesAnAppHasToShow = [Entry: [ShownDifference]]()
			if appsHoldWhatBuildersAreHanded {
				for probe in graph.probes {
					differencesAnAppHasToShow[Self.entry(ofProbe: probe.name, in: fixture)] = []
				}
			}
			for difference in differences where !difference.repeatsFirstSight(amongst: differences) {
				let entry = Self.entry(ofProbe: difference.probe, in: fixture)
				differencesAnAppHasToShow[entry, default: []] += []
				let descriptions = descriptionsByProbe[difference.probe] ?? GraphFuzzerCalledBuilder.Descriptions(ofProbe: difference.probe, in: comparison)
				descriptionsByProbe[difference.probe] = descriptions
				let description = descriptions.description(naming: difference)
				let standing = GraphFuzzerCalledBuilder.standing(of: difference, in: description, labelsOfReceivedBuilders: labelsOfReceivedBuilders)
				let places = GraphFuzzerCalledBuilder.SuppliedPlaces(probeExpression: graph.probes.first { $0.name == difference.probe }?.expression ?? "", fixtureContents: fixture.swiftFileContent)
				if let standing, GraphFuzzerCalledBuilder.isOnlyCalledInThisTree(difference, standing: standing, places: places) {
					truth = .right(onlyThisTree: true, onlyAsInOneModule: false)
					continue
				}
				guard let supplied = GraphFuzzerCalledBuilder.Supplied(line: difference.feature),
				      let olderSupplied = GraphFuzzerCalledBuilder.Supplied(line: difference.knownRight),
				      supplied != olderSupplied
				else {
					differencesAnAppHasToShow[entry, default: []].append(ShownDifference(difference, in: description))
					continue
				}
				let place = "`\(difference.probe)` at \(difference.path.joined(separator: " > ")), where this tree’s is `\(difference.feature)` and the older release’s `\(difference.knownRight)`"
				guard let standing else { return .unclear("no way leads to the place of \(place)") }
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
		private mutating func truth(of entry: Entry, showing differences: [ShownDifference], in fixture: GraphFuzzerFixture) async throws -> GraphFuzzerReleaseTruth {
			callThatAppsHaveToMake = nil
			switch entry {
			case let .root(typeName):
				// A graph in one module whose types have trees of their own has a truth too: the same types without those trees.
				guard fixture.modules != nil || !fixture.seamTypeNames.isEmpty else { return .unclear("`\(typeName)` stands in one module already, which the releases build differently") }
				return try await truth(ofApp: fixture, inOneModule: fixture.inOneModule, root: typeName, isMock: false, showing: differences)
			case let .mock(typeName):
				return try await truth(ofMockOf: typeName, showing: differences, in: fixture)
			case let .libraryType(typeName, isMock):
				let library = GraphFuzzerFinishedApp.library(holding: typeName, of: fixture)
				// An app’s own generated code alone calls a function that takes a builder for each place. So the apps judge it.
				let function = isMock ? "\(typeName).__safeDI_mock(" : "\(typeName)("
				func isCalledByApps(_ probe: String) -> Bool {
					probe.hasPrefix(function) && probe.contains(": each place")
				}
				callThatAppsHaveToMake = differences.contains { isCalledByApps($0.difference.probe) } ? function : nil
				let truthOfApps = try await truth(ofAppsAround: typeName, of: library, isMock: isMock, showing: differences)
				guard truthOfApps.isRight || hidesDifference else { return truthOfApps }
				// An app calls no internal mock, and an initializer only with the values that the app makes. Its difference says
				// that the releases differ there, and nothing of what this tree’s own call holds.
				let calls = Set(differences.map(\.difference.probe)).filter { !isCalledByApps($0) }.sorted()
				guard let truthOfCalls = try await truth(ofCalls: calls, of: typeName, in: fixture, library: library) else {
					return .unclear("no app makes everything that a caller hands `\(typeName)`, so nothing says what it has to hold: \(calls.joined(separator: ", "))")
				}
				return truthOfApps.isRight ? truthOfApps.and(truthOfCalls) : calls.isEmpty ? truthOfApps : truthOfCalls
			}
		}

		/// What the apps around `typeName` say whose types want its values, or where those don’t show `differences`, its builders too.
		private mutating func truth(ofAppsAround typeName: String, of library: GraphFuzzerFixture, isMock: Bool, showing differences: [ShownDifference]) async throws -> GraphFuzzerReleaseTruth {
			if !appsHoldWhatBuildersAreHanded {
				let truthOfValues = try await truth(ofAppsAround: typeName, of: library, wantingBuilders: false, isMock: isMock, showing: differences)
				guard hidesDifference else { return truthOfValues }
			}
			// What an open place’s builder is handed can differ in a builder alone.
			return try await truth(ofAppsAround: typeName, of: library, wantingBuilders: true, isMock: isMock, showing: differences)
		}

		/// What the apps around `typeName`, without and with the values that the library doesn’t need from them, say. The second has to
		/// show `differences`.
		private mutating func truth(ofAppsAround typeName: String, of library: GraphFuzzerFixture, wantingBuilders: Bool, isMock: Bool, showing differences: [ShownDifference]) async throws -> GraphFuzzerReleaseTruth {
			hidesDifference = false
			guard let app = try await finishedApp(around: typeName, of: library, wantingBuilders: wantingBuilders, otherValues: .none, generatesMock: isMock) else {
				return .unclear("no finished app around `\(typeName)` builds: \(lastRefusal)")
			}
			// Where a value that the library makes itself can’t be made by the root too, the root makes what the library would like.
			var builtAppWithOtherValues = try await finishedApp(around: typeName, of: library, wantingBuilders: wantingBuilders, otherValues: .received, generatesMock: isMock)
			if builtAppWithOtherValues == nil {
				builtAppWithOtherValues = try await finishedApp(around: typeName, of: library, wantingBuilders: wantingBuilders, otherValues: .optional, generatesMock: isMock)
			}
			guard let appWithOtherValues = builtAppWithOtherValues else {
				return .unclear("no finished app around `\(typeName)` whose root makes what the library would like builds: \(lastRefusal)")
			}
			guard app.fixture != appWithOtherValues.fixture else {
				return try await truth(ofApp: app.fixture, inOneModule: app.inOneModule, root: app.rootTypeName, isMock: isMock, showing: differences)
			}
			let truth = try await truth(ofApp: app.fixture, inOneModule: app.inOneModule, root: app.rootTypeName, isMock: isMock, showing: [])
			guard truth.isRight else { return truth }
			return try await truth.and(self.truth(ofApp: appWithOtherValues.fixture, inOneModule: appWithOtherValues.inOneModule, root: appWithOtherValues.rootTypeName, isMock: isMock, showing: differences))
		}

		/// What `app`, whose root is `root`, says: its production build, or its mock where `isMock`, beside its production build
		/// in one module.
		private mutating func truth(ofApp app: GraphFuzzerFixture, inOneModule: GraphFuzzerFixture, root: String, isMock: Bool, showing differences: [ShownDifference]) async throws -> GraphFuzzerReleaseTruth {
			guard let files = try await generatedFiles(of: app, by: current) else { return .thisTreeIsWrong("it doesn’t build the app of `\(root)`") }
			guard let filesInOneModule = try await generatedFiles(of: inOneModule, by: current),
			      let olderFilesInOneModule = try await generatedFiles(of: inOneModule, by: older)
			else { return .unclear("a release doesn’t build the app of `\(root)` in one module") }
			if let callThatAppsHaveToMake, !files.values.contains(where: { $0.contains(root) && $0.contains(callThatAppsHaveToMake) }) {
				return .unclear("the app of `\(root)` doesn’t call `\(callThatAppsHaveToMake)`, which differs")
			}
			let olderFiles = try await generatedFiles(of: app, by: older)
			return try await truth(
				ofApp: "the app of `\(root)`",
				expression: isMock ? "\(root).mock()" : "\(root)()",
				truthExpression: "\(root)()",
				app: path(of: app, files, in: current),
				olderApp: olderFiles.map { path(of: app, $0, in: older) },
				truth: path(of: inOneModule, filesInOneModule, in: current),
				olderTruth: path(of: inOneModule, olderFilesInOneModule, in: older),
				// An app around a library’s type holds no type of the graph’s own app.
				samples: corpus.forwardedPropertiesSamples(of: app).filter { sample in
					app.swiftFileContent.contains { $0.contains(" class \(sample.type.prefix { $0 != "." }): ") }
				},
				showing: differences,
			)
		}

		/// What the finished app that the fuzzer writes for a mock of `typeName` says (`GraphFuzzerValueOraclePlan`).
		private mutating func truth(ofMockOf typeName: String, showing differences: [ShownDifference], in fixture: GraphFuzzerFixture) async throws -> GraphFuzzerReleaseTruth {
			guard let files = try await generatedFiles(of: fixture, by: current) else { return .thisTreeIsWrong("it doesn’t build the graph") }
			let plan = GraphFuzzerValueOraclePlan(fixture: fixture, generatedFiles: files, storingFixture: fixture)
			guard plan.modelFailures.isEmpty else { return .unclear("the fuzzer can’t write the finished app of a mock: \(plan.modelFailures[0])") }
			let pairs = plan.probePairs.filter { $0.name.hasPrefix("\(typeName).mock(") }
			guard !pairs.isEmpty else {
				// The fuzzer writes one only for a mock whose type is a root of its own.
				return try await self.truth(of: .libraryType(typeName: typeName, isMock: true), showing: differences, in: fixture)
			}
			guard !appsHoldWhatBuildersAreHanded else { return .unclear("the graph isn’t read in full: what the builders of `\(typeName).mock()` were handed") }
			let fixtureWithApps = plan.valueOracleFixture(storingEveryParameter: true)
			guard let filesWithApps = try await generatedFiles(of: fixtureWithApps, by: current),
			      let olderFilesWithApps = try await generatedFiles(of: fixtureWithApps, by: older)
			else { return .unclear("a release doesn’t build the finished app of `\(typeName).mock()`") }
			var truth = GraphFuzzerReleaseTruth.right(onlyThisTree: false, onlyAsInOneModule: false)
			let labelsOfPairs = pairs.map { GraphFuzzerFinishedApp.labelsHandedToMock(in: $0.featureExpression) }
			func labelsHanded(by difference: ShownDifference) -> Set<String> {
				GraphFuzzerFinishedApp.labelsHandedToMock(in: expressionsByProbe[difference.difference.probe] ?? difference.difference.probe)
			}
			// A pair compares the mock that is handed what it hands. Any other call of the mock needs a finished app of its own.
			let calls = Set(differences.filter { !labelsOfPairs.contains(labelsHanded(by: $0)) }.map(\.difference.probe)).sorted()
			if !calls.isEmpty {
				guard let truthOfCalls = try await self.truth(ofCalls: calls, of: typeName, in: fixture, library: GraphFuzzerFinishedApp.library(holding: typeName, of: fixture)) else {
					return .unclear("no app makes everything that a caller hands `\(typeName)`, so nothing says what it has to hold: \(calls.joined(separator: ", "))")
				}
				truth = truthOfCalls
			}
			for (pair, labels) in zip(pairs, labelsOfPairs) {
				truth = try await truth.and(self.truth(
					ofApp: "the finished app of `\(pair.name)`",
					expression: pair.featureExpression,
					truthExpression: pair.knownRightExpression,
					app: path(of: fixtureWithApps, filesWithApps, in: current),
					olderApp: path(of: fixtureWithApps, olderFilesWithApps, in: older),
					truth: path(of: fixtureWithApps, filesWithApps, in: current),
					olderTruth: path(of: fixtureWithApps, olderFilesWithApps, in: older),
					samples: plan.forwardedPropertiesSamples,
					showing: differences.filter { labelsHanded(by: $0) == labels },
				))
			}
			return truth
		}

		/// What finished apps say of `calls`, probes that call the mock or the generated initializer of `typeName` themselves: each
		/// takes what SafeDI can’t build from its caller, once a round of a loop, and an app makes it. So each has an app of its own,
		/// which makes the values that the call hands on. The call has to hold what the type holds there, every object made as
		/// often and in the same order, in every round. `nil` where a call takes something that no app makes so.
		private mutating func truth(ofCalls calls: [String], of typeName: String, in fixture: GraphFuzzerFixture, library: GraphFuzzerFixture) async throws -> GraphFuzzerReleaseTruth? {
			var truth = GraphFuzzerReleaseTruth.right(onlyThisTree: !calls.isEmpty, onlyAsInOneModule: false)
			for mock in calls {
				guard let builtMock = GraphFuzzerFinishedApp.MockOfBuiltValues(of: expressionsByProbe[mock] ?? mock, in: library) else { return nil }
				guard let app = try await finishedApp(around: typeName, of: builtMock.library, wantingBuilders: false, makingFirst: builtMock.values, otherValues: .none, generatesMock: false),
				      let files = try await generatedFiles(of: fixture, by: current),
				      let olderFiles = try await generatedFiles(of: fixture, by: older),
				      let appFiles = try await generatedFiles(of: app.inOneModuleWithUnstampedRoot, by: current),
				      let olderAppFiles = try await generatedFiles(of: app.inOneModuleWithUnstampedRoot, by: older)
				else { return .unclear("a release doesn’t build the finished app of `\(mock)`: \(lastRefusal)") }
				let (mockPath, olderMockPath) = (path(of: fixture, files, in: current), path(of: fixture, olderFiles, in: older))
				let (appPath, olderAppPath) = (path(of: app.inOneModuleWithUnstampedRoot, appFiles, in: current), path(of: app.inOneModuleWithUnstampedRoot, olderAppFiles, in: older))
				let appExpression = "\(app.rootTypeName)().finishedEntry"
				func graph(_ path: DifferentialValuePath, with otherPath: DifferentialValuePath, expression: String, otherExpression: String, judgesRetention: Bool = false) -> DifferentialValueGraph {
					DifferentialValueGraph(name: mock, feature: path, knownRight: otherPath, probes: [DifferentialValueProbe(name: mock, expression: expression, knownRightExpression: otherExpression)], samples: [], judgesRetention: judgesRetention)
				}
				guard let comparisonOfApps = try await comparisonRepairingOlderCode(of: graph(appPath, with: olderAppPath, expression: appExpression, otherExpression: appExpression)) else {
					return .unclear("the releases’ finished app of `\(mock)` can’t be compared: \(lastComparisonError)")
				}
				guard comparisonOfApps.differencesBeyondLaterLazyInstances.isEmpty else { return .unclear("the releases disagree on the finished app of `\(mock)`") }
				guard let comparisonWithApp = try await comparison(of: graph(mockPath, with: appPath, expression: builtMock.expression, otherExpression: appExpression), countingInstancesNotMet: true) else {
					return .unclear("`\(mock)` can’t be compared with its finished app: \(lastComparisonError)")
				}
				if let partNotRead = Self.partNotRead(in: comparisonWithApp) {
					return .unclear("`\(mock)` isn’t read in full beside its finished app: \(partNotRead)")
				}
				if let difference = comparisonWithApp.differencesBeyondLaterLazyInstances.first {
					return .unclear("`\(mock)` differs from its finished app: \(difference)")
				}
				// An object that the mock makes itself in place of one that its caller sets looks alike so far.
				if !builtMock.values.isEmpty {
					guard let comparisonBesideValues = try await comparison(of: graph(mockPath, with: appPath, expression: builtMock.expressionBesideValues, otherExpression: builtMock.expressionBesideValues(ofAppWithRoot: app.rootTypeName))) else {
						return .unclear("`\(mock)` beside what its caller hands it can’t be compared with its finished app: \(lastComparisonError)")
					}
					if let partNotRead = Self.partNotRead(in: comparisonBesideValues) {
						return .unclear("`\(mock)` beside what its caller hands it isn’t read in full: \(partNotRead)")
					}
					if let difference = comparisonBesideValues.differencesBeyondLaterLazyInstances.first(where: { !Self.isOfOrderOrNumber($0) }) {
						return .unclear("`\(mock)` holds what its caller hands it at other places than its finished app: \(difference)")
					}
				}
				let expression = expressionsByProbe[mock] ?? mock
				guard let comparisonWithSetValues = try await comparisonRepairingOlderCode(of: graph(mockPath, with: olderMockPath, expression: expression, otherExpression: expression)) else {
					return .unclear("what `\(mock)` makes of the values that its caller sets can’t be compared with the older release’s: \(lastComparisonError)")
				}
				let labelsOfValues = Set(builtMock.values.map(\.label))
				let setValues = [comparisonWithSetValues.featureDescription, comparisonWithSetValues.knownRightDescription].map {
					GraphFuzzerFinishedApp.SetValuesByPlace(ofProbe: mock, in: $0, labelsLeftOut: labelsOfValues)
				}
				if let place = setValues[0].firstPlace(unlike: setValues[1]) {
					return .unclear("nothing says which of the values that `\(mock)` is handed has to stand at `\(place)`, where the releases’ mocks differ")
				}
				guard let comparisonOfMocks = try await comparisonRepairingOlderCode(of: graph(mockPath, with: olderMockPath, expression: builtMock.expression, otherExpression: builtMock.expression, judgesRetention: true)) else {
					return .unclear("`\(mock)` can’t be compared with the older release’s: \(lastComparisonError)")
				}
				if let keptAlive = comparisonOfMocks.retentionDifferences.first {
					return .somethingElseChanges("`\(mock)` keeps more alive: \(keptAlive)")
				}
				truth = truth.and(.right(onlyThisTree: true, onlyAsInOneModule: comparisonOfMocks.differencesBeyondLaterLazyInstances.contains(where: Self.isOfOrderOrNumber)))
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
			showing differences: [ShownDifference],
		) async throws -> GraphFuzzerReleaseTruth {
			func graph(_ path: DifferentialValuePath, with otherPath: DifferentialValuePath, expression: String, otherExpression: String, judgesRetention: Bool = false) -> DifferentialValueGraph {
				DifferentialValueGraph(name: name, feature: path, knownRight: otherPath, probes: [DifferentialValueProbe(name: truthExpression, expression: expression, knownRightExpression: otherExpression)], samples: samples, judgesRetention: judgesRetention)
			}
			moduleThatDoesNotCompile = nil
			guard let comparisonWithTruth = try await comparison(of: graph(app, with: truth, expression: expression, otherExpression: truthExpression, judgesRetention: olderApp == nil), countingInstancesNotMet: true) else {
				let refusal = lastComparisonError
				if let refusedModule = moduleThatDoesNotCompile, let olderApp {
					moduleThatDoesNotCompile = nil
					if try await comparison(of: graph(olderApp, with: olderTruth, expression: expression, otherExpression: truthExpression)) == nil, moduleThatDoesNotCompile == refusedModule {
						guard app.modules.allSatisfy({ $0.swiftLanguageMode == "5" }) else {
							// Swift 6 refuses what an app’s type takes into a `@Sendable` closure. A project in Swift 5 has that app.
							return try await self.truth(ofApp: name, expression: expression, truthExpression: truthExpression, app: app.inSwift5, olderApp: olderApp.inSwift5, truth: truth.inSwift5, olderTruth: olderTruth.inSwift5, samples: samples, showing: differences)
						}
						if differences.isEmpty, !appsHoldWhatBuildersAreHanded {
							// The older release’s code for it doesn’t compile either, so nobody has this app.
							return .right(onlyThisTree: false, onlyAsInOneModule: false)
						}
					}
				}
				return .unclear("\(name) can’t be compared with the truth: \(refusal)")
			}
			if let partNotRead = Self.partNotRead(in: comparisonWithTruth) {
				return .unclear("\(name) isn’t read in full: \(partNotRead)")
			}
			if let difference = comparisonWithTruth.differencesBeyondLaterLazyInstances.first(where: { !Self.isOfOrderOrNumber($0) }) {
				return .thisTreeIsWrong("\(name) holds another value than the truth: \(difference)")
			}
			let isBuiltAsInOneModule = comparisonWithTruth.differencesBeyondLaterLazyInstances.isEmpty
			guard let comparisonOfTruths = try await comparisonRepairingOlderCode(of: graph(truth, with: olderTruth, expression: truthExpression, otherExpression: truthExpression)) else {
				return .unclear("the releases’ truth of \(name) can’t be compared: \(lastComparisonError)")
			}
			guard comparisonOfTruths.differencesBeyondLaterLazyInstances.isEmpty else { return .unclear("the releases disagree on the truth of \(name)") }
			guard let olderApp else {
				let description = GraphFuzzerCalledBuilder.Descriptions(ofProbe: truthExpression, in: comparisonWithTruth).feature
				// What only this tree hands on is in a type’s hands here. Nobody’s app reads it in the older release, which refuses it.
				if let hiddenDifference = differences.first(where: { !($0.difference.knownRight == DifferentialValueDifference.absent && $0.levels.map(description.holds(at:)) == true) }) {
					return .unclear("the older release refuses \(name), which can’t show the difference at \(hiddenDifference.difference)")
				}
				if let keptAlive = comparisonWithTruth.retentionDifferences.first {
					return .somethingElseChanges("\(name), which the older release refuses, keeps more alive than one module: \(keptAlive)")
				}
				// Nobody has this app, so its order changes for nobody. Its values are one module’s.
				return .right(onlyThisTree: true, onlyAsInOneModule: false)
			}
			guard let comparisonOfReleases = try await comparisonRepairingOlderCode(of: graph(app, with: olderApp, expression: expression, otherExpression: expression, judgesRetention: true)) else {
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
			if !isBuiltAsInOneModule, let orders = comparisonWithTruth.creationOrders.first {
				// The older release’s order says nothing of an object that it doesn’t create. One module’s does.
				let ordersOfReleases = comparisonOfReleases.creationOrders.first
				// A lazy value of both releases is made when the older one makes it, or later, which one module can do later still.
				let lazyInstancesOfBothReleases = orders.lazyInstances.intersection(ordersOfReleases?.knownRight ?? [])
				guard (ordersOfReleases?.objectsOnlyOfFeature ?? []).allSatisfy({ orders.createsAsOnKnownRight($0, leavingOut: lazyInstancesOfBothReleases) }) else {
					return .somethingElseChanges("\(name) creates an object that the older release doesn’t at another time than one module")
				}
			}
			let descriptions = GraphFuzzerCalledBuilder.Descriptions(ofProbe: truthExpression, in: comparisonOfReleases)
			let shown = shownDifferences.map { ShownDifference($0, in: descriptions.description(naming: $0)) }
			if let hidden = differences.first(where: { difference in !shown.contains { $0.shows(difference) } }) {
				guard !Self.isOfOrderOrNumber(hidden.difference) else {
					return .somethingElseChanges("the graph creates its objects in another order, or more or fewer of them, than the older release, which \(name) doesn’t do: \(hidden.difference)")
				}
				hidesDifference = true
				return .unclear("\(name) doesn’t show the difference at \(hidden.difference)")
			}
			return .right(onlyThisTree: !shownDifferences.allSatisfy(Self.isOfOrderOrNumber), onlyAsInOneModule: isBuiltOtherwise)
		}

		/// The app around `typeName` with types in the open places that would like every value this tree can hand them in an app
		/// of several modules and in one module alike.
		private mutating func finishedApp(around typeName: String, of library: GraphFuzzerFixture, wantingBuilders: Bool, makingFirst firstValues: [GraphFuzzerFinishedApp.RequiredValue] = [], otherValues: GraphFuzzerFinishedApp.OtherValues, generatesMock: Bool) async throws -> GraphFuzzerFinishedApp? {
			var requiredValues = firstValues
			var labelsLeftOut = Set<String>()
			func app(_ values: [GraphFuzzerFinishedApp.WantedValue]) -> GraphFuzzerFinishedApp? {
				GraphFuzzerFinishedApp(around: typeName, of: library, wantedValues: values, requiredValues: requiredValues, otherValues: otherValues, labelsLeftOut: labelsLeftOut, generatesMock: generatesMock)
			}
			// A type further down can need a value that only the app can make. Each refusal names one more.
			while let emptyApp = app([]), try await !builds(emptyApp) {
				// A value of another type hides one that the library makes under the same label.
				if let hidingLabel = lastRefusal.firstMatch(of: #/`\w+ZFinishedApp` declares `(\w+): /#)?.output.1, labelsLeftOut.insert(String(hidingLabel)).inserted {
					continue
				}
				guard let missingValue = GraphFuzzerFinishedApp.RequiredValue(missingIn: lastRefusal), !requiredValues.contains(missingValue) else { return nil }
				requiredValues.append(missingValue)
			}
			let values = GraphFuzzerFinishedApp.wantedValues(of: library, includesBuilders: wantingBuilders)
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
			if appsHoldWhatBuildersAreHanded {
				// What a builder is handed beyond what was read has to be in a type’s hands here, unless no app can take it.
				for value in values where !possibleValues.contains(value) {
					guard let appOfValue = app([value]) else { return nil }
					for release in [current, older] where try await generatedFiles(of: appOfValue.fixture, by: release) != nil {
						lastRefusal = "the graph isn’t read in full, and `\(value.label): \(value.typeName)`, which a builder can have been handed, is in no type’s hands"
						return nil
					}
				}
			}
			return appOfPossibleValues
		}

		/// Whether this tree’s tool accepts `app`, in its modules and in one.
		private mutating func builds(_ app: GraphFuzzerFinishedApp) async throws -> Bool {
			for fixture in [app.fixture, app.inOneModule] {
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

		/// The comparison of an app with the older release’s, its known-right path. That release can leave out the `@escaping`
		/// of a closure that it hands on, so the app’s code is repaired there, and there alone, where the compiler names
		/// nothing else: each repaired function can show that the one that calls it lacks it too.
		private mutating func comparisonRepairingOlderCode(of graph: DifferentialValueGraph) async throws -> DifferentialValueComparison? {
			var knownRight = graph.knownRight
			// A closure is handed through as many functions as the app has levels.
			for _ in 0..<32 {
				refusalOfOlderCode = nil
				if let comparison = try await comparison(of: DifferentialValueGraph(name: graph.name, feature: graph.feature, knownRight: knownRight, probes: graph.probes, samples: graph.samples, judgesRetention: graph.judgesRetention), countingInstancesNotMet: true) {
					return comparison
				}
				guard let refusalOfOlderCode else { return nil }
				var modules = knownRight.modules
				for index in modules.indices where modules[index].name == refusalOfOlderCode.module {
					guard let repaired = GraphFuzzerMissingEscaping.repaired(modules[index].generatedFiles, compilerOutput: refusalOfOlderCode.output) else { return nil }
					modules[index].generatedFiles = repaired
				}
				guard modules.map(\.generatedFiles) != knownRight.modules.map(\.generatedFiles) else { return nil }
				knownRight = DifferentialValuePath(modules: modules, runtimeSource: knownRight.runtimeSource)
			}
			return nil
		}

		private mutating func comparison(of graph: DifferentialValueGraph, countingInstancesNotMet: Bool = false) async throws -> DifferentialValueComparison? {
			let limits = DifferentialValueLimits(
				probeTimeLimitInSeconds: DifferentialValueLimits.isolatedFuzzerGraph.probeTimeLimitInSeconds,
				traversalsPerProbe: DifferentialValueLimits.isolatedFuzzerGraph.traversalsPerProbe,
				traversalContextLength: callsToldApart,
				countsInstancesNotMet: countingInstancesNotMet,
			)
			let result = try await DifferentialValueOracle.compare(graphs: [graph], limits: limits, filesToDelete: &filesToDelete)?.first?.result
			switch result {
			case let .success(comparison):
				return comparison
			case let .failure(error):
				lastComparisonError = "\(error)"
				if error.path == .feature, case let .compilingModule(module) = error.stage {
					moduleThatDoesNotCompile = module
				}
				if error.path == .knownRight, case let .compilingModule(module) = error.stage {
					refusalOfOlderCode = (module, error.description)
				}
				return nil
			case nil:
				lastComparisonError = "nothing was compared"
				return nil
			}
		}

		/// Whether `difference` is of the order in which objects are created, or of how many a probe doesn’t meet.
		static func isOfOrderOrNumber(_ difference: DifferentialValueDifference) -> Bool {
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

@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
extension DifferentialValuePath {
	/// The same modules, each compiled in Swift 5.
	fileprivate var inSwift5: DifferentialValuePath {
		DifferentialValuePath(modules: modules.map { module in
			var module = module
			module.swiftLanguageMode = "5"
			return module
		}, runtimeSource: runtimeSource)
	}
}
