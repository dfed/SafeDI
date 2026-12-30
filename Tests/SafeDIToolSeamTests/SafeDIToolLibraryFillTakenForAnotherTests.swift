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

/// `Study1` to `StudyN` open one another in a ring, each a library type of a module of its own that sees those before it. `Lodge`
/// opens the ring, `Porch` holds the `Lodge`, and `Frame` fills the `Window` of a study in the module of the `Porch`. The `Frame`
/// has a place of its own, the `Shade`, which only the app fills.
///
/// Inside the fill of one study's place stands another study that passes the same place up again, for the next round. SafeDI 2.4.6
/// took the two fills for one. Where each needs a level of its own, the module of the `Porch` didn’t compile, so a `Shade` that no
/// later round is handed is an error. Where one level serves both, SafeDI 2.4.6 built the app with a `Shade` that is `nil`, which it
/// stays.
struct SafeDIToolLibraryFillTakenForAnotherTests: ~Copyable {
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
	mutating func generate_throwsFillFinding_whenInnerStudyPassesPlaceUpThroughFill(reversed: Bool) async {
		let modules = Ring.passingUpThroughFill.app.modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "public let lamp: Lamp?", in: "App", of: modules)):2: error: `Pane` receives `lamp: Lamp?`, which `Study1` builds above `Study3`’s call of `Study2`, but `Study3` passes the builder for `Study2`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received(onlyIfAvailable: true) let lamp: Lamp?` on `Study2`, so SafeDI hands it to the builder, or move the type that fulfills `Window`, and the types it instantiates, to module `Study3s` or a module that `Study3s` lists among its SafeDI dependencies, so `Study3` fills the builder itself.
			\(fixtures["Study1s"]!.compilerPath(of: "Study1s.swift")):\(Self.line(of: "public let lamp: Lamp", in: "Study1s", of: modules)):2: note: `Study1` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The first study opened opens the next one through a `Sendable` instantiator.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenInnerStudyPassesPlaceUpThroughFillInSendableFunction(reversed: Bool) async {
		let modules = Ring.passingUpThroughFillInSendableFunction.app.modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "public let lamp: Lamp?", in: "App", of: modules)):2: error: `Pane` receives `lamp: Lamp?`, which `Study3` builds where it calls `Study2`, but `Study3` passes the builder for `Study2`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it `Study3`’s values. Declare `@Received(onlyIfAvailable: true) let lamp: Lamp?` on `Study2`, so SafeDI hands it to the builder, or move the type that fulfills `Window`, and the types it instantiates, to module `Study3s` or a module that `Study3s` lists among its SafeDI dependencies, so `Study3` fills the builder itself.
			\(fixtures["Study3s"]!.compilerPath(of: "Study3s.swift")):\(Self.line(of: "public let lamp: Lamp", in: "Study3s", of: modules)):2: note: `Study3` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The `Lodge` opens both studies. The second one passes the place of the first up as it is, and the module of the `Porch` passes the
	/// `Shade` beneath it up.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenPlacePassedUpIsFilledWithPlaceBeneath(reversed: Bool) async {
		let modules = Ring.passingUpPlaceWithPlaceBeneath.app.modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "[(any Shade).self]", in: "App", of: modules)):1: error: SafeDI cannot hand every `Frame` in `Porch`’s dependency tree what the caller of `Porch` builds for `shade: (any Shade)?`: the tree builds `Frame` again in a dependency loop, where nothing on the way round hands it on. To fix this, declare an @Instantiable type that fulfills `Shade` in module `Porches` or a module it lists among its SafeDI dependencies, so `Porch`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Study2` receives the `Lamp`, as the error advises, so each round's `Pane` gets the lamp of its own round.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRoundItsLamp_whenInnerStudyReceivesLampAsErrorAdvises(reversed: Bool) async throws {
		var ring = Ring.passingUpThroughFill
		ring.studiesReceivingLamp = [2]
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: "\(ring)-receiving-lamp",
			modules: ring.app.modules(reversed: reversed),
			oneModule: ring.app.oneModule(reversed: reversed),
			probe: """
			{
				var study = Root().porch.lodge.study1Builder.instantiate() as! Study1
				var isLampOfRound = [Bool]()
				for _ in 1...4 {
					let inner = study.study2Builder.instantiate() as! Study2
					isLampOfRound += [study.window, inner.window].map { (($0 as? Frame)?.shade as? Pane)?.lamp === study.lamp }
					study = (inner.study3Builder.instantiate() as! Study3).study1Builder.instantiate() as! Study1
				}
				return isLampOfRound
			}()
			""",
			filesToDelete: &files,
		)
	}

	/// SafeDI 2.4.6 built each of these apps with a `Shade` that is `nil`.
	@Test(arguments: Ring.allBuiltBefore, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceNil_whenOneLevelServedBothFillsBefore(ring: Ring, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		let study = try #require(ring.windowsAt.min())
		var way = "Root().porch.lodge"
		for index in ring.entries[0]...study {
			way = "(\(way).study\(index)Builder.instantiate() as! Study\(index))"
		}
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: "\(ring)",
			modules: ring.app.modules(reversed: reversed),
			oneModule: ring.app.oneModule(reversed: reversed),
			probe: "[true, false]",
			splitProbe: "{ let frame = \(way).window as? Frame; return [frame != nil, frame?.shade != nil] }()",
			filesToDelete: &files,
		)
	}

	/// Each study adds the steps of its own places, however many stand round it.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForFillsTakenForOthersInLineWithStudies() async throws {
		var steps = [Int]()
		for count in [4, 8, 16] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			var ring = Ring.passingUpThroughFill
			ring.count = count
			await #expect(throws: (any Error).self) {
				try await GenerationWork.$observer.withValue(work.observer) {
					try await executeSafeDIToolMultiModuleTest(modules: ring.app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
				}
			}
			steps.append(work.recorded.reduce(0) { $1.step == .findingLoopsRefusedBefore ? $0 + $1.elementCount : $0 })
		}
		// The advice that the error gives is tried on trees built once more, which looks for the loops again.
		#expect(steps == [969, 1_493, 2_541])
||||||| ed8b4733d9
		#expect(steps == [465, 733, 1_269])
	}

	// MARK: Apps

	struct Ring: CustomTestStringConvertible {
		let name: String
		var count: Int
		var windowsAt: Set<Int>
		/// Those whose `Window` is required.
		var requiredWindowsAt = Set<Int>()
		var lampAt: Int?
		var studiesReceivingLamp = Set<Int>()
		/// Those that open the next one through a `Sendable` instantiator.
		var sendableAt = Set<Int>()
		/// The studies that the `Lodge` opens.
		var entries = [1]
		/// The modules that each study's module sees, or `nil` for all before it.
		var modulesSeen: [Int: [Int]]?
		/// Whether the `Lodge` is a library type of the module beneath the studies.
		var isLodgeBeneath = true
		var isLampRead = true

		static let passingUpThroughFill = Ring(name: "through-fill", count: 3, windowsAt: [1, 2], lampAt: 1)
		static let passingUpThroughFillInSendableFunction = Ring(name: "through-fill-in-sendable-function", count: 3, windowsAt: [2], lampAt: 3, sendableAt: [2], entries: [2])
		static let passingUpPlaceWithPlaceBeneath = Ring(name: "with-place-beneath", count: 2, windowsAt: [1], entries: [2, 1], isLodgeBeneath: false, isLampRead: false)

		static let allBuiltBefore = [
			// `Study2` fills the place of `Study1` with itself, and hands that round its own level.
			Ring(name: "fill-of-itself", count: 2, windowsAt: [1], lampAt: 2),
			// The level of a place behind a `Sendable` instantiator holds nothing of the fill round it.
			Ring(name: "fill-behind-sendable-instantiator", count: 3, windowsAt: [2], lampAt: 3, sendableAt: [1], entries: [2]),
			// The `Frame` stands only beneath studies that fill places, where SafeDI 2.4.6 asked for no `Shade`.
			Ring(name: "place-beneath-studies-that-fill-places", count: 3, windowsAt: [2, 3], requiredWindowsAt: [3], lampAt: 3, modulesSeen: [3: [1]], isLodgeBeneath: false),
		]

		var testDescription: String {
			name
		}

		var app: LibraryOwnTreeApp {
			let lodge = Self.type("Lodge", isLodgeBeneath ? "generateDependencyTree: true" : "", holding: entries.map { opening($0) })
			let studies = (1...count).map(moduleOfStudy)
			let seenByPorch = ["Base"] + studies.map(\.name)
			let protocols = ["Window", "Shade"] + (1...count).map { "Room\($0)" }
			let base: Module = ("Base", [], protocols.map { "public protocol \($0): Sendable {}" } + [Self.type("Lamp", holding: [])] + (isLodgeBeneath ? [lodge] : []))
			let porches: Module = ("Porches", seenByPorch, (isLodgeBeneath ? [] : [lodge]) + [
				Self.type("Porch", "generateDependencyTree: true", holding: ["@Instantiated public let lodge: Lodge"]),
				Self.type("Frame", "fulfillingAdditionalTypes: [(any Window).self]", conformingTo: "Window", holding: ["@Instantiated(onlyIfAvailable: true) public let shade: (any Shade)?"]),
			])
			let app: Module = ("App", seenByPorch + ["Porches"], [
				Self.type("Pane", "fulfillingAdditionalTypes: [(any Shade).self]", conformingTo: "Shade", holding: isLampRead ? ["@Received(onlyIfAvailable: true) public let lamp: Lamp?"] : []),
				Self.type("Root", "isRoot: true", holding: ["@Instantiated public let porch: Porch"]),
			])
			let modules = [base] + studies + [porches, app]
			let text = modules.flatMap { module in
				["// module: \(module.name) package: Town"] + module.imports.map { "import \($0)" } + module.declarations
			}.joined(separator: "\n")
			var treeApp = LibraryOwnTreeApp(name: "fill-taken-for-another-\(name)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
			treeApp.dependsOnlyOnImports = true
			return treeApp
		}

		private typealias Module = (name: String, imports: [String], declarations: [String])

		private func moduleOfStudy(_ index: Int) -> Module {
			var properties = [opening(index % count + 1, isSendable: sendableAt.contains(index))]
			if index == lampAt {
				properties.append("@Instantiated public let lamp: Lamp")
			} else if studiesReceivingLamp.contains(index) {
				properties.append("@Received(onlyIfAvailable: true) public let lamp: Lamp?")
			}
			if requiredWindowsAt.contains(index) {
				properties.append("@Instantiated public let window: any Window")
			} else if windowsAt.contains(index) {
				properties.append("@Instantiated(onlyIfAvailable: true) public let window: (any Window)?")
			}
			let studiesSeen = modulesSeen.map { $0[index] ?? [] } ?? Array(1..<index)
			return ("Study\(index)s", ["Base"] + studiesSeen.map { "Study\($0)s" }, [
				Self.type("Study\(index)", "generateDependencyTree: true, fulfillingAdditionalTypes: [(any Room\(index)).self]", conformingTo: "Room\(index)", holding: properties),
			])
		}

		private func opening(_ index: Int, isSendable: Bool = false) -> String {
			"@Instantiated(fulfilledByType: \"Study\(index)\") public let study\(index)Builder: \(isSendable ? "Sendable" : "")ErasedInstantiator<(), any Room\(index)>"
		}

		private static func type(_ name: String, _ arguments: String = "", conformingTo protocolName: String = "", holding declarations: [String]) -> String {
			let properties = declarations.map { $0.split(separator: " let ", maxSplits: 1)[1].split(separator: ": ", maxSplits: 1) }
			return """
			@Instantiable\(arguments.isEmpty ? "" : "(\(arguments))")
			public final class \(name): Instantiable\(protocolName.isEmpty ? "" : ", \(protocolName)"), @unchecked Sendable {
				public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
			\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
			}
			"""
		}
	}

	/// The number of the first line of `moduleName`’s file that holds `declaration`.
	private static func line(of declaration: String, in moduleName: String, of modules: [ModuleFixture]) -> Int {
		let content = modules.first { $0.name == moduleName }!.swiftFileContentByFilePath["\(moduleName).swift"]!
		return content.split(separator: "\n", omittingEmptySubsequences: false).firstIndex { $0.contains(declaration) }! + 1
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
