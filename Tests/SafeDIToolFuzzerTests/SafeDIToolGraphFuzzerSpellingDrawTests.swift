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
@testable import SafeDIToolTestSupport

/// The draw of one property in every spelling at every place of a graph (`GraphFuzzerSpellingDraw`), judged by the
/// template's oracle (`GraphFuzzerTemplateOracle`).
///
/// The ordinary suite asks the tool for every selected app and compiles and judges a part of those it accepts, one that
/// holds every value of every axis an accepted app holds. All of them are compiled and judged where
/// `SAFEDI_SPELLING_DRAW_EVERY_APP` is set, which release acceptance's run before a release cut does.
///
/// The draw names no fix, so it has no re-finding seeds; what fails today is in `knownRefusals` and `knownFailures`,
/// and an entry that no longer fails fails its test.
struct SafeDIToolGraphFuzzerSpellingDrawTests {
	@Test
	func apps_areTheSame_whenListedTwice() {
		for family in GraphFuzzerSpellingDraw.Family.allCases {
			let apps = GraphFuzzerSpellingDraw.apps(in: family)
			#expect(apps == GraphFuzzerSpellingDraw.apps(in: family))
			#expect(Set(apps.map(\.name)).count == apps.count, "Two apps of \(family) have one name")
			#expect(GraphFuzzerSpellingDraw.selection(of: family) == GraphFuzzerSpellingDraw.selection(of: family))
		}
	}

	@Test
	func spellings_standAtEveryPlace_withPlainAndSendableBuilders() {
		// A spelling and its provision, the place, and the builders are the first three axes.
		let combinations = Set(GraphFuzzerSpellingDraw.apps(in: .spellingAtPlace).map { $0.axisValues.prefix(3).joined(separator: ", ") })
		var missing = [String]()
		for spelling in GraphFuzzerSpellingDraw.spellings() {
			// A closure that is not `Sendable` stands only beneath plain builders.
			let isClosure = (spelling.subjectForwards + spelling.pageForwards).contains { $0.kind == .closure }
			for place in GraphFuzzerSpellingDraw.Place.allCases {
				for builders in ["plain builders"] + (isClosure ? [] : ["Sendable builders"]) {
					let combination = "\(spelling.name), \(spelling.provision), \(place.rawValue), \(builders)"
					if !combinations.contains(combination) {
						missing.append(combination)
					}
				}
			}
		}
		#expect(missing == [])
	}

	@Test(arguments: GraphFuzzerSpellingDraw.Family.allCases)
	func selection_holdsWhatEveryAppOfTheFamilyHolds(family: GraphFuzzerSpellingDraw.Family) {
		func combinations(of axisValues: [String]) -> Set<String> {
			var combinations = Set<String>()
			for first in axisValues.indices {
				for second in axisValues.indices where second > first {
					switch family.coverage {
					case .everyValue:
						combinations.insert("\(first) \(axisValues[first])")
					case .everyPairOfValues:
						combinations.insert("\(first) \(axisValues[first]), \(second) \(axisValues[second])")
					case .everyThreeValues:
						for third in axisValues.indices where third > second {
							combinations.insert("\(first) \(axisValues[first]), \(second) \(axisValues[second]), \(third) \(axisValues[third])")
						}
					}
				}
			}
			return combinations
		}
		var ofApps = Set<String>()
		for app in GraphFuzzerSpellingDraw.apps(in: family) {
			for order in GraphFuzzerSpellingDraw.Order.allCases {
				for integration in MultiModuleIntegration.allCases {
					ofApps.formUnion(combinations(of: GraphFuzzerSpellingDraw.Entry(app: app, order: order, integration: integration).axisValues))
				}
			}
		}
		var ofSelection = Set<String>()
		for entry in GraphFuzzerSpellingDraw.selection(of: family) {
			ofSelection.formUnion(combinations(of: entry.axisValues))
		}
		#expect(ofApps.subtracting(ofSelection).sorted() == [])
	}

	/// A reversal that leaves the source as written would judge one order twice.
	@Test
	func source_declaresPropertiesInTheOtherOrder_whenReversed() {
		let declaration = GraphFuzzerSpellingDraw.Declaration("Subject", [
			GraphFuzzerSpellingDraw.Member(attribute: "@Received", label: "item", type: "Document"),
			GraphFuzzerSpellingDraw.Member(attribute: "@Instantiated", label: "leafBuilder", type: "Instantiator<Leaf>"),
		])
		#expect(declaration.source(in: .written) == """
		@Instantiable
		public final class Subject: Instantiable {
		    public init(item: Document, leafBuilder: Instantiator<Leaf>) {
		        self.item = item
		        self.leafBuilder = leafBuilder
		    }

		    @Received public let item: Document
		    @Instantiated public let leafBuilder: Instantiator<Leaf>
		}

		""")
		#expect(declaration.source(in: .reversed) == """
		@Instantiable
		public final class Subject: Instantiable {
		    public init(leafBuilder: Instantiator<Leaf>, item: Document) {
		        self.leafBuilder = leafBuilder
		        self.item = item
		    }

		    @Instantiated public let leafBuilder: Instantiator<Leaf>
		    @Received public let item: Document
		}

		""")
	}

	/// Every selected app the tool refuses is refused for a rule the Manual states, as many as `refusalCounts` says, or is
	/// listed in `knownRefusals`. Nothing is compiled.
	@Test(arguments: GraphFuzzerSpellingDraw.Family.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func refusals_areTheOnesListed_inEverySelectedApp(family: GraphFuzzerSpellingDraw.Family) async throws {
		var counts = [Refusal: Int]()
		var refusedWithoutARule = Set<String>()
		for (entry, causeLine) in try await Self.refusals.value where entry.app.family == family {
			if let refusal = Refusal.allCases.first(where: { causeLine.contains($0.marker) }) {
				counts[refusal, default: 0] += 1
			} else {
				#expect(causeLine.contains("SafeDI cannot yet generate code for"), "\(entry.name) is refused for a reason this test does not know: \(causeLine)")
				refusedWithoutARule.insert(entry.name)
			}
		}
		#expect(counts == Self.refusalCounts[family])
		let known = Self.knownRefusals.filter { $0.hasPrefix("\(family.rawValue): ") }
		#expect(refusedWithoutARule.subtracting(known).sorted() == [], "Refused, and not listed in knownRefusals")
		#expect(known.subtracting(refusedWithoutARule).sorted() == [], "Listed in knownRefusals, and no longer refused: remove the entry")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_failOnlyAsKnown_inAcceptedAppsThatHoldEveryValue() async throws {
		let accepted = try await Self.acceptedEntries()
		let judgedCounts = try await GraphFuzzerOracle.valuesInOrder(of: GraphFuzzerSpellingDraw.Family.allCases, concurrent: ProcessInfo.processInfo.activeProcessorCount) { family in
			let entries = GraphFuzzerSpellingDraw.covering(accepted.filter { $0.app.family == family }, holding: family.coverage == .everyThreeValues ? .everyPairOfValues : .everyValue)
			return try await expectOutcomesAsKnown(of: entries)
		}
		for (family, judgedCount) in zip(GraphFuzzerSpellingDraw.Family.allCases, judgedCounts) {
			#expect(judgedCount >= Self.judgedAppFloor, "\(judgedCount) apps of \(family) judged")
		}
		let judgedCount = judgedCounts.reduce(0, +)
		#expect(judgedCount >= 400, "\(judgedCount) apps judged")
	}

	/// Compiles and judges every selected app the tool accepts, about ten minutes on four cores, so it runs only when
	/// `SAFEDI_SPELLING_DRAW_EVERY_APP` is set: release acceptance's run before a release cut does (`release-acceptance.yml`'s
	/// `long_draws`), and no pull request's run does.
	@Test(.enabled(if: ProcessInfo.processInfo.environment["SAFEDI_SPELLING_DRAW_EVERY_APP"] != nil && compileVerificationIsEnabled, "Set SAFEDI_SPELLING_DRAW_EVERY_APP to compile and judge every selected app"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_failOnlyAsKnown_inEverySelectedApp() async throws {
		let accepted = try await Self.acceptedEntries()
		_ = try await GraphFuzzerOracle.valuesInOrder(of: Array(stride(from: 0, to: accepted.count, by: Self.batchSize)), concurrent: ProcessInfo.processInfo.activeProcessorCount) { start in
			try await expectOutcomesAsKnown(of: Array(accepted[start..<min(start + Self.batchSize, accepted.count)]))
		}
		let names = Set(accepted.map(\.name))
		#expect(Self.knownFailures.values.reduce(into: Set()) { $0.formUnion($1) }.subtracting(names).sorted() == [], "Listed as known failures, and not among the apps the tool accepts")
	}

	/// The oracle fails an app whose generated code hands a reader `nil`, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenGeneratedCodeHandsTheLeafNothing() async throws {
		let app = try #require(GraphFuzzerSpellingDraw.apps(in: .spellingAtPlace).first { $0.axisValues.starts(with: ["Received value only if available, built", "root", "plain builders"]) })
		let entry = GraphFuzzerSpellingDraw.Entry(app: app, order: .written, integration: .moduleInfo)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: [GraphFuzzerSpellingDraw.graph(of: entry, index: 0)]) {
			$0.replacingOccurrences(of: "A0_Leaf(item: item)", with: "A0_Leaf(item: nil)")
		}
		#expect(outcomes == [.readsOtherValues(causeLine: "\(entry.name): reads String \"wrong: the leaf of subject holds the same\" where the draw reads right")])
	}

	// MARK: Private

	/// Judges `entries` and expects each to pass, or to fail as `knownFailures` lists it. The listed
	/// ones are judged apart from the others.
	/// - Returns: How many were judged.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private func expectOutcomesAsKnown(of entries: [GraphFuzzerSpellingDraw.Entry]) async throws -> Int {
		func listedFailure(of entry: GraphFuzzerSpellingDraw.Entry) -> KnownFailure? {
			KnownFailure.allCases.first { Self.knownFailures[$0]?.contains(entry.name) == true }
		}
		var judgedCount = 0
		for batch in [entries.filter { listedFailure(of: $0) == nil }, entries.filter { listedFailure(of: $0) != nil }] {
			let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: batch.enumerated().map { GraphFuzzerSpellingDraw.graph(of: $1, index: $0) })
			for (entry, outcome) in zip(batch, outcomes) {
				if let listedFailure = listedFailure(of: entry) {
					#expect(KnownFailure(outcome) == listedFailure, "\(entry.name) is listed in knownFailures, and is now: \(outcome). Remove the entry if it passes.")
				} else {
					#expect(outcome == .passed, "\(entry.name) fails: \(outcome)")
				}
			}
			judgedCount += outcomes.count(where: \.isJudged)
		}
		return judgedCount
	}

	/// A way a selected app the tool accepts fails today.
	private enum KnownFailure: CaseIterable {
		/// The app reads another value than it must.
		case wrongValue
		/// The compiler warns of the generated code.
		case warning
		/// The generated code does not compile.
		case doesNotCompile

		/// The failure `outcome` is, or `nil` for one no list holds.
		init?(_ outcome: GraphFuzzerTemplateOracle.Outcome) {
			switch outcome {
			case .readsOtherValues:
				self = .wrongValue
			case .generatedCodeDrawsWarning:
				self = .warning
			case .generatedCodeDoesNotCompile:
				self = .doesNotCompile
			case .passed, .valuesNotJudged, .rejected, .probesDoNotRun, .noProbes:
				return nil
			}
		}
	}

	/// A rule of the Manual the tool refuses a selected app for.
	private enum Refusal: CaseIterable {
		/// A value that is not `Sendable`, read inside a `@Sendable` function.
		case readInsideSendableFunction
		/// The same of a value a filled builder’s caller holds.
		case readInsideSendableFill
		/// A receive that nothing above gives.
		case notProvided
		/// A receive whose label a nearer declaration of another type holds.
		case hidden

		var marker: String {
			switch self {
			case .readInsideSendableFunction: "cannot be received inside a `@Sendable` function"
			case .readInsideSendableFill: "declares outside the `@Sendable` function that builds"
			case .notProvided: "is not @Instantiated or @Forwarded"
			case .hidden: "is hidden in chain"
			}
		}
	}

	/// Every selected app the tool refuses, with the first line of its error, shared by the tests that read them.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let refusals = SharedTestWork {
		try await GraphFuzzerOracle.valuesInOrder(of: selectedEntries, concurrent: ProcessInfo.processInfo.activeProcessorCount) { entry in
			await (entry, try GraphFuzzerTemplateOracle.rejection(of: GraphFuzzerSpellingDraw.graph(of: entry, index: 0)))
		}.compactMap { entry, causeLine in causeLine.map { (entry, $0) } }
	}

	private static let selectedEntries = GraphFuzzerSpellingDraw.Family.allCases.flatMap(GraphFuzzerSpellingDraw.selection(of:))

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func acceptedEntries() async throws -> [GraphFuzzerSpellingDraw.Entry] {
		let refused = try await Set(refusals.value.map(\.0.name))
		return selectedEntries.filter { !refused.contains($0.name) }
	}

	/// How many apps one compile holds.
	private static let batchSize = 100
	/// The least apps of each family the ordinary suite judges.
	private static let judgedAppFloor = 10

	/// How many of each family’s selected apps the tool refuses for a rule. A change that accepts or refuses others
	/// changes these on purpose.
	private static let refusalCounts: [GraphFuzzerSpellingDraw.Family: [Refusal: Int]] = [
		.spellingAtPlace: [.readInsideSendableFunction: 93, .readInsideSendableFill: 2, .hidden: 45],
		.twoFormsAboveOneRead: [.readInsideSendableFunction: 37, .notProvided: 92],
		.erasingRename: [:],
		.erasingRenameThreeRounds: [.hidden: 13],
		.lazyHandedThroughSendable: [.readInsideSendableFunction: 12, .notProvided: 17],
	]

	/// Selected apps the tool refuses with “SafeDI cannot yet generate code”. Release 2.4.6 builds each.
	private static let knownRefusals: Set<String> = [
		"spellingAtPlace: Renamed value, same label, erased only if available, erased built as LazilyInstantiated, fill, plain builders, declared once, written, moduleInfo",
		"spellingAtPlace: Renamed value, same label, erased only if available, erased built as LazilyInstantiated, library, plain builders, declared once, written, moduleInfo",
		"spellingAtPlace: Renamed value, same label, erased only if available, erased built as LazilyInstantiated, mock, plain builders, declared once, written, moduleInfo",
		"spellingAtPlace: Renamed value, same label, erased only if available, erased built as LazilyInstantiated, mockLoop, plain builders, declared once, written, moduleInfo",
		"spellingAtPlace: Renamed value, same label, erased only if available, erased built as SendableLazilyInstantiated, fill, plain builders, declared once, written, moduleInfo",
		"spellingAtPlace: Renamed value, same label, erased only if available, erased built as SendableLazilyInstantiated, library, plain builders, declared once, written, moduleInfo",
		"spellingAtPlace: Renamed value, same label, erased only if available, erased built as SendableLazilyInstantiated, mock, plain builders, declared once, written, moduleInfo",
		"spellingAtPlace: Renamed value, same label, erased only if available, erased built as SendableLazilyInstantiated, mockLoop, plain builders, declared once, written, moduleInfo",
	]

	/// Selected apps the tool accepts that fail, by how.
	///
	/// - A mock builds the type that conforms to the property’s protocol where `fulfilledByType` names a type no
	///   declaration gives, which is `nil` in the app’s own tree. Release 2.4.6 does the same.
	/// - The generated code spells a protocol the source names in `ofType: Readable.self` without `any`, which draws a
	///   warning under `ExistentialAny`. Release 2.4.6 does so at some of these places.
	/// - A plain `LazilyInstantiated` read beneath a `Sendable` builder in a loop is captured by a `@Sendable` closure, which
	///   the compiler refuses, as “Sendable wrappers” in the Manual says.
	/// - In a mock whose types form a loop, a receive only if available of a `LazilyInstantiated` under a new label is
	///   handed the instance the wrapper holds, not the wrapper. Release 2.4.6 hands it the wrapper.
	private static let knownFailures: [KnownFailure: Set<String>] = [
		.wrongValue: [
			"spellingAtPlace: Instantiated value, fulfilledByType only if available, nothing fulfills it, mock, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Instantiated value, fulfilledByType only if available, nothing fulfills it, mockLoop, Sendable builders, declared once, written, moduleInfo",
			"spellingAtPlace: Instantiated value, fulfilledByType only if available, nothing fulfills it, mockLoop, plain builders, declared once, written, moduleInfo",
		],
		.warning: [
			"erasingRename: lazy of a protocol, new label, only if available, leaf lazy, leaf by value, in a loop, reversed, moduleInfo",
			"erasingRename: lazy of a protocol, new label, only if available, leaf none, leaf by value, no loop, written, moduleInfo",
			"erasingRename: lazy of a protocol, new label, only if available, leaf onlyIfAvailable, leaf by instantiator, in a loop, written, swiftPackagePlugin",
			"erasingRename: lazy of a protocol, new label, only if available, leaf required, leaf by instantiator, in a loop, written, swiftPackagePlugin",
			"erasingRename: lazy of a protocol, new label, required, leaf onlyIfAvailable, leaf by sendableInstantiator, in a loop, reversed, swiftPackagePlugin",
			"erasingRename: lazy of a protocol, new label, required, leaf onlyIfAvailable, leaf by value, no loop, written, moduleInfo",
			"erasingRename: lazy of a protocol, same label, only if available, leaf lazy, leaf by instantiator, no loop, written, swiftPackagePlugin",
			"erasingRename: lazy of a protocol, same label, only if available, leaf lazy, leaf by sendableInstantiator, no loop, written, moduleInfo",
			"erasingRename: lazy of a protocol, same label, only if available, leaf required, leaf by sendableInstantiator, no loop, written, moduleInfo",
			"erasingRename: lazy of a protocol, same label, only if available, leaf required, leaf by value, no loop, written, moduleInfo",
			"erasingRename: lazy of a protocol, same label, required, leaf none, leaf by value, in a loop, reversed, swiftPackagePlugin",
			"erasingRename: lazy of a protocol, same label, required, leaf onlyIfAvailable, leaf by instantiator, no loop, reversed, moduleInfo",
			"erasingRename: lazy of a protocol, same label, required, leaf required, leaf by value, no loop, reversed, swiftPackagePlugin",
			"erasingRename: value of a protocol, new label, only if available, leaf lazy, leaf by instantiator, no loop, reversed, moduleInfo",
			"erasingRename: value of a protocol, new label, only if available, leaf none, leaf by value, in a loop, reversed, swiftPackagePlugin",
			"erasingRename: value of a protocol, new label, only if available, leaf onlyIfAvailable, leaf by value, no loop, reversed, moduleInfo",
			"erasingRename: value of a protocol, new label, only if available, leaf required, leaf by value, no loop, written, moduleInfo",
			"erasingRename: value of a protocol, new label, required, leaf onlyIfAvailable, leaf by value, in a loop, reversed, swiftPackagePlugin",
			"erasingRename: value of a protocol, new label, required, leaf required, leaf by sendableInstantiator, no loop, written, swiftPackagePlugin",
			"erasingRename: value of a protocol, same label, only if available, leaf lazy, leaf by instantiator, no loop, written, swiftPackagePlugin",
			"erasingRename: value of a protocol, same label, only if available, leaf lazy, leaf by sendableInstantiator, no loop, written, moduleInfo",
			"erasingRename: value of a protocol, same label, only if available, leaf lazy, leaf by value, in a loop, reversed, moduleInfo",
			"erasingRename: value of a protocol, same label, required, leaf none, leaf by value, no loop, written, moduleInfo",
			"erasingRename: value of a protocol, same label, required, leaf onlyIfAvailable, leaf by instantiator, in a loop, written, swiftPackagePlugin",
			"erasingRename: value of a protocol, same label, required, leaf onlyIfAvailable, leaf by sendableInstantiator, in a loop, reversed, swiftPackagePlugin",
			"erasingRename: value of a protocol, same label, required, leaf required, leaf by instantiator, in a loop, reversed, swiftPackagePlugin",
			"spellingAtPlace: Renamed value, new label, erased only if available, from above, protocol built as LazilyInstantiated, beneathLoop, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased only if available, from above, protocol built as LazilyInstantiated, loop, plain builders, declared once, reversed, swiftPackagePlugin",
			"spellingAtPlace: Renamed value, new label, erased only if available, from above, protocol built as LazilyInstantiated, mock, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased only if available, from above, protocol built as LazilyInstantiated, root, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased only if available, from above, protocol built as SendableLazilyInstantiated, beneathLoop, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased only if available, from above, protocol built as SendableLazilyInstantiated, loop, plain builders, declared once, reversed, swiftPackagePlugin",
			"spellingAtPlace: Renamed value, new label, erased only if available, from above, protocol built as SendableLazilyInstantiated, mock, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased only if available, from above, protocol built as SendableLazilyInstantiated, root, Sendable builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased only if available, from above, protocol built as SendableLazilyInstantiated, root, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased only if available, from above, protocol built, beneathLoop, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased only if available, from above, protocol built, loop, plain builders, declared once, reversed, swiftPackagePlugin",
			"spellingAtPlace: Renamed value, new label, erased only if available, from above, protocol built, mock, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased only if available, from above, protocol built, mockLoop, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased only if available, from above, protocol built, root, Sendable builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased only if available, from above, protocol built, root, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased only if available, from above, protocol forwarded, beneathLoop, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased only if available, from above, protocol forwarded, loop, plain builders, declared once, reversed, swiftPackagePlugin",
			"spellingAtPlace: Renamed value, new label, erased only if available, from above, protocol forwarded, mock, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased only if available, from above, protocol forwarded, mockLoop, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased only if available, from above, protocol forwarded, root, Sendable builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased only if available, from above, protocol forwarded, root, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased only if available, own property, protocol built as LazilyInstantiated, mock, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased only if available, own property, protocol built as LazilyInstantiated, mockLoop, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased only if available, own property, protocol built as SendableLazilyInstantiated, mock, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased only if available, own property, protocol built as SendableLazilyInstantiated, mockLoop, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased only if available, own property, protocol built, mock, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased only if available, own property, protocol built, mockLoop, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased only if available, own property, protocol forwarded, mock, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased only if available, own property, protocol forwarded, mockLoop, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased, from above, protocol built as LazilyInstantiated, beneathLoop, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased, from above, protocol built as LazilyInstantiated, loop, plain builders, declared once, reversed, swiftPackagePlugin",
			"spellingAtPlace: Renamed value, new label, erased, from above, protocol built as LazilyInstantiated, root, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased, from above, protocol built as SendableLazilyInstantiated, beneathLoop, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased, from above, protocol built as SendableLazilyInstantiated, loop, plain builders, declared once, reversed, swiftPackagePlugin",
			"spellingAtPlace: Renamed value, new label, erased, from above, protocol built as SendableLazilyInstantiated, root, Sendable builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased, from above, protocol built as SendableLazilyInstantiated, root, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased, from above, protocol built, beneathLoop, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased, from above, protocol built, loop, plain builders, declared once, reversed, swiftPackagePlugin",
			"spellingAtPlace: Renamed value, new label, erased, from above, protocol built, root, Sendable builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased, from above, protocol built, root, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased, from above, protocol forwarded, beneathLoop, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased, from above, protocol forwarded, loop, plain builders, declared once, reversed, swiftPackagePlugin",
			"spellingAtPlace: Renamed value, new label, erased, from above, protocol forwarded, root, Sendable builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, new label, erased, from above, protocol forwarded, root, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, same label, erased only if available, protocol built as LazilyInstantiated, beneathLoop, plain builders, declared once, reversed, swiftPackagePlugin",
			"spellingAtPlace: Renamed value, same label, erased only if available, protocol built as LazilyInstantiated, loop, plain builders, declared again, written, moduleInfo",
			"spellingAtPlace: Renamed value, same label, erased only if available, protocol built as LazilyInstantiated, mock, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, same label, erased only if available, protocol built as LazilyInstantiated, root, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, same label, erased only if available, protocol built as SendableLazilyInstantiated, beneathLoop, plain builders, declared once, reversed, swiftPackagePlugin",
			"spellingAtPlace: Renamed value, same label, erased only if available, protocol built as SendableLazilyInstantiated, loop, plain builders, declared again, written, moduleInfo",
			"spellingAtPlace: Renamed value, same label, erased only if available, protocol built as SendableLazilyInstantiated, mock, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, same label, erased only if available, protocol built as SendableLazilyInstantiated, root, Sendable builders, declared once, reversed, moduleInfo",
			"spellingAtPlace: Renamed value, same label, erased only if available, protocol built as SendableLazilyInstantiated, root, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, same label, erased only if available, protocol built, beneathLoop, plain builders, declared once, reversed, swiftPackagePlugin",
			"spellingAtPlace: Renamed value, same label, erased only if available, protocol built, loop, plain builders, declared again, written, moduleInfo",
			"spellingAtPlace: Renamed value, same label, erased only if available, protocol built, mock, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, same label, erased only if available, protocol built, root, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, same label, erased only if available, protocol forwarded, beneathLoop, plain builders, declared once, reversed, swiftPackagePlugin",
			"spellingAtPlace: Renamed value, same label, erased only if available, protocol forwarded, loop, Sendable builders, declared again, written, swiftPackagePlugin",
			"spellingAtPlace: Renamed value, same label, erased only if available, protocol forwarded, loop, plain builders, declared again, written, moduleInfo",
			"spellingAtPlace: Renamed value, same label, erased only if available, protocol forwarded, mock, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, same label, erased only if available, protocol forwarded, root, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, same label, erased, protocol built as LazilyInstantiated, beneathLoop, plain builders, declared once, reversed, swiftPackagePlugin",
			"spellingAtPlace: Renamed value, same label, erased, protocol built as LazilyInstantiated, loop, plain builders, declared again, written, moduleInfo",
			"spellingAtPlace: Renamed value, same label, erased, protocol built as LazilyInstantiated, root, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, same label, erased, protocol built as SendableLazilyInstantiated, beneathLoop, plain builders, declared once, reversed, swiftPackagePlugin",
			"spellingAtPlace: Renamed value, same label, erased, protocol built as SendableLazilyInstantiated, loop, plain builders, declared again, written, moduleInfo",
			"spellingAtPlace: Renamed value, same label, erased, protocol built as SendableLazilyInstantiated, root, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, same label, erased, protocol built, beneathLoop, plain builders, declared once, reversed, swiftPackagePlugin",
			"spellingAtPlace: Renamed value, same label, erased, protocol built, loop, plain builders, declared again, written, moduleInfo",
			"spellingAtPlace: Renamed value, same label, erased, protocol built, root, Sendable builders, declared once, written, swiftPackagePlugin",
			"spellingAtPlace: Renamed value, same label, erased, protocol built, root, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, same label, erased, protocol forwarded, beneathLoop, Sendable builders, declared once, reversed, moduleInfo",
			"spellingAtPlace: Renamed value, same label, erased, protocol forwarded, beneathLoop, plain builders, declared once, reversed, swiftPackagePlugin",
			"spellingAtPlace: Renamed value, same label, erased, protocol forwarded, loop, plain builders, declared again, written, moduleInfo",
			"spellingAtPlace: Renamed value, same label, erased, protocol forwarded, root, plain builders, declared once, written, moduleInfo",
		],
		.doesNotCompile: [
			"lazyHandedThroughSendable: forwardedLazy, beside forwarded, frame instantiator, Sendable cells, read onlyIfAvailable, in a loop, reversed, moduleInfo",
			"lazyHandedThroughSendable: lazy, beside none, frame none, Sendable cells, read required, in a loop, written, moduleInfo",
			"lazyHandedThroughSendable: lazy, beside none, frame value, Sendable cells, read required, in a loop, written, moduleInfo",
			"spellingAtPlace: Renamed LazilyInstantiated, new label, same type only if available, built, mockLoop, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed SendableLazilyInstantiated, new label, same type only if available, built, mockLoop, plain builders, declared once, written, moduleInfo",
			"spellingAtPlace: Renamed value, same label, erased only if available, built as LazilyInstantiated, beneathLoop, Sendable builders, declared once, reversed, swiftPackagePlugin",
			"spellingAtPlace: Renamed value, same label, erased only if available, protocol built as LazilyInstantiated, beneathLoop, Sendable builders, declared once, written, moduleInfo",
		],
	]
}
