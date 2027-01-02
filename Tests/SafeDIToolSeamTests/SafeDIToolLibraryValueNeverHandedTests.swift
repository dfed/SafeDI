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

/// `Block` opens a `House` with a `Lamp`, and `House`, a library type of another module, opens the `Room` with the `Window` and
/// holds a `Porch` of its own, both in `@Sendable` functions. `Street`, a third library type, calls `Block`, and the app’s `Pane`
/// fills both places. `Room` receives no `Lamp`, so its place is an error for a `Pane` that requires one. For a `Pane` that would only like one,
/// or that could take the root’s own, the window would stay `nil`, which is an error too.
struct SafeDIToolLibraryValueNeverHandedTests: ~Copyable {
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

	@Test(arguments: LampReader.allRequiring, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenFillOfAnotherPlaceRequiresValueNeverHandedBefore(reader: LampReader, reversed: Bool) async {
		let modules = Self.app(reader).modules(reversed: reversed)
		let module = reader == .paneInLibraryTown ? "Towns" : "App"
		let (type, declaration) = switch reader {
		case .paneInLibraryTown, .paneBeneathHall, .pane: ("Pane", "@Received public let lamp: Lamp")
		case .typeBeneathPane: ("Shade", "@Received public let lamp: Lamp")
		case .paneUnderAnotherName: ("Pane", "@Received(fulfilledByDependencyNamed: \"lamp\", ofType: Lamp.self) public let light: Lamp")
		case .paneOnlyIfAvailable, .rootDeclaringLamp: ("", "")
		}
		let movedTypes = reader == .typeBeneathPane ? "`Pane` and the types it instantiates" : "`Pane`"
		await assertThrowsMultiModuleError(inModule: module, diagnostics: { fixtures in
			"""
			\(fixtures[module]!.compilerPath(of: "\(module).swift")):\(Self.line(of: declaration, in: module, of: modules)):2: error: `\(type)` receives `lamp: Lamp`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or move \(movedTypes) to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street` fills the builder itself.
			\(fixtures["Houses"]!.compilerPath(of: "Houses.swift")):\(Self.line(of: "@Forwarded public let lamp: Lamp", in: "Houses", of: modules)):2: note: `House` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// SafeDI 2.4.6 built these apps and left the window out without a word, in both orders: the lamp isn’t required, or its name led to
	/// the root’s own lamp. One module gives the window.
	@Test(arguments: [LampReader.paneOnlyIfAvailable, .rootDeclaringLamp], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenPlaceWouldStayNilAsItDidBefore(reader: LampReader, reversed: Bool) async {
		let modules = Self.app(reader).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["Rooms"]!.compilerPath(of: "Rooms.swift")):\(Self.line(of: "public let window: (any Window)?", in: "Rooms", of: modules)):2: error: SafeDI cannot build `window: (any Window)?` of `Room` everywhere: on some way to `Room` through a library type of another module, it would be `nil`, although `Pane` fulfills it. One way to fix this is to move `Pane` to module `Houses`, so that the code of that module builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The way out that the error of `generate_throwsError_whenPlaceWouldStayNilAsItDidBefore` names gives the window, as one module does.
	@Test(arguments: [LampReader.paneOnlyIfAvailable, .rootDeclaringLamp], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlace_whenTypeMovesToModuleThatErrorNames(reader: LampReader, reversed: Bool) async throws {
		let app = Self.app(reader, paneModule: "Houses")
		var files = [URL]()
		defer { filesToDelete += files }
		let house = "(Root().street.block.houseBuilder.instantiate(Lamp()) as! House)"
		let probe = "[(\(house).porchBuilder.instantiate() as! Pane).lamp as Lamp? != nil, (\(house).roomBuilder.instantiate() as! Room).window != nil]"
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: probe,
			filesToDelete: &files,
		)
	}

	/// Each type beneath `Pane`, and each place of `House`, is looked at once for the lamp, not once for each of the other.
	/// The error says to declare a receive, so `House` is looked at once more with it declared.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesNeverHandedInLineWithTypesAndPlaces_whenManyTypesStandBeneathWhatFillsManyPlaces() async throws {
		var steps = [[Int]]()
		for shadeCount in [4, 8, 16] {
			var stepsOfShades = [Int]()
			for porchCount in [4, 8, 16] {
				let work = GenerationWorkTotals()
				var files = [URL]()
				defer { filesToDelete += files }
				let modules = Self.app(.typeBeneathPane, shadeCount: shadeCount, porchCount: porchCount).modules(reversed: false)
				await #expect(throws: (any Error).self) {
					try await GenerationWork.$observer.withValue(work.observer) {
						try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
					}
				}
				stepsOfShades.append(work.recorded.reduce(0) { [.findingPlacesAskedForBefore, .findingPlacesLeftNil].contains($1.step) ? $0 + $1.elementCount : $0 })
			}
			steps.append(stepsOfShades)
		}
		#expect(steps == [[546, 778, 1_242], [590, 822, 1_286], [678, 910, 1_374]])
	}

	// MARK: Apps

	/// Which type reads the lamp.
	enum LampReader: String, CustomTestStringConvertible {
		case pane
		case paneInLibraryTown
		case paneUnderAnotherName
		/// `House` opens a `Hall` whose `Stoop` holds the porch.
		case paneBeneathHall
		/// `Pane` builds a `Shade` that receives the lamp.
		case typeBeneathPane
		case paneOnlyIfAvailable
		/// `Pane`, and the root makes a lamp too.
		case rootDeclaringLamp

		static let allRequiring = [LampReader.pane, .paneInLibraryTown, .paneBeneathHall, .paneUnderAnotherName, .typeBeneathPane]

		var testDescription: String {
			rawValue
		}
	}

	private static func app(_ reader: LampReader, shadeCount: Int = 1, porchCount: Int = 1, paneModule: String = "App") -> LibraryOwnTreeApp {
		let street = "@Instantiated public let street: Street"
		let fulfilled = "fulfillingAdditionalTypes: [(any Window).self, (any Porch).self]"
		let pane = switch reader {
		case .pane, .paneInLibraryTown, .paneBeneathHall, .rootDeclaringLamp:
			type("Pane", fulfilled, conformingTo: "Window, Porch", holding: ["@Received public let lamp: Lamp"])
		case .paneUnderAnotherName:
			type("Pane", fulfilled, conformingTo: "Window, Porch", holding: ["@Received(fulfilledByDependencyNamed: \"lamp\", ofType: Lamp.self) public let light: Lamp"])
		case .typeBeneathPane:
			((1..<shadeCount).map { type("Shade\($0)", holding: ["@Instantiated public let shade: \($0 + 1 == shadeCount ? "Shade" : "Shade\($0 + 1)")"]) } + [
				type("Shade", holding: ["@Received public let lamp: Lamp"]),
				type("Pane", fulfilled, conformingTo: "Window, Porch", holding: ["@Instantiated public let shade: \(shadeCount == 1 ? "Shade" : "Shade1")"]),
			]).joined(separator: "\n")
		case .paneOnlyIfAvailable:
			type("Pane", fulfilled, conformingTo: "Window, Porch", holding: ["@Received(onlyIfAvailable: true) public let lamp: Lamp?"])
		}
		var modules: [(name: String, declarations: [String])] = [
			("Plans", [
				["Window", "Home", "Den", "Porch"].map { "public protocol \($0): Sendable {}" }.joined(separator: "\n"),
				type("Lamp", holding: []),
				type("Block", "generateDependencyTree: true", holding: ["@Instantiated(fulfilledByType: \"House\") public let houseBuilder: ErasedInstantiator<Lamp, any Home>"]),
			]),
			("Houses", (reader == .paneBeneathHall ? [
				type("Hall", holding: ["@Instantiated public let stoop: Stoop"]),
				type("Stoop", holding: ["@Instantiated public let porch: any Porch"]),
			] : []) + (paneModule == "Houses" ? [pane] : []) + [
				type("House", "generateDependencyTree: true, fulfillingAdditionalTypes: [(any Home).self]", conformingTo: "Home", holding: [
					"@Instantiated(fulfilledByType: \"Room\") public let roomBuilder: SendableErasedInstantiator<(), any Den>",
				] + (1...porchCount).map { index in
					reader == .paneBeneathHall
						? "@Instantiated public let hallBuilder: SendableInstantiator<Hall>"
						: "@Instantiated(fulfilledByType: \"Pane\") public let porchBuilder\(index == 1 ? "" : "\(index)"): SendableErasedInstantiator<(), any Porch>"
				} + [
					"@Forwarded public let lamp: Lamp",
				]),
			]),
			("Rooms", [
				type("Room", "generateDependencyTree: true, fulfillingAdditionalTypes: [(any Den).self]", conformingTo: "Den", holding: ["@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"]),
			]),
			("Streets", [type("Street", "generateDependencyTree: true", holding: ["@Instantiated public let block: Block"])]),
		]
		if reader == .paneInLibraryTown {
			modules.append(("Towns", [pane, type("Town", "generateDependencyTree: true", holding: [street])]))
			modules.append(("App", [type("Root", "isRoot: true", holding: ["@Instantiated public let town: Town"])]))
		} else {
			modules.append(("App", (paneModule == "App" ? [pane] : []) + [type("Root", "isRoot: true", holding: (reader == .rootDeclaringLamp ? ["@Instantiated public let lamp: Lamp"] : []) + [street])]))
		}
		let text = modules.enumerated().flatMap { index, module in
			["// module: \(module.name) package: Town"] + modules.prefix(index).map { "import \($0.name)" } + module.declarations
		}.joined(separator: "\n")
		return LibraryOwnTreeApp(name: "value-never-handed-\(reader.rawValue)-\(paneModule)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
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
