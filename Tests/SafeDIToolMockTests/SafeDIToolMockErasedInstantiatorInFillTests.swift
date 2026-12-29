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

/// A mock whose call of another module's public mock is filled by a type that declares an erased instantiator of the wrong
/// forwarded properties, or whose place is such an erased instantiator, reports it as a production root does. Generated code
/// calls the built type with the elements of what the instantiator forwards, so without the error Swift refuses the code, or
/// takes it and drops an element the built type doesn't forward.
///
/// `Kit` declares `Lamp`, a public mock whose place is `any Oil`. Its `Wick` is `package`, so `App`, in another package, can
/// only call the mock. `Filler` fills the place, and `House` is the mocked type that builds `Lamp`.
struct SafeDIToolMockErasedInstantiatorInFillTests: ~Copyable {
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

	@Test(arguments: Mismatch.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsMismatch_whenTypeThatFillsPlaceDeclaresErasedInstantiatorOfOtherForwardedProperties(_ mismatch: Mismatch) async {
		await expectMismatchInFiller(mismatch)
	}

	@Test(arguments: ["generateMock: true", "generateMock: .public"], ["ErasedInstantiator", "SendableErasedInstantiator"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsMismatch_whenAnyKindOfMockCallsFilledMockOverEitherWrapper(house: String, wrapper: String) async {
		await expectMismatchInFiller(.elementNothingForwards, wrapper: wrapper, house: house)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsMismatch_whenErasedInstantiatorStandsBeneathTypeThatFillsPlace() async {
		await expectMismatchInFiller(.elementNothingForwards, isBeneathFiller: true)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsMismatch_whenFilledTypeIsAlsoGeneratedLibraryRoot() async {
		await expectMismatchInFiller(.elementNothingForwards, lamp: "generateDependencyTree: true, generateMock: .public")
	}

	@Test(arguments: Mismatch.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsMismatchAtPlace_whenFilledPlaceIsErasedInstantiatorOfOtherForwardedProperties(_ mismatch: Mismatch) async {
		await expectMismatchAtPlace(mismatch)
	}

	@Test(arguments: ["generateMock: .public", "generateDependencyTree: true, generateMock: .public"], ["ErasedInstantiator", "SendableErasedInstantiator"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsMismatchAtPlace_whenEitherWrapperIsPlaceOfPublicMockOrLibraryRoot(lamp: String, wrapper: String) async {
		await expectMismatchAtPlace(.elementNothingForwards, wrapper: wrapper, lamp: lamp)
	}

	@Test(arguments: [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsMismatchMockBuildsFirst_whenFillAndSiblingOfCallEachHoldOne(callIsFirst: Bool) async {
		// `House` builds in declaration order, and a call's fill is built where the call is.
		let call = "@Instantiated let lamp: Lamp"
		let sibling = "@Instantiated let shed: Shed"
		let instantiator = Self.instantiator(of: Mismatch.otherType.declared, wrapper: "ErasedInstantiator")
		let app = Self.gear(forwarding: Mismatch.otherType.forwarded) + [
			Self.filler([instantiator]),
			Self.type("Shed", [instantiator]),
			Self.type("House", arguments: "generateMock: true", callIsFirst ? [call, sibling] : [sibling, call]),
		]
		let owner = callIsFirst ? "Filler" : "Shed"
		await expectError("App", "\(owner).swift", Self.message(of: .otherType, property: "gear", owner: owner, built: "Gear", existential: "any Cog", wrapper: "ErasedInstantiator"), modules: Self.modules(lamp: "generateMock: .public", place: Self.plainPlace, app: app))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsMismatch_whenMocksBesideDoNotReachIt() async {
		let app = Self.appWithMocksBeside(["Attic", "Zoo"], overChainOf: 1)
		await expectError("App", "Filler.swift", Self.message(of: .otherType, property: "gear", owner: "Filler", built: "Gear", existential: "any Cog", wrapper: "ErasedInstantiator"), modules: Self.modules(lamp: "generateMock: .public", place: Self.plainPlace, app: app))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsMismatchDeclaredFirst_whenFillReceivesSiblingOfCallThatHoldsOneToo() async {
		// `House` builds `shed` first, since what fills `lamp` receives it, but declares `lamp` first.
		let instantiator = Self.instantiator(of: Mismatch.otherType.declared, wrapper: "ErasedInstantiator")
		let app = Self.gear(forwarding: Mismatch.otherType.forwarded) + [
			Self.filler([instantiator, "@Received let shed: Shed"]),
			Self.type("Shed", [instantiator]),
			Self.type("House", arguments: "generateMock: true", ["@Instantiated let lamp: Lamp", "@Instantiated let shed: Shed"]),
		]
		await expectError("App", "Filler.swift", Self.message(of: .otherType, property: "gear", owner: "Filler", built: "Gear", existential: "any Cog", wrapper: "ErasedInstantiator"), modules: Self.modules(lamp: "generateMock: .public", place: Self.plainPlace, app: app))
	}

	/// `mock()` builds what `House`’s tree receives after what `House` instantiates, in the order it is first received.
	@Test(arguments: ReceivedMismatches.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsMismatchOfInstantiatedTypeThenFirstReceived_whenMockBuildsReceivedTypeThatHoldsOne(_ shape: ReceivedMismatches) async {
		let instantiator = Self.instantiator(of: Mismatch.otherType.declared, wrapper: "ErasedInstantiator")
		let app = Self.gear(forwarding: Mismatch.otherType.forwarded) + shape.types.map { name, declarations, holdsMismatch in
			Self.type(name, arguments: name == "House" ? "generateMock: true" : nil, (holdsMismatch ? [instantiator] : []) + declarations)
		}
		await expectError("App", "\(shape.owner).swift", Self.message(of: .otherType, property: "gear", owner: shape.owner, built: "Gear", existential: "any Cog", wrapper: "ErasedInstantiator"), modules: Self.modules(lamp: "generateMock: .public", place: Self.plainPlace, app: app))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsMismatchNearestToWhereMockEntersLoop_whenTwoTypesOfLoopHoldOne() async {
		await expectError("App", "Link2.swift", Self.message(of: .otherType, property: "gear", owner: "Link2", built: "Gear", existential: "any Cog", wrapper: "ErasedInstantiator"), modules: Self.modules(lamp: "generateMock: .public", place: Self.plainPlace, app: Self.appWithLoop(ofMocks: 4, holdingMismatches: [2, 4])))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsMismatchOfLoop_whenMockEntersLoopAtTypeThatHoldsNone() async {
		await expectError("App", "Link3.swift", Self.message(of: .otherType, property: "gear", owner: "Link3", built: "Gear", existential: "any Cog", wrapper: "ErasedInstantiator"), modules: Self.modules(lamp: "generateMock: .public", place: Self.plainPlace, app: Self.appWithLoop(ofMocks: 3)))
	}

	// MARK: Accepted

	/// `place` spells the type with the module it comes from.
	@Test(arguments: [(place: "Kit.Token", forwarded: "Token"), (place: "Token", forwarded: "Kit.Token"), (place: "Swift.Int", forwarded: "Int"), (place: "Int", forwarded: "Swift.Int")], ["generateMock: .public", "generateDependencyTree: true, generateMock: .public"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_forwardsValueToTypeThatFillsPlace_whenEitherSpellingNamesModuleOfForwardedType(_ spelling: (place: String, forwarded: String), lamp: String) async throws {
		let modules = Self.modules(lamp: lamp, place: #"@Instantiated(fulfilledByType: "Oil") public let oil: ErasedInstantiator<\#(spelling.place), any Oil>"#, app: [
			Self.filler(["@Forwarded let amount: \(spelling.forwarded)"]),
			Self.type("House", arguments: "generateMock: true", ["@Instantiated let lamp: Lamp"]),
		])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(output: output, modules: modules),
			// Without a builder of the test's own, and with one.
			running: """
			print((House.mock().lamp.oil.instantiate(7) as? Filler)?.amount ?? 0)
			print((House.mock(oilBuilder: { _ in Filler(amount: 8) }).lamp.oil.instantiate(7) as? Filler)?.amount ?? 0)
			""",
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		guard let printed else { return }
		#expect(printed == "7\n8\n")
	}

	// MARK: Growth

	// `executeSafeDIToolMultiModuleTest` generates `App` three times, so each count is three times what one run reads.

	/// Each mock builds the next, and only the last holds a mismatch. A mock is read as a root and beneath the one that
	/// builds it: 2N - 1 edges for N mocks.
	@Test(arguments: [(mocks: "generateMock: true", counts: [57, 117, 237]), (mocks: "generateMock: .public", counts: [57, 117, 237])])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsEachMockOnce_whenLastOfChainOfMocksHoldsMismatch(mocks: String, counts: [Int]) async throws {
		let countsRead = try await countsOfReadEdges(in: [10, 20, 40].map { Self.appWithChain(ofMocks: $0, declaredWith: mocks) })
		#expect(countsRead == counts)
	}

	/// Each mock enters the loop at another type, and only the last type of the loop holds a mismatch.
	@Test(arguments: [(mocks: "generateMock: true", counts: [117, 237, 477]), (mocks: "generateMock: .public", counts: [117, 237, 477])])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsEachTypeOfLoopAFixedNumberOfTimes_whenEachIsMockAndLastHoldsMismatch(mocks: String, counts: [Int]) async throws {
		let countsRead = try await countsOfReadEdges(in: [10, 20, 40].map { Self.appWithLoop(ofMocks: $0, declaredWith: mocks) })
		#expect(countsRead == counts)
	}

	/// M mocks beside share a chain of N types, which is read once for all of them: M + N + 2 edges.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsSharedTypesOnce_whenMocksThatShareThemStandBesideOneThatHoldsMismatch() async throws {
		let counts = try await countsOfReadEdges(in: [(4, 8), (8, 8), (4, 16), (8, 16)].map { mockCount, typeCount in
			Self.appWithMocksBeside((1...mockCount).map { "Attic\($0)" }, overChainOf: typeCount)
		})
		#expect(counts == [42, 54, 66, 78])
	}

	// MARK: Received types that hold a mismatch

	/// Trees whose `mock()` builds a type because another receives it, where two types hold a mismatch.
	enum ReceivedMismatches: CaseIterable {
		/// `House` receives `Shed` and declares that before `Lantern`, which it instantiates.
		case mockedTypeReceivesFirst
		/// As above, and `Lantern` receives `Shed` too, so it is built after it.
		case instantiatedTypeReceivesItToo
		/// `Lantern` receives `Shed` and then `Bulb`, which `Shed` receives too.
		case firstReceivedReceivesSecond
		/// `House` instantiates `Shed` before `Lantern`, and builds it as the `LazilyInstantiated` that the `Porch` it receives
		/// takes.
		case receivedTypeTakesInstantiatedOneAsLazilyInstantiated
		/// `House` receives `Shed` before `Bulb`, and builds `Shed` as the `LazilyInstantiated` that `Porch` takes.
		case receivedTypeTakesReceivedOneAsLazilyInstantiated
		/// `House` receives `Shed` only if available, while `Lantern` requires it and then `Bulb`, which `Shed` receives.
		case mockedTypeReceivesOnlyIfAvailable

		var types: [(name: String, declarations: [String], holdsMismatch: Bool)] {
			switch self {
			case .mockedTypeReceivesFirst:
				[("Shed", [], true), ("Lantern", [], true), ("House", ["@Received let shed: Shed", "@Instantiated let lantern: Lantern"], false)]
			case .instantiatedTypeReceivesItToo:
				[("Shed", [], true), ("Lantern", ["@Received let shed: Shed"], true), ("House", ["@Received let shed: Shed", "@Instantiated let lantern: Lantern"], false)]
			case .firstReceivedReceivesSecond:
				[("Bulb", [], true), ("Shed", ["@Received let bulb: Bulb"], true), ("Lantern", ["@Received let shed: Shed", "@Received let bulb: Bulb"], false), ("House", ["@Instantiated let lantern: Lantern"], false)]
			case .receivedTypeTakesReceivedOneAsLazilyInstantiated:
				[("Shed", [], true), ("Bulb", [], true), ("Porch", ["@Received let shed: LazilyInstantiated<Shed>"], false), ("House", ["@Received let shed: Shed", "@Received let bulb: Bulb", "@Received let porch: Porch"], false)]
			case .mockedTypeReceivesOnlyIfAvailable:
				[("Bulb", [], true), ("Shed", ["@Received let bulb: Bulb"], true), ("Lantern", ["@Received let shed: Shed", "@Received let bulb: Bulb"], false), ("House", ["@Received(onlyIfAvailable: true) let shed: Shed?", "@Instantiated let lantern: Lantern"], false)]
			case .receivedTypeTakesInstantiatedOneAsLazilyInstantiated:
				[("Shed", [], true), ("Lantern", [], true), ("Porch", ["@Received let shed: LazilyInstantiated<Shed>"], false), ("House", ["@Instantiated let shed: Shed", "@Instantiated let lantern: Lantern", "@Received let porch: Porch"], false)]
			}
		}

		/// The type whose mismatch the error names.
		var owner: String {
			switch self {
			case .mockedTypeReceivesFirst, .instantiatedTypeReceivesItToo: "Lantern"
			case .firstReceivedReceivesSecond, .receivedTypeTakesInstantiatedOneAsLazilyInstantiated, .receivedTypeTakesReceivedOneAsLazilyInstantiated, .mockedTypeReceivesOnlyIfAvailable: "Shed"
			}
		}
	}

	// MARK: Mismatches

	/// What an erased instantiator forwards against what the type it builds takes.
	enum Mismatch: CaseIterable {
		/// Without the error, the code compiles and drops the element.
		case elementNothingForwards
		/// Without the error, the code does not compile.
		case otherType
		case optionalType
		case superclass
		case otherLabels
		case noLabels
		case tupleOfOneForwardedValue
		/// Without the error, the code compiles and hands the right value on, as the error's spelling does.
		case optionalForwardedType
		case erasedForwardedType
		case superclassForwardedType
		case typealiasOfForwardedType
		case swappedLabels

		/// The first generic argument as declared.
		var declared: String {
			switch self {
			case .elementNothingForwards: "(a: Int, b: Int, c: Int)"
			case .otherType, .optionalForwardedType, .erasedForwardedType: "Int"
			case .optionalType: "Int?"
			case .superclass: "Base"
			case .otherLabels: "(x: Int, y: Int)"
			case .noLabels: "(Int, Int)"
			case .tupleOfOneForwardedValue: "(name: Int, other: Int)"
			case .superclassForwardedType: "Sub"
			case .typealiasOfForwardedType: "Count"
			case .swappedLabels: "(b: Int, a: Int)"
			}
		}

		/// What the built type forwards.
		var forwarded: [(label: String, type: String)] {
			switch self {
			case .elementNothingForwards, .otherLabels, .noLabels, .swappedLabels: [("a", "Int"), ("b", "Int")]
			case .otherType: [("name", "String")]
			case .optionalType, .tupleOfOneForwardedValue, .typealiasOfForwardedType: [("name", "Int")]
			case .optionalForwardedType: [("name", "Int?")]
			case .erasedForwardedType: [("name", "Any")]
			case .superclass: [("name", "Sub")]
			case .superclassForwardedType: [("name", "Base")]
			}
		}

		/// The first generic argument the error names.
		var expected: String {
			let forwarded = forwarded
			return forwarded.count == 1 ? forwarded[0].type : "(\(forwarded.map { "\($0.label): \($0.type)" }.joined(separator: ", ")))"
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let plainPlace = "@Instantiated public let oil: any Oil"

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectMismatchInFiller(
		_ mismatch: Mismatch,
		wrapper: String = "ErasedInstantiator",
		house: String = "generateMock: true",
		lamp: String = "generateMock: .public",
		isBeneathFiller: Bool = false,
		sourceLocation: SourceLocation = #_sourceLocation,
	) async {
		let instantiator = Self.instantiator(of: mismatch.declared, wrapper: wrapper)
		let owner = isBeneathFiller ? "Pump" : "Filler"
		let app = Self.gear(forwarding: mismatch.forwarded) + [
			Self.filler([isBeneathFiller ? "@Instantiated let pump: Pump" : instantiator]),
			Self.type("House", arguments: house, ["@Instantiated let lamp: Lamp"]),
		] + (isBeneathFiller ? [Self.type("Pump", [instantiator])] : [])
		await expectError("App", "\(owner).swift", Self.message(of: mismatch, property: "gear", owner: owner, built: "Gear", existential: "any Cog", wrapper: wrapper), modules: Self.modules(lamp: lamp, place: Self.plainPlace, app: app), sourceLocation: sourceLocation)
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectMismatchAtPlace(_ mismatch: Mismatch, wrapper: String = "ErasedInstantiator", lamp: String = "generateMock: .public", sourceLocation: SourceLocation = #_sourceLocation) async {
		let place = #"@Instantiated(fulfilledByType: "Oil") public let oil: \#(wrapper)<\#(mismatch.declared), any Oil>"#
		let app = [
			Self.filler(mismatch.forwarded.map { "@Forwarded let \($0.label): \($0.type)" }),
			Self.type("House", arguments: "generateMock: true", ["@Instantiated let lamp: Lamp"]),
		]
		await expectError("Kit", "Lamp.swift", Self.message(of: mismatch, property: "oil", owner: "Lamp", built: "Filler", existential: "any Oil", wrapper: wrapper), modules: Self.modules(lamp: lamp, place: place, app: app), sourceLocation: sourceLocation)
	}

	/// How many edges `generate` reads to find the first mismatch beneath each mock of each of `apps`, which all hold one.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func countsOfReadEdges(in apps: [[String]]) async throws -> [Int] {
		var counts = [Int]()
		for app in apps {
			let work = GenerationWorkCount(of: [.readingMockRootBuiltNodes])
			await #expect(throws: (any Error).self) {
				try await GenerationWork.$observer.withValue(work.observer) {
					_ = try await executeSafeDIToolMultiModuleTest(modules: Self.modules(lamp: "generateMock: .public", place: Self.plainPlace, app: app), integration: .moduleInfo, filesToDelete: &filesToDelete)
				}
			}
			counts.append(work.elementCount)
		}
		return counts
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectError(_ module: String, _ file: String, _ message: String, modules: [ModuleFixture], sourceLocation: SourceLocation = #_sourceLocation) async {
		// The first property stands beneath the attribute, the type and its initializer, and in `App` beneath the import too.
		let line = module == "Kit" ? 4 : 6
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"\(fixtures[module]![file]):\(line):5: error: \(message)"
		}, sourceLocation: sourceLocation) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	private static func message(of mismatch: Mismatch, property: String, owner: String, built: String, existential: String, wrapper: String) -> String {
		"The first generic argument of `\(property): \(wrapper)<\(mismatch.declared), \(existential)>` on `\(owner)` must be the @Forwarded properties of `\(built)`, which it builds. Declare it as `\(wrapper)<\(mismatch.expected), \(existential)>`."
	}

	private static func modules(lamp: String, place: String, app: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: [
				"public protocol Oil {}",
				"public typealias Count = Int",
				"public struct Token: ExpressibleByIntegerLiteral, CustomStringConvertible { public init(integerLiteral: Int) { description = \"\\(integerLiteral)\" }\n    public let description: String }",
				"open class Base { public init() {} }",
				"public final class Sub: Base { override public init() { super.init() } }",
				type("Wick", access: "package"),
				type("Lamp", arguments: lamp, initializer: "package", [place, "@Instantiated package let wick: Wick"]),
			]),
			ModuleFixture(name: "App", packageName: "Store", swiftFileContent: app.map { "import Kit\n\n\($0)" }, dependencies: ["Kit"]),
		]
	}

	/// `House`, whose call of `Lamp` is filled by a type that holds a mismatch, beside `mocks`, each over the same chain of
	/// `typeCount` types that hold none.
	private static func appWithMocksBeside(_ mocks: [String], overChainOf typeCount: Int) -> [String] {
		gear(forwarding: Mismatch.otherType.forwarded) + [
			filler([instantiator(of: Mismatch.otherType.declared, wrapper: "ErasedInstantiator")]),
			type("House", arguments: "generateMock: true", ["@Instantiated let lamp: Lamp"]),
		] + mocks.map { type($0, arguments: "generateMock: true", ["@Instantiated let step1: Step1"]) } + (1...typeCount).map { index in
			type("Step\(index)", index < typeCount ? ["@Instantiated let step\(index + 1): Step\(index + 1)"] : [])
		}
	}

	/// A chain of `mockCount` mocks, each building the next, whose last holds a mismatch.
	private static func appWithChain(ofMocks mockCount: Int, declaredWith arguments: String) -> [String] {
		gear(forwarding: Mismatch.otherType.forwarded) + (1...mockCount).map { index in
			type("Link\(index)", arguments: arguments, [index < mockCount ? "@Instantiated let link\(index + 1): Link\(index + 1)" : instantiator(of: Mismatch.otherType.declared, wrapper: "ErasedInstantiator")])
		}
	}

	/// A loop of `mockCount` mocks, each opening the next, whose last opens the first. The last holds a mismatch, or each of
	/// `holdingMismatches`.
	private static func appWithLoop(ofMocks mockCount: Int, declaredWith arguments: String = "generateMock: true", holdingMismatches: [Int]? = nil) -> [String] {
		gear(forwarding: Mismatch.otherType.forwarded) + (1...mockCount).map { index in
			let next = index % mockCount + 1
			return type("Link\(index)", arguments: arguments, ((holdingMismatches ?? [mockCount]).contains(index) ? [instantiator(of: Mismatch.otherType.declared, wrapper: "ErasedInstantiator")] : []) + ["@Instantiated let link\(next)Builder: Instantiator<Link\(next)>"])
		}
	}

	/// The type an erased instantiator of `any Cog` builds, which forwards `forwarded`.
	private static func gear(forwarding forwarded: [(label: String, type: String)]) -> [String] {
		[
			"public protocol Cog {}",
			type("Gear", arguments: "fulfillingAdditionalTypes: [Cog.self]", conformances: ", Cog", forwarded.map { "@Forwarded let \($0.label): \($0.type)" }),
		]
	}

	private static func instantiator(of forwarded: String, wrapper: String) -> String {
		#"@Instantiated(fulfilledByType: "Gear") let gear: \#(wrapper)<\#(forwarded), any Cog>"#
	}

	private static func filler(_ declarations: [String]) -> String {
		type("Filler", arguments: "fulfillingAdditionalTypes: [Oil.self]", conformances: ", Oil", declarations)
	}

	private static func type(_ name: String, arguments: String? = nil, access: String = "public", initializer: String? = nil, conformances: String = "", _ declarations: [String] = []) -> String {
		let properties = declarations.map { declaration in
			let property = declaration[declaration.range(of: " let ")!.upperBound...]
			return (label: String(property.prefix { $0 != ":" }), declaration: String(property))
		}
		return """
		@Instantiable\(arguments.map { "(\($0))" } ?? "")
		\(access) struct \(name): Instantiable\(conformances) {
		    \(initializer ?? access) init(\(properties.map(\.declaration).joined(separator: ", "))) { \(properties.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")) }
		\(declarations.map { "    \($0)" }.joined(separator: "\n"))
		}
		"""
	}
}
