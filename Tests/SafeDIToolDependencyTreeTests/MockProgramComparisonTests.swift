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
import SafeDIToolTestSupport
import Testing
@testable import SafeDICore

/// The comparator of a root's two mock texts (`MockProgramComparison`), on texts the graph fuzzer's corpora generated:
/// the records' mock and the walk's of one root, then each with one edit of the kinds the oracles must catch.
struct MockProgramComparisonTests {
	// MARK: Size bound

	@Test
	func judgment_runsTheProof_whenWalkIsWithinTheBound() {
		#expect(MockProofSizeBound.judgment(walkByteCount: MockProofSizeBound.largestWalkByteCount, testName: "anyTest()") == .runs)
	}

	@Test
	func judgment_skipsTheProof_whenTestTheBoundNamesHasWalkAboveIt() {
		for testName in MockProofSizeBound.testsSkippingWalksAboveBound {
			#expect(MockProofSizeBound.judgment(walkByteCount: MockProofSizeBound.largestWalkByteCount + 1, testName: testName) == .skips)
		}
	}

	@Test
	func judgment_fails_whenTestTheBoundDoesNotNameHasWalkAboveIt() {
		// A corpus run, or any fixture whose walk grows past the bound, fails rather than skipping the proof.
		#expect(MockProofSizeBound.judgment(walkByteCount: MockProofSizeBound.largestWalkByteCount + 1, testName: "longRun()") == .failsUnlisted("the mock proof skips a walk of 1048577 bytes, above its bound of 1048576, only in a test MockProofSizeBound names, not in longRun()"))
		#expect(MockProofSizeBound.judgment(walkByteCount: MockProofSizeBound.largestWalkByteCount + 1, testName: nil) == .failsUnlisted("the mock proof skips a walk of 1048577 bytes, above its bound of 1048576, only in a test MockProofSizeBound names, not in a run no test names"))
	}

	// MARK: Equal

	@Test
	func compare_isEqual_whenRecordsHandTheConfigurationTheWalkCaptures() {
		#expect(MockProgramComparison.compare(records: (Self.ifAvailableRecords, []), walk: (Self.ifAvailableWalk, [])) == .equal)
	}

	@Test
	func compare_isEqual_whenRecordsCallHomesTheWalkNests() {
		#expect(MockProgramComparison.compare(records: (Self.actorStoreRecords, Self.actorStoreHomes), walk: (Self.actorStoreWalk, [])) == .equal)
	}

	@Test
	func compare_isEqual_whenAHomeIsDeclaredTwiceAlike() {
		#expect(MockProgramComparison.compare(records: (Self.actorStoreRecords, Self.actorStoreHomes + [Self.actorStoreHomes[0]]), walk: (Self.actorStoreWalk, [])) == .equal)
	}

	@Test
	func compare_isEqual_whenANestedFunctionsLetReadsTheOuterValueItShadows() {
		let token = "let ifAvailableToken = if let safeDIBuilder = safeDIOverrides.ifAvailableScreen.ifAvailableToken { safeDIBuilder() } else { S3201_AnyIfAvailableToken(S3201_IfAvailableToken()) }"
		let shadowing = "\(token)\n            func __safeDI_shadowingToken() -> S3201_AnyIfAvailableToken {\n                let ifAvailableToken: S3201_AnyIfAvailableToken = ifAvailableToken\n                return ifAvailableToken\n            }\n            let shadowedToken = __safeDI_shadowingToken()"
		let walk = Self.edited(Self.ifAvailableWalk, replacing: token, with: shadowing)
		#expect(MockProgramComparison.compare(records: (Self.ifAvailableRecords, []), walk: (walk, [])) == .equal)
	}

	/// FAULT 0447's shape: a configuration made fresh reads its field's default, which names a static member of the
	/// type the configuration's struct is nested in. The run reads field defaults by the field's name.
	@Test
	func compare_isEqual_whenAFieldDefaultNamesAStaticMemberOfTheRoot() {
		func labeled(_ text: String) -> String {
			let declared = Self.edited(text, replacing: "ifAvailableScreen: S3201_IfAvailableScreen.SafeDIMockConfiguration = .init()\n        ) {", with: "ifAvailableScreen: S3201_IfAvailableScreen.SafeDIMockConfiguration = .init(),\n            label: String = mockLabel\n        ) {")
			return Self.edited(declared, replacing: "S3201_IfAvailableRoot(ifAvailableScreen: ifAvailableScreen)", with: "S3201_IfAvailableRoot(ifAvailableScreen: ifAvailableScreen, label: S3201_IfAvailableScreen.SafeDIMockConfiguration().label)")
		}
		#expect(MockProgramComparison.compare(records: (labeled(Self.ifAvailableRecords), []), walk: (labeled(Self.ifAvailableWalk), [])) == .equal)
	}

	@Test
	func compareWithProduction_isEqual_whenTheMockWithNoOverrideBuildsInProductionsOrder() {
		#expect(MockProgramComparison.compareWithProduction(records: (Self.ifAvailableRecords, []), production: Self.ifAvailableProduction) == .equal)
	}

	@Test
	func compareWithProduction_isEqual_whenOverridesAreCheckedBeforeEachConstruction() {
		#expect(MockProgramComparison.compareWithProduction(records: (Self.siblingsRecords, []), production: Self.siblingsProduction) == .equal)
	}

	@Test
	func compareWithProduction_isDifferent_whenProductionBuildsTwoSiblingsInTheOtherOrder() {
		let production = Self.edited(Self.siblingsProduction, replacing: "let log = S9001_Log()\n        let session = S9001_Session()", with: "let session = S9001_Session()\n        let log = S9001_Log()")
		#expect(Self.isDifferent(MockProgramComparison.compareWithProduction(records: (Self.siblingsRecords, []), production: production)))
	}

	@Test
	func compareWithProduction_isHarnessFault_whenProductionsInitializerDoesNotEndInSelfInit() {
		let production = Self.edited(Self.siblingsProduction, replacing: "self.init(log: log, session: session)", with: "_ = (log, session)")
		guard case .harnessFault = MockProgramComparison.compareWithProduction(records: (Self.siblingsRecords, []), production: production) else {
			Issue.record("a production initializer that does not end in self.init(…) is a harness fault")
			return
		}
	}

	@Test
	func productionTwin_addsIsRootFirst_whenTheRootsInstantiableTakesArguments() {
		let source = "@Instantiable(generateMock: true)\npublic final class Root: Instantiable {}\n@Instantiable(generateMock: true)\npublic final class Leaf: Instantiable {}"
		#expect(MockProductionTwin.sources(["import SafeDI", source], makingRoot: "Root") == ["import SafeDI", "@Instantiable(isRoot: true, generateMock: true)\npublic final class Root: Instantiable {}\n@Instantiable(generateMock: true)\npublic final class Leaf: Instantiable {}"])
	}

	@Test
	func productionTwin_addsAnArgumentList_whenTheRootsInstantiableTakesNone() {
		#expect(MockProductionTwin.sources(["@Instantiable\nstruct Root: Instantiable {}"], makingRoot: "Root") == ["@Instantiable(isRoot: true)\nstruct Root: Instantiable {}"])
	}

	@Test
	func productionTwin_isNil_whenTheRootIsAlreadyAProductionRoot() {
		#expect(MockProductionTwin.sources(["@Instantiable(isRoot: true, generateMock: true)\nstruct Root: Instantiable {}"], makingRoot: "Root") == nil)
	}

	@Test
	func productionTwin_isNil_whenNoInstantiableDeclaresTheRoot() {
		#expect(MockProductionTwin.sources(["@Instantiable\nstruct Other: Instantiable {}"], makingRoot: "Root") == nil)
	}

	@Test
	func compareProduction_isEqual_whenTheSameFilesAreComparedWithThemselves() {
		let verdicts = MockProgramComparison.compareProduction(first: Self.seamProduction, second: Self.seamProduction)
		#expect(verdicts.map(\.root) == ["DefaultUserService.init()", "Root.init()"])
		#expect(verdicts.map(\.verdict) == [.equal, .equal])
	}

	@Test
	func compareProduction_isEqual_whenASeamsCarrierAndInitializerChangeShapeAlike() {
		// A release whose carrier is another generated type, made by its name with a field of another name: the seam's
		// initializer and its caller change together, and the program each root runs is the same.
		var feature = Self.edited(Self.seamProduction[0], replacing: "__safeDI_UserServiceCarrier<__safeDI_Built> {\n        public let userService: () -> __safeDI_Built\n\n        public init(userService: @escaping () -> __safeDI_Built) {\n            self.userService = userService", with: "__safeDI_UserServiceClosures<__safeDI_Built> {\n        public let build: () -> __safeDI_Built\n\n        public init(build: @escaping () -> __safeDI_Built) {\n            self.build = build")
		feature = Self.edited(feature, replacing: "public convenience init(__safeDI_userServiceBuilder: __safeDI_UserServiceCarrier<any UserService>) {\n        let userService: any UserService = __safeDI_userServiceBuilder.userService()", with: "public convenience init(__safeDI_userServiceClosures: __safeDI_UserServiceClosures<any UserService>) {\n        let userService: any UserService = __safeDI_userServiceClosures.build()")
		var app = Self.edited(Self.seamProduction[2], replacing: "func __safeDI_userServiceBuilder_Service() -> Service.__safeDI_UserServiceCarrier<any UserService> {\n            .init(userService: { __safeDI_userServiceBuilder_Service_userService() })", with: "func __safeDI_userServiceBuilder_Service() -> Service.__safeDI_UserServiceClosures<any UserService> {\n            Service.__safeDI_UserServiceClosures<any UserService>(build: { __safeDI_userServiceBuilder_Service_userService() })")
		app = Self.edited(app, replacing: "return Service(__safeDI_userServiceBuilder: __safeDI_userServiceBuilder_Service())", with: "return Service(__safeDI_userServiceClosures: __safeDI_userServiceBuilder_Service())")
		let verdicts = MockProgramComparison.compareProduction(first: Self.seamProduction, second: [feature, Self.seamProduction[1], app])
		#expect(verdicts.map(\.verdict) == [.equal, .equal])
	}

	@Test
	func compareProduction_isDifferent_whenASeamsInitializerBuildsItsDependencyTwice() {
		let feature = Self.edited(Self.seamProduction[0], replacing: "self.init(userService: userService)", with: "_ = __safeDI_userServiceBuilder.userService()\n        self.init(userService: userService)")
		let verdicts = MockProgramComparison.compareProduction(first: Self.seamProduction, second: [feature, Self.seamProduction[1], Self.seamProduction[2]])
		#expect(verdicts.map { Self.isDifferent($0.verdict) } == [false, true])
	}

	@Test
	func compareProduction_isDifferent_whenOnlyOneReleaseDeclaresARoot() {
		let verdicts = MockProgramComparison.compareProduction(first: Self.seamProduction, second: [Self.seamProduction[0], Self.seamProduction[2]])
		#expect(verdicts.first?.verdict == .different("only the first declares DefaultUserService.init()"))
	}

	@Test
	func compareReleases_isEqual_whenAMockCallsASeamWhoseCarrierChangesShape() {
		let mock = "extension Root {\n    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Root {\n        let service = if let safeDIBuilder = safeDIOverrides.service { safeDIBuilder() } else { Service(__safeDI_userServiceBuilder: .init(userService: { DefaultUserService() })) }\n        return Root(service: service)\n    }\n}\n"
		let changedMock = Self.edited(mock, replacing: "Service(__safeDI_userServiceBuilder: .init(userService: { DefaultUserService() }))", with: "Service(__safeDI_userServiceClosures: Service.__safeDI_UserServiceClosures<any UserService>(build: { DefaultUserService() }))")
		let feature = Self.edited(Self.seamProduction[0], replacing: "public convenience init(__safeDI_userServiceBuilder: __safeDI_UserServiceCarrier<any UserService>) {\n        let userService: any UserService = __safeDI_userServiceBuilder.userService()", with: "public convenience init(__safeDI_userServiceClosures: __safeDI_UserServiceClosures<any UserService>) {\n        let userService: any UserService = __safeDI_userServiceClosures.build()")
		#expect(MockProgramComparison.compareReleases(first: (mock, [], [Self.seamProduction[0]]), second: (changedMock, [], [feature])) == .equal)
	}

	@Test
	func compareReleases_isDifferent_whenAMocksSeamDropsAnOverrideOfItsBuild() {
		let mock = "extension Root {\n    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Root {\n        let service = if let safeDIBuilder = safeDIOverrides.service { safeDIBuilder() } else { Service(__safeDI_userServiceBuilder: .init(userService: { DefaultUserService() })) }\n        return Root(service: service)\n    }\n}\n"
		let changedMock = Self.edited(mock, replacing: "if let safeDIBuilder = safeDIOverrides.service { safeDIBuilder() } else { Service(__safeDI_userServiceBuilder: .init(userService: { DefaultUserService() })) }", with: "Service(__safeDI_userServiceBuilder: .init(userService: { DefaultUserService() }))")
		#expect(Self.isDifferent(MockProgramComparison.compareReleases(first: (mock, [], [Self.seamProduction[0]]), second: (changedMock, [], [Self.seamProduction[0]]))))
	}

	@Test
	func compare_isEqual_whenRecordsSpellTheGlobalActorTheWalksFunctionInheritsFromItsMock() {
		let walk = Self.edited(Self.actorStoreWalk, replacing: "    static func mock(", with: "    @MainActor static func mock(")
		let records = Self.edited(walk, replacing: "        func __safeDI_actorWorker() -> S3169_ActorWorker {", with: "        @MainActor func __safeDI_actorWorker() -> S3169_ActorWorker {")
		#expect(MockProgramComparison.compare(records: (records, []), walk: (walk, [])) == .equal)
	}

	@Test
	func compare_isEqual_whenAHomeIsDeclaredAndCalledOnANestedTypesWholeName() {
		let worker = Self.edited(Self.actorStoreHomes[0], replacing: "S3169_ActorHelper.__safeDI_mockBuilder(", with: "Feature.S3169_ActorHelper.__safeDI_mockBuilder(")
		let helper = Self.edited(Self.actorStoreHomes[1], replacing: "extension S3169_ActorHelper {", with: "extension Feature.S3169_ActorHelper {")
		let records = Self.edited(Self.actorStoreRecords, replacing: "S3169_ActorHelper.__safeDI_mockBuilder(", with: "Feature.S3169_ActorHelper.__safeDI_mockBuilder(")
		#expect(MockProgramComparison.compare(records: (records, [worker, helper]), walk: (Self.actorStoreWalk, [])) == .equal)
	}

	@Test
	func compare_isEqual_whenAFunctionIsNamedByARawIdentifier() {
		let records = Self.ifAvailableRecords.replacingOccurrences(of: "__safeDI_ifAvailableScreen(", with: "`__safeDI_if available screen`(")
		#expect(MockProgramComparison.compare(records: (records, []), walk: (Self.ifAvailableWalk, [])) == .equal)
	}

	@Test
	func compare_isEqual_whenAPublicMocksPlacesAreBuiltFromABuilderThatTakesNothing() {
		#expect(MockProgramComparison.compare(records: (Self.publicPlacesRecords, []), walk: (Self.publicPlacesWalk, [])) == .equal)
	}

	@Test
	func compare_isEqual_whenABuilderOfPlacesThatTakesNothingIsHandedToAnotherTypesMock() {
		#expect(MockProgramComparison.compare(records: (Self.handedPlacesRecords, []), walk: (Self.handedPlacesWalk, [])) == .equal)
	}

	@Test
	func compareConfigurations_isEqual_whenOnlyTheirPrivateStorageDiffers() {
		let records = Self.edited(Self.leafConfiguration, replacing: "        let safeDIBuilder: ((Kind) -> Leaf)?\n", with: "        var safeDIBuilder: ((Kind) -> Leaf)?\n")
		#expect(MockProgramComparison.compareConfigurations(records: records, walk: Self.leafConfiguration) == .equal)
	}

	@Test
	func compareConfigurations_isDifferent_whenAFieldCallersNameChangesType() {
		let records = Self.leafConfiguration.replacingOccurrences(of: "kind: (() -> Kind)?", with: "kind: Kind?")
		#expect(records != Self.leafConfiguration)
		#expect(Self.isDifferent(MockProgramComparison.compareConfigurations(records: records, walk: Self.leafConfiguration)))
	}

	@Test
	func compareConfigurations_isDifferent_whenOnlyOneTextDeclaresAConfiguration() {
		#expect(MockProgramComparison.compareConfigurations(records: "", walk: Self.leafConfiguration) == .different("only the walk declares __safeDI_Feature_Leaf_MockConfiguration"))
	}

	@Test
	func comparedNotingReach_namesEveryOverrideFieldReadByBoth_whenMocksReadEveryField() {
		let (verdict, _, _, fields) = MockProgramComparison.comparedNotingReach(records: (Self.overriddenLeaf, []), walk: (Self.overriddenLeaf, []))
		#expect(verdict == .equal)
		#expect(fields == [
			.init(mock: 0, path: "child", readByRecords: true, readByWalk: true),
			.init(mock: 0, path: "child.safeDIBuilder", readByRecords: true, readByWalk: true),
			.init(mock: 0, path: "kind", readByRecords: true, readByWalk: true),
		])
	}

	@Test
	func comparedNotingReach_namesOverrideFieldReadByNeither_whenBothMocksIgnoreIt() {
		// Both mocks build `Kind` whatever the caller hands them: they are equal, and the field is one no run judged.
		let ignoring = Self.edited(Self.overriddenLeaf, replacing: "let kind = if let safeDIBuilder = safeDIOverrides.kind { safeDIBuilder() } else { Kind() }", with: "let kind = Kind()")
		let (verdict, _, _, fields) = MockProgramComparison.comparedNotingReach(records: (ignoring, []), walk: (ignoring, []))
		#expect(verdict == .equal)
		#expect(fields.first { $0.path == "kind" } == .init(mock: 0, path: "kind", readByRecords: false, readByWalk: false))
	}

	@Test
	func comparedNotingReach_isDifferent_whenRecordsDropAnOverrideTheWalkReads() {
		let dropping = Self.edited(Self.overriddenLeaf, replacing: "let kind = if let safeDIBuilder = safeDIOverrides.kind { safeDIBuilder() } else { Kind() }", with: "let kind = Kind()")
		let (verdict, _, _, fields) = MockProgramComparison.comparedNotingReach(records: (dropping, []), walk: (Self.overriddenLeaf, []))
		#expect(Self.isDifferent(verdict))
		#expect(fields.first { $0.path == "kind" } == .init(mock: 0, path: "kind", readByRecords: false, readByWalk: true))
	}

	@Test
	func overrideFieldTree_opensEveryConfigurationOnce_whenConfigurationHoldsItselfThroughACycle() {
		let configurations = """
		extension Child {
		    struct SafeDIMockConfiguration {
		        init(parent: Parent.SafeDIMockConfiguration = .init(), _ safeDIBuilder: ((Kind) -> Child)? = nil) {}
		    }
		}

		extension Child {
		    struct SafeDIMockConfiguration {
		        init(extra: (() -> Extra)? = nil) {}
		    }
		}

		public struct __safeDI_Feature_Parent_MockConfiguration {
		    public init(child: Child.SafeDIMockConfiguration = .init()) {}
		    package init(child: Child.SafeDIMockConfiguration = .init(), mark: (() -> Mark)? = nil) {}
		}

		extension Parent {
		    typealias SafeDIMockConfiguration = __safeDI_Feature_Parent_MockConfiguration
		    struct SafeDIMockConfiguration {
		        init(child: Child.SafeDIMockConfiguration = .init(), mark: (() -> Mark)? = nil) {}
		    }
		}
		"""
		// The first declaration of `Child`'s configuration names its fields; another module's adds only the fields it
		// lacks. A public configuration's tiers each add theirs. `Child` is opened again beneath `parent`'s `child` only
		// once on each path.
		#expect(OverrideFieldTree.declaredPaths(root: Self.overriddenLeaf, configurations: configurations) == [
			"kind", "child", "child.parent", "child.parent.child", "child.parent.mark", "child.safeDIBuilder", "child.extra",
		])
	}

	@Test
	func generatedDeclarationSurface_differencesAreEmpty_whenOnlyBodiesFormattingAndPrivateDeclarationsDiffer() {
		// The records split the extension in two, wrap a signature, rename a plain local function and a private
		// storage member: no caller sees any of it.
		var records = Self.edited(Self.moduleOutput, replacing: "    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Leaf {\n", with: "}\n\nextension Leaf {\n    static func mock(\n        safeDIOverrides: SafeDIOverrides = .init()\n    ) -> Leaf {\n")
		records = records.replacingOccurrences(of: "__safeDI_kindBuilder", with: "__safeDI_kind")
		records = Self.edited(records, replacing: "        private let __safeDI_storage: Kind?\n", with: "        private var __safeDI_stored: Kind?\n")
		#expect(records != Self.moduleOutput)
		#expect(GeneratedDeclarationSurface.differences(records: records, walk: Self.moduleOutput) == [])
	}

	@Test
	func generatedDeclarationSurface_reportsDifference_whenMockParameterLosesItsDefault() {
		let records = Self.edited(Self.moduleOutput, replacing: "mock(safeDIOverrides: SafeDIOverrides = .init())", with: "mock(safeDIOverrides: SafeDIOverrides)")
		#expect(GeneratedDeclarationSurface.differences(records: records, walk: Self.moduleOutput) == [
			"#if DEBUG / extension Leaf / func mock(safeDIOverrides:): the records declare static func mock ( safeDIOverrides : SafeDIOverrides ) -> Leaf against static func mock ( safeDIOverrides : SafeDIOverrides = . init ( ) ) -> Leaf",
		])
	}

	@Test
	func generatedDeclarationSurface_reportsDifference_whenLocalFunctionOfMockBecomesSendable() {
		// Values and order are the same; where the builder may run is not.
		let records = Self.edited(Self.moduleOutput, replacing: "        func __safeDI_kindBuilder() -> Kind {", with: "        @Sendable func __safeDI_kindBuilder() -> Kind {")
		#expect(GeneratedDeclarationSurface.differences(records: records, walk: Self.moduleOutput) == [
			"#if DEBUG / extension Leaf / func mock(safeDIOverrides:): the records declare static func mock ( safeDIOverrides : SafeDIOverrides = . init ( ) ) -> Leaf { func @Sendable } against static func mock ( safeDIOverrides : SafeDIOverrides = . init ( ) ) -> Leaf",
		])
	}

	@Test
	func generatedDeclarationSurface_reportsDifference_whenClosureInMockCapturesWeakly() {
		let records = Self.edited(Self.moduleOutput, replacing: "Instantiator<Kind> { __safeDI_kindBuilder() }", with: "Instantiator<Kind> { [weak safeDIOverrides] in __safeDI_kindBuilder() }")
		#expect(GeneratedDeclarationSurface.differences(records: records, walk: Self.moduleOutput).count == 1)
	}

	@Test
	func generatedDeclarationSurface_reportsDifference_whenConfigurationFieldBecomesConfiguration() {
		// A field another module's callers pass a closure to now takes a configuration: facts core's change to seed 564's.
		let records = Self.edited(Self.moduleOutput, replacing: "    public var kind: (@Sendable () -> Kind)? = nil\n", with: "    public var kind: Kind.SafeDIOverrides = .init()\n")
		#expect(GeneratedDeclarationSurface.differences(records: records, walk: Self.moduleOutput) == [
			"#if DEBUG / struct __safeDI_Feature_Leaf_MockConfiguration / var kind: the records declare public var kind : Kind . SafeDIOverrides = . init ( ) against public var kind : ( @Sendable ( ) -> Kind ) ? = nil",
		])
	}

	@Test
	func generatedDeclarationSurface_reportsDifference_whenDeclarationIsNarrowedOrIsolated() {
		var records = Self.edited(Self.moduleOutput, replacing: "public struct __safeDI_Feature_Leaf_MockConfiguration {", with: "struct __safeDI_Feature_Leaf_MockConfiguration {")
		records = Self.edited(records, replacing: "    struct SafeDIOverrides {", with: "    @MainActor struct SafeDIOverrides {")
		#expect(GeneratedDeclarationSurface.differences(records: records, walk: Self.moduleOutput) == [
			"#if DEBUG / extension Leaf / struct SafeDIOverrides / : the records declare @MainActor struct SafeDIOverrides against struct SafeDIOverrides",
			"only the walk declares #if DEBUG / struct __safeDI_Feature_Leaf_MockConfiguration / ",
			"only the walk declares #if DEBUG / struct __safeDI_Feature_Leaf_MockConfiguration / init(kind:)",
			"only the walk declares #if DEBUG / struct __safeDI_Feature_Leaf_MockConfiguration / var kind",
		])
	}

	@Test
	func generatedDeclarationSurface_reportsDifference_whenImportIsDropped() {
		let records = Self.edited(Self.moduleOutput, replacing: "#if canImport(Feature)\nimport Feature\n#endif\n", with: "")
		#expect(GeneratedDeclarationSurface.differences(records: records, walk: Self.moduleOutput) == ["only the walk declares #if canImport ( Feature ) / import Feature"])
	}

	@Test
	func compare_isEqual_whenOneTextGuardsTheSameDeclarationTwice() {
		// The walk guards the declaration again where it builds the place a second time; the records guard it once.
		let guardLine = "            _ = S6_OverriddenDetail.__safeDI_S6_OverriddenDetail_mock_2D5FDF86027E0A43.self // If this line does not compile, add the SafeDI plugin to the target that declares S6_OverriddenDetail.\n"
		let walk = Self.edited(Self.handedPlacesWalk, replacing: guardLine, with: guardLine + guardLine)
		#expect(MockProgramComparison.compare(records: (Self.handedPlacesRecords, []), walk: (walk, [])) == .equal)
	}

	@Test
	func compare_isDifferent_whenOneTextGuardsAnotherDeclaration() {
		// The guard line names the type the walk's module must have generated; one that names another is compared as text.
		let walk = Self.edited(Self.handedPlacesWalk, replacing: "__safeDI_S6_OverriddenDetail_mock_2D5FDF86027E0A43.self", with: "__safeDI_S6_OverriddenDetail_mock_0000000000000000.self")
		#expect(MockProgramComparison.compare(records: (Self.handedPlacesRecords, []), walk: (walk, [])) == .different("the extensions declare _ = S6_OverriddenDetail.__safeDI_S6_OverriddenDetail_mock_2D5FDF86027E0A43.self against _ = S6_OverriddenDetail.__safeDI_S6_OverriddenDetail_mock_0000000000000000.self"))
	}

	@Test
	func compare_isDifferent_whenABuilderOfPlacesHandedToAnotherTypesMockWrapsAnotherBuilder() {
		let walk = Self.edited(Self.handedPlacesWalk, replacing: "s6_OverriddenPlace1ApiBuilder.map { .init(__safeDI_noScope: $0) }", with: "s6_OverriddenPlace1ApiBuilder.map { _ in .init(__safeDI_noScope: __safeDI_s6_OverriddenPlace1ApiBuilder_S6_OverriddenDetail_overriddenApi) }")
		#expect(Self.isDifferent(MockProgramComparison.compare(records: (Self.handedPlacesRecords, []), walk: (walk, []))))
	}

	@Test
	func compare_isDifferent_whenAPublicMocksPlaceCallsItsBuilderThatTakesNothingTwice() {
		let walk = Self.edited(Self.publicPlacesWalk, replacing: "return Row.__safeDI_init(service: service,", with: "return Row.__safeDI_init(service: __safeDI_serviceBuilder_row.service(SafeDIMockScope_Service.Row_Scope.service_Values()),")
		#expect(Self.isDifferent(MockProgramComparison.compare(records: (Self.publicPlacesRecords, []), walk: (walk, []))))
	}

	@Test
	func compare_isEqual_whenAHomeAndTheWalkHandAnInitializerOneTuple() {
		let (homes, walk) = Self.tupleHanding(walkTuple: Self.handedTuple)
		#expect(MockProgramComparison.compare(records: (Self.actorStoreRecords, homes), walk: (walk, [])) == .equal)
	}

	@Test
	func compare_isEqual_whenABindingOfAValueToItselfIsDropped() {
		let walk = Self.edited(Self.ifAvailableWalk, replacing: "        let ifAvailableScreen: S3201_IfAvailableScreen = __safeDI_ifAvailableScreen()\n        return S3201_IfAvailableRoot(ifAvailableScreen: ifAvailableScreen)", with: "        return S3201_IfAvailableRoot(ifAvailableScreen: __safeDI_ifAvailableScreen())")
		#expect(MockProgramComparison.compare(records: (Self.ifAvailableRecords, []), walk: (walk, [])) == .equal)
	}

	// MARK: Different

	@Test
	func compare_isDifferent_whenAnOverrideIsHandedSwappedArguments() {
		let walk = Self.edited(Self.ifAvailableWalk, replacing: "safeDIBuilder(ifAvailableLeaf, ifAvailableToken)", with: "safeDIBuilder(ifAvailableToken, ifAvailableLeaf)")
		#expect(Self.isDifferent(MockProgramComparison.compare(records: (Self.ifAvailableRecords, []), walk: (walk, []))))
	}

	@Test
	func compare_isDifferent_whenOneSidesTupleHoldsAnotherElement() {
		let (homes, walk) = Self.tupleHanding(walkTuple: "(onTap: {}, count: 2)")
		#expect(Self.isDifferent(MockProgramComparison.compare(records: (Self.actorStoreRecords, homes), walk: (walk, []))))
	}

	@Test
	func compare_isDifferent_whenOneSidesTupleLabelsAnElementAnotherWay() {
		let (homes, walk) = Self.tupleHanding(walkTuple: "(onTap: {}, total: 1)")
		#expect(Self.isDifferent(MockProgramComparison.compare(records: (Self.actorStoreRecords, homes), walk: (walk, []))))
	}

	@Test
	func compare_isDifferent_whenAFreshConfigurationReplacesAHandedOne() {
		let records = Self.edited(Self.ifAvailableRecords, replacing: "__safeDI_ifAvailableScreen(safeDIOverrides: safeDIOverrides.ifAvailableScreen)", with: "__safeDI_ifAvailableScreen(safeDIOverrides: .init())")
		#expect(Self.isDifferent(MockProgramComparison.compare(records: (records, []), walk: (Self.ifAvailableWalk, []))))
	}

	@Test
	func compare_isDifferent_whenASharedInstanceIsBuiltTwice() {
		let walk = Self.edited(Self.ifAvailableWalk, replacing: "S3201_IfAvailableLeaf(ifAvailableToken: ifAvailableToken)", with: "S3201_IfAvailableLeaf(ifAvailableToken: S3201_AnyIfAvailableToken(S3201_IfAvailableToken()))")
		#expect(Self.isDifferent(MockProgramComparison.compare(records: (Self.ifAvailableRecords, []), walk: (walk, []))))
	}

	@Test
	func compare_isDifferent_whenALazyValueIsBuiltEagerly() {
		let walk = Self.edited(Self.actorStoreWalk, replacing: "S3169_ActorHelper(actorChild: actorChild)", with: "S3169_ActorHelper(actorChild: LazilyInstantiated(actorChild.instance))")
		#expect(Self.isDifferent(MockProgramComparison.compare(records: (Self.actorStoreRecords, Self.actorStoreHomes), walk: (walk, []))))
	}

	@Test
	func compare_isEqual_whenOneSideReadsADefaultThroughTheEnteredPlacesAndTheOtherSpellsItsConfiguration() {
		#expect(MockProgramComparison.compare(records: (Self.enteredDefaultRecords, []), walk: (Self.enteredDefaultWalk, [])) == .equal)
	}

	@Test
	func compare_isDifferent_whenADefaultReadThroughTheEnteredPlacesIsAnotherConfigurationsDefault() {
		let walk = Self.edited(Self.enteredDefaultWalk, replacing: "flag: S1311_RepeatBadge.SafeDIMockConfiguration().flag()", with: "flag: S1311_RepeatScreen.SafeDIMockConfiguration().flag()")
		#expect(Self.isDifferent(MockProgramComparison.compare(records: (Self.enteredDefaultRecords, []), walk: (walk, []))))
	}

	@Test
	func compare_isEqual_whenOneSideHandsInstantiateItsConfigurationsDefaultAndTheOtherElidesIt() {
		#expect(MockProgramComparison.compare(records: (Self.instantiateDefaultRecords, []), walk: (Self.instantiateDefaultWalk, [])) == .equal)
	}

	@Test
	func compare_isDifferent_whenOneSideHandsInstantiateAnOverrideTheOtherElides() {
		let walk = Self.edited(Self.instantiateDefaultWalk, replacing: "                            return S4781_Ext.instantiate()\n", with: "                            return S4781_Ext.instantiate(title: safeDIOverrides.t1.ext.title)\n")
		#expect(Self.isDifferent(MockProgramComparison.compare(records: (Self.instantiateDefaultRecords, []), walk: (walk, []))))
	}

	@Test
	func compare_isEqual_whenOneSideHandsAnInitializerItsConfigurationsDefaultAndTheOtherElidesIt() {
		#expect(MockProgramComparison.compare(records: (Self.initializerDefaultRecords, []), walk: (Self.initializerDefaultWalk, [])) == .equal)
	}

	@Test
	func compare_isDifferent_whenOneSideHandsAnInitializerAnOverrideTheOtherElides() {
		let walk = Self.edited(Self.initializerDefaultWalk, replacing: "                    return Badge()\n", with: "                    return Badge(title: safeDIOverrides.badge.title)\n")
		#expect(Self.isDifferent(MockProgramComparison.compare(records: (Self.initializerDefaultRecords, []), walk: (walk, []))))
	}

	@Test
	func compare_isEqual_whenOneSidesFunctionDeclaresAParameterOptionalThatEveryCallHandsAValue() {
		#expect(MockProgramComparison.compare(records: (Self.optionalParameterRecords, []), walk: (Self.optionalParameterWalk, [])) == .equal)
	}

	@Test
	func compare_isDifferent_whenACallHandsNilToAParameterOneSideDeclaresOptional() {
		let walk = Self.edited(Self.optionalParameterWalk, replacing: "            __safeDI_t0Builder(lazyT0: lazyT0)\n        }\n        return S1402_T3", with: "            __safeDI_t0Builder(lazyT0: nil)\n        }\n        return S1402_T3")
		#expect(Self.isDifferent(MockProgramComparison.compare(records: (Self.optionalParameterRecords, []), walk: (walk, []))))
	}

	@Test
	func compare_isDifferent_whenOneSidesMockDeclaresAParameterOptional() {
		let walk = Self.edited(Self.optionalParameterWalk, replacing: "        lazyT0: SendableLazilyInstantiated<S1402_T0>,", with: "        lazyT0: SendableLazilyInstantiated<S1402_T0>?,")
		#expect(Self.isDifferent(MockProgramComparison.compare(records: (Self.optionalParameterRecords, []), walk: (walk, []))))
	}

	@Test
	func compare_isDifferent_whenAFunctionDeclaringAParameterOptionalIsUsedAsAValue() {
		let walk = Self.edited(Self.optionalParameterWalk, replacing: "        let t0Builder = SendableInstantiator<S1402_T0> {\n            __safeDI_t0Builder(lazyT0: lazyT0)\n        }\n        return S1402_T3", with: "        let storedBuilder = __safeDI_t0Builder\n        let t0Builder = SendableInstantiator<S1402_T0> {\n            __safeDI_t0Builder(lazyT0: lazyT0)\n        }\n        return S1402_T3")
		#expect(Self.isDifferent(MockProgramComparison.compare(records: (Self.optionalParameterRecords, []), walk: (walk, []))))
	}

	@Test
	func compare_isEqual_whenTheRecordsBuildAnInstantiatorsValueInAFunctionThatDropsSendableAndNonisolated() {
		#expect(MockProgramComparison.compare(records: (Self.instantiatorRecords, []), walk: (Self.instantiatorWalk, [])) == .equal)
	}

	@Test
	func compare_isDifferent_whenAFunctionThatDropsSendableAndNonisolatedIsHandedToASendableInstantiator() {
		let records = Self.edited(Self.instantiatorRecords, replacing: "let t0Builder = Instantiator<S1279_T0> { __safeDI_t0Builder_(", with: "let t0Builder = SendableInstantiator<S1279_T0> { __safeDI_t0Builder_(")
		let walk = Self.edited(Self.instantiatorWalk, replacing: "        let t0Builder = Instantiator<S1279_T0> {\n            __safeDI_t0Builder(t2: $0)", with: "        let t0Builder = SendableInstantiator<S1279_T0> {\n            __safeDI_t0Builder(t2: $0)")
		#expect(Self.isDifferent(MockProgramComparison.compare(records: (records, []), walk: (walk, []))))
	}

	@Test
	func compare_isDifferent_whenAFunctionThatDropsSendableAndNonisolatedIsUsedAsAValueInsideAnInstantiator() {
		let records = Self.edited(Self.instantiatorRecords, replacing: "let t0Builder = Instantiator<S1279_T0> { __safeDI_t0Builder_(t2: $0, ", with: "let t0Builder = Instantiator<S1279_T0> {\n            let handler = __safeDI_t0Builder_\n            return handler(t2: $0, ")
		#expect(Self.isDifferent(MockProgramComparison.compare(records: (records, []), walk: (Self.instantiatorWalk, []))))
	}

	@Test
	func compare_isDifferent_whenAFunctionThatDropsSendableAndNonisolatedRunsOnTheMocksActor() {
		let records = Self.edited(Self.instantiatorRecords, replacing: "    static func mock(", with: "    @MainActor static func mock(")
		let walk = Self.edited(Self.instantiatorWalk, replacing: "    static func mock(", with: "    @MainActor static func mock(")
		#expect(Self.isDifferent(MockProgramComparison.compare(records: (records, []), walk: (walk, []))))
	}

	@Test
	func compare_isEqual_whenOneSideReadsALazyCellFirstBeforeItsCycleFunctionAndTheOtherWhereAValueBeneathIsBuilt() {
		#expect(MockProgramComparison.compare(records: (Self.lazyLabelRecords, []), walk: (Self.lazyLabelWalk, [])) == .equal)
	}

	/// Both branches of an `if` read the last of a chain of lazy cells first, each cell's build reading the one before, and
	/// the other side reads it before the `if`: the branches' builds are aligned in the order they finished, whatever order
	/// a dictionary of the cells holds them in, so the six-cell chain is equal on every run.
	@Test
	func compare_isEqual_whenBothBranchesOfAnIfBuildAChainOfLazyCellsTheOtherSideReadsBefore() {
		let (records, walk) = Self.lazyChainReadInBranches(walkReadingTheChain: "link5.instance")
		#expect(MockProgramComparison.compare(records: (records, []), walk: (walk, [])) == .equal)
	}

	/// The same chain, where the side that reads before the `if` makes a fresh last link instead of reading the cell.
	@Test
	func compare_isDifferent_whenOneSideHandsAFreshValueWhereBothBranchesOfTheOthersIfReadAChainsLastLazyCell() {
		let (records, walk) = Self.lazyChainReadInBranches(walkReadingTheChain: "S3201_Link5(link: link4.instance)")
		#expect(Self.isDifferent(MockProgramComparison.compare(records: (records, []), walk: (walk, []))))
	}

	@Test
	func compare_isDifferent_whenALazyCellReadFirstElsewhereBuildsAnotherValue() {
		let walk = Self.edited(Self.lazyLabelWalk, replacing: "if let safeDIBuilder = safeDIOverrides.tag { safeDIBuilder() } else { Tag() }", with: "if let safeDIBuilder = safeDIOverrides.tag { safeDIBuilder() } else { Log() }")
		#expect(Self.isDifferent(MockProgramComparison.compare(records: (Self.lazyLabelRecords, []), walk: (walk, []))))
	}

	@Test
	func compare_isDifferent_whenALazyCellReadFirstElsewhereIsReadOnOneSideOnly() {
		let walk = Self.edited(Self.lazyLabelWalk, replacing: "let reader = if let safeDIBuilder = safeDIOverrides.a.reader { safeDIBuilder(tag) } else { Reader(tag: tag) }", with: "let reader = if let safeDIBuilder = safeDIOverrides.a.reader { safeDIBuilder(nil) } else { Reader(tag: nil) }")
		let unread = Self.edited(walk, replacing: "let a: A = __safeDI_a(tag: tag.instance)\n        return Root", with: "let a: A = __safeDI_a(tag: nil)\n        return Root")
		#expect(Self.isDifferent(MockProgramComparison.compare(records: (Self.lazyLabelRecords, []), walk: (unread, []))))
	}

	@Test
	func compare_isDifferent_whenALazyValueReadBeforeIsHandedAsAFreshWrapper() {
		let readHelper = Self.edited(Self.actorStoreHomes[1], replacing: "        }\n        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(actorChild) }", with: "        }\n        _ = actorChild.instance\n        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(actorChild) }")
		let readWalk = Self.edited(Self.actorStoreWalk, replacing: "LazilyInstantiated<S3169_ActorChild>(__safeDI_actorChild)\n", with: "LazilyInstantiated<S3169_ActorChild>(__safeDI_actorChild)\n                _ = actorChild.instance\n")
		let homes = [Self.actorStoreHomes[0], readHelper]
		#expect(MockProgramComparison.compare(records: (Self.actorStoreRecords, homes), walk: (readWalk, [])) == .equal)
		let freshHelper = Self.edited(readHelper, replacing: "        _ = actorChild.instance\n        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(actorChild) } else { S3169_ActorHelper(actorChild: actorChild) }", with: "        _ = actorChild.instance\n        let freshChild = LazilyInstantiated<S3169_ActorChild> { __safeDI_actorChild(safeDIOverrides: safeDIOverrides.actorChild) }\n        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(freshChild) } else { S3169_ActorHelper(actorChild: freshChild) }")
		#expect(Self.isDifferent(MockProgramComparison.compare(records: (Self.actorStoreRecords, [Self.actorStoreHomes[0], freshHelper]), walk: (readWalk, []))))
	}

	@Test
	func compare_isDifferent_whenAFunctionAnInstanceIsMadeInGainsAnActor() {
		let walk = Self.edited(Self.actorStoreWalk, replacing: "            func __safeDI_actorHelper() -> S3169_ActorHelper {", with: "            @MainActor func __safeDI_actorHelper() -> S3169_ActorHelper {")
		#expect(Self.isDifferent(MockProgramComparison.compare(records: (Self.actorStoreRecords, Self.actorStoreHomes), walk: (walk, []))))
	}

	@Test
	func compare_isDifferent_whenRecordsSpellAGlobalActorTheWalksFunctionDoesNotInherit() {
		let records = Self.edited(Self.actorStoreWalk, replacing: "        func __safeDI_actorWorker() -> S3169_ActorWorker {", with: "        @MainActor func __safeDI_actorWorker() -> S3169_ActorWorker {")
		#expect(Self.isDifferent(MockProgramComparison.compare(records: (records, []), walk: (Self.actorStoreWalk, []))))
	}

	@Test
	func compare_isDifferent_whenRecordsSpellTheMocksGlobalActorOnASendableFunction() {
		let mainActorWalk = Self.edited(Self.actorStoreWalk, replacing: "    static func mock(", with: "    @MainActor static func mock(")
		let walk = Self.edited(mainActorWalk, replacing: "        func __safeDI_actorWorker() -> S3169_ActorWorker {", with: "        @Sendable func __safeDI_actorWorker() -> S3169_ActorWorker {")
		let records = Self.edited(mainActorWalk, replacing: "        func __safeDI_actorWorker() -> S3169_ActorWorker {", with: "        @Sendable @MainActor func __safeDI_actorWorker() -> S3169_ActorWorker {")
		#expect(Self.isDifferent(MockProgramComparison.compare(records: (records, []), walk: (walk, []))))
	}

	@Test
	func compare_isDifferent_whenOneTextReadsANameBoundNowhere() {
		let walk = Self.edited(Self.ifAvailableWalk, replacing: "S3201_IfAvailableLeaf(ifAvailableToken: ifAvailableToken)", with: "S3201_IfAvailableLeaf(ifAvailableToken: ifAvailableTokenElsewhere)")
		#expect(Self.isDifferent(MockProgramComparison.compare(records: (Self.ifAvailableRecords, []), walk: (walk, []))))
	}

	@Test
	func compare_isDifferent_whenAFunctionIsUsedBeforeALetItCapturesIsDeclared() {
		let token = "let ifAvailableToken = if let safeDIBuilder = safeDIOverrides.ifAvailableScreen.ifAvailableToken { safeDIBuilder() } else { S3201_AnyIfAvailableToken(S3201_IfAvailableToken()) }"
		let moved = Self.edited(Self.ifAvailableWalk, replacing: "            \(token)\n", with: "")
		let walk = Self.edited(moved, replacing: "        let ifAvailableScreen: S3201_IfAvailableScreen = __safeDI_ifAvailableScreen()", with: "        let ifAvailableScreenBuilder = Instantiator<S3201_IfAvailableScreen>(__safeDI_ifAvailableScreen)\n        \(token)\n        let ifAvailableScreen: S3201_IfAvailableScreen = ifAvailableScreenBuilder.instantiate()")
		#expect(MockProgramComparison.compare(records: (Self.ifAvailableRecords, []), walk: (walk, [])) == .different("walk’s text: run at line 35: __safeDI_ifAvailableScreen captures ifAvailableToken before it is declared"))
	}

	// MARK: Harness fault

	@Test
	func compare_isHarnessFault_whenATextHoldsAStatementGeneratedMocksNeverWrite() {
		let walk = Self.edited(Self.ifAvailableWalk, replacing: "        return S3201_IfAvailableRoot(", with: "        while false {}\n        return S3201_IfAvailableRoot(")
		#expect(Self.isHarnessFault(MockProgramComparison.compare(records: (Self.ifAvailableRecords, []), walk: (walk, []))))
	}

	@Test
	func compare_isHarnessFault_whenTwoDeclarationsOfAHomeDiffer() {
		let edited = Self.edited(Self.actorStoreHomes[0], replacing: "S3169_ActorWorker(actorHelper: actorHelper) }", with: "S3169_ActorWorker(actorHelper: S3169_ActorHelper.__safeDI_mockBuilder(safeDIOverrides: .init())) }")
		#expect(Self.isHarnessFault(MockProgramComparison.compare(records: (Self.actorStoreRecords, [edited] + Self.actorStoreHomes), walk: (Self.actorStoreWalk, []))))
	}

	@Test
	func compare_isHarnessFault_whenBothTextsHoldTheSameDefect() {
		let records = Self.edited(Self.ifAvailableRecords, replacing: "S3201_IfAvailableLeaf(ifAvailableToken: ifAvailableToken)", with: "S3201_IfAvailableLeaf(ifAvailableToken: elsewhere)")
		let walk = Self.edited(Self.ifAvailableWalk, replacing: "S3201_IfAvailableLeaf(ifAvailableToken: ifAvailableToken)", with: "S3201_IfAvailableLeaf(ifAvailableToken: elsewhere)")
		#expect(Self.isHarnessFault(MockProgramComparison.compare(records: (records, []), walk: (walk, []))))
	}

	// MARK: Entered places

	@Test
	func enteredPlaces_matchTheGeneratorsDeclaration_forEveryArgument() {
		let forms: [(MockProgramEnteredPlaces.Form, MockEnteredPlacesDeclarationForm)] = [(.plain, .plain), (.sendable, .sendable), (.sendableBesidePlain, .sendableBesidePlain)]
		for (form, generatorForm) in forms {
			for entersNearest in [false, true] {
				for passes in [false, true] {
					for leavesOut in [false, true] {
						for slotCount in [1, 64, 65, 130] {
							#expect(MockProgramEnteredPlaces.lines(form: form, entersNearest: entersNearest, passes: passes, leavesOut: leavesOut, slotCount: slotCount) == MockEnteredSlot.mockEnteredPlacesDeclaration(form: generatorForm, entersNearest: entersNearest, passes: passes, leavesOut: leavesOut, slotCount: slotCount))
						}
					}
				}
			}
		}
	}

	// MARK: Texts

	private static func edited(_ text: String, replacing old: String, with new: String) -> String {
		#expect(text.components(separatedBy: old).count == 2, "the edit names one place: \(old)")
		return text.replacingOccurrences(of: old, with: new)
	}

	/// A tuple a home spells, as a parameter's default with a closure element does (`(onTap: {}, count: 1)`).
	private static let handedTuple = "(onTap: {}, count: 1)"

	/// `actorStoreHomes`, whose helper's home hands the initializer `handedTuple`, and `actorStoreWalk`, whose helper hands it `walkTuple`.
	private static func tupleHanding(walkTuple: String) -> (homes: [String], walk: String) {
		let construction = "S3169_ActorHelper(actorChild: actorChild) }"
		let homes = [actorStoreHomes[0], edited(actorStoreHomes[1], replacing: construction, with: "S3169_ActorHelper(actorChild: actorChild, spelled: \(handedTuple)) }")]
		return (homes, edited(actorStoreWalk, replacing: construction, with: "S3169_ActorHelper(actorChild: actorChild, spelled: \(walkTuple)) }"))
	}

	/// `ifAvailableRecords` with a chain of six lazy cells, each built of the one before, whose last cell both branches of
	/// the leaf's `if` read (the records), and with the chain's last value read before the `if` as `walkReadingTheChain`
	/// spells it (the walk).
	private static func lazyChainReadInBranches(walkReadingTheChain: String) -> (records: String, walk: String) {
		let leaf = "let ifAvailableLeaf = if let safeDIBuilder = safeDIOverrides.ifAvailableLeaf { safeDIBuilder(ifAvailableToken) } else { S3201_IfAvailableLeaf(ifAvailableToken: ifAvailableToken) }"
		let chain = (0..<6).map { index in
			let built = index == 0 ? "S3201_Link0()" : "S3201_Link\(index)(link: link\(index - 1).instance)"
			return "let link\(index) = LazilyInstantiated<S3201_Link\(index)> { \(built) }\n            "
		}.joined()
		let records = edited(ifAvailableRecords, replacing: leaf, with: chain + "let ifAvailableLeaf = if let safeDIBuilder = safeDIOverrides.ifAvailableLeaf { safeDIBuilder(ifAvailableToken, link5.instance) } else { S3201_IfAvailableLeaf(ifAvailableToken: ifAvailableToken, link: link5.instance) }")
		let walk = edited(ifAvailableRecords, replacing: leaf, with: chain + "let link = \(walkReadingTheChain)\n            let ifAvailableLeaf = if let safeDIBuilder = safeDIOverrides.ifAvailableLeaf { safeDIBuilder(ifAvailableToken, link) } else { S3201_IfAvailableLeaf(ifAvailableToken: ifAvailableToken, link: link) }")
		return (records, walk)
	}

	private static func isDifferent(_ verdict: MockProgramComparison.Verdict) -> Bool {
		guard case .different = verdict else { return false }
		return true
	}

	private static func isHarnessFault(_ verdict: MockProgramComparison.Verdict) -> Bool {
		guard case .harnessFault = verdict else { return false }
		return true
	}

	/// Seed 3201's `IfAvailableRoot`, laid out from records: a configuration handed to the screen's function.
	private static let ifAvailableRecords = """
	#if DEBUG
	extension S3201_IfAvailableRoot {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            ifAvailableScreen: S3201_IfAvailableScreen.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                ifAvailableScreen: ifAvailableScreen
	            )
	        }

	        var ifAvailableScreen: S3201_IfAvailableScreen.SafeDIMockConfiguration { __safeDI_storage.ifAvailableScreen }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                ifAvailableScreen: S3201_IfAvailableScreen.SafeDIMockConfiguration
	            ) {
	                self.ifAvailableScreen = ifAvailableScreen
	            }

	            let ifAvailableScreen: S3201_IfAvailableScreen.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S3201_IfAvailableRoot {
	        func __safeDI_ifAvailableScreen(safeDIOverrides: S3201_IfAvailableScreen.SafeDIMockConfiguration) -> S3201_IfAvailableScreen {
	            let ifAvailableToken = if let safeDIBuilder = safeDIOverrides.ifAvailableToken { safeDIBuilder() } else { S3201_AnyIfAvailableToken(S3201_IfAvailableToken()) }
	            let ifAvailableLeaf = if let safeDIBuilder = safeDIOverrides.ifAvailableLeaf { safeDIBuilder(ifAvailableToken) } else { S3201_IfAvailableLeaf(ifAvailableToken: ifAvailableToken) }
	            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(ifAvailableLeaf, ifAvailableToken) } else { S3201_IfAvailableScreen(ifAvailableLeaf: ifAvailableLeaf, ifAvailableToken: ifAvailableToken) }
	        }
	        let ifAvailableScreen: S3201_IfAvailableScreen = __safeDI_ifAvailableScreen(safeDIOverrides: safeDIOverrides.ifAvailableScreen)
	        return S3201_IfAvailableRoot(ifAvailableScreen: ifAvailableScreen)
	    }
	}
	#endif
	"""

	/// A seam's three modules' production files: the seam `Service` in Feature, which takes its user service through a
	/// carrier, the implementation in FeatureImpl, and App's root, which fills the carrier and calls the seam.
	private static let seamProduction = [
		"""
		extension Service {
		    nonisolated public final class __safeDI_UserServiceCarrier<__safeDI_Built> {
		        public let userService: () -> __safeDI_Built

		        public init(userService: @escaping () -> __safeDI_Built) {
		            self.userService = userService
		        }
		    }

		    public convenience init(__safeDI_userServiceBuilder: __safeDI_UserServiceCarrier<any UserService>) {
		        let userService: any UserService = __safeDI_userServiceBuilder.userService()
		        self.init(userService: userService)
		    }
		}

		extension Service {
		    public enum __safeDI_Service_3AB0D4BFE5B82066 {}
		}
		""",
		"""
		extension DefaultUserService {
		    public convenience init() {
		        let cache = Cache()
		        self.init(cache: cache)
		    }
		}
		""",
		"""
		extension Root {
		    public convenience init() {
		        func __safeDI_userServiceBuilder_Service_userService() -> any UserService {
		            func __safeDI_userService() -> DefaultUserService {
		                _ = DefaultUserService.__safeDI_DefaultUserService_CBF29CE484222325.self
		                return DefaultUserService()
		            }
		            let userService: any UserService = __safeDI_userService()
		            return userService
		        }
		        func __safeDI_userServiceBuilder_Service() -> Service.__safeDI_UserServiceCarrier<any UserService> {
		            .init(userService: { __safeDI_userServiceBuilder_Service_userService() })
		        }
		        func __safeDI_service() -> Service {
		            _ = Service.__safeDI_Service_3AB0D4BFE5B82066.self
		            return Service(__safeDI_userServiceBuilder: __safeDI_userServiceBuilder_Service())
		        }
		        let service: Service = __safeDI_service()
		        self.init(service: service)
		    }
		}
		""",
	]

	/// The same root's production initializer.
	private static let ifAvailableProduction = """
	extension S3201_IfAvailableRoot {
	    public init() {
	        func __safeDI_ifAvailableScreen() -> S3201_IfAvailableScreen {
	            let ifAvailableToken = S3201_AnyIfAvailableToken(S3201_IfAvailableToken())
	            let ifAvailableLeaf = S3201_IfAvailableLeaf(ifAvailableToken: ifAvailableToken)
	            return S3201_IfAvailableScreen(ifAvailableLeaf: ifAvailableLeaf, ifAvailableToken: ifAvailableToken)
	        }
	        let ifAvailableScreen: S3201_IfAvailableScreen = __safeDI_ifAvailableScreen()
	        self.init(ifAvailableScreen: ifAvailableScreen)
	    }
	}
	"""

	/// A root with two siblings that need nothing, each behind its override.
	private static let siblingsRecords = """
	extension S9001_Root {
	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S9001_Root {
	        let log = if let safeDIBuilder = safeDIOverrides.log { safeDIBuilder() } else { S9001_Log() }
	        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { S9001_Session() }
	        return S9001_Root(log: log, session: session)
	    }
	}
	"""

	/// The same root's production initializer.
	private static let siblingsProduction = """
	extension S9001_Root {
	    public init() {
	        let log = S9001_Log()
	        let session = S9001_Session()
	        self.init(log: log, session: session)
	    }
	}
	"""

	/// A mock whose cycle leaves a type's configuration out, so the records read its default through the entered places,
	/// `__safeDI_entered.configuration.flag()`.
	private static let enteredDefaultRecords = """
	#if DEBUG
	extension S1311_RepeatRoot {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            repeatScreen: S1311_RepeatScreen.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                repeatScreen: repeatScreen
	            )
	        }

	        var repeatScreen: S1311_RepeatScreen.SafeDIMockConfiguration { __safeDI_storage.repeatScreen }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                repeatScreen: S1311_RepeatScreen.SafeDIMockConfiguration
	            ) {
	                self.repeatScreen = repeatScreen
	            }

	            let repeatScreen: S1311_RepeatScreen.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S1311_RepeatRoot {
	        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
	            let configuration: Configuration
	        }
	        nonisolated final class __safeDI_Place: Sendable {
	            let slot: Int?
	            let isNearestOfType: Bool
	            let configured: any Sendable
	            let above: __safeDI_Place?
	            let jump: __safeDI_Place?
	            let nearestOfTypeAbove: __safeDI_Place?
	            let configuredType: ObjectIdentifier
	            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
	            let depth: Int
	            let isLeftOut: Bool
	            let entered0: UInt64
	            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, isLeftOut: Bool, above: __safeDI_Place?) {
	                self.slot = slot
	                self.isNearestOfType = isNearestOfType
	                self.configured = configured
	                self.above = above
	                self.isLeftOut = isLeftOut
	                let depthAbove = above?.depth ?? 0
	                let near = above?.jump
	                let nearDepth = near?.depth ?? 0
	                depth = depthAbove + 1
	                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
	                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
	                nearestOfTypeAbove = nearestAbove
	                configuredType = ObjectIdentifier(type(of: configured))
	                if isNearestOfType, let nearestAbove {
	                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
	                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
	                    nearestOfEachTypeAbove = nearestOfEachType
	                } else {
	                    nearestOfEachTypeAbove = [:]
	                }
	                let word = slot.map { $0 >> 6 } ?? -1
	                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
	                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
	            }
	            func has(_ slot: Int) -> Bool {
	                let bit: UInt64 = 1 << UInt64(slot & 63)
	                switch slot >> 6 {
	                case 0: return entered0 & bit != 0
	                default: return false
	                }
	            }
	        }
	        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
	            let configuration: Configuration
	            var top: __safeDI_Place?
	            var isLeftOut = false
	            var leavingOut: __safeDI_Entered<Configuration> { .init(configuration: configuration, top: top, isLeftOut: true) }
	            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
	                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
	                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
	                if let candidate = place, candidate.configuredType != type {
	                    place = candidate.nearestOfEachTypeAbove[type]
	                }
	                guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
	                return found.configuration
	            }
	            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
	                if var place = top, place.has(slot) {
	                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
	                        place = next
	                    }
	                    if let found = place.configured as? __safeDI_Configured<Handed> {
	                        return .init(configuration: place.isLeftOut ? handed() : found.configuration, top: place, isLeftOut: place.isLeftOut)
	                    }
	                }
	                if nearestOfType, let nearest = nearest(Handed.self) {
	                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), isLeftOut: false, above: top))
	                }
	                let configuration = handed()
	                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
	            }
	            func passing<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
	                .init(configuration: handed, top: top, isLeftOut: isLeftOut)
	            }
	        }
	        let __safeDI_entered = __safeDI_Entered(configuration: ())
	        @Sendable nonisolated func __safeDI_repeatFlow(__safeDI_entered: __safeDI_Entered<S1311_RepeatFlow.SafeDIMockConfiguration>) -> S1311_RepeatFlow {
	            let repeatScreenBuilder = SendableInstantiator<S1311_RepeatScreen> { __safeDI_repeatScreenBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.isLeftOut ? S1311_RepeatScreen.SafeDIMockConfiguration() : __safeDI_entered.configuration.repeatScreenBuilder)) }
	            return S1311_RepeatFlow(repeatScreenBuilder: repeatScreenBuilder)
	        }
	        @Sendable nonisolated func __safeDI_repeatScreenBuilder(__safeDI_entered: __safeDI_Entered<S1311_RepeatScreen.SafeDIMockConfiguration>) -> S1311_RepeatScreen {
	            let repeatFlow = SendableInstantiator<S1311_RepeatFlow> { __safeDI_repeatFlow(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, S1311_RepeatFlow.SafeDIMockConfiguration())) }
	            let repeatBadge: S1311_RepeatBadge = __safeDI_repeatBadge(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? S1311_RepeatBadge.SafeDIMockConfiguration() : __safeDI_entered.configuration.repeatBadge))
	            return S1311_RepeatScreen(repeatFlow: repeatFlow, repeatBadge: repeatBadge)
	        }
	        @Sendable nonisolated func __safeDI_repeatBadge(__safeDI_entered: __safeDI_Entered<S1311_RepeatBadge.SafeDIMockConfiguration>) -> S1311_RepeatBadge {
	            let repeatBadgeDetail: S1311_RepeatBadgeDetail = __safeDI_repeatBadgeDetail(safeDIOverrides: __safeDI_entered.configuration.repeatBadgeDetail)
	            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(repeatBadgeDetail, __safeDI_entered.configuration.flag()) } else { S1311_RepeatBadge(repeatBadgeDetail: repeatBadgeDetail, flag: __safeDI_entered.configuration.flag()) }
	        }
	        @Sendable nonisolated func __safeDI_repeatBadgeDetail(safeDIOverrides: S1311_RepeatBadgeDetail.SafeDIMockConfiguration) -> S1311_RepeatBadgeDetail {
	            let repeatBadgePart = if let safeDIBuilder = safeDIOverrides.repeatBadgePart { safeDIBuilder() } else { S1311_RepeatBadgePart() }
	            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(repeatBadgePart) } else { S1311_RepeatBadgeDetail(repeatBadgePart: repeatBadgePart) }
	        }
	        func __safeDI_repeatBadge_(__safeDI_entered: __safeDI_Entered<S1311_RepeatBadge.SafeDIMockConfiguration>) -> S1311_RepeatBadge {
	            let repeatBadgeDetail: S1311_RepeatBadgeDetail = __safeDI_repeatBadgeDetail_(safeDIOverrides: __safeDI_entered.configuration.repeatBadgeDetail)
	            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(repeatBadgeDetail, __safeDI_entered.configuration.flag()) } else { S1311_RepeatBadge(repeatBadgeDetail: repeatBadgeDetail, flag: __safeDI_entered.configuration.flag()) }
	        }
	        func __safeDI_repeatBadgeDetail_(safeDIOverrides: S1311_RepeatBadgeDetail.SafeDIMockConfiguration) -> S1311_RepeatBadgeDetail {
	            let repeatBadgePart = if let safeDIBuilder = safeDIOverrides.repeatBadgePart { safeDIBuilder() } else { S1311_RepeatBadgePart() }
	            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(repeatBadgePart) } else { S1311_RepeatBadgeDetail(repeatBadgePart: repeatBadgePart) }
	        }
	        func __safeDI_repeatScreen(safeDIOverrides: S1311_RepeatScreen.SafeDIMockConfiguration) -> S1311_RepeatScreenProtocol {
	            let repeatFlow = SendableInstantiator<S1311_RepeatFlow> { __safeDI_repeatFlow(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, S1311_RepeatFlow.SafeDIMockConfiguration())) }
	            let repeatBadge: S1311_RepeatBadge = __safeDI_repeatBadge_(__safeDI_entered: __safeDI_entered.passing(safeDIOverrides.repeatBadge))
	            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(repeatFlow, repeatBadge) } else { S1311_RepeatScreen.mock(repeatFlow: repeatFlow, repeatBadge: repeatBadge) }
	        }
	        let repeatScreen: S1311_RepeatScreenProtocol = __safeDI_repeatScreen(safeDIOverrides: safeDIOverrides.repeatScreen)
	        return S1311_RepeatRoot(repeatScreen: repeatScreen)
	    }
	}
	#endif
	"""

	/// The same root's walk, which spells the configuration whose default it reads.
	private static let enteredDefaultWalk = """
	#if DEBUG
	extension S1311_RepeatRoot {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            repeatScreen: S1311_RepeatScreen.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                repeatScreen: repeatScreen
	            )
	        }

	        var repeatScreen: S1311_RepeatScreen.SafeDIMockConfiguration { __safeDI_storage.repeatScreen }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                repeatScreen: S1311_RepeatScreen.SafeDIMockConfiguration
	            ) {
	                self.repeatScreen = repeatScreen
	            }

	            let repeatScreen: S1311_RepeatScreen.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S1311_RepeatRoot {
	        func __safeDI_repeatScreen() -> S1311_RepeatScreenProtocol {
	            @Sendable nonisolated func __safeDI_repeatFlow() -> S1311_RepeatFlow {
	                @Sendable nonisolated func __safeDI_repeatScreenBuilder() -> S1311_RepeatScreen {
	                    let repeatFlow = SendableInstantiator<S1311_RepeatFlow>(__safeDI_repeatFlow)
	                    func __safeDI_repeatBadge() -> S1311_RepeatBadge {
	                        func __safeDI_repeatBadgeDetail() -> S1311_RepeatBadgeDetail {
	                            let repeatBadgePart = S1311_RepeatBadgePart()
	                            return S1311_RepeatBadgeDetail(repeatBadgePart: repeatBadgePart)
	                        }
	                        let repeatBadgeDetail: S1311_RepeatBadgeDetail = __safeDI_repeatBadgeDetail()
	                        return S1311_RepeatBadge(repeatBadgeDetail: repeatBadgeDetail, flag: S1311_RepeatBadge.SafeDIMockConfiguration().flag())
	                    }
	                    let repeatBadge: S1311_RepeatBadge = __safeDI_repeatBadge()
	                    return S1311_RepeatScreen(repeatFlow: repeatFlow, repeatBadge: repeatBadge)
	                }
	                let repeatScreenBuilder = SendableInstantiator<S1311_RepeatScreen>(__safeDI_repeatScreenBuilder)
	                return S1311_RepeatFlow(repeatScreenBuilder: repeatScreenBuilder)
	            }
	            let repeatFlow = SendableInstantiator<S1311_RepeatFlow>(__safeDI_repeatFlow)
	            func __safeDI_repeatBadge() -> S1311_RepeatBadge {
	                func __safeDI_repeatBadgeDetail() -> S1311_RepeatBadgeDetail {
	                    let repeatBadgePart = if let safeDIBuilder = safeDIOverrides.repeatScreen.repeatBadge.repeatBadgeDetail.repeatBadgePart { safeDIBuilder() } else { S1311_RepeatBadgePart() }
	                    return if let safeDIBuilder = safeDIOverrides.repeatScreen.repeatBadge.repeatBadgeDetail.safeDIBuilder { safeDIBuilder(repeatBadgePart) } else { S1311_RepeatBadgeDetail(repeatBadgePart: repeatBadgePart) }
	                }
	                let repeatBadgeDetail: S1311_RepeatBadgeDetail = __safeDI_repeatBadgeDetail()
	                return if let safeDIBuilder = safeDIOverrides.repeatScreen.repeatBadge.safeDIBuilder { safeDIBuilder(repeatBadgeDetail, safeDIOverrides.repeatScreen.repeatBadge.flag()) } else { S1311_RepeatBadge(repeatBadgeDetail: repeatBadgeDetail, flag: safeDIOverrides.repeatScreen.repeatBadge.flag()) }
	            }
	            let repeatBadge: S1311_RepeatBadge = __safeDI_repeatBadge()
	            return if let safeDIBuilder = safeDIOverrides.repeatScreen.safeDIBuilder { safeDIBuilder(repeatFlow, repeatBadge) } else { S1311_RepeatScreen.mock(repeatFlow: repeatFlow, repeatBadge: repeatBadge) }
	        }
	        let repeatScreen: S1311_RepeatScreenProtocol = __safeDI_repeatScreen()
	        return S1311_RepeatRoot(repeatScreen: repeatScreen)
	    }
	}
	#endif
	"""

	/// A mock whose records hand `instantiate(title:)` the title of a configuration made with every default.
	private static let instantiateDefaultRecords = """
	#if DEBUG
	extension S4781_Root0 {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            service: (() -> S4781_Service)? = nil,
	            t1: S4781_T1.SafeDIMockConfiguration = .init(),
	            t2: S4781_T2.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                service: service,
	                t1: t1,
	                t2: t2
	            )
	        }

	        var service: (() -> S4781_Service)? { __safeDI_storage.service }
	        var t1: S4781_T1.SafeDIMockConfiguration { __safeDI_storage.t1 }
	        var t2: S4781_T2.SafeDIMockConfiguration { __safeDI_storage.t2 }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                service: (() -> S4781_Service)?,
	                t1: S4781_T1.SafeDIMockConfiguration,
	                t2: S4781_T2.SafeDIMockConfiguration
	            ) {
	                self.service = service
	                self.t1 = t1
	                self.t2 = t2
	            }

	            let service: (() -> S4781_Service)?
	            let t1: S4781_T1.SafeDIMockConfiguration
	            let t2: S4781_T2.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S4781_Root0 {
	        final class __safeDI_Made<Configuration> {
	            init(_ make: @escaping () -> Configuration) {
	                self.make = make
	            }
	            lazy var configuration: Configuration = make()
	            let make: () -> Configuration
	        }
	        struct __safeDI_Configured<Configuration> {
	            let made: __safeDI_Made<Configuration>
	        }
	        final class __safeDI_Place {
	            let slot: Int?
	            let isNearestOfType: Bool
	            let configured: Any
	            let above: __safeDI_Place?
	            let jump: __safeDI_Place?
	            let nearestOfTypeAbove: __safeDI_Place?
	            let configuredType: ObjectIdentifier
	            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
	            let depth: Int
	            let isLeftOut: Bool
	            let entered0: UInt64
	            init(slot: Int?, isNearestOfType: Bool, configured: Any, isLeftOut: Bool, above: __safeDI_Place?) {
	                self.slot = slot
	                self.isNearestOfType = isNearestOfType
	                self.configured = configured
	                self.above = above
	                self.isLeftOut = isLeftOut
	                let depthAbove = above?.depth ?? 0
	                let near = above?.jump
	                let nearDepth = near?.depth ?? 0
	                depth = depthAbove + 1
	                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
	                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
	                nearestOfTypeAbove = nearestAbove
	                configuredType = ObjectIdentifier(type(of: configured))
	                if isNearestOfType, let nearestAbove {
	                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
	                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
	                    nearestOfEachTypeAbove = nearestOfEachType
	                } else {
	                    nearestOfEachTypeAbove = [:]
	                }
	                let word = slot.map { $0 >> 6 } ?? -1
	                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
	                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
	            }
	            func has(_ slot: Int) -> Bool {
	                let bit: UInt64 = 1 << UInt64(slot & 63)
	                switch slot >> 6 {
	                case 0: return entered0 & bit != 0
	                default: return false
	                }
	            }
	        }
	        struct __safeDI_Entered<Configuration> {
	            init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil, isLeftOut: Bool = false) {
	                self.init(made: __safeDI_Made(configuration), top: top, isLeftOut: isLeftOut)
	            }
	            init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?, isLeftOut: Bool = false) {
	                self.made = made
	                self.top = top
	                self.isLeftOut = isLeftOut
	            }
	            let made: __safeDI_Made<Configuration>
	            var configuration: Configuration { made.configuration }
	            let top: __safeDI_Place?
	            let isLeftOut: Bool
	            var leavingOut: __safeDI_Entered<Configuration> { .init(made: made, top: top, isLeftOut: true) }
	            func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
	                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
	                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
	                if let candidate = place, candidate.configuredType != type {
	                    place = candidate.nearestOfEachTypeAbove[type]
	                }
	                guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
	                return found.made
	            }
	            func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
	                if var place = top, place.has(slot) {
	                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
	                        place = next
	                    }
	                    if let found = place.configured as? __safeDI_Configured<Handed> {
	                        return .init(made: place.isLeftOut ? __safeDI_Made(handed) : found.made, top: place, isLeftOut: place.isLeftOut)
	                    }
	                }
	                if nearestOfType, let nearest = nearest(Handed.self) {
	                    return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), isLeftOut: false, above: top))
	                }
	                let made = __safeDI_Made(handed)
	                return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
	            }
	            func enteringNearest<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
	                let made = __safeDI_Made(handed)
	                return .init(made: made, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
	            }
	            func passing<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
	                .init(made: __safeDI_Made(handed), top: top, isLeftOut: isLeftOut)
	            }
	        }
	        let __safeDI_entered = __safeDI_Entered(configuration: ())
	        let service = if let safeDIBuilder = safeDIOverrides.service { safeDIBuilder() } else { S4781_Service.preview() }
	        func __safeDI_t2Builder(__safeDI_entered: __safeDI_Entered<S4781_T2.SafeDIMockConfiguration>) -> S4781_T2 {
	            let t0Builder = Instantiator<S4781_T0> { __safeDI_t0Builder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.isLeftOut ? S4781_T0.SafeDIMockConfiguration() : __safeDI_entered.configuration.t0Builder)) }
	            let t2Builder = Instantiator<S4781_T2> { __safeDI_t2Builder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, S4781_T2.SafeDIMockConfiguration(), nearestOfType: true)) }
	            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t0Builder, t2Builder, service) } else { S4781_T2(t0Builder: t0Builder, t2Builder: t2Builder, service: service) }
	        }
	        func __safeDI_t0Builder(__safeDI_entered: __safeDI_Entered<S4781_T0.SafeDIMockConfiguration>) -> S4781_T0 {
	            let t1Builder = Instantiator<S4781_T1> { __safeDI_t1Builder(__safeDI_entered: __safeDI_entered.leavingOut.entering(2, S4781_T1.SafeDIMockConfiguration(), nearestOfType: true)) }
	            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t1Builder, service) } else { S4781_T0(t1Builder: t1Builder, service: service) }
	        }
	        func __safeDI_t1Builder(__safeDI_entered: __safeDI_Entered<S4781_T1.SafeDIMockConfiguration>) -> S4781_T1 {
	            let t2Builder = Instantiator<S4781_T2> { __safeDI_t2Builder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.isLeftOut ? S4781_T2.SafeDIMockConfiguration() : __safeDI_entered.configuration.t2Builder, nearestOfType: true)) }
	            let t0Builder = Instantiator<S4781_T0> { __safeDI_t0Builder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.isLeftOut ? S4781_T0.SafeDIMockConfiguration() : __safeDI_entered.configuration.t0Builder)) }
	            let ext: S4781_Ext = __safeDI_ext(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? S4781_Ext.SafeDIMockConfiguration() : __safeDI_entered.configuration.ext))
	            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t2Builder, t0Builder, ext, service) } else { S4781_T1(t2Builder: t2Builder, t0Builder: t0Builder, ext: ext, service: service) }
	        }
	        func __safeDI_ext(__safeDI_entered: __safeDI_Entered<S4781_Ext.SafeDIMockConfiguration>) -> S4781_Ext {
	            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(__safeDI_entered.configuration.title) } else { S4781_Ext.instantiate(title: __safeDI_entered.configuration.title) }
	        }
	        func __safeDI_t1(__safeDI_entered: __safeDI_Entered<S4781_T1.SafeDIMockConfiguration>) -> S4781_T1 {
	            let t2Builder = Instantiator<S4781_T2> { __safeDI_t2Builder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.t2Builder, nearestOfType: true)) }
	            let t0Builder = Instantiator<S4781_T0> { __safeDI_t0Builder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t0Builder)) }
	            let ext: S4781_Ext = __safeDI_ext(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.configuration.ext))
	            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t2Builder, t0Builder, ext, service) } else { S4781_T1(t2Builder: t2Builder, t0Builder: t0Builder, ext: ext, service: service) }
	        }
	        let t1: S4781_T1 = __safeDI_t1(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.t1))
	        func __safeDI_t2(__safeDI_entered: __safeDI_Entered<S4781_T2.SafeDIMockConfiguration>) -> S4781_T2 {
	            let t0Builder = Instantiator<S4781_T0> { __safeDI_t0Builder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t0Builder)) }
	            let t2Builder = Instantiator<S4781_T2> { __safeDI_t2Builder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, S4781_T2.SafeDIMockConfiguration(), nearestOfType: true)) }
	            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t0Builder, t2Builder, service) } else { S4781_T2(t0Builder: t0Builder, t2Builder: t2Builder, service: service) }
	        }
	        let t2: S4781_T2 = __safeDI_t2(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.t2))
	        return S4781_Root0(t1: t1, t2: t2, service: service)
	    }
	}
	#endif
	"""

	/// The same root's walk, which calls `instantiate()` where the configuration is left out.
	private static let instantiateDefaultWalk = """
	#if DEBUG
	extension S4781_Root0 {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            service: (() -> S4781_Service)? = nil,
	            t1: S4781_T1.SafeDIMockConfiguration = .init(),
	            t2: S4781_T2.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                service: service,
	                t1: t1,
	                t2: t2
	            )
	        }

	        var service: (() -> S4781_Service)? { __safeDI_storage.service }
	        var t1: S4781_T1.SafeDIMockConfiguration { __safeDI_storage.t1 }
	        var t2: S4781_T2.SafeDIMockConfiguration { __safeDI_storage.t2 }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                service: (() -> S4781_Service)?,
	                t1: S4781_T1.SafeDIMockConfiguration,
	                t2: S4781_T2.SafeDIMockConfiguration
	            ) {
	                self.service = service
	                self.t1 = t1
	                self.t2 = t2
	            }

	            let service: (() -> S4781_Service)?
	            let t1: S4781_T1.SafeDIMockConfiguration
	            let t2: S4781_T2.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S4781_Root0 {
	        let service = if let safeDIBuilder = safeDIOverrides.service { safeDIBuilder() } else { S4781_Service.preview() }
	        func __safeDI_t1() -> S4781_T1 {
	            func __safeDI_t2Builder() -> S4781_T2 {
	                func __safeDI_t0Builder() -> S4781_T0 {
	                    func __safeDI_t1Builder() -> S4781_T1 {
	                        let t2Builder = Instantiator<S4781_T2>(__safeDI_t2Builder)
	                        let t0Builder = Instantiator<S4781_T0>(__safeDI_t0Builder)
	                        func __safeDI_ext() -> S4781_Ext {
	                            return if let safeDIBuilder = safeDIOverrides.t1.ext.safeDIBuilder { safeDIBuilder(safeDIOverrides.t1.ext.title) } else { S4781_Ext.instantiate(title: safeDIOverrides.t1.ext.title) }
	                        }
	                        let ext: S4781_Ext = __safeDI_ext()
	                        return if let safeDIBuilder = safeDIOverrides.t1.safeDIBuilder { safeDIBuilder(t2Builder, t0Builder, ext, service) } else { S4781_T1(t2Builder: t2Builder, t0Builder: t0Builder, ext: ext, service: service) }
	                    }
	                    let t1Builder = Instantiator<S4781_T1>(__safeDI_t1Builder)
	                    return if let safeDIBuilder = safeDIOverrides.t1.t2Builder.t0Builder.safeDIBuilder { safeDIBuilder(t1Builder, service) } else { S4781_T0(t1Builder: t1Builder, service: service) }
	                }
	                let t0Builder = Instantiator<S4781_T0>(__safeDI_t0Builder)
	                let t2Builder = Instantiator<S4781_T2>(__safeDI_t2Builder)
	                return if let safeDIBuilder = safeDIOverrides.t1.t2Builder.safeDIBuilder { safeDIBuilder(t0Builder, t2Builder, service) } else { S4781_T2(t0Builder: t0Builder, t2Builder: t2Builder, service: service) }
	            }
	            let t2Builder = Instantiator<S4781_T2>(__safeDI_t2Builder)
	            func __safeDI_t0Builder() -> S4781_T0 {
	                func __safeDI_t1Builder() -> S4781_T1 {
	                    func __safeDI_t2Builder() -> S4781_T2 {
	                        let t0Builder = Instantiator<S4781_T0>(__safeDI_t0Builder)
	                        let t2Builder = Instantiator<S4781_T2>(__safeDI_t2Builder)
	                        return if let safeDIBuilder = safeDIOverrides.t1.t2Builder.safeDIBuilder { safeDIBuilder(t0Builder, t2Builder, service) } else { S4781_T2(t0Builder: t0Builder, t2Builder: t2Builder, service: service) }
	                    }
	                    let t2Builder = Instantiator<S4781_T2>(__safeDI_t2Builder)
	                    let t0Builder = Instantiator<S4781_T0>(__safeDI_t0Builder)
	                    func __safeDI_ext() -> S4781_Ext {
	                        return if let safeDIBuilder = safeDIOverrides.t1.ext.safeDIBuilder { safeDIBuilder(safeDIOverrides.t1.ext.title) } else { S4781_Ext.instantiate(title: safeDIOverrides.t1.ext.title) }
	                    }
	                    let ext: S4781_Ext = __safeDI_ext()
	                    return if let safeDIBuilder = safeDIOverrides.t1.safeDIBuilder { safeDIBuilder(t2Builder, t0Builder, ext, service) } else { S4781_T1(t2Builder: t2Builder, t0Builder: t0Builder, ext: ext, service: service) }
	                }
	                let t1Builder = Instantiator<S4781_T1>(__safeDI_t1Builder)
	                return if let safeDIBuilder = safeDIOverrides.t1.t0Builder.safeDIBuilder { safeDIBuilder(t1Builder, service) } else { S4781_T0(t1Builder: t1Builder, service: service) }
	            }
	            let t0Builder = Instantiator<S4781_T0>(__safeDI_t0Builder)
	            func __safeDI_ext() -> S4781_Ext {
	                return if let safeDIBuilder = safeDIOverrides.t1.ext.safeDIBuilder { safeDIBuilder(safeDIOverrides.t1.ext.title) } else { S4781_Ext.instantiate(title: safeDIOverrides.t1.ext.title) }
	            }
	            let ext: S4781_Ext = __safeDI_ext()
	            return if let safeDIBuilder = safeDIOverrides.t1.safeDIBuilder { safeDIBuilder(t2Builder, t0Builder, ext, service) } else { S4781_T1(t2Builder: t2Builder, t0Builder: t0Builder, ext: ext, service: service) }
	        }
	        let t1: S4781_T1 = __safeDI_t1()
	        func __safeDI_t2() -> S4781_T2 {
	            func __safeDI_t0Builder() -> S4781_T0 {
	                func __safeDI_t1Builder() -> S4781_T1 {
	                    func __safeDI_t2Builder() -> S4781_T2 {
	                        let t0Builder = Instantiator<S4781_T0>(__safeDI_t0Builder)
	                        let t2Builder = Instantiator<S4781_T2>(__safeDI_t2Builder)
	                        return if let safeDIBuilder = safeDIOverrides.t2.safeDIBuilder { safeDIBuilder(t0Builder, t2Builder, service) } else { S4781_T2(t0Builder: t0Builder, t2Builder: t2Builder, service: service) }
	                    }
	                    let t2Builder = Instantiator<S4781_T2>(__safeDI_t2Builder)
	                    let t0Builder = Instantiator<S4781_T0>(__safeDI_t0Builder)
	                    func __safeDI_ext() -> S4781_Ext {
	                        return S4781_Ext.instantiate()
	                    }
	                    let ext: S4781_Ext = __safeDI_ext()
	                    return S4781_T1(t2Builder: t2Builder, t0Builder: t0Builder, ext: ext, service: service)
	                }
	                let t1Builder = Instantiator<S4781_T1>(__safeDI_t1Builder)
	                return if let safeDIBuilder = safeDIOverrides.t2.t0Builder.safeDIBuilder { safeDIBuilder(t1Builder, service) } else { S4781_T0(t1Builder: t1Builder, service: service) }
	            }
	            let t0Builder = Instantiator<S4781_T0>(__safeDI_t0Builder)
	            func __safeDI_t2Builder() -> S4781_T2 {
	                func __safeDI_t0Builder() -> S4781_T0 {
	                    func __safeDI_t1Builder() -> S4781_T1 {
	                        let t2Builder = Instantiator<S4781_T2>(__safeDI_t2Builder)
	                        let t0Builder = Instantiator<S4781_T0>(__safeDI_t0Builder)
	                        func __safeDI_ext() -> S4781_Ext {
	                            return S4781_Ext.instantiate()
	                        }
	                        let ext: S4781_Ext = __safeDI_ext()
	                        return S4781_T1(t2Builder: t2Builder, t0Builder: t0Builder, ext: ext, service: service)
	                    }
	                    let t1Builder = Instantiator<S4781_T1>(__safeDI_t1Builder)
	                    return if let safeDIBuilder = safeDIOverrides.t2.t0Builder.safeDIBuilder { safeDIBuilder(t1Builder, service) } else { S4781_T0(t1Builder: t1Builder, service: service) }
	                }
	                let t0Builder = Instantiator<S4781_T0>(__safeDI_t0Builder)
	                let t2Builder = Instantiator<S4781_T2>(__safeDI_t2Builder)
	                return if let safeDIBuilder = safeDIOverrides.t2.safeDIBuilder { safeDIBuilder(t0Builder, t2Builder, service) } else { S4781_T2(t0Builder: t0Builder, t2Builder: t2Builder, service: service) }
	            }
	            let t2Builder = Instantiator<S4781_T2>(__safeDI_t2Builder)
	            return if let safeDIBuilder = safeDIOverrides.t2.safeDIBuilder { safeDIBuilder(t0Builder, t2Builder, service) } else { S4781_T2(t0Builder: t0Builder, t2Builder: t2Builder, service: service) }
	        }
	        let t2: S4781_T2 = __safeDI_t2()
	        return S4781_Root0(t1: t1, t2: t2, service: service)
	    }
	}
	#endif
	"""

	/// A mock whose records build `T0` for the root's non-`Sendable` `Instantiator<S1279_T0>` in a copy of its builder that states no attribute (`__safeDI_t0Builder_`).
	private static let instantiatorRecords = """
	#if DEBUG
	extension S1279_Root1 {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            service: (() -> S1279_Service)? = nil,
	            t2Builder: S1279_T2.SafeDIMockConfiguration = .init(),
	            t0Builder: S1279_T0.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                service: service,
	                t2Builder: t2Builder,
	                t0Builder: t0Builder
	            )
	        }

	        var service: (() -> S1279_Service)? { __safeDI_storage.service }
	        var t2Builder: S1279_T2.SafeDIMockConfiguration { __safeDI_storage.t2Builder }
	        var t0Builder: S1279_T0.SafeDIMockConfiguration { __safeDI_storage.t0Builder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                service: (() -> S1279_Service)?,
	                t2Builder: S1279_T2.SafeDIMockConfiguration,
	                t0Builder: S1279_T0.SafeDIMockConfiguration
	            ) {
	                self.service = service
	                self.t2Builder = t2Builder
	                self.t0Builder = t0Builder
	            }

	            let service: (() -> S1279_Service)?
	            let t2Builder: S1279_T2.SafeDIMockConfiguration
	            let t0Builder: S1279_T0.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S1279_Root1 {
	        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
	            let configuration: Configuration
	        }
	        nonisolated final class __safeDI_Place: Sendable {
	            let slot: Int?
	            let isNearestOfType: Bool
	            let configured: any Sendable
	            let above: __safeDI_Place?
	            let jump: __safeDI_Place?
	            let nearestOfTypeAbove: __safeDI_Place?
	            let configuredType: ObjectIdentifier
	            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
	            let depth: Int
	            let entered0: UInt64
	            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
	                self.slot = slot
	                self.isNearestOfType = isNearestOfType
	                self.configured = configured
	                self.above = above
	                let depthAbove = above?.depth ?? 0
	                let near = above?.jump
	                let nearDepth = near?.depth ?? 0
	                depth = depthAbove + 1
	                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
	                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
	                nearestOfTypeAbove = nearestAbove
	                configuredType = ObjectIdentifier(type(of: configured))
	                if isNearestOfType, let nearestAbove {
	                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
	                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
	                    nearestOfEachTypeAbove = nearestOfEachType
	                } else {
	                    nearestOfEachTypeAbove = [:]
	                }
	                let word = slot.map { $0 >> 6 } ?? -1
	                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
	                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
	            }
	            func has(_ slot: Int) -> Bool {
	                let bit: UInt64 = 1 << UInt64(slot & 63)
	                switch slot >> 6 {
	                case 0: return entered0 & bit != 0
	                default: return false
	                }
	            }
	        }
	        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
	            let configuration: Configuration
	            var top: __safeDI_Place?
	            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
	                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
	                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
	                if let candidate = place, candidate.configuredType != type {
	                    place = candidate.nearestOfEachTypeAbove[type]
	                }
	                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
	                return found.configuration
	            }
	            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
	                if var place = top, place.has(slot) {
	                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
	                        place = next
	                    }
	                    if let found = place.configured as? __safeDI_Configured<Handed> {
	                        return .init(configuration: found.configuration, top: place)
	                    }
	                }
	                if nearestOfType, let nearest = nearest(Handed.self) {
	                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
	                }
	                let configuration = handed()
	                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
	            }
	            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
	                .init(configuration: handed, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(configuration: handed), above: top))
	            }
	        }
	        let __safeDI_entered = __safeDI_Entered(configuration: ())
	        let service = if let safeDIBuilder = safeDIOverrides.service { safeDIBuilder() } else { S1279_Service.mock() }
	        let __safeDI_t2Builder__overrides = safeDIOverrides.t2Builder
	        @Sendable nonisolated func __safeDI_t2Builder(__safeDI_entered: __safeDI_Entered<S1279_T2.SafeDIMockConfiguration>) -> S1279_T2 {
	            let t0Builder = Instantiator<S1279_T0> { __safeDI_t0Builder(t2: $0, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.t0Builder)) }
	            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t0Builder) } else { S1279_T2(t0Builder: t0Builder) }
	        }
	        @Sendable nonisolated func __safeDI_t0Builder(t2: S1279_T2, __safeDI_entered: __safeDI_Entered<S1279_T0.SafeDIMockConfiguration>) -> S1279_T0 {
	            let t0Builder = SendableInstantiator<S1279_T2> { __safeDI_t2Builder(__safeDI_entered: __safeDI_entered.entering(1, S1279_T2.SafeDIMockConfiguration(), nearestOfType: true)) }
	            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t2, t0Builder, service) } else { S1279_T0(t2: t2, t0Builder: t0Builder, service: service) }
	        }
	        let t2Builder = SendableInstantiator<S1279_T2> { __safeDI_t2Builder(__safeDI_entered: __safeDI_entered.enteringNearest(__safeDI_t2Builder__overrides)) }
	        func __safeDI_t0Builder_(t2: S1279_T2, __safeDI_entered: __safeDI_Entered<S1279_T0.SafeDIMockConfiguration>) -> S1279_T0 {
	            let t0Builder = SendableInstantiator<S1279_T2> { __safeDI_t2Builder(__safeDI_entered: __safeDI_entered.entering(1, S1279_T2.SafeDIMockConfiguration(), nearestOfType: true)) }
	            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t2, t0Builder, service) } else { S1279_T0(t2: t2, t0Builder: t0Builder, service: service) }
	        }
	        let t0Builder = Instantiator<S1279_T0> { __safeDI_t0Builder_(t2: $0, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.t0Builder)) }
	        return S1279_Root1(t2Builder: t2Builder, t0Builder: t0Builder, service: service)
	    }
	}
	#endif
	"""

	/// The walk of `instantiatorRecords`' mock, whose builder of `T0` is `@Sendable nonisolated` everywhere.
	private static let instantiatorWalk = """
	#if DEBUG
	extension S1279_Root1 {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            service: (() -> S1279_Service)? = nil,
	            t2Builder: S1279_T2.SafeDIMockConfiguration = .init(),
	            t0Builder: S1279_T0.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                service: service,
	                t2Builder: t2Builder,
	                t0Builder: t0Builder
	            )
	        }

	        var service: (() -> S1279_Service)? { __safeDI_storage.service }
	        var t2Builder: S1279_T2.SafeDIMockConfiguration { __safeDI_storage.t2Builder }
	        var t0Builder: S1279_T0.SafeDIMockConfiguration { __safeDI_storage.t0Builder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                service: (() -> S1279_Service)?,
	                t2Builder: S1279_T2.SafeDIMockConfiguration,
	                t0Builder: S1279_T0.SafeDIMockConfiguration
	            ) {
	                self.service = service
	                self.t2Builder = t2Builder
	                self.t0Builder = t0Builder
	            }

	            let service: (() -> S1279_Service)?
	            let t2Builder: S1279_T2.SafeDIMockConfiguration
	            let t0Builder: S1279_T0.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S1279_Root1 {
	        let service = if let safeDIBuilder = safeDIOverrides.service { safeDIBuilder() } else { S1279_Service.mock() }
	        let __safeDI_t2Builder__overrides = safeDIOverrides.t2Builder
	        @Sendable nonisolated func __safeDI_t2Builder() -> S1279_T2 {
	            @Sendable nonisolated func __safeDI_t0Builder(t2: S1279_T2) -> S1279_T0 {
	                @Sendable nonisolated func __safeDI_t0Builder_S1279_T2() -> S1279_T2 {
	                    let t0Builder = Instantiator<S1279_T0> {
	                        __safeDI_t0Builder(t2: $0)
	                    }
	                    return if let safeDIBuilder = __safeDI_t2Builder__overrides.safeDIBuilder { safeDIBuilder(t0Builder) } else { S1279_T2(t0Builder: t0Builder) }
	                }
	                let t0Builder = SendableInstantiator<S1279_T2>(__safeDI_t0Builder_S1279_T2)
	                return if let safeDIBuilder = __safeDI_t2Builder__overrides.t0Builder.safeDIBuilder { safeDIBuilder(t2, t0Builder, service) } else { S1279_T0(t2: t2, t0Builder: t0Builder, service: service) }
	            }
	            let t0Builder = Instantiator<S1279_T0> {
	                __safeDI_t0Builder(t2: $0)
	            }
	            return if let safeDIBuilder = __safeDI_t2Builder__overrides.safeDIBuilder { safeDIBuilder(t0Builder) } else { S1279_T2(t0Builder: t0Builder) }
	        }
	        let t2Builder = SendableInstantiator<S1279_T2>(__safeDI_t2Builder)
	        let __safeDI_t0Builder__overrides = safeDIOverrides.t0Builder
	        @Sendable nonisolated func __safeDI_t0Builder(t2: S1279_T2) -> S1279_T0 {
	            @Sendable nonisolated func __safeDI_t0Builder_S1279_T2() -> S1279_T2 {
	                let t0Builder = Instantiator<S1279_T0> {
	                    __safeDI_t0Builder(t2: $0)
	                }
	                return S1279_T2(t0Builder: t0Builder)
	            }
	            let t0Builder = SendableInstantiator<S1279_T2>(__safeDI_t0Builder_S1279_T2)
	            return if let safeDIBuilder = __safeDI_t0Builder__overrides.safeDIBuilder { safeDIBuilder(t2, t0Builder, service) } else { S1279_T0(t2: t2, t0Builder: t0Builder, service: service) }
	        }
	        let t0Builder = Instantiator<S1279_T0> {
	            __safeDI_t0Builder(t2: $0)
	        }
	        return S1279_Root1(t2Builder: t2Builder, t0Builder: t0Builder, service: service)
	    }
	}
	#endif
	"""

	/// A mock whose records build `Badge` beneath a left-out edge from a configuration made with every default, handing `Badge(title:)` that configuration's `title`.
	private static let initializerDefaultRecords = """
	#if DEBUG
	extension Alpha {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            nextBuilder: Bravo.SafeDIMockConfiguration = .init(),
	            badge: Badge.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                nextBuilder: nextBuilder,
	                badge: badge
	            )
	        }

	        var nextBuilder: Bravo.SafeDIMockConfiguration { __safeDI_storage.nextBuilder }
	        var badge: Badge.SafeDIMockConfiguration { __safeDI_storage.badge }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                nextBuilder: Bravo.SafeDIMockConfiguration,
	                badge: Badge.SafeDIMockConfiguration
	            ) {
	                self.nextBuilder = nextBuilder
	                self.badge = badge
	            }

	            let nextBuilder: Bravo.SafeDIMockConfiguration
	            let badge: Badge.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Alpha {
	        final class __safeDI_Made<Configuration> {
	            init(_ make: @escaping () -> Configuration) {
	                self.make = make
	            }
	            lazy var configuration: Configuration = make()
	            let make: () -> Configuration
	        }
	        struct __safeDI_Configured<Configuration> {
	            let made: __safeDI_Made<Configuration>
	        }
	        final class __safeDI_Place {
	            let slot: Int?
	            let isNearestOfType: Bool
	            let configured: Any
	            let above: __safeDI_Place?
	            let jump: __safeDI_Place?
	            let nearestOfTypeAbove: __safeDI_Place?
	            let configuredType: ObjectIdentifier
	            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
	            let depth: Int
	            let isLeftOut: Bool
	            let entered0: UInt64
	            init(slot: Int?, isNearestOfType: Bool, configured: Any, isLeftOut: Bool, above: __safeDI_Place?) {
	                self.slot = slot
	                self.isNearestOfType = isNearestOfType
	                self.configured = configured
	                self.above = above
	                self.isLeftOut = isLeftOut
	                let depthAbove = above?.depth ?? 0
	                let near = above?.jump
	                let nearDepth = near?.depth ?? 0
	                depth = depthAbove + 1
	                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
	                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
	                nearestOfTypeAbove = nearestAbove
	                configuredType = ObjectIdentifier(type(of: configured))
	                if isNearestOfType, let nearestAbove {
	                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
	                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
	                    nearestOfEachTypeAbove = nearestOfEachType
	                } else {
	                    nearestOfEachTypeAbove = [:]
	                }
	                let word = slot.map { $0 >> 6 } ?? -1
	                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
	                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
	            }
	            func has(_ slot: Int) -> Bool {
	                let bit: UInt64 = 1 << UInt64(slot & 63)
	                switch slot >> 6 {
	                case 0: return entered0 & bit != 0
	                default: return false
	                }
	            }
	        }
	        struct __safeDI_Entered<Configuration> {
	            init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil, isLeftOut: Bool = false) {
	                self.init(made: __safeDI_Made(configuration), top: top, isLeftOut: isLeftOut)
	            }
	            init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?, isLeftOut: Bool = false) {
	                self.made = made
	                self.top = top
	                self.isLeftOut = isLeftOut
	            }
	            let made: __safeDI_Made<Configuration>
	            var configuration: Configuration { made.configuration }
	            let top: __safeDI_Place?
	            let isLeftOut: Bool
	            var leavingOut: __safeDI_Entered<Configuration> { .init(made: made, top: top, isLeftOut: true) }
	            func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
	                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
	                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
	                if let candidate = place, candidate.configuredType != type {
	                    place = candidate.nearestOfEachTypeAbove[type]
	                }
	                guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
	                return found.made
	            }
	            func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
	                if var place = top, place.has(slot) {
	                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
	                        place = next
	                    }
	                    if let found = place.configured as? __safeDI_Configured<Handed> {
	                        return .init(made: place.isLeftOut ? __safeDI_Made(handed) : found.made, top: place, isLeftOut: place.isLeftOut)
	                    }
	                }
	                if nearestOfType, let nearest = nearest(Handed.self) {
	                    return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), isLeftOut: false, above: top))
	                }
	                let made = __safeDI_Made(handed)
	                return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
	            }
	            func passing<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
	                .init(made: __safeDI_Made(handed), top: top, isLeftOut: isLeftOut)
	            }
	        }
	        let __safeDI_entered = __safeDI_Entered(configuration: ())
	        func __safeDI_nextBuilder(__safeDI_entered: __safeDI_Entered<Bravo.SafeDIMockConfiguration>) -> Bravo {
	            let nextBuilder = Instantiator<Alpha> {
	                __safeDI_nextBuilder_(__safeDI_entered: __safeDI_entered.leavingOut.entering(1, Alpha.SafeDIMockConfiguration()))
	            }
	            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(nextBuilder) } else { Bravo(nextBuilder: nextBuilder) }
	        }
	        func __safeDI_nextBuilder_(__safeDI_entered: __safeDI_Entered<Alpha.SafeDIMockConfiguration>) -> Alpha {
	            let nextBuilder = Instantiator<Bravo> { __safeDI_nextBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.isLeftOut ? Bravo.SafeDIMockConfiguration() : __safeDI_entered.configuration.nextBuilder)) }
	            let badge: Badge = __safeDI_badge(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? Badge.SafeDIMockConfiguration() : __safeDI_entered.configuration.badge))
	            return Alpha(nextBuilder: nextBuilder, badge: badge)
	        }
	        func __safeDI_badge(__safeDI_entered: __safeDI_Entered<Badge.SafeDIMockConfiguration>) -> Badge {
	            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(__safeDI_entered.configuration.title) } else { Badge(title: __safeDI_entered.configuration.title) }
	        }
	        let nextBuilder = Instantiator<Bravo> { __safeDI_nextBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.nextBuilder)) }
	        let badge: Badge = __safeDI_badge(__safeDI_entered: __safeDI_entered.passing(safeDIOverrides.badge))
	        return Alpha(nextBuilder: nextBuilder, badge: badge)
	    }
	}
	#endif
	"""

	/// The walk of `initializerDefaultRecords`' mock, which builds `Badge()` beneath the left-out edge.
	private static let initializerDefaultWalk = """
	#if DEBUG
	extension Alpha {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            nextBuilder: Bravo.SafeDIMockConfiguration = .init(),
	            badge: Badge.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                nextBuilder: nextBuilder,
	                badge: badge
	            )
	        }

	        var nextBuilder: Bravo.SafeDIMockConfiguration { __safeDI_storage.nextBuilder }
	        var badge: Badge.SafeDIMockConfiguration { __safeDI_storage.badge }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                nextBuilder: Bravo.SafeDIMockConfiguration,
	                badge: Badge.SafeDIMockConfiguration
	            ) {
	                self.nextBuilder = nextBuilder
	                self.badge = badge
	            }

	            let nextBuilder: Bravo.SafeDIMockConfiguration
	            let badge: Badge.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Alpha {
	        func __safeDI_nextBuilder() -> Bravo {
	            func __safeDI_nextBuilder_Alpha() -> Alpha {
	                let nextBuilder = Instantiator<Bravo>(__safeDI_nextBuilder)
	                func __safeDI_badge() -> Badge {
	                    return Badge()
	                }
	                let badge: Badge = __safeDI_badge()
	                return Alpha(nextBuilder: nextBuilder, badge: badge)
	            }
	            let nextBuilder = Instantiator<Alpha>(__safeDI_nextBuilder_Alpha)
	            return if let safeDIBuilder = safeDIOverrides.nextBuilder.safeDIBuilder { safeDIBuilder(nextBuilder) } else { Bravo(nextBuilder: nextBuilder) }
	        }
	        let nextBuilder = Instantiator<Bravo>(__safeDI_nextBuilder)
	        func __safeDI_badge() -> Badge {
	            return if let safeDIBuilder = safeDIOverrides.badge.safeDIBuilder { safeDIBuilder(safeDIOverrides.badge.title) } else { Badge(title: safeDIOverrides.badge.title) }
	        }
	        let badge: Badge = __safeDI_badge()
	        return Alpha(nextBuilder: nextBuilder, badge: badge)
	    }
	}
	#endif
	"""

	/// A mock whose records declare the parameter `lazyT0` of a cycle's builder function `SendableLazilyInstantiated<S1402_T0>`.
	private static let optionalParameterRecords = """
	extension S1402_T3 {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            service: (() -> S1402_Service)? = nil,
	            t0Builder: S1402_T0.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                service: service,
	                t0Builder: t0Builder
	            )
	        }

	        var service: (() -> S1402_Service)? { __safeDI_storage.service }
	        var t0Builder: S1402_T0.SafeDIMockConfiguration { __safeDI_storage.t0Builder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                service: (() -> S1402_Service)?,
	                t0Builder: S1402_T0.SafeDIMockConfiguration
	            ) {
	                self.service = service
	                self.t0Builder = t0Builder
	            }

	            let service: (() -> S1402_Service)?
	            let t0Builder: S1402_T0.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        lazyT0: SendableLazilyInstantiated<S1402_T0>,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S1402_T3 {
	        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
	            let configuration: Configuration
	        }
	        nonisolated final class __safeDI_Place: Sendable {
	            let slot: Int?
	            let isNearestOfType: Bool
	            let configured: any Sendable
	            let above: __safeDI_Place?
	            let jump: __safeDI_Place?
	            let nearestOfTypeAbove: __safeDI_Place?
	            let configuredType: ObjectIdentifier
	            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
	            let depth: Int
	            let entered0: UInt64
	            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
	                self.slot = slot
	                self.isNearestOfType = isNearestOfType
	                self.configured = configured
	                self.above = above
	                let depthAbove = above?.depth ?? 0
	                let near = above?.jump
	                let nearDepth = near?.depth ?? 0
	                depth = depthAbove + 1
	                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
	                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
	                nearestOfTypeAbove = nearestAbove
	                configuredType = ObjectIdentifier(type(of: configured))
	                if isNearestOfType, let nearestAbove {
	                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
	                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
	                    nearestOfEachTypeAbove = nearestOfEachType
	                } else {
	                    nearestOfEachTypeAbove = [:]
	                }
	                let word = slot.map { $0 >> 6 } ?? -1
	                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
	                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
	            }
	            func has(_ slot: Int) -> Bool {
	                let bit: UInt64 = 1 << UInt64(slot & 63)
	                switch slot >> 6 {
	                case 0: return entered0 & bit != 0
	                default: return false
	                }
	            }
	        }
	        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
	            let configuration: Configuration
	            var top: __safeDI_Place?
	            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
	                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
	                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
	                if let candidate = place, candidate.configuredType != type {
	                    place = candidate.nearestOfEachTypeAbove[type]
	                }
	                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
	                return found.configuration
	            }
	            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
	                if var place = top, place.has(slot) {
	                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
	                        place = next
	                    }
	                    if let found = place.configured as? __safeDI_Configured<Handed> {
	                        return .init(configuration: found.configuration, top: place)
	                    }
	                }
	                if nearestOfType, let nearest = nearest(Handed.self) {
	                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
	                }
	                let configuration = handed()
	                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
	            }
	        }
	        let __safeDI_entered = __safeDI_Entered(configuration: ())
	        let service = if let safeDIBuilder = safeDIOverrides.service { safeDIBuilder() } else { S1402_Service.mock() }
	        let __safeDI_t0Builder__overrides = safeDIOverrides.t0Builder
	        @Sendable nonisolated func __safeDI_t0Builder(lazyT0: SendableLazilyInstantiated<S1402_T0>, __safeDI_entered: __safeDI_Entered<S1402_T0.SafeDIMockConfiguration>) -> S1402_T0 {
	            let t3Builder = Instantiator<S1402_T3> { __safeDI_t3Builder(lazyT0: $0, __safeDI_entered: __safeDI_entered.entering(1, S1402_T3.SafeDIMockConfiguration(), nearestOfType: true)) }
	            let anyT3Builder = SendableErasedInstantiator<SendableLazilyInstantiated<S1402_T0>, S1402_AnyT3> { __safeDI_anyT3Builder(lazyT0: $0, __safeDI_entered: __safeDI_entered.entering(2, S1402_T3.SafeDIMockConfiguration(), nearestOfType: true)) }
	            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder, anyT3Builder, lazyT0, service) } else { S1402_T0(t3Builder: t3Builder, anyT3Builder: anyT3Builder, lazyT0: lazyT0, service: service) }
	        }
	        @Sendable nonisolated func __safeDI_t3Builder(lazyT0: SendableLazilyInstantiated<S1402_T0>, __safeDI_entered: __safeDI_Entered<S1402_T3.SafeDIMockConfiguration>) -> S1402_T3 {
	            let t0Builder = SendableInstantiator<S1402_T0> {
	                __safeDI_t0Builder(lazyT0: lazyT0, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.t0Builder))
	            }
	            return S1402_T3(lazyT0: lazyT0, t0Builder: t0Builder)
	        }
	        @Sendable nonisolated func __safeDI_anyT3Builder(lazyT0: SendableLazilyInstantiated<S1402_T0>, __safeDI_entered: __safeDI_Entered<S1402_T3.SafeDIMockConfiguration>) -> S1402_AnyT3 {
	            let t0Builder = SendableInstantiator<S1402_T0> {
	                __safeDI_t0Builder(lazyT0: lazyT0, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.t0Builder))
	            }
	            return S1402_AnyT3(S1402_T3(lazyT0: lazyT0, t0Builder: t0Builder))
	        }
	        let t0Builder = SendableInstantiator<S1402_T0> {
	            __safeDI_t0Builder(lazyT0: lazyT0, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_t0Builder__overrides))
	        }
	        return S1402_T3(lazyT0: lazyT0, t0Builder: t0Builder)
	    }
	}

	extension S1402_T3 {
	    /// Configuration for how this type is constructed within a mock tree.
	    nonisolated struct SafeDIMockConfiguration: Sendable {
	        init(
	            t0Builder: S1402_T0.SafeDIMockConfiguration = .init(),
	            _ safeDIBuilder: (@Sendable (SendableLazilyInstantiated<S1402_T0>, SendableInstantiator<S1402_T0>) -> S1402_T3)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                t0Builder: t0Builder,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var t0Builder: S1402_T0.SafeDIMockConfiguration { __safeDI_storage.t0Builder }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: (@Sendable (SendableLazilyInstantiated<S1402_T0>, SendableInstantiator<S1402_T0>) -> S1402_T3)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                t0Builder: S1402_T0.SafeDIMockConfiguration,
	                safeDIBuilder: (@Sendable (SendableLazilyInstantiated<S1402_T0>, SendableInstantiator<S1402_T0>) -> S1402_T3)?
	            ) {
	                self.t0Builder = t0Builder
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let t0Builder: S1402_T0.SafeDIMockConfiguration
	            let safeDIBuilder: (@Sendable (SendableLazilyInstantiated<S1402_T0>, SendableInstantiator<S1402_T0>) -> S1402_T3)?
	        }
	    }
	}
	"""

	/// The walk of `optionalParameterRecords`' mock, whose builder function declares `lazyT0` Optional, and is only called, with the mock's own `lazyT0`.
	private static let optionalParameterWalk = """
	extension S1402_T3 {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            service: (() -> S1402_Service)? = nil,
	            t0Builder: S1402_T0.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                service: service,
	                t0Builder: t0Builder
	            )
	        }

	        var service: (() -> S1402_Service)? { __safeDI_storage.service }
	        var t0Builder: S1402_T0.SafeDIMockConfiguration { __safeDI_storage.t0Builder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                service: (() -> S1402_Service)?,
	                t0Builder: S1402_T0.SafeDIMockConfiguration
	            ) {
	                self.service = service
	                self.t0Builder = t0Builder
	            }

	            let service: (() -> S1402_Service)?
	            let t0Builder: S1402_T0.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        lazyT0: SendableLazilyInstantiated<S1402_T0>,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S1402_T3 {
	        let service = if let safeDIBuilder = safeDIOverrides.service { safeDIBuilder() } else { S1402_Service.mock() }
	        let __safeDI_t0Builder__overrides = safeDIOverrides.t0Builder
	        @Sendable nonisolated func __safeDI_t0Builder(lazyT0: SendableLazilyInstantiated<S1402_T0>?) -> S1402_T0 {
	            func __safeDI_t3Builder(lazyT0: SendableLazilyInstantiated<S1402_T0>) -> S1402_T3 {
	                let t0Builder = SendableInstantiator<S1402_T0> {
	                    __safeDI_t0Builder(lazyT0: lazyT0)
	                }
	                return S1402_T3(lazyT0: lazyT0, t0Builder: t0Builder)
	            }
	            let t3Builder = Instantiator<S1402_T3> {
	                __safeDI_t3Builder(lazyT0: $0)
	            }
	            @Sendable nonisolated func __safeDI_anyT3Builder(lazyT0: SendableLazilyInstantiated<S1402_T0>) -> S1402_AnyT3 {
	                let t0Builder = SendableInstantiator<S1402_T0> {
	                    __safeDI_t0Builder(lazyT0: lazyT0)
	                }
	                return S1402_AnyT3(S1402_T3(lazyT0: lazyT0, t0Builder: t0Builder))
	            }
	            let anyT3Builder = SendableErasedInstantiator<SendableLazilyInstantiated<S1402_T0>, S1402_AnyT3> {
	                __safeDI_anyT3Builder(lazyT0: $0)
	            }
	            return if let safeDIBuilder = __safeDI_t0Builder__overrides.safeDIBuilder { safeDIBuilder(t3Builder, anyT3Builder, lazyT0, service) } else { S1402_T0(t3Builder: t3Builder, anyT3Builder: anyT3Builder, lazyT0: lazyT0, service: service) }
	        }
	        let t0Builder = SendableInstantiator<S1402_T0> {
	            __safeDI_t0Builder(lazyT0: lazyT0)
	        }
	        return S1402_T3(lazyT0: lazyT0, t0Builder: t0Builder)
	    }
	}

	extension S1402_T3 {
	    /// Configuration for how this type is constructed within a mock tree.
	    nonisolated struct SafeDIMockConfiguration: Sendable {
	        init(
	            t0Builder: S1402_T0.SafeDIMockConfiguration = .init(),
	            _ safeDIBuilder: (@Sendable (SendableLazilyInstantiated<S1402_T0>, SendableInstantiator<S1402_T0>) -> S1402_T3)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                t0Builder: t0Builder,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var t0Builder: S1402_T0.SafeDIMockConfiguration { __safeDI_storage.t0Builder }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: (@Sendable (SendableLazilyInstantiated<S1402_T0>, SendableInstantiator<S1402_T0>) -> S1402_T3)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                t0Builder: S1402_T0.SafeDIMockConfiguration,
	                safeDIBuilder: (@Sendable (SendableLazilyInstantiated<S1402_T0>, SendableInstantiator<S1402_T0>) -> S1402_T3)?
	            ) {
	                self.t0Builder = t0Builder
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let t0Builder: S1402_T0.SafeDIMockConfiguration
	            let safeDIBuilder: (@Sendable (SendableLazilyInstantiated<S1402_T0>, SendableInstantiator<S1402_T0>) -> S1402_T3)?
	        }
	    }
	}
	"""

	/// A mock whose cycle function takes a lazy cell that a node beneath receives only if available: the records hand
	/// the cell along and read it where `Reader` is built, after `Log`, as production does.
	private static let lazyLabelRecords = """
	#if DEBUG
	extension Root {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            tag: (() -> Tag)? = nil,
	            a: A.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                tag: tag,
	                a: a
	            )
	        }

	        var tag: (() -> Tag)? { __safeDI_storage.tag }
	        var a: A.SafeDIMockConfiguration { __safeDI_storage.a }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                tag: (() -> Tag)?,
	                a: A.SafeDIMockConfiguration
	            ) {
	                self.tag = tag
	                self.a = a
	            }

	            let tag: (() -> Tag)?
	            let a: A.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        final class __safeDI_Made<Configuration> {
	            init(_ make: @escaping () -> Configuration) {
	                self.make = make
	            }
	            lazy var configuration: Configuration = make()
	            let make: () -> Configuration
	        }
	        struct __safeDI_Configured<Configuration> {
	            let made: __safeDI_Made<Configuration>
	        }
	        final class __safeDI_Place {
	            let slot: Int?
	            let isNearestOfType: Bool
	            let configured: Any
	            let above: __safeDI_Place?
	            let jump: __safeDI_Place?
	            let nearestOfTypeAbove: __safeDI_Place?
	            let configuredType: ObjectIdentifier
	            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
	            let depth: Int
	            let entered0: UInt64
	            init(slot: Int?, isNearestOfType: Bool, configured: Any, above: __safeDI_Place?) {
	                self.slot = slot
	                self.isNearestOfType = isNearestOfType
	                self.configured = configured
	                self.above = above
	                let depthAbove = above?.depth ?? 0
	                let near = above?.jump
	                let nearDepth = near?.depth ?? 0
	                depth = depthAbove + 1
	                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
	                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
	                nearestOfTypeAbove = nearestAbove
	                configuredType = ObjectIdentifier(type(of: configured))
	                if isNearestOfType, let nearestAbove {
	                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
	                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
	                    nearestOfEachTypeAbove = nearestOfEachType
	                } else {
	                    nearestOfEachTypeAbove = [:]
	                }
	                let word = slot.map { $0 >> 6 } ?? -1
	                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
	                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
	            }
	            func has(_ slot: Int) -> Bool {
	                let bit: UInt64 = 1 << UInt64(slot & 63)
	                switch slot >> 6 {
	                case 0: return entered0 & bit != 0
	                default: return false
	                }
	            }
	        }
	        struct __safeDI_Entered<Configuration> {
	            init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil) {
	                self.init(made: __safeDI_Made(configuration), top: top)
	            }
	            init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?) {
	                self.made = made
	                self.top = top
	            }
	            let made: __safeDI_Made<Configuration>
	            var configuration: Configuration { made.configuration }
	            let top: __safeDI_Place?
	            func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
	                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
	                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
	                if let candidate = place, candidate.configuredType != type {
	                    place = candidate.nearestOfEachTypeAbove[type]
	                }
	                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
	                return found.made
	            }
	            func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
	                if var place = top, place.has(slot) {
	                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
	                        place = next
	                    }
	                    if let found = place.configured as? __safeDI_Configured<Handed> {
	                        return .init(made: found.made, top: place)
	                    }
	                }
	                if nearestOfType, let nearest = nearest(Handed.self) {
	                    return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), above: top))
	                }
	                let made = __safeDI_Made(handed)
	                return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), above: top))
	            }
	        }
	        let __safeDI_entered = __safeDI_Entered(configuration: ())
	        func __safeDI_tag(safeDIOverrides: (() -> Tag)?) -> Tag {
	            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Tag() }
	        }
	        let tag = LazilyInstantiated<Tag> {
	            __safeDI_tag(safeDIOverrides: safeDIOverrides.tag)
	        }
	        func __safeDI_a(tag: LazilyInstantiated<Tag>, __safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
	            let log = if let safeDIBuilder = __safeDI_entered.configuration.log { safeDIBuilder() } else { Log() }
	            let reader = if let safeDIBuilder = __safeDI_entered.configuration.reader { safeDIBuilder(tag.instance) } else { Reader(tag: tag.instance) }
	            let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.bBuilder)) }
	            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(log, reader, bBuilder) } else { A(log: log, reader: reader, bBuilder: bBuilder) }
	        }
	        func __safeDI_bBuilder(__safeDI_entered: __safeDI_Entered<B.SafeDIMockConfiguration>) -> B {
	            let tag = LazilyInstantiated<Tag> {
	                __safeDI_tag(safeDIOverrides: __safeDI_entered.configuration.tag)
	            }
	            let a: A = __safeDI_a(tag: tag, __safeDI_entered: __safeDI_entered.entering(0, A.SafeDIMockConfiguration()))
	            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(tag, a) } else { B(tag: tag, a: a) }
	        }
	        let a: A = __safeDI_a(tag: tag, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a))
	        return Root(tag: tag, a: a)
	    }
	}
	#endif
	"""

	/// The same root's walk, which reads the cell at each call of the cycle function, before `Log`.
	private static let lazyLabelWalk = """
	#if DEBUG
	extension Root {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            tag: (() -> Tag)? = nil,
	            a: A.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                tag: tag,
	                a: a
	            )
	        }

	        var tag: (() -> Tag)? { __safeDI_storage.tag }
	        var a: A.SafeDIMockConfiguration { __safeDI_storage.a }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                tag: (() -> Tag)?,
	                a: A.SafeDIMockConfiguration
	            ) {
	                self.tag = tag
	                self.a = a
	            }

	            let tag: (() -> Tag)?
	            let a: A.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        func __safeDI_tag() -> Tag {
	            if let safeDIBuilder = safeDIOverrides.tag { safeDIBuilder() } else { Tag() }
	        }
	        let tag = LazilyInstantiated<Tag>(__safeDI_tag)
	        func __safeDI_a(tag: Tag?) -> A {
	            let log = if let safeDIBuilder = safeDIOverrides.a.log { safeDIBuilder() } else { Log() }
	            let reader = if let safeDIBuilder = safeDIOverrides.a.reader { safeDIBuilder(tag) } else { Reader(tag: tag) }
	            func __safeDI_bBuilder() -> B {
	                func __safeDI_tag() -> Tag {
	                    if let safeDIBuilder = safeDIOverrides.a.bBuilder.tag { safeDIBuilder() } else { Tag() }
	                }
	                let tag = LazilyInstantiated<Tag>(__safeDI_tag)
	                let a: A = __safeDI_a(tag: tag.instance)
	                return if let safeDIBuilder = safeDIOverrides.a.bBuilder.safeDIBuilder { safeDIBuilder(tag, a) } else { B(tag: tag, a: a) }
	            }
	            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
	            return if let safeDIBuilder = safeDIOverrides.a.safeDIBuilder { safeDIBuilder(log, reader, bBuilder) } else { A(log: log, reader: reader, bBuilder: bBuilder) }
	        }
	        let a: A = __safeDI_a(tag: tag.instance)
	        return Root(tag: tag, a: a)
	    }
	}
	#endif
	"""

	/// A mock that hands another type's public mock, which no text here declares, a builder of its places made from the
	/// closure the mock takes.
	private static let handedPlacesRecords = """
	#if DEBUG
	extension S6_OverriddenScreen {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            overriddenSession: (() -> S6_OverriddenSession)? = nil,
	            overriddenDetail: ((S6_OverriddenSession, @escaping () -> any S6_OverriddenPlace1Api) -> S6_OverriddenDetail)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                overriddenSession: overriddenSession,
	                overriddenDetail: overriddenDetail
	            )
	        }

	        var overriddenSession: (() -> S6_OverriddenSession)? { __safeDI_storage.overriddenSession }
	        var overriddenDetail: ((S6_OverriddenSession, @escaping () -> any S6_OverriddenPlace1Api) -> S6_OverriddenDetail)? { __safeDI_storage.overriddenDetail }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                overriddenSession: (() -> S6_OverriddenSession)?,
	                overriddenDetail: ((S6_OverriddenSession, @escaping () -> any S6_OverriddenPlace1Api) -> S6_OverriddenDetail)?
	            ) {
	                self.overriddenSession = overriddenSession
	                self.overriddenDetail = overriddenDetail
	            }

	            let overriddenSession: (() -> S6_OverriddenSession)?
	            let overriddenDetail: ((S6_OverriddenSession, @escaping () -> any S6_OverriddenPlace1Api) -> S6_OverriddenDetail)?
	        }
	    }

	    static func mock(
	        s6_OverriddenPlace1ApiBuilder: (() -> any S6_OverriddenPlace1Api)? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S6_OverriddenScreen {
	        let overriddenSession: S6_OverriddenSession = if let safeDIBuilder = safeDIOverrides.overriddenSession { safeDIBuilder() } else { S6_OverriddenSession.instantiate() }
	        func __safeDI_overriddenDetail() -> S6_OverriddenDetail {
	            func __safeDI_s6_OverriddenPlace1ApiBuilder_S6_OverriddenDetail_overriddenApi() -> any S6_OverriddenPlace1Api {
	                let overriddenApi: any S6_OverriddenPlace1Api = S6_OverriddenLive()
	                return overriddenApi
	            }
	            func __safeDI_s6_OverriddenPlace1ApiBuilder_S6_OverriddenDetail() -> S6_OverriddenDetail.SafeDIMockScope_S6_OverriddenPlace1Api.__safeDI_Builder<any S6_OverriddenPlace1Api> {
	                .init(overriddenApi: { _ in __safeDI_s6_OverriddenPlace1ApiBuilder_S6_OverriddenDetail_overriddenApi() })
	            }
	            _ = S6_OverriddenDetail.__safeDI_S6_OverriddenDetail_mock_2D5FDF86027E0A43.self // If this line does not compile, add the SafeDI plugin to the target that declares S6_OverriddenDetail.
	            return if let safeDIBuilder = safeDIOverrides.overriddenDetail { safeDIBuilder(overriddenSession, { if let s6_OverriddenPlace1ApiBuilder { s6_OverriddenPlace1ApiBuilder() } else { __safeDI_s6_OverriddenPlace1ApiBuilder_S6_OverriddenDetail_overriddenApi() } }) } else { S6_OverriddenDetail.__safeDI_mock(overriddenSession: overriddenSession, s6_OverriddenPlace1ApiBuilder: s6_OverriddenPlace1ApiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_s6_OverriddenPlace1ApiBuilder_S6_OverriddenDetail()) }
	        }
	        let overriddenDetail: S6_OverriddenDetail = __safeDI_overriddenDetail()
	        return S6_OverriddenScreen(overriddenSession: overriddenSession, overriddenDetail: overriddenDetail)
	    }
	}
	#endif
	"""

	/// A module-level configuration of a public mock, as the generator writes one.
	private static let leafConfiguration = """
	/// Configuration for how `Leaf` is constructed within the public mock trees of module `Feature`.
	nonisolated public struct __safeDI_Feature_Leaf_MockConfiguration {
	    public init(
	        kind: (() -> Kind)? = nil,
	        _ safeDIBuilder: ((Kind) -> Leaf)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            kind: kind,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var kind: (() -> Kind)? { __safeDI_storage.kind }
	    public var safeDIBuilder: ((Kind) -> Leaf)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            kind: (() -> Kind)?,
	            safeDIBuilder: ((Kind) -> Leaf)?
	        ) {
	            self.kind = kind
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let kind: (() -> Kind)?
	        let safeDIBuilder: ((Kind) -> Leaf)?
	    }
	}
	"""

	/// The same root's walk.
	private static let handedPlacesWalk = """
	#if DEBUG
	extension S6_OverriddenScreen {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            overriddenSession: (() -> S6_OverriddenSession)? = nil,
	            overriddenDetail: ((S6_OverriddenSession, @escaping () -> any S6_OverriddenPlace1Api) -> S6_OverriddenDetail)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                overriddenSession: overriddenSession,
	                overriddenDetail: overriddenDetail
	            )
	        }

	        var overriddenSession: (() -> S6_OverriddenSession)? { __safeDI_storage.overriddenSession }
	        var overriddenDetail: ((S6_OverriddenSession, @escaping () -> any S6_OverriddenPlace1Api) -> S6_OverriddenDetail)? { __safeDI_storage.overriddenDetail }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                overriddenSession: (() -> S6_OverriddenSession)?,
	                overriddenDetail: ((S6_OverriddenSession, @escaping () -> any S6_OverriddenPlace1Api) -> S6_OverriddenDetail)?
	            ) {
	                self.overriddenSession = overriddenSession
	                self.overriddenDetail = overriddenDetail
	            }

	            let overriddenSession: (() -> S6_OverriddenSession)?
	            let overriddenDetail: ((S6_OverriddenSession, @escaping () -> any S6_OverriddenPlace1Api) -> S6_OverriddenDetail)?
	        }
	    }

	    static func mock(
	        s6_OverriddenPlace1ApiBuilder: (() -> any S6_OverriddenPlace1Api)? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S6_OverriddenScreen {
	        let overriddenSession = if let safeDIBuilder = safeDIOverrides.overriddenSession { safeDIBuilder() } else { S6_OverriddenSession.instantiate() }
	        func __safeDI_overriddenDetail() -> S6_OverriddenDetail {
	            func __safeDI_s6_OverriddenPlace1ApiBuilder_S6_OverriddenDetail_overriddenApi() -> any S6_OverriddenPlace1Api {
	                let overriddenApi: any S6_OverriddenPlace1Api = S6_OverriddenLive()
	                return overriddenApi
	            }
	            func __safeDI_s6_OverriddenPlace1ApiBuilder_S6_OverriddenDetail() -> S6_OverriddenDetail.SafeDIMockScope_S6_OverriddenPlace1Api.__safeDI_Builder<any S6_OverriddenPlace1Api> {
	                .init(overriddenApi: { _ in __safeDI_s6_OverriddenPlace1ApiBuilder_S6_OverriddenDetail_overriddenApi() })
	            }
	            _ = S6_OverriddenDetail.__safeDI_S6_OverriddenDetail_mock_2D5FDF86027E0A43.self // If this line does not compile, add the SafeDI plugin to the target that declares S6_OverriddenDetail.
	            return if let safeDIBuilder = safeDIOverrides.overriddenDetail { safeDIBuilder(overriddenSession, { if let s6_OverriddenPlace1ApiBuilder { s6_OverriddenPlace1ApiBuilder() } else { __safeDI_s6_OverriddenPlace1ApiBuilder_S6_OverriddenDetail_overriddenApi() } }) } else { S6_OverriddenDetail.__safeDI_mock(overriddenSession: overriddenSession, s6_OverriddenPlace1ApiBuilder: s6_OverriddenPlace1ApiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_s6_OverriddenPlace1ApiBuilder_S6_OverriddenDetail()) }
	        }
	        let overriddenDetail: S6_OverriddenDetail = __safeDI_overriddenDetail()
	        return S6_OverriddenScreen(overriddenSession: overriddenSession, overriddenDetail: overriddenDetail)
	    }
	}
	#endif
	"""

	/// A public mock laid out from node records whose place beneath a child is built by the builder of places `mock()`
	/// makes from the closure it takes, which takes nothing.
	private static let publicPlacesRecords = """
	#if DEBUG
	extension Panel {
	    nonisolated public enum SafeDIMockScope_Service {
	        nonisolated public struct row_Values {}

	        nonisolated public enum Row_Scope {
	            nonisolated public struct service_Values {}

	            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
	            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
	                public let service: (service_Values) -> __safeDI_Built

	                public init(service: @escaping (service_Values) -> __safeDI_Built) {
	                    self.service = service
	                }

	                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
	                    self.init(service: { _ in __safeDI_builder() })
	                }
	            }
	        }

	        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
	        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
	            public let row: (row_Values) -> SafeDIMockScope_Service.Row_Scope.__safeDI_Builder<__safeDI_Built>

	            public init(row: @escaping (row_Values) -> SafeDIMockScope_Service.Row_Scope.__safeDI_Builder<__safeDI_Built>) {
	                self.row = row
	            }

	            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
	                self.init(row: { _ in .init(__safeDI_noScope: __safeDI_builder) })
	            }
	        }
	    }

	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            row: __safeDI_Row_MockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                row: row
	            )
	        }

	        public var row: __safeDI_Row_MockConfiguration { __safeDI_storage.row }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                row: __safeDI_Row_MockConfiguration
	            ) {
	                self.row = row
	            }

	            let row: __safeDI_Row_MockConfiguration
	        }
	    }

	    public static func mock(
	        serviceBuilder: @escaping () -> any Service,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Panel {
	        Panel.__safeDI_mock(serviceBuilder: .init(__safeDI_noScope: serviceBuilder), safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        serviceBuilder __safeDI_serviceBuilder: Panel.SafeDIMockScope_Service.__safeDI_Builder<any Service>,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Panel {
	        let __safeDI_serviceBuilder_row = __safeDI_serviceBuilder.row(SafeDIMockScope_Service.row_Values())
	        func __safeDI_row(safeDIOverrides: __safeDI_Row_MockConfiguration) -> Row {
	            let service: any Service = __safeDI_serviceBuilder_row.service(SafeDIMockScope_Service.Row_Scope.service_Values())
	            return Row.__safeDI_init(service: service, size: safeDIOverrides.size, safeDIBuilder: safeDIOverrides.safeDIBuilder)
	        }
	        let row: Row = __safeDI_row(safeDIOverrides: safeDIOverrides.row)
	        return Panel(row: row)
	    }
	}

	extension Panel {
	    public enum __safeDI_Panel_mock_B706D085DDE066FA {}
	}
	#endif
	"""

	/// The same root's walk, which reads the child's configuration where the records hand it to the child's function.
	private static let publicPlacesWalk = """
	#if DEBUG
	extension Panel {
	    nonisolated public enum SafeDIMockScope_Service {
	        nonisolated public struct row_Values {}

	        nonisolated public enum Row_Scope {
	            nonisolated public struct service_Values {}

	            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
	            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
	                public let service: (service_Values) -> __safeDI_Built

	                public init(service: @escaping (service_Values) -> __safeDI_Built) {
	                    self.service = service
	                }

	                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
	                    self.init(service: { _ in __safeDI_builder() })
	                }
	            }
	        }

	        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
	        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
	            public let row: (row_Values) -> SafeDIMockScope_Service.Row_Scope.__safeDI_Builder<__safeDI_Built>

	            public init(row: @escaping (row_Values) -> SafeDIMockScope_Service.Row_Scope.__safeDI_Builder<__safeDI_Built>) {
	                self.row = row
	            }

	            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
	                self.init(row: { _ in .init(__safeDI_noScope: __safeDI_builder) })
	            }
	        }
	    }

	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            row: __safeDI_Row_MockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                row: row
	            )
	        }

	        public var row: __safeDI_Row_MockConfiguration { __safeDI_storage.row }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                row: __safeDI_Row_MockConfiguration
	            ) {
	                self.row = row
	            }

	            let row: __safeDI_Row_MockConfiguration
	        }
	    }

	    public static func mock(
	        serviceBuilder: @escaping () -> any Service,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Panel {
	        Panel.__safeDI_mock(serviceBuilder: .init(__safeDI_noScope: serviceBuilder), safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        serviceBuilder __safeDI_serviceBuilder: Panel.SafeDIMockScope_Service.__safeDI_Builder<any Service>,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Panel {
	        let __safeDI_serviceBuilder_row = __safeDI_serviceBuilder.row(SafeDIMockScope_Service.row_Values())
	        func __safeDI_row() -> Row {
	            let service: any Service = __safeDI_serviceBuilder_row.service(SafeDIMockScope_Service.Row_Scope.service_Values())
	            return Row.__safeDI_init(service: service, size: safeDIOverrides.row.size, safeDIBuilder: safeDIOverrides.row.safeDIBuilder)
	        }
	        let row: Row = __safeDI_row()
	        return Panel(row: row)
	    }
	}

	extension Panel {
	    public enum __safeDI_Panel_mock_B706D085DDE066FA {}
	}
	#endif
	"""

	/// The same root's walk, whose function captures the configuration.
	private static let ifAvailableWalk = """
	#if DEBUG
	extension S3201_IfAvailableRoot {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            ifAvailableScreen: S3201_IfAvailableScreen.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                ifAvailableScreen: ifAvailableScreen
	            )
	        }

	        var ifAvailableScreen: S3201_IfAvailableScreen.SafeDIMockConfiguration { __safeDI_storage.ifAvailableScreen }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                ifAvailableScreen: S3201_IfAvailableScreen.SafeDIMockConfiguration
	            ) {
	                self.ifAvailableScreen = ifAvailableScreen
	            }

	            let ifAvailableScreen: S3201_IfAvailableScreen.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S3201_IfAvailableRoot {
	        func __safeDI_ifAvailableScreen() -> S3201_IfAvailableScreen {
	            let ifAvailableToken = if let safeDIBuilder = safeDIOverrides.ifAvailableScreen.ifAvailableToken { safeDIBuilder() } else { S3201_AnyIfAvailableToken(S3201_IfAvailableToken()) }
	            let ifAvailableLeaf = if let safeDIBuilder = safeDIOverrides.ifAvailableScreen.ifAvailableLeaf { safeDIBuilder(ifAvailableToken) } else { S3201_IfAvailableLeaf(ifAvailableToken: ifAvailableToken) }
	            return if let safeDIBuilder = safeDIOverrides.ifAvailableScreen.safeDIBuilder { safeDIBuilder(ifAvailableLeaf, ifAvailableToken) } else { S3201_IfAvailableScreen(ifAvailableLeaf: ifAvailableLeaf, ifAvailableToken: ifAvailableToken) }
	        }
	        let ifAvailableScreen: S3201_IfAvailableScreen = __safeDI_ifAvailableScreen()
	        return S3201_IfAvailableRoot(ifAvailableScreen: ifAvailableScreen)
	    }
	}
	#endif
	"""

	/// Seed 3169's `ActorStore`, laid out from records, whose worker and helper are built by their homes.
	private static let actorStoreRecords = """
	#if DEBUG
	extension S3169_ActorStore {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            actorWorker: S3169_ActorWorker.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                actorWorker: actorWorker
	            )
	        }

	        var actorWorker: S3169_ActorWorker.SafeDIMockConfiguration { __safeDI_storage.actorWorker }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                actorWorker: S3169_ActorWorker.SafeDIMockConfiguration
	            ) {
	                self.actorWorker = actorWorker
	            }

	            let actorWorker: S3169_ActorWorker.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S3169_ActorStore {
	        func __safeDI_actorWorker(safeDIOverrides: S3169_ActorWorker.SafeDIMockConfiguration) -> S3169_ActorWorker {
	            let actorHelper: S3169_ActorHelper = S3169_ActorHelper.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.actorHelper)
	            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(actorHelper) } else { S3169_ActorWorker(actorHelper: actorHelper) }
	        }
	        let actorWorker: S3169_ActorWorker = __safeDI_actorWorker(safeDIOverrides: safeDIOverrides.actorWorker)
	        return S3169_ActorStore(actorWorker: actorWorker)
	    }
	}
	#endif
	"""

	private static let actorStoreHomes = ["""
	extension S3169_ActorWorker {
	    static func __safeDI_mockBuilder(safeDIOverrides: S3169_ActorWorker.SafeDIMockConfiguration) -> S3169_ActorWorker {
	        let actorHelper: S3169_ActorHelper = S3169_ActorHelper.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.actorHelper)
	        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(actorHelper) } else { S3169_ActorWorker(actorHelper: actorHelper) }
	    }
	}
	""", """
	extension S3169_ActorHelper {
	    static func __safeDI_mockBuilder(safeDIOverrides: S3169_ActorHelper.SafeDIMockConfiguration) -> S3169_ActorHelper {
	        func __safeDI_actorChild(safeDIOverrides: (() -> S3169_ActorChild)?) -> S3169_ActorChild {
	            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { S3169_ActorChild() }
	        }
	        let actorChild = LazilyInstantiated<S3169_ActorChild> {
	            __safeDI_actorChild(safeDIOverrides: safeDIOverrides.actorChild)
	        }
	        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(actorChild) } else { S3169_ActorHelper(actorChild: actorChild) }
	    }
	}
	"""]

	/// The same root's walk, whose functions nest.
	private static let actorStoreWalk = """
	#if DEBUG
	extension S3169_ActorStore {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            actorWorker: S3169_ActorWorker.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                actorWorker: actorWorker
	            )
	        }

	        var actorWorker: S3169_ActorWorker.SafeDIMockConfiguration { __safeDI_storage.actorWorker }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                actorWorker: S3169_ActorWorker.SafeDIMockConfiguration
	            ) {
	                self.actorWorker = actorWorker
	            }

	            let actorWorker: S3169_ActorWorker.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S3169_ActorStore {
	        let __safeDI_actorWorker__overrides = safeDIOverrides.actorWorker
	        func __safeDI_actorWorker() -> S3169_ActorWorker {
	            func __safeDI_actorHelper() -> S3169_ActorHelper {
	                func __safeDI_actorChild() -> S3169_ActorChild {
	                    if let safeDIBuilder = __safeDI_actorWorker__overrides.actorHelper.actorChild { safeDIBuilder() } else { S3169_ActorChild() }
	                }
	                let actorChild = LazilyInstantiated<S3169_ActorChild>(__safeDI_actorChild)
	                return if let safeDIBuilder = __safeDI_actorWorker__overrides.actorHelper.safeDIBuilder { safeDIBuilder(actorChild) } else { S3169_ActorHelper(actorChild: actorChild) }
	            }
	            let actorHelper: S3169_ActorHelper = __safeDI_actorHelper()
	            return if let safeDIBuilder = __safeDI_actorWorker__overrides.safeDIBuilder { safeDIBuilder(actorHelper) } else { S3169_ActorWorker(actorHelper: actorHelper) }
	        }
	        let actorWorker: S3169_ActorWorker = __safeDI_actorWorker()
	        return S3169_ActorStore(actorWorker: actorWorker)
	    }
	}
	#endif
	"""

	/// A module's combined output in 2.4.5's form: an import under its condition, a mock with its overrides and a builder,
	/// and a public mock's configuration.
	private static let moduleOutput = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.

	#if canImport(Feature)
	import Feature
	#endif

	#if DEBUG
	extension Leaf {
	    struct SafeDIOverrides {
	        init(kind: (() -> Kind)? = nil) {
	            __safeDI_storage = kind?()
	        }

	        private let __safeDI_storage: Kind?
	    }

	    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Leaf {
	        func __safeDI_kindBuilder() -> Kind {
	            Kind()
	        }
	        let kindBuilder = Instantiator<Kind> { __safeDI_kindBuilder() }
	        return Leaf(kindBuilder: kindBuilder)
	    }
	}

	public struct __safeDI_Feature_Leaf_MockConfiguration {
	    public init(kind: (@Sendable () -> Kind)? = nil) {
	        self.kind = kind
	    }

	    public var kind: (@Sendable () -> Kind)? = nil
	}
	#endif

	"""

	/// A mock with an override of a value and a configuration of a child, each read by an `if let`.
	private static let overriddenLeaf = """
	extension Leaf {
	    struct SafeDIOverrides {
	        init(
	            kind: (() -> Kind)? = nil,
	            child: Child.SafeDIMockConfiguration = .init()
	        ) {
	            self.kind = kind
	            self.child = child
	        }

	        let kind: (() -> Kind)?
	        let child: Child.SafeDIMockConfiguration
	    }

	    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Leaf {
	        let kind = if let safeDIBuilder = safeDIOverrides.kind { safeDIBuilder() } else { Kind() }
	        let child = if let safeDIBuilder = safeDIOverrides.child.safeDIBuilder { safeDIBuilder(kind) } else { Child(kind: kind) }
	        return Leaf(kind: kind, child: child)
	    }
	}
	"""
}
