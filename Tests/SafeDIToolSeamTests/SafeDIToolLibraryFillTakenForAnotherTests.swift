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
/// Inside the fill of one study's place stands another study that passes the same place up again, for the next round. A
/// `Shade` that no later round is handed is an error, whether each fill needs a level of its own or one level serves both.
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

	@Test(arguments: OneLevelForBothFills.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenOneLevelWouldServeBothFills(shape: OneLevelForBothFills, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			switch shape {
			case .fillBehindSendableInstantiator:
				"""
				\(fixtures["App"]!["App.swift"]):9:2: error: `Pane` receives `lamp: Lamp?`, which `Study3` builds where it calls `Study2`, but `Study3` passes the builder for `Study2`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it `Study3`’s values. Declare `@Received(onlyIfAvailable: true) let lamp: Lamp?` on `Study2`, so SafeDI hands it to the builder, or move the type that fulfills `Window`, and the types it instantiates, to module `Study3s` or a module that `Study3s` lists among its SafeDI dependencies, so `Study3` fills the builder itself.
				\(fixtures["Study3s"]!["Study3s.swift"]):\(reversed ? 7 : 8):2: note: `Study3` declares `lamp: Lamp` here.
				"""
			case .fillOfItself:
				"""
				\(fixtures["App"]!["App.swift"]):8:2: error: `Pane` receives `lamp: Lamp?`, which `Study2` builds where it calls `Study1`, but `Study2` passes the builder for `Study1`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it `Study2`’s values. Declare `@Received(onlyIfAvailable: true) let lamp: Lamp?` on `Study1`, so SafeDI hands it to the builder, or move the type that fulfills `Window`, and the types it instantiates, to module `Study2s` or a module that `Study2s` lists among its SafeDI dependencies, so `Study2` fills the builder itself.
				\(fixtures["Study2s"]!["Study2s.swift"]):\(reversed ? 6 : 7):2: note: `Study2` declares `lamp: Lamp` here.
				"""
			case .placeBeneathStudiesThatFillPlaces:
				"""
				\(fixtures["App"]!["App.swift"]):9:2: error: `Pane` receives `lamp: Lamp?`, which `Study3` builds where it calls `Study1`, but `Study3` passes the builder for `Study1`’s `study2Builder: ErasedInstantiator<(), any Room2>` (`study2Builder` of `study2_Room2Builder`) on from its own caller, which cannot hand it `Study3`’s values. Declare `@Received(onlyIfAvailable: true) let lamp: Lamp?` on `Study1`, so SafeDI hands it to the builder, or move the type that fulfills `Study2`, and the types it instantiates, to module `Study3s` or a module that `Study3s` lists among its SafeDI dependencies, so `Study3` fills the builder itself.
				\(fixtures["Study3s"]!["Study3s.swift"]):7:2: note: `Study3` declares `lamp: Lamp` here.
				"""
			}
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: shape.ring.app.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Apps

	enum OneLevelForBothFills: CaseIterable {
		/// `Study2` fills the place of `Study1` with itself, and hands that round its own level.
		case fillOfItself
		/// The level of a place behind a `Sendable` instantiator holds nothing of the fill round it.
		case fillBehindSendableInstantiator
		/// The `Frame` stands only beneath studies that fill places.
		case placeBeneathStudiesThatFillPlaces

		var ring: Ring {
			switch self {
			case .fillOfItself:
				Ring(name: "fill-of-itself", count: 2, windowsAt: [1], lampAt: 2)
			case .fillBehindSendableInstantiator:
				Ring(name: "fill-behind-sendable-instantiator", count: 3, windowsAt: [2], lampAt: 3, sendableAt: [1], entries: [2])
			case .placeBeneathStudiesThatFillPlaces:
				Ring(name: "place-beneath-studies-that-fill-places", count: 3, windowsAt: [2, 3], requiredWindowsAt: [3], lampAt: 3, modulesSeen: [3: [1]], isLodgeBeneath: false)
			}
		}
	}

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
