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

/// `Room` opens a `Hall` and the `Hall` opens a `Room` again, each a library type of a module that doesn’t see the other. The
/// library type `Town` starts at the `Room`, and the app’s `Pane` fills the `Window` of the `Hall`, a place that SafeDI 2.4.6
/// never asked for. The `Hall` receives the `Lamp` only if available and the `Pane` requires it, so filling the place is an
/// error. The place stays `nil` only where SafeDI 2.4.6 built the app: it refused `Town` where the `Hall` receives a `Lamp` that
/// the `Room` opened again doesn’t hand it. And it never compiled the module of a `Hall` that fills the `Room`’s plain place itself
/// where it opens the `Room` through a `Sendable` instantiator, or where the `Room` also leads back to itself.
struct SafeDIToolLibraryLoopRefusedBeforeTests: ~Copyable {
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

	@Test(arguments: Loop.allRefusedBefore, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenPlaceThatCannotBeFilledStandsInLoopRefusedBefore(loop: Loop, reversed: Bool) async {
		let modules = Self.app(loop).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "@Received public let lamp: Lamp", in: "App", of: modules)):2: error: `Pane` receives `lamp: Lamp`, which SafeDI hands the builder for `Hall`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) only as `lamp: Lamp?`, since `Hall`’s tree receives it only if available. Declare `@Received let lamp: Lamp` on `Hall`, or receive it on `Pane` with `@Received(onlyIfAvailable: true) let lamp: Lamp?`.
			\(fixtures["Halls"]!.compilerPath(of: "Halls.swift")):\(Self.line(of: "public let lamp: Lamp?", in: "Halls", of: modules)):2: note: `Hall` receives `lamp: Lamp?` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// SafeDI 2.4.6 built these apps with the same `nil`, which one module fills.
	@Test(arguments: Loop.allBuiltBefore, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceNil_whenLoopWasBuiltBefore(loop: Loop, reversed: Bool) async throws {
		let app = Self.app(loop)
		var files = [URL]()
		defer { filesToDelete += files }
		let hall = "(Root().town.gate.roomBuilder.instantiate() as! Room).hallBuilder.instantiate(\(loop == .hallForwardingNumber ? "1" : "")) as! Hall"
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: "false",
			splitProbe: "(\(hall)).window is Pane",
			filesToDelete: &files,
		)
	}

	/// Each label that a library type of the loop receives follows each step of the loop once, not once for each of the others,
	/// and each level of the `Room` is read once.
	@Test(arguments: [
		(Loop.hallBehindYard, [[0]]),
		(.roomLeadingBackToItself, [[0]]),
	])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForLoopsRefusedBeforeInLineWithTypesAndLabels_whenLoopLeadsThroughManyTypes(loop: Loop, expectedSteps: [[Int]]) async throws {
		var steps = [[Int]]()
		for yardCount in [4, 8, 16] {
			var stepsOfYards = [Int]()
			for lanternCount in [4, 8, 16] {
				let work = GenerationWorkTotals()
				var files = [URL]()
				defer { filesToDelete += files }
				let modules = Self.app(loop, yardCount: yardCount, lanternCount: lanternCount).modules(reversed: false)
				await #expect(throws: (any Error).self) {
					try await GenerationWork.$observer.withValue(work.observer) {
						try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
					}
				}
				stepsOfYards.append(work.recorded.reduce(0) { $1.step == .findingLoopsRefusedBefore ? $0 + $1.elementCount : $0 })
			}
			steps.append(stepsOfYards)
		}
		#expect(steps == expectedSteps)
	}

	// MARK: Apps

	enum Loop: String, CustomTestStringConvertible {
		case hallReceivingLamp
		/// `Room` opens a `Yard`, a library type that receives nothing, whose place takes the `Hall`.
		case hallBehindYard
		/// `Room`’s place takes a `Porch` of the module that closes the loop, which builds the `Hall`.
		case hallBeneathPorch
		/// `Room` receives the lamp too, and hands it to the `Hall` in each round.
		case roomReceivingLampToo
		/// The same, and each call that opens the `Hall` hands it a number, which the `Hall` doesn’t receive from above.
		case hallForwardingNumber
		/// The module of `Hall` sees `Room`, and fills the place itself.
		case hallSeeingRoom
		/// The same, and `Hall` opens `Room` through a `Sendable` instantiator.
		case hallOpeningRoomInSendableFunction
		/// The same, and so does `Room` open `Hall`.
		case bothOpenedInSendableFunction
		/// The module of `Hall` sees `Room`, and fills the place itself. Beside it `Room` opens a `Yard`, which opens a `Room` again.
		case roomLeadingBackToItself
		/// The same, and `Room` opens the `Yard` through a `Sendable` instantiator.
		case roomLeadingBackToItselfInSendableFunction
		/// The same as `roomLeadingBackToItself`, but the `Hall` opens nothing. So the `Room` stands only in the place of the `Gate`,
		/// and SafeDI 2.4.6 gave the places beneath it `nil`.
		case hallLeadingNowhereBesideYard

		static let allRefusedBefore = [Loop.hallReceivingLamp, .hallBehindYard, .hallBeneathPorch, .hallOpeningRoomInSendableFunction, .roomLeadingBackToItself, .roomLeadingBackToItselfInSendableFunction]
		static let allBuiltBefore = [Loop.roomReceivingLampToo, .hallForwardingNumber, .hallSeeingRoom, .bothOpenedInSendableFunction, .hallLeadingNowhereBesideYard]

		var isRoomSeenByHall: Bool {
			switch self {
			case .hallSeeingRoom, .hallOpeningRoomInSendableFunction, .bothOpenedInSendableFunction, .roomLeadingBackToItself, .roomLeadingBackToItselfInSendableFunction, .hallLeadingNowhereBesideYard: true
			case .hallReceivingLamp, .hallBehindYard, .hallBeneathPorch, .roomReceivingLampToo, .hallForwardingNumber: false
			}
		}

		var instantiatorOfRoom: String {
			switch self {
			case .hallOpeningRoomInSendableFunction, .bothOpenedInSendableFunction: "SendableErasedInstantiator"
			case .hallReceivingLamp, .hallBehindYard, .hallBeneathPorch, .roomReceivingLampToo, .hallForwardingNumber, .hallSeeingRoom, .roomLeadingBackToItself, .roomLeadingBackToItselfInSendableFunction, .hallLeadingNowhereBesideYard: "ErasedInstantiator"
			}
		}

		/// The type that the last `Yard` opens, or `nil` in an app without one.
		var typeOpenedByLastYard: (name: String, protocolName: String)? {
			switch self {
			case .hallBehindYard: ("Hall", "Salon")
			case .roomLeadingBackToItself, .roomLeadingBackToItselfInSendableFunction, .hallLeadingNowhereBesideYard: ("Room", "Den")
			case .hallReceivingLamp, .hallBeneathPorch, .roomReceivingLampToo, .hallForwardingNumber, .hallSeeingRoom, .hallOpeningRoomInSendableFunction, .bothOpenedInSendableFunction: nil
			}
		}

		/// What `Room` opens.
		var instantiatorsOfRoom: [String] {
			let hallBuilder = "@Instantiated(fulfilledByType: \"Hall\") public let hallBuilder: ErasedInstantiator<(), any Salon>"
			return switch self {
			case .hallBehindYard: ["@Instantiated(fulfilledByType: \"Yard1\") public let courtBuilder: ErasedInstantiator<(), any Court1>"]
			case .hallForwardingNumber: ["@Instantiated(fulfilledByType: \"Hall\") public let hallBuilder: ErasedInstantiator<Int, any Salon>"]
			case .hallBeneathPorch: ["@Instantiated(fulfilledByType: \"Porch\") public let courtBuilder: ErasedInstantiator<(), any Court1>"]
			case .bothOpenedInSendableFunction: ["@Instantiated(fulfilledByType: \"Hall\") public let hallBuilder: SendableErasedInstantiator<(), any Salon>"]
			case .roomLeadingBackToItself, .hallLeadingNowhereBesideYard: ["@Instantiated(fulfilledByType: \"Yard1\") public let courtBuilder: ErasedInstantiator<(), any Court1>", hallBuilder]
			case .roomLeadingBackToItselfInSendableFunction: ["@Instantiated(fulfilledByType: \"Yard1\") public let courtBuilder: SendableErasedInstantiator<(), any Court1>", hallBuilder]
			case .hallReceivingLamp, .roomReceivingLampToo, .hallSeeingRoom, .hallOpeningRoomInSendableFunction: [hallBuilder]
			}
		}

		var testDescription: String {
			rawValue
		}
	}

	private static func app(_ loop: Loop, yardCount: Int = 1, lanternCount: Int = 0) -> LibraryOwnTreeApp {
		let lampIfAvailable = "@Received(onlyIfAvailable: true) public let lamp: Lamp?"
		let hall = type("Hall", "generateDependencyTree: true, fulfillingAdditionalTypes: [(any Salon).self]", conformingTo: "Salon", holding: [
			"@Instantiated(onlyIfAvailable: true) public let window: (any Window)?",
			lampIfAvailable,
		] + (loop == .hallForwardingNumber ? ["@Forwarded public let number: Int"] : []) + (0..<lanternCount).map { "@Received(onlyIfAvailable: true) public let lantern\($0): Lamp?" } + (loop == .hallLeadingNowhereBesideYard ? [] : [
			"@Instantiated(fulfilledByType: \"Room\") public let roomBuilder: \(loop.instantiatorOfRoom)<(), any Den>",
		]))
		let yards = loop.typeOpenedByLastYard == nil ? [] : ["Yards"]
		let yardsSeenByRoom = loop.isRoomSeenByHall ? yards : []
		var modules: [(name: String, imports: [String], declarations: [String])] = [
			("Plans", [], [
				(["Window", "Den", "Salon"] + (1...yardCount).map { "Court\($0)" }).map { "public protocol \($0): Sendable {}" }.joined(separator: "\n"),
				type("Lamp", holding: []),
				type("Gate", "generateDependencyTree: true", holding: ["@Instantiated(fulfilledByType: \"Room\") public let roomBuilder: ErasedInstantiator<(), any Den>"]),
			]),
			("Rooms", yardsSeenByRoom + ["Plans"], [
				type("Room", "generateDependencyTree: true, fulfillingAdditionalTypes: [(any Den).self]", conformingTo: "Den", holding: ([.roomReceivingLampToo, .hallForwardingNumber].contains(loop) ? [lampIfAvailable] : []) + loop.instantiatorsOfRoom),
			]),
			("Halls", yardsSeenByRoom + ["Plans"] + (loop.isRoomSeenByHall ? ["Rooms"] : []), [hall]),
			("Towns", yards + ["Plans", "Rooms", "Halls"], (loop == .hallBeneathPorch ? [
				type("Porch", "fulfillingAdditionalTypes: [(any Court1).self]", conformingTo: "Court1", holding: ["@Instantiated public let hall: Hall"]),
			] : []) + [
				type("Town", "generateDependencyTree: true", holding: ["@Instantiated public let gate: Gate"]),
			]),
			("App", yards + ["Plans", "Rooms", "Halls", "Towns"], [
				type("Pane", "fulfillingAdditionalTypes: [(any Window).self]", conformingTo: "Window", holding: ["@Received public let lamp: Lamp"]),
				type("Root", "isRoot: true", holding: ["@Instantiated public let lamp: Lamp"] + (0..<lanternCount).map { "@Instantiated public let lantern\($0): Lamp" } + ["@Instantiated public let town: Town"]),
			]),
		]
		if let typeOpenedByLastYard = loop.typeOpenedByLastYard {
			let yardTypes = (1...yardCount).map { index in
				type("Yard\(index)", "generateDependencyTree: true, fulfillingAdditionalTypes: [(any Court\(index)).self]", conformingTo: "Court\(index)", holding: [
					index == yardCount
						? "@Instantiated(fulfilledByType: \"\(typeOpenedByLastYard.name)\") public let \(typeOpenedByLastYard.name.lowercased())Builder: ErasedInstantiator<(), any \(typeOpenedByLastYard.protocolName)>"
						: "@Instantiated(fulfilledByType: \"Yard\(index + 1)\") public let courtBuilder: ErasedInstantiator<(), any Court\(index + 1)>",
				])
			}
			modules.insert(("Yards", ["Plans"], yardTypes), at: 1)
		}
		let text = modules.flatMap { module in
			["// module: \(module.name) package: Town"] + module.imports.map { "import \($0)" } + module.declarations
		}.joined(separator: "\n")
		var app = LibraryOwnTreeApp(name: "loop-refused-before-\(loop.rawValue)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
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

	private var filesToDelete: [URL]
}
