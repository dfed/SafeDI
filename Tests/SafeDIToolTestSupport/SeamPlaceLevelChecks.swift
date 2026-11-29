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

/// Test only, deleted with the per-site walk: whether the observer compares the place graph's answers along each route
/// with the per-site walk's (`placesOracleMismatches`, `placeVariantMismatches`). The query answers over every route of
/// the graph, and the way down from a scope a cycle closes on is read from the graph alone, so on a tangle of cycles no
/// type always encloses, where which member a call closes on depends on the members above it, the graph answers routes
/// no tree builds and the walk's answers along a tree's route can differ. Only such a tangle's tests turn it off; the
/// values a fill reads on a tangle are asserted against the inline build (`SafeDIToolSeamHoleOnCycleTests`, "Laps
/// around a ring").
enum SeamPlaceTreeRoutes {
	@TaskLocal static var areCompared = true

	/// Whether the test helpers compare the place graph with the per-site walk on every pass that settles a seam's
	/// signature, where they compare only each seam's last (`PlaceGraphComparison`). Only the tests that carry
	/// `comparingPlaceGraphOnEveryPass` turn it on.
	@TaskLocal static var areComparedOnEveryPass = false
}

/// Compares the place graph with the per-site walk on every pass that settles a seam's signature while the test runs
/// (`SeamPlaceTreeRoutes.areComparedOnEveryPass`). The named set of tests that carry it keeps the earlier passes'
/// graphs compared outside the graph fuzzer, whose smoke seeds compare every pass too: every other test compares each
/// seam's last pass once, because comparing every pass was about half the time of a seam test's tool run.
struct PlaceGraphComparedOnEveryPassTrait: TestTrait, TestScoping {
	func provideScope(for _: Test, testCase _: Test.Case?, performing function: @Sendable () async throws -> Void) async throws {
		try await SeamPlaceTreeRoutes.$areComparedOnEveryPass.withValue(true) {
			try await function()
		}
	}
}

extension Trait where Self == PlaceGraphComparedOnEveryPassTrait {
	/// The trait of the tests that compare the place graph on every settling pass (`PlaceGraphComparedOnEveryPassTrait`).
	static var comparingPlaceGraphOnEveryPass: Self {
		Self()
	}
}

/// When a test helper's tool run compares each seam's place graph with its per-site walk (`placesOracleMismatches`).
enum PlaceGraphComparison: Sendable {
	/// Never: the graph fuzzer's runs, whose oracle compares it on the graph's first run
	/// (`collectingPlaceLevelDisagreements`), and the largest shape of a test of growth, whose smaller shapes compare
	/// the same graph.
	case none
	/// After the run, for the last computation of each seam's places and each public mock's
	/// (`LastSettlingPassPlaces`), or on every pass in a test that turns `SeamPlaceTreeRoutes.areComparedOnEveryPass` on.
	case lastSettlingPass
}

/// The last computation of each seam's places and each public mock's in a tool run, which alone is compared with the
/// per-site walk when the run ends: each pass that settles a seam's signature computes its places again, and a later
/// pass of a seam always follows the earlier in one task. A task reads the computations as they arrive and keeps the
/// last of each, so a run holds one computation per seam and not one per pass.
struct LastSettlingPassPlaces: Sendable {
	init() {
		let (stream, continuation) = AsyncStream.makeStream(of: SeamPlaceLevels.self)
		self.continuation = continuation
		lastPlaceLevels = Task {
			var lastPlaceLevelsByKey = [PlacesComputationKey: SeamPlaceLevels]()
			var keysInOrder = [PlacesComputationKey]()
			for await placeLevels in stream {
				let key = PlacesComputationKey(seamType: placeLevels.seamType, isPublicMock: placeLevels.isPublicMock)
				if lastPlaceLevelsByKey.updateValue(placeLevels, forKey: key) == nil {
					keysInOrder.append(key)
				}
			}
			return keysInOrder.compactMap { lastPlaceLevelsByKey[$0] }
		}
	}

	/// Keeps `placeLevels`, one computation of places, in place of the one before of the same seam or public mock.
	func keep(_ placeLevels: SeamPlaceLevels) {
		continuation.yield(placeLevels)
	}

	/// Records an issue for each way the place graph of the last computation of each seam's places and each public
	/// mock's answers otherwise than the per-site walk, in the order the run first computed each. Called once, after the
	/// run, in the task that ran it, so that what the test set for the comparison (`SeamPlacesOracle.cappedGraphObserver`)
	/// holds.
	func recordMismatches() async {
		continuation.finish()
		for placeLevels in await lastPlaceLevels.value {
			for mismatch in placeLevels.placesOracleMismatches {
				Issue.record(Comment(rawValue: mismatch))
			}
		}
	}

	private let continuation: AsyncStream<SeamPlaceLevels>.Continuation
	private let lastPlaceLevels: Task<[SeamPlaceLevels], Never>
}

extension SeamPlaceLevels {
	/// A description of each place whose levels, read nearest first, do not hold exactly the fields of its scope struct and
	/// the declarations it carries no field of: each label is decided by the nearest level that declares it, a field where
	/// that level binds it before the next property on the path, and the labels are in the order the levels bind them.
	var pathStructMismatches: [String] {
		places.compactMap { place in
			struct Decision {
				let outerLevelIndex: Int
				let position: Int
				let declaration: Level.Declaration
			}
			var decisionsByLabel = [String: Decision]()
			for (nearestLevelIndex, level) in place.levels.enumerated() {
				// Within a level, a later declaration of a label is the nearer one.
				for (position, declaration) in level.declarations.enumerated().reversed() where decisionsByLabel[declaration.property.label] == nil {
					decisionsByLabel[declaration.property.label] = Decision(outerLevelIndex: place.levels.count - 1 - nearestLevelIndex, position: position, declaration: declaration)
				}
			}
			let decisions = decisionsByLabel.values.sorted { ($0.outerLevelIndex, $0.position) < ($1.outerLevelIndex, $1.position) }
			let fields = decisions.filter(\.declaration.isBoundBeforeNextProperty).map(\.declaration.property)
			let uncarriedProperties = decisions.filter { !$0.declaration.isBoundBeforeNextProperty }.map(\.declaration.property)
			guard fields != place.fields || uncarriedProperties != place.uncarriedProperties else { return nil }
			return "The levels of the place `\(Self.pathDescription(of: place))` of `\(seamType.asSource)` hold the fields \(Self.listDescription(of: fields)) and leave \(Self.listDescription(of: uncarriedProperties)) uncarried, but its scope struct holds \(Self.listDescription(of: place.fields)) and leaves \(Self.listDescription(of: place.uncarriedProperties)) uncarried."
		}
	}

	/// A description of each level that one build of its type gives with other fields than another build of the same type
	/// does: the level a type holds before a property, or the seam's root's level, is the same on every path, inside a fill
	/// too, whose tree starts its children in the order of its types as any other. The parameters of a builder function a
	/// lazy cycle closes on, and the instantiators a loop member's builder function wraps again, are left out
	/// (`Level.fieldsOfType`): facts of the function, which another build of the type need not take or make.
	func levelDisagreements() -> [String] {
		struct Key: Hashable {
			let builtType: TypeDescription
			let nextProperty: Property
			let isSeamRoot: Bool
		}
		var firstFieldsByKey = [Key: (fields: [Property], place: Place)]()
		var disagreements = [String]()
		for place in places {
			for (index, level) in place.levels.enumerated() {
				guard let builtType = level.builtType, let nextProperty = level.nextProperty else { continue }
				let key = Key(builtType: builtType, nextProperty: nextProperty, isSeamRoot: index == place.levels.count - 1)
				if let (firstFields, firstPlace) = firstFieldsByKey[key] {
					guard firstFields != level.fieldsOfType else { continue }
					disagreements.append("`\(builtType.asSource)` holds \(Self.listDescription(of: firstFields)) before `\(nextProperty.asSource)` on the path to the place `\(Self.pathDescription(of: firstPlace))` of `\(seamType.asSource)`, but \(Self.listDescription(of: level.fieldsOfType)) on the path to the place `\(Self.pathDescription(of: place))`.")
				} else {
					firstFieldsByKey[key] = (level.fieldsOfType, place)
				}
			}
		}
		return disagreements
	}

	/// Shadow only: a description of each answer the per-type route query (`SeamRouteQueryShadow`) gives otherwise than
	/// today's per-site walk, so that the graph fuzzer's corpora fail a graph on which the two differ.
	var routeQueryShadowMismatches: [String] {
		let report = SeamRouteQueryShadow.report(of: self)
		guard report.mismatches > 0 else { return [] }
		return ["The route query answers \(report.mismatches) questions of `\(seamType.asSource)` otherwise than the per-site walk: " + report.mismatchSamples.joined(separator: "; ")]
	}

	/// The place graph's test read, deleted when places come from facts: each way the seam's place graph answers otherwise
	/// than its per-site walk (`SeamPlacesOracle`).
	var placesOracleMismatches: [String] {
		placesObservation.map(SeamPlacesOracle.mismatches(of:)) ?? []
	}

	/// An observer that records an issue for each place whose levels do not hold its fields (`pathStructMismatches`), and
	/// each way the place graph's variants and route steps differ, then hands the levels to `enclosingObserver`, the
	/// observer the caller set, if any. The place graph's answers are compared with the per-site walk's
	/// (`placesOracleMismatches`) as `comparison` says: for each seam's last settling pass only, which `lastSettlingPassPlaces`
	/// compares after the run, or here on every pass in a test of the named set
	/// (`SeamPlaceTreeRoutes.areComparedOnEveryPass`). Comparing every pass here was 53% of the test process's time on the
	/// seam corpus's seeds, and a seam settles over five or six passes.
	static func checkingPathStructs(handingOn enclosingObserver: TaskLocalFunction<@Sendable (SeamPlaceLevels) -> Void>?, comparison: PlaceGraphComparison, lastSettlingPassPlaces: LastSettlingPassPlaces) -> TaskLocalFunction<@Sendable (SeamPlaceLevels) -> Void> {
		TaskLocalFunction { placeLevels in
			// The place graph must answer as the per-site walk (`SeamPlacesOracle`) until places come from facts.
			let routeAnswerMismatches: [String]
			switch comparison {
			case .none:
				routeAnswerMismatches = []
			case .lastSettlingPass:
				if !SeamPlaceTreeRoutes.areCompared {
					routeAnswerMismatches = []
				} else if SeamPlaceTreeRoutes.areComparedOnEveryPass {
					routeAnswerMismatches = placeLevels.placesOracleMismatches + placeLevels.placeVariantMismatches
				} else {
					lastSettlingPassPlaces.keep(placeLevels)
					routeAnswerMismatches = placeLevels.placeVariantMismatches
				}
			}
			for mismatch in placeLevels.pathStructMismatches + routeAnswerMismatches + placeLevels.routeStepMismatches + placeLevels.placeCaseFactMismatches + placeLevels.storedCaseHoleMismatches + placeLevels.caseNameMismatches + placeLevels.placeCaseSiteMismatches + placeLevels.builderFromCasesMismatches {
				Issue.record(Comment(rawValue: mismatch))
			}
			if let comparison = placeLevels.placesAndCallsFromFacts {
				appendPlacesAndCallsReportLine(of: comparison, seamType: placeLevels.seamType)
			}
			placeLevels.composedFromFacts?.appendReportLine(seamType: placeLevels.seamType)
			if let cursorReport = placeLevels.cursorReport {
				// The cursor each site's construction stepped to must be the one the walk of the built tree steps to.
				if cursorReport.carriedCursorMismatches > 0 {
					Issue.record(Comment(rawValue: "\(cursorReport.carriedCursorMismatches) sites of \(placeLevels.seamType.asSource) carry a cursor other than the one the walk of the tree steps to"))
				}
				appendCursorReportLines(of: cursorReport, seamType: placeLevels.seamType)
			}
			enclosingObserver?(placeLevels)
		}
	}

	/// Appends one tab-separated line per reader of `report` to the file `SAFEDI_SEAM_HOLES_CURSOR_REPORT` names, when it
	/// names one: the test, the seam, the reader, its cursors, the cursors answered two ways, those answered two ways in one family,
	/// the generators the walk visited, the ones the cursor missed, the sites that carry a cursor, those whose carried cursor differs, those whose family construction does not know from above, and the sites whose hole is found by stored case index, those not found and those found emitting otherwise. The place graph's measurement of which readers can be
	/// answered by cursor, deleted with `SeamHolesCursorReport`.
	private static func appendCursorReportLines(of report: SeamHolesCursorReport, seamType: TypeDescription) {
		guard let path = ProcessInfo.processInfo.environment["SAFEDI_SEAM_HOLES_CURSOR_REPORT"], !path.isEmpty else { return }
		let lines = report.readers.map { reader in
			[Test.current?.name ?? "", seamType.asSource, reader.name, "\(reader.cursors)", "\(reader.cursorsAnsweredTwoWays)", "\(reader.cursorsAnsweredTwoWaysInOneFamily)", "\(report.visits)", "\(report.cursorMisses)", "\(report.carriedCursors)", "\(report.carriedCursorMismatches)", "\(report.holesWhoseFamilyIsNotKnownFromAbove)", "\(report.holesFoundByStoredCaseIndex)", "\(report.holesNotFoundByStoredCaseIndex)", "\(report.holesFoundByStoredCaseIndexEmittingOtherwise)"].joined(separator: "\t") + "\n"
		}.joined()
		// Opened to append, so that the lines of tests running at once never overwrite each other.
		let descriptor = open(path, O_WRONLY | O_APPEND | O_CREAT, 0o644)
		guard descriptor >= 0 else { return }
		let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
		try? handle.write(contentsOf: Data(lines.utf8))
	}

	/// Appends one tab-separated line to the file `SAFEDI_SEAM_WALK_REPORT` names, when it names one: the test, the seam, how
	/// many places and calls the tree and the facts walk reach, and the first that differ, or `=` where none does. The
	/// composed byte gate's first class, deleted once the builders are shaped from the walk.
	private static func appendPlacesAndCallsReportLine(of comparison: SeamPlacesAndCallsComparison, seamType: TypeDescription) {
		guard let path = ProcessInfo.processInfo.environment["SAFEDI_SEAM_WALK_REPORT"], !path.isEmpty else { return }
		let firstDifference = zip(comparison.tree, comparison.facts).enumerated().first { $0.element.0 != $0.element.1 }
		let difference = if let firstDifference {
			"\(firstDifference.offset)\t\(firstDifference.element.0)\t\(firstDifference.element.1)"
		} else if comparison.tree.count != comparison.facts.count {
			"\(min(comparison.tree.count, comparison.facts.count))\t\(comparison.tree.dropFirst(comparison.facts.count).first ?? "")\t\(comparison.facts.dropFirst(comparison.tree.count).first ?? "")"
		} else {
			"="
		}
		let line = [Test.current?.name ?? "", seamType.asSource, "\(comparison.tree.count)", "\(comparison.facts.count)", difference].joined(separator: "\t") + "\n"
		// Opened to append, so that the lines of tests running at once never overwrite each other.
		let descriptor = open(path, O_WRONLY | O_APPEND | O_CREAT, 0o644)
		guard descriptor >= 0 else { return }
		let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
		try? handle.write(contentsOf: Data(line.utf8))
	}

	private static func pathDescription(of place: Place) -> String {
		place.sitePath.map(\.label).joined(separator: ".")
	}

	private static func listDescription(of properties: [Property]) -> String {
		"[" + properties.map(\.asSource).joined(separator: ", ") + "]"
	}
}

/// One computation of places: a seam's, which each pass that settles its signature computes again, or a public mock's.
struct PlacesComputationKey: Hashable {
	let seamType: TypeDescription
	let isPublicMock: Bool
}

/// What `operation` returns, with each distinct level disagreement (`SeamPlaceLevels.levelDisagreements`) of the holes
/// of every seam the tool computes while it runs, in the order the tool first computes them, and each way the place graph
/// answers otherwise than the per-site walk (`placesOracleMismatches`). Where it `comparesLastSettlingPassOnly`, as the
/// long run does, those follow, for the last computation of each seam's places and each public mock's only, in the order
/// the tool first computes each: one run settles each seam in one place, its own module's generation, and a later pass of
/// a seam always follows the earlier in one task.
func collectingPlaceLevelDisagreements<Result>(comparesLastSettlingPassOnly: Bool = false, during operation: () async throws -> Result) async rethrows -> (result: Result, disagreements: [String]) {
	let (stream, continuation) = AsyncStream.makeStream(of: (disagreements: [String], placeLevels: SeamPlaceLevels?).self)
	let enclosingObserver = SeamPlaceLevels.observer
	let result = try await SeamPlaceLevels.$observer.withValue(TaskLocalFunction { placeLevels in
		let placesOracleMismatches = comparesLastSettlingPassOnly ? [] : placeLevels.placesOracleMismatches
		continuation.yield((placeLevels.levelDisagreements() + placeLevels.routeQueryShadowMismatches + placesOracleMismatches + placeLevels.routeStepMismatches + placeLevels.placeVariantMismatches + placeLevels.placeCaseFactMismatches, comparesLastSettlingPassOnly ? placeLevels : nil))
		enclosingObserver?(placeLevels)
	}) {
		try await operation()
	}
	continuation.finish()
	var disagreements = [String]()
	var lastPlaceLevelsByKey = [PlacesComputationKey: SeamPlaceLevels]()
	var keysInOrder = [PlacesComputationKey]()
	for await (computedDisagreements, placeLevels) in stream {
		for disagreement in computedDisagreements where !disagreements.contains(disagreement) {
			disagreements.append(disagreement)
		}
		if let placeLevels {
			let key = PlacesComputationKey(seamType: placeLevels.seamType, isPublicMock: placeLevels.isPublicMock)
			if lastPlaceLevelsByKey.updateValue(placeLevels, forKey: key) == nil {
				keysInOrder.append(key)
			}
		}
	}
	for key in keysInOrder {
		for disagreement in lastPlaceLevelsByKey[key]?.placesOracleMismatches ?? [] where !disagreements.contains(disagreement) {
			disagreements.append(disagreement)
		}
	}
	return (result, disagreements)
}

/// What `operation` returns, with each key a root reaches root functions of with two texts
/// (`RootFunctionHoisting.observer`), in the order the tool first reaches them: each root's functions of one key must have
/// one text, which the generator never compares.
func collectingRootFunctionKeyDisagreements<Result>(during operation: () async throws -> Result) async rethrows -> (result: Result, disagreements: [String]) {
	let (stream, continuation) = AsyncStream.makeStream(of: [RootFunctionHoisting.Occurrence].self)
	let enclosingObserver = RootFunctionHoisting.observer
	let result = try await RootFunctionHoisting.$observer.withValue(TaskLocalFunction { occurrences in
		continuation.yield(occurrences)
		enclosingObserver?(occurrences)
	}) {
		try await operation()
	}
	continuation.finish()
	var disagreements = [String]()
	for await occurrences in stream {
		var textByKey = [RootFunctionKey: RootFunctionHoisting.Occurrence]()
		for occurrence in occurrences {
			guard let first = textByKey[occurrence.key] else {
				textByKey[occurrence.key] = occurrence
				continue
			}
			let disagreement = "Root functions \(first.name) and \(occurrence.name) share a key with different text:\n\(first.text)\n---\n\(occurrence.text)"
			if first.text != occurrence.text, !disagreements.contains(disagreement) {
				disagreements.append(disagreement)
			}
		}
	}
	return (result, disagreements)
}
