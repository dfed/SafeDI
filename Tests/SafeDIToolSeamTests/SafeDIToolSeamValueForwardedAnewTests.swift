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

/// A loop of a library hands a label to each type it builds again, in the form the library itself receives. `Hub`, a library
/// `Room`, a library type, forwards `pass` and holds the place `guest` behind a `Sendable` form, which hands its fill no
/// value. The app's `LiveGuest` fills it, reads `pass` and builds `Door`, a library type that builds `Room` again with a new
/// `pass`. The library makes that call in code of its own and hands on the place as the app filled it, with the `pass` of
/// the round before.
struct SafeDIToolSeamValueForwardedAnewTests: ~Copyable {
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

	@Test(arguments: Loop.renamingInEveryOrder)
	mutating func generate_throwsDeclarationBoundOnPath_whenFillRenamesUnderItsLabelTheValueALibraryForwardsAnew(loop: Loop) async {
		let place = loop.place == .lazy ? "`guest: SendableLazilyInstantiated<any Guest>` (`guest` of `guestSendableBuilder`)" : "`guestBuilder: SendableErasedInstantiator<(), any Guest>` (`guestBuilder` of `liveGuest_GuestSendableBuilder`)"
		let remedy = loop.isOnlyIfAvailable
			? "Declare `@Received(onlyIfAvailable: true) let pass: Pass` on `Room`, so SafeDI hands it to the builder, or"
			: "Declare `@Received let pass: Pass` on `Room`, with `pass` declared on every route to `Room`, so SafeDI hands it to the builder; receive it only if available on `Room` and `LiveGuest`, with `@Received(onlyIfAvailable: true) let pass: Pass?`; or"
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			let read = "\(fixtures["App"]!["LiveGuest.swift"]):\(loop.reversesGuest ? 10 : 11):5"
			return """
			\(read): error: `LiveGuest` receives `pass: Pass`, which `LiveGuest` declares on the path from the builder for `Room`’s \(place) to the call by which `LiveGuest` instantiates `Door` (`door`), which instantiates `Room` again, but that call passes the builder on as module `App` fills it, which cannot hand it `LiveGuest`’s values. \(remedy) declare an @Instantiable type that fulfills `\(loop.place == .lazy ? "Guest" : "LiveGuest")` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(read): note: `LiveGuest` declares `pass: AnyPass\(loop.isOnlyIfAvailable ? "?" : "")` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: loop.modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test
	mutating func generate_throwsDeclarationBoundOnPath_whenTypeBetweenFillAndLibraryCallDeclaresTheLabel() async {
		// `LiveGuest` reads the round's `pass` and builds `Desk`, which makes a `pass` of its own and builds `Door`.
		let loop = Loop(place: .lazy, reader: .received, isOnlyIfAvailable: false, reversesRoom: false, reversesDoor: false, reversesGuest: false)
		let modules = [loop.feature, Self.module("App", [
			LibraryAppType("LiveGuest", .fulfilling("Guest"), ["@Instantiated public let desk: Desk", "@Received public let pass: Pass"]).source(reversed: false, isInOneModule: false, isSendable: true),
			Self.type("Desk", ["@Instantiated public let pass: Pass", "@Instantiated public let door: Door"]),
			Loop.root,
		], importing: ["Feature"])]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveGuest.swift"]):11:5: error: `LiveGuest` receives `pass: Pass`, which `Desk` declares on the path from the builder for `Room`’s `guest: SendableLazilyInstantiated<any Guest>` (`guest` of `guestSendableBuilder`) to the call by which `Desk` instantiates `Door` (`door`), which instantiates `Room` again, but that call passes the builder on as module `App` fills it, which cannot hand it `Desk`’s values. Declare `@Received let pass: Pass` on `Room`, with `pass` declared on every route to `Room`, so SafeDI hands it to the builder; receive it only if available on `Room` and `LiveGuest`, with `@Received(onlyIfAvailable: true) let pass: Pass?`; or declare an @Instantiable type that fulfills `Guest` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["App"]!["Desk.swift"]):10:5: note: `Desk` declares `pass: Pass` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [Loop.Place.lazy, .builder], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenNoTypeOfTheAppDeclaresTheValueTheLibraryForwardsAnew(place: Loop.Place, isReversed: Bool) async throws {
		guard compileVerificationIsEnabled else { return }
		let modules = Loop(place: place, reader: .received, isOnlyIfAvailable: false, reversesRoom: isReversed, reversesDoor: isReversed, reversesGuest: isReversed).modules
		var files = [URL]()
		defer { filesToDelete += files }
		try await withKnownIssue("From the second round on `LiveGuest` and `Door` hold the first round’s `pass`. Once a library publishes a place it passes up as a function of the values it forwards, they hold their own round’s, and the errors above go too.") {
			try await Self.expectSeamBuildsInlineValues(modules, probes: [Self.guestsOfTwoRounds(place)], filesToDelete: &files)
		} matching: { issue in
			"\(issue)".contains("The feature path builds other values than the known-right path")
		}
	}

	@Test(arguments: [Loop.Place.plainLazy, .plainBuilder], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenLibraryHandsTheValueItForwardsAnewAtItsPlace(place: Loop.Place, isReversed: Bool) async throws {
		guard compileVerificationIsEnabled else { return }
		let modules = Loop(place: place, reader: .renamed, isOnlyIfAvailable: false, reversesRoom: isReversed, reversesDoor: isReversed, reversesGuest: isReversed).modules
		try await Self.expectSeamBuildsInlineValues(modules, probes: [Self.guestsOfTwoRounds(place)], filesToDelete: &filesToDelete)
	}

	@Test(arguments: [Loop.Place.lazy, .builder], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenAppItselfForwardsTheValueAnewBeneathTheRename(place: Loop.Place, isReversed: Bool) async throws {
		guard compileVerificationIsEnabled else { return }
		// `Door` is the app's, so the app's code makes the call that builds `Room` again.
		let loop = Loop(place: place, reader: .renamed, isOnlyIfAvailable: false, reversesRoom: isReversed, reversesDoor: isReversed, reversesGuest: isReversed)
		let modules = [
			Self.module("Feature", Loop.values + [loop.room]),
			Self.module("App", [loop.guest, loop.door(isSeam: false), Loop.root], importing: ["Feature"]),
		]
		try await Self.expectSeamBuildsInlineValues(modules, probes: [Self.guestsOfTwoRounds(place)], filesToDelete: &filesToDelete)
	}

	/// The app is walked for each label the library forwards and hands no fill, once for all the types beneath the fill.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForDeclarationsInWorkThatGrowsWithTheTypesBeneathTheFill_whenLibraryForwardsAValueAnew() async throws {
		let loop = Loop(place: .lazy, reader: .received, isOnlyIfAvailable: false, reversesRoom: false, reversesDoor: false, reversesGuest: false)
		var steps = [Int]()
		for services in [10, 20, 40] {
			let modules = [loop.feature, Self.module("App", (0..<services).map { Self.type("Service\($0)", ($0 + 1..<min($0 + 3, services)).map { "@Instantiated public let service\($0): Service\($0)" }) } + [
				LibraryAppType("LiveGuest", .fulfilling("Guest"), ["@Instantiated public let service0: Service0", "@Instantiated public let door: Door", "@Received public let pass: Pass"]).source(reversed: false, isInOneModule: false, isSendable: true),
				Loop.root,
			], importing: ["Feature"])]
			let work = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			steps.append(work.recorded.filter { $0.step == .readingFillTrees }.reduce(0) { $0 + $1.elementCount })
		}
		#expect(steps == [138, 238, 438])
	}

	// MARK: Fixtures

	/// The library's loop with the app's type in it, each of the three types with its properties in either order.
	struct Loop: CustomTestStringConvertible {
		enum Place {
			case lazy
			case builder
			case plainLazy
			case plainBuilder

			var declaration: String {
				switch self {
				case .lazy:
					"@Instantiated public let guest: SendableLazilyInstantiated<any Guest>"
				case .builder:
					"@Instantiated(fulfilledByType: \"LiveGuest\") public let guestBuilder: SendableErasedInstantiator<(), any Guest>"
				case .plainLazy:
					"@Instantiated public let guest: LazilyInstantiated<any Guest>"
				case .plainBuilder:
					"@Instantiated(fulfilledByType: \"LiveGuest\") public let guestBuilder: ErasedInstantiator<(), any Guest>"
				}
			}

			/// The expression that opens the place of a `Room`.
			var opening: String {
				switch self {
				case .lazy, .plainLazy:
					"guest.instance"
				case .builder, .plainBuilder:
					"guestBuilder.instantiate()"
				}
			}
		}

		enum Reader {
			/// `LiveGuest` receives `pass` as `Room` forwards it.
			case received
			/// `LiveGuest` renames it under the same label, as the wrapper `AnyPass`, and `Door` receives that.
			case renamed
		}

		let place: Place
		let reader: Reader
		let isOnlyIfAvailable: Bool
		let reversesRoom: Bool
		let reversesDoor: Bool
		let reversesGuest: Bool

		static var renamingInEveryOrder: [Loop] {
			[Place.lazy, .builder].flatMap { place in
				[false, true].flatMap { isOnlyIfAvailable in
					(0..<8).map { order in
						Loop(place: place, reader: .renamed, isOnlyIfAvailable: isOnlyIfAvailable, reversesRoom: order & 1 != 0, reversesDoor: order & 2 != 0, reversesGuest: order & 4 != 0)
					}
				}
			}
		}

		var testDescription: String {
			"\(place), \(reader)\(isOnlyIfAvailable ? ", only if available" : "")\(reversesRoom ? ", Room reversed" : "")\(reversesDoor ? ", Door reversed" : "")\(reversesGuest ? ", LiveGuest reversed" : "")"
		}

		var modules: [ModuleFixture] {
			[feature, SafeDIToolSeamValueForwardedAnewTests.module("App", [guest, Loop.root], importing: ["Feature"])]
		}

		var feature: ModuleFixture {
			SafeDIToolSeamValueForwardedAnewTests.module("Feature", Loop.values + [room, door(isSeam: true)])
		}

		var room: String {
			SafeDIToolSeamValueForwardedAnewTests.type("Room", isSeam: true, ["@Forwarded public let pass: Pass", place.declaration], isReversed: reversesRoom)
		}

		func door(isSeam: Bool) -> String {
			let type = reader == .renamed ? "AnyPass" : "Pass"
			return SafeDIToolSeamValueForwardedAnewTests.type("Door", isSeam: isSeam, [
				"@Instantiated public let roomBuilder: Instantiator<Room>",
				isOnlyIfAvailable ? "@Received(onlyIfAvailable: true) public let pass: \(type)?" : "@Received public let pass: \(type)",
			], isReversed: reversesDoor)
		}

		var guest: String {
			let pass = switch reader {
			case .received:
				isOnlyIfAvailable ? "@Received(onlyIfAvailable: true) public let pass: Pass?" : "@Received public let pass: Pass"
			case .renamed:
				"@Received(fulfilledByDependencyNamed: \"pass\", ofType: Pass.self, erasedToConcreteExistential: true\(isOnlyIfAvailable ? ", onlyIfAvailable: true" : "")) public let pass: AnyPass\(isOnlyIfAvailable ? "?" : "")"
			}
			return LibraryAppType("LiveGuest", .fulfilling("Guest"), ["@Instantiated public let door: Door", pass]).source(reversed: reversesGuest, isInOneModule: false, isSendable: true)
		}

		static let root = seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let roomBuilder: Instantiator<Room>"], conformances: ", @unchecked Sendable")

		static let values = [
			"public protocol Guest: AnyObject, Sendable {}",
			"""
			public final class AnyPass: @unchecked Sendable {
			    public init(_ value: Pass) {
			        self.value = value
			    }

			    public let value: Pass
			}
			""",
			SafeDIToolSeamValueForwardedAnewTests.type("Pass"),
		]
	}

	/// Whether the guests of two rounds of the loop hold the `pass` of their own round.
	private static func guestsOfTwoRounds(_ place: Loop.Place) -> DifferentialValueProbe {
		DifferentialValueProbe("""
		{ () -> [Bool] in
			let firstRoom = Root().roomBuilder.instantiate(Pass())
			let firstGuest = firstRoom.\(place.opening) as! LiveGuest
			let secondRoom = firstGuest.door.roomBuilder.instantiate(Pass())
			let secondGuest = secondRoom.\(place.opening) as! LiveGuest
			func instance(_ pass: Any) -> Pass? { (pass as? AnyPass)?.value ?? pass as? Pass }
			return [instance(firstGuest.pass) === firstRoom.pass, instance(secondGuest.pass) === secondRoom.pass, instance(secondGuest.door.pass) === secondRoom.pass]
		}()
		""")
	}

	private static func type(_ name: String, isSeam: Bool = false, _ declarations: [String] = [], isReversed: Bool = false) -> String {
		seamFixtureType(named: name, isSeam: isSeam, isFinalClass: true, declarations: isReversed ? declarations.reversed() : declarations, conformances: ", @unchecked Sendable")
	}

	private static func module(_ name: String, _ types: [String], importing dependencies: [String] = []) -> ModuleFixture {
		let imports = dependencies.map { "import \($0)\n" }.joined()
		return ModuleFixture(name: name, packageName: "Shop", swiftFileContent: types.map { imports.isEmpty ? $0 : "\(imports)\n\($0)" }, dependencies: dependencies)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects `modules` to generate and compile, and their build to construct the values that `probes` describe as the same
	/// modules do with no type of the library a seam.
	private static func expectSeamBuildsInlineValues(_ modules: [ModuleFixture], probes: [DifferentialValueProbe], filesToDelete: inout [URL], sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		let inlineModules = modules.map { ModuleFixture(name: $0.name, packageName: $0.packageName, swiftFileContent: inlineFixture($0.swiftFileContent), dependencies: $0.dependencies) }
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: probes,
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}
}
