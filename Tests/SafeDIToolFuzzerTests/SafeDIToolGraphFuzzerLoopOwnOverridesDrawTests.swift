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
// the shape checks from your draw's fields; keep every test.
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
			for noteTakesStamp in [false, true] {
				for notePublicMock in [false, true] {
					#expect(draws.contains { $0.wrapper == wrapper && $0.noteTakesStamp == noteTakesStamp && $0.notePublicMock == notePublicMock && $0.isTheFixShape }, "wrapper \(wrapper) stamp \(noteTakesStamp) public mock \(notePublicMock)")
				}
			}
		}
		for loopThroughPage in [false, true] {
			#expect(draws.contains { $0.loopThroughPage == loopThroughPage && $0.isTheFixShape }, "page \(loopThroughPage)")
		}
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
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "integration \(integration)")
		}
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

	/// Judges every seed of the floor, in one batch of the comparator, so that each failure is a known issue and each known
	/// issue still fails as it says.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let outcomes = try await GraphFuzzerLoopOwnOverridesOracle.outcomes(of: seeds.map(GraphFuzzerLoopOwnOverridesDraw.draw(seed:)))
		#expect(Self.knownIssues.keys.allSatisfy { $0 < Self.floorSeedCount }, "Every known issue is among the seeds judged")
		// A draw whose oracle judges nothing fails here.
		let judgedCount = outcomes.count(where: \.isJudged)
		#expect(judgedCount >= Self.judgedSeedFloor, "\(judgedCount) of \(seeds.count) judged")
		for (seed, outcome) in zip(seeds, outcomes) {
			#expect(outcome == Self.knownIssues[seed] ?? .passed, "Seed \(seed) fails otherwise than its known issue says: \(outcome)")
		}
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forTheSeedsThatReFindTheFix() async throws {
		#expect(!Self.reFindingSeeds.isEmpty)
		let draws = Self.reFindingSeeds.map(GraphFuzzerLoopOwnOverridesDraw.draw(seed:))
		for draw in draws {
			#expect(draw.isTheFixShape, "Seed \(draw.seed) is not of the fix's shape")
		}
		let outcomes = try await GraphFuzzerLoopOwnOverridesOracle.outcomes(of: draws)
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherInstance() async throws {
		let outcomes = try await GraphFuzzerLoopOwnOverridesOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerLoopOwnOverridesDraw.draw(seed:))) { draw in
			GraphFuzzerLoopOwnOverridesDraw.probePaths(of: draw).map { GraphFuzzerLoopOwnOverridesDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "a read the draw never makes") }
		}
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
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
		let outcomes = try await GraphFuzzerLoopOwnOverridesOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerLoopOwnOverridesDraw.draw(seed:))) { draw in
			draw.seed == Self.reFindingSeeds[0] ? [] : GraphFuzzerLoopOwnOverridesDraw.probePaths(of: draw)
		}
		#expect(outcomes == [.noProbes] + Self.reFindingSeeds.dropFirst().map { _ in .passed })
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

	/// The fix's smallest graph, generated whole, and its values compared with what release 2.4.5's generated code builds:
	/// `Folder`'s function takes `safeDIOverrides: Folder.SafeDIMockConfiguration` and builds `noteBuilder`, a member of the
	/// root's loop, whose `editorBuilder` field only `mock()`'s own overrides hold.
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
			ModuleFixture(name: "Feature", packageName: "featurepkg", swiftFileContentByFilePath: ["Feature.swift": Self.featureSource]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": Self.appSource], dependencies: ["Feature"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": Self.fixedAppCode])
		let override = "safeDIOverrides: .init(editorBuilder: .init(spellChecker: { marker }))"
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(modules: [
				DifferentialValueModule(name: "Feature", packageName: "featurepkg", fixtureFiles: ["Feature.swift": Self.featureSource], generatedFiles: ["Feature.swift": Self.release245FeatureCode]),
				DifferentialValueModule(name: "App", packageName: "apppkg", dependencyModuleNames: ["Feature"], fixtureFiles: ["App.swift": Self.appSource], generatedFiles: ["App.swift": Self.release245AppCode]),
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

	/// What the fixed tool generates for `App`.
	private static let fixedAppCode = generatedFileHeader + """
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

	/// What release 2.4.5's `SafeDITool generate` wrote for `App`, run on the fixture per module as Bazel runs it, on
	/// 2026-12-13 (the value kit's `SafeDITool-2.4.5`).
	private static let release245AppCode = generatedFileHeader + """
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
	private static let release245FeatureCode = generatedFileHeader + "#if canImport(SafeDI)\nimport SafeDI\n#endif\n\n"

	// MARK: Known issues

	/// The seeds whose graphs fail today, each with its outcome. A fix that clears one fails
	/// `outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds`, so the entry goes with the fix.
	/// Each is refused by the tool before and after the fix alike (the seeds fail so with the fix reverted): a mock root's
	/// world the records do not lay out (`notLaidOut`), reported as a shape SafeDI cannot yet generate, which the draw names
	/// rather than leaves out.
	static let knownIssues: [UInt64: GraphFuzzerLoopOwnOverridesOracle.Outcome] = [
		29: .rejected(causeLine: "App.swift:37:1: error: SafeDI cannot yet generate code for `S29_Note`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		32: .rejected(causeLine: "App.swift:30:1: error: SafeDI cannot yet generate code for `S32_Note`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		36: .rejected(causeLine: "App.swift:37:1: error: SafeDI cannot yet generate code for `S36_Note`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
	]

	// MARK: Private

	// 30 seconds.
	private static let floorSeedCount: UInt64 = 50
	/// Half of the 47 of the 50 the tool accepts today.
	private static let acceptedSeedFloor = 23
	/// The floor on the graphs whose values the oracle compares (`fuzzer-corpora.md`, "Floors beside the pins").
	private static let judgedSeedFloor = 10
	/// The seeds that fail with the fix reverted and pass with it (`outcomes_pass_forTheSeedsThatReFindTheFix`). With the
	/// fix reverted, 53 of the first 100 seeds' mocks do not compile, each with "value of type 'S<seed>_Folder.SafeDIMockConfiguration'
	/// has no member 'editorBuilder'"; these three are the first of them.
	private static let reFindingSeeds: [UInt64] = [1, 2, 6]
	/// A seed the tool generates as Bazel does (`.moduleInfo`), one file per module, so that the checks that the compile can
	/// fail add their declaration to each module once.
	private static let oneFilePerModuleSeed: UInt64 = 0
}
