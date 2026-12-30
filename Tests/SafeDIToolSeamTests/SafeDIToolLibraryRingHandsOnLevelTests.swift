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

/// Two library types that open each other: `Hall` has a place for a `Window` and opens a `Porch`, which opens a `Hall` again, each
/// through a builder that another module fills. The `Window` opens a `Hall` too. A `Hall` that a `Porch` opens is handed on the
/// level that the `Window`’s, or the first one, opened, and opens the next `Window` from it with the lamp of its own round. SafeDI
/// took that level for one of an earlier round and refused an app whose `Pane` reads the lamp in the `Window`.
struct SafeDIToolLibraryRingHandsOnLevelTests: ~Copyable {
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

	@Test(arguments: [LampMaker.hall, .porch], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRoundTheLampOneModuleDoes_whenLibrariesOfRingHandOnTheLevelTheWindowOpens(lampMaker: LampMaker, reversed: Bool) async throws {
		let app = Self.app(lampMaker: lampMaker, porchCount: 1, hallIsLibrary: true)
		var files = [URL]()
		defer { filesToDelete += files }
		// The windows of the first hall, of one that a porch opens, of one that a window opens, and of one that a porch opens beneath
		// that window.
		let sameLamps = switch lampMaker {
		case .hall: "[lamps[0] === first.lamp, lamps[1] === second.lamp, lamps[2] === third.lamp, lamps[3] === fourth.lamp, lamps[4] === fifth.lamp]"
		case .porch: "[lamps[0] == nil, lamps[1] === firstPorch.lamp, lamps[2] == nil, lamps[3] === thirdPorch.lamp, lamps[4] === fourthPorch.lamp]"
		}
		let probe = """
		{ () -> [Bool] in
			func hall(of porch: any Entering0) -> Hall { (porch as! Porch0).hallBuilder.instantiate() as! Hall }
			func window(of hall: Hall) -> Window { hall.window as! Window }
			func lamp(in window: Window) -> Lamp? { (window.pane as! Pane).lamp }
			let first = Root().street.house.hallBuilder.instantiate() as! Hall
			let firstPorch = first.porch0Builder.instantiate() as! Porch0
			let second = hall(of: firstPorch)
			let third = window(of: second).hallBuilder.instantiate() as! Hall
			let thirdPorch = third.porch0Builder.instantiate() as! Porch0
			let fourth = hall(of: thirdPorch)
			let fourthPorch = fourth.porch0Builder.instantiate() as! Porch0
			let fifth = hall(of: fourthPorch)
			let lamps = [first, second, third, fourth, fifth].map { lamp(in: window(of: $0)) }
			return \(sameLamps)
		}()
		"""
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: probe,
			splitProbe: probe,
			filesToDelete: &files,
		)
	}

	/// Where `Hall`’s module doesn’t generate its tree, the first porch is handed a level made of `Hall`’s, which drops the lamp that the
	/// porch makes, so the next `Window` would find none.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsDeclarationBoundOnCycleReentry_whenTypeWithLevelOfItsOwnOpensTheRing(reversed: Bool) async {
		let modules = Self.app(lampMaker: .porch, porchCount: 3, hallIsLibrary: false).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			let pane = "\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "@Received(onlyIfAvailable: true) public let lamp: Lamp?", in: "App", of: modules)):2"
			let lamp = "\(fixtures["Porch2Kit"]!.compilerPath(of: "Porch2Kit.swift")):\(Self.line(of: "@Instantiated public let lamp: Lamp", in: "Porch2Kit", of: modules)):2"
			return """
			\(pane): error: `Pane` receives `lamp: Lamp?`, which `Porch2` declares between where `House` instantiates `hallBuilder: ErasedInstantiator<(), any Gathering>` and where `Porch2` instantiates it again. Inline, the `Hall` built again receives `Porch2`’s `lamp`, but SafeDI hands the builder for `Window`’s `pane: (any Glazing)?` (`pane` of `glazingOptionalBuilder`) the same values at every level of that cycle. Move `Pane` to module `Block` or a module that `Block` lists among its SafeDI dependencies.
			\(lamp): note: `Porch2` declares `lamp: Lamp` here.
			\(pane): error: `Pane` receives `lamp: Lamp?`, which `Porch2` declares between where `Porch2` instantiates `hallBuilder: ErasedInstantiator<(), any Gathering>` and where `Porch2` instantiates it again. Inline, the `Hall` built again receives `Porch2`’s `lamp`, but SafeDI hands the builder for `Window`’s `pane: (any Glazing)?` (`pane` of `glazingOptionalBuilder`) the same values at every level of that cycle. Move `Pane` to module `Block` or a module that `Block` lists among its SafeDI dependencies.
			\(lamp): note: `Porch2` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// A `@Sendable` function builds the `Pane`, and the level that leads to it takes no value along, so a later `Window`’s `Pane`
	/// would find no lamp.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsDeclarationBoundOnCycleReentry_whenWindowOfRingHoldsSendableBuilderOfPane(reversed: Bool) async {
		let modules = Self.app(lampMaker: .porch, porchCount: 1, hallIsLibrary: true, windowHoldsPaneBuilder: true).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "@Received(onlyIfAvailable: true) public let lamp: Lamp?", in: "App", of: modules)):2: error: `Pane` receives `lamp: Lamp?`, which `Porch0` declares between where `Hall` instantiates `window: (any Viewing)?` and where `Hall` instantiates it again. Inline, the `Window` built again receives `Porch0`’s `lamp`, but SafeDI hands the builder for `Window`’s `paneBuilder: SendableErasedInstantiator<(), any Glazing>` (`paneBuilder` of `pane_GlazingSendableBuilder`) the same values at every level of that cycle. Move `Pane` to module `Block` or a module that `Block` lists among its SafeDI dependencies.
			\(fixtures["Porch0Kit"]!.compilerPath(of: "Porch0Kit.swift")):\(Self.line(of: "@Instantiated public let lamp: Lamp", in: "Porch0Kit", of: modules)):2: note: `Porch0` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Both libraries of the ring hold a `Window`, and the `Window` opens the ring again. The level that comes round through `Porch`’s
	/// `Window` isn’t of this round, so the next `Pane` would get an earlier `Hall`’s lamp.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsDeclarationBoundOnCycleReentry_whenBothLibrariesOfRingHoldTheWindowThatOpensIt(reversed: Bool) async {
		let modules = Self.appWhoseLibrariesBothHoldTheWindow.modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			let pane = "\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "@Received(onlyIfAvailable: true) public let lamp: Lamp?", in: "App", of: modules)):2"
			let lamp = "\(fixtures["HallKit"]!.compilerPath(of: "HallKit.swift")):\(Self.line(of: "@Instantiated public let lamp: Lamp", in: "HallKit", of: modules)):2"
			return """
			\(pane): error: `Pane` receives `lamp: Lamp?`, which `Hall` declares between where `Hall` instantiates `window: LazilyInstantiated<any Viewing>` and where `Hall` instantiates it again. Inline, the `Window` built again receives `Hall`’s `lamp`, but SafeDI hands the builder for `Window`’s `pane: any Glazing` (`pane` of `glazingSendableBuilder`) the same values at every level of that cycle. Move `Pane` to module `Block` or a module that `Block` lists among its SafeDI dependencies.
			\(lamp): note: `Hall` declares `lamp: Lamp` here.
			\(pane): error: `Pane` receives `lamp: Lamp?`, which `Hall` declares between where `Porch` instantiates `window: (any Viewing)?` and where `Hall` instantiates it again. Inline, the `Window` built again receives `Hall`’s `lamp`, but SafeDI hands the builder for `Window`’s `pane: any Glazing` (`pane` of `glazingSendableBuilder`) the same values at every level of that cycle. Move `Pane` to module `Block` or a module that `Block` lists among its SafeDI dependencies.
			\(lamp): note: `Hall` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .swiftPackagePlugin, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The ring is followed up from the calls that hand a level on once for the window, so twice the porches are twice the work.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_followsTheRingInProportionToItsLibraries_whenManyPorchesStandInIt() async throws {
		var counts = [Int]()
		for porchCount in [8, 16, 32] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = Self.app(lampMaker: .hall, porchCount: porchCount, hallIsLibrary: true).modules(reversed: false)
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
			}
			counts.append(work.recorded.filter { $0.step == .findingValuesMadeAnew }.reduce(0) { $0 + $1.elementCount })
		}
		#expect(counts[0] > 0)
		#expect((counts[2] - counts[1]) * 10 <= (counts[1] - counts[0]) * 2 * 11)
	}

	// MARK: Apps

	/// The type that makes the lamp of a `Hall`’s `Window`. The last porch makes one in every app.
	enum LampMaker {
		/// `Hall` makes its own.
		case hall
		/// `Hall` receives the last porch’s if it’s available.
		case porch
	}

	/// - Parameters:
	///   - porchCount: How many libraries stand in the ring beside `Hall`, each of which opens the next.
	///   - hallIsLibrary: Whether `Hall`’s module generates its tree itself. If it doesn’t, no `Window` opens a `Hall`.
	///   - windowHoldsPaneBuilder: Whether `Window` takes a `Sendable` builder of its `Pane` in place of the `Pane`.
	private static func app(lampMaker: LampMaker, porchCount: Int, hallIsLibrary: Bool, windowHoldsPaneBuilder: Bool = false) -> LibraryOwnTreeApp {
		func builder(_ label: String, of type: String, as protocolName: String, wrapper: String = "ErasedInstantiator") -> String {
			"@Instantiated(fulfilledByType: \"\(type)\") public let \(label): \(wrapper)<(), any \(protocolName)>"
		}
		let madeLamp = "@Instantiated public let lamp: Lamp"
		let receivedLamp = "@Received(onlyIfAvailable: true) public let lamp: Lamp?"
		var lines = ["// module: Base package: Town"]
		for name in ["Gathering", "Viewing", "Glazing"] + (0..<porchCount).map({ "Entering\($0)" }) {
			lines.append("public protocol \(name): AnyObject, Sendable {}")
		}
		lines.append(type("Lamp", holding: []))
		var libraries = [String]()
		for index in 0..<porchCount {
			let isLast = index == porchCount - 1
			var properties = [isLast ? builder("hallBuilder", of: "Hall", as: "Gathering") : builder("porch\(index + 1)Builder", of: "Porch\(index + 1)", as: "Entering\(index + 1)")]
			if isLast {
				properties.append(madeLamp)
			}
			libraries.append("Porch\(index)Kit")
			lines.append("// module: Porch\(index)Kit package: Town\nimport Base")
			lines.append(type("Porch\(index)", "generateDependencyTree: true, fulfillingAdditionalTypes: [(any Entering\(index)).self]", conformingTo: "Entering\(index)", holding: properties))
		}
		var hallProperties = [
			builder("porch0Builder", of: "Porch0", as: "Entering0"),
			"@Instantiated(onlyIfAvailable: true) public let window: (any Viewing)?",
		]
		var windowProperties = [windowHoldsPaneBuilder ? builder("paneBuilder", of: "Pane", as: "Glazing", wrapper: "SendableErasedInstantiator") : "@Instantiated(onlyIfAvailable: true) public let pane: (any Glazing)?"]
		switch lampMaker {
		case .hall: hallProperties.append(madeLamp)
		case .porch where hallIsLibrary: hallProperties.append(receivedLamp)
		case .porch: break
		}
		if hallIsLibrary {
			windowProperties.append(builder("hallBuilder", of: "Hall", as: "Gathering", wrapper: "SendableErasedInstantiator"))
		}
		libraries.append("HallKit")
		lines.append("// module: HallKit package: Town\nimport Base")
		lines.append(type("Hall", "\(hallIsLibrary ? "generateDependencyTree: true, " : "")fulfillingAdditionalTypes: [(any Gathering).self]", conformingTo: "Gathering", holding: hallProperties))
		let imports = libraries.map { "import \($0)" }.joined(separator: "\n")
		lines.append("// module: Block package: Town\nimport Base\n\(imports)")
		lines.append(type("Window", "fulfillingAdditionalTypes: [(any Viewing).self]", conformingTo: "Viewing", holding: windowProperties))
		lines.append(type("House", holding: [builder("hallBuilder", of: "Hall", as: "Gathering")]))
		lines.append(type("Street", "generateDependencyTree: true", holding: ["@Instantiated public let house: House"]))
		lines.append("// module: App package: Town\nimport Base\n\(imports)\nimport Block")
		lines.append(type("Pane", "fulfillingAdditionalTypes: [(any Glazing).self]", conformingTo: "Glazing", holding: [receivedLamp]))
		lines.append(type("Root", "isRoot: true", holding: ["@Instantiated public let street: Street"]))
		return LibraryOwnTreeApp(name: "ring-hands-on-level-\(lampMaker)-\(hallIsLibrary)", text: lines.joined(separator: "\n"), openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true)
	}

	private static let appWhoseLibrariesBothHoldTheWindow = LibraryOwnTreeApp(name: "ring-window-in-both", text: """
	// module: Base package: Town
	public protocol Gathering: AnyObject, Sendable {}
	public protocol Entering: AnyObject, Sendable {}
	public protocol Viewing: AnyObject, Sendable {}
	public protocol Glazing: AnyObject, Sendable {}
	public protocol Housing: AnyObject, Sendable {}
	\(type("Lamp", holding: []))
	// module: HallKit package: Town
	import Base
	\(type("Hall", "generateDependencyTree: true, fulfillingAdditionalTypes: [(any Gathering).self]", conformingTo: "Gathering", holding: ["@Instantiated public let lamp: Lamp", "@Instantiated public let window: LazilyInstantiated<any Viewing>", "@Instantiated(fulfilledByType: \"Porch\") public let porchBuilder: ErasedInstantiator<(), any Entering>"]))
	// module: PorchKit package: Town
	import Base
	\(type("Porch", "generateDependencyTree: true, fulfillingAdditionalTypes: [(any Entering).self]", conformingTo: "Entering", holding: ["@Received public let lamp: Lamp", "@Instantiated(onlyIfAvailable: true) public let window: (any Viewing)?", "@Instantiated(fulfilledByType: \"Hall\") public let hallBuilder: ErasedInstantiator<(), any Gathering>"]))
	// module: HouseKit package: Town
	import Base
	import HallKit
	import PorchKit
	\(type("House", "generateDependencyTree: true, fulfillingAdditionalTypes: [(any Housing).self]", conformingTo: "Housing", holding: ["@Instantiated(fulfilledByType: \"Hall\") public let hallBuilder: SendableErasedInstantiator<(), any Gathering>"]))
	// module: Block package: Town
	import Base
	import PorchKit
	import HouseKit
	\(type("Street", "generateDependencyTree: true", holding: ["@Instantiated public let house: any Housing"]))
	\(type("Window", "fulfillingAdditionalTypes: [(any Viewing).self]", conformingTo: "Viewing", holding: ["@Instantiated public let pane: any Glazing", "@Instantiated(fulfilledByType: \"Hall\") public let hallBuilder: ErasedInstantiator<(), any Gathering>"]))
	// module: App package: Town
	import Base
	import HallKit
	import PorchKit
	import HouseKit
	import Block
	\(type("Pane", "fulfillingAdditionalTypes: [(any Glazing).self]", conformingTo: "Glazing", holding: ["@Received(onlyIfAvailable: true) public let lamp: Lamp?"]))
	\(type("Root", "isRoot: true", holding: ["@Instantiated public let street: Street"]))
	""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true)

	private static func type(_ name: String, _ arguments: String = "", conformingTo protocols: String = "", holding declarations: [String]) -> String {
		let properties = declarations.map { $0.split(separator: " let ", maxSplits: 1)[1].split(separator: ": ", maxSplits: 1) }
		return """
		@Instantiable\(arguments.isEmpty ? "" : "(\(arguments))")
		public final class \(name): Instantiable\(protocols.isEmpty ? "" : ", \(protocols)"), @unchecked Sendable {
			public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
		\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
		}
		"""
	}

	/// The number of the first line of `moduleName`’s file that holds `declaration`.
	private static func line(of declaration: String, in moduleName: String, of modules: [ModuleFixture]) -> Int {
		let content = modules.first { $0.name == moduleName }!.swiftFileContentByFilePath["\(moduleName).swift"]!
		return content.split(separator: "\n", omittingEmptySubsequences: false).firstIndex { $0.contains(declaration) }! + 1
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
