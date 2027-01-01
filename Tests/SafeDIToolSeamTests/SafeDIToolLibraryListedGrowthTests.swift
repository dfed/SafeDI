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
@testable import SafeDIToolTestSupport

/// Library types whose work or generated code grows faster than the app, each a line of `Documentation/Design/growth-debt.md`.
/// The limits are today’s counts at three sizes, each twice the one before unless a test says otherwise, so none can start to grow
/// faster unseen.
struct SafeDIToolLibraryListedGrowthTests: ~Copyable {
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

	/// `Shelf` opens a ring of lazily built steps at its first step and at its last.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsNoFasterThanListed_whenLibraryEntersALoopAtTwoTypes() async throws {
		try await expectGrowth(of: Self.ringEnteredAtTwoSteps, limits: [
			16: Limits(codeBytes: 14_411, steps: [.comparingFormsOfSeamWays: 3_124]),
			32: Limits(codeBytes: 26_331, steps: [.comparingFormsOfSeamWays: 11_348]),
			64: Limits(codeBytes: 50_171, steps: [.comparingFormsOfSeamWays: 43_156]),
		])
	}

	/// `Lamp` fills the place of every page, each a library type, and receives the builders of all of them.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsNoFasterThanListed_whenOneTypeFillsThePlaceOfManyLibraryTypesAndReadsAllTheirBuilders() async throws {
		try await expectGrowth(of: Self.pagesFilledByOneLamp, limits: [
			8: Limits(codeBytes: 54_960, steps: [.holdingWorldFacts: 13_398, .settlingReadsOfRoot: 1_646, .comparingFormsOfSeamWays: 942]),
			16: Limits(codeBytes: 164_926, steps: [.holdingWorldFacts: 70_070, .settlingReadsOfRoot: 6_358, .comparingFormsOfSeamWays: 3_422]),
			32: Limits(codeBytes: 561_718, steps: [.holdingWorldFacts: 462_850, .settlingReadsOfRoot: 24_998, .comparingFormsOfSeamWays: 12_990]),
		])
	}

	/// `Garage` opens the library type `Car` through many pages. Another library’s type fills the place of `Car`, and what fills
	/// that one’s leaves a place open.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsNoFasterThanListed_whenLibraryTypeOpensAnotherManyTimes() async throws {
		try await expectGrowth(of: Self.garageOfPages, limits: [
			8: Limits(codeBytes: 32_039, steps: [.comparingFormsOfSeamWays: 1_856]),
			16: Limits(codeBytes: 59_983, steps: [.comparingFormsOfSeamWays: 6_528]),
			32: Limits(codeBytes: 133_047, steps: [.comparingFormsOfSeamWays: 24_320]),
		])
	}

	/// `House` holds the library type `Hall` under many names, and `Hall` leads back to itself through what fills its porch.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsNoFasterThanListed_whenLibraryHoldsOneTypeOfALoopUnderManyNames() async throws {
		try await expectGrowth(of: Self.houseOfHalls, limits: [
			8: Limits(codeBytes: 27_957, steps: [.comparingFormsOfSeamWays: 5_108]),
			16: Limits(codeBytes: 41_500, steps: [.comparingFormsOfSeamWays: 13_524]),
			32: Limits(codeBytes: 78_636, steps: [.comparingFormsOfSeamWays: 41_876]),
		])
	}

	/// `Home` and a shared `Menu` both open every screen, and the `Menu` opens `Home` too. The work more than doubles with each
	/// screen, as in 2.4.6, so these sizes are one screen apart.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsNoFasterThanListed_whenHomeAndSharedMenuBothOpenEveryScreen() async throws {
		try await expectGrowth(of: Self.screensOpenedByHomeAndMenu, limits: [
			4: Limits(codeBytes: 119_176, steps: [.presentingPassedUpPlaces: 8_290, .comparingFormsOfSeamWays: 11_552, .gatheringHiddenValuesOfFills: 8_036]),
			5: Limits(codeBytes: 197_654, steps: [.presentingPassedUpPlaces: 157_688, .comparingFormsOfSeamWays: 72_486, .gatheringHiddenValuesOfFills: 59_922]),
			6: Limits(codeBytes: 305_665, steps: [.presentingPassedUpPlaces: 5_125_828, .comparingFormsOfSeamWays: 509_712, .gatheringHiddenValuesOfFills: 505_206]),
		])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The most that one size may take: bytes of generated code, and counts of the steps that grow fastest there.
	private struct Limits {
		let codeBytes: Int
		let steps: KeyValuePairs<GenerationWork.Step, Int>
	}

	/// Expects no more than `limits`, by size. A size beyond its limits ends the test, as the larger ones could take minutes.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func expectGrowth(of modules: (Int) -> [ModuleFixture], limits: KeyValuePairs<Int, Limits>) async throws {
		for (count, limits) in limits {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let output = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules(count), integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
			}
			let codeBytes = output.modules.values.flatMap(\.generatedFiles.values).map(\.utf8.count).reduce(0, +)
			try #require(codeBytes > 0 && codeBytes <= limits.codeBytes, "\(count): \(codeBytes) bytes")
			for (step, limit) in limits.steps {
				let taken = work.recorded.first { $0.step == step }?.elementCount ?? 0
				try #require(taken > 0 && taken <= limit, "\(count): \(step) \(taken)")
			}
		}
	}

	private typealias Loops = SafeDIToolLibraryLoopInsideLoopTests.Loops

	private static func module(_ name: String, dependencies: [String] = [], _ types: [String]) -> ModuleFixture {
		ModuleFixture(name: name, packageName: "Shop", swiftFileContent: [
			(dependencies.map { "import \($0)" } + types).joined(separator: "\n"),
		], dependencies: dependencies)
	}

	private static func ringEnteredAtTwoSteps(_ count: Int) -> [ModuleFixture] {
		let steps = (0..<count).map { step in
			let next = (step + 1) % count
			return Loops.type("Step\(step)", step == count - 2
				? ["@Instantiated let step\(next): LazilyInstantiated<Step\(next)>", "@Instantiated let engine: any Engine"]
				: ["@Instantiated let step\(next)Builder: Instantiator<Step\(next)>"])
		}
		return [module("Library", ["public protocol Engine: Sendable {}"] + steps + [
			Loops.type("Shelf", [0, count - 1].map { "@Instantiated let step\($0)Builder: Instantiator<Step\($0)>" }),
			Loops.type("Stock", isLibraryType: true, ["@Instantiated let shelf: LazilyInstantiated<Shelf>"]),
		])]
	}

	private static func pagesFilledByOneLamp(_ count: Int) -> [ModuleFixture] {
		[
			module("Pages", ["public protocol Light: Sendable {}", "public protocol Bulb: Sendable {}"] + (0..<count).map {
				Loops.type("Page\($0)", isLibraryType: true, ["@Instantiated let light: any Light"])
			}),
			module("Books", dependencies: ["Pages"], [
				Loops.type("Lamp", conformance: "Light", fulfilling: "Light", ["@Instantiated let bulb: any Bulb"] + (0..<count).map {
					"@Received(onlyIfAvailable: true) let page\($0)Builder: Instantiator<Page\($0)>?"
				}),
				Loops.type("Chapter", (0..<count).map { "@Instantiated let page\($0)Builder: Instantiator<Page\($0)>" }),
				Loops.type("Book", isLibraryType: true, ["@Instantiated let chapter: Chapter"]),
			]),
		]
	}

	private static func garageOfPages(_ count: Int) -> [ModuleFixture] {
		[
			module("Cars", ["public protocol Drive: Sendable {}", Loops.type("Car", isLibraryType: true, ["@Instantiated(fulfilledByType: \"Motor\") let drive: any Drive"])]),
			module("Motors", dependencies: ["Cars"], ["public protocol Engine: Sendable {}", Loops.type("Motor", isLibraryType: true, conformance: "Drive", ["@Instantiated(fulfilledByType: \"Piston\") let engine: any Engine"])]),
			module("Garages", dependencies: ["Cars", "Motors"], [
				"public protocol Spark: Sendable {}",
				Loops.type("Piston", isLibraryType: true, conformance: "Engine", ["@Instantiated(fulfilledByType: \"Plug\", onlyIfAvailable: true) let spark: (any Spark)?"]),
			] + (0..<count).map { Loops.type("Page\($0)", ["@Instantiated let car: Car"]) } + [
				Loops.type("Garage", isLibraryType: true, (0..<count).map { "@Instantiated let page\($0)Builder: Instantiator<Page\($0)>" }),
			]),
		]
	}

	private static func houseOfHalls(_ count: Int) -> [ModuleFixture] {
		[
			module("Porches", ["public protocol Post: Sendable {}", Loops.type("Porch", isLibraryType: true, ["@Instantiated let post: any Post"])]),
			module("Houses", dependencies: ["Porches"], [
				"public protocol Window: Sendable {}",
				Loops.type("Lamp", []),
				Loops.type("Passage", ["@Instantiated let hall: Instantiator<Hall>"]),
				Loops.type("Hall", ["@Instantiated let porch: Porch"]),
				Loops.type("Pole", conformance: "Post", fulfilling: "Post", [
					"@Instantiated(onlyIfAvailable: true) let window: (any Window)?",
					"@Instantiated let lamp: Lamp",
					"@Instantiated let hall: Instantiator<Hall>",
					"@Instantiated let porch: SendableInstantiator<Porch>",
				]),
				Loops.type("House", isLibraryType: true, ["@Instantiated let hall: Hall", "@Instantiated let passage: Passage"] + (0..<count).map { "@Instantiated let hall\($0): Hall" }),
			]),
		]
	}

	private static func screensOpenedByHomeAndMenu(_ count: Int) -> [ModuleFixture] {
		let screenModules = (0..<count).map { "Screens\($0)" }
		let screenBuilders = (0..<count).map { "@Instantiated(fulfilledByType: \"Screen\($0)\") let screen\($0)Builder: ErasedInstantiator<(), any Screening\($0)>" }
		return [
			module("Base", ["public protocol Homing: Sendable {}", "public protocol Banner: Sendable {}", Loops.type("Lamp", [])]
				+ (0..<count).map { "public protocol Screening\($0): Sendable {}" }),
			module("Shared", dependencies: ["Base"], [Loops.type("Menu", screenBuilders + ["@Instantiated(fulfilledByType: \"Home\") let homeBuilder: ErasedInstantiator<(), any Homing>"])]),
		] + (0..<count).map { screen in
			module(screenModules[screen], dependencies: ["Base", "Shared"], [
				Loops.type("Screen\(screen)", isLibraryType: true, conformance: "Screening\(screen)", [
					"@Instantiated let menu: Menu",
					"@Received(onlyIfAvailable: true) let lamp: Lamp?",
				] + (screen == 0 ? ["@Instantiated(onlyIfAvailable: true) let banner: (any Banner)?"] : [])),
			])
		} + [
			module("Start", dependencies: ["Base"], [Loops.type("Home", isLibraryType: true, conformance: "Homing", screenBuilders + ["@Instantiated let lamp: Lamp"])]),
			module("Joined", dependencies: ["Base", "Shared"] + screenModules + ["Start"], [
				Loops.type("Entry", isLibraryType: true, ["@Instantiated(fulfilledByType: \"Home\") let home: any Homing"]),
			]),
		]
	}
}
