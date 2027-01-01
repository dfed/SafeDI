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

/// A library type hands every library type it builds what it has bound before it, through all the libraries between it and
/// the app that fills their places. The code that does so grows with the libraries and the values, never with their product.
struct SafeDIToolLibraryMemberValueGrowthTests: ~Copyable {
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

	/// The app’s fill reads the user `Screen` forwards, which `Screen` has bound before the library type of its own module it
	/// builds, and the tokens of the first and the last middle library.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillWhatOneModuleHands_whenThreeMiddleLibrariesPassUpThePlaceBeneathAForwardedUser(reversed: Bool) async throws {
		let app = Self.chainOfMiddleLibraries(3)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	/// Only the nested type names a middle library writes may grow with the square of the libraries beneath it, so its own
	/// functions and the values it names are counted, and the app’s code in bytes.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesAsMuchForEachFurtherMiddleLibrary_whenEachHandsAValueOfItsOwn() async throws {
		var functions = [Int]()
		var values = [Int]()
		var appBytes = [Int]()
		var appValues = [Int]()
		for length in Self.lengths {
			let modules = Self.chainOfMiddleLibraries(length).modules(reversed: false)
			let code = try await generatedCode(of: modules)
			let middle = try #require(code["Middle\(length - 1)"])
			let app = try #require(code["App"])
			functions.append(middle.matches(of: /\b(?:func|init)\b/).count)
			values.append(middle.matches(of: /\b(?:user|token\d+)\b/).count)
			appBytes.append(app.utf8.count)
			appValues.append(app.matches(of: /\b(?:user|token\d+)\b/).count)
		}
		#expect(Self.growsNoFasterThanTheChain(functions))
		#expect(Self.growsNoFasterThanTheChain(values))
		#expect(Self.growsNoFasterThanTheChain(appBytes))
		#expect(Self.growsNoFasterThanTheChain(appValues))
	}

	/// What the last middle library and the app above it take is what the chain takes beyond its libraries but the last.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheChain_whenEachMiddleLibraryHandsAValueOfItsOwn() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for length in Self.lengths {
			let modules = Self.chainOfMiddleLibraries(length).modules(reversed: false)
			let whole = try await countedWork(of: modules)
			let beneath = try await countedWork(of: Array(modules.dropLast(2)))
			work.append(whole.merging(beneath, uniquingKeysWith: -))
		}
		let stepsThatGrowFaster = GenerationWork.Step.allCases.filter { step in
			!Self.growsNoFasterThanTheChain(work.map { $0[step, default: 0] })
		}
		#expect(stepsThatGrowFaster.filter { $0 != .readingInnerRoutes && $0 != .bindingTypeBodies && $0 != .comparingLevelsAskedFor && $0 != .followingValuesThroughLoops } == [])
		// The check against wrong values follows what each library hands on through all those above it, until it reads a type once for all
		// of them, in a small release after 2.4.7. These are upper limits, today’s counts. A change may lower them and never raise them.
		let valuesFollowed = work.map { $0[.followingValuesThroughLoops, default: 0] }
		#expect(zip(valuesFollowed, [853, 2_217, 6_769]).allSatisfy { $0 <= $1 }, "\(valuesFollowed)")
		withKnownIssue("The routes to a middle library’s places are read through every library beneath, until a place names the member of its level (left to the release after 2.4.7).") {
			#expect(!stepsThatGrowFaster.contains(.readingInnerRoutes))
		}
		withKnownIssue("The type of each level spells the types of all the levels it holds, until a place names the member of its level (left to the release after 2.4.7).") {
			#expect(!stepsThatGrowFaster.contains(.bindingTypeBodies))
			#expect(!stepsThatGrowFaster.contains(.comparingLevelsAskedFor))
		}
	}

	/// `Outer` of `Session` builds `count` library types of `Core`, each with a place of its own that `Session` fills with a type
	/// whose place the app fills. Every type between `Outer` and a place has a member that leads there, so the work follows
	/// those members: the places times the depth of the tree, which grows by one as the places double.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesAsMuchForEachFurtherLibraryType_whenOneLibraryTypeBuildsManyOfAnotherModule() async throws {
		var bytes = [Int]()
		for count in Self.libraryTypeCounts {
			let code = try await generatedCode(of: Self.libraryOverManyLibraryTypes(count))
			try bytes.append(#require(code["Session"]).utf8.count)
		}
		#expect(Self.growsNoFasterThanTheMembersAbovePlaces(bytes))
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheLibraryTypes_whenOneLibraryTypeBuildsManyOfAnotherModule() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for count in Self.libraryTypeCounts {
			try await work.append(countedWork(of: Self.libraryOverManyLibraryTypes(count)))
		}
		let stepsThatGrowFaster = GenerationWork.Step.allCases.filter { step in
			!Self.growsNoFasterThanTheMembersAbovePlaces(work.map { $0[step, default: 0] })
		}
		#expect(stepsThatGrowFaster == [])
	}

	/// No place beneath a call may read a value the library builds, so no call hands one.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesAsMuchForEachFurtherValueAndCall_whenOneLibraryTypeBindsValuesBetweenItsCalls() async throws {
		var bytes = [Int]()
		var values = [Int]()
		for count in Self.libraryTypeCounts {
			let code = try await generatedCode(of: Self.libraryWithValuesBetweenCalls(count))
			let session = try #require(code["Session"])
			bytes.append(session.utf8.count)
			values.append(session.matches(of: /\bvalue\d+\b/).count)
		}
		#expect(Self.growsNoFasterThan(Self.libraryTypeCounts, bytes))
		#expect(Self.growsNoFasterThan(Self.libraryTypeCounts, values))
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheValuesAndCalls_whenOneLibraryTypeBindsValuesBetweenItsCalls() async throws {
		var work = [[GenerationWork.Step: Int]]()
		for count in Self.libraryTypeCounts {
			try await work.append(countedWork(of: Self.libraryWithValuesBetweenCalls(count)))
		}
		let stepsThatGrowFaster = GenerationWork.Step.allCases.filter { step in
			!Self.growsNoFasterThan(Self.libraryTypeCounts, work.map { $0[step, default: 0] })
		}
		// A place that a call passes up says of each value bound on the way to the call that the caller can’t read it, so the
		// places times the values above them are presented, as the module’s `.safedi` lists them.
		#expect(stepsThatGrowFaster == [.presentingPassedUpPlaces, .keepingHiddenValuesOfPlaces])
		#expect(work.map { $0[.keepingHiddenValuesOfPlaces, default: 0] } == [272, 1_056, 4_160, 16_512])
	}

	// MARK: Shapes

	private static let lengths = [4, 8, 16]
	private static let libraryTypeCounts = [8, 16, 32, 64]

	/// `Screen` forwards a user and builds `Section`, a library type of its own module with a place. Each of `length` middle
	/// libraries builds a token of its own and the library type beneath it, whose place it fills with a type that has a place
	/// of its own. The app fills the last place with a type that reads the user and two of the tokens.
	private static func chainOfMiddleLibraries(_ length: Int) -> LibraryOwnTreeApp {
		var modules: [(name: String, types: [String])] = [("Screens", [
			"public protocol Detail: AnyObject {}",
			type("User"),
			type("Section", isLibraryType: true, [#"@Instantiated(fulfilledByType: "Detail0") let detail: any Detail"#]),
			type("Screen", isLibraryType: true, ["@Forwarded let user: User", "@Instantiated let section: Section"]),
		])]
		for index in 0..<length {
			modules.append(("Middle\(index)", [
				"public protocol Section\(index): AnyObject {}",
				type("Token\(index)"),
				type("Detail\(index)", conformances: ", \(index == 0 ? "Detail" : "Section\(index - 1)")", [#"@Instantiated(fulfilledByType: "Detail\#(index + 1)") let next: any Section\#(index)"#]),
				type("Outer\(index)", isLibraryType: true, [
					"@Instantiated let token\(index): Token\(index)",
					index == 0 ? "@Instantiated let openedBuilder: Instantiator<Screen>" : "@Instantiated let opened: Outer\(index - 1)",
				]),
			]))
		}
		modules.append(("App", [
			type("Detail\(length)", conformances: ", Section\(length - 1)", [
				"@Received let token\(length - 1): Token\(length - 1)",
				"@Received let token0: Token0",
				"@Received(onlyIfAvailable: true) let user: User?",
			]),
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let outer: Outer\(length - 1)"]),
		]))
		let text = modules.enumerated().map { index, module in
			(["// module: \(module.name) package: Shop"] + modules.prefix(index).map { "import \($0.name)" } + module.types).joined(separator: "\n")
		}.joined(separator: "\n")
		return LibraryOwnTreeApp(
			name: "chain-of-\(length)-middle-libraries",
			text: text,
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			openedValues: "Root().outer\(String(repeating: ".opened", count: length - 1)).openedBuilder.instantiate(User())",
		)
	}

	/// `Outer` reaches `count` library types through a binary tree of plain types.
	private static func libraryOverManyLibraryTypes(_ count: Int) -> [ModuleFixture] {
		let core = (0..<count).flatMap { index in
			[
				"public protocol Service\(index): AnyObject {}\npublic protocol Gadget\(index): AnyObject {}",
				type("Inner\(index)", isLibraryType: true, ["@Instantiated let model\(index)Builder: Instantiator<Model\(index)>"]),
				type("Model\(index)", ["@Instantiated let service\(index): any Service\(index)"]),
			]
		}
		let services = (0..<count).map { index in
			LibraryAppType("LocalService\(index)", .fulfilling("Service\(index)"), ["@Instantiated let gadget\(index): any Gadget\(index)"]).source(reversed: false, isInOneModule: false, isSendable: false)
		}
		let nodes = (0..<(2 * count - 1)).map { index in
			type("Node\(index)", index < count - 1
				? ["@Instantiated let node\(2 * index + 1): Node\(2 * index + 1)", "@Instantiated let node\(2 * index + 2): Node\(2 * index + 2)"]
				: ["@Instantiated let inner\(index - count + 1): Inner\(index - count + 1)"])
		}
		let outer = type("Outer", isLibraryType: true, ["@Instantiated let node0: Node0"])
		return [
			ModuleFixture(name: "Core", packageName: "Shop", swiftFileContent: core),
			ModuleFixture(name: "Session", packageName: "Shop", swiftFileContent: (services + nodes + [outer]).map { "import Core\n\n" + $0 }, dependencies: ["Core"]),
		]
	}

	/// `Outer` builds `count` values, and after each of them a library type of `Core` whose place the app fills.
	private static func libraryWithValuesBetweenCalls(_ count: Int) -> [ModuleFixture] {
		let core = (0..<count).flatMap { index in
			[
				"public protocol Service\(index): AnyObject {}",
				type("Inner\(index)", isLibraryType: true, ["@Instantiated let service\(index): any Service\(index)"]),
			]
		}
		let values = (0..<count).map { type("Value\($0)") }
		let outer = type("Outer", isLibraryType: true, (0..<count).flatMap { ["@Instantiated let value\($0): Value\($0)", "@Instantiated let inner\($0): Inner\($0)"] })
		return [
			ModuleFixture(name: "Core", packageName: "Shop", swiftFileContent: core),
			ModuleFixture(name: "Session", packageName: "Shop", swiftFileContent: (values + [outer]).map { "import Core\n\n" + $0 }, dependencies: ["Core"]),
		]
	}

	private static func type(_ name: String, isLibraryType: Bool = false, conformances: String = "", _ declarations: [String] = []) -> String {
		seamFixtureType(named: name, isSeam: isLibraryType, isFinalClass: true, declarations: declarations, conformances: conformances)
	}

	// MARK: Growth

	/// Whether counts at `lengths` grow no faster than the chain.
	private static func growsNoFasterThanTheChain(_ counts: [Int]) -> Bool {
		growsNoFasterThan(lengths, counts)
	}

	/// Whether counts at `libraryTypeCounts` grow no faster than the members that lead to the places.
	private static func growsNoFasterThanTheMembersAbovePlaces(_ counts: [Int]) -> Bool {
		growsNoFasterThan(libraryTypeCounts.map { $0 * ($0.trailingZeroBitCount + 1) }, counts)
	}

	/// Whether each increase of `counts` over the one before it is at most that of `sizes`, with a tenth more allowed.
	/// Increases are compared, not ratios, since a linear count can start with an offset.
	private static func growsNoFasterThan(_ sizes: [Int], _ counts: [Int]) -> Bool {
		let increases = zip(counts, counts.dropFirst()).map { $1 - $0 }
		let sizeIncreases = zip(sizes, sizes.dropFirst()).map { $1 - $0 }
		return (1..<increases.count).allSatisfy { index in
			let increase = increases[index] * sizeIncreases[index - 1]
			let allowed = increases[index - 1] * sizeIncreases[index]
			return increase * 10 <= allowed * 11
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Each module’s generated code without its comments.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func generatedCode(of modules: [ModuleFixture]) async throws -> [String: String] {
		try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, viewsReferToModules: true, filesToDelete: &filesToDelete).modules.mapValues { module in
			module.generatedFiles.values
				.flatMap { $0.split(separator: "\n") }
				.filter { !$0.drop { $0 == " " || $0 == "\t" }.hasPrefix("//") }
				.joined(separator: "\n")
		}
	}

	/// The elements each counted step of `generate` counts over `modules`.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func countedWork(of modules: [ModuleFixture]) async throws -> [GenerationWork.Step: Int] {
		let work = GenerationWorkTotals()
		var files = [URL]()
		defer { filesToDelete += files }
		_ = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
		}
		return work.recorded.reduce(into: [:]) { $0[$1.step] = $1.elementCount }
	}
}
