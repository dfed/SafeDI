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

/// The oracle of a mock root's names read from per-type facts (`MockRootNamesFromFactsObservation`): the mock worlds'
/// pre-pass projects the names each root left unbuilt is named with today, from its whole world, and compares them with
/// the names facts give, field by field (`MockRootNamesProjection.differences(from:ofMockedType:)`).
struct SafeDIToolMockRootNamesFromFactsTests: ~Copyable {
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
	mutating func generate_throwsHoleBoundApartErrorAndHandsNoNamesReport_whenPublicMockBindsHoleSiteApartFromItsLabel() async {
		let (fallbackStream, fallbackContinuation) = AsyncStream.makeStream(of: String.self)
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Screen.swift"]):8:5: error: SafeDI cannot generate the public mock of `Screen`: the mock builds `gizmo: Gizmo`, which `Screen` instantiates, with a builder `mock()` is passed, and `Settings` receives `gizmo: Widget` with the same label, so the mock holds two values labeled `gizmo` and cannot hand `gizmo` to the builder `mock()` is passed. Declare `gizmo: Gizmo` on `Screen` under another label to fix.
				\(fixtures["Settings.swift"]):7:5: note: `gizmo: Widget` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: .public)
					public final class Screen: Instantiable {
					    public init(settingsBuilder: Instantiator<Settings>, gizmo: Gizmo, gadget: Gadget) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let settingsBuilder: Instantiator<Settings>
					    @Instantiated let gizmo: Gizmo
					    @Instantiated let gadget: Gadget
					}

					public final class Gizmo: Instantiable {}

					public final class Gadget: Instantiable {}

					public final class Widget: Instantiable {}
					""",
					"""
					@Instantiable
					public final class Settings: Instantiable {
					    public init(widget: Widget) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received(fulfilledByDependencyNamed: "gizmo", ofType: Widget.self) let widget: Widget
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct Panel: Instantiable {
					    public init(gadget: Gadget) {
					        self.gadget = gadget
					    }

					    @Instantiated let gadget: Gadget
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				activeCompilationConditions: ["DEBUG"],
			)
		}
		fallbackContinuation.finish()
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsMismatchBeforeAnyRootIsNamed_whenErasedInstantiatorBeneathSharedSubtreeForwardsOtherProperties() async {
		let fixture = [
			"AlphaScreen.swift": """
			@Instantiable(generateMock: true)
			public struct AlphaScreen: Instantiable {
			    public init(panel: Panel) {
			        self.panel = panel
			    }

			    @Instantiated let panel: Panel
			}
			""",
			"BetaScreen.swift": """
			@Instantiable(generateMock: true)
			public struct BetaScreen: Instantiable {
			    public init(panel: Panel) {
			        self.panel = panel
			    }

			    @Instantiated let panel: Panel
			}
			""",
			"Panel.swift": """
			@Instantiable
			public struct Panel: Instantiable {
			    public init(section: Section) {
			        self.section = section
			    }

			    @Instantiated let section: Section
			}
			""",
			"Section.swift": """
			@Instantiable
			public struct Section: Instantiable {
			    public init(holder: Holder) {
			        self.holder = holder
			    }

			    @Instantiated let holder: Holder
			}
			""",
			"Holder.swift": """
			@Instantiable
			public struct Holder: Instantiable {
			    public init(workerBuilder: ErasedInstantiator<Int, Worker>) {
			        self.workerBuilder = workerBuilder
			    }

			    @Instantiated let workerBuilder: ErasedInstantiator<Int, Worker>
			}
			""",
			"Worker.swift": """
			@Instantiable
			public struct Worker: Instantiable {
			    public init(name: String) {
			        self.name = name
			    }

			    @Forwarded let name: String
			}
			""",
		]
		// `section`, built by `panel`, which each root builds itself, would be each world's frontier, since the table excludes
		// no erased instantiator from sharing, and `holder`'s erased instantiator sits two declarations beneath it. Each root
		// keeps its tree, whose build reports the mismatch, and the error ends the module's mock generation before its mock
		// worlds' pre-pass, so no root is named, from its world or from facts, in a module that holds the shape.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Holder.swift"]):7:5: error: The first generic argument of `workerBuilder: ErasedInstantiator<Int, Worker>` on `Holder` must be the @Forwarded properties of `Worker`, which it builds. Declare it as `ErasedInstantiator<String, Worker>`.
				"""
			},
		) {
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_foldsRingWithChordsAsOneComponent_whenRingGrows() async throws {
		// Each world's fold whole lays a ring of `length` screens, each building the next two, out per path, which grows
		// with the paths around the ring; the module's fold folds it as one component however long it is. The mocks
		// written grow with the paths too (the tree builds a ring per path), so the ring stays short enough to generate.
		var folds = [Int]()
		for length in [4, 6, 8] {
			let workTotals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(workTotals.observer) {
				try await executeSafeDIToolTest(
					swiftFileContent: [],
					swiftFileContentByFilePath: ["Screens.swift": Self.screensBuildingRingWithChords(length: length)],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
				)
			}
			var count = 0
			for work in workTotals.recorded where work.step == .foldingMockWorldsSendableNames {
				count += work.elementCount
			}
			folds.append(count)
		}
		// `ringBuilder`, on no cycle of keys, and the ring, one component.
		#expect(folds == [2, 2, 2])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsErrorOfFirstRootsTree_whenErasedInstantiatorWithIncorrectFirstGenericIsTwoDeclarationsBeneathFrontier() async {
		// `holder`'s `childBuilder` is two declarations beneath `section`, each world's frontier, so the shared graph holds it:
		// sharing on or off, `AlphaScreen`'s tree reports it first, and alone.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Holder.swift"]):7:5: error: The first generic argument of `childBuilder: ErasedInstantiator<Int, AnyChild>` on `Holder` must be the @Forwarded properties of `Child`, which it builds. Declare it as `ErasedInstantiator<String, AnyChild>`.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct AlphaScreen: Instantiable {
					    public init(panel: Panel) {
					        self.panel = panel
					    }

					    @Instantiated let panel: Panel
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct BetaScreen: Instantiable {
					    public init(panel: Panel) {
					        self.panel = panel
					    }

					    @Instantiated let panel: Panel
					}
					""",
					"""
					@Instantiable
					public struct Panel: Instantiable {
					    public init(section: Section) {
					        self.section = section
					    }

					    @Instantiated let section: Section
					}
					""",
					"""
					@Instantiable
					public struct Section: Instantiable {
					    public init(holder: Holder) {
					        self.holder = holder
					    }

					    @Instantiated let holder: Holder
					}
					""",
					"""
					@Instantiable
					public final class Holder: Instantiable {
					    public init(childBuilder: ErasedInstantiator<Int, AnyChild>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated(fulfilledByType: "Child", erasedToConcreteExistential: true) let childBuilder: ErasedInstantiator<Int, AnyChild>
					}
					""",
					"""
					public final class AnyChild {
					    public init(_ child: Child) {}
					}

					@Instantiable
					public final class Child: Instantiable {
					    public init(name: String) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Forwarded let name: String
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `AlphaScreen` and `BetaScreen`, each building `ringBuilder: SendableInstantiator<Ring0>`, the first of a ring of
	/// `length` screens, each building the next two through `Instantiator`s, around the ring.
	private static func screensBuildingRingWithChords(length: Int) -> String {
		var source = """
		import SafeDI

		@Instantiable(generateMock: true)
		public struct AlphaScreen: Instantiable {
		    public init(ringBuilder: SendableInstantiator<Ring0>) {
		        self.ringBuilder = ringBuilder
		    }

		    @Instantiated let ringBuilder: SendableInstantiator<Ring0>
		}

		@Instantiable(generateMock: true)
		public struct BetaScreen: Instantiable {
		    public init(ringBuilder: SendableInstantiator<Ring0>) {
		        self.ringBuilder = ringBuilder
		    }

		    @Instantiated let ringBuilder: SendableInstantiator<Ring0>
		}
		"""
		for index in 0..<length {
			let next = (index + 1) % length
			let afterNext = (index + 2) % length
			source += """


			@Instantiable
			public final class Ring\(index): Instantiable {
			    public init(ring\(next)Builder: Instantiator<Ring\(next)>, ring\(afterNext)Builder: Instantiator<Ring\(afterNext)>) {
			        self.ring\(next)Builder = ring\(next)Builder
			        self.ring\(afterNext)Builder = ring\(afterNext)Builder
			    }

			    @Instantiated let ring\(next)Builder: Instantiator<Ring\(next)>
			    @Instantiated let ring\(afterNext)Builder: Instantiator<Ring\(afterNext)>
			}
			"""
		}
		return source + "\n"
	}

	/// `AlphaScreen` and `BetaScreen` of `Feature`, each building `panel`, whose `section` builds `holder`, which builds
	/// `worker` as `any Working`, fulfilled by `CoreWorker` of `Core`.
	static let screensWhoseHolderBuildsWorkerOfAnotherModule = [
		ModuleFixture(name: "Core", packageName: "Core", swiftFileContentByFilePath: [
			"CoreWorker.swift": """
			import SafeDI

			public protocol Working {}

			@Instantiable(fulfillingAdditionalTypes: [Working.self])
			public struct CoreWorker: Working, Instantiable {
			    public init() {}
			}
			""",
		]),
		ModuleFixture(name: "Feature", packageName: "Feature", swiftFileContentByFilePath: [
			"AlphaScreen.swift": """
			import SafeDI

			@Instantiable(generateMock: true)
			public struct AlphaScreen: Instantiable {
			    public init(panel: Panel) {
			        self.panel = panel
			    }

			    @Instantiated let panel: Panel
			}
			""",
			"BetaScreen.swift": """
			import SafeDI

			@Instantiable(generateMock: true)
			public struct BetaScreen: Instantiable {
			    public init(panel: Panel) {
			        self.panel = panel
			    }

			    @Instantiated let panel: Panel
			}
			""",
			"Panel.swift": """
			import SafeDI

			@Instantiable
			public struct Panel: Instantiable {
			    public init(section: Section) {
			        self.section = section
			    }

			    @Instantiated let section: Section
			}
			""",
			"Section.swift": """
			import SafeDI

			@Instantiable
			public struct Section: Instantiable {
			    public init(holder: Holder) {
			        self.holder = holder
			    }

			    @Instantiated let holder: Holder
			}
			""",
			"Holder.swift": """
			import Core
			import SafeDI

			@Instantiable
			public struct Holder: Instantiable {
			    public init(worker: any Working) {
			        self.worker = worker
			    }

			    @Instantiated(fulfilledByType: "CoreWorker") let worker: any Working
			}
			""",
		], dependencies: ["Core"]),
	]

	/// `rootCount` screens of `Feature`, `Screen0` and on, each building `level1`, the first of `depth` levels, each of which
	/// builds the next and `worker`, a worker of `Core` built as `any Working<level>`, fulfilled by `CoreWorker<level>`.
	static func screensWhoseChainBuildsWorkersOfAnotherModule(depth: Int, rootCount: Int = 2) -> [ModuleFixture] {
		var core = [String: String]()
		var feature = [String: String]()
		for level in 1...depth {
			core["CoreWorker\(level).swift"] = """
			import SafeDI

			public protocol Working\(level) {}

			@Instantiable(fulfillingAdditionalTypes: [Working\(level).self])
			public struct CoreWorker\(level): Working\(level), Instantiable {
			    public init() {}
			}
			"""
			let next = level < depth ? [(label: "next", type: "Level\(level + 1)")] : []
			let parameters = ([(label: "worker", type: "any Working\(level)")] + next).map { "\($0.label): \($0.type)" }.joined(separator: ", ")
			let assignments = (["worker"] + next.map(\.label)).map { "        self.\($0) = \($0)" }.joined(separator: "\n")
			let nextDeclaration = next.map { "\n    @Instantiated let \($0.label): \($0.type)" }.joined()
			feature["Level\(level).swift"] = """
			import Core
			import SafeDI

			@Instantiable
			public struct Level\(level): Instantiable {
			    public init(\(parameters)) {
			\(assignments)
			    }

			    @Instantiated(fulfilledByType: "CoreWorker\(level)") let worker: any Working\(level)\(nextDeclaration)
			}
			"""
		}
		for screen in (0..<rootCount).map({ "Screen\($0)" }) {
			feature["\(screen).swift"] = """
			import SafeDI

			@Instantiable(generateMock: true)
			public struct \(screen): Instantiable {
			    public init(level1: Level1) {
			        self.level1 = level1
			    }

			    @Instantiated let level1: Level1
			}
			"""
		}
		return [
			ModuleFixture(name: "Core", packageName: "Core", swiftFileContentByFilePath: core),
			ModuleFixture(name: "Feature", packageName: "Feature", swiftFileContentByFilePath: feature, dependencies: ["Core"]),
		]
	}

}

/// Two mock roots that build `panel`, whose `section`, the frontier, builds `holder`, which builds `meter` and `dial`,
/// two levels beneath the frontier, each of which instantiates `gadget`, a type nothing builds, and `meter` `tracker`
/// only if available, which nothing fulfills: as it is, with a type between the root and the frontier declaring `gadget`,
/// with a type inside the subtree declaring it, with `holder` also declaring `gadget_Gadget`, the name `mock()` names the
/// hidden `gadget` by.
enum SharedSubtreeHoldingUncoveredDependency: CaseIterable, Sendable {
	case plain
	case declaredAboveFrontier
	case declaredInsideSubtree
	case declaredAboveFrontierBesideNameApart

	var declarations: [String] {
		let panelDeclaresGadget = self == .declaredAboveFrontier || self == .declaredAboveFrontierBesideNameApart
		var holderDeclarations = [(label: String, type: String)]()
		if self == .declaredInsideSubtree {
			holderDeclarations.append(("gadget", "Widget"))
		}
		if self == .declaredAboveFrontierBesideNameApart {
			holderDeclarations.append(("gadget_Gadget", "Widget"))
		}
		holderDeclarations += [("meter", "Meter"), ("dial", "Dial")]
		var declarations = ["Alpha", "Beta"].map { name in
			"""
			@Instantiable(generateMock: true)
			public struct \(name)Screen: Instantiable {
			    public init(panel: Panel) {
			        self.panel = panel
			    }

			    @Instantiated let panel: Panel
			}
			"""
		}
		declarations.append(panelDeclaresGadget ? """
		@Instantiable
		public struct Panel: Instantiable {
		    public init(gadget: Widget, section: Section) {
		        self.gadget = gadget
		        self.section = section
		    }

		    @Instantiated let gadget: Widget
		    @Instantiated let section: Section
		}
		""" : """
		@Instantiable
		public struct Panel: Instantiable {
		    public init(section: Section) {
		        self.section = section
		    }

		    @Instantiated let section: Section
		}
		""")
		declarations.append("""
		@Instantiable
		public struct Section: Instantiable {
		    public init(holder: Holder) {
		        self.holder = holder
		    }

		    @Instantiated let holder: Holder
		}
		""")
		declarations.append("""
		@Instantiable
		public struct Holder: Instantiable {
		    public init(\(holderDeclarations.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(holderDeclarations.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
		    }

		\(holderDeclarations.map { "    @Instantiated let \($0.label): \($0.type)" }.joined(separator: "\n"))
		}
		""")
		declarations += [
			"""
			@Instantiable
			public struct Meter: Instantiable {
			    public init(gadget: Gadget, tracker: Tracker?) {
			        self.gadget = gadget
			        self.tracker = tracker
			    }

			    @Instantiated let gadget: Gadget
			    @Instantiated(onlyIfAvailable: true) let tracker: Tracker?
			}
			""",
			"""
			@Instantiable
			public struct Dial: Instantiable {
			    public init(gadget: Gadget) {
			        self.gadget = gadget
			    }

			    @Instantiated let gadget: Gadget
			}
			""",
			"""
			@Instantiable
			public struct Widget: Instantiable {
			    public init() {}
			}
			""",
			"""
			public struct Gadget {}
			""",
			"""
			public struct Tracker {}
			""",
		]
		return declarations
	}

}
