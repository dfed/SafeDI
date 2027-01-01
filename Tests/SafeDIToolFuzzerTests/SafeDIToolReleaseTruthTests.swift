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

/// Release acceptance's rule for values that are right (`GraphFuzzerReleaseRule`) over a small app of two modules. Both releases
/// are this tree's tool, whose output a script edits, so that a planted fault goes the way a release's code goes: compiled,
/// called by the probes and compared by value.
struct SafeDIToolReleaseTruthTests {
	// MARK: Tests

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_isRight_whenTheOlderReleaseAloneLeavesAValueOut() async throws {
		#expect(try await Self.truth(older: [.leavesTheBadgeOut], current: []) == .right(onlyThisTree: true, onlyAsInOneModule: false))
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_isRight_whenBothReleasesCreateObjectsInAnotherOrderThanOneModule() async throws {
		#expect(try await Self.truth(older: [.leavesTheBadgeOut, .createsTheTokenFirst], current: [.createsTheTokenFirst]) == .right(onlyThisTree: true, onlyAsInOneModule: false))
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"), arguments: [Edit.createsTheTokenFirst, .makesATokenMore])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_isRightOnlyAsInOneModule_whenTheOlderReleaseAloneCreatesObjectsOtherwise(edit: Edit) async throws {
		#expect(try await Self.truth(older: [.leavesTheBadgeOut, edit], current: []) == .right(onlyThisTree: true, onlyAsInOneModule: true))
	}

	/// The planted faults. The older release leaves a value out in each, a difference that the rule covers on its own.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"), arguments: Fault.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_staysRed_whenThisTreeHasAPlantedFault(fault: Fault) async throws {
		let truth = try await Self.truth(older: fault.older, current: fault.current, onlyWhereReversed: fault.isOnlyInReversedProperties, opensABuilderNothingCanCall: fault.leavesABuilderUnread)
		#expect(Self.kind(of: truth) == fault.kind, "\(truth.name)")
	}

	// MARK: Planted faults

	/// A change that a script makes to the file that the tool writes for the app.
	enum Edit {
		/// The screen gets no badge in the app of two modules.
		case leavesTheBadgeOut
		/// Nor in the same app in one module.
		case leavesTheBadgeOutInOneModule
		case createsTheTokenFirst
		case makesATokenMore
		case makesTheScreensOwnToken
		case makesTheLampAtOnce
		case keepsTheTokenWithTheBuilder
		case keepsTheTokenWithTheBuilderInOneModule
		case drawsAWarning
		case mockTakesACount
		case mockTakesACountAsText
		case mockTakesNoBadge

		/// The edit as a `sed` program.
		var program: String {
			switch self {
			case .leavesTheBadgeOut, .leavesTheBadgeOutInOneModule:
				"1,/S1_Screen\\(badge: badge/s/S1_Screen\\(badge: badge/S1_Screen(badge: nil/"
			case .createsTheTokenFirst:
				"s/let badge = S1_Badge\\(\\)$/let swapped/; s/let token = S1_Token\\(\\)$/let badge = S1_Badge()/; s/let swapped$/let token = S1_Token()/"
			case .makesATokenMore:
				"s/^( +)let token = S1_Token\\(\\)$/&; _ = S1_Token()/"
			case .makesTheScreensOwnToken:
				"1,/, token: token, detailBuilder/s/, token: token, detailBuilder/, token: S1_Token(), detailBuilder/"
			case .makesTheLampAtOnce:
				"s/^( +)let lamp = LazilyInstantiated<S1_Lamp>\\(__safeDI_lamp\\)$/\\1let madeLamp = __safeDI_lamp(); let lamp = LazilyInstantiated<S1_Lamp> { madeLamp }/"
			case .keepsTheTokenWithTheBuilder, .keepsTheTokenWithTheBuilderInOneModule:
				"1,/Instantiator<S1_Detail>\\(__safeDI_detailBuilder\\)/s/Instantiator<S1_Detail>\\(__safeDI_detailBuilder\\)/Instantiator<S1_Detail> { withExtendedLifetime(token) { __safeDI_detailBuilder() } }/"
			case .drawsAWarning:
				"s/^( +)let token = S1_Token\\(\\)$/&; let unused = 1/"
			case .mockTakesACount:
				"s/^        safeDIOverrides: SafeDIOverrides = .init\\(\\)$/&, count: Int = 1/"
			case .mockTakesACountAsText:
				"s/^        safeDIOverrides: SafeDIOverrides = .init\\(\\)$/&, count: String = \"\"/"
			case .mockTakesNoBadge:
				"s/^            badge: \\(\\(\\) -> S1_Badge\\)\\? = nil,$//; s/^                badge: badge,$/                badge: nil,/"
			}
		}

		var isForTwoModules: Bool {
			![.leavesTheBadgeOutInOneModule, .keepsTheTokenWithTheBuilderInOneModule].contains(self)
		}
	}

	enum Fault: CaseIterable {
		case valueLeftOut
		case valueLeftOutInOneModuleToo
		case valueLeftOutInTheReversedOrderAlone
		case objectMadeOnceMore
		case ownObjectInPlaceOfTheSharedOne
		case otherCreationOrder
		case lazyValueMadeAtOnce
		case moreKeptAlive
		case moreKeptAliveInOneModuleToo
		case newWarning
		case nestedSettingLost
		case parameterAdded
		case parameterOfAnotherType
		case builderThatNothingCanCall

		var older: [Edit] {
			switch self {
			case .parameterOfAnotherType:
				[.leavesTheBadgeOut, .mockTakesACount]
			case .valueLeftOut, .valueLeftOutInOneModuleToo, .valueLeftOutInTheReversedOrderAlone:
				[.makesTheScreensOwnToken]
			case .objectMadeOnceMore, .ownObjectInPlaceOfTheSharedOne, .otherCreationOrder, .lazyValueMadeAtOnce, .moreKeptAlive, .moreKeptAliveInOneModuleToo, .newWarning, .nestedSettingLost, .parameterAdded, .builderThatNothingCanCall:
				[.leavesTheBadgeOut]
			}
		}

		var current: [Edit] {
			switch self {
			case .valueLeftOut, .valueLeftOutInTheReversedOrderAlone:
				[.leavesTheBadgeOut]
			case .valueLeftOutInOneModuleToo:
				[.leavesTheBadgeOut, .leavesTheBadgeOutInOneModule]
			case .objectMadeOnceMore:
				[.makesATokenMore]
			case .ownObjectInPlaceOfTheSharedOne:
				[.makesTheScreensOwnToken]
			case .otherCreationOrder:
				[.createsTheTokenFirst]
			case .lazyValueMadeAtOnce:
				[.makesTheLampAtOnce]
			case .moreKeptAlive:
				[.keepsTheTokenWithTheBuilder]
			case .moreKeptAliveInOneModuleToo:
				[.keepsTheTokenWithTheBuilder, .keepsTheTokenWithTheBuilderInOneModule]
			case .newWarning:
				[.drawsAWarning]
			case .nestedSettingLost:
				[.mockTakesNoBadge]
			case .parameterAdded:
				[.mockTakesACount]
			case .parameterOfAnotherType:
				[.mockTakesACountAsText]
			case .builderThatNothingCanCall:
				[]
			}
		}

		var isOnlyInReversedProperties: Bool {
			self == .valueLeftOutInTheReversedOrderAlone
		}

		var leavesABuilderUnread: Bool {
			self == .builderThatNothingCanCall
		}

		var kind: Kind {
			switch self {
			case .valueLeftOut, .valueLeftOutInTheReversedOrderAlone, .ownObjectInPlaceOfTheSharedOne, .lazyValueMadeAtOnce:
				.thisTreeIsWrong
			case .objectMadeOnceMore, .otherCreationOrder, .moreKeptAlive, .moreKeptAliveInOneModuleToo, .newWarning, .nestedSettingLost, .parameterAdded, .parameterOfAnotherType:
				.somethingElseChanges
			case .valueLeftOutInOneModuleToo, .builderThatNothingCanCall:
				.unclear
			}
		}
	}

	enum Kind {
		case isRight
		case thisTreeIsWrong
		case somethingElseChanges
		case unclear
	}

	private static func kind(of truth: GraphFuzzerReleaseTruth) -> Kind {
		switch truth {
		case .right:
			.isRight
		case .thisTreeIsWrong:
			.thisTreeIsWrong
		case .somethingElseChanges:
			.somethingElseChanges
		case .unclear:
			.unclear
		}
	}

	/// A library whose screen takes what the app makes, and the app. `opensABuilderNothingCanCall` gives the app a builder of a
	/// type that takes a value no sample stands for.
	private static func fixture(opensABuilderNothingCanCall: Bool) -> GraphFuzzerFixture {
		GraphFuzzerFixture(seed: 1, swiftFileContent: ["""
		// module: FuzzFeature
		import SafeDI

		\(DifferentialValueCreationStamp.counterDeclaration(named: "S1_CreationCounter"))

		public protocol S1_Labeled {}

		@Instantiable
		public final class S1_Token: Instantiable {
			\(DifferentialValueCreationStamp.property(counterNamed: "S1_CreationCounter"))

			public init() {}
		}

		@Instantiable
		public final class S1_Badge: Instantiable {
			\(DifferentialValueCreationStamp.property(counterNamed: "S1_CreationCounter"))

			public init() {}
		}

		@Instantiable
		public final class S1_Lamp: Instantiable {
			\(DifferentialValueCreationStamp.property(counterNamed: "S1_CreationCounter"))

			public init() {}
		}

		@Instantiable
		public final class S1_Detail: Instantiable {
			\(DifferentialValueCreationStamp.property(counterNamed: "S1_CreationCounter"))

			public init(badge: S1_Badge?) {
				self.badge = badge
			}

			@Received(onlyIfAvailable: true) let badge: S1_Badge?
		}

		@Instantiable
		public final class S1_Sheet: Instantiable {
			\(DifferentialValueCreationStamp.property(counterNamed: "S1_CreationCounter"))

			public init(label: any S1_Labeled) {
				self.label = label
			}

			@Forwarded let label: any S1_Labeled
		}

		@Instantiable
		public final class S1_Screen: Instantiable {
			\(DifferentialValueCreationStamp.property(counterNamed: "S1_CreationCounter"))

			public init(badge: S1_Badge?, token: S1_Token, detailBuilder: Instantiator<S1_Detail>) {
				self.badge = badge
				self.token = token
				self.detailBuilder = detailBuilder
			}

			@Received(onlyIfAvailable: true) let badge: S1_Badge?
			@Received let token: S1_Token
			@Instantiated let detailBuilder: Instantiator<S1_Detail>
		}
		""", """
		// module: FuzzApp
		import FuzzFeature
		import SafeDI

		@Instantiable(isRoot: true, generateMock: true)
		final class S1_Root: Instantiable {
			\(DifferentialValueCreationStamp.property(counterNamed: "S1_CreationCounter"))

			init(badge: S1_Badge, token: S1_Token, screen: S1_Screen, lamp: LazilyInstantiated<S1_Lamp>\(opensABuilderNothingCanCall ? ", sheetBuilder: Instantiator<S1_Sheet>" : "")) {
				self.badge = badge
				self.token = token
				self.screen = screen
				self.lamp = lamp\(opensABuilderNothingCanCall ? "\n\t\tself.sheetBuilder = sheetBuilder" : "")
			}

			@Instantiated let badge: S1_Badge
			@Instantiated let token: S1_Token
			@Instantiated let screen: S1_Screen
			@Instantiated let lamp: LazilyInstantiated<S1_Lamp>\(opensABuilderNothingCanCall ? "\n\t@Instantiated let sheetBuilder: Instantiator<S1_Sheet>" : "")
		}
		"""])
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func truth(older: [Edit], current: [Edit], onlyWhereReversed: Bool = false, opensABuilderNothingCanCall: Bool = false) async throws -> GraphFuzzerReleaseTruth {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		return try await GraphFuzzerReleaseAcceptance.truth(
			of: fixture(opensABuilderNothingCanCall: opensABuilderNothingCanCall),
			corpus: .seam,
			older: release("older", with: older, filesToDelete: &filesToDelete),
			current: release("current", with: current, onlyWhereReversed: onlyWhereReversed, filesToDelete: &filesToDelete),
			filesToDelete: &filesToDelete,
		)
	}

	/// This tree's tool with `edits` in the code that it writes for the app. Of two modules it writes each one's code to a file
	/// of its own, and of one module a file for each type.
	private static func release(_ name: String, with edits: [Edit], onlyWhereReversed: Bool = false, filesToDelete: inout [URL]) throws -> GraphFuzzerRelease {
		func commands(_ edits: [Edit], file: String) -> String {
			(edits.map { "sed -E '\($0.program)' \"\(file)\" > \"\(file).edited\" && mv \"\(file).edited\" \"\(file)\"" } + [":"]).joined(separator: "\n")
		}
		let script = try SafeDIToolBaseComparisonTests.script("""
		"\(GraphFuzzerBaseComparison.builtTool().path)" "$@" || exit $?
		[ "$1" = generate ] || exit 0
		sources=$(tr ',' '\\n' < "$2")
		\(onlyWhereReversed ? "if printf '%s\\n' \"$sources\" | while read -r file; do grep -h -A 1 '@Instantiated let token' \"$file\"; done | grep -q 'let screen'; then exit 0; fi" : ":")
		if [ "$3" = --combined-output ]; then
		case "$4" in */FuzzApp.swift) ;; *) exit 0 ;; esac
		\(commands(edits.filter(\.isForTwoModules), file: "$4"))
		else
		file="$(dirname "$2")/Output/S1_Root+SafeDI.swift"
		\(commands(edits.filter { !$0.isForTwoModules }, file: "$file"))
		fi
		""", filesToDelete: &filesToDelete)
		return GraphFuzzerRelease(name: name, tool: .executable(script), runtimeSource: nil)
	}
}
