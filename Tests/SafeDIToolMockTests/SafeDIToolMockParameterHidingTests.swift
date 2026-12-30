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

/// The names of a mock’s parameters where a loop has more ways round than SafeDI follows
/// (`MockParameterHiding.LoopWays`). Two types of the loop read a `lamp`, each of another type, and whether one of them
/// stands beneath the other’s takes a search of every way. On one more way than the limit, both names have to stay fixed,
/// and code that uses them has to hand each type its own value.
struct SafeDIToolMockParameterHidingTests: ~Copyable {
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

	/// The names are those of SafeDI 2.4.6, which took twice as long for each step of the loop. A ladder this long doesn’t come
	/// near the limit that SafeDI ships with, so the test binds one that is exactly enough.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_namesValueByItsLabel_whenLoopHasAsManyWaysAsSafeDIFollows(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		let signature = try await signatureOfMock(ofLadderWithin: Self.waysOfLadder, order: order, arguments: "lamp_Shade: Shade(name: \"shade\"), lamp: Lamp(name: \"lamp\")")

		#expect(signature == """
		    static func mock(
		        lamp_Shade: Shade,
		        lamp: Lamp,
		""")
	}

	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_namesValueByItsTypeAndSaysWhy_whenLoopHasOneWayMoreThanSafeDIFollows(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		let signature = try await signatureOfMock(ofLadderWithin: Self.waysOfLadder - 1, order: order, arguments: "lamp: Shade(name: \"shade\"), lamp_Lamp: Lamp(name: \"lamp\")")

		#expect(signature == """
		    /// - Parameter lamp_Lamp: Named with its type, as a loop here has more ways round than SafeDI follows to tell whether `lamp` alone would do.
		    static func mock(
		        lamp: Shade,
		        lamp_Lamp: Lamp,
		""")
	}

	/// The comment says both what the value is handed to and why its name holds its type.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_saysWhichTypesTakeTheValueAndWhyItsTypeNamesIt_whenSeveralTypesMakeItPastTheWaysSafeDIFollows(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		let signature = try await signatureOfMock(ofLadderWithin: Self.waysOfLadder - 1, form: .severalTypesMakeLamp, order: order, arguments: "lamp: Shade(name: \"shade\"), lamp_Lamp: Lamp(name: \"lamp\")")

		#expect(signature == """
		    /// - Parameter lamp_Lamp: Passed to every type that creates this dependency:
		    ///   \(order == .declared ? "`LampHolder.lamp` and `Lantern.lamp`" : "`Lantern.lamp` and `LampHolder.lamp`"). The app creates one for each.
		    ///   To give each its own, declare a `mockOnly` fake.
		    ///   Named with its type, as a loop here has more ways round than SafeDI follows to tell whether `lamp` alone would do.
		    static func mock(
		        lamp: Shade,
		        lamp_Lamp: Lamp,
		""")
	}

	/// Each type that makes a `Lamp` calls the closure for one of its own, so the comment says nothing of a shared value.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_saysWhyItsTypeNamesTheClosure_whenSendableFunctionsMakeTheValuePastTheWaysSafeDIFollows(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		let signature = try await signatureOfMock(ofLadderWithin: Self.waysOfLadder - 1, form: .severalTypesMakeLampInSendableFunctions, order: order, arguments: "lamp: Shade(name: \"shade\"), lamp_Lamp: Lamp(name: \"lamp\")")

		#expect(signature == """
		    /// - Parameter lamp_Lamp: Named with its type, as a loop here has more ways round than SafeDI follows to tell whether `lamp` alone would do.
		    static func mock(
		        lamp: Shade,
		        lamp_Lamp: @autoclosure @escaping @Sendable () -> Lamp,
		""")
	}

	/// A call of `mock()` written from the report compiles on both sides of the limit: the report names each value as `mock()`
	/// does (`signatureOfMock(ofLadderWithin:order:arguments:)` compiles and runs such a call with these names).
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases, [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func query_namesEachValueAsMockDoes_whenLoopHasAsManyWaysAsSafeDIFollowsOrOneMore(order: MockLibraryTypesApplication.PropertyOrder, isPastLimit: Bool) async throws {
		let application = MockLibraryTypesApplication(
			modules: [MockLibraryTypesApplication.Module(name: "App", dependencies: [], types: Self.ladder(mockedStepCount: 1))],
			program: { _ in "" },
		)

		let output = try await MockParameterHidingLimit.$waysOfAllSearches.withValue(isPastLimit ? Self.waysOfLadder - 1 : Self.waysOfLadder) {
			try await executeSafeDIToolQuery(
				typeName: "Step0",
				modules: application.moduleFixtures(order: order).map { QueryTestModule($0.name, $0.swiftFileContent, swiftFileContentByFilePath: $0.swiftFileContentByFilePath) },
				filesToDelete: &filesToDelete,
			)
		}

		let parameters = output.result.mock?.unfulfilledDependencies.map { "\($0.label): \($0.type)" }
		#expect(parameters == (isPastLimit ? ["lamp: Shade", "lamp_Lamp: Lamp"] : ["lamp_Shade: Shade", "lamp: Lamp"]))
	}

	/// `Album` makes a `lamp`, and `Browser`, which receives it, leads back to another `Album`. A tree that enters the loop by
	/// an `Album` made lazily ends where it meets one made at once, and the other way round, so no `Browser` stands above
	/// a type that makes a `lamp`.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases, LoopEntry.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_namesValueByItsLabel_whenOnlyOneOfTwoPropertiesOfSameLabelMakesTheirTypeLazily(order: MockLibraryTypesApplication.PropertyOrder, entry: LoopEntry) async throws {
		let modules = Self.loopApplication(entry: entry, entersAtBrowser: false).moduleFixtures(order: order)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(output: output, modules: modules),
			running: """
			let lamp = Lamp()
			let shelf = Screen.mock(lamp: lamp).shelfBuilder.instantiate()
			let browser = shelf.album\(entry.readOfFirstAlbum).browserBuilder.instantiate()
			let again = browser.shop.album\(entry.readOfNextAlbum)
			print(shelf.album\(entry.readOfFirstAlbum).lamp === lamp, browser.lamp === lamp, again.lamp === lamp)
			""",
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		if let printed {
			#expect(printed == "true true true\n")
		}

		#expect(Self.nameOfFirstParameter(in: output) == "lamp")
	}

	/// Entered by a `Browser`, the same loop does lead to an `Album` beneath it.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases, LoopEntry.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_namesValueByItsType_whenAnotherWayEntersLoopByTypeThatReceivesIt(order: MockLibraryTypesApplication.PropertyOrder, entry: LoopEntry) async throws {
		let modules = Self.loopApplication(entry: entry, entersAtBrowser: true).moduleFixtures(order: order)

		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(Self.nameOfFirstParameter(in: output) == "lamp_Lamp")
	}

	/// Every type of this loop leads to an `Attic` or a `Loft`, which receive the `lamp`, only past a type that makes one, and
	/// each of the three that make one stands beneath the other two. A `Loft` still stands above a `Cellar`, so the name holds
	/// the type.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_namesValueByItsType_whenMoreTypesOfLoopMakeItThanReceiveIt(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		let modules = MockLibraryTypesApplication(
			modules: [MockLibraryTypesApplication.Module(name: "App", dependencies: [], types: [
				"""
				public final class Lamp: Sendable {
				    public init() {}
				}
				""",
				Self.type("Cellar", ["@Instantiated let lamp: Lamp", "@Instantiated let gardenBuilder: Instantiator<Garden>"]),
				Self.type("Garden", ["@Instantiated let lamp: Lamp", "@Instantiated let hallBuilder: Instantiator<Hall>", "@Instantiated let porchBuilder: Instantiator<Porch>"]),
				Self.type("Hall", ["@Instantiated let lobbyBuilder: Instantiator<Lobby>"]),
				Self.type("Lobby", ["@Instantiated let studyBuilder: Instantiator<Study>"]),
				Self.type("Study", ["@Instantiated let atticBuilder: Instantiator<Attic>"]),
				Self.type("Attic", ["@Received let lamp: Lamp", "@Instantiated let porchBuilder: Instantiator<Porch>"]),
				Self.type("Porch", ["@Instantiated let lamp: Lamp", "@Instantiated let loftBuilder: Instantiator<Loft>"]),
				Self.type("Loft", ["@Received let lamp: Lamp", "@Instantiated let cellarBuilder: Instantiator<Cellar>"]),
				Self.type("Screen", ["@Instantiated let cellarBuilder: Instantiator<Cellar>"], isMocked: true),
			].joined(separator: "\n\n"))],
			program: { _ in "" },
		).moduleFixtures(order: order)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(output: output, modules: modules),
			running: """
			let lamp = Lamp()
			func show(_ cellar: Cellar) -> Cellar {
			    let garden = cellar.gardenBuilder.instantiate()
			    let attic = garden.hallBuilder.instantiate().lobbyBuilder.instantiate().studyBuilder.instantiate().atticBuilder.instantiate()
			    let porch = attic.porchBuilder.instantiate()
			    let loft = porch.loftBuilder.instantiate()
			    print(cellar.lamp === lamp, garden.lamp === lamp, attic.lamp === lamp, porch.lamp === lamp, loft.lamp === lamp)
			    return loft.cellarBuilder.instantiate()
			}
			_ = show(show(Screen.mock(lamp_Lamp: lamp).cellarBuilder.instantiate()))
			""",
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		if let printed {
			#expect(printed == "true true true true true\ntrue true true true true\n")
		}

		#expect(Self.nameOfFirstParameter(in: output) == "lamp_Lamp")
	}

	/// The public mock of `House` builds the loop as well, with the caller’s builder in place of the `lamp`: what one mock
	/// builds says nothing about the names of the other.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_namesValueByItsLabel_whenPublicMockBuildsSameLoop(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		let modules = MockLibraryTypesApplication(
			modules: [MockLibraryTypesApplication.Module(name: "App", dependencies: [], types: [
				"""
				public final class Lamp: Sendable {
				    public init() {}
				}
				""",
				Self.type("Album", ["@Instantiated let lamp: Lamp", "@Instantiated let browserBuilder: Instantiator<Browser>"]),
				Self.type("Browser", ["@Instantiated let shopBuilder: Instantiator<Shop>"]),
				Self.type("Shop", ["@Instantiated let albumBuilder: Instantiator<Album>"]),
				Self.type("Screen", ["@Instantiated let coverBuilder: Instantiator<Album>"], isMocked: true),
				Self.type("House", ["@Instantiated let screen: Screen"], isMocked: true).replacing("generateMock: true", with: "generateMock: .public"),
			].joined(separator: "\n\n"))],
			program: { _ in "" },
		).moduleFixtures(order: order)

		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(Self.nameOfFirstParameter(in: output) == "lamp")
	}

	/// The loop is searched once for the module, whichever mocks enter it.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func mockParameterFacts_searchesLoopOnce_whenManyMocksEnterIt() async throws {
		var counts = [Int]()
		for mockCount in [1, 10, 100] {
			let screens = (0..<mockCount).map { index in
				Self.type("Screen\(index)", ["@Instantiated let step0: Step0"], isMocked: true)
			}
			let source = ([Self.ladder(mockedStepCount: 0)] + screens).joined(separator: "\n\n")
			let count = GenerationWorkCount(of: [.workingOutMockParameters])
			_ = try await GenerationWork.$observer.withValue(count.observer) {
				try await MockParameterFactsAnswers(ofMocksIn: source)
			}
			counts.append(count.elementCount)
		}

		#expect(counts[0] > 1 << 17, "\(counts)")
		#expect(counts[1] - counts[0] < 1 << 10, "\(counts)")
		#expect(counts[2] - counts[1] < 1 << 13, "\(counts)")
	}

	/// Each mocked type of the loop enters it elsewhere, and all of them share the ways that SafeDI follows, here fewer than
	/// the loop has.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func mockParameterFacts_sharesItsSearchesOverTheLoop_whenEveryTypeOfTheLadderMocks() async throws {
		var counts = [Int]()
		for mockedStepCount in [1, Self.stepCount] {
			let count = GenerationWorkCount(of: [.workingOutMockParameters])
			_ = try await MockParameterHidingLimit.$waysOfAllSearches.withValue(1 << 12) {
				try await GenerationWork.$observer.withValue(count.observer) {
					try await MockParameterFactsAnswers(ofMocksIn: Self.ladder(mockedStepCount: mockedStepCount))
				}
			}
			counts.append(count.elementCount)
		}

		#expect(counts[0] > 1 << 13, "\(counts)")
		#expect(counts[1] < 2 * counts[0], "\(counts)")
	}

	/// The searches follow each way once for all labels whose names aren’t settled yet, so every further label adds the same
	/// small part.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func mockParameterFacts_followsEachWayOnceForAllLabels_whenLoopHoldsMoreContestedLabels() async throws {
		var counts = [Int]()
		for contestedLabelCount in [1, 2, 4] {
			let count = GenerationWorkCount(of: [.workingOutMockParameters])
			_ = try await GenerationWork.$observer.withValue(count.observer) {
				try await MockParameterFactsAnswers(ofMocksIn: Self.ladder(mockedStepCount: 1, contestedLabelCount: contestedLabelCount))
			}
			counts.append(count.elementCount)
		}

		#expect(counts == [398_551, 398_877, 399_313])
	}

	/// Twice as many types that are each made lazily and at once cost twice as much to take for one.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func mockParameterFacts_growsWithTheTypes_whenEachIsMadeLazilyAndAtOnce() async throws {
		var counts = [Int]()
		for count in [20, 40, 80] {
			let types = (0..<count).flatMap { index in
				[
					Self.type("Page\(index)", ["@Instantiated let lamp: Lamp"]),
					Self.type("Shelf\(index)", ["@Instantiated let page\(index): LazilyInstantiated<Page\(index)>"]),
					Self.type("Shop\(index)", ["@Instantiated let page\(index): Page\(index)"]),
				]
			}
			let screen = Self.type("Screen", (0..<count).flatMap { ["@Instantiated let shelf\($0): Shelf\($0)", "@Instantiated let shop\($0): Shop\($0)"] }, isMocked: true)
			let work = GenerationWorkCount(of: [.workingOutMockParameters])
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await MockParameterFactsAnswers(ofMocksIn: (types + ["public final class Lamp { public init() {} }", screen]).joined(separator: "\n\n"))
			}
			counts.append(work.elementCount)
		}

		#expect(counts[0] > 0, "\(counts)")
		#expect(Double(counts[2] - counts[1]) < 2.2 * Double(counts[1] - counts[0]), "\(counts)")
	}

	/// Who makes the ladder’s `Lamp`.
	enum LadderForm {
		case oneTypeMakesLamp
		/// `Lantern`, which `Last` holds beside the `LampHolder`, makes one too.
		case severalTypesMakeLamp
		/// As above, in a ladder whose builders are `Sendable`.
		case severalTypesMakeLampInSendableFunctions
	}

	/// The wrappers of the two properties of one label that make an `Album`, and of the builder that the loop goes through.
	enum LoopEntry: CaseIterable {
		case lazily
		case atOnce
		case lazilyIntoLoopWithSendableBuilder

		var firstAlbum: String {
			switch self {
			case .lazily, .lazilyIntoLoopWithSendableBuilder: "LazilyInstantiated<Album>"
			case .atOnce: "Album"
			}
		}

		var nextAlbum: String {
			switch self {
			case .atOnce: "LazilyInstantiated<Album>"
			case .lazily, .lazilyIntoLoopWithSendableBuilder: "Album"
			}
		}

		var browserBuilder: String {
			switch self {
			case .lazilyIntoLoopWithSendableBuilder: "SendableInstantiator<Browser>"
			case .lazily, .atOnce: "Instantiator<Browser>"
			}
		}

		var readOfFirstAlbum: String {
			firstAlbum == "Album" ? "" : ".instance"
		}

		var readOfNextAlbum: String {
			nextAlbum == "Album" ? "" : ".instance"
		}
	}

	// MARK: Private

	private static func loopApplication(entry: LoopEntry, entersAtBrowser: Bool) -> MockLibraryTypesApplication {
		MockLibraryTypesApplication(
			modules: [MockLibraryTypesApplication.Module(name: "App", dependencies: [], types: [
				"""
				public final class Lamp: Sendable {
				    public init() {}
				}
				""",
				type("Album", ["@Instantiated let lamp: Lamp", "@Instantiated let browserBuilder: \(entry.browserBuilder)"]),
				type("Browser", ["@Received let lamp: Lamp", "@Instantiated let shop: Shop"]),
				type("Shop", ["@Instantiated let album: \(entry.nextAlbum)"]),
				type("Shelf", ["@Instantiated let album: \(entry.firstAlbum)"]),
				type("Lobby", ["@Instantiated let lamp: Lamp", "@Instantiated let browserBuilder: \(entry.browserBuilder)"]),
				type("Screen", ["@Instantiated let shelfBuilder: Instantiator<Shelf>"] + (entersAtBrowser ? ["@Instantiated let lobby: Lobby"] : []), isMocked: true),
			].joined(separator: "\n\n"))],
			program: { _ in "" },
		)
	}

	private static func nameOfFirstParameter(in output: MultiModuleTestOutput) -> Substring {
		let lines = (output.modules["App"]?.generatedFiles["App.swift"] ?? "").split(separator: "\n", omittingEmptySubsequences: false)
		return lines.firstIndex(of: "    static func mock(").map { lines[$0 + 1].drop { $0 == " " }.prefix { $0 != ":" } } ?? ""
	}

	private static let stepCount = 16
	/// The lowest limit at which the search settles the loop of `ladder(mockedStepCount:)` where `Step0` alone is mocked. More
	/// than 200,000 ways pass no type twice, and most of them go on as another does.
	private static let waysOfLadder = 198_438

	private var filesToDelete: [URL]

	/// The lines of the generated `mock()` of `Step0` from its comment to its second parameter, once a program that calls it
	/// has found each type’s own value on both rounds of the loop.
	private mutating func signatureOfMock(ofLadderWithin limit: Int, form: LadderForm = .oneTypeMakesLamp, order: MockLibraryTypesApplication.PropertyOrder, arguments: String) async throws -> String {
		let modules = MockLibraryTypesApplication(
			modules: [MockLibraryTypesApplication.Module(name: "App", dependencies: [], types: Self.ladder(mockedStepCount: 1, form: form))],
			program: { _ in "" },
		).moduleFixtures(order: order)
		let output = try await MockParameterHidingLimit.$waysOfAllSearches.withValue(limit) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(output: output, modules: modules),
			running: """
			func show(_ round: String, _ step: Step\(Self.stepCount - 1)) {
			    let near = step.nearBuilder.instantiate()
			    print(round, step.far.shade.lamp.name, step.far.last.lampHolder.lamp.name, near.shade.lamp.name, near.far.last.lampHolder.lamp.name)
			}
			let step = Step0.mock(\(arguments))
			show("first", step\(String(repeating: ".next", count: Self.stepCount - 1)))
			let again = step\(String(repeating: ".next", count: Self.stepCount - 1)).far.last.againBuilder.instantiate()
			show("second", again\(String(repeating: ".next", count: Self.stepCount - 1)))
			""",
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		if let printed {
			#expect(printed == """
			first shade lamp shade lamp
			second shade lamp shade lamp

			""")
		}
		let lines = (output.modules["App"]?.generatedFiles["App.swift"] ?? "").split(separator: "\n", omittingEmptySubsequences: false)
		guard let declaration = lines.firstIndex(of: "    static func mock(") else { return "" }
		let comment = lines[..<declaration].reversed().prefix { $0.hasPrefix("    ///") }
		return lines[(declaration - comment.count)..<(declaration + 3)].joined(separator: "\n")
	}

	/// Steps that each lead to the next two, so that the ways to the last grow with every step. From there `Near` and `Far`
	/// both lead to the type that reads one lamp, but only a way through both goes on from it to the type that makes the other.
	private static func ladder(mockedStepCount: Int, contestedLabelCount: Int = 1, form: LadderForm = .oneTypeMakesLamp) -> String {
		let labels = ["lamp"] + (1..<contestedLabelCount).map { "lamp\($0)" }
		let values = ["Shade", "Lamp"].map { name in
			"""
			public final class \(name) {
			    public init(name: String) { self.name = name }
			    public let name: String
			}
			"""
		}
		let steps = (0..<stepCount).map { index in
			type(
				"Step\(index)",
				[index + 1 < stepCount ? "@Instantiated let next: Step\(index + 1)" : "@Instantiated let nearBuilder: Instantiator<Near>"]
					+ [index + 2 < stepCount ? "@Instantiated let shortcut: Instantiator<Step\(index + 2)>" : "@Instantiated let far: Far"],
				isMocked: index < mockedStepCount,
			)
		}
		let severalTypesMakeLamp = switch form {
		case .oneTypeMakesLamp: false
		case .severalTypesMakeLamp, .severalTypesMakeLampInSendableFunctions: true
		}
		let types = (values + steps + [
			type("Near", ["@Instantiated let far: Far", "@Instantiated let shade: ShadeHolder"]),
			type("Far", ["@Instantiated let shade: ShadeHolder", "@Instantiated let last: Last"]),
			type("ShadeHolder", labels.map { "@Received let \($0): Shade" } + ["@Instantiated let nearBuilder: Instantiator<Near>"]),
			type("Last", ["@Instantiated let lampHolder: LampHolder"] + (severalTypesMakeLamp ? ["@Instantiated let lantern: Lantern"] : []) + ["@Instantiated let againBuilder: Instantiator<Step0>"]),
			type("LampHolder", labels.map { "@Instantiated let \($0): Lamp" }),
		] + (severalTypesMakeLamp ? [type("Lantern", labels.map { "@Instantiated let \($0): Lamp" })] : [])).joined(separator: "\n\n")
		return switch form {
		case .oneTypeMakesLamp, .severalTypesMakeLamp:
			types
		case .severalTypesMakeLampInSendableFunctions:
			types.replacing(": Instantiator<", with: ": SendableInstantiator<").replacing(": Instantiable {", with: ": Instantiable, @unchecked Sendable {").replacing("public final class Shade {", with: "public final class Shade: Sendable {")
		}
	}

	private static func type(_ name: String, _ declarations: [String], isMocked: Bool = false) -> String {
		let properties = declarations.map { $0.split(separator: " ", maxSplits: 2)[2] }
		let assignments = properties.map { property in
			let label = property.prefix { $0 != ":" }
			return "self.\(label) = \(label)"
		}
		return """
		@Instantiable\(isMocked ? "(generateMock: true)" : "")
		public final class \(name): Instantiable {
		    public init(\(properties.joined(separator: ", "))) {
		        \(assignments.joined(separator: "\n        "))
		    }
		    \(declarations.map { $0.replacing(" let ", with: " public let ") }.joined(separator: "\n    "))
		}
		"""
	}
}
