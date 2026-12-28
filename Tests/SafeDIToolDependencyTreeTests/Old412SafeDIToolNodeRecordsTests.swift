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
@testable import SafeDICore
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// A root's records made from its world's per-type facts, with no tree of places (`NodeRecords`): every test compares them
/// with the tree's records at every place (`NodeRecordsChecks`); these lay a root out from them.
struct Old412SafeDIToolNodeRecordsTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesNodeForItsOtherKind_whenAKindClaimsIt() async {
		// No declaration fulfills `Analytics`, so `Root`'s property is a node that is always `nil` and that no initializer
		// builds: two kinds stage 1 does not make. A claim that discharges the first leaves the world refused for the second,
		// which the module reports as the kind that refused the root: a root whose records are refused is not generated. The
		// module holds a library type, so its roots are laid out from node records.
		await assertThrowsError(
			diagnostics: { fixtures in
				"\(fixtures["Root.swift"]):1:1: error: SafeDI cannot yet generate code for `Root`: seam-world root tree (kind noInitializer). Please file an issue with this graph."
			},
		) {
			try await NodeRecordsObservation.$claimsForTesting.withValue(["Analytics": ["unavailableOrInlineSeam"]]) {
				try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
					try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { _ in }) {
						try await executeSafeDIToolTest(swiftFileContent: [
							"""
							@Instantiable(isRoot: true)
							public struct Root: Instantiable {
							    public init(analytics: Analytics?) {
							        self.analytics = analytics
							    }

							    @Instantiated(onlyIfAvailable: true) let analytics: Analytics?
							}
							""",
							"""
							public struct Analytics {}
							""",
							"""
							@Instantiable(generateDependencyTree: true)
							public struct Library: Instantiable {
							    public init() {}
							}
							""",
						], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
					}
				}
			}
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesARecordPerNode_whenTheTreeReachesEachNodeOnExponentiallyManyPaths() async throws {
		// Soundness rule 5: each layer builds the next twice, so a tree would have a place per path (16 and 256), and node
		// records have one record per node.
		var counts = [Int]()
		for layerCount in [4, 8] {
			var types = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let layer: Layer1"])]
			for layer in 1...layerCount {
				let declarations = layer == layerCount
					? ["@Received let session: Session"]
					: ["@Received let session: Session", "@Instantiated let first: Layer\(layer + 1)", "@Instantiated let second: Layer\(layer + 1)"]
				types.append(seamFixtureType(named: "Layer\(layer)", isFinalClass: true, declarations: declarations))
			}
			types.append(seamFixtureType(named: "Session", isFinalClass: true, declarations: []))
			let (_, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { [types] filesToDelete in
				try await executeSafeDIToolTest(swiftFileContent: types + [unrelatedLibraryType], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			}
			counts += reports.map(\.recordCount)
		}
		#expect(counts == [8, 16])
	}

	/// A seam call held in each form of SafeDI's wrappers: the declaration `Root` makes of it, and the lines the tree writes
	/// for it.
	struct WrappedSeamCall: Sendable, CustomTestStringConvertible {
		let declaration: String
		let lines: String

		var testDescription: String {
			declaration
		}

		static let all = [
			WrappedSeamCall(declaration: "@Instantiated let screen: Instantiator<Screen>", lines: """
			        func __safeDI_screen() -> Screen {
			            GUARD
			            return Screen(__safeDI_session: session)
			        }
			        let screen = Instantiator<Screen>(__safeDI_screen)
			"""),
			WrappedSeamCall(declaration: "@Instantiated let screen: SendableInstantiator<Screen>", lines: """
			        @Sendable nonisolated func __safeDI_screen() -> Screen {
			            GUARD
			            return Screen(__safeDI_session: session)
			        }
			        let screen = SendableInstantiator<Screen>(__safeDI_screen)
			"""),
			WrappedSeamCall(declaration: #"@Instantiated(fulfilledByType: "Screen", erasedToConcreteExistential: true) let screen: ErasedInstantiator<Void, AnyScreen>"#, lines: """
			        func __safeDI_screen() -> Screen {
			            GUARD
			            return Screen(__safeDI_session: session)
			        }
			        let screen = ErasedInstantiator<Void, AnyScreen> {
			            AnyScreen(__safeDI_screen())
			        }
			"""),
			WrappedSeamCall(declaration: #"@Instantiated(fulfilledByType: "Screen", erasedToConcreteExistential: true) let screen: SendableErasedInstantiator<Void, AnyScreen>"#, lines: """
			        @Sendable nonisolated func __safeDI_screen() -> Screen {
			            GUARD
			            return Screen(__safeDI_session: session)
			        }
			        let screen = SendableErasedInstantiator<Void, AnyScreen> {
			            AnyScreen(__safeDI_screen())
			        }
			"""),
			WrappedSeamCall(declaration: "@Instantiated let screen: LazilyInstantiated<Screen>", lines: """
			        func __safeDI_screen() -> Screen {
			            GUARD
			            return Screen(__safeDI_session: session)
			        }
			        let screen = LazilyInstantiated<Screen>(__safeDI_screen)
			"""),
			WrappedSeamCall(declaration: "@Instantiated let screen: SendableLazilyInstantiated<Screen>", lines: """
			        @Sendable nonisolated func __safeDI_screen() -> Screen {
			            GUARD
			            return Screen(__safeDI_session: session)
			        }
			        let screen = SendableLazilyInstantiated<Screen>(__safeDI_screen)
			"""),
		]
	}

	/// A root that builds `LazyParent` and `ValueParent` in the order `parents` names, each of which builds a `Reader` that
	/// renames `x`: `LazyParent` declares `x` as `lazyParentsX`, and `ValueParent` as an `X`.
	private static func renameOfAValueAndAWrapper(parents: [String], lazyParentsX: String = "LazilyInstantiated<X>") -> [String] {
		[
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(\(parents.joined(separator: ", "))) {
			\(parents.map { "        self.\($0.prefix(while: { $0 != ":" })) = \($0.prefix(while: { $0 != ":" }))" }.joined(separator: "\n"))
			    }
			\(parents.map { "    @Instantiated let \($0)" }.joined(separator: "\n"))
			}
			""",
			"""
			@Instantiable
			public final class LazyParent: Instantiable {
			    public init(readerBuilder: Instantiator<Reader>, x: \(lazyParentsX)) {
			        self.readerBuilder = readerBuilder
			        self.x = x
			    }
			    @Instantiated let readerBuilder: Instantiator<Reader>
			    @Instantiated let x: \(lazyParentsX)
			}
			""",
			"""
			@Instantiable
			public final class ValueParent: Instantiable {
			    public init(x: X, holder: Holder) {
			        self.x = x
			        self.holder = holder
			    }
			    @Instantiated let x: X
			    @Instantiated let holder: Holder
			}
			""",
			"""
			@Instantiable
			public final class Holder: Instantiable {
			    public init(reader: Reader) {
			        self.reader = reader
			    }
			    @Instantiated let reader: Reader
			}
			""",
			"""
			@Instantiable
			public final class Reader: Instantiable {
			    public init(renamed: X) {
			        self.renamed = renamed
			    }
			    @Received(fulfilledByDependencyNamed: "x", ofType: X.self) let renamed: X
			}
			""",
			"""
			@Instantiable
			public final class X: Instantiable {
			    public init() {}
			}
			""",
		]
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesFilledSeamCallAsFill_whenTestTurnsOffRecordsOfFilledCalls() async throws {
		// `App`'s root calls `Feature`'s seam `Screen` and fills its hole `api` with `LiveApi`. With records of filled calls
		// off, which only the tests of what the walk observes turn off (`generatingMocksByTheWalk(_:)`), node records refuse
		// the call as a `fill`, and generation reports that refusal of the seam world's root. The switch goes with the
		// walk's mocks.
		var messages = [String]()
		do {
			_ = try await NodeRecordsObservation.$recordsFilledCalls.withValue(false) {
				try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
					try await executeSafeDIToolMultiModuleTest(
						modules: addingLibraryType(to: [
							ModuleFixture(name: "Feature", packageName: "App", swiftFileContent: [
								"""
								public protocol Api {}

								@Instantiable(generateDependencyTree: true)
								public struct Screen: Instantiable {
								    public init(api: any Api) {
								        self.api = api
								    }

								    @Instantiated let api: any Api
								}
								""",
							], dependencies: []),
							ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
								"""
								import Feature

								@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
								public struct LiveApi: Api, Instantiable {
								    public init() {}
								}

								@Instantiable(isRoot: true)
								public struct Root: Instantiable {
								    public init(screen: Screen) {
								        self.screen = screen
								    }

								    @Instantiated let screen: Screen
								}
								""",
							], dependencies: ["Feature"]),
						]),
						integration: .moduleInfo,
						filesToDelete: &filesToDelete,
					)
				}
			}
		} catch {
			messages = "\(error)".split(separator: "\n").map { line in
				line.components(separatedBy: ": error: ").last ?? String(line)
			}
		}
		#expect(messages == ["SafeDI cannot yet generate code for `Root`: seam-world root tree (kind fill). Please file an issue with this graph."])
	}

	/// A wrapper `Root` builds `Reader` in, while `Reader` receives `token` only if available: the declaration `Root` makes
	/// of it, and the lines the tree writes for it.
	struct WrappedOnlyIfAvailableReader: Sendable, CustomTestStringConvertible {
		let declaration: String
		let lines: String

		var testDescription: String {
			declaration
		}

		static let all = [
			WrappedOnlyIfAvailableReader(declaration: "@Instantiated let reader: SendableInstantiator<Reader>", lines: """
			        @Sendable nonisolated func __safeDI_reader() -> Reader {
			            Reader(token: token)
			        }
			        let reader = SendableInstantiator<Reader>(__safeDI_reader)
			"""),
			WrappedOnlyIfAvailableReader(declaration: "@Instantiated let reader: LazilyInstantiated<Reader>", lines: """
			        func __safeDI_reader() -> Reader {
			            Reader(token: token)
			        }
			        let reader = LazilyInstantiated<Reader>(__safeDI_reader)
			"""),
			WrappedOnlyIfAvailableReader(declaration: #"@Instantiated(fulfilledByType: "Reader", erasedToConcreteExistential: true) let reader: ErasedInstantiator<Void, AnyReader>"#, lines: """
			        func __safeDI_reader() -> Reader {
			            Reader(token: token)
			        }
			        let reader = ErasedInstantiator<Void, AnyReader> {
			            AnyReader(__safeDI_reader())
			        }
			"""),
		]
	}

	/// `Seam`'s seam `Home` fills `Api` beneath the levels of its `Screen` and its `Sendable` `Work`, each of which builds
	/// `Detail`, and its seam `Home_Detail_Scope` holds `Api` too; `App`'s `Root` builds `Home` and, through `Holder`,
	/// `Home_Detail_Scope`, and `Impl` fills `Api` from the level's `id` and `Model`.
	private static let modulesWithDispatchersOfTwoSeamsSharingAName = [
		ModuleFixture(name: "Seam", packageName: "pkg", swiftFileContentByFilePath: ["Types.swift": """
		import SafeDI

		nonisolated public protocol Api {}

		@Instantiable
		public final class Model: Instantiable {
		    public init(id: Int) { self.id = id }
		    @Received let id: Int
		}

		@Instantiable
		public final class Detail: Instantiable {
		    public init(api: any Api) { self.api = api }
		    @Instantiated let api: any Api
		}

		@Instantiable
		public final class Screen: Instantiable {
		    public init(id: Int, model: Model, api: any Api, detailBuilder: Instantiator<Detail>) {
		        self.id = id; self.model = model; self.api = api; self.detailBuilder = detailBuilder
		    }
		    @Forwarded let id: Int
		    @Instantiated let model: Model
		    @Instantiated let api: any Api
		    @Instantiated let detailBuilder: Instantiator<Detail>
		}

		@Instantiable
		public final class Work: Instantiable {
		    public init(id: Int, model: Model, detailBuilder: Instantiator<Detail>) {
		        self.id = id; self.model = model; self.detailBuilder = detailBuilder
		    }
		    @Forwarded let id: Int
		    @Instantiated let model: Model
		    @Instantiated let detailBuilder: Instantiator<Detail>
		}

		@Instantiable(generateDependencyTree: true)
		public final class Home: Instantiable {
		    public init(screenBuilder: Instantiator<Screen>, workBuilder: SendableInstantiator<Work>) {
		        self.screenBuilder = screenBuilder; self.workBuilder = workBuilder
		    }
		    @Instantiated let screenBuilder: Instantiator<Screen>
		    @Instantiated let workBuilder: SendableInstantiator<Work>
		}

		@Instantiable(generateDependencyTree: true)
		public final class Home_Detail_Scope: Instantiable {
		    public init(id: Int, model: Model, api: any Api) { self.id = id; self.model = model; self.api = api }
		    @Received let id: Int
		    @Received let model: Model
		    @Instantiated let api: any Api
		}
		"""]),
		ModuleFixture(name: "App", packageName: "pkg", swiftFileContentByFilePath: ["Root.swift": """
		import Seam
		import SafeDI

		@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
		public final class Impl: Api, Instantiable {
		    public init(id: Int, model: Model) { self.id = id; self.model = model }
		    @Received let id: Int
		    @Received let model: Model
		}

		@Instantiable
		public struct Holder: Instantiable {
		    public init(id: Int, model: Model, other: Home_Detail_Scope) { self.id = id; self.model = model; self.other = other }
		    @Forwarded let id: Int
		    @Instantiated let model: Model
		    @Instantiated let other: Home_Detail_Scope
		}

		@Instantiable(isRoot: true)
		public struct Root: Instantiable {
		    public init(home: Home, holderBuilder: Instantiator<Holder>) { self.home = home; self.holderBuilder = holderBuilder }
		    @Instantiated let home: Home
		    @Instantiated let holderBuilder: Instantiator<Holder>
		}
		"""], dependencies: ["Seam"]),
	]

	/// `Feature`'s seams `seams` each hold the hole `api`, beside `seamDeclarations`, and `App`'s `Root` declares `roots`,
	/// which builds them; `App`'s `LiveApi` fills each hole, building `Job` through an `Instantiator`.
	private static func modulesFillingWithJobBuilder(roots: [String], seams: [String], seamDeclarations: [String] = [], appTypes: [String] = []) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Api {}",
				"public protocol Tracker {}",
			] + seams.map { seam in
				seamFixtureType(named: seam, isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let api: any Api"] + seamDeclarations)
			}, dependencies: []),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: roots),
				"import Feature\n\n" + seamFixtureType(named: "Job", isFinalClass: true, declarations: []),
				"""
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [Api.self])
				public final class LiveApi: Api, Instantiable {
				    public init(jobBuilder: Instantiator<Job>) {
				        self.jobBuilder = jobBuilder
				    }

				    @Instantiated let jobBuilder: Instantiator<Job>
				}
				""",
			] + appTypes, dependencies: ["Feature"]),
		]
	}

	/// `Mid`, which builds `Step` through an `Instantiator` and through a `SendableInstantiator`, and `Step`'s `Detail`, which
	/// closes the cycle on the nearest builder of `Step` above it: today's tree writes the cycle once per family, and node
	/// records lay it out as one `@Sendable` function of `Step` that both builders call.
	private static let typesOpeningOneCycleInBothFamilies = [
		"""
		@Instantiable
		public final class Mid: Instantiable {
		    @Instantiated let stepBuilder: Instantiator<Step>
		    @Instantiated let sendableStepBuilder: SendableInstantiator<Step>
		    public init(stepBuilder: Instantiator<Step>, sendableStepBuilder: SendableInstantiator<Step>) {
		        self.stepBuilder = stepBuilder
		        self.sendableStepBuilder = sendableStepBuilder
		    }
		}
		""",
		"""
		@Instantiable
		public final class Step: Instantiable, @unchecked Sendable {
		    @Instantiated let detailBuilder: Instantiator<Detail>
		    public init(detailBuilder: Instantiator<Detail>) { self.detailBuilder = detailBuilder }
		}
		""",
		"""
		@Instantiable
		public final class Detail: Instantiable, @unchecked Sendable {
		    @Instantiated let stepBuilder: Instantiator<Step>
		    public init(stepBuilder: Instantiator<Step>) { self.stepBuilder = stepBuilder }
		}
		""",
	]

	// MARK: Private

	/// `App`'s `Root` calls `Feature`'s seam `Screen` and fills its hole `api` with `LiveApi`, `Impl`'s seam, which builds
	/// `Job` and declares `seamDeclarations`, and, where one is a hole `tracker`, has it filled with `App`'s `LiveTracker`.
	private static func modulesFillingWithASeam(seamDeclarations: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Api {}",
				"public protocol Tracker {}",
				seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let api: any Api"]),
			], dependencies: []),
			ModuleFixture(name: "Impl", packageName: "Shop", swiftFileContent: [
				"import Feature\n\n" + seamFixtureType(named: "LiveApi", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let job: Job"] + seamDeclarations, conformances: ", Api")
					.replacingOccurrences(of: "@Instantiable(generateDependencyTree: true)", with: "@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Api.self])"),
				seamFixtureType(named: "Job", isFinalClass: true, declarations: []),
			], dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				"import Feature\nimport Impl\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let screen: Screen"]),
				"""
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [Tracker.self])
				public final class LiveTracker: Tracker, Instantiable {
				    public init() {}
				}
				""",
			], dependencies: ["Feature", "Impl"]),
		]
	}

	/// `Feature`'s seam `Screen` has the hole `api`, which `App`'s `LiveApi` fills; `LiveApi` builds `Feature`'s seam `Panel`,
	/// whose hole `tracker` `App`'s `LiveTracker` fills. Where `panelCallsScreen`, `Panel` also builds `Screen` again through an
	/// instantiator.
	private static func modulesFillingWithACallInsideTheFill(panelCallsScreen: Bool, trackerProbeReadsTracker: Bool = false, screenLoggerReadsToken: Bool = false, apiReadsToken: Bool = false) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Api {}",
				"public protocol Tracker {}",
			] + (screenLoggerReadsToken ? ["public protocol Logger {}"] : []) + [
				seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let api: any Api"] + (screenLoggerReadsToken ? ["@Instantiated public let logger: any Logger"] : [])),
				seamFixtureType(named: "Panel", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let tracker: any Tracker"] + (panelCallsScreen ? ["@Instantiated public let screenBuilder: Instantiator<Screen>"] : [])),
			], dependencies: []),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (screenLoggerReadsToken ? ["@Instantiated let token: Token"] : []) + ["@Instantiated let screen: Screen"]),
				"""
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [Api.self])
				public final class LiveApi: Api, Instantiable {
				    public init(panel: Panel\(apiReadsToken ? ", token: Token" : "")) {
				        self.panel = panel\(apiReadsToken ? "\n        self.token = token" : "")
				    }

				    @Instantiated let panel: Panel\(apiReadsToken ? "\n    @Received let token: Token" : "")
				}
				""",
				"""
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [Tracker.self])
				public final class LiveTracker: Tracker, Instantiable {
				    public init(\(trackerProbeReadsTracker ? "probe: TrackerProbe" : "")) {\(trackerProbeReadsTracker ? "\n        self.probe = probe\n    " : "")}\(trackerProbeReadsTracker ? "\n\n    @Instantiated let probe: TrackerProbe" : "")
				}
				""",
			] + (trackerProbeReadsTracker ? [
				"import Feature\n\n" + seamFixtureType(named: "TrackerProbe", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let tracker: (any Tracker)?"]),
			] : []) + (screenLoggerReadsToken ? [
				seamFixtureType(named: "Token", isFinalClass: true, declarations: []),
				"""
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [Logger.self])
				public final class LiveLogger: Logger, Instantiable {
				    public init(token: Token) {
				        self.token = token
				    }

				    @Received let token: Token
				}
				""",
			] : []), dependencies: ["Feature"]),
		]
	}

	/// `App`'s `Root` builds `Outer`, which builds `Inner`, which calls `Feature`'s seam `Screen` and fills its hole `api`.
	private static let modulesCallingAFilledSeamTwoPlacesBelowTheRoot = [
		ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
			"public protocol Api {}",
			seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let detailBuilder: Instantiator<Detail>"]),
			seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Instantiated public let api: any Api"]),
		], dependencies: []),
		ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
			"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let outer: Outer"]),
			"import Feature\n\n" + seamFixtureType(named: "Outer", isFinalClass: true, declarations: ["@Instantiated let inner: Inner"]),
			"import Feature\n\n" + seamFixtureType(named: "Inner", isFinalClass: true, declarations: ["@Instantiated let screen: Screen"]),
			"""
			import Feature

			@Instantiable(fulfillingAdditionalTypes: [Api.self])
			public final class LiveApi: Api, Instantiable {
			    public init() {}
			}
			""",
		], dependencies: ["Feature"]),
	]

	private var filesToDelete: [URL]

	/// A root whose `Logger` is built where `A` and `B` each instantiate it, and whose `B` forwards what its child receives.
	private static let sharedLoggerFixture = [
		"""
		@Instantiable(isRoot: true)
		public struct Root: Instantiable {
		    public init(shared: Shared, a: A, bBuilder: Instantiator<B>) {
		        self.shared = shared
		        self.a = a
		        self.bBuilder = bBuilder
		    }

		    @Instantiated let shared: Shared
		    @Instantiated let a: A
		    @Instantiated let bBuilder: Instantiator<B>
		}
		""",
		"""
		@Instantiable
		public struct Shared: Instantiable {
		    public init() {}
		}
		""",
		"""
		@Instantiable
		public struct Logger: Instantiable {
		    public init(level: Int = 1) {
		        self.level = level
		    }

		    let level: Int
		}
		""",
		"""
		@Instantiable
		public struct A: Instantiable {
		    public init(shared: Shared, logger: Logger) {
		        self.shared = shared
		        self.logger = logger
		    }

		    @Received let shared: Shared
		    @Instantiated let logger: Logger
		}
		""",
		"""
		@Instantiable
		public struct B: Instantiable {
		    public init(id: Int, logger: Logger, c: C) {
		        self.id = id
		        self.logger = logger
		        self.c = c
		    }

		    @Forwarded let id: Int
		    @Instantiated let logger: Logger
		    @Instantiated let c: C
		}
		""",
		"""
		@Instantiable
		public struct C: Instantiable {
		    public init(id: Int) {
		        self.id = id
		    }

		    @Received let id: Int
		}
		""",
	]

	/// The ordinary module (designs/per-type-facts/ordinary.py) at `screenCount` screens, with each screen opening the
	/// next layer's screens in turn, two or three of them, in place of the script's seeded sample.
	private static func ordinaryModule(screenCount: Int) -> [String] {
		func type(_ name: String, _ properties: [(attribute: String, label: String, type: String)], attribute: String = "@Instantiable") -> String {
			let parameters = properties.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
			let assignments = properties.map { "        self.\($0.label) = \($0.label)\n" }.joined()
			let declarations = properties.map { "    \($0.attribute) let \($0.label): \($0.type)\n" }.joined()
			return "\(attribute)\npublic final class \(name): Instantiable {\n    public init(\(parameters)) {\n\(assignments)    }\n\n\(declarations)}\n"
		}
		var types = ["Network", "Database", "ImageCache"].map { type($0, []) }
		types.append(type("ImageLoader", [("@Received", "imageCache", "ImageCache")]))
		types.append(type("Avatar", [("@Instantiated", "imageLoader", "ImageLoader")]))
		let layers = stride(from: 0, to: screenCount, by: 4).map { Array($0..<min($0 + 4, screenCount)) }
		types.append(type("Root", [("@Instantiated", "network", "Network"), ("@Instantiated", "database", "Database"), ("@Instantiated", "imageCache", "ImageCache")] + layers[0].map { ("@Instantiated", "screen\($0)Builder", "Instantiator<Screen\($0)>") }, attribute: "@Instantiable(isRoot: true)"))
		for (layerIndex, layer) in layers.enumerated() {
			for screen in layer {
				types.append(type("Repository\(screen)", [("@Received", "database", "Database"), ("@Received", "network", "Network")]))
				types.append(type("ViewModel\(screen)", [("@Received", "id", "Int"), ("@Instantiated", "repository", "Repository\(screen)")]))
				var properties = [("@Forwarded", "id", "Int"), ("@Instantiated", "viewModel", "ViewModel\(screen)")]
				if screen % 3 == 0 {
					properties.append(("@Instantiated", "avatar", "Avatar"))
				}
				if layerIndex + 1 < layers.count {
					let next = layers[layerIndex + 1]
					let openedCount = min(next.count, 2 + screen % 2)
					let opened = (0..<openedCount).map { next[(screen + $0) % next.count] }.sorted()
					properties += opened.map { ("@Instantiated", "screen\($0)Builder", "Instantiator<Screen\($0)>") }
				}
				types.append(type("Screen\(screen)", properties))
			}
		}
		return types
	}

	/// `Feature`'s seam `S1`, which is forwarded a token and whose child `C0` receives it, `x0` and `x1`, and `App`'s root, whose two parents, `P0`
	/// and `P1`, each instantiate `x1` again and hold a `Holder` of an `Instantiator<S1>`, in holderp0s1's shape (the seam
	/// world switch attack's draw); `isReversed` declares every property list the other way.
	private static func holderOfForwardingSeamCallModules(isReversed: Bool) -> [ModuleFixture] {
		func ordered(_ declarations: [String]) -> [String] {
			isReversed ? declarations.reversed() : declarations
		}
		return [
			ModuleFixture(name: "Base", packageName: "App", swiftFileContent: [
				seamFixtureType(named: "Token", isFinalClass: true, declarations: []),
				seamFixtureType(named: "X0", isFinalClass: true, declarations: []),
				seamFixtureType(named: "X1", isFinalClass: true, declarations: []),
			]),
			ModuleFixture(name: "Feature", packageName: "App", swiftFileContent: [
				seamFixtureType(named: "S1", isSeam: true, isFinalClass: true, declarations: ordered(["@Forwarded let token: Token", "@Instantiated let c0: C0"])),
				seamFixtureType(named: "C0", isFinalClass: true, declarations: ordered(["@Received let token: Token", "@Received let x0: X0", "@Received let x1: X1"])),
			].map { "import Base\n\n" + $0 }, dependencies: ["Base"]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ordered(["@Instantiated let x0: X0", "@Instantiated let x1: X1", "@Instantiated let p0: P0", "@Instantiated let p1: P1"])),
				seamFixtureType(named: "P0", isFinalClass: true, declarations: ordered(["@Instantiated let x1: X1", "@Instantiated let holder: Holder"])),
				seamFixtureType(named: "P1", isFinalClass: true, declarations: ordered(["@Instantiated let x1: X1", "@Instantiated let holder: Holder"])),
				seamFixtureType(named: "Holder", isFinalClass: true, declarations: ["@Instantiated let s1Builder: Instantiator<S1>"]),
			].map { "import Base\nimport Feature\n\n" + $0 }, dependencies: ["Base", "Feature"]),
		]
	}

	/// What `body` returns with every root node records accept laid out from them, and the report of each root of the run.
	/// A root that builds `leafBuilder` beside `Child`, whose rename of its own `leafBuilder` is a loop of one that makes
	/// the rename again for the `Leaf` it builds, which receives it only if available.
	private static func onlyOneParentsLoopMakingInstantiatorAgain(childIsDeclaredFirst: Bool) -> [String] {
		let leafBuilder = ["@Instantiated let leafBuilder: Instantiator<Leaf>"]
		let child = ["@Instantiated let child: Child"]
		return [
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: childIsDeclaredFirst ? child + leafBuilder : leafBuilder + child),
			seamFixtureType(named: "Child", isFinalClass: true, declarations: ["@Instantiated let leafBuilder: Instantiator<Leaf>", "@Received(fulfilledByDependencyNamed: \"leafBuilder\", ofType: Instantiator<Leaf>.self, onlyIfAvailable: true) let leafBuilderAlias: Instantiator<Leaf>?"]),
			seamFixtureType(named: "Leaf", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let leafBuilderAlias: Instantiator<Leaf>?"]),
		]
	}

	private static func layingOutRoots<Output>(
		filesToDelete: inout [URL],
		laysOutRoots: Bool = true,
		_ body: (inout [URL]) async throws -> Output,
	) async throws -> (Output, [NodeRecordsReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$laysOutRoots.withValue(laysOutRoots) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await body(&filesMade)
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		// A seam's own root also reports how its place graph's drafts differ from its places, which compares no records.
		for await report in stream {
			reports.append(report)
		}
		return (output, reports)
	}
}
