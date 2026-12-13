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

/// The "loop's own overrides" draw (`GraphFuzzerLoopOwnOverridesDraw`), judged by `GraphFuzzerLoopOwnOverridesOracle`.
struct SafeDIToolGraphFuzzerLoopOwnOverridesDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLoopOwnOverridesDraw.draw(seed: seed)
			let second = GraphFuzzerLoopOwnOverridesDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLoopOwnOverridesDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLoopOwnOverridesDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLoopOwnOverridesDraw.probePaths(of: first) == GraphFuzzerLoopOwnOverridesDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLoopOwnOverridesDraw.draw(seed:))
		for wrapper in GraphFuzzerLoopOwnOverridesDraw.Wrapper.allCases {
			#expect(draws.contains { $0.wrapper == wrapper && $0.isTheFixShape }, "wrapper \(wrapper)")
		}
		for loopThroughPage in [false, true] {
			#expect(draws.contains { $0.loopThroughPage == loopThroughPage && $0.isTheFixShape }, "page \(loopThroughPage)")
		}
		for noteTakesStamp in [false, true] {
			#expect(draws.contains { $0.noteTakesStamp == noteTakesStamp && $0.isTheFixShape }, "stamp \(noteTakesStamp)")
		}
		for notePublicMock in [false, true] {
			#expect(draws.contains { $0.notePublicMock == notePublicMock && $0.isTheFixShape }, "public mock \(notePublicMock)")
		}
		// The cell not drawn: a public mock of a `Note` that builds itself again through a `Sendable` instantiator.
		#expect(!draws.contains { $0.notePublicMock && $0.wrapper.isSendable && !$0.loopThroughPage })
		for throughInstantiator in [false, true] {
			#expect(draws.contains { $0.rootHoldsFolderThroughInstantiator == throughInstantiator }, "folder through instantiator \(throughInstantiator)")
		}
		for onlyIfAvailable in [false, true] {
			#expect(draws.contains { $0.editorReceivesNoteOnlyIfAvailable == onlyIfAvailable }, "only if available \(onlyIfAvailable)")
		}
		for order in 0...5 {
			#expect(draws.contains { $0.rootOrder == order }, "order \(order)")
		}
		// `Folder` building `editorBuilder` itself, whose `Note`s read `Folder`'s own field.
		#expect(draws.contains { $0.folderBuildsEditor })
		// Reads of a configuration of the feature module's type and of the app module's.
		#expect(draws.contains { $0.spellCheckerInFeatureModule })
		#expect(draws.contains { !$0.spellCheckerInFeatureModule })
		// The loop's types in the feature module, beneath the app module's `Root` and `Folder`, and in the app module.
		for loopInFeatureModule in [false, true] {
			#expect(draws.contains { $0.loopInFeatureModule == loopInFeatureModule && $0.isTheFixShape }, "loop in feature module \(loopInFeatureModule)")
		}
		// `Folder`, the level that hides `mock()`'s overrides, in the feature module and in the app module.
		for folderInFeatureModule in [false, true] {
			#expect(draws.contains { $0.folderInFeatureModule == folderInFeatureModule && $0.isTheFixShape }, "folder in feature module \(folderInFeatureModule)")
		}
		// `Note` and `Page` receiving `editorBuilder`, the field the fix reads, required and only if available.
		for onlyIfAvailable in [false, true] {
			#expect(draws.contains { $0.noteReceivesEditorOnlyIfAvailable == onlyIfAvailable && $0.isTheFixShape }, "note receives editor only if available \(onlyIfAvailable)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "integration \(integration)")
		}
	}

	@Test
	func draw_drawsTheFixShapeAtLeastTheJudgedFloor_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLoopOwnOverridesDraw.draw(seed:))
		#expect(draws.count(where: \.isTheFixShape) >= Self.judgedSeedFloor, "The fix's shape is drawn at least as often as the judged floor")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerLoopOwnOverridesOracle.isAccepted(GraphFuzzerLoopOwnOverridesDraw.draw(seed: seed))
		}
		let acceptedCount = accepted.count(where: \.self)
		#expect(acceptedCount >= Self.acceptedSeedFloor, "\(acceptedCount) of \(seeds.count) accepted")
	}

	// The template's `knownIssues_areAmongTheFloorsSeeds_forEveryEntry` and `outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds`
	// are not kept: the draw has no known issue, so every floor seed is expected to pass (`outcomes_pass_inTheFloorsSeeds`).

	/// Judges every seed of the floor, in one batch of the comparator, and expects each to pass.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let outcomes = try await Self.floorOutcomes.value
		try #require(outcomes.count == Int(Self.floorSeedCount))
		for (seed, outcome) in zip(UInt64(0)..<Self.floorSeedCount, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// A draw whose oracle judges nothing fails here. It reads the same batch as the test above, compiled once.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_judgeAtLeastTheFloor_inTheFloorsSeeds() async throws {
		let judgedCount = try await Self.floorOutcomes.value.count(where: \.isJudged)
		#expect(judgedCount >= Self.judgedSeedFloor, "\(judgedCount) of \(Self.floorSeedCount) judged")
	}

	/// The floor's seeds judged in one batch, shared by the tests that read them.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let floorOutcomes = SharedTestWork {
		try await GraphFuzzerLoopOwnOverridesOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map(GraphFuzzerLoopOwnOverridesDraw.draw(seed:)))
	}

	/// With the fix reverted, each of these seeds' mocks does not compile ("value of type
	/// 'S<seed>_Folder.SafeDIMockConfiguration' has no member 'editorBuilder'"); with the fix, each reads what 2.4.5 reads.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forTheSeedsThatReFindTheFix() async throws {
		let outcomes = try await GraphFuzzerLoopOwnOverridesOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerLoopOwnOverridesDraw.draw(seed:)))
		try #require(outcomes.count == Self.reFindingSeeds.count)
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	@Test
	func reFindingSeeds_areOfTheFixShape_whenDrawn() {
		#expect(Self.reFindingSeeds.count >= 3)
		for draw in Self.reFindingSeeds.map(GraphFuzzerLoopOwnOverridesDraw.draw(seed:)) {
			#expect(draw.isTheFixShape, "Seed \(draw.seed) is not of the fix's shape")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherInstance() async throws {
		let seeds = [Self.reFindingSeeds[0]]
		let outcomes = try await GraphFuzzerLoopOwnOverridesOracle.outcomes(of: seeds.map(GraphFuzzerLoopOwnOverridesDraw.draw(seed:))) { draw in
			GraphFuzzerLoopOwnOverridesDraw.probePaths(of: draw).map { GraphFuzzerLoopOwnOverridesDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "a read the draw never makes") }
		}
		#expect(outcomes.count == seeds.count)
		for (seed, outcome) in zip(seeds, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(seed) is not failed by a probe that expects another instance: \(outcome)")
				continue
			}
		}
	}

	/// A graph with no probe is not judged: it does not pass and does not count toward the judged floor, and the graphs
	/// beside it are judged as usual.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayNoProbes_whenAGraphHasNoProbe() async throws {
		let seeds = Array(Self.reFindingSeeds.prefix(2))
		let outcomes = try await GraphFuzzerLoopOwnOverridesOracle.outcomes(of: seeds.map(GraphFuzzerLoopOwnOverridesDraw.draw(seed:))) { draw in
			draw.seed == seeds[0] ? [] : GraphFuzzerLoopOwnOverridesDraw.probePaths(of: draw)
		}
		#expect(outcomes == [.noProbes, .passed])
	}

	/// A graph with no probe does not count toward the judged floor.
	@Test
	func isJudged_isFalse_forAGraphWithNoProbes() {
		#expect(!GraphFuzzerLoopOwnOverridesOracle.Outcome.noProbes.isJudged)
	}

	/// The oracle fails a graph whose generated code does not compile, so a pass means the code was compiled.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDoesNotCompile_whenTheGeneratedCodeIsBroken() async throws {
		let outcomes = try await GraphFuzzerLoopOwnOverridesOracle.outcomes(of: [GraphFuzzerLoopOwnOverridesDraw.draw(seed: Self.oneFilePerModuleSeed)], editingGeneratedCode: { generatedCode in
			generatedCode + "\nlet brokenOnPurpose: Int = \"not an integer\"\n"
		})
		#expect(outcomes == [.generatedCodeDoesNotCompile(causeLine: #"Feature: Feature.swift:7:28: error: cannot convert value of type 'String' to specified type 'Int'"#)])
	}

	/// The oracle fails a graph whose generated code draws a warning its fixture does not, with `ExistentialAny` on.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDrawsWarning_whenTheGeneratedCodeDropsAnAny() async throws {
		let outcomes = try await GraphFuzzerLoopOwnOverridesOracle.outcomes(of: [GraphFuzzerLoopOwnOverridesDraw.draw(seed: Self.oneFilePerModuleSeed)], editingGeneratedCode: { generatedCode in
			generatedCode + "\nprotocol DrawsAWarningOnPurpose: AnyObject {}\nfunc drawsAWarningOnPurpose(_ value: DrawsAWarningOnPurpose) {}\n"
		})
		#expect(outcomes == [.generatedCodeDrawsWarning(causeLine: "Feature: Feature.swift:8:38: warning: use of protocol 'DrawsAWarningOnPurpose' as a type must be written 'any DrawsAWarningOnPurpose'; this will be an error in a future Swift language mode [#ExistentialAny]")])
	}

	/// Where compile verification is off, nothing judges what a graph builds, so no accepted graph passes.
	@Test(.enabled(if: !compileVerificationIsEnabled, "Shows what the oracle says when compile verification is disabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayValuesWereNotJudged_whenCompileVerificationIsDisabled() async throws {
		let outcomes = try await GraphFuzzerLoopOwnOverridesOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerLoopOwnOverridesDraw.draw(seed:)))
		#expect(outcomes == Self.reFindingSeeds.map { _ in .valuesNotJudged })
	}

	// MARK: The fix's own graph

	/// The fix's smallest graph: its values compared with what release 2.4.5's generated code builds. `Folder`'s function
	/// takes `safeDIOverrides: Folder.SafeDIMockConfiguration` and builds `noteBuilder`, a member of the root's loop, whose
	/// `editorBuilder` field only `mock()`'s own overrides hold.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_readsMockOwnEditorBuilder_whenFolderTakesItsOwnOverrides() async throws {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let modules = [
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": Self.featureSource]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": Self.appSource], dependencies: ["Feature"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let override = "safeDIOverrides: .init(editorBuilder: .init(spellChecker: { marker }))"
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(modules: [
				DifferentialValueModule(name: "Feature", packageName: "featurepackage", fixtureFiles: ["Feature.swift": Self.featureSource], generatedFiles: ["Feature.swift": Self.release245FeatureCode]),
				DifferentialValueModule(name: "App", packageName: "apppackage", dependencyModuleNames: ["Feature"], fixtureFiles: ["App.swift": Self.appSource], generatedFiles: ["App.swift": Self.release245AppCode]),
			]),
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe("{ () -> Bool in let marker = SpellChecker(); return Root.mock(\(override)).folder.noteBuilder.instantiate().editorBuilder.instantiate().spellChecker === marker }()"),
				DifferentialValueProbe("{ () -> Bool in let marker = SpellChecker(); return Root.mock(\(override)).folder.noteBuilder.instantiate().noteBuilder.instantiate().editorBuilder.instantiate().spellChecker === marker }()"),
				DifferentialValueProbe("{ () -> Bool in let marker = SpellChecker(); return Root.mock(\(override)).noteBuilder.instantiate().editorBuilder.instantiate().spellChecker === marker }()"),
				DifferentialValueProbe("{ () -> Bool in let marker = SpellChecker(); return Root.mock(\(override)).editorBuilder.instantiate().noteBuilder.instantiate().editorBuilder.instantiate().spellChecker === marker }()"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	/// The fix's smallest graph, generated whole as Bazel runs the tool (`.moduleInfo`): every file each module gets.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_writesTheFixedCode_whenBazelRunsTheTool() async throws {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let modules = [
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": Self.featureSource]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": Self.appSource], dependencies: ["Feature"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules.mapValues(\.generatedFiles) == ["Feature": ["Feature.swift": Self.fixedFeatureCode], "App": ["App.swift": Self.fixedAppCode]])
	}

	/// The same graph as the SwiftPM plugin runs the tool (`.swiftPackagePlugin`): every file each module gets, compared
	/// whole. The plugin writes no file for `Feature`, which declares no root, and splits `App`’s code in three files:
	/// production, `Root`’s mock, and the mock configurations with their helpers.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_writesTheSameAppCode_whenTheSwiftPackagePluginRunsTheTool() async throws {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let modules = [
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": Self.featureSource]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": Self.appSource], dependencies: ["Feature"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
		#expect(output.modules.mapValues(\.generatedFiles) == ["Feature": [:], "App": ["App+SafeDI.swift": Self.pluginAppCode, "App+SafeDIMock.swift": Self.pluginAppMockCode, "SafeDIMockConfiguration.swift": Self.pluginMockConfigurationCode]])
	}

	private static let featureSource = """
	import SafeDI

	@Instantiable
	public final class SpellChecker: Instantiable, Sendable {
	    public init() {}
	}
	"""

	private static let appSource = """
	import Feature
	import SafeDI

	@Instantiable(isRoot: true, generateMock: true)
	public final class Root: Instantiable {
	    public init(noteBuilder: Instantiator<Note>, editorBuilder: Instantiator<Editor>, folder: Folder) {
	        self.noteBuilder = noteBuilder
	        self.editorBuilder = editorBuilder
	        self.folder = folder
	    }

	    @Instantiated public let noteBuilder: Instantiator<Note>
	    @Instantiated public let editorBuilder: Instantiator<Editor>
	    @Instantiated public let folder: Folder
	}

	@Instantiable
	public final class Folder: Instantiable {
	    public init(noteBuilder: Instantiator<Note>) {
	        self.noteBuilder = noteBuilder
	    }

	    @Instantiated public let noteBuilder: Instantiator<Note>
	}

	@Instantiable
	public final class Note: Instantiable {
	    public init(noteBuilder: Instantiator<Note>, editorBuilder: Instantiator<Editor>) {
	        self.noteBuilder = noteBuilder
	        self.editorBuilder = editorBuilder
	    }

	    @Instantiated public let noteBuilder: Instantiator<Note>
	    @Received public let editorBuilder: Instantiator<Editor>
	}

	@Instantiable
	public final class Editor: Instantiable {
	    public init(noteBuilder: Instantiator<Note>, spellChecker: SpellChecker) {
	        self.noteBuilder = noteBuilder
	        self.spellChecker = spellChecker
	    }

	    @Received public let noteBuilder: Instantiator<Note>
	    @Instantiated public let spellChecker: SpellChecker
	}
	"""

	/// What release 2.4.5's `SafeDITool generate` wrote for `App`, run on the fixture per module as Bazel runs it, on
	/// 2026-12-13 (the value kit's `SafeDITool-2.4.5`).
	private static let release245AppCode = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(Feature)
	import Feature
	#endif
	#if canImport(SafeDI)
	import SafeDI
	#endif

	extension Root {
	    public convenience init() {
	        func __safeDI_noteBuilder() -> Note {
	            let editorBuilder = Instantiator<Editor>(__safeDI_editorBuilder)
	            let noteBuilder = Instantiator<Note>(__safeDI_noteBuilder)
	            return Note(noteBuilder: noteBuilder, editorBuilder: editorBuilder)
	        }
	        let noteBuilder = Instantiator<Note>(__safeDI_noteBuilder)
	        func __safeDI_editorBuilder() -> Editor {
	            let noteBuilder = Instantiator<Note>(__safeDI_noteBuilder)
	            let spellChecker = SpellChecker()
	            return Editor(noteBuilder: noteBuilder, spellChecker: spellChecker)
	        }
	        let editorBuilder = Instantiator<Editor>(__safeDI_editorBuilder)
	        func __safeDI_folder() -> Folder {
	            func __safeDI_noteBuilder() -> Note {
	                let noteBuilder = Instantiator<Note>(__safeDI_noteBuilder)
	                return Note(noteBuilder: noteBuilder, editorBuilder: editorBuilder)
	            }
	            let noteBuilder = Instantiator<Note>(__safeDI_noteBuilder)
	            return Folder(noteBuilder: noteBuilder)
	        }
	        let folder: Folder = __safeDI_folder()
	        self.init(noteBuilder: noteBuilder, editorBuilder: editorBuilder, folder: folder)
	    }
	}

	#if DEBUG
	extension Root {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            noteBuilder: Note.SafeDIMockConfiguration = .init(),
	            editorBuilder: Editor.SafeDIMockConfiguration = .init(),
	            folder: Folder.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                noteBuilder: noteBuilder,
	                editorBuilder: editorBuilder,
	                folder: folder
	            )
	        }

	        var noteBuilder: Note.SafeDIMockConfiguration { __safeDI_storage.noteBuilder }
	        var editorBuilder: Editor.SafeDIMockConfiguration { __safeDI_storage.editorBuilder }
	        var folder: Folder.SafeDIMockConfiguration { __safeDI_storage.folder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                noteBuilder: Note.SafeDIMockConfiguration,
	                editorBuilder: Editor.SafeDIMockConfiguration,
	                folder: Folder.SafeDIMockConfiguration
	            ) {
	                self.noteBuilder = noteBuilder
	                self.editorBuilder = editorBuilder
	                self.folder = folder
	            }

	            let noteBuilder: Note.SafeDIMockConfiguration
	            let editorBuilder: Editor.SafeDIMockConfiguration
	            let folder: Folder.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        func __safeDI_noteBuilder() -> Note {
	            let editorBuilder = Instantiator<Editor>(__safeDI_editorBuilder)
	            let noteBuilder = Instantiator<Note>(__safeDI_noteBuilder)
	            return if let safeDIBuilder = safeDIOverrides.noteBuilder.safeDIBuilder { safeDIBuilder(noteBuilder, editorBuilder) } else { Note(noteBuilder: noteBuilder, editorBuilder: editorBuilder) }
	        }
	        func __safeDI_editorBuilder() -> Editor {
	            let noteBuilder = Instantiator<Note>(__safeDI_noteBuilder)
	            let spellChecker = if let safeDIBuilder = safeDIOverrides.editorBuilder.spellChecker { safeDIBuilder() } else { SpellChecker() }
	            return if let safeDIBuilder = safeDIOverrides.editorBuilder.safeDIBuilder { safeDIBuilder(noteBuilder, spellChecker) } else { Editor(noteBuilder: noteBuilder, spellChecker: spellChecker) }
	        }
	        let noteBuilder = Instantiator<Note>(__safeDI_noteBuilder)
	        let editorBuilder = Instantiator<Editor>(__safeDI_editorBuilder)
	        func __safeDI_folder() -> Folder {
	            func __safeDI_noteBuilder() -> Note {
	                let noteBuilder = Instantiator<Note>(__safeDI_noteBuilder)
	                return if let safeDIBuilder = safeDIOverrides.folder.noteBuilder.safeDIBuilder { safeDIBuilder(noteBuilder, editorBuilder) } else { Note(noteBuilder: noteBuilder, editorBuilder: editorBuilder) }
	            }
	            let noteBuilder = Instantiator<Note>(__safeDI_noteBuilder)
	            return if let safeDIBuilder = safeDIOverrides.folder.safeDIBuilder { safeDIBuilder(noteBuilder) } else { Folder(noteBuilder: noteBuilder) }
	        }
	        let folder: Folder = __safeDI_folder()
	        return Root(noteBuilder: noteBuilder, editorBuilder: editorBuilder, folder: folder)
	    }
	}
	#endif

	#if DEBUG
	extension Note {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            _ safeDIBuilder: ((Instantiator<Note>, Instantiator<Editor>) -> Note)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: ((Instantiator<Note>, Instantiator<Editor>) -> Note)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                safeDIBuilder: ((Instantiator<Note>, Instantiator<Editor>) -> Note)?
	            ) {
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let safeDIBuilder: ((Instantiator<Note>, Instantiator<Editor>) -> Note)?
	        }
	    }
	}

	extension Editor {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            spellChecker: (() -> SpellChecker)? = nil,
	            _ safeDIBuilder: ((Instantiator<Note>, SpellChecker) -> Editor)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                spellChecker: spellChecker,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var spellChecker: (() -> SpellChecker)? { __safeDI_storage.spellChecker }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: ((Instantiator<Note>, SpellChecker) -> Editor)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                spellChecker: (() -> SpellChecker)?,
	                safeDIBuilder: ((Instantiator<Note>, SpellChecker) -> Editor)?
	            ) {
	                self.spellChecker = spellChecker
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let spellChecker: (() -> SpellChecker)?
	            let safeDIBuilder: ((Instantiator<Note>, SpellChecker) -> Editor)?
	        }
	    }
	}

	extension Folder {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            noteBuilder: Note.SafeDIMockConfiguration = .init(),
	            _ safeDIBuilder: ((Instantiator<Note>) -> Folder)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                noteBuilder: noteBuilder,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var noteBuilder: Note.SafeDIMockConfiguration { __safeDI_storage.noteBuilder }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: ((Instantiator<Note>) -> Folder)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                noteBuilder: Note.SafeDIMockConfiguration,
	                safeDIBuilder: ((Instantiator<Note>) -> Folder)?
	            ) {
	                self.noteBuilder = noteBuilder
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let noteBuilder: Note.SafeDIMockConfiguration
	            let safeDIBuilder: ((Instantiator<Note>) -> Folder)?
	        }
	    }
	}
	#endif

	"""

	/// What release 2.4.5 wrote for `Feature` in the same run: its imports alone, as `Feature` declares no root.
	private static let release245FeatureCode = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(SafeDI)
	import SafeDI
	#endif


	"""

	/// What the fixed tool writes for `Feature` as Bazel runs it: its imports alone, as `Feature` declares no root. It
	/// stays apart from `release245FeatureCode`, so that the comparison fails once either changes.
	private static let fixedFeatureCode = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(SafeDI)
	import SafeDI
	#endif


	"""

	/// What the fixed tool writes for `App` as Bazel runs it, in one file.
	private static let fixedAppCode = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(Feature)
	import Feature
	#endif
	#if canImport(SafeDI)
	import SafeDI
	#endif

	extension Root {
	    public convenience init() {
	        func __safeDI_noteBuilder() -> Note {
	            let editorBuilder = Instantiator<Editor>(__safeDI_editorBuilder)
	            let noteBuilder = Instantiator<Note>(__safeDI_noteBuilder)
	            return Note(noteBuilder: noteBuilder, editorBuilder: editorBuilder)
	        }
	        let noteBuilder = Instantiator<Note>(__safeDI_noteBuilder)
	        func __safeDI_editorBuilder() -> Editor {
	            let noteBuilder = Instantiator<Note>(__safeDI_noteBuilder)
	            let spellChecker = SpellChecker()
	            return Editor(noteBuilder: noteBuilder, spellChecker: spellChecker)
	        }
	        let editorBuilder = Instantiator<Editor>(__safeDI_editorBuilder)
	        func __safeDI_folder() -> Folder {
	            func __safeDI_noteBuilder() -> Note {
	                let noteBuilder = Instantiator<Note>(__safeDI_noteBuilder)
	                return Note(noteBuilder: noteBuilder, editorBuilder: editorBuilder)
	            }
	            let noteBuilder = Instantiator<Note>(__safeDI_noteBuilder)
	            return Folder(noteBuilder: noteBuilder)
	        }
	        let folder: Folder = __safeDI_folder()
	        self.init(noteBuilder: noteBuilder, editorBuilder: editorBuilder, folder: folder)
	    }
	}

	#if DEBUG
	extension Root {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            noteBuilder: Note.SafeDIMockConfiguration = .init(),
	            editorBuilder: Editor.SafeDIMockConfiguration = .init(),
	            folder: Folder.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                noteBuilder: noteBuilder,
	                editorBuilder: editorBuilder,
	                folder: folder
	            )
	        }

	        var noteBuilder: Note.SafeDIMockConfiguration { __safeDI_storage.noteBuilder }
	        var editorBuilder: Editor.SafeDIMockConfiguration { __safeDI_storage.editorBuilder }
	        var folder: Folder.SafeDIMockConfiguration { __safeDI_storage.folder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                noteBuilder: Note.SafeDIMockConfiguration,
	                editorBuilder: Editor.SafeDIMockConfiguration,
	                folder: Folder.SafeDIMockConfiguration
	            ) {
	                self.noteBuilder = noteBuilder
	                self.editorBuilder = editorBuilder
	                self.folder = folder
	            }

	            let noteBuilder: Note.SafeDIMockConfiguration
	            let editorBuilder: Editor.SafeDIMockConfiguration
	            let folder: Folder.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        let __safeDI_safeDIOverrides = safeDIOverrides
	        let __safeDI_entered = __safeDI_Entered(configuration: ())
	        func __safeDI_noteBuilder(__safeDI_entered: __safeDI_Entered<Note.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> Note {
	            let editorBuilder = Instantiator<Editor> {
	                __safeDI_editorBuilder(safeDIOverrides: __safeDI_Root_loopConfiguration.editorBuilder, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
	            }
	            let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder(__safeDI_entered: __safeDI_entered.entering(0, Note.SafeDIMockConfiguration()), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
	            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(noteBuilder, editorBuilder) } else { Note(noteBuilder: noteBuilder, editorBuilder: editorBuilder) }
	        }
	        func __safeDI_editorBuilder(safeDIOverrides: Editor.SafeDIMockConfiguration, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> Editor {
	            let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Root_loopConfiguration.noteBuilder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
	            let spellChecker = if let safeDIBuilder = safeDIOverrides.spellChecker { safeDIBuilder() } else { SpellChecker() }
	            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(noteBuilder, spellChecker) } else { Editor(noteBuilder: noteBuilder, spellChecker: spellChecker) }
	        }
	        let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.noteBuilder), __safeDI_Root_loopConfiguration: .init(noteBuilder: safeDIOverrides.noteBuilder, editorBuilder: __safeDI_safeDIOverrides.editorBuilder)) }
	        let editorBuilder = Instantiator<Editor> {
	            __safeDI_editorBuilder(safeDIOverrides: safeDIOverrides.editorBuilder, __safeDI_Root_loopConfiguration: safeDIOverrides)
	        }
	        func __safeDI_noteBuilder_(__safeDI_entered: __safeDI_Entered<Note.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> Note {
	            let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder_(__safeDI_entered: __safeDI_entered.entering(0, Note.SafeDIMockConfiguration()), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
	            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(noteBuilder, editorBuilder) } else { Note(noteBuilder: noteBuilder, editorBuilder: editorBuilder) }
	        }
	        func __safeDI_folder(safeDIOverrides: Folder.SafeDIMockConfiguration) -> Folder {
	            let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder_(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.noteBuilder), __safeDI_Root_loopConfiguration: .init(noteBuilder: safeDIOverrides.noteBuilder, editorBuilder: __safeDI_safeDIOverrides.editorBuilder)) }
	            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(noteBuilder) } else { Folder(noteBuilder: noteBuilder) }
	        }
	        let folder: Folder = __safeDI_folder(safeDIOverrides: safeDIOverrides.folder)
	        return Root(noteBuilder: noteBuilder, editorBuilder: editorBuilder, folder: folder)
	    }
	}
	#endif

	#if DEBUG
	extension Note {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            _ safeDIBuilder: ((Instantiator<Note>, Instantiator<Editor>) -> Note)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: ((Instantiator<Note>, Instantiator<Editor>) -> Note)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                safeDIBuilder: ((Instantiator<Note>, Instantiator<Editor>) -> Note)?
	            ) {
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let safeDIBuilder: ((Instantiator<Note>, Instantiator<Editor>) -> Note)?
	        }
	    }
	}

	extension Editor {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            spellChecker: (() -> SpellChecker)? = nil,
	            _ safeDIBuilder: ((Instantiator<Note>, SpellChecker) -> Editor)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                spellChecker: spellChecker,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var spellChecker: (() -> SpellChecker)? { __safeDI_storage.spellChecker }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: ((Instantiator<Note>, SpellChecker) -> Editor)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                spellChecker: (() -> SpellChecker)?,
	                safeDIBuilder: ((Instantiator<Note>, SpellChecker) -> Editor)?
	            ) {
	                self.spellChecker = spellChecker
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let spellChecker: (() -> SpellChecker)?
	            let safeDIBuilder: ((Instantiator<Note>, SpellChecker) -> Editor)?
	        }
	    }
	}

	extension Folder {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            noteBuilder: Note.SafeDIMockConfiguration = .init(),
	            _ safeDIBuilder: ((Instantiator<Note>) -> Folder)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                noteBuilder: noteBuilder,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var noteBuilder: Note.SafeDIMockConfiguration { __safeDI_storage.noteBuilder }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: ((Instantiator<Note>) -> Folder)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                noteBuilder: Note.SafeDIMockConfiguration,
	                safeDIBuilder: ((Instantiator<Note>) -> Folder)?
	            ) {
	                self.noteBuilder = noteBuilder
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let noteBuilder: Note.SafeDIMockConfiguration
	            let safeDIBuilder: ((Instantiator<Note>) -> Folder)?
	        }
	    }
	}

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
	#endif

	"""

	/// What the SwiftPM plugin writes to `App+SafeDI.swift`: `Root`’s production initializer, the same as in `fixedAppCode`.
	private static let pluginAppCode = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(Feature)
	import Feature
	#endif
	#if canImport(SafeDI)
	import SafeDI
	#endif

	extension Root {
	    public convenience init() {
	        func __safeDI_noteBuilder() -> Note {
	            let editorBuilder = Instantiator<Editor>(__safeDI_editorBuilder)
	            let noteBuilder = Instantiator<Note>(__safeDI_noteBuilder)
	            return Note(noteBuilder: noteBuilder, editorBuilder: editorBuilder)
	        }
	        let noteBuilder = Instantiator<Note>(__safeDI_noteBuilder)
	        func __safeDI_editorBuilder() -> Editor {
	            let noteBuilder = Instantiator<Note>(__safeDI_noteBuilder)
	            let spellChecker = SpellChecker()
	            return Editor(noteBuilder: noteBuilder, spellChecker: spellChecker)
	        }
	        let editorBuilder = Instantiator<Editor>(__safeDI_editorBuilder)
	        func __safeDI_folder() -> Folder {
	            func __safeDI_noteBuilder() -> Note {
	                let noteBuilder = Instantiator<Note>(__safeDI_noteBuilder)
	                return Note(noteBuilder: noteBuilder, editorBuilder: editorBuilder)
	            }
	            let noteBuilder = Instantiator<Note>(__safeDI_noteBuilder)
	            return Folder(noteBuilder: noteBuilder)
	        }
	        let folder: Folder = __safeDI_folder()
	        self.init(noteBuilder: noteBuilder, editorBuilder: editorBuilder, folder: folder)
	    }
	}
	"""

	/// What the SwiftPM plugin writes to `App+SafeDIMock.swift`: `Root`’s mock, the same as in `fixedAppCode`.
	private static let pluginAppMockCode = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(Feature)
	import Feature
	#endif
	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension Root {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            noteBuilder: Note.SafeDIMockConfiguration = .init(),
	            editorBuilder: Editor.SafeDIMockConfiguration = .init(),
	            folder: Folder.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                noteBuilder: noteBuilder,
	                editorBuilder: editorBuilder,
	                folder: folder
	            )
	        }

	        var noteBuilder: Note.SafeDIMockConfiguration { __safeDI_storage.noteBuilder }
	        var editorBuilder: Editor.SafeDIMockConfiguration { __safeDI_storage.editorBuilder }
	        var folder: Folder.SafeDIMockConfiguration { __safeDI_storage.folder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                noteBuilder: Note.SafeDIMockConfiguration,
	                editorBuilder: Editor.SafeDIMockConfiguration,
	                folder: Folder.SafeDIMockConfiguration
	            ) {
	                self.noteBuilder = noteBuilder
	                self.editorBuilder = editorBuilder
	                self.folder = folder
	            }

	            let noteBuilder: Note.SafeDIMockConfiguration
	            let editorBuilder: Editor.SafeDIMockConfiguration
	            let folder: Folder.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        let __safeDI_safeDIOverrides = safeDIOverrides
	        let __safeDI_entered = __safeDI_Entered(configuration: ())
	        func __safeDI_noteBuilder(__safeDI_entered: __safeDI_Entered<Note.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> Note {
	            let editorBuilder = Instantiator<Editor> {
	                __safeDI_editorBuilder(safeDIOverrides: __safeDI_Root_loopConfiguration.editorBuilder, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
	            }
	            let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder(__safeDI_entered: __safeDI_entered.entering(0, Note.SafeDIMockConfiguration()), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
	            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(noteBuilder, editorBuilder) } else { Note(noteBuilder: noteBuilder, editorBuilder: editorBuilder) }
	        }
	        func __safeDI_editorBuilder(safeDIOverrides: Editor.SafeDIMockConfiguration, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> Editor {
	            let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Root_loopConfiguration.noteBuilder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
	            let spellChecker = if let safeDIBuilder = safeDIOverrides.spellChecker { safeDIBuilder() } else { SpellChecker() }
	            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(noteBuilder, spellChecker) } else { Editor(noteBuilder: noteBuilder, spellChecker: spellChecker) }
	        }
	        let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.noteBuilder), __safeDI_Root_loopConfiguration: .init(noteBuilder: safeDIOverrides.noteBuilder, editorBuilder: __safeDI_safeDIOverrides.editorBuilder)) }
	        let editorBuilder = Instantiator<Editor> {
	            __safeDI_editorBuilder(safeDIOverrides: safeDIOverrides.editorBuilder, __safeDI_Root_loopConfiguration: safeDIOverrides)
	        }
	        func __safeDI_noteBuilder_(__safeDI_entered: __safeDI_Entered<Note.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> Note {
	            let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder_(__safeDI_entered: __safeDI_entered.entering(0, Note.SafeDIMockConfiguration()), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
	            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(noteBuilder, editorBuilder) } else { Note(noteBuilder: noteBuilder, editorBuilder: editorBuilder) }
	        }
	        func __safeDI_folder(safeDIOverrides: Folder.SafeDIMockConfiguration) -> Folder {
	            let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder_(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.noteBuilder), __safeDI_Root_loopConfiguration: .init(noteBuilder: safeDIOverrides.noteBuilder, editorBuilder: __safeDI_safeDIOverrides.editorBuilder)) }
	            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(noteBuilder) } else { Folder(noteBuilder: noteBuilder) }
	        }
	        let folder: Folder = __safeDI_folder(safeDIOverrides: safeDIOverrides.folder)
	        return Root(noteBuilder: noteBuilder, editorBuilder: editorBuilder, folder: folder)
	    }
	}
	#endif
	"""

	/// What the SwiftPM plugin writes to `SafeDIMockConfiguration.swift`: the mock configurations and the helpers the mock
	/// reads, the same as in `fixedAppCode`.
	private static let pluginMockConfigurationCode = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(Feature)
	import Feature
	#endif
	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension Note {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            _ safeDIBuilder: ((Instantiator<Note>, Instantiator<Editor>) -> Note)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: ((Instantiator<Note>, Instantiator<Editor>) -> Note)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                safeDIBuilder: ((Instantiator<Note>, Instantiator<Editor>) -> Note)?
	            ) {
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let safeDIBuilder: ((Instantiator<Note>, Instantiator<Editor>) -> Note)?
	        }
	    }
	}

	extension Editor {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            spellChecker: (() -> SpellChecker)? = nil,
	            _ safeDIBuilder: ((Instantiator<Note>, SpellChecker) -> Editor)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                spellChecker: spellChecker,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var spellChecker: (() -> SpellChecker)? { __safeDI_storage.spellChecker }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: ((Instantiator<Note>, SpellChecker) -> Editor)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                spellChecker: (() -> SpellChecker)?,
	                safeDIBuilder: ((Instantiator<Note>, SpellChecker) -> Editor)?
	            ) {
	                self.spellChecker = spellChecker
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let spellChecker: (() -> SpellChecker)?
	            let safeDIBuilder: ((Instantiator<Note>, SpellChecker) -> Editor)?
	        }
	    }
	}

	extension Folder {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            noteBuilder: Note.SafeDIMockConfiguration = .init(),
	            _ safeDIBuilder: ((Instantiator<Note>) -> Folder)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                noteBuilder: noteBuilder,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var noteBuilder: Note.SafeDIMockConfiguration { __safeDI_storage.noteBuilder }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: ((Instantiator<Note>) -> Folder)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                noteBuilder: Note.SafeDIMockConfiguration,
	                safeDIBuilder: ((Instantiator<Note>) -> Folder)?
	            ) {
	                self.noteBuilder = noteBuilder
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let noteBuilder: Note.SafeDIMockConfiguration
	            let safeDIBuilder: ((Instantiator<Note>) -> Folder)?
	        }
	    }
	}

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
	#endif

	"""

	// MARK: Private

	/// Sixteen seeds, the fewest that draw every value of every field (six orders among them): one compile of each module
	/// for each layout and one value batch, the generated mocks of a loop being long to compile. Each draws the fix's shape
	/// or its neighbor, and the tool accepts all sixteen.
	private static let floorSeedCount: UInt64 = 16
	/// The floor on the graphs the tool accepts (`fuzzer-corpora.md`, "Floors beside the pins").
	private static let acceptedSeedFloor = 10
	/// The floor on the graphs whose values the oracle compares (`fuzzer-corpora.md`, "Floors beside the pins").
	private static let judgedSeedFloor = 10
	/// The seeds that fail with the fix reverted and pass with it (`outcomes_pass_forTheSeedsThatReFindTheFix`). With the
	/// fix reverted, 9 of the floor's 16 seeds' mocks do not compile (1, 2, 6, 7, 8, 9, 12, 13 and 15), each with "value of
	/// type 'S<seed>_Folder.SafeDIMockConfiguration' has no member 'editorBuilder'"; of these, 1 holds an `Instantiator` loop in
	/// the feature module, 2 one in the app module whose `Note` receives `editorBuilder` only if available, 6 an
	/// `ErasedInstantiator` loop, and 9 a loop and its `Folder` in the feature module.
	private static let reFindingSeeds: [UInt64] = [1, 2, 6, 9]
	/// A seed the tool generates as Bazel does (`.moduleInfo`), one file per module, so that the checks that the compile can
	/// fail add their declaration to each module once.
	private static let oneFilePerModuleSeed: UInt64 = 0
}
