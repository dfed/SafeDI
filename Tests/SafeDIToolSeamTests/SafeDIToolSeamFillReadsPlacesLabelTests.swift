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

/// A type that fills a library’s place and reads, only if available, a value of the place’s own label. The library declares
/// that value nearer than the app does, and is still building it, so the type reads `nil` there and never the app’s value of
/// the label.
struct SafeDIToolSeamFillReadsPlacesLabelTests: ~Copyable {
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

	/// The app builds a type that also fills the library’s place under the place’s own label, and reads the library type
	/// there. It waits on the library type, whichever of the two the root declares first.
	@Test(arguments: ["any Gone", "(any Gone)?", "LazilyInstantiated<any Gone>"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsRootsValueTheLibraryType_whenRootsValueHasTheLabelOfThePlaceItsTypeFills(place: String, isReversed: Bool) async throws {
		try await expectSeamBuildsInlineValues(
			placeDeclaration: "@Instantiated\(place.hasSuffix("?") ? "(onlyIfAvailable: true)" : "") public let gone: \(place)",
			isReversed: isReversed,
		)
	}

	/// Under another label the type does read the app’s value in the library’s place, so the root builds that value first.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheRootsValue_whenPlaceHasAnotherLabel(isReversed: Bool) async throws {
		try await expectSeamBuildsInlineValues(placeDeclaration: "@Instantiated public let other: any Gone", isReversed: isReversed)
	}

	/// A mock of the root calls the library type’s public mock, as only the library can call the initializer.
	@Test(arguments: ["any Gone", "(any Gone)?", "LazilyInstantiated<any Gone>"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsRootsValueTheLibraryType_whenRootsValueHasTheLabelOfThePlaceItsTypeFills(place: String, isReversed: Bool) async throws {
		try await expectSeamBuildsInlineValues(
			placeDeclaration: "@Instantiated\(place.hasSuffix("?") ? "(onlyIfAvailable: true)" : "") public let gone: \(place)",
			isReversed: isReversed,
			isMock: true,
		)
	}

	/// The app fills a place of one label in a library type and in the library type that one builds.
	@Test(arguments: ["any Gone", "(any Gone)?", "LazilyInstantiated<any Gone>"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenAppFillsPlaceOfOneLabelInLibraryTypeAndInLibraryTypeItBuilds(place: String, isReversed: Bool) async throws {
		try await expectInlineValues(place: place, isReversed: isReversed, isMock: false)
	}

	/// The mock’s call of the outer library type’s public mock fills both places, each in a function of its own, so neither
	/// may read what the other builds.
	@Test(arguments: ["any Gone", "(any Gone)?", "LazilyInstantiated<any Gone>"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsInlineValues_whenAppFillsPlaceOfOneLabelInLibraryTypeAndInLibraryTypeItBuilds(place: String, isReversed: Bool) async throws {
		try await expectInlineValues(place: place, isReversed: isReversed, isMock: true)
	}

	/// The label is that of the inner library type’s place alone, and what reads it fills another place, in the outer one.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_buildsInlineValues_whenFillOfOuterPlaceReadsLabelOfPlaceInLibraryTypeBuiltThere(isMock: Bool, isReversed: Bool) async throws {
		try await expectInlineValues(outerPlace: "other: any Other", isReversed: isReversed, isMock: isMock)
	}

	/// The root’s value of the label is of another type, which reads nothing and which nothing connects with the places. Handing it to a type that
	/// fills a place compiles, so only the values tell.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_buildsInlineValues_whenRootsValueOfThePlacesLabelIsOfAnotherType(isMock: Bool, isReversed: Bool) async throws {
		try await expectInlineValues(place: "(any Gone)?", rootsValueIsOfAnotherType: true, isReversed: isReversed, isMock: isMock)
	}

	/// The same where the read stands further from the root, or what declares the values isn’t the root itself.
	@Test(arguments: FurtherWay.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenTheReadOfThePlacesLabelIsFurtherAway(way: FurtherWay, isReversed: Bool) async throws {
		try await expectInlineValues(way, isReversed: isReversed, isMock: false)
	}

	@Test(arguments: FurtherWay.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsInlineValues_whenTheReadOfThePlacesLabelIsFurtherAway(way: FurtherWay, isReversed: Bool) async throws {
		try await expectInlineValues(way, isReversed: isReversed, isMock: true)
	}

	/// The mock builds the library type first, whichever the root declares first, so its overrides are in that order too.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesOverridesInTheOrderItBuilds_whenRootsValueHasTheLabelOfThePlaceItsTypeFills(isReversed: Bool) async throws {
		let modules = Self.modules(.fillAsRootsValue, isReversed: isReversed, isMock: true) { Self.withPublicMock($0) }
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		let overrides = try #require(output.modules["App"]?.generatedFiles["App.swift"]?.components(separatedBy: "struct SafeDIOverrides {").last?.components(separatedBy: ") {").first)
		#expect(overrides.components(separatedBy: "\n").compactMap { $0.contains(": ") ? $0.components(separatedBy: ":").first?.trimmingCharacters(in: .whitespaces) : nil } == ["screen", "gone"])
	}

	// MARK: FurtherWay

	/// Where the type that reads the place’s label stands, and what declares the app’s value of it.
	enum FurtherWay: CaseIterable {
		case fillAsRootsValue
		/// The library type has a second place, and what fills either builds the type that reads the label. The library type declares
		/// the label’s place first: beneath a place declared before it, the read is refused.
		case readerBeneathTwoPlaces
		/// The same with both places of one protocol, so that one type fills them.
		case readerBeneathTwoPlacesOfOneType
		/// The library type has a second place, whose type opens the library type again.
		case loopThroughSecondPlace
		/// The type that opens the library type again builds the reader too.
		case readerBeneathTwoPlacesWithLoop
		/// A type that the filling type builds reads the values.
		case readByBuiltType
		/// Another module’s library type calls the library type.
		case beneathTwoLibraries
		/// Another module’s library type declares the value, and what fills a place of its own reads it.
		case libraryIsTheCaller
		/// What fills the library type’s one place calls another library type, whose place has the label.
		case callInsideFill
		/// The root holds its value lazily.
		case lazyRootsValue
		/// The library type opens a type of its own that holds the place and opens the library type again.
		case laterRoundOfLibrarysLoop
		/// The root holds a builder of the library type, whose place and the root’s value are only there if available.
		case builderOfLibraryType
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private mutating func expectInlineValues(_ way: FurtherWay, isReversed: Bool, isMock: Bool, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let probedPaths = switch way {
		case .fillAsRootsValue, .readByBuiltType, .beneathTwoLibraries, .libraryIsTheCaller, .callInsideFill: [""]
		case .readerBeneathTwoPlaces, .readerBeneathTwoPlacesOfOneType: [""]
		case .loopThroughSecondPlace, .readerBeneathTwoPlacesWithLoop: ["", ".screen.nextRound", ".screen.nextRound.nextRound"]
		case .lazyRootsValue: ["", ".gone.instance"]
		case .laterRoundOfLibrarysLoop: ["", ".screen.rowBuilder.instantiate()", ".screen.rowBuilder.instantiate().screenBuilder.instantiate().rowBuilder.instantiate()"]
		case .builderOfLibraryType: ["", ".screenBuilder.instantiate()"]
		}
		try await expectInlineValues(isMock: isMock, probedPaths: probedPaths, sourceLocation: sourceLocation) { libraryType in
			Self.modules(way, isReversed: isReversed, isMock: isMock, libraryType: libraryType)
		}
	}

	/// The modules of `way`, each library type’s source as `libraryType` makes it.
	private static func modules(_ way: FurtherWay, isReversed: Bool, isMock: Bool, libraryType: (String) -> String) -> [ModuleFixture] {
		func inOrder(_ declarations: [String]) -> [String] {
			isReversed ? declarations.reversed() : declarations
		}
		func plainType(_ name: String, _ declarations: [String]) -> String {
			seamFixtureType(named: name, isFinalClass: true, declarations: inOrder(declarations))
		}
		func library(_ name: String, _ declarations: [String], keepsOrder: Bool = false) -> String {
			libraryType(seamFixtureType(named: name, isSeam: true, isFinalClass: true, declarations: keepsOrder ? declarations : inOrder(declarations)))
		}
		func filling(_ protocolName: String, _ declarations: [String]) -> String {
			LibraryAppType("Real\(protocolName)", .fulfilling(protocolName), declarations).source(reversed: false, isInOneModule: false, isSendable: false)
		}
		func root(_ declarations: [String]) -> String {
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: inOrder(declarations))
				.replacingOccurrences(of: "(isRoot: true)", with: isMock ? "(generateMock: true)" : "(isRoot: true)")
		}
		let screen = "@Instantiated public let screen: Screen"
		let gone = "@Instantiated public let gone: any Gone"
		let goneIfAvailable = "@Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?"
		let readsGone = "@Received(onlyIfAvailable: true) public let gone: (any Gone)?"
		let reads = ["@Received(onlyIfAvailable: true) public let screen: Screen?", readsGone]
		let other = "@Instantiated public let other: any Other"
		let reader = "@Instantiated public let reader: Reader"
		let opensScreen = "@Instantiated public let screenBuilder: Instantiator<Screen>"
		let nextRound = "extension Screen {\n\tvar nextRound: Screen { (other as! RealOther).screenBuilder.instantiate() }\n}"
		// The sources of the library, of the library built on it where there is one, and of the app.
		let (libraryTypes, middleTypes, appTypes): ([String], [String], [String]) = switch way {
		case .fillAsRootsValue:
			([library("Screen", [gone])], [], [filling("Gone", reads), root([screen, gone])])
		case .readerBeneathTwoPlaces:
			([library("Screen", [gone, other], keepsOrder: true)], [], [filling("Gone", [reader]), filling("Other", [reader]), plainType("Reader", [readsGone]), root([screen, gone])])
		case .readerBeneathTwoPlacesOfOneType:
			([library("Screen", [gone, "@Instantiated public let other: any Gone"], keepsOrder: true)], [], [filling("Gone", [reader]), plainType("Reader", [readsGone]), root([screen, gone])])
		case .loopThroughSecondPlace:
			([library("Screen", [gone, other])], [], [filling("Gone", [readsGone]), filling("Other", [opensScreen]), nextRound, root([screen, gone])])
		case .readerBeneathTwoPlacesWithLoop:
			([library("Screen", [gone, other], keepsOrder: true)], [], [filling("Gone", [reader]), filling("Other", [reader, opensScreen]), plainType("Reader", [readsGone]), nextRound, root([screen, gone])])
		case .readByBuiltType:
			([library("Screen", [gone])], [], [filling("Gone", [reader]), plainType("Reader", reads), root([screen, gone])])
		case .beneathTwoLibraries:
			([library("Screen", [gone])], [library("Shell", [screen])], [filling("Gone", ["@Received(onlyIfAvailable: true) public let shell: Shell?", readsGone]), root(["@Instantiated public let shell: Shell", gone])])
		case .libraryIsTheCaller:
			([library("Screen", [gone])], [filling("Gone", reads), library("Home", [screen, gone, other])], [filling("Other", reads), root(["@Instantiated public let home: Home"])])
		case .callInsideFill:
			([library("Desk", [gone]), library("Screen", [other])], [], [filling("Gone", reads), filling("Other", ["@Instantiated public let desk: Desk"]), root([screen, gone])])
		case .lazyRootsValue:
			([library("Screen", [gone])], [], [filling("Gone", reads), root([screen, "@Instantiated public let gone: LazilyInstantiated<any Gone>"])])
		case .laterRoundOfLibrarysLoop:
			([library("Screen", ["@Instantiated public let rowBuilder: Instantiator<Row>"]), plainType("Row", [gone, "@Instantiated public let screenBuilder: Instantiator<Screen>"])], [], [filling("Gone", reads), root([screen, gone])])
		case .builderOfLibraryType:
			([library("Screen", [goneIfAvailable])], [], [filling("Gone", ["@Received(onlyIfAvailable: true) public let screenBuilder: Instantiator<Screen>?", readsGone]), root(["@Instantiated public let screenBuilder: Instantiator<Screen>", goneIfAvailable])])
		}
		let middle = middleTypes.isEmpty ? [] : [ModuleFixture(name: "Middle", packageName: "Shop", swiftFileContent: middleTypes.map { "import Library\n\n\($0)" }, dependencies: ["Library"])]
		let imports = middle.isEmpty ? "import Library" : "import Library\nimport Middle"
		return [ModuleFixture(name: "Library", packageName: "Shop", swiftFileContent: ["public protocol Gone: AnyObject {}\n\npublic protocol Other: AnyObject {}"] + libraryTypes)] + middle
			+ [ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: appTypes.map { "\(imports)\n\n\($0)" }, dependencies: ["Library"] + middle.map(\.name))]
	}

	/// `libraryType`’s source with a public mock and an initializer that only its own module can call.
	private static func withPublicMock(_ libraryType: String) -> String {
		libraryType.replacingOccurrences(of: "generateDependencyTree: true", with: "generateDependencyTree: true, generateMock: .public").replacingOccurrences(of: "public init", with: "init")
	}

	/// Expects `Root` to build the values it builds where no type is a seam: `Outer` with `Inner` and the place `outerPlace`, or `gone`,
	/// whose place is `gone`, and `gone` itself, whose type fills each place of its protocol unless `rootsValueIsOfAnotherType`.
	/// `isMock` judges its mock, whose module can build the library types by `Outer`’s public mock alone.
	private mutating func expectInlineValues(place: String = "any Gone", outerPlace: String? = nil, rootsValueIsOfAnotherType: Bool = false, isReversed: Bool, isMock: Bool, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		func inOrder(_ declarations: [String]) -> [String] {
			isReversed ? declarations.reversed() : declarations
		}
		let innerPlace = "@Instantiated\(place.hasSuffix("?") ? "(onlyIfAvailable: true)" : "") public let gone: \(place)"
		let inner = seamFixtureType(named: "Inner", isSeam: true, isFinalClass: true, declarations: [innerPlace])
		let outer = seamFixtureType(named: "Outer", isSeam: true, isFinalClass: true, declarations: inOrder(["@Instantiated public let inner: Inner", outerPlace.map { "@Instantiated public let \($0)" } ?? innerPlace]))
		let root = seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: inOrder(["@Instantiated let outer: Outer", "@Instantiated\(rootsValueIsOfAnotherType ? "(fulfilledByType: \"RootsGone\")" : "") let gone: any Gone"]))
			.replacingOccurrences(of: "(isRoot: true)", with: isMock ? "(generateMock: true)" : "(isRoot: true)")
		let readsOuter = "@Received(onlyIfAvailable: true) let outer: Outer?"
		let readsGone = "@Received(onlyIfAvailable: true) let gone: (any Gone)?"
		let filling = if rootsValueIsOfAnotherType {
			[LibraryAppType("RealGone", .fulfilling("Gone"), [readsGone])]
		} else if outerPlace == nil {
			[LibraryAppType("RealGone", .fulfilling("Gone"), [readsOuter, readsGone])]
		} else {
			[LibraryAppType("RealGone", .fulfilling("Gone"), [readsOuter]), LibraryAppType("RealOther", .fulfilling("Other"), [readsOuter, readsGone])]
		}
		let app = filling.map { $0.source(reversed: false, isInOneModule: false, isSendable: false) } + [root]
			+ (rootsValueIsOfAnotherType ? ["@Instantiable\npublic final class RootsGone: Gone, Instantiable {\n\tpublic init() {}\n}"] : [])
		try await expectInlineValues(isMock: isMock, sourceLocation: sourceLocation) { libraryType in
			[
				ModuleFixture(name: "Library", packageName: "Shop", swiftFileContent: ["public protocol Gone: AnyObject {}\n\npublic protocol Other: AnyObject {}", libraryType(inner)]),
				ModuleFixture(name: "OuterLibrary", packageName: "Shop", swiftFileContent: ["import Library\n\n\(libraryType(outer))"], dependencies: ["Library"]),
				ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: app.map { "import Library\nimport OuterLibrary\n\n\($0)" }, dependencies: ["Library", "OuterLibrary"]),
			]
		}
	}

	/// Expects `Root` of `modules`, or its mock, to build at each of `probedPaths` the values it builds where no type is a seam. `modules` is handed
	/// what to make of each library type’s source: for a mock, one that only its own module can build but by its public mock.
	private mutating func expectInlineValues(isMock: Bool, probedPaths: [String] = [""], sourceLocation: SourceLocation, modules: (_ libraryType: (String) -> String) -> [ModuleFixture]) async throws {
		let seamModules = modules { isMock ? Self.withPublicMock($0) : $0 }
		let inlineModules = modules { inlineFixture([$0])[0] }
		let output = try await executeSafeDIToolMultiModuleTest(modules: seamModules, integration: .moduleInfo, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		guard compileVerificationIsEnabled else { return }
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: seamModules),
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: probedPaths.map { DifferentialValueProbe("\(isMock ? "Root.mock()" : "Root()")\($0)") },
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}

	/// Expects `Root`, which declares a library type with the place `placeDeclaration` and `gone`, whose type also fills the
	/// place, to build the values it builds where no type is a seam. `isMock` judges its mock, whose module can build the library
	/// type by its public mock alone.
	private mutating func expectSeamBuildsInlineValues(placeDeclaration: String, isReversed: Bool, isMock: Bool = false, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let rootDeclarations = ["@Instantiated let screen: Screen", "@Instantiated let gone: any Gone"]
		let screen = seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: [placeDeclaration])
		let root = seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: isReversed ? rootDeclarations.reversed() : rootDeclarations)
			.replacingOccurrences(of: "(isRoot: true)", with: isMock ? "(generateMock: true)" : "(isRoot: true)")
		func modules(screen: String) -> [ModuleFixture] {
			[
				ModuleFixture(name: "Library", packageName: "Shop", swiftFileContent: ["public protocol Gone: AnyObject {}", screen]),
				ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
					LibraryAppType("RealGone", .fulfilling("Gone"), ["@Received(onlyIfAvailable: true) let screen: Screen?", "@Received(onlyIfAvailable: true) let gone: (any Gone)?"]).source(reversed: false, isInOneModule: false, isSendable: false),
					root,
				].map { "import Library\n\n\($0)" }, dependencies: ["Library"]),
			]
		}
		let seamModules = modules(screen: isMock
			? screen.replacingOccurrences(of: "generateDependencyTree: true", with: "generateDependencyTree: true, generateMock: .public").replacingOccurrences(of: "public init", with: "init")
			: screen)
		let inlineModules = modules(screen: inlineFixture([screen])[0])
		let output = try await executeSafeDIToolMultiModuleTest(modules: seamModules, integration: .moduleInfo, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		guard compileVerificationIsEnabled else { return }
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: seamModules),
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: [DifferentialValueProbe(isMock ? "Root.mock()" : "Root()")],
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}
}
