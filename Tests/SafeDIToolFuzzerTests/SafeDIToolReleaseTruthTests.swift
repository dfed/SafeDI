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
		let truth = try await Self.truth(older: [.leavesTheBadgeOut], current: []).name
		#expect(truth == "only-this-tree-is-right")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_isRight_whenBothReleasesCreateObjectsInAnotherOrderThanOneModule() async throws {
		let truth = try await Self.truth(older: [.leavesTheBadgeOut, .createsTheTokenFirst], current: [.createsTheTokenFirst]).name
		#expect(truth == "only-this-tree-is-right")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"), arguments: [Edit.createsTheTokenFirst, .makesATokenMore])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_isRightOnlyAsInOneModule_whenTheOlderReleaseAloneCreatesObjectsOtherwise(edit: Edit) async throws {
		let truth = try await Self.truth(older: [.leavesTheBadgeOut, edit], current: []).name
		#expect(truth == "only-this-tree-is-right passes-only-because-one-module-does-the-same")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_isRight_whenTheOlderReleaseAloneLeavesAnEscapingAttributeOut() async throws {
		let truth = try await Self.truth(older: [.leavesTheBadgeOut, .leavesEscapingOutInOneModule], current: [], adding: .closureHandedOn).name
		#expect(truth == "only-this-tree-is-right")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_isUnclear_whenTheReleasesBuildTheGraphAlike() async throws {
		#expect(try await Self.truth(older: [], current: []) == .unclear("the graph doesn’t differ when it is compared on its own"))
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_isRight_whenAnAppShowsWhatTheOlderReleaseLeavesOutOfALibrarysType() async throws {
		let truth = try await Self.truth(ofLibraryWhoseOlderRelease: "").name
		#expect(truth == "only-this-tree-is-right")
	}

	/// The app differs at one place of `badge`, the library’s type at two.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_staysRed_whenAnAppShowsOneOfTwoDifferencesOfALabel() async throws {
		let truth = try await Self.truth(ofLibraryWhoseOlderRelease: "leavesTheBadgeInTheTabOfAnApp")
		#expect(truth.name.components(separatedBy: " at probe")[0] == "unclear: the app of `S1_Root` doesn’t show the difference")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_staysRed_whenTheOlderReleaseRefusesTheAppThatHasToShowTheDifference() async throws {
		let truth = try await Self.truth(ofLibraryWhoseOlderRelease: "refusesAnApp")
		#expect(truth.name.components(separatedBy: " at probe")[0] == "unclear: the older release refuses the app of `S1_ZFinishedApp`, which can’t show the difference")
	}

	/// The graph's type lacks a badge in the older release, and its app in this tree, as in one module.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_staysRed_whenAnAppLacksTheValueInThisTreeInsteadOfTheOlderRelease() async throws {
		let truth = try await Self.truth(ofLibraryWhoseOlderRelease: "leavesTheBadgeOutOfOneModuleAlone", andThisTree: "leavesTheBadgeOutOfAnApp")
		#expect(truth.name.components(separatedBy: " at probe")[0] == "unclear: the app of `S1_Root` doesn’t show the difference")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_staysRed_whenTheAppThatTheOlderReleaseRefusesKeepsMoreAliveThanOneModule() async throws {
		let truth = try await Self.truth(ofLibraryWhoseOlderRelease: "refusesAnApp", andThisTree: "keepsTheBadgeOfAnApp")
		#expect(truth.name.components(separatedBy: ": probe")[0] == "something-else-changes: the app of `S1_ZFinishedApp`, which the older release refuses, keeps more alive than one module")
	}

	/// The app of a library whose badge the app doesn’t make has to show nothing, where nobody has it.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_isRight_whenTheAppOfNeitherReleaseCompiles() async throws {
		let truth = try await Self.truth(ofLibraryWhoseOlderRelease: "breaksAnAppWithoutTheBadge", anAppWithoutTheBadge: .doesNotCompile).name
		#expect(truth == "only-this-tree-is-right")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_staysRed_whenTheAppOfThisTreeAloneDoesNotCompile() async throws {
		let truth = try await Self.truth(ofLibraryWhoseOlderRelease: "", anAppWithoutTheBadge: .doesNotCompile)
		#expect(truth.name.components(separatedBy: ": The feature path")[0] == "unclear: the app of `S1_ZFinishedApp` can’t be compared with the truth")
	}

	/// A project in Swift 5 has an app that Swift 6 refuses, so its values count.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"), arguments: [
		(AppWithoutTheBadge.compilesInSwift5Alone, Kind.isRight),
		(.compilesInSwift5AloneAndMakesABadgeMore, .somethingElseChanges),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_isOfTheAppInSwift5_whenSwift6RefusesItOfBothReleases(app: AppWithoutTheBadge, kind: Kind) async throws {
		let truth = try await Self.truth(ofLibraryWhoseOlderRelease: "breaksAnAppWithoutTheBadge", olderAppWithoutTheBadge: .compilesInSwift5Alone, anAppWithoutTheBadge: app)
		#expect(Self.kind(of: truth) == kind, "\(truth.name)")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_staysRed_whenSwift6RefusesTheAppOfThisTreeAlone() async throws {
		let truth = try await Self.truth(ofLibraryWhoseOlderRelease: "", anAppWithoutTheBadge: .compilesInSwift5Alone)
		#expect(truth.name.components(separatedBy: ": The feature path")[0] == "unclear: the app of `S1_ZFinishedApp` can’t be compared with the truth")
	}

	/// The planted faults. The older release leaves a value out in each, a difference that the rule covers on its own.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"), arguments: Fault.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_staysRed_whenThisTreeHasAPlantedFault(fault: Fault) async throws {
		let truth = try await Self.truth(older: fault.older, current: fault.current, onlyWhereReversed: fault.isOnlyInReversedProperties, adding: fault.addition)
		#expect(Self.kind(of: truth) == fault.kind, "\(truth.name)")
	}

	/// The type with a tree of its own stands in the root’s module, and gets its badge in both releases once it has none.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_isRight_whenTheOlderReleaseAloneLeavesAValueOutOfATreeInTheRootsModule() async throws {
		let truth = try await Self.truth(ofTreeInTheRootsModuleWithoutABadgeIn: [.older]).name
		#expect(truth == "only-this-tree-is-right")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_staysRed_whenThisTreeAloneLeavesAValueOutOfATreeInTheRootsModule() async throws {
		let truth = try await Self.truth(ofTreeInTheRootsModuleWithoutABadgeIn: [.current])
		#expect(Self.kind(of: truth) == .thisTreeIsWrong, "\(truth.name)")
	}

	/// The older release hands each row of a loop the token of the first screen, where this tree and an app hand it its own
	/// screen’s. The mock’s caller makes the tokens.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_isRight_whenAMockHoldsWhatItsFinishedAppHoldsInEveryRoundOfALoop() async throws {
		let truth = try await Self.truth(ofMockOfLoopWithFault: nil).name
		#expect(truth == "only-this-tree-is-right")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"), arguments: LoopFault.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_staysRed_whenAMockDiffersFromItsFinishedAppInALaterRoundOfALoop(fault: LoopFault) async throws {
		let truth = try await Self.truth(ofMockOfLoopWithFault: fault)
		#expect(Self.kind(of: truth) == (fault == .keepsTheLampWithTheBuilder ? .somethingElseChanges : .unclear), "\(truth.name)")
	}

	/// The apps around the screen hold the right badge, and differ from the older release’s where the screen’s own mock or
	/// initializer does.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"), arguments: OwnCallFault.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_staysRed_whenALibrarysOwnMockOrInitializerHasAPlantedFault(fault: OwnCallFault) async throws {
		let truth = try await Self.truth(ofLibraryWhoseOlderRelease: "", andThisTree: fault.rawValue)
		#expect(Self.kind(of: truth) == fault.kind, "\(truth.name)")
	}

	/// The mock of an app’s own type is compared with the app that makes the type, where both are handed the same. The older
	/// release’s mock hands the row no badge, and this tree’s one of its own, not the screen’s.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_staysRed_whenTheMockOfAnAppsTypeHoldsAnotherObjectThanTheApp() async throws {
		let truth = try await Self.truth(
			ofMockOfAppsTypeWith: [
				Self.type("S1_Row", attribute: "@Instantiable", properties: [("@Received(onlyIfAvailable: true)", "badge", "S1_Badge?")]),
				Self.type("S1_Screen", attribute: "@Instantiable(generateMock: true)", properties: [("@Instantiated", "badge", "S1_Badge"), ("@Instantiated", "row", "S1_Row")]),
			],
			olderEdit: "s/S1_Row\\(badge: badge\\)/S1_Row(badge: nil)/",
			currentEdit: "s/S1_Row\\(badge: badge\\)/S1_Row(badge: S1_Badge())/",
		)
		#expect(Self.kind(of: truth) == .thisTreeIsWrong, "\(truth.name)")
	}

	/// This tree’s mock makes the screen’s detail itself, where its caller sets one. Apart from who made it, it’s the app’s.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_staysRed_whenTheMockOfAnAppsTypeIgnoresASetValue() async throws {
		let truth = try await Self.truth(
			ofMockOfAppsTypeIn: GraphFuzzerReleaseAcceptanceCorpus.crossModuleFormerTests.fixture(forSeed: 172),
			corpus: .crossModuleFormerTests,
			currentEdit: Self.ignoresTheSetDetail,
		).name
		#expect(truth == "unclear: nothing says which of the values that `S172_Screen.mock(safeDIOverrides: detail)` is handed has to stand at `S172_Screen.detail`, where the releases’ mocks differ")
	}

	/// As above, where the screen receives its detail, which an app’s root makes.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_staysRed_whenTheMockOfAnAppsTypeIgnoresASetValueThatTheTypeReceives() async throws {
		let fixture = try GraphFuzzerReleaseAcceptanceCorpus.crossModuleFormerTests.fixture(forSeed: 172)
		let truth = try await Self.truth(
			ofMockOfAppsTypeIn: GraphFuzzerFixture(seed: fixture.seed, swiftFileContent: fixture.swiftFileContent.map { $0.replacing("@Instantiated public let detail", with: "@Received public let detail") }),
			corpus: .crossModuleFormerTests,
			currentEdit: Self.ignoresTheSetDetail,
		).name
		#expect(truth.components(separatedBy: ": probe ")[0] == "unclear: `S172_Screen.mock(safeDIOverrides: detail)` holds what its caller hands it at other places than its finished app")
	}

	/// As above, where the screen is a library’s type, which an app’s root builds without the mock.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_staysRed_whenTheMockOfALibrarysTypeIgnoresASetValue() async throws {
		let library = try #require(GraphFuzzerReleaseAcceptanceCorpus.crossModuleFormerTests.fixture(forSeed: 172).swiftFileContent.first)
			.replacing("// module: FuzzApp", with: "// module: FuzzFeature")
			.replacing("@Instantiable(generateMock: true)\npublic final class S172_Screen", with: "@Instantiable(generateDependencyTree: true, generateMock: true)\npublic final class S172_Screen")
		let truth = try await Self.truth(
			ofMockOfAppsTypeIn: GraphFuzzerFixture.seamCorpusFixture(seed: 172, swiftFileContent: [library, """
			// module: FuzzApp
			import FuzzFeature
			import SafeDI

			@Instantiable(isRoot: true)
			final class S172_Root: Instantiable {
				\(DifferentialValueCreationStamp.property(counterNamed: "S172_CreationCounter"))

				init(screen: S172_Screen) {
					self.screen = screen
				}

				@Instantiated let screen: S172_Screen
			}
			"""]),
			corpus: .crossModuleFormerTests,
			currentEdit: Self.ignoresTheSetDetail,
		).name
		#expect(truth == "unclear: nothing says which of the values that `S172_Screen.mock(safeDIOverrides: detail)` is handed has to stand at `S172_Screen.detail`, where the releases’ mocks differ")
	}

	/// This tree’s mock hands the screen the two tokens that its caller sets, each in the other’s place. SafeDI can’t build a
	/// token. The screen makes both, or receives both.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"), arguments: ["@Instantiated", "@Received"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_staysRed_whenAMockSwapsTwoValuesOfItsCaller(declaration: String) async throws {
		let truth = try await Self.truth(
			ofMockOfAppsTypeIn: GraphFuzzerFixture(seed: 1, swiftFileContent: ["""
			import SafeDI

			\(DifferentialValueCreationStamp.counterDeclaration(named: "S1_CreationCounter"))

			public final class S1_Token {
				\(DifferentialValueCreationStamp.property(counterNamed: "S1_CreationCounter"))
			}

			""" + Self.type("S1_Screen", attribute: "@Instantiable(generateMock: true)", properties: [(declaration, "token", "S1_Token"), (declaration, "second", "S1_Token")])
				.replacing("import SafeDI\n", with: "")]),
			corpus: .base,
			currentEdit: "s/S1_Screen\\(token: token, second: second\\)$/S1_Screen(token: second, second: token)/",
		)
		#expect(Self.kind(of: truth) == .unclear, "\(truth.name)")
	}

	/// The older release hands a builder that the caller passes to the mock of a listed graph’s middle type a leaf of its own. In one
	/// module, an app writes out what that mock does and never calls it.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func truth_staysRed_whenNoAppCallsTheMockThatDiffers() async throws {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let tool = try GraphFuzzerBaseComparison.builtTool()
		let older = try SafeDIToolBaseComparisonTests.script("""
		"\(tool.path)" "$@" || exit $?
		[ "$1" = generate ] || exit 0
		for file in "$(dirname "$2")"/Output/*.swift; do
		sed -E '/^extension S21_Mid \\{$/,/^\\}$/s/(S21_A_Scope\\.engine_Values\\()leaf: leaf, /\\1leaf: S21_Leaf(), /' "$file" > "$file.edited" && mv "$file.edited" "$file"
		done
		""", filesToDelete: &filesToDelete)
		let truth = try await GraphFuzzerReleaseAcceptance.truth(
			of: GraphFuzzerReleaseAcceptanceCorpus.loopMatrix.fixture(forSeed: 21),
			corpus: .loopMatrix,
			older: GraphFuzzerRelease(name: "older", tool: .executable(older), runtimeSource: nil),
			current: GraphFuzzerRelease(name: "current", tool: .executable(tool), runtimeSource: nil),
			filesToDelete: &filesToDelete,
		).name
		#expect(truth == "unclear: the app of `S21_ZFinishedApp` doesn’t call `S21_Mid.__safeDI_mock(`, which differs")
	}

	// MARK: Planted faults

	/// What this tree’s code for the library’s screen alone does otherwise.
	enum OwnCallFault: String, CaseIterable {
		/// The mock, which no app calls, hands the row a badge of its own, not its caller’s.
		case mockMakesTheRowsBadge
		/// The mock hands the row a badge where its caller has none. An app that makes the badge differs from the older release’s
		/// at the same place.
		case mockMakesTheRowsBadgeWhereItsCallerHasNone
		case initializerMakesTheRowsBadge
		case initializerMakesTheRowsBadgeWhereItsCallerHasNone

		/// Whether the fault shows only where the screen receives its badge, and doesn’t make it.
		var needsACallerWithoutABadge: Bool {
			switch self {
			case .mockMakesTheRowsBadge, .initializerMakesTheRowsBadge:
				false
			case .mockMakesTheRowsBadgeWhereItsCallerHasNone, .initializerMakesTheRowsBadgeWhereItsCallerHasNone:
				true
			}
		}

		/// The fault as a `sed` program.
		var program: String {
			switch self {
			case .mockMakesTheRowsBadge:
				"/static func mock\\(/,/^    \\}$/s/S1_Row\\(badge: badge\\)/S1_Row(badge: S1_Badge())/"
			case .mockMakesTheRowsBadgeWhereItsCallerHasNone:
				"/static func mock\\(/,/^    \\}$/s/S1_Row\\(badge: badge\\)/S1_Row(badge: badge ?? S1_Badge())/"
			case .initializerMakesTheRowsBadge:
				"/convenience init\\(/,/^    \\}$/s/S1_Row\\(badge: badge\\)/S1_Row(badge: S1_Badge())/"
			case .initializerMakesTheRowsBadgeWhereItsCallerHasNone:
				"/convenience init\\(/,/^    \\}$/s/S1_Row\\(badge: badge\\)/S1_Row(badge: badge ?? S1_Badge())/"
			}
		}

		var kind: Kind {
			switch self {
			case .mockMakesTheRowsBadge, .mockMakesTheRowsBadgeWhereItsCallerHasNone:
				.unclear
			case .initializerMakesTheRowsBadge, .initializerMakesTheRowsBadgeWhereItsCallerHasNone:
				.thisTreeIsWrong
			}
		}
	}

	/// What an app that doesn’t make the badge, and its mock, do before they call the initializer.
	enum AppWithoutTheBadge: String {
		case doesNotCompile = "let count: Int = true; _ = count"
		case compilesInSwift5Alone = "let hold: @Sendable () -> Void = { _ = finishedEntry }; _ = hold"
		case compilesInSwift5AloneAndMakesABadgeMore = "let hold: @Sendable () -> Void = { _ = finishedEntry }; _ = hold; _ = S1_Badge()"
	}

	/// What this tree’s mock does otherwise in each round of a loop after the first.
	enum LoopFault: CaseIterable {
		/// It makes a token that nothing holds.
		case makesATokenMore
		/// The row gets a token of its own, not its screen’s.
		case makesTheRowsOwnToken
		/// The screen gets the first screen’s.
		case handsOnTheFirstToken
		case keepsTheLampWithTheBuilder

		/// The fault as a `sed` program.
		var program: String {
			switch self {
			case .makesATokenMore:
				"s/^( +)let token = __safeDI_token_S1_Token\\(\\)$/&; _ = __safeDI_token_S1_Token()/"
			case .makesTheRowsOwnToken:
				"s/__safeDI_rowBuilder\\(token: token,/__safeDI_rowBuilder(token: __safeDI_token_S1_Token(),/"
			case .handsOnTheFirstToken:
				"s/^( +)let token = __safeDI_token_S1_Token\\(\\)$/\\1let token = token_S1_Token/"
			case .keepsTheLampWithTheBuilder:
				"s/(__safeDI_rowBuilder\\(token: token_S1_Token, .*\\))$/withExtendedLifetime(lamp) { \\1 }/"
			}
		}
	}

	/// A change that a script makes to the file that the tool writes for the app.
	enum Edit {
		/// The screen gets no badge in the app of two modules.
		case leavesTheBadgeOut
		/// Nor in the same app in one module.
		case leavesTheBadgeOutInOneModule
		case createsTheTokenFirst
		case makesATokenMore
		case makesTheScreensOwnToken
		case makesTheScreensOwnTokenInOneModule
		/// Before every other object.
		case makesTheScreensOwnTokenFirst
		case makesTheLampAtOnce
		case keepsTheTokenWithTheBuilder
		case keepsTheTokenWithTheBuilderInOneModule
		case drawsAWarning
		case mockTakesACount
		case mockTakesACountAsText
		case mockTakesNoBadge
		case leavesEscapingOutInOneModule
		case doesNotCompileInOneModule

		/// The edit as a `sed` program.
		var program: String {
			switch self {
			case .leavesTheBadgeOut, .leavesTheBadgeOutInOneModule:
				"1,/S1_Screen\\(badge: badge/s/S1_Screen\\(badge: badge/S1_Screen(badge: nil/"
			case .createsTheTokenFirst:
				"s/let badge = S1_Badge\\(\\)$/let swapped/; s/let token = S1_Token\\(\\)$/let badge = S1_Badge()/; s/let swapped$/let token = S1_Token()/"
			case .makesATokenMore:
				"s/^( +)let token = S1_Token\\(\\)$/&; _ = S1_Token()/"
			case .makesTheScreensOwnToken, .makesTheScreensOwnTokenInOneModule:
				"1,/, token: token, detailBuilder/s/, token: token, detailBuilder/, token: S1_Token(), detailBuilder/"
			case .makesTheScreensOwnTokenFirst:
				"1,/let badge = S1_Badge\\(\\)$/s/let badge = S1_Badge\\(\\)$/let ownToken = S1_Token(); &/; 1,/, token: token, detailBuilder/s/, token: token, detailBuilder/, token: ownToken, detailBuilder/"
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
			case .leavesEscapingOutInOneModule:
				"s/tap: @escaping /tap: /g"
			case .doesNotCompileInOneModule:
				"s/^( +)let token = S1_Token\\(\\)$/&; let count: Int = true/"
			case .mockTakesNoBadge:
				"s/^            badge: \\(\\(\\) -> S1_Badge\\)\\? = nil,$//; s/^                badge: badge,$/                badge: nil,/"
			}
		}

		var isForTwoModules: Bool {
			![.leavesTheBadgeOutInOneModule, .makesTheScreensOwnTokenInOneModule, .keepsTheTokenWithTheBuilderInOneModule, .leavesEscapingOutInOneModule, .doesNotCompileInOneModule].contains(self)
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
		/// The older release doesn’t make the object at all.
		case newObjectMadeEarlier
		/// The older release’s app in one module lacks an `@escaping`, and holds another value than this tree’s.
		case repairedOlderCodeThatDisagrees
		case olderCodeThatDoesNotCompileForAnotherReasonToo

		var older: [Edit] {
			switch self {
			case .parameterOfAnotherType:
				[.leavesTheBadgeOut, .mockTakesACount]
			case .valueLeftOut, .valueLeftOutInOneModuleToo, .valueLeftOutInTheReversedOrderAlone:
				[.makesTheScreensOwnToken]
			case .objectMadeOnceMore, .ownObjectInPlaceOfTheSharedOne, .otherCreationOrder, .lazyValueMadeAtOnce, .moreKeptAlive, .moreKeptAliveInOneModuleToo, .newWarning, .nestedSettingLost, .parameterAdded, .builderThatNothingCanCall:
				[.leavesTheBadgeOut]
			case .newObjectMadeEarlier:
				[.makesTheScreensOwnTokenInOneModule]
			case .repairedOlderCodeThatDisagrees:
				[.makesTheScreensOwnToken, .leavesTheBadgeOutInOneModule, .leavesEscapingOutInOneModule]
			case .olderCodeThatDoesNotCompileForAnotherReasonToo:
				[.leavesTheBadgeOut, .leavesEscapingOutInOneModule, .doesNotCompileInOneModule]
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
			case .newObjectMadeEarlier:
				[.makesTheScreensOwnTokenFirst, .makesTheScreensOwnTokenInOneModule]
			case .builderThatNothingCanCall, .repairedOlderCodeThatDisagrees, .olderCodeThatDoesNotCompileForAnotherReasonToo:
				[]
			}
		}

		var isOnlyInReversedProperties: Bool {
			self == .valueLeftOutInTheReversedOrderAlone
		}

		var addition: Addition? {
			switch self {
			case .builderThatNothingCanCall:
				.builderNothingCanCall
			case .repairedOlderCodeThatDisagrees, .olderCodeThatDoesNotCompileForAnotherReasonToo:
				.closureHandedOn
			case .valueLeftOut, .valueLeftOutInOneModuleToo, .valueLeftOutInTheReversedOrderAlone, .objectMadeOnceMore, .ownObjectInPlaceOfTheSharedOne, .otherCreationOrder, .lazyValueMadeAtOnce, .moreKeptAlive, .moreKeptAliveInOneModuleToo, .newWarning, .nestedSettingLost, .parameterAdded, .parameterOfAnotherType, .newObjectMadeEarlier:
				nil
			}
		}

		var kind: Kind {
			switch self {
			case .valueLeftOut, .valueLeftOutInTheReversedOrderAlone, .ownObjectInPlaceOfTheSharedOne, .lazyValueMadeAtOnce:
				.thisTreeIsWrong
			case .objectMadeOnceMore, .otherCreationOrder, .moreKeptAlive, .moreKeptAliveInOneModuleToo, .newWarning, .nestedSettingLost, .parameterAdded, .parameterOfAnotherType, .newObjectMadeEarlier:
				.somethingElseChanges
			case .valueLeftOutInOneModuleToo, .builderThatNothingCanCall, .repairedOlderCodeThatDisagrees, .olderCodeThatDoesNotCompileForAnotherReasonToo:
				.unclear
			}
		}
	}

	/// What else the app’s root opens.
	enum Addition {
		/// A builder of a type that takes a value no sample stands for.
		case builderNothingCanCall
		/// A builder of a type that takes a closure, and opens another that receives it.
		case closureHandedOn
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

	/// A library whose screen takes what the app makes, and the app.
	private static func fixture(adding addition: Addition?) -> GraphFuzzerFixture {
		let addedBuilderType: String? = switch addition {
		case .builderNothingCanCall:
			"Instantiator<S1_Sheet>"
		case .closureHandedOn:
			"Instantiator<S1_Form>"
		case nil:
			nil
		}
		return GraphFuzzerFixture(seed: 1, swiftFileContent: ["""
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

		public typealias S1_Handler = () -> Void

		@Instantiable
		public final class S1_Button: Instantiable {
			\(DifferentialValueCreationStamp.property(counterNamed: "S1_CreationCounter"))

			public init(tap: @escaping S1_Handler) {
				self.tap = tap
			}

			@Received let tap: S1_Handler
		}

		@Instantiable
		public final class S1_Form: Instantiable {
			\(DifferentialValueCreationStamp.property(counterNamed: "S1_CreationCounter"))

			public init(tap: @escaping S1_Handler, buttonBuilder: Instantiator<S1_Button>) {
				self.tap = tap
				self.buttonBuilder = buttonBuilder
			}

			@Forwarded let tap: S1_Handler
			@Instantiated let buttonBuilder: Instantiator<S1_Button>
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

			init(badge: S1_Badge, token: S1_Token, screen: S1_Screen, lamp: LazilyInstantiated<S1_Lamp>\(addedBuilderType.map { ", addedBuilder: \($0)" } ?? "")) {
				self.badge = badge
				self.token = token
				self.screen = screen
				self.lamp = lamp\(addedBuilderType == nil ? "" : "\n\t\tself.addedBuilder = addedBuilder")
			}

			@Instantiated let badge: S1_Badge
			@Instantiated let token: S1_Token
			@Instantiated let screen: S1_Screen
			@Instantiated let lamp: LazilyInstantiated<S1_Lamp>\(addedBuilderType.map { "\n\t@Instantiated let addedBuilder: \($0)" } ?? "")
		}
		"""])
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func truth(older: [Edit], current: [Edit], onlyWhereReversed: Bool = false, adding addition: Addition? = nil) async throws -> GraphFuzzerReleaseTruth {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		return try await GraphFuzzerReleaseAcceptance.truth(
			of: fixture(adding: addition),
			corpus: .seam,
			older: release("older", with: older, filesToDelete: &filesToDelete),
			current: release("current", with: current, onlyWhereReversed: onlyWhereReversed, filesToDelete: &filesToDelete),
			filesToDelete: &filesToDelete,
		)
	}

	/// What the truth says of a library’s screen with a mock, whose row and tab the older release hands no badge.
	/// - Parameters:
	///   - change: What the older release does otherwise for the app that the fuzzer writes around the screen.
	///   - breaksAnAppWithoutTheBadge: Whether this tree’s code for that app doesn’t compile where its root makes no badge.
	///   - currentChange: What this tree does otherwise for that app.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func truth(ofLibraryWhoseOlderRelease change: String, olderAppWithoutTheBadge: AppWithoutTheBadge = .doesNotCompile, anAppWithoutTheBadge: AppWithoutTheBadge? = nil, andThisTree currentChange: String = "") async throws -> GraphFuzzerReleaseTruth {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		// Only an app without a badge, or its mock, calls its root's initializer so.
		func edit(_ app: AppWithoutTheBadge) -> String {
			"sed -E 's/^( +)(self.init|return S1_ZFinishedApp)\\(finishedEntry: finishedEntry\\)$/\\1\(app.rawValue); \\2(finishedEntry: finishedEntry)/' \"$4\" > \"$4.edited\" && mv \"$4.edited\" \"$4\""
		}
		let holdsAnApp = #"holdsAnApp() { { tr ',' '\n' < "$1"; echo; } | grep . | while read -r file; do grep -h S1_ZFinishedApp "$file"; done | grep -q .; }"#
		let leaveTheBadgeOut = "s/S1_Row\\(badge: badge\\)/S1_Row(badge: nil)/; s/S1_Tab\\(badge: badge\\)/S1_Tab(badge: nil)/"
		let leaveTheBadgeOutInOneModule = "for file in \"$(dirname \"$2\")\"/Output/*.swift; do sed -E '\(leaveTheBadgeOut)' \"$file\" > \"$file.edited\" && mv \"$file.edited\" \"$file\"; done"
		// The library's code is written before the tool meets the app's file. The app is built in one module first, which the
		// script notes.
		let older = try SafeDIToolBaseComparisonTests.script("""
		tool="\(GraphFuzzerBaseComparison.builtTool().path)"
		[ "$1" = generate ] || exec "$tool" "$@"
		\(holdsAnApp)
		if [ "$3" != --combined-output ]; then
		holdsAnApp "$2" && touch "$0.app"
		"$tool" "$@" || exit $?
		if [ "\(change)" = leavesTheBadgeOutOfOneModuleAlone ]; then \(leaveTheBadgeOutInOneModule); fi
		exit 0
		fi
		program='\(leaveTheBadgeOut)'
		case "\(change)" in
		refusesAnApp) if holdsAnApp "$2"; then echo "error: refused" >&2; exit 1; fi ;;
		leavesTheBadgeOutOfOneModuleAlone) [ ! -e "$0.app" ] || program='' ;;
		leavesTheBadgeInTheTabOfAnApp) [ ! -e "$0.app" ] || program='s/S1_Row\\(badge: badge\\)/S1_Row(badge: nil)/' ;;
		esac
		"$tool" "$@" || exit $?
		sed -E "$program" "$4" > "$4.edited" && mv "$4.edited" "$4"
		if [ "\(change)" = breaksAnAppWithoutTheBadge ]; then \(edit(olderAppWithoutTheBadge)); fi
		""", filesToDelete: &filesToDelete)
		filesToDelete.append(older.appendingPathExtension("app"))
		let current = try SafeDIToolBaseComparisonTests.script("""
		"\(GraphFuzzerBaseComparison.builtTool().path)" "$@" || exit $?
		[ "$1" = generate ] || exit 0
		if [ "$3" != --combined-output ]; then
		\(holdsAnApp)
		holdsAnApp "$2" && touch "$0.app"
		if [ "\(currentChange)" = leavesTheBadgeOutOfAnApp ]; then \(leaveTheBadgeOutInOneModule); fi
		exit 0
		fi
		case "$4" in
		*/FuzzFeature.swift) sed -E '\(OwnCallFault(rawValue: currentChange)?.program ?? "")' "$4" > "$4.edited" && mv "$4.edited" "$4" ;;
		esac
		if [ -e "$0.app" ]; then
		case "\(currentChange)" in
		leavesTheBadgeOutOfAnApp) program='\(leaveTheBadgeOut)' ;;
		keepsTheBadgeOfAnApp) program='s/Instantiator<S1_Detail>\\(__safeDI_detailBuilder\\)/Instantiator<S1_Detail> { withExtendedLifetime(badge) { __safeDI_detailBuilder() } }/; s/^( +)(__safeDI_detailBuilder\\(safeDIBuilder: .*\\))$/\\1withExtendedLifetime(badge) { \\2 }/' ;;
		*) program='' ;;
		esac
		sed -E "$program" "$4" > "$4.edited" && mv "$4.edited" "$4"
		fi
		\(anAppWithoutTheBadge.map(edit) ?? ":")
		""", filesToDelete: &filesToDelete)
		filesToDelete.append(current.appendingPathExtension("app"))
		return try await GraphFuzzerReleaseAcceptance.truth(
			of: libraryFixture(screenMakesTheBadge: OwnCallFault(rawValue: currentChange)?.needsACallerWithoutABadge != true),
			corpus: .seam,
			older: GraphFuzzerRelease(name: "older", tool: .executable(older), runtimeSource: nil),
			current: GraphFuzzerRelease(name: "current", tool: .executable(current), runtimeSource: nil),
			filesToDelete: &filesToDelete,
		)
	}

	private enum ReleaseName: String {
		case older
		case current
	}

	/// What the truth says of a root and a tab with a tree of its own in one module, where `releases` hand the tab no badge.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func truth(ofTreeInTheRootsModuleWithoutABadgeIn releases: [ReleaseName]) async throws -> GraphFuzzerReleaseTruth {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		func release(_ name: ReleaseName) throws -> GraphFuzzerRelease {
			try GraphFuzzerRelease(name: name.rawValue, tool: .executable(SafeDIToolBaseComparisonTests.script("""
			"\(GraphFuzzerBaseComparison.builtTool().path)" "$@" || exit $?
			[ "$1" = generate ] || exit 0
			for file in "$(dirname "$2")"/Output/*.swift; do
			sed -E '\(releases.contains(name) ? "s/S1_Tab\\(__safeDI_badge: badge\\)/S1_Tab(__safeDI_badge: nil)/" : "")' "$file" > "$file.edited" && mv "$file.edited" "$file"
			done
			""", filesToDelete: &filesToDelete)), runtimeSource: nil)
		}
		func type(_ name: String, attribute: String, properties: [(declaration: String, label: String, type: String)]) -> String {
			"""
			\(attribute)
			public final class \(name): Instantiable {
				\(DifferentialValueCreationStamp.property(counterNamed: "S1_CreationCounter"))

				public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "\t\tself.\($0.label) = \($0.label)" }.joined(separator: "\n"))
				}

			\(properties.map { "\t\($0.declaration) let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}
			"""
		}
		let fixture = GraphFuzzerFixture(seed: 1, swiftFileContent: [
			"import SafeDI\n\n\(DifferentialValueCreationStamp.counterDeclaration(named: "S1_CreationCounter"))\n\n" + type("S1_Badge", attribute: "@Instantiable", properties: []),
			"import SafeDI\n\n" + type("S1_Detail", attribute: "@Instantiable", properties: []),
			"import SafeDI\n\n" + type("S1_Tab", attribute: "@Instantiable(generateDependencyTree: true)", properties: [("@Received(onlyIfAvailable: true)", "badge", "S1_Badge?"), ("@Instantiated", "detail", "S1_Detail")]),
			"import SafeDI\n\n" + type("S1_Root", attribute: "@Instantiable(isRoot: true)", properties: [("@Instantiated", "badge", "S1_Badge"), ("@Instantiated", "tab", "S1_Tab")]),
		])
		return try await GraphFuzzerReleaseAcceptance.truth(
			of: fixture,
			corpus: .seam,
			older: release(.older),
			current: release(.current),
			filesToDelete: &filesToDelete,
		)
	}

	/// What the truth says of the mock of a screen in a loop, whose later rows the older release hands the first screen’s token.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func truth(ofMockOfLoopWithFault fault: LoopFault?) async throws -> GraphFuzzerReleaseTruth {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		/// This tree’s tool with `program` in the screen’s mock, whose caller makes the tokens. An app makes them itself.
		func release(_ name: String, program: String) throws -> GraphFuzzerRelease {
			try GraphFuzzerRelease(name: name, tool: .executable(SafeDIToolBaseComparisonTests.script("""
			"\(GraphFuzzerBaseComparison.builtTool().path)" "$@" || exit $?
			[ "$1" = generate ] || exit 0
			for file in "$(dirname "$2")"/Output/*.swift; do
			sed -E -e '/let token_S1_Token = __safeDI_token_S1_Token/,/^    \\}$/{' -e '\(program)' -e '}' "$file" > "$file.edited" && mv "$file.edited" "$file"
			done
			""", filesToDelete: &filesToDelete)), runtimeSource: nil)
		}
		return try await GraphFuzzerReleaseAcceptance.truth(
			of: loopFixture(holdsALamp: fault == .keepsTheLampWithTheBuilder),
			corpus: .base,
			older: release("older", program: "s/S1_Row\\(screenBuilder: screenBuilder, token: token\\)/S1_Row(screenBuilder: screenBuilder, token: token_S1_Token)/"),
			current: release("current", program: fault?.program ?? ""),
			filesToDelete: &filesToDelete,
		)
	}

	/// A screen and a row that open each other. SafeDI can’t build the token that each screen makes.
	/// - Parameter holdsALamp: Whether a screen also makes a lamp, which its row doesn’t get. A mock takes the token before it makes one, so it
	///   builds what an app does only where the lamp comes second.
	private static func loopFixture(holdsALamp: Bool) -> GraphFuzzerFixture {
		GraphFuzzerFixture(seed: 1, swiftFileContent: ["""
		import SafeDI

		\(DifferentialValueCreationStamp.counterDeclaration(named: "S1_CreationCounter"))

		public final class S1_Token: Sendable {
			\(DifferentialValueCreationStamp.property(counterNamed: "S1_CreationCounter"))
		}

		@Instantiable(generateMock: true)
		public final class S1_Screen: Instantiable, Sendable {
			\(DifferentialValueCreationStamp.property(counterNamed: "S1_CreationCounter"))

			public init(token: S1_Token, \(holdsALamp ? "lamp: S1_Lamp, " : "")rowBuilder: SendableInstantiator<S1_Row>) {
				self.token = token
				self.rowBuilder = rowBuilder\(holdsALamp ? "\n\t\tself.lamp = lamp" : "")
			}

			@Instantiated let token: S1_Token\(holdsALamp ? "\n\t@Instantiated let lamp: S1_Lamp" : "")
			@Instantiated let rowBuilder: SendableInstantiator<S1_Row>
		}
		""", """
		import SafeDI

		@Instantiable(generateMock: true)
		public final class S1_Row: Instantiable, Sendable {
			\(DifferentialValueCreationStamp.property(counterNamed: "S1_CreationCounter"))

			public init(screenBuilder: SendableInstantiator<S1_Screen>, token: S1_Token?) {
				self.screenBuilder = screenBuilder
				self.token = token
			}

			@Instantiated let screenBuilder: SendableInstantiator<S1_Screen>
			@Received(onlyIfAvailable: true) let token: S1_Token?
		}
		"""] + (holdsALamp ? ["""
		import SafeDI

		@Instantiable(generateMock: true)
		public final class S1_Lamp: Instantiable, Sendable {
			\(DifferentialValueCreationStamp.property(counterNamed: "S1_CreationCounter"))

			public init() {}
		}
		"""] : []))
	}

	/// What a mock does that makes the screen’s detail itself, as a `sed` program.
	private static let ignoresTheSetDetail = "s/if let safeDIBuilder = safeDIOverrides\\.detail \\{ safeDIBuilder\\(\\) \\} else \\{ S172_Detail\\(\\) \\}/S172_Detail()/"

	private typealias Property = (declaration: String, label: String, type: String)

	private static func type(_ name: String, attribute: String, properties: [Property]) -> String {
		"""
		import SafeDI

		\(attribute)
		public final class \(name): Instantiable {
			\(DifferentialValueCreationStamp.property(counterNamed: "S1_CreationCounter"))

			public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(properties.map { "\t\tself.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			}

		\(properties.map { "\t\($0.declaration) let \($0.label): \($0.type)" }.joined(separator: "\n"))
		}
		"""
	}

	/// What the rule says of an app in one module whose root holds a screen, where each release’s mocks have an edit.
	/// - Parameter types: The types beside `S1_Badge` and the root.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func truth(ofMockOfAppsTypeWith types: [String], olderEdit: String = "", currentEdit: String) async throws -> GraphFuzzerReleaseTruth {
		try await truth(
			ofMockOfAppsTypeIn: GraphFuzzerFixture(seed: 1, swiftFileContent: [
				type("S1_Badge", attribute: "@Instantiable", properties: []) + "\n\n" + DifferentialValueCreationStamp.counterDeclaration(named: "S1_CreationCounter"),
			] + types + [
				type("S1_Root", attribute: "@Instantiable(isRoot: true)", properties: [("@Instantiated", "screen", "S1_Screen")]),
			]),
			corpus: .base,
			olderEdit: olderEdit,
			currentEdit: currentEdit,
		)
	}

	/// What the rule says of `fixture` in one module, where each release’s mocks have an edit.
	/// - Parameters:
	///   - olderEdit: What the older release’s mocks do otherwise, as a `sed` program.
	///   - currentEdit: What this tree’s do.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func truth(ofMockOfAppsTypeIn fixture: GraphFuzzerFixture, corpus: GraphFuzzerReleaseAcceptanceCorpus, olderEdit: String = "", currentEdit: String) async throws -> GraphFuzzerReleaseTruth {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		func release(_ name: String, edit: String) throws -> GraphFuzzerRelease {
			try GraphFuzzerRelease(name: name, tool: .executable(SafeDIToolBaseComparisonTests.script("""
			"\(GraphFuzzerBaseComparison.builtTool().path)" "$@" || exit $?
			[ "$1" = generate ] || exit 0
			for file in "$(dirname "$2")"/Output/*.swift "$4"; do
			case "$file" in *.swift) [ -f "$file" ] || continue ;; *) continue ;; esac
			sed -E '/static func mock\\(/,/^    \\}$/{\(edit)
			}' "$file" > "$file.edited" && mv "$file.edited" "$file"
			done
			""", filesToDelete: &filesToDelete)), runtimeSource: nil)
		}
		return try await GraphFuzzerReleaseAcceptance.truth(
			of: fixture,
			corpus: corpus,
			older: release("older", edit: olderEdit),
			current: release("current", edit: currentEdit),
			filesToDelete: &filesToDelete,
		)
	}

	private static func libraryFixture(screenMakesTheBadge: Bool) -> GraphFuzzerFixture {
		GraphFuzzerFixture.seamCorpusFixture(seed: 1, swiftFileContent: ["""
		// module: FuzzFeature
		import SafeDI

		\(DifferentialValueCreationStamp.counterDeclaration(named: "S1_CreationCounter"))

		@Instantiable
		public final class S1_Badge: Instantiable {
			\(DifferentialValueCreationStamp.property(counterNamed: "S1_CreationCounter"))

			public init() {}
		}

		@Instantiable
		public final class S1_Detail: Instantiable {
			\(DifferentialValueCreationStamp.property(counterNamed: "S1_CreationCounter"))

			public init() {}
		}

		@Instantiable
		public final class S1_Row: Instantiable {
			\(DifferentialValueCreationStamp.property(counterNamed: "S1_CreationCounter"))

			public init(badge: S1_Badge?) {
				self.badge = badge
			}

			@Received(onlyIfAvailable: true) let badge: S1_Badge?
		}

		@Instantiable
		public final class S1_Tab: Instantiable {
			\(DifferentialValueCreationStamp.property(counterNamed: "S1_CreationCounter"))

			public init(badge: S1_Badge?) {
				self.badge = badge
			}

			@Received(onlyIfAvailable: true) let badge: S1_Badge?
		}

		@Instantiable(generateDependencyTree: true, generateMock: true)
		public final class S1_Screen: Instantiable {
			\(DifferentialValueCreationStamp.property(counterNamed: "S1_CreationCounter"))

			public init(badge: S1_Badge\(screenMakesTheBadge ? "" : "?"), row: S1_Row, tab: S1_Tab, detailBuilder: Instantiator<S1_Detail>) {
				self.badge = badge
				self.row = row
				self.tab = tab
				self.detailBuilder = detailBuilder
			}

			\(screenMakesTheBadge ? "@Instantiated let badge: S1_Badge" : "@Received(onlyIfAvailable: true) let badge: S1_Badge?")
			@Instantiated let row: S1_Row
			@Instantiated let tab: S1_Tab
			@Instantiated let detailBuilder: Instantiator<S1_Detail>
		}
		""", """
		// module: FuzzApp
		import FuzzFeature
		import SafeDI

		@Instantiable(isRoot: true)
		final class S1_Root: Instantiable {
			\(DifferentialValueCreationStamp.property(counterNamed: "S1_CreationCounter"))

			init(screen: S1_Screen) {
				self.screen = screen
			}

			@Instantiated let screen: S1_Screen
		}
		"""])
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
