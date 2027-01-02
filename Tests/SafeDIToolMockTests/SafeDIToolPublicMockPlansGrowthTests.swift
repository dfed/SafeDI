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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// How the work of the plans of a module's public mocks grows with the number of mocks, in the module that declares them,
/// in the check of what the modules that call them see, and in a module that computes them to call the mocks.
struct SafeDIToolPublicMockPlansGrowthTests: ~Copyable {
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

	/// 2, 4 and 8 public mocks of `Mid` each build the same chain of eight types, and `App`'s mock calls them all. `Mid` checks
	/// what its callers see, since its configuration adds a directory, and `App` computes the plans. Neither builds a world.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_buildsNoWorldForPlans_whenPublicMocksOpenNoPlace() async throws {
		var worlds = [Int]()
		for mockCount in [2, 4, 8] {
			try await worlds.append(work(at: .buildingMockRootWorld, mockCount: mockCount, chainLength: 8))
		}
		#expect(worlds == [0, 0, 0])
	}

	/// Two more public mocks add the facts of their own types' records in each run that reads them, and none of the chain
	/// that all of the mocks build, however long it is.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_makesAsManyFactsForOneMorePublicMock_whateverLengthOfChainTheyShare() async throws {
		var factsOfTwoMore = [Int]()
		for chainLength in [4, 16] {
			let ofTwo = try await work(at: .makingRecordFacts, mockCount: 2, chainLength: chainLength)
			let ofFour = try await work(at: .makingRecordFacts, mockCount: 4, chainLength: chainLength)
			factsOfTwoMore.append(ofFour - ofTwo)
		}
		#expect(factsOfTwoMore == [12, 12])
	}

	/// `Store`'s public mock takes 100, 200 and 400 values that it can’t build, each received by a type of its own. Which
	/// modules receive a value is read from the few words that hold it, so twice the values are twice the work.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksOutParametersInProportionToThem_whenPublicMockTakesHundredsOfValues() async throws {
		var steps = [Int]()
		for valueCount in [100, 200, 400] {
			try await steps.append(work(at: .workingOutMockParameters, in: [Self.storeTakingValues(count: valueCount)]))
		}
		#expect(steps == [1_808, 3_608, 7_208])
	}

	/// `Harbor`'s mock fills the place of `Queue`'s public mock with a loop that runs through the fill, in which each of 2, 3
	/// and 4 layers builds the next in two ways. Each layer adds the same work, however many ways lead through it.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsHiddenDeclarationsOncePerType_whenPublicMocksFillClosesCycleThroughLayers() async throws {
		var counts = [Int]()
		for layerCount in [2, 3, 4] {
			try await counts.append(work(at: .findingDeclarationsHiddenByReenteringCalls, in: Self.loopThroughFill(layerCount: layerCount)))
		}
		#expect(counts == [18, 22, 26])
	}

	/// A route copies the forms of 32 labels at once (`SeamSiteWays.FormsByLabel`). So what each layer adds grows until the library
	/// declares 32 labels, and no more from there. Only the last four layers lead on in two ways, since the walk that validates what
	/// a fill closes a cycle through goes down every way.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_keepsNoMoreFormsForEachFurtherLayer_whenTheLabelsFillABlock() async throws {
		var counts = [Int]()
		for layerCount in [16, 32, 48] {
			try await counts.append(workByStep(in: Self.loopThroughFill(layerCount: layerCount, layersOfOneWay: layerCount - 4))[.keepingFormsOfSeamWays, default: 0])
		}
		#expect(counts[0] > 0)
		#expect(counts[2] - counts[1] <= counts[1] - counts[0], "\(counts)")
	}

	/// As above, over every step generation counts: each further layer doubles the ways to `Queue`'s place inside the fill, and
	/// a step that went down each way would double with it. With as many layers added again, no step adds more than it did
	/// but the comparison of what the ways to a place hold, which reads the labels of every layer above each way, as in a library of such layers
	/// (`SafeDIToolLibraryLayersGrowthTests`).
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheLayers_whenPublicMocksFillClosesCycleThroughLayersOfTwoWays() async throws {
		var workByStep = [[GenerationWork.Step: Int]]()
		for layerCount in [4, 6, 8] {
			try await workByStep.append(self.workByStep(in: Self.loopThroughFill(layerCount: layerCount)))
		}
		let stepsAddingMore = GenerationWork.Step.allCases.filter { step in
			let work = workByStep.map { $0[step, default: 0] }
			return work[2] - work[1] > work[1] - work[0]
		}
		// Too few labels for the forms that are kept: `generate_keepsNoMoreFormsForEachFurtherLayer_whenTheLabelsFillABlock` asks for them.
		#expect(stepsAddingMore.filter { $0 != .keepingFormsOfSeamWays } == [.comparingFormsOfSeamWays])
		// Which loops and fills come again beneath each type, joined along each call once: 48 for each two further
		// layers.
		#expect(workByStep.map { $0[.joiningWhatSeamSitesReach, default: 0] } == [180, 228, 276])
		// The plan comes from the walk that lists a library's places. With twice the layers, twice as many types are walked, and
		// each compares the labels of twice as many layers above it, so the comparison grows no faster than their square.
		let comparisons = workByStep.map { $0[.comparingFormsOfSeamWays, default: 0] }
		#expect(comparisons == [14_814, 29_269, 46_053])
		#expect(comparisons[2] <= 4 * comparisons[0])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_visitsBuildsInProportionToTheLayers_whenEachTypeOfPublicMocksLayersDeclaresItsOwnValue() async throws {
		// Two types in each layer build both of the next, and each declares a value of its own, so every route to a type has
		// another set of declarations above it. Following each set doubled the visits with every layer.
		var visits = [Int]()
		for layerCount in [4, 8, 12] {
			try await visits.append(work(at: .walkingTreeForBuilders, in: [Self.layersDeclaringValues(layerCount: layerCount)]))
		}
		#expect(visits[2] - visits[1] == visits[1] - visits[0])
		#expect(visits[0] > 0)
	}

	/// `Panel`’s public mock receives a value for each step of a chain, whose type receives another type under that label.
	/// Each such label is followed through every type of the chain, so the visits grow with labels times types, as the time
	/// of `generate` does in 2.4.6: twice the chain makes at most four times the visits.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_visitsEachBuildOncePerLabelOfTwoTypes_whenEachStepOfPublicMocksChainReceivesItsLabelAsAnotherType() async throws {
		var visits = [Int]()
		for stepCount in [8, 16, 32] {
			try await visits.append(work(at: .walkingTreeForBuilders, in: [Self.chainReceivingLabelsAsOtherTypes(stepCount: stepCount)]))
		}
		#expect(visits == [358, 1_222, 4_486])
		#expect(visits[2] <= 4 * visits[1])
	}

	/// Each type of a chain beneath a public mock receives a value that the mock can't take as a parameter. The lists of who
	/// receives it hold one word per 64 receivers and type, which at these lengths adds less than a tenth.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_listsReceiversInProportionToTheChain_whenPublicMockOmitsValueThatEveryTypeReceives() async throws {
		var steps = [Int]()
		for length in [128, 256, 512] {
			try await steps.append(work(at: .workingOutMockParameters, in: [Self.chainReceivingOmittedValue(length: length)]))
		}
		#expect(steps[0] > 0)
		#expect(steps[1] * 10 <= steps[0] * 22, "\(steps)")
		#expect(steps[2] * 10 <= steps[1] * 22, "\(steps)")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private enum DependencyKind: String {
		case instantiated = "@Instantiated"
		case received = "@Received"
		case receivedOnlyIfAvailable = "@Received(onlyIfAvailable: true)"
	}

	private struct Dependency {
		init(_ kind: DependencyKind, _ label: String, _ type: String) {
			self.kind = kind
			self.label = label
			self.type = type
		}

		let kind: DependencyKind
		let label: String
		let type: String
	}

	private static func type(_ name: String, attribute: String = "@Instantiable", access: String = "public ", _ dependencies: [Dependency] = []) -> String {
		"""
		\(attribute)
		\(access)final class \(name): Instantiable {
		    \(access)init(\(dependencies.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(dependencies.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
		    }

		\(dependencies.map { "    \($0.kind.rawValue) let \($0.label): \($0.type)" }.joined(separator: "\n"))
		}
		"""
	}

	/// A module whose `Store` has a public mock and builds `count` readers, each of which receives a value that no type builds.
	private static func storeTakingValues(count: Int) -> ModuleFixture {
		ModuleFixture(name: "Values", packageName: "values", swiftFileContentByFilePath: ["Values.swift": """
		import SafeDI

		\((0..<count).map { "public final class Value\($0) {}" }.joined(separator: "\n"))

		\((0..<count).map { type("Reader\($0)", [Dependency(.received, "value\($0)", "Value\($0)")]) }.joined(separator: "\n\n"))

		\(type("Store", attribute: "@Instantiable(generateMock: .public)", (0..<count).map { Dependency(.instantiated, "reader\($0)", "Reader\($0)") }))
		"""])
	}

	private static func chainReceivingOmittedValue(length: Int) -> ModuleFixture {
		let links = (0..<length).map { index in
			var dependencies = [Dependency(.receivedOnlyIfAvailable, "cache", "Hidden?")]
			if index + 1 < length {
				dependencies.insert(Dependency(.instantiated, "link\(index + 1)", "Link\(index + 1)"), at: 0)
			}
			return type("Link\(index)", access: "", dependencies)
		}
		return ModuleFixture(name: "Chain", packageName: "chain", swiftFileContentByFilePath: ["Chain.swift": """
		import SafeDI

		struct Hidden {}

		@Instantiable(generateMock: .public)
		public final class Store: Instantiable {
		    init(link0: Link0) { self.link0 = link0 }

		    @Instantiated let link0: Link0
		}

		\(links.joined(separator: "\n\n"))
		"""])
	}

	/// The elements `step` records while every module of `modules(mockCount:chainLength:)` is generated.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func work(at step: GenerationWork.Step, mockCount: Int, chainLength: Int) async throws -> Int {
		try await work(at: step, in: Self.modules(mockCount: mockCount, chainLength: chainLength))
	}

	/// The elements `step` records while every module of `modules` is generated.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func work(at step: GenerationWork.Step, in modules: [ModuleFixture]) async throws -> Int {
		try await workByStep(in: modules)[step, default: 0]
	}

	/// The elements each step records while every module of `modules` is generated.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func workByStep(in modules: [ModuleFixture]) async throws -> [GenerationWork.Step: Int] {
		let workTotals = GenerationWorkTotals()
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		try await GenerationWork.$observer.withValue(workTotals.observer) {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .swiftPackagePlugin, compileVerification: .skipped, filesToDelete: &filesMade)
		}
		return Dictionary(workTotals.recorded.map { ($0.step, $0.elementCount) }, uniquingKeysWith: +)
	}

	/// A module whose `Panel` has a public mock over `layerCount` layers of two types that each declare a value and build both
	/// types of the next layer, the last of which hold a place no type of the module fills.
	private static func layersDeclaringValues(layerCount: Int) -> ModuleFixture {
		let types = (0..<layerCount).flatMap { layer in
			["A", "B"].map { side in
				let value = "value\(side)\(layer)"
				let dependencies = if layer == layerCount - 1 {
					[(label: value, type: "Value\(side)\(layer)"), (label: "glow", type: "any Glow")]
				} else {
					[(label: value, type: "Value\(side)\(layer)"), (label: "a\(layer + 1)", type: "A\(layer + 1)"), (label: "b\(layer + 1)", type: "B\(layer + 1)")]
				}
				return """
				@Instantiable
				public final class Value\(side)\(layer): Instantiable {
				    public init() {}
				}

				@Instantiable
				public final class \(side)\(layer): Instantiable {
				    public init(\(dependencies.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
				\(dependencies.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
				    }

				\(dependencies.map { "    @Instantiated let \($0.label): \($0.type)" }.joined(separator: "\n"))
				}
				"""
			}
		}
		return ModuleFixture(name: "Layers", packageName: "layers", swiftFileContentByFilePath: ["Layers.swift": """
		import SafeDI

		public protocol Glow {}

		@Instantiable(generateMock: .public)
		public final class Panel: Instantiable {
		    public init(a0: A0, b0: B0) {
		        self.a0 = a0
		        self.b0 = b0
		    }

		    @Instantiated let a0: A0
		    @Instantiated let b0: B0
		}

		\(types.joined(separator: "\n\n"))
		"""])
	}

	/// A module whose `Panel` has a public mock that receives `stepCount` values, over a chain of as many types. Each type of
	/// the chain receives one of the labels as a type that nothing above it declares, and the last holds a place no type of
	/// the module fills.
	private static func chainReceivingLabelsAsOtherTypes(stepCount: Int) -> ModuleFixture {
		func type(_ name: String, isMocked: Bool = false, _ dependencies: [(macro: String, label: String, type: String)]) -> String {
			"""
			@Instantiable\(isMocked ? "(generateMock: .public)" : "")
			public struct \(name): Instantiable {
			    public init(\(dependencies.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(dependencies.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(dependencies.map { "    \($0.macro) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}
			"""
		}
		let steps = 0..<stepCount
		let values = steps.map { step in
			"""
			@Instantiable
			public final class User\(step): Instantiable, Sendable {
			    public init() {}
			}

			public final class Draft\(step): Sendable {
			    public init() {}
			}
			"""
		}
		let chain = steps.map { step in
			type("Step\(step)", [
				step + 1 < stepCount ? ("@Instantiated", "step\(step + 1)", "Step\(step + 1)") : ("@Instantiated", "glow", "any Glow"),
				("@Received", "user\(step)", "Draft\(step)"),
			])
		}
		let panel = type("Panel", isMocked: true, steps.map { ("@Received", "user\($0)", "User\($0)") } + [("@Received", "step0", "Step0")])
		return ModuleFixture(name: "Steps", packageName: "steps", swiftFileContentByFilePath: ["Steps.swift": """
		import SafeDI

		public protocol Glow: Sendable {}

		\((values + [panel] + chain).joined(separator: "\n\n"))
		"""])
	}

	/// `Drawing`, whose `Queue` has a public mock with a place, and `App`, whose `Harbor` fills it: `Harbor` builds `layerCount`
	/// layers of two types that each build both of the next, the last of which builds `Queue` again through `Loader`, whose own
	/// loop with `Editor` closes in two ways.
	private static func loopThroughFill(layerCount: Int, layersOfOneWay: Int = 0) -> [ModuleFixture] {
		func buildsNext(_ layer: Int) -> String {
			layer == layerCount - 1 ? """
			    public init(loaderBuilder: SendableInstantiator<Loader>, detecting: (any Detecting)?) { self.loaderBuilder = loaderBuilder; self.detecting = detecting }
			    @Instantiated let loaderBuilder: SendableInstantiator<Loader>
			    @Instantiated(onlyIfAvailable: true) let detecting: (any Detecting)?
			""" : layer < layersOfOneWay ? """
			    public init(left\(layer + 1): Left\(layer + 1)) { self.left\(layer + 1) = left\(layer + 1) }
			    @Instantiated let left\(layer + 1): Left\(layer + 1)
			""" : """
			    public init(left\(layer + 1): Left\(layer + 1), right\(layer + 1): Right\(layer + 1)) { self.left\(layer + 1) = left\(layer + 1); self.right\(layer + 1) = right\(layer + 1) }
			    @Instantiated let left\(layer + 1): Left\(layer + 1)
			    @Instantiated let right\(layer + 1): Right\(layer + 1)
			"""
		}
		return [
			ModuleFixture(name: "Drawing", packageName: "Shop", swiftFileContent: ["""
			import SafeDI

			public protocol Beacon {}
			public protocol Detecting: Sendable {}

			@Instantiable(generateDependencyTree: true)
			public final class Loader: Instantiable, Sendable {
			    public init(firstBuilder: SendableInstantiator<Editor>, secondBuilder: SendableInstantiator<Editor>, queueBuilder: SendableInstantiator<Queue>) { self.firstBuilder = firstBuilder; self.secondBuilder = secondBuilder; self.queueBuilder = queueBuilder }
			    @Instantiated let firstBuilder: SendableInstantiator<Editor>
			    @Instantiated let secondBuilder: SendableInstantiator<Editor>
			    @Instantiated let queueBuilder: SendableInstantiator<Queue>
			}

			@Instantiable
			public final class Editor: Instantiable {
			    public init(firstBuilder: SendableInstantiator<Editor>, queueBuilder: SendableInstantiator<Queue>, againBuilder: SendableInstantiator<Loader>) { self.firstBuilder = firstBuilder; self.queueBuilder = queueBuilder; self.againBuilder = againBuilder }
			    @Received let firstBuilder: SendableInstantiator<Editor>
			    @Received let queueBuilder: SendableInstantiator<Queue>
			    @Instantiated let againBuilder: SendableInstantiator<Loader>
			}

			@Instantiable(generateMock: .public)
			public final class Queue: Instantiable {
			    init(harbor: any Beacon) { self.harbor = harbor }
			    @Instantiated let harbor: any Beacon
			}
			"""]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: ["""
			import Drawing
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [Beacon.self], generateMock: .public)
			public final class Harbor: Beacon, Instantiable {
			    public init(leftBuilder: Instantiator<Left0>) { self.leftBuilder = leftBuilder }
			    @Instantiated let leftBuilder: Instantiator<Left0>
			}

			@Instantiable
			final class Pebble: Instantiable {
			    init() {}
			}
			"""] + (0..<layerCount).flatMap { layer in
				["Left", "Right"].map { side in
					"""
					import Drawing
					import SafeDI

					@Instantiable
					public final class \(side)\(layer): Instantiable {
					\(buildsNext(layer))
					}
					"""
				}
			}, dependencies: ["Drawing"]),
		]
	}

	/// `Mid` with `mockCount` public mocks over one chain of `chainLength` types, whose configuration adds `Vendor`, and `App`,
	/// whose mock calls each.
	private static func modules(mockCount: Int, chainLength: Int) -> [ModuleFixture] {
		let numbers = Array(0..<mockCount)
		return [
			ModuleFixture(name: "Vendor", packageName: "vendor", swiftFileContent: [
				"""
				import SafeDI

				@Instantiable
				public final class Gizmo: Instantiable {
				    public init() {}
				}
				""",
			], isCheckoutPackage: true),
			ModuleFixture(
				name: "Mid",
				packageName: "mid",
				swiftFileContentByFilePath: [
					"Links.swift": "import SafeDI\n\n" + (0..<chainLength).map { number in
						number == chainLength - 1 ? """
						@Instantiable
						public final class Link\(number): Instantiable {
						    init() {}
						}
						""" : """
						@Instantiable
						public final class Link\(number): Instantiable {
						    init(link\(number + 1): Link\(number + 1)) { self.link\(number + 1) = link\(number + 1) }
						    @Instantiated let link\(number + 1): Link\(number + 1)
						}
						"""
					}.joined(separator: "\n\n"),
					"Screens.swift": "import SafeDI\n\n" + numbers.map { number in
						"""
						@Instantiable(generateMock: .public)
						public final class Screen\(number): Instantiable {
						    init(link0: Link0) { self.link0 = link0 }
						    @Instantiated let link0: Link0
						}
						"""
					}.joined(separator: "\n\n"),
					"SafeDIConfiguration.swift": "#SafeDIConfiguration(additionalDirectoriesToInclude: [\"$FIXTURE_ROOT/checkouts/vendor/Sources/Vendor\"])",
				],
				dependencies: ["Vendor"],
			),
			ModuleFixture(
				name: "App",
				packageName: "app",
				swiftFileContent: ["""
				import Mid
				import SafeDI

				@Instantiable(generateMock: true)
				public final class Home: Instantiable {
				    public init(\(numbers.map { "screen\($0): Screen\($0)" }.joined(separator: ", "))) {
				\(numbers.map { "        self.screen\($0) = screen\($0)" }.joined(separator: "\n"))
				    }
				\(numbers.map { "    @Instantiated let screen\($0): Screen\($0)" }.joined(separator: "\n"))
				}
				"""],
				dependencies: ["Mid"],
			),
		]
	}
}
