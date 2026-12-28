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

/// The comment a call of `seam`, a seam of `module`, carries under `.moduleInfo`.
private func old412_seamCallComment(seam: String, module: String) -> String {
	MultiModuleIntegration.moduleInfo.seamCallComment(type: seam, declaringModule: module)
}

/// A seam's call made inside a fill whose own fill is the reuse, by name, of a level function of an enclosing call that
/// takes a carried struct: the call takes that struct from a member of its own case, `<call>_<builder>`, on the level of
/// the type that makes the call, nested under the level of the enclosing fill, bound before the calling property's builder
/// function, or at the top of the `@Sendable` function that builds the called seam.
///
/// `Feature` declares `Top`, a seam that calls `SubA` and `SubB`, whose holes `First` and `Second` `Top` passes up. `Middle`'s
/// `Host` calls `Top` and fills `First` with `DefaultFirst`, whose tree calls `SubB` again, and `Second` with `DefaultSecond`,
/// which holds `gadget`, a place `App` fills.
struct Old412SafeDIToolSeamReenteredFillTests: ~Copyable {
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

	// MARK: A place a caller fills inside the fill built again

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsValueOfOneRoute_whenCallerFillsPlaceInsideFillBuiltAgain() async {
		// `DefaultFirst` binds `x` before it calls `SubB` again, and `App` fills `gadget`, inside the fill of `second`, with
		// `DefaultGadget`, which receives `x` only if available: inline, the gadget reads `DefaultFirst`'s `x` on the route
		// through that call and `nil` on `Top`'s own, while the one fill `Middle` generates for `second` reads the outer call's.
		// `Host`'s module records what its visible build rejects, so `App` rejects it too.
		let fixture = Fixture(
			defaultFirstDeclarations: ["@Instantiated let x: X", "@Instantiated let subB: SubB"],
			gadgetDeclarations: ["@Received(onlyIfAvailable: true) let x: X?"],
		)
		await expectBothBuildsThrow(fixture, readerLineInMiddle: 9) { readerLocation, fixtures in
			"""
			\(readerLocation): error: `DefaultGadget` receives `x: X?`, which `DefaultFirst` declares on the path from the builder for `SubA`’s `first: any First` (`first` of `firstBuilder`) to the call by which `DefaultFirst` instantiates `SubB` again (`subB`), but that call passes the builder on as module `Middle` fills it, which cannot hand it `DefaultFirst`’s values. Declare `@Received(onlyIfAvailable: true) let x: X?` on `SubB`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Second` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Middle"]!["DefaultFirst.swift"]):10:5: note: `DefaultFirst` declares `x: X` here.
			"""
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsValueOfOneRoute_whenPlaceWhoseFillBuildsSeamAgainCarriesLabelToo() async {
		// `SubA` binds `x` before `first`, so the place whose fill calls `SubB` again carries `x`, which a fill that builds its
		// seam again and reads it from the caller's scope is rejected for (`fieldOfReenteringPlace`). `DefaultFirst` binds `x`
		// again before that call, nearer the reader inline: both builds report the declaration on the path, which their
		// checks test first.
		let fixture = Fixture(
			subADeclarations: ["@Instantiated let x: X", "@Instantiated let first: any First"],
			defaultFirstDeclarations: ["@Instantiated let x: X", "@Instantiated let subB: SubB"],
			gadgetDeclarations: ["@Received(onlyIfAvailable: true) let x: X?"],
		)
		await expectBothBuildsThrow(fixture, readerLineInMiddle: 9) { readerLocation, fixtures in
			"""
			\(readerLocation): error: `DefaultGadget` receives `x: X?`, which `DefaultFirst` declares on the path from the builder for `SubA`’s `first: any First` (`first` of `firstBuilder`) to the call by which `DefaultFirst` instantiates `SubB` again (`subB`), but that call passes the builder on as module `Middle` fills it, which cannot hand it `DefaultFirst`’s values. Declare `@Received(onlyIfAvailable: true) let x: X?` on `SubB`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Second` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Middle"]!["DefaultFirst.swift"]):10:5: note: `DefaultFirst` declares `x: X` here.
			"""
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsValueOfOneRoute_whenCallBuildsSeamAgainThroughInstantiator() async {
		// `DefaultFirst` builds `SubB` again through an `Instantiator`, after binding `x`.
		let fixture = Fixture(
			defaultFirstDeclarations: ["@Instantiated let x: X", "@Instantiated let subBBuilder: Instantiator<SubB>"],
			gadgetDeclarations: ["@Received(onlyIfAvailable: true) let x: X?"],
		)
		await expectBothBuildsThrow(fixture, readerLineInMiddle: 9) { readerLocation, fixtures in
			"""
			\(readerLocation): error: `DefaultGadget` receives `x: X?`, which `DefaultFirst` declares on the path from the builder for `SubA`’s `first: any First` (`first` of `firstBuilder`) to the call by which `DefaultFirst` instantiates `SubB` again (`subBBuilder`), but that call passes the builder on as module `Middle` fills it, which cannot hand it `DefaultFirst`’s values. Declare `@Received(onlyIfAvailable: true) let x: X?` on `SubB`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Second` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Middle"]!["DefaultFirst.swift"]):10:5: note: `DefaultFirst` declares `x: X` here.
			"""
		}
	}

	// MARK: A place a caller fills inside the fill built again, reading what the re-entering place carries

	// MARK: Level functions of root enums under one builder

	// MARK: Private

	private var filesToDelete: [URL]

	/// The types of a fixture, in the modules that declare them: `Feature` (package `Shop`); `Middle` (package `Mid`), which
	/// depends on it; with `upperTypes`, `Upper` (package `Up`), which depends on both; and `App` (package `Other`), which
	/// depends on every module before it. Each type of the graph conforms to `Sendable` when
	/// `isSendable`. `X` is a final class when `xIsFinalClass`, so the value comparison tells two instances apart.
	struct Fixture {
		init(
			isSendable: Bool = false,
			xIsFinalClass: Bool = false,
			featureTypes: [String] = [],
			subADeclarations: [String] = ["@Instantiated let first: any First"],
			subBDeclarations: [String] = ["@Instantiated let second: any Second"],
			topDeclarations: [String] = ["@Instantiated let subA: SubA", "@Instantiated let subB: SubB"],
			middleTypes: [String] = [],
			defaultFirstDeclarations: [String] = ["@Instantiated let subB: SubB"],
			defaultSecondDeclarations: [String] = ["@Instantiated let gadget: any Gadget"],
			hostDeclarations: [String] = ["@Instantiated let top: Top"],
			gadgetDeclarations: [String] = [],
			upperTypes: [String] = [],
			appTypes: [String] = [],
			rootDeclarations: [String] = ["@Instantiated let host: Host"],
		) {
			upper = upperTypes
			let protocolConformance = isSendable ? ": Sendable" : ""
			let conformance = isSendable ? ", Sendable" : ""
			feature = [
				"public protocol First\(protocolConformance) {}",
				"public protocol Second\(protocolConformance) {}",
				seamFixtureType(named: "X", isFinalClass: xIsFinalClass, declarations: [], conformances: conformance),
				seamFixtureType(named: "Label", declarations: [], conformances: conformance),
				seamFixtureType(named: "SubA", isSeam: true, declarations: subADeclarations, conformances: conformance),
				seamFixtureType(named: "SubB", isSeam: true, declarations: subBDeclarations, conformances: conformance),
				seamFixtureType(named: "Top", isSeam: true, declarations: topDeclarations, conformances: conformance),
			] + featureTypes
			middle = ["public protocol Gadget\(protocolConformance) {}"] + middleTypes + [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultFirst", fulfilling: "First", declarations: defaultFirstDeclarations),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultSecond", fulfilling: "Second", declarations: defaultSecondDeclarations),
				seamFixtureType(named: "Host", isSeam: true, declarations: hostDeclarations),
			]
			app = [SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: gadgetDeclarations)] + appTypes
			root = seamFixtureType(named: "Root", isRoot: true, declarations: rootDeclarations)
		}

		let feature: [String]
		let middle: [String]
		/// The types of `Upper` (package `Up`), between `Middle` and `App`, or none, where the fixture has no such module.
		let upper: [String]
		let app: [String]
		let root: String

		var modules: [ModuleFixture] {
			modules(upperFillsEveryPlace: false)
		}

		/// The same graph with every declaration but the root in one module, so no seam has a hole.
		var visibleModules: [ModuleFixture] {
			SafeDIToolSeamBuilderParameterTests.modules(feature: feature + middle + upper + app, app: [root])
		}

		/// The same graph with `App`'s types in the module beneath `App`, `Middle`, so `Host`'s module fills every place its
		/// call of `Top` leads to, or, where the fixture has `Upper`, `Upper`, whose seams then fill every place `Host`
		/// passes up.
		var hostFillsEveryPlaceModules: [ModuleFixture] {
			upper.isEmpty
				? [
					ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
					ModuleFixture(name: "Middle", packageName: "Mid", swiftFileContent: (middle + app).map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
					ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [root].map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
				]
				: modules(upperFillsEveryPlace: true)
		}

		/// The module beneath `App`, which `hostFillsEveryPlaceModules` moves `App`'s types to.
		var moduleBeneathApp: String {
			upper.isEmpty ? "Middle" : "Upper"
		}

		/// The fixture's modules, with `Upper` where the fixture has it, holding `App`'s types too where
		/// `upperFillsEveryPlace`.
		private func modules(upperFillsEveryPlace: Bool) -> [ModuleFixture] {
			var modules = [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
				ModuleFixture(name: "Middle", packageName: "Mid", swiftFileContent: middle.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			]
			guard !upper.isEmpty else {
				modules.append(ModuleFixture(name: "App", packageName: "Other", swiftFileContent: (app + [root]).map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]))
				return modules
			}
			let upperTypes = upperFillsEveryPlace ? upper + app : upper
			let appTypes = upperFillsEveryPlace ? [root] : app + [root]
			modules.append(ModuleFixture(name: "Upper", packageName: "Up", swiftFileContent: upperTypes.map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]))
			modules.append(ModuleFixture(name: "App", packageName: "Other", swiftFileContent: appTypes.map { "import Feature\nimport Middle\nimport Upper\n\n" + $0 }, dependencies: ["Feature", "Middle", "Upper"]))
			return modules
		}
	}

	/// `text` with `First` and `Second`, and `first` and `second`, in each other's places.
	private static func swappingFirstAndSecond(_ text: String) -> String {
		text
			.replacingOccurrences(of: "First", with: "\u{0}F")
			.replacingOccurrences(of: "first", with: "\u{0}f")
			.replacingOccurrences(of: "Second", with: "First")
			.replacingOccurrences(of: "second", with: "first")
			.replacingOccurrences(of: "\u{0}F", with: "Second")
			.replacingOccurrences(of: "\u{0}f", with: "second")
	}

	/// Expects `generatedFiles` to equal `expected`, recording the files generated when they do not, so a failure shows
	/// the output in full.
	private func expectGeneratedFiles(_ generatedFiles: [String: String]?, _ expected: [String: String], sourceLocation: SourceLocation = #_sourceLocation) {
		#expect(generatedFiles == expected, sourceLocation: sourceLocation)
		if let generatedFiles, generatedFiles != expected {
			Issue.record(Comment(rawValue: generatedFiles.sorted { $0.key < $1.key }.map { "=== \($0.key)\n\($0.value)" }.joined(separator: "\n")), sourceLocation: sourceLocation)
		}
	}

	/// Expects the run of `fixture` to throw what `diagnostics` gives in `App`, which fills a place inside a fill `Host`'s
	/// module generates, and the same in the visible build, where the module beneath `App` (`Middle`, `Host`'s module, or
	/// `Upper`) fills every place: the error is at the reader, in `readerFile`, at `readerLineInMiddle` in `Middle`, a line
	/// further down in a module whose files import one more module, and two in one whose files import two more.
	private mutating func expectBothBuildsThrow(
		_ fixture: Fixture,
		readerFile: String = "DefaultGadget.swift",
		readerLineInMiddle: Int,
		diagnostics: (_ readerLocation: String, _ fixtures: [String: FixturePaths]) -> String,
		sourceLocation: SourceLocation = #_sourceLocation,
	) async {
		let upperImportCount = fixture.upper.isEmpty ? 0 : 1
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			diagnostics("\(fixtures["App"]![readerFile]):\(readerLineInMiddle + 1 + upperImportCount):5", fixtures)
		}, sourceLocation: sourceLocation) {
			try await executeSafeDIToolMultiModuleTest(modules: fixture.modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		await assertThrowsMultiModuleError(inModule: fixture.moduleBeneathApp, diagnostics: { fixtures in
			diagnostics("\(fixtures[fixture.moduleBeneathApp]![readerFile]):\(readerLineInMiddle + upperImportCount):5", fixtures)
		}, sourceLocation: sourceLocation) {
			try await executeSafeDIToolMultiModuleTest(modules: fixture.hostFillsEveryPlaceModules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	/// Expects the values `output`, the run of `fixture`, builds for `Root` to equal those of the same graph in one module,
	/// calling each instantiator that forwards a value of a type of `samples` with that sample.
	private mutating func expectValuesEqualVisibleBuild(_ output: MultiModuleTestOutput, _ fixture: Fixture, samples: [DifferentialValueSample] = [], sourceLocation: SourceLocation = #_sourceLocation) async throws {
		guard compileVerificationIsEnabled else { return }
		let visibleOutput = try await executeSafeDIToolMultiModuleTest(modules: fixture.visibleModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		guard let comparison = try await DifferentialValueOracle.compare(
			feature: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: output, modules: fixture.modules),
			knownRight: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: visibleOutput, modules: fixture.visibleModules),
			probes: [DifferentialValueProbe("Root()")],
			samples: samples,
			filesToDelete: &filesToDelete,
		) else { return }
		for difference in comparison.differences {
			Issue.record("The seam builds other values than the visible build for \(difference)\n\(comparison.report)", sourceLocation: sourceLocation)
		}
	}
}
