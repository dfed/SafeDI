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

/// A library `House` opens a ring of features: `Room`, then `Hall`, which makes a `Lamp`, then `Porch`, which opens a `Room` again. The
/// library of `Street` fills the `Room`’s place with its `Window`, which holds a builder of the app’s `Pane`. Each round hands the
/// `Window` its own lamp. But where the `Window`’s builder is a `Sendable` one, its function takes no lamp along, so the `Pane` silently
/// got `nil` in every later round. The same held where the `Window` opens a `Panel` of a further library, which holds that builder.
struct SafeDIToolLibraryValueOutsideFillersPlaceTests: ~Copyable {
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

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValueDeclaredOutsideSendableFunction_whenFillerOfPlaceOnLoopOpensPlaceBehindSendableBuilder(reversed: Bool) async {
		let modules = Self.app(paneBuilder: "SendableErasedInstantiator").modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "public let lamp: Lamp?", in: "App", of: modules)):2: error: `Pane` receives `lamp: Lamp?`, which `Hall` declares outside the `@Sendable` function that builds `paneBuilder: SendableErasedInstantiator<(), any Glass>`, and SafeDI hands the builder for `Window`’s `paneBuilder: SendableErasedInstantiator<(), any Glass>` (`paneBuilder` of `pane_GlassSendableBuilder`) only what that function binds. Move `Pane` to module `Town` or a module that `Town` lists among its SafeDI dependencies.
			\(fixtures["Halls"]!.compilerPath(of: "Halls.swift")):\(Self.line(of: "public let lamp: Lamp", in: "Halls", of: modules)):2: note: `Hall` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRoundTheLampOneModuleDoes_whenFillerOfPlaceOnLoopOpensPlaceBehindPlainBuilder(reversed: Bool) async throws {
		let app = Self.app(paneBuilder: "ErasedInstantiator")
		var files = [URL]()
		defer { filesToDelete += files }
		let probe = """
		{ () -> [Bool] in
			func hall(of room: Room) -> Hall { room.hallBuilder.instantiate() as! Hall }
			func next(_ hall: Hall) -> Room { (hall.porchBuilder.instantiate() as! Porch).roomBuilder.instantiate() as! Room }
			func lamp(in room: Room) -> Lamp? { ((room.window as! Window).paneBuilder.instantiate() as! Pane).lamp }
			let first = Root().street.house.roomBuilder.instantiate() as! Room
			let firstHall = hall(of: first)
			let second = next(firstHall)
			let secondHall = hall(of: second)
			return [lamp(in: first) == nil, lamp(in: second) === firstHall.lamp, lamp(in: next(secondHall)) === secondHall.lamp]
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

	/// The `Hall` hands on the one lamp that the `Root` makes above the loop, so no round has a lamp of its own to leave out.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRoundTheLampOneModuleDoes_whenLibraryOnLoopOnlyReceivesLampThatRootMakes(reversed: Bool) async throws {
		let app = Self.app(paneBuilder: "SendableErasedInstantiator", isLampMadeByRoot: true)
		var files = [URL]()
		defer { filesToDelete += files }
		let probe = """
		{ () -> [Bool] in
			func hall(of room: Room) -> Hall { room.hallBuilder.instantiate() as! Hall }
			func next(_ hall: Hall) -> Room { (hall.porchBuilder.instantiate() as! Porch).roomBuilder.instantiate() as! Room }
			func lamp(in room: Room) -> Lamp? { ((room.window as! Window).paneBuilder.instantiate() as! Pane).lamp }
			let root = Root()
			let first = root.street.house.roomBuilder.instantiate() as! Room
			let second = next(hall(of: first))
			let third = next(hall(of: second))
			return [lamp(in: first) === root.lamp, lamp(in: second) === root.lamp, lamp(in: third) === root.lamp, hall(of: third).lamp === root.lamp]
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

	/// Each lamp of the `Hall` is one more value that a round hands the `Window`.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_gathersWhatRoundsHandFillersInProportionToThem_whenHallMakesManyLamps() async throws {
		var counts = [Int]()
		for lampCount in [8, 16, 32] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = Self.app(paneBuilder: "SendableErasedInstantiator", lampCount: lampCount, readsLamp: false).modules(reversed: false)
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			counts.append(work.recorded.filter { $0.step == .gatheringHiddenValuesOfFills }.reduce(0) { $0 + $1.elementCount })
		}
		#expect(counts[0] > 0)
		#expect((counts[2] - counts[1]) * 10 <= (counts[1] - counts[0]) * 2 * 11, "\(counts)")
	}

	@Test(arguments: [false, true], ["house: House", "porch: Porch"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValueBuiltAboveCall_whenFillerOfPlaceOnLoopOpensLibraryTypeWithSendableBuilder(reversed: Bool, streetOpens: String) async {
		let modules = Self.app(paneBuilder: "SendableErasedInstantiator", isBuilderInPanel: true, streetOpens: streetOpens).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "public let lamp: Lamp?", in: "App", of: modules)):2: error: `Pane` receives `lamp: Lamp?`, which `Hall` builds above `Street`’s call of `Panel`, but `Street` passes the builder for `Panel`’s `paneBuilder: SendableErasedInstantiator<(), any Glass>` (`paneBuilder` of `pane_GlassSendableBuilder`) on from its own caller, which cannot hand it that value. Instantiate `lamp` outside `Street` and declare `@Received let lamp: Lamp` on `Street`, so the builder’s caller reads its own, or move `Pane` to module `Town` or a module that `Town` lists among its SafeDI dependencies, so `Street` fills the builder itself.
			\(fixtures["Halls"]!.compilerPath(of: "Halls.swift")):\(Self.line(of: "public let lamp: Lamp", in: "Halls", of: modules)):2: note: `Hall` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRoundTheLampOneModuleDoes_whenFillerOfPlaceOnLoopOpensLibraryTypeWithPlainBuilder(reversed: Bool) async throws {
		try await compareLampsOfRounds(
			in: Self.app(paneBuilder: "ErasedInstantiator", isBuilderInPanel: true),
			reversed: reversed,
			lamps: "[lamp(in: first) == nil, lamp(in: second) === hall(of: first).lamp, lamp(in: third) === hall(of: second).lamp]",
		)
	}

	/// The `Hall` hands on the one lamp that the `Root` makes above the loop, so the `Panel`’s builder leaves out none of a round’s.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRoundTheLampOneModuleDoes_whenLibraryTypeOfFillerHoldsSendableBuilderAndRootMakesLamp(reversed: Bool) async throws {
		try await compareLampsOfRounds(
			in: Self.app(paneBuilder: "SendableErasedInstantiator", isBuilderInPanel: true, isLampMadeByRoot: true),
			reversed: reversed,
			lamps: "[lamp(in: first) === root.lamp, lamp(in: second) === root.lamp, lamp(in: third) === root.lamp]",
		)
	}

	/// The `Room` receives the `Hall`’s lamp only if available, so it hands the `Window` an optional one, which can’t give the `Pane` the
	/// lamp that it requires. The `Pane` silently got the `Root`’s lamp in every round.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsDeclarationBoundOnCycleReentry_whenPlaceOfFillersLibraryTypeRequiresValueThatRoundHandsOnOnlyIfAvailable(reversed: Bool) async {
		let modules = Self.app(paneBuilder: "ErasedInstantiator", isBuilderInPanel: true, requiresLamp: true).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "public let lamp: Lamp", in: "App", of: modules)):2: error: `Pane` receives `lamp: Lamp`, which `Hall` declares between where `House` instantiates `roomBuilder: ErasedInstantiator<(), any Den>` and where `Porch` instantiates it again. Inline, the `Room` built again receives `Hall`’s `lamp`, but SafeDI hands the builder for `Panel`’s `paneBuilder: ErasedInstantiator<(), any Glass>` (`paneBuilder` of `pane_GlassBuilder`) the same values at every level of that cycle. Declare `@Received let lamp: Lamp` on `Room`, so each `Room` receives the `lamp` of its own level and hands it on, or move `Pane` to module `Panels` or a module that `Panels` lists among its SafeDI dependencies.
			\(fixtures["Halls"]!.compilerPath(of: "Halls.swift")):\(Self.line(of: "public let lamp: Lamp", in: "Halls", of: modules)):2: note: `Hall` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// What the error advises: the `Room` requires the lamp, so it hands the `Window` its round’s, and the `Root`’s in the first.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRoundTheLampOneModuleDoes_whenTypeAroundFilledPlaceRequiresLampToo(reversed: Bool) async throws {
		try await compareLampsOfRounds(
			in: Self.app(paneBuilder: "ErasedInstantiator", isBuilderInPanel: true, requiresLamp: true, isRequiredByRoom: true),
			reversed: reversed,
			lamps: "[lamp(in: first) === root.lamp, lamp(in: second) === hall(of: first).lamp, lamp(in: third) === hall(of: second).lamp]",
		)
	}

	/// Each lamp of the `Hall` is one more value that a round hands the `Window`, and that the `Panel`’s builder leaves out.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_presentsPlacesInProportionToWhatRoundsHandFillers_whenLibraryTypeOfFillerHoldsSendableBuilder() async throws {
		var counts = [Int]()
		for lampCount in [8, 16, 32] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = Self.app(paneBuilder: "SendableErasedInstantiator", isBuilderInPanel: true, lampCount: lampCount, readsLamp: false).modules(reversed: false)
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			counts.append(work.recorded.filter { $0.step == .presentingPassedUpPlaces }.reduce(0) { $0 + $1.elementCount })
		}
		#expect(counts[0] > 0)
		#expect((counts[2] - counts[1]) * 10 <= (counts[1] - counts[0]) * 2 * 11, "\(counts)")
	}

	// MARK: Apps

	/// - Parameters:
	///   - paneBuilder: The builder that `Window` holds of its place for a `Glass`.
	///   - isBuilderInPanel: Whether a `Panel` holds it, which is of a library of its own and which the `Window` opens.
	///   - streetOpens: The property by which the `Street` enters the loop.
	///   - lampCount: How many lamps the `Hall` makes, each of which the `Room` receives only if available.
	///   - readsLamp: Whether the app’s `Pane` receives the first lamp.
	///   - isLampMadeByRoot: Whether the app’s `Root` makes the lamps, which the `Hall` then receives, and the `Porch` opens a `Room` by a
	///     `Sendable` builder.
	///   - requiresLamp: Whether the `Pane` requires the first lamp, of which the `Root` makes one beside the `Hall`’s.
	///   - isRequiredByRoom: Whether the `Room` requires the lamps too.
	private static func app(paneBuilder: String, isBuilderInPanel: Bool = false, streetOpens: String = "house: House", lampCount: Int = 1, readsLamp: Bool = true, isLampMadeByRoot: Bool = false, requiresLamp: Bool = false, isRequiredByRoom: Bool = false) -> LibraryOwnTreeApp {
		let lamps = (0..<lampCount).map { $0 == 0 ? (label: "lamp", type: "Lamp") : (label: "lamp\($0)", type: "Lamp\($0)") }
		let received = { (lamp: (label: String, type: String)) in "@Received(onlyIfAvailable: true) public let \(lamp.label): \(lamp.type)?" }
		let required = { (lamp: (label: String, type: String)) in "@Received public let \(lamp.label): \(lamp.type)" }
		let made = lamps.map { "@Instantiated public let \($0.label): \($0.type)" }
		func opening(_ name: String, as protocolName: String, by builder: String = "ErasedInstantiator") -> String {
			"@Instantiated(fulfilledByType: \"\(name)\") public let \(name.lowercased())Builder: \(builder)<(), any \(protocolName)>"
		}
		func feature(_ name: String, _ protocolName: String, _ declarations: [String]) -> String {
			type(name, "generateDependencyTree: true, fulfillingAdditionalTypes: [(any \(protocolName)).self]", conformingTo: protocolName, holding: declarations)
		}
		let paneOpening = opening("Pane", as: "Glass", by: paneBuilder)
		let panels = isBuilderInPanel ? ["// module: Panels package: Town\nimport Base", type("Panel", "generateDependencyTree: true", holding: [paneOpening])] : []
		let importOfPanels = isBuilderInPanel ? "\nimport Panels" : ""
		var lines = ["// module: Base package: Town"]
		lines += ["Den", "Way", "Gate", "View", "Glass"].map { "public protocol \($0): AnyObject, Sendable {}" }
		lines += lamps.map { type($0.type, holding: []) }
		lines += [
			type("House", "generateDependencyTree: true", holding: [opening("Room", as: "Den")]),
			"// module: Porches package: Town\nimport Base",
			feature("Porch", "Gate", [opening("Room", as: "Den", by: isLampMadeByRoot ? "SendableErasedInstantiator" : "ErasedInstantiator")]),
			"// module: Halls package: Town\nimport Base",
			feature("Hall", "Way", [opening("Porch", as: "Gate")] + (isLampMadeByRoot ? lamps.map(received) : made)),
			"// module: Rooms package: Town\nimport Base",
			feature("Room", "Den", [opening("Hall", as: "Way"), "@Instantiated(onlyIfAvailable: true) public let window: (any View)?"] + lamps.map(isRequiredByRoom ? required : received)),
		]
		lines += panels
		lines += [
			"// module: Town package: Town\nimport Base\nimport Porches\nimport Halls\nimport Rooms\(importOfPanels)",
			type("Window", "fulfillingAdditionalTypes: [(any View).self]", conformingTo: "View", holding: [isBuilderInPanel ? "@Instantiated public let panel: Panel" : paneOpening]),
			type("Street", "generateDependencyTree: true", holding: ["@Instantiated public let \(streetOpens)"]),
			"// module: App package: Town\nimport Base\nimport Porches\nimport Halls\nimport Rooms\(importOfPanels)\nimport Town",
			type("Pane", "fulfillingAdditionalTypes: [(any Glass).self]", conformingTo: "Glass", holding: readsLamp ? [requiresLamp ? required(lamps[0]) : received(lamps[0])] : []),
			type("Root", "isRoot: true", holding: (isLampMadeByRoot || requiresLamp ? made : []) + ["@Instantiated public let street: Street"]),
		]
		var app = LibraryOwnTreeApp(name: "value-outside-fillers-place-\(paneBuilder)\(isBuilderInPanel ? "-in-panel" : "")-\(lampCount)\(isLampMadeByRoot ? "-made-by-root" : "")\(requiresLamp ? "-required" : "")\(isRequiredByRoom ? "-by-room" : "")", text: lines.joined(separator: "\n"), openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		app.dependsOnlyOnImports = true
		return app
	}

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

	/// Compares `app`, whose `Window` opens a `Panel`, with the same types in one module: whether each of `lamps`, which reads the first
	/// three rooms, holds.
	private mutating func compareLampsOfRounds(in app: LibraryOwnTreeApp, reversed: Bool, lamps: String) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		let probe = """
		{ () -> [Bool] in
			var halls = [ObjectIdentifier: Hall]()
			func hall(of room: Room) -> Hall {
				let hall = halls[ObjectIdentifier(room)] ?? room.hallBuilder.instantiate() as! Hall
				halls[ObjectIdentifier(room)] = hall
				return hall
			}
			func next(_ hall: Hall) -> Room { (hall.porchBuilder.instantiate() as! Porch).roomBuilder.instantiate() as! Room }
			func lamp(in room: Room) -> Lamp? { ((room.window as! Window).panel.paneBuilder.instantiate() as! Pane).lamp }
			let root = Root()
			let first = root.street.house.roomBuilder.instantiate() as! Room
			let second = next(hall(of: first))
			let third = next(hall(of: second))
			return \(lamps)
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

	private var filesToDelete: [URL]
}
