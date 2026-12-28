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

/// How the mocks of a module that call another module's public mock grow with the types a call's fill builds, and how
/// often a fill that many mocks hand the same public mock is bound.
struct SafeDIToolMockCallsPublicMockGrowthTests: ~Copyable {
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

	/// `Page00`'s mock fills the place of `Shelf` with a chain of 8, 16 and 32 types: one function for each type but the
	/// last, which is built in place, one for the builder and one for the call.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesOneFunctionForEachType_whenFillOfCalledPublicMockBuildsChain() async throws {
		var functionCounts = [Int]()
		for length in [8, 16, 32] {
			let output = try await executeSafeDIToolMultiModuleTest(modules: Self.mocksOverSharedFill(mockCount: 1, chainLength: length), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			let text = try #require(output.modules["Feature"]?.generatedFiles["Feature.swift"])
			functionCounts.append(text.components(separatedBy: "\n").count { $0.contains("func __safeDI_") })
		}
		#expect(functionCounts == [9, 17, 33])
	}

	/// 1, 10 and 100 mocks of a module each hand the public mock of `Shelf` a fill of the same eight types. The call, its
	/// level and the eight types are bound once for the module, so each mock adds five steps: two
	/// bind its own type, and three put it in the order of the module’s types, two for it and one for its child.
	/// `Shelf`’s own module takes nine more, for its own public mock, however many mocks call it.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_bindsCallAndItsFillOnce_whenManyMocksCallSamePublicMock() async throws {
		var bindings = [Int]()
		for mockCount in [1, 10, 100] {
			let workTotals = GenerationWorkTotals()
			var filesMade = [URL]()
			defer { filesToDelete += filesMade }
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(modules: Self.mocksOverSharedFill(mockCount: mockCount, chainLength: 8), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
			}
			bindings.append(workTotals.recorded.filter { $0.step == .bindingTypeBodies }.map(\.elementCount).reduce(0, +))
		}
		#expect(bindings == [49, 94, 544])
	}

	/// `Home` builds the public mocks of 2, 4 and 8 modules inline, each over the same chain of eight types with a place at
	/// its end, and calls the public mock of `Shelf`. Each module adds its own type's body and its one call of the chain, and
	/// the chain is walked as often for eight modules as for two.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_walksSharedTypesOnce_whenManyModulesPublicMocksAreBuiltInline() async throws {
		var visits = [Int]()
		for moduleCount in [2, 4, 8] {
			let workTotals = GenerationWorkTotals()
			var filesMade = [URL]()
			defer { filesToDelete += filesMade }
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(modules: Self.publicMocksBuiltInline(moduleCount: moduleCount, chainLength: 8), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
			}
			visits.append(workTotals.recorded.filter { $0.step == .findingInlinePlacesOfMockTypes }.map(\.elementCount).reduce(0, +))
		}
		#expect(visits == [88, 106, 142])
	}

	/// Many types of a module each call the public mock of `Shelf`, whose place's fill reads the `Name` that `Home` declares
	/// after all its other children. The types above a call are asked once for the value and their children are listed once,
	/// not again for each call beneath them: twice the types are twice the work.
	@Test(arguments: [(callers: Callers.eachBuildsTheNext, work: [135, 245, 465]), (callers: .sideBySide, work: [128, 228, 428])])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_asksEachTypeOnceForTheValueAFillReads_whenManyTypesCallPublicMock(callers: Callers, work: [Int]) async throws {
		var steps = [Int]()
		for callerCount in [10, 20, 40] {
			try await steps.append(elementCount(of: .readingFillTrees, generating: Self.callers(callers, count: callerCount)))
		}
		#expect(steps == work)
	}

	/// `Shelf` and `Box` have public mocks of a module whose last of 4, 8 and 16 types holds as many places of protocols of
	/// their own. The types above the places are walked once for each protocol, so twice the types and twice the protocols
	/// together are about four times the work.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_walksTypesAbovePlacesOnceForEachProtocol_whenPublicMockIsBuiltInline() async throws {
		var visits = [Int]()
		for count in [4, 8, 16] {
			try await visits.append(elementCount(of: .findingInlinePlacesOfMockTypes, generating: Self.publicMockOverPlaces(protocolCount: count, chainLength: count)))
		}
		#expect(visits == [114, 282, 810])
	}

	/// `Room` and `Hall` build each other, once through a `Sendable` builder, and beneath `Room` stand 8, 16 and 32 types, the
	/// last of which calls the public mock of `Shelf`. Each of them is reached once from the loop, however many rounds lead there.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_reachesEachTypeBeneathLoopOnce_whenLoopHasSendableWay() async throws {
		var visits = [Int]()
		for length in [8, 16, 32] {
			try await visits.append(elementCount(of: .findingInlinePlacesOfMockTypes, generating: Self.chainBeneathLoopWithSendableWay(length: length)))
		}
		#expect(visits == [130, 210, 370])
	}

	/// One type fills 4, 8 and 16 places of the public mock of `Shelf`, which builds each plainly and in a `@Sendable` function,
	/// and builds as many types itself. Its calls are read once, however many places it fills: twice the places and twice the
	/// calls together are about twice the work.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsCallsOfFillOnce_whenItFillsManyPlacesBuiltPlainlyAndSendably() async throws {
		var visits = [Int]()
		for count in [4, 8, 16] {
			try await visits.append(elementCount(of: .findingInlinePlacesOfMockTypes, generating: Self.oneFillOfPlacesBuiltBothWays(placeCount: count, callCount: count)))
		}
		#expect(visits == [123, 235, 459])
	}

	/// Each of 4, 8 and 16 roots with a mock builds a `Log` and calls a public mock that it forwards one, whose fill is the
	/// first of eight types that each build the next. Which roots build the call before their `Log` is found with each edge
	/// and each fill once, so each root adds the same twenty. A finished app needs no such search.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsEachEdgeOnceForWhatFillsReadOfForwardedValues_whenManyRootsCallPublicMock() async throws {
		var steps = [Int]()
		for rootCount in [4, 8, 16] {
			try await steps.append(elementCount(of: .findingFillsThatReadForwardedValues, generating: Self.rootsForwardingToPublicMock(rootCount: rootCount, chainLength: 8)))
		}
		#expect(steps == [198, 278, 438])
	}

	// MARK: Shapes

	/// How the types that each call a public mock stand to one another.
	enum Callers {
		case eachBuildsTheNext
		case sideBySide
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The elements that generating `modules` records for `step`.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func elementCount(of step: GenerationWork.Step, generating modules: [ModuleFixture]) async throws -> Int {
		let workTotals = GenerationWorkTotals()
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		try await GenerationWork.$observer.withValue(workTotals.observer) {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
		}
		return workTotals.recorded.filter { $0.step == step }.map(\.elementCount).reduce(0, +)
	}

	/// `count` types of `Feature` that each build `Kit`’s `Shelf`, beneath the mock of `Home`.
	private static func callers(_ callers: Callers, count: Int) -> [ModuleFixture] {
		let names = (0..<count).map { "Page\(padded($0))" }
		return [
			ModuleFixture(
				name: "Kit",
				packageName: "Shop",
				swiftFileContent: ["""
				public protocol Labeled {}

				@Instantiable
				public struct Name: Instantiable, Sendable {
				    public init() {}
				}

				@Instantiable
				public final class Frame: Instantiable {
				    public init(label: any Labeled) { self.label = label }
				    @Instantiated let label: any Labeled
				}

				@Instantiable(generateMock: .public)
				public final class Shelf: Instantiable {
				    init(name: Name, frameBuilder: SendableInstantiator<Frame>) { self.name = name; self.frameBuilder = frameBuilder }
				    @Received let name: Name
				    @Instantiated let frameBuilder: SendableInstantiator<Frame>
				}
				"""],
			),
			ModuleFixture(
				name: "Feature",
				packageName: "Shop",
				swiftFileContent: ["""
				import Kit

				@Instantiable(fulfillingAdditionalTypes: [Labeled.self])
				public final class Tag: Instantiable, Labeled {
				    public init(name: Name?) { self.name = name }
				    @Received(onlyIfAvailable: true) let name: Name?
				}
				"""] + names.enumerated().map { index, name in
					let isLast = index + 1 == count
					return switch callers {
					case .eachBuildsTheNext where !isLast:
						type(name, building: [("shelf", "Shelf"), ("next", names[index + 1])], importing: ["Kit"])
					case .eachBuildsTheNext, .sideBySide:
						type(name, building: [("shelf", "Shelf")], importing: ["Kit"])
					}
				} + [type("Home", building: (callers == .sideBySide ? names : [names[0]]).map { ($0.lowercased(), $0) } + [("name", "Name")], importing: ["Kit"], mock: "generateMock: true")],
				dependencies: ["Kit"],
			),
		]
	}

	/// `Kit` declares a chain of `chainLength` types whose last has a place of each of `protocolCount` protocols, and two
	/// public mocks: `Shelf` builds the chain, and `Box`, which `Feature` can only call, the places. `Feature` fills them.
	private static func publicMockOverPlaces(protocolCount: Int, chainLength: Int) -> [ModuleFixture] {
		let places = (0..<protocolCount).map { (label: "place\(padded($0))", type: "any Place\(padded($0))") }
		return [
			ModuleFixture(
				name: "Kit",
				packageName: "Shop",
				swiftFileContent: places.map { "public protocol \($0.type.dropFirst(4)) {}" }
					+ (0..<chainLength).map { number in
						type("Link\(padded(number))", building: number + 1 == chainLength ? places : [("next", "Link\(padded(number + 1))")])
					}
					+ [
						type("Shelf", building: [("link", "Link00")], mock: "generateMock: .public"),
						type("Box", building: places, mock: "generateMock: .public", initializerAccess: ""),
					],
			),
			ModuleFixture(
				name: "Feature",
				packageName: "Shop",
				swiftFileContent: places.map { place in
					"""
					import Kit

					@Instantiable(fulfillingAdditionalTypes: [\(place.type.dropFirst(4)).self])
					public final class Real\(place.type.dropFirst(4)): Instantiable, \(place.type.dropFirst(4)) {
					    public init() {}
					}
					"""
				} + [type("Home", building: [("shelf", "Shelf"), ("box", "Box")], importing: ["Kit"], mock: "generateMock: true")],
				dependencies: ["Kit"],
			),
		]
	}

	private static func type(_ name: String, building children: [(label: String, type: String)], importing modules: [String] = [], mock: String = "", initializerAccess: String = "public ") -> String {
		"""
		\(modules.map { "import \($0)\n\n" }.joined())@Instantiable\(mock.isEmpty ? "" : "(\(mock))")
		public final class \(name): Instantiable {
		    \(initializerAccess)init(\(children.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) { \(children.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")) }
		    \(children.map { "@Instantiated let \($0.label): \($0.type)" }.joined(separator: "\n    "))
		}
		"""
	}

	/// `rootCount` roots of `Feature` with mocks, each of which builds a `Log` and, through a builder, `Homes`’ `House`, which
	/// is forwarded one. `Feature` fills the place of the house’s `Lamp` with a type that reads the `Log` and builds the first
	/// of `chainLength` types that each build the next.
	private static func rootsForwardingToPublicMock(rootCount: Int, chainLength: Int) -> [ModuleFixture] {
		[
			ModuleFixture(
				name: "Kit",
				packageName: "Shop",
				swiftFileContent: ["""
				public protocol Shading {}

				@Instantiable
				public final class Log: Instantiable {
				    public init() {}
				}

				@Instantiable(generateDependencyTree: true, generateMock: .public)
				public final class Lamp: Instantiable {
				    init(shade: any Shading) { self.shade = shade }
				    @Instantiated let shade: any Shading
				}
				"""],
			),
			ModuleFixture(
				name: "Homes",
				packageName: "Shop",
				swiftFileContent: ["""
				import Kit

				@Instantiable(generateDependencyTree: true, generateMock: .public)
				public final class House: Instantiable {
				    init(log: Log, lamp: Lamp) { self.log = log; self.lamp = lamp }
				    @Forwarded let log: Log
				    @Instantiated let lamp: Lamp
				}
				"""],
				dependencies: ["Kit"],
			),
			ModuleFixture(
				name: "Feature",
				packageName: "Shop",
				swiftFileContent: (0..<rootCount).map { number in
					"""
					import Homes
					import Kit

					@Instantiable(isRoot: true, generateMock: true)
					public final class Root\(padded(number)): Instantiable {
					    public init(houseBuilder: Instantiator<House>, log: Log) { self.houseBuilder = houseBuilder; self.log = log }
					    @Instantiated let houseBuilder: Instantiator<House>
					    @Instantiated let log: Log
					}
					"""
				} + ["""
				import Kit

				@Instantiable(fulfillingAdditionalTypes: [Shading.self])
				public final class Shade: Instantiable, Shading {
				    public init(log: Log, next: Tag\(padded(0))) { self.log = log; self.next = next }
				    @Received let log: Log
				    @Instantiated let next: Tag\(padded(0))
				}
				"""] + (0..<chainLength).map { number in
					let isLast = number + 1 == chainLength
					return type("Tag\(padded(number))", building: isLast ? [] : [(label: "next", type: "Tag\(padded(number + 1))")])
				},
				dependencies: ["Kit", "Homes"],
			),
		]
	}

	/// `Home` builds a loop of `Room` and `Hall`, beneath whose `Room` stand `length` types that each build the next, the last
	/// one `Kit`’s `Shelf`.
	private static func chainBeneathLoopWithSendableWay(length: Int) -> [ModuleFixture] {
		let shared = mocksOverSharedFill(mockCount: 0, chainLength: 1)
		var files = shared[1].swiftFileContent
		files.append(type("Home", building: [("room", "Room")], mock: "generateMock: true"))
		files.append(type("Room", building: [("hallBuilder", "SendableInstantiator<Hall>"), ("link", "Link00")]))
		files.append(type("Hall", building: [("roomBuilder", "Instantiator<Room>")]))
		for number in 0..<length {
			files.append(type("Link\(padded(number))", building: number + 1 == length ? [("shelf", "Shelf")] : [("next", "Link\(padded(number + 1))")], importing: ["Kit"]))
		}
		return [
			shared[0],
			ModuleFixture(
				name: "Feature",
				packageName: "Shop",
				swiftFileContent: files,
				dependencies: ["Kit"],
			),
		]
	}

	/// `Kit`’s `Shelf` has a public mock, and builds a `Board` as a value and one through a `Sendable` builder. The `Board` has
	/// `placeCount` places, each of a protocol of its own, and `Feature`’s `Filler` fills them all and builds `callCount` types.
	private static func oneFillOfPlacesBuiltBothWays(placeCount: Int, callCount: Int) -> [ModuleFixture] {
		let protocols = (0..<placeCount).map { "Place\(padded($0))" }
		let parts = (0..<callCount).map { "Part\(padded($0))" }
		var kit = protocols.map { "public protocol \($0) {}" }
		kit.append(type("Board", building: protocols.map { ($0.lowercased(), "any \($0)") }, initializerAccess: ""))
		kit.append(type("Shelf", building: [("board", "Board"), ("spareBoardBuilder", "SendableInstantiator<Board>")], mock: "generateMock: .public", initializerAccess: ""))
		var feature = parts.map { type($0, building: []) }
		feature.append("""
		import Kit

		@Instantiable(fulfillingAdditionalTypes: [\(protocols.map { "\($0).self" }.joined(separator: ", "))])
		public final class Filler: Instantiable, \(protocols.joined(separator: ", ")) {
		    public init(\(parts.map { "\($0.lowercased()): \($0)" }.joined(separator: ", "))) { \(parts.map { "self.\($0.lowercased()) = \($0.lowercased())" }.joined(separator: "; ")) }
		    \(parts.map { "@Instantiated let \($0.lowercased()): \($0)" }.joined(separator: "\n    "))
		}
		""")
		feature.append(type("Home", building: [("shelf", "Shelf")], importing: ["Kit"], mock: "generateMock: true"))
		return [
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: kit),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature, dependencies: ["Kit"]),
		]
	}

	/// `mockCount` mocks of `Feature`, each of a type that builds `Kit`'s `Shelf`, whose place `Feature` fills with the first
	/// of `chainLength` types that each build the next.
	private static func mocksOverSharedFill(mockCount: Int, chainLength: Int) -> [ModuleFixture] {
		[
			ModuleFixture(
				name: "Kit",
				packageName: "Shop",
				swiftFileContent: ["""
				public protocol Labeled {}

				@Instantiable(generateMock: .public)
				public final class Shelf: Instantiable {
				    init(label: any Labeled, width: Int = 1) { self.label = label; self.width = width }
				    @Instantiated let label: any Labeled
				    let width: Int
				}
				"""],
			),
			ModuleFixture(
				name: "Feature",
				packageName: "Shop",
				swiftFileContent: (0..<mockCount).map { number in
					"""
					import Kit

					@Instantiable(generateMock: true)
					public final class Page\(padded(number)): Instantiable {
					    public init(shelf: Shelf) { self.shelf = shelf }
					    @Instantiated let shelf: Shelf
					}
					"""
				} + (0..<chainLength).map { number in
					let isLast = number + 1 == chainLength
					return """
					import Kit

					@Instantiable\(number == 0 ? "(fulfillingAdditionalTypes: [Labeled.self])" : "")
					public final class Tag\(padded(number)): Instantiable\(number == 0 ? ", Labeled" : "") {
					    public init(\(isLast ? "" : "next: Tag\(padded(number + 1)), ")name: String = "tag") { \(isLast ? "" : "self.next = next; ")self.name = name }
					    \(isLast ? "" : "@Instantiated let next: Tag\(padded(number + 1))")
					    let name: String
					}
					"""
				},
				dependencies: ["Kit"],
			),
		]
	}

	/// `Core` declares `Shelf`, whose public mock `Feature` can only call, and a chain of `chainLength` types whose last has
	/// a place. Each of `moduleCount` modules declares a type with a public mock that builds the chain, and `Feature` a mock
	/// that builds them all and fills the places.
	private static func publicMocksBuiltInline(moduleCount: Int, chainLength: Int) -> [ModuleFixture] {
		let kits = (0..<moduleCount).map { "Kit\(padded($0))" }
		return [
			ModuleFixture(
				name: "Core",
				packageName: "Shop",
				swiftFileContent: ["""
				public protocol Labeled {}

				@Instantiable(generateMock: .public)
				public final class Shelf: Instantiable {
				    init(label: any Labeled) { self.label = label }
				    @Instantiated let label: any Labeled
				}
				"""] + (0..<chainLength).map { number in
					let next = number + 1 == chainLength ? "label: any Labeled" : "next: Link\(padded(number + 1))"
					let label = next.prefix { $0 != ":" }
					return """
					@Instantiable
					public final class Link\(padded(number)): Instantiable {
					    public init(\(next)) { self.\(label) = \(label) }
					    @Instantiated let \(next)
					}
					"""
				},
			),
		] + kits.map { kit in
			ModuleFixture(
				name: kit,
				packageName: "Shop",
				swiftFileContent: ["""
				import Core

				@Instantiable(generateMock: .public)
				public final class \(kit)Crate: Instantiable {
				    public init(link: Link00) { self.link = link }
				    @Instantiated let link: Link00
				}
				"""],
				dependencies: ["Core"],
			)
		} + [
			ModuleFixture(
				name: "Feature",
				packageName: "Shop",
				swiftFileContent: ["""
				import Core
				\(kits.map { "import \($0)" }.joined(separator: "\n"))

				@Instantiable(fulfillingAdditionalTypes: [Labeled.self])
				public final class Tag: Instantiable, Labeled {
				    public init() {}
				}

				@Instantiable(generateMock: true)
				public final class Home: Instantiable {
				    public init(shelf: Shelf, \(kits.map { "\($0.lowercased()): \($0)Crate" }.joined(separator: ", "))) {
				        self.shelf = shelf
				        \(kits.map { "self.\($0.lowercased()) = \($0.lowercased())" }.joined(separator: "\n        "))
				    }
				    @Instantiated let shelf: Shelf
				    \(kits.map { "@Instantiated let \($0.lowercased()): \($0)Crate" }.joined(separator: "\n    "))
				}
				"""],
				dependencies: ["Core"] + kits,
			),
		]
	}

	private static func padded(_ number: Int) -> String {
		number < 10 ? "0\(number)" : "\(number)"
	}
}
