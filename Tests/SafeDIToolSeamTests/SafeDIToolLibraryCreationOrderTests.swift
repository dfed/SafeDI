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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// The order in which a library type creates its properties. What leads to a place that the app fills is created after what
/// doesn’t, as the manual says under “Trees a seam builds differently”, in whichever order the properties are declared.
struct SafeDIToolLibraryCreationOrderTests: ~Copyable {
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

	/// `Room` leads to the place `shade` through its `door` too. The loop is entered at `Door` lazily and by value under one
	/// label, and once more under another. The type that fills `shade` may read `door`, so `door` comes before `shade`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_createsWayBackToPlaceBetweenValueWithoutOneAndPlace_whenLoopIsEnteredLazilyAndByValue(reversed: Bool) async throws {
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				Self.creations,
				"public protocol Shading: Sendable {}",
				Self.type("Lamp", reversed: reversed),
				Self.type("Door", "roomBuilder: SendableInstantiator<Room>", reversed: reversed),
				Self.type("Room", "closetBuilder: SendableInstantiator<Closet>", "door: Door", "lamp: Lamp", "shade: any Shading", reversed: reversed),
				Self.type("Closet", "door: Door", reversed: reversed),
				Self.type("Hall", "door: SendableLazilyInstantiated<Door>", reversed: reversed),
				Self.type("House", "hall: Hall", "sideDoor: LazilyInstantiated<Door>", arguments: "generateDependencyTree: true", reversed: reversed),
			]),
			Self.app(building: "house: House"),
		]

		try await expectCreations(
			"Door, Lamp, Door, Shade, Room",
			byLastOf: "let root = Root()", "_ = root.house.sideDoor.instance.roomBuilder.instantiate()",
			modules: modules,
		)
	}

	/// `Page` leads to its place `shade` through `screen` too, but only through another library’s place, which `Page` fills.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_createsSiblingBeforePlace_whenSiblingLeadsBackThroughPlaceOfAnotherLibrary(reversed: Bool) async throws {
		let shelf = seamFixtureType(named: "Shelf", isSeam: true, isFinalClass: true, declarations: [Self.contentBuilder])

		try await expectCreations("Screen, Shade, Page", byLastOf: "let root = Root()", "_ = root.shelf.contentBuilder.instantiate()", modules: Self.modulesOfPage(builtBy: shelf, reversed: reversed))
	}

	/// `Page` leads back as above, and the library makes a `Page` under a label of its own and enters the loop nowhere else.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_createsPlaceAndSiblingAsDeclared_whenLibraryEntersLoopThroughFillOnlyAtTypeOfPlace(reversed: Bool) async throws {
		let shelf = Self.type("Shelf", "pageBuilder: Instantiator<Page>", arguments: "generateDependencyTree: true", reversed: false)

		try await expectCreations(
			reversed ? "Screen, Shade, Page" : "Shade, Screen, Page",
			byLastOf: "let root = Root()", "_ = root.shelf.pageBuilder.instantiate()",
			modules: Self.modulesOfPage(builtBy: shelf, reversed: reversed),
		)
	}

	/// The library also makes the `Screen`, so that every way from there to the place `shade` goes through a `Page`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_createsSiblingBeforePlace_whenLibraryAlsoEntersLoopThroughFillAtSibling(reversed: Bool) async throws {
		let shelf = Self.type("Shelf", "pageBuilder: Instantiator<Page>", "screenBuilder: Instantiator<Screen>", arguments: "generateDependencyTree: true", reversed: false)

		try await expectCreations(
			"Screen, Shade, Page",
			byLastOf: "let root = Root()", "_ = root.shelf.pageBuilder.instantiate()",
			modules: Self.modulesOfPage(builtBy: shelf, reversed: reversed),
		)
	}

	/// A place that a property leads to only through a call of another library type doesn’t move the property.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_createsPropertiesAsDeclared_whenOneLeadsToPlaceOnlyThroughCallOfAnotherLibraryType(reversed: Bool) async throws {
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				Self.creations,
				"public protocol Shading: Sendable {}",
				Self.type("Lamp", reversed: reversed),
				Self.type("Shelf", "shade: any Shading", arguments: "generateDependencyTree: true", reversed: reversed),
				Self.type("Panel", "shelf: Shelf", reversed: reversed),
				Self.type("Desk", "panel: Panel", "lamp: Lamp", arguments: "generateDependencyTree: true", reversed: reversed),
			]),
			Self.app(building: "desk: Desk"),
		]

		try await expectCreations(
			reversed ? "Lamp, Shade, Shelf, Panel, Desk" : "Shade, Shelf, Panel, Lamp, Desk",
			byLastOf: "_ = Root()",
			modules: modules,
		)
	}

	/// `Wall` leads to the place `shade` through its `frame`, a call of another library type whose place `Photo` fills.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_createsCallAfterValueWithoutPlace_whenTypeThatFillsTheCallHoldsPlace(reversed: Bool) async throws {
		let modules = [
			ModuleFixture(name: "Base", packageName: "Shop", swiftFileContent: [
				Self.creations,
				"public protocol Item {}\npublic protocol Picturing {}",
				Self.type("Stand", "item: any Item", arguments: "generateDependencyTree: true", reversed: false),
				Self.type("Frame", "picture: any Picturing", arguments: "generateDependencyTree: true", reversed: false),
				Self.type("Rack", "stand: Stand", "frame: Frame", arguments: "generateDependencyTree: true", reversed: false),
			]),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Shading: Sendable {}",
				Self.type("Chain", "nextBuilder: Instantiator<Chain>", reversed: false),
				Self.type("Wall", "frame: Frame", "chain: Chain", conformances: ", Item", arguments: "fulfillingAdditionalTypes: [Item.self]", reversed: reversed),
				Self.type("Photo", "shade: any Shading", conformances: ", Picturing", arguments: "fulfillingAdditionalTypes: [Picturing.self]", reversed: false),
				Self.type("House", "rack: Rack", arguments: "generateDependencyTree: true", reversed: false),
			].map { "import Base\n\n\($0)" }, dependencies: ["Base"]),
			Self.app(building: "house: House", dependencies: ["Base", "Feature"]),
		]

		try await expectCreations(
			"Chain, Shade, Photo, Frame, Wall, Stand, Shade, Photo, Frame, Rack, House",
			byLastOf: "_ = Root()",
			modules: modules,
		)
	}

	/// A lazy `den` holds a place under a plain builder and, in a loop, a `Sendable` one, so `House` asks the app for a level of each.
	/// SafeDI 2.4.6 asked for the plain one first, whichever property stands first.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_asksForPlainLevelBeforeSendableOne_whenLazyValueReadsTwiceUsedValue(reversed: Bool) async throws {
		let properties = ["@Instantiated public let den: LazilyInstantiated<Den>", "@Instantiated public let pane: Pane"]
		let parameters = ["den: LazilyInstantiated<Den>", "pane: Pane"]
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					Self.creations,
					"public final class Engine: Sendable {}",
					Self.type("Hall", "engine: Engine", "paneBuilder: SendableInstantiator<Pane>", reversed: false),
					Self.type("Pane", "hallBuilder: SendableInstantiator<Hall>", reversed: false),
					Self.type("Den", "mid: Mid", reversed: false),
					"""
					@Instantiable
					public final class Mid: Instantiable, Sendable {
					    public init(pane: Pane, engine: Engine, hallBuilder: SendableInstantiator<Hall>) {
					        self.pane = pane
					        self.engine = engine
					        self.hallBuilder = hallBuilder
					    }
					    @Received public let pane: Pane
					    @Instantiated public let engine: Engine
					    @Instantiated public let hallBuilder: SendableInstantiator<Hall>
					}
					""",
					"""
					@Instantiable(generateDependencyTree: true)
					public final class House: Instantiable {
					    public init(\((reversed ? parameters.reversed() : parameters).joined(separator: ", "))) {
					        self.den = den
					        self.pane = pane
					    }
					    \((reversed ? properties.reversed() : properties).joined(separator: "\n    "))
					}
					""",
				]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)

		let code = output.modules["Feature"]?.generatedFiles.values.joined(separator: "\n") ?? ""
		#expect(code.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.contains("Builder.den") } == [
			"let __safeDI_engineBuilder_den = __safeDI_engineBuilder.den(pane)",
			"let __safeDI_engineSendableBuilder_den_Sendable = __safeDI_engineSendableBuilder.den_Sendable",
		])
	}

	/// `Root` forwards the `House` that it makes a `Log`, which the `Shade` that fills the place of the `Desk` beneath it reads. That
	/// `Log` is never `Root`’s own, which so waits for its turn after the `Mate`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_createsPropertiesAsDeclared_whenFillReadsValueItsCallIsForwarded(readsOnlyIfAvailable: Bool) async throws {
		let (receives, log) = readsOnlyIfAvailable ? ("@Received(onlyIfAvailable: true)", "Log?") : ("@Received", "Log")
		try await expectCreations(
			"Mate, Log",
			byLastOf: "_ = Root()",
			modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					Self.creations,
					"public protocol Shading {}",
					Self.type("Log", reversed: false),
					"""
					@Instantiable(generateDependencyTree: true)
					public final class Desk: Instantiable {
					    init(shade: any Shading) { self.shade = shade }
					    @Instantiated public let shade: any Shading
					}
					""",
					"""
					@Instantiable(generateDependencyTree: true)
					public final class House: Instantiable {
					    init(log: Log, desk: Desk) {
					        self.log = log
					        self.desk = desk
					    }
					    @Forwarded public let log: Log
					    @Instantiated public let desk: Desk
					}
					""",
				]),
				ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
					"""
					@Instantiable(fulfillingAdditionalTypes: [(any Shading).self])
					public final class Shade: Instantiable, Shading {
					    public init(log: \(log)) { self.log = log }
					    \(receives) public let log: \(log)
					}
					""",
					Self.type("Mate", reversed: false),
					seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: [
						"@Instantiated public let houseBuilder: Instantiator<House>",
						"@Instantiated public let mate: Mate",
						"@Instantiated public let log: Log",
					]),
				].map { "import Feature\n\n\($0)" }, dependencies: ["Feature"]),
			],
		)
	}

	/// The manual shows a `Page` that declares `badge` before `screen`, and says that some library types create the one first
	/// and some the other.
	@Test(arguments: [(EntryOfManualsCycle.page, "Badge, Screen"), (.pageUnderLabelOfCycle, "Screen, Badge"), (.screen, "Screen, Badge")])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_createsPropertiesOfManualsPageByEntry_whenPageDeclaresPlaceFirst(entry: EntryOfManualsCycle, names: String) async throws {
		try await expectCreations(names, byLastOf: "let root = Root()", "root.shop.open()", modules: Self.modulesOfManualsPage(enteredAt: entry, declaresScreenFirst: false, screenReceivesBadge: false))
	}

	/// The manual says: “To build `screen` first, declare it before `badge`.”
	@Test(arguments: EntryOfManualsCycle.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_createsScreenOfManualsPageFirst_whenPageDeclaresItBeforePlace(entry: EntryOfManualsCycle) async throws {
		try await expectCreations("Screen, Badge", byLastOf: "let root = Root()", "root.shop.open()", modules: Self.modulesOfManualsPage(enteredAt: entry, declaresScreenFirst: true, screenReceivesBadge: false))
	}

	/// The manual says: “To build `badge` first, have `Screen` receive it, even only if available”, in either order.
	@Test(arguments: EntryOfManualsCycle.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_createsPlaceOfManualsPageFirst_whenScreenReceivesIt(entry: EntryOfManualsCycle, declaresScreenFirst: Bool) async throws {
		try await expectCreations("Badge, Screen", byLastOf: "let root = Root()", "root.shop.open()", modules: Self.modulesOfManualsPage(enteredAt: entry, declaresScreenFirst: declaresScreenFirst, screenReceivesBadge: true))
	}

	// MARK: Fixtures

	/// The types of the cycle that the library type makes: a `Page`, a `Page` through a builder that has the label of the
	/// cycle’s own, a `Screen`, or a `Screen` and a `Page`.
	enum EntryOfManualsCycle: CaseIterable {
		case page
		case pageUnderLabelOfCycle
		case screen
		case pageAndScreen
	}

	/// The `Page` that the manual shows under “Trees a seam builds differently”, with a `Screen` that opens it again, a
	/// library type `Shop` that enters the cycle at `entry` and opens a page, and an app that fulfills `badge`.
	private static func modulesOfManualsPage(enteredAt entry: EntryOfManualsCycle, declaresScreenFirst: Bool, screenReceivesBadge: Bool) throws -> [ModuleFixture] {
		var page = try #require(ManualCodeBlocks.swiftCodeBlocks(ofSectionTitled: "#### Trees a seam builds differently", in: ManualCodeBlocks.manual()).first).components(separatedBy: "\n")
		if declaresScreenFirst {
			let badge = try #require(page.firstIndex { $0.contains("@Instantiated let badge") })
			let screen = try #require(page.firstIndex { $0.contains("@Instantiated let screen") })
			page.swapAt(badge, screen)
		}
		let (builders, open) = switch entry {
		case .page: (["pages: Instantiator<Page>"], "_ = pages.instantiate()")
		case .pageUnderLabelOfCycle: (["pageBuilder: Instantiator<Page>"], "_ = pageBuilder.instantiate()")
		case .screen: (["screenBuilder: Instantiator<Screen>"], "let screen = screenBuilder.instantiate()\n        Creations.names = []\n        _ = screen.pageBuilder.instantiate()")
		case .pageAndScreen: (["screenBuilder: Instantiator<Screen>", "pages: Instantiator<Page>"], "_ = pages.instantiate()")
		}
		let receivedBadge = screenReceivesBadge ? "\n    @Received(onlyIfAvailable: true) let badge: (any Badge)?" : ""
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				creations,
				"public protocol Badge {}",
				page.joined(separator: "\n"),
				"""
				@Instantiable
				final class Screen: Instantiable {
				    init(pageBuilder: Instantiator<Page>\(screenReceivesBadge ? ", badge: (any Badge)?" : "")) {
				        self.pageBuilder = pageBuilder\(screenReceivesBadge ? "\n        self.badge = badge" : "")
				        Creations.record("Screen")
				    }

				    @Instantiated let pageBuilder: Instantiator<Page>\(receivedBadge)
				}
				""",
				"""
				@Instantiable(generateDependencyTree: true)
				public final class Shop: Instantiable {
				    init(\(builders.joined(separator: ", "))) {
				\(builders.map { "        self.\($0.prefix { $0 != ":" }) = \($0.prefix { $0 != ":" })" }.joined(separator: "\n"))
				    }

				    public func open() {
				        \(open)
				    }

				\(builders.map { "    @Instantiated let \($0)" }.joined(separator: "\n"))
				}
				""",
			]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				"""
				@Instantiable(fulfillingAdditionalTypes: [Badge.self])
				public final class RealBadge: Instantiable, Badge {
				    public init() {
				        Creations.record("Badge")
				    }
				}
				""",
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let shop: Shop"]),
			].map { "import Feature\n\n\($0)" }, dependencies: ["Feature"]),
		]
	}

	/// Records what the types of the library and the app create.
	private static let creations = """
	public enum Creations {
	    nonisolated(unsafe) public static var names = [String]()

	    public static func record(_ name: String) {
	        names.append(name)
	    }
	}
	"""

	/// A type that records its creation. Each property is its label and its type.
	private static func type(_ name: String, _ properties: String..., conformances: String = "", arguments: String = "", reversed: Bool) -> String {
		let properties = reversed ? properties.reversed() : properties
		let labels = properties.map { String($0.prefix { $0 != ":" }) }
		return """
		@Instantiable\(arguments.isEmpty ? "" : "(\(arguments))")
		public final class \(name): Instantiable, @unchecked Sendable\(conformances) {
		    public init(\(properties.joined(separator: ", "))) {
		\((labels.map { "        self.\($0) = \($0)" } + ["        Creations.record(\"\(name)\")"]).joined(separator: "\n"))
		    }

		\(properties.map { "    @Instantiated public let \($0)" }.joined(separator: "\n"))
		}
		"""
	}

	private static let contentBuilder = #"@Instantiated(fulfilledByType: "Page") public let contentBuilder: ErasedInstantiator<(), any Content>"#

	/// `Page` and its place `shade`, a `Screen` of another library whose place `Page` fills, `shelf`, and an app.
	private static func modulesOfPage(builtBy shelf: String, reversed: Bool) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Base", packageName: "Shop", swiftFileContent: [
				creations,
				"public protocol Content {}\npublic protocol Shading: Sendable {}",
				"""
				@Instantiable(generateDependencyTree: true)
				public final class Screen: Instantiable, @unchecked Sendable {
				    public init(contentBuilder: ErasedInstantiator<(), any Content>) {
				        self.contentBuilder = contentBuilder
				        Creations.record("Screen")
				    }

				    \(contentBuilder)
				}
				""",
			]),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				type("Page", "shade: any Shading", "screen: Screen", conformances: ", Content", arguments: "fulfillingAdditionalTypes: [Content.self]", reversed: reversed),
				shelf,
			].map { "import Base\n\n\($0)" }, dependencies: ["Base"]),
			app(building: "shelf: Shelf", dependencies: ["Base", "Feature"]),
		]
	}

	/// An app whose root builds `property` and which fills the place of an `any Shading`.
	private static func app(building property: String, dependencies: [String] = ["Feature"]) -> ModuleFixture {
		ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
			type("Shade", conformances: ", Shading", arguments: "fulfillingAdditionalTypes: [Shading.self]", reversed: false),
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let \(property)"]),
		].map { file in dependencies.map { "import \($0)\n" }.joined() + "\n\(file)" }, dependencies: dependencies)
	}

	/// Expects that the last of `statements` creates `names` in their order.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectCreations(_ names: String, byLastOf statements: String..., modules: [ModuleFixture]) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(of: DifferentialValuePath(output: output, modules: modules), running: """
		func walk() {
		    \((statements.dropLast() + ["Creations.names = []"] + statements.suffix(1)).joined(separator: "\n    "))
		    print(Creations.names.joined(separator: ", "))
		}
		walk()
		""", filesToDelete: &filesToDelete)

		if let printed {
			#expect(printed == "\(names)\n")
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
