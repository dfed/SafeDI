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

/// Every kind of name the code of a root invents (`InventedName.Kind`), spelled as a label an app gives a value of its own
/// where the code would invent it. The types match, so code that takes such a name twice hands on the wrong instance or
/// does not compile.
///
/// `app(_:reversed:)` has an app for each kind and no `default`, so a new kind doesn't compile without one. The apps of `handed` and `values`
/// call a library, so the suite stands with the library suites, and the apps of the other kinds stay beside them.
struct SafeDIToolInventedNameTests: ~Copyable {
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

	@Test(arguments: InventedLabel.all, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesEachTypeItsOwnValues_whenLabelIsSpelledLikeInventedName(_ label: InventedLabel, reversed: Bool) async throws {
		try await expectChecksHold(for: Self.app(label, reversed: reversed), named: label.testDescription)
	}

	/// The app of `fromAbove` has no mock: a mock refuses a lazy receive of a label that a type above it declares unwrapped.
	/// The checks of `keptByLoop` are made on a mock already.
	@Test(arguments: InventedLabel.all.filter { $0.kind != .fromAbove && $0.kind != .keptByLoop }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesEachTypeOfAMockItsOwnValues_whenLabelIsSpelledLikeInventedName(_ label: InventedLabel, reversed: Bool) async throws {
		// The override of a value whose creation a loop shares isn’t `@Sendable`, so its mock builds in Swift 5 alone.
		let languageMode = label.kind == .sharedLazyValue ? "5" : "6"
		try await expectChecksHold(for: Self.app(label, reversed: reversed).builtByMock(swiftLanguageMode: languageMode), named: label.testDescription)
	}

	@Test(arguments: InventedLabel.ofParameters, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsLibrarysTypesTheValueItsInitializerTakes_whenParameterIsNamedLikeInventedName(_ label: InventedLabel, reversed: Bool) async throws {
		try await expectChecksHold(for: Self.appWhoseLibraryTakes(label, reversed: reversed), named: label.testDescription)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesFillItsOwnValue_whenLabelIsSpelledLikeTheLevelAClosureReturns(reversed: Bool) async throws {
		// The closure of `Screen`’s place captures the level it returns as `level`, beside the value `level` that `Screen` hands.
		try await expectChecksHold(for: Self.appWhoseClosureReturnsLevel(reversed: reversed), named: "level")
	}

	@Test(arguments: ["up", "up_builder", "up_builder2"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesFillItsOwnValue_whenLabelIsSpelledLikeTheBuilderAClosureCaptures(_ label: String, reversed: Bool) async throws {
		// The closure of `Screen`’s place captures the builder of its fill’s own level as `up_builder`, beside the value of
		// `Pane` that the fill takes.
		try await expectChecksHold(for: Self.appWhoseClosureCapturesBuilder(beside: label, reversed: reversed), named: label)
	}

	@Test(arguments: WideLibrary.all, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesEachRoundTheValuesItIsForwarded_whenLibraryHandsOnSomeOfItsValues(_ library: WideLibrary, reversed: Bool) async throws {
		// The values `Screen` forwards aren't the first ones it hands its place, so structs named for how many values they hold
		// need names apart.
		try await expectChecksHold(for: Self.app(holding: library, reversed: reversed), named: library.testDescription)
	}

	@Test(arguments: PlaceInMock.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachPlaceWhatTheTestPasses_whenMockBindsAnotherNameSpelledLikeOneForItsLabel(_ place: PlaceInMock, reversed: Bool) async throws {
		try await expectChecksHold(for: Self.libraryMocked(with: place, reversed: reversed), named: place.rawValue)
	}

	// MARK: Private

	/// Expects each of the checks of `app` to hold in the code generated for it.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectChecksHold(for app: App, named name: String) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: app.modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		guard compileVerificationIsEnabled else { return }
		// What `checks()` lists holds for the tree a person would write by hand.
		let graph = try DifferentialValueGraph(
			name: name,
			path: DifferentialValuePath(output: output, modules: app.modules),
			probePairs: [DifferentialValueProbePair(name: "checks", featureExpression: "checks()", knownRightExpression: "[\(app.checks.map { _ in "true" }.joined(separator: ", "))]")],
		)
		let comparison = try #require(try await DifferentialValueOracle.compare(graphs: [graph], filesToDelete: &filesToDelete)?.first?.result.get())
		#expect(comparison.differences == [])
	}

	private var filesToDelete: [URL]

	/// A label spelled like a name of the kind `kind` that the code invents for the value labeled `inventedFor`.
	struct InventedLabel: CustomTestStringConvertible {
		let kind: InventedName.Kind
		let inventedFor: String
		let spelling: String

		var testDescription: String {
			"\(spelling), invented for \(inventedFor)"
		}

		/// For each kind, the name the code invents first and the one it takes where that is a label: for a label of letters,
		/// for a raw identifier and, where one can end up in the invented name, for a keyword.
		static let all = InventedName.Kind.allCases.flatMap { kind in
			labelsNamesAreInventedFor(kind).flatMap { inventedFor in
				let spellings = (0...1).map { InventedName(kind, of: inventedFor).spelling($0) }
				let labels = switch kind {
				case .function, .giver, .maker, .run, .sharedLazyValue, .sharer, .takers:
					// The macro reserves the prefix, so the label of a value with such a function ends like the invented name.
					(spellings + ["\(spellings[1].spelledWithoutBackticks)_"]).map { String($0.spelledWithoutBackticks.dropFirst(ReservedName.builderFunctionNamePrefix.count)).spelledAsIdentifier }
				case .fromAbove, .handed, .keptByLoop, .level:
					spellings
				case .values:
					spellings + spellings.flatMap { values in ["", "Instance", "1"].map { "\(values)\($0)_\(inventedFor)".spelledAsJoinedIdentifier } }
				}
				// The app of a level holds no value labeled `inventedFor`, which is a name the code invents itself.
				return labels.filter { kind == .level || $0 != inventedFor }.map { InventedLabel(kind: kind, inventedFor: inventedFor, spelling: $0) }
			}
		}

		/// The labels whose parameter of a library’s generated initializer, `__safeDI_` and the label, is spelled like a name
		/// the code invents or the one it takes instead, and the label the name is invented for.
		static let ofParameters: [InventedLabel] = {
			let kinds: [InventedName.Kind] = [.function, .maker, .run, .giver, .sharedLazyValue, .sharer, .takers]
			var labels = [InventedLabel]()
			for kind in kinds {
				labels += all.filter { $0.kind == kind }
				if kind == .function || kind == .maker || kind == .sharedLazyValue {
					labels += labelsNamesAreInventedFor(kind).map { InventedLabel(kind: kind, inventedFor: $0, spelling: $0) }
				}
			}
			return labels
		}()
	}

	/// The labels the apps of `app(_:reversed:)` make the code invent a name of the kind `kind` for.
	private static func labelsNamesAreInventedFor(_ kind: InventedName.Kind) -> [String] {
		switch kind {
		case .function: ["leafBuilder", "`leaf builder`"]
		case .maker: ["firstBuilder", "`first builder`"]
		case .fromAbove: ["theme", "`my theme`", "`default`"]
		case .keptByLoop: ["theme", "`my theme`", "`default`"]
		case .handed: ["session", "`my session`", "`default`"]
		case .values: ["token", "`my token`", "`default`"]
		case .level: ["up_tileBuilder"]
		case .run: ["__safeDI__values10"]
		case .giver: ["serviceBuilder"]
		case .sharedLazyValue: ["leaf", "`my leaf`", "`default`"]
		case .sharer: ["ledger"]
		case .takers: ["serviceBuilder", "`service builder`"]
		}
	}

	/// Where the mock of a library type, which takes a builder for each place that nothing in the library fills, binds another
	/// name spelled like the one for a place’s label.
	enum PlaceInMock: String, CaseIterable {
		/// The builder the mock takes for the place has its label.
		case ownBuilder
		case ownBuilderOfLazyValue
		case ownBuilderOfPlainValue
		case ownBuilderOfSendablePlace
		/// The builder the mock takes for another place has the place’s label.
		case builderOfAnotherPlace
		/// The same, where the place is in a library type that the mocked one holds, and no type is built again.
		case builderOfAnotherPlaceBeneath
		/// The same, where another library declares that library type.
		case builderOfAnotherPlaceInAnotherLibrary
		/// What the functions of a loop’s types take is named so.
		case placesEntered
		/// A type beneath builds a child of its own under the label.
		case functionOfChild
		/// A public mock makes a builder that is called with forwarded values and asks at each call for a test’s override.
		case forwardedValuesOfPublicMock
		/// A type beneath holds a place of the label that stays empty unless the test fills it.
		case optionalPlaceBeneath
		/// The same, where the mocked type’s own place of the label holds the value itself, and a builder opens the type beneath.
		case optionalPlaceBeneathPlainPlace
	}

	/// A library type that hands its places `values` values, of which it forwards the second, the fourth and the fifth, and
	/// builds `Screen`, itself or a library type beneath it, for the values it is forwarded.
	struct WideLibrary: CustomTestStringConvertible {
		let values: Int
		let buildsItself: Bool

		var testDescription: String {
			"\(values) values, builds \(buildsItself ? "itself" : "another")"
		}

		static let all = [8, 9, 17].flatMap { values in
			[true, false].map { WideLibrary(values: values, buildsItself: $0) }
		}
	}

	private struct App {
		/// - Parameters:
		///   - setUp: The statements before `checks`, which begin with the root.
		///   - checks: What holds for each value the app reads.
		init(modules: [(name: String, types: [String])], setUp: [String], checks: [String]) {
			self.checks = checks
			let names = modules.map(\.name)
			self.modules = modules.enumerated().map { index, module in
				let imports = names.prefix(index).map { "import \($0)\n" }.joined()
				return ModuleFixture(
					name: module.name,
					packageName: "Shop",
					swiftFileContent: module.types.map { "\(imports)\n\($0)" },
					swiftFileContentByFilePath: index < modules.count - 1 ? [:] : ["Checks.swift": """
					\(imports)
					public func checks() -> [Bool] {
					    \(setUp.joined(separator: "\n    "))
					    return [\(checks.joined(separator: ", "))]
					}
					"""],
					dependencies: Array(names.prefix(index)),
				)
			}
		}

		let modules: [ModuleFixture]
		let checks: [String]

		/// The app with a mock of its root, which the checks are made on.
		func builtByMock(swiftLanguageMode: String) -> App {
			App(
				modules: modules.map { module in
					ModuleFixture(
						name: module.name,
						packageName: module.packageName,
						swiftFileContent: module.swiftFileContent.map { $0.replacingOccurrences(of: "(isRoot: true)", with: "(isRoot: true, generateMock: true)") },
						swiftFileContentByFilePath: module.swiftFileContentByFilePath.mapValues { $0.replacingOccurrences(of: "Root()", with: "Root.mock()") },
						dependencies: module.dependencies,
						compilerSettings: VerificationCompilerSettings(swiftLanguageMode: swiftLanguageMode),
					)
				},
				checks: checks,
			)
		}

		private init(modules: [ModuleFixture], checks: [String]) {
			self.modules = modules
			self.checks = checks
		}
	}

	/// An app whose fill of a place in an instantiator is a level of `Screen`'s, which the place's builder forms before it
	/// returns the closure that hands it on.
	private static func appWhoseClosureReturnsLevel(reversed: Bool) -> App {
		func type(_ name: String, isSeam: Bool = false, isRoot: Bool = false, fulfilling fulfilled: String? = nil, _ declarations: String...) -> String {
			self.type(name, isSeam: isSeam, isRoot: isRoot, fulfilling: fulfilled, declaring: declarations, reversed: reversed)
		}
		return App(
			modules: [
				("Feature", [
					"public protocol Service: AnyObject {}",
					type("User"),
					type("Screen", isSeam: true, "@Instantiated public let user: User", "@Instantiated public let level: User", #"@Instantiated(fulfilledByType: "LiveService") public let serviceBuilder: ErasedInstantiator<String, any Service>"#),
				]),
				("Middle", [
					"public protocol Gadget: AnyObject {}",
					type("LiveService", fulfilling: "Service", "@Forwarded public let name: String", "@Instantiated public let gadget: any Gadget"),
					type("Outer", isSeam: true, "@Instantiated public let screen: Screen"),
				]),
				("App", [
					type("LiveGadget", fulfilling: "Gadget", "@Received public let user: User", "@Received public let level: User"),
					type("Root", isRoot: true, "@Instantiated public let outer: Outer"),
				]),
			],
			setUp: ["let screen = Root().outer.screen", #"let gadget = (screen.serviceBuilder.instantiate("name") as! LiveService).gadget as! LiveGadget"#],
			checks: ["gadget.user === screen.user", "gadget.level === screen.level", "screen.user !== screen.level"],
		)
	}

	/// An app whose library hands the fill of a place in an instantiator a value labeled `label` that `Pane` builds, beside
	/// the level the fill’s own place needs.
	private static func appWhoseClosureCapturesBuilder(beside label: String, reversed: Bool) -> App {
		func type(_ name: String, isSeam: Bool = false, isRoot: Bool = false, fulfilling fulfilled: String? = nil, _ declarations: String...) -> String {
			self.type(name, isSeam: isSeam, isRoot: isRoot, fulfilling: fulfilled, declaring: declarations, reversed: reversed)
		}
		return App(
			modules: [
				("Feature", [
					"public protocol Service: AnyObject {}",
					type("Screen", isSeam: true, #"@Instantiated(fulfilledByType: "LiveService") public let serviceBuilder: ErasedInstantiator<String, any Service>"#),
				]),
				("Middle", [
					"public protocol Gadget: AnyObject {}",
					type("User"),
					type("LiveService", fulfilling: "Service", "@Forwarded public let name: String", "@Received public let \(label): User", "@Instantiated public let gadget: any Gadget"),
					type("Pane", "@Instantiated public let \(label): User", "@Instantiated public let screen: Screen"),
					type("Outer", isSeam: true, "@Instantiated public let pane: Pane"),
				]),
				("App", [
					type("LiveGadget", fulfilling: "Gadget"),
					type("Root", isRoot: true, "@Instantiated public let outer: Outer"),
				]),
			],
			setUp: ["let pane = Root().outer.pane", #"let service = pane.screen.serviceBuilder.instantiate("name") as! LiveService"#],
			checks: ["service.\(label) === pane.\(label)", "service.gadget is LiveGadget"],
		)
	}

	/// An app that fills the place of `library`, and the one of the library type it builds, with a type that reads the first
	/// value and the three forwarded ones.
	private static func app(holding library: WideLibrary, reversed: Bool) -> App {
		func type(_ name: String, isSeam: Bool = false, isRoot: Bool = false, fulfilling fulfilled: String? = nil, _ declarations: [String]) -> String {
			self.type(name, isSeam: isSeam, isRoot: isRoot, fulfilling: fulfilled, declaring: declarations, reversed: reversed)
		}
		// The macro takes the forwarded properties in the order they are declared, so a reversed app builds with them reversed.
		let forwarded = reversed ? [5, 4, 2] : [2, 4, 5]
		let place = "@Instantiated public let place: any Place"
		let screen = type("Screen", isSeam: true, (1...library.values).map { "@\(forwarded.contains($0) ? "Forwarded" : "Received") public let token\($0): Token" } + [place, "@Instantiated public let nextBuilder: Instantiator<\(library.buildsItself ? "Screen" : "Detail")>"])
		let detail = type("Detail", isSeam: true, forwarded.map { "@Forwarded public let token\($0): Token" } + [place])
		func built(by builder: String, for name: String) -> [String] {
			["let \(name)Tokens = (\(forwarded.map { "token\($0): Token()" }.joined(separator: ", ")))", "let \(name) = \(builder).instantiate((\(forwarded.map { "token\($0): \(name)Tokens.token\($0)" }.joined(separator: ", "))))", "let \(name)Fill = \(name).place as! Fill"]
		}
		return App(
			modules: [
				("Feature", ["public protocol Place: AnyObject {}", type("Token", []), screen] + (library.buildsItself ? [] : [detail])),
				("App", [
					type("Fill", fulfilling: "Place", [1, 2, 4, 5].map { "@Received public let token\($0): Token" }),
					type("Root", isRoot: true, (1...library.values).filter { !forwarded.contains($0) }.map { "@Instantiated public let token\($0): Token" } + ["@Instantiated public let screenBuilder: Instantiator<Screen>"]),
				]),
			],
			setUp: ["let root = Root()"] + built(by: "root.screenBuilder", for: "first") + built(by: "first.nextBuilder", for: "second"),
			checks: ["first", "second"].flatMap { round in
				["\(round)Fill.token1 === root.token1"] + forwarded.map { "\(round)Fill.token\($0) === \(round)Tokens.token\($0)" }
			},
		)
	}

	/// An app whose library types take a value labeled `inventedLabel` for their `Reader`, beside types the code of their own trees
	/// invents names of its kind for: `Shelf`, and for each kind but a run `Rack` too, which leaves a place open. The
	/// app builds no value under the label the names are invented for, which the types beside `Reader` declare.
	private static func appWhoseLibraryTakes(_ inventedLabel: InventedLabel, reversed: Bool) -> App {
		let (kind, label, named) = (inventedLabel.kind, inventedLabel.spelling, inventedLabel.inventedFor)
		func type(_ name: String, isSeam: Bool = false, isRoot: Bool = false, fulfilling fulfilled: String? = nil, isSendable: Bool = false, _ declarations: [String]) -> String {
			self.type(name, isSeam: isSeam, isRoot: isRoot, fulfilling: fulfilled, isSendable: isSendable, declaring: declarations, reversed: reversed)
		}
		let place = "@Instantiated public let place: any Place"
		let reader = "@Instantiated public let reader: Reader"
		let holders = ["@Instantiated public let holder: Holder", "@Instantiated public let cover: Cover"]
		guard kind != .sharer else {
			// `Shelf`’s own tree fills the place of the actor beneath `Pages`.
			return App(
				modules: [
					("Base", moduleOfActorWithPlace(reversed: reversed)),
					("Feature", [
						type("Token", []),
						type("Ledger", isSendable: true, []),
						type("Reader", ["@Received(onlyIfAvailable: true) public let \(label): Token?"]),
						type("Pin", fulfilling: "Place", ["@Received public let \(named): Ledger"]),
						type("Shelf", isSeam: true, [reader, "@Instantiated public let \(named): Ledger", "@Instantiated public let pages: Pages"]),
					]),
					("App", [
						type("Root", isRoot: true, ["@Instantiated public let \(label): Token", "@Instantiated public let shelf: Shelf"]),
					]),
				],
				setUp: ["let root = Root()"],
				checks: ["root.shelf.reader.\(label) === root.\(label)", "(root.shelf.pages.clerk.place as! Pin).\(named) === root.shelf.\(named)"],
			)
		}
		let libraries: [String]
		let typesBeside: [String]
		if kind == .run {
			// `Shelf` hands its place the nine tokens as one struct.
			libraries = [type("Shelf", isSeam: true, (1...9).map { "@Instantiated public let token\($0): Token" } + [reader, place])]
			typesBeside = []
		} else if kind == .giver || kind == .takers {
			libraries = [type("Shelf", isSeam: true, [reader] + holders), type("Rack", isSeam: true, [reader] + holders + [place])]
			typesBeside = loopsWithActor(of: named, reversed: reversed) + ["Holder", "Cover"].map { type($0, loops(of: named)) }
		} else if kind == .sharedLazyValue {
			libraries = [type("Shelf", isSeam: true, [reader] + holders), type("Rack", isSeam: true, [reader] + holders + [place])]
			typesBeside = loopThatShares(named, reversed: reversed) + ["Holder", "Cover"].map {
				type($0, ["@Instantiated public let \(named): LazilyInstantiated<Leaf>", "@Instantiated public let pageBuilder: Instantiator<Page>"])
			}
		} else {
			libraries = [type("Shelf", isSeam: true, [reader] + holders), type("Rack", isSeam: true, [reader] + holders + [place])]
			typesBeside = [
				type("First", isSendable: true, kind == .function ? [] : ["@Received public let secondBuilder: Instantiator<Second>"]),
				type("Second", isSendable: true, ["@Received public let \(named): Instantiator<First>"]),
				type("Leaf", isSendable: true, []),
				type("Holder", kind == .function ? ["@Instantiated public let \(named): Instantiator<Leaf>"] : ["@Instantiated public let \(named): Instantiator<First>", "@Instantiated public let secondBuilder: Instantiator<Second>"]),
				type("Cover", kind == .function ? ["@Instantiated public let \(named): SendableInstantiator<Leaf>"] : ["@Instantiated public let \(named): Instantiator<First>", "@Instantiated public let secondBuilder: Instantiator<Second>"]),
			]
		}
		let givesValue = label != named
		let names = kind == .run ? ["shelf"] : ["shelf", "rack"]
		return App(
			modules: [
				("Feature", [
					"public protocol Place: AnyObject {}",
					type("Token", []),
					type("Reader", ["@Received(onlyIfAvailable: true) public let \(label): Token?"]),
				] + typesBeside + libraries),
				("App", [
					type("Fill", fulfilling: "Place", []),
					type("Root", isRoot: true, (givesValue ? ["@Instantiated public let \(label): Token"] : []) + ["@Instantiated public let shelf: Shelf"] + (kind == .run ? [] : ["@Instantiated public let rack: Rack"])),
				]),
			],
			setUp: ["let root = Root()"],
			checks: names.map { "root.\($0).reader.\(label) \(givesValue ? "=== root.\(label)" : "== nil")" },
		)
	}

	/// The builders of the loop of `loopsWithActor(of:reversed:)`, which two types have to declare: only then a function that
	/// constructs the actor takes what makes the builder labeled `label`.
	private static func loops(of label: String) -> [String] {
		["@Instantiated public let \(label): Instantiator<Service>", "@Instantiated public let screenBuilder: Instantiator<Screen>"]
	}

	/// The types of a loop of builders in which two children of the actor `Screen`, and not `Screen` itself, receive the
	/// builder labeled `label`.
	private static func loopsWithActor(of label: String, reversed: Bool) -> [String] {
		[
			type("Service", isSeam: false, isRoot: false, fulfilling: nil, declaring: ["@Received public let screenBuilder: Instantiator<Screen>"], reversed: reversed),
			type("Screen", isSeam: false, isRoot: false, fulfilling: nil, declaring: ["@Instantiated public let first: First", "@Instantiated public let second: Second"], reversed: reversed)
				.replacingOccurrences(of: "public final class", with: "public actor"),
		] + ["First", "Second"].map {
			type($0, isSeam: false, isRoot: false, fulfilling: nil, isSendable: true, declaring: ["@Received public let \(label): Instantiator<Service>"], reversed: reversed)
		}
	}

	/// The types of a loop of builders in which `Page` reads the value labeled `label` and opens `Detail` with a `Sendable`
	/// builder, so the plain builder of `Page` and `Detail`’s share the creation of a lazy value of that label.
	private static func loopThatShares(_ label: String, reversed: Bool) -> [String] {
		[
			type("Leaf", isSeam: false, isRoot: false, fulfilling: nil, isSendable: true, declaring: [], reversed: reversed),
			type("Page", isSeam: false, isRoot: false, fulfilling: nil, declaring: ["@Received public let \(label): Leaf", "@Instantiated public let detailBuilder: SendableInstantiator<Detail>"], reversed: reversed),
			type("Detail", isSeam: false, isRoot: false, fulfilling: nil, declaring: ["@Instantiated public let pageBuilder: Instantiator<Page>"], reversed: reversed),
		]
	}

	/// The types of a module whose library type `Pages` holds an actor with an open place.
	private static func moduleOfActorWithPlace(reversed: Bool) -> [String] {
		[
			"public protocol Place: AnyObject {}",
			type("Clerk", isSeam: false, isRoot: false, fulfilling: nil, declaring: ["@Instantiated public let place: any Place"], reversed: reversed)
				.replacingOccurrences(of: "public final class", with: "public actor")
				.replacingOccurrences(of: "public let place", with: "public nonisolated(unsafe) let place"),
			type("Pages", isSeam: true, isRoot: false, fulfilling: nil, declaring: ["@Instantiated public let clerk: Clerk"], reversed: reversed),
		]
	}

	private static func type(_ name: String, isSeam: Bool, isRoot: Bool, fulfilling fulfilled: String?, isSendable: Bool = false, declaring declarations: [String], reversed: Bool) -> String {
		seamFixtureType(named: name, isSeam: isSeam, isRoot: isRoot, isFinalClass: true, declarations: reversed ? declarations.reversed() : declarations, conformances: "\(fulfilled.map { ", \($0)" } ?? "")\(isSendable ? ", @unchecked Sendable" : "")")
			.replacingOccurrences(of: "@Instantiable\n", with: fulfilled.map { "@Instantiable(fulfillingAdditionalTypes: [\($0).self])\n" } ?? "@Instantiable\n")
	}

	/// A library whose mock the checks are made on, with a test’s own value in every place: of the mocked type, of each type
	/// beneath it and, where a loop builds the mocked type again, of the second round.
	private static func libraryMocked(with place: PlaceInMock, reversed: Bool) -> App {
		func type(_ name: String, isSeam: Bool = false, isSendable: Bool = false, _ declarations: String...) -> String {
			self.type(name, isSeam: isSeam, isRoot: false, fulfilling: nil, isSendable: isSendable, declaring: declarations, reversed: reversed)
		}
		func erased(_ value: String, as label: String, isSendable: Bool = false) -> String {
			#"@Instantiated(fulfilledByType: "\#(value)") public let \#(label): \#(isSendable ? "Sendable" : "")ErasedInstantiator<(), any \#(value)>"#
		}
		func mocked(_ type: String) -> String {
			type.replacingOccurrences(of: "(generateDependencyTree: true)", with: "(generateDependencyTree: true, generateMock: true)")
		}
		let values = [
			"public protocol Footer: AnyObject, Sendable {}",
			"public protocol Header: AnyObject, Sendable {}",
			"public protocol Entered: AnyObject, Sendable {}",
			"final class TestFooter: Footer {}",
			"final class TestHeader: Header {}",
			"final class TestEntered: Entered {}",
		]
		let next = "@Instantiated public let nextBuilder: Instantiator<Screen>"
		func app(ofLibrary library: [String]? = nil, _ types: [String], mock: String, checks: [String]) -> App {
			let protocols = values.filter { $0.hasPrefix("public") }
			let classes = values.filter { !$0.hasPrefix("public") }
			return App(modules: library.map { [("Library", protocols + $0), ("Feature", classes + types)] } ?? [("Feature", values + types)], setUp: ["let screen = Screen.mock(\(mock))"], checks: checks)
		}
		func inBothRounds(_ checks: String...) -> [String] {
			["screen", "screen.nextBuilder.instantiate()"].flatMap { round in checks.map { "\(round).\($0)" } }
		}
		let footerDetail = type("Detail", isSeam: true, erased("Footer", as: "footerBuilder"))
		let screenHoldingDetail = mocked(type("Screen", isSeam: true, "@Instantiated public let footer: any Footer", "@Instantiated public let detail: Detail"))
		return switch place {
		case .ownBuilder:
			app(
				[mocked(type("Screen", isSeam: true, erased("Footer", as: "footerBuilder"), next))],
				mock: "footerBuilder: { TestFooter() }",
				checks: inBothRounds("footerBuilder.instantiate() is TestFooter"),
			)
		case .ownBuilderOfLazyValue:
			app(
				[mocked(type("Screen", isSeam: true, "@Instantiated public let footerBuilder: LazilyInstantiated<any Footer>", next))],
				mock: "footerBuilder: { TestFooter() }",
				checks: inBothRounds("footerBuilder.instance is TestFooter"),
			)
		case .ownBuilderOfPlainValue:
			app(
				[mocked(type("Screen", isSeam: true, "@Instantiated public let footerBuilder: any Footer", next))],
				mock: "footerBuilder: { TestFooter() }",
				checks: inBothRounds("footerBuilder is TestFooter"),
			)
		case .ownBuilderOfSendablePlace:
			app(
				[mocked(type("Screen", isSeam: true, isSendable: true, erased("Footer", as: "footerSendableBuilder", isSendable: true), "@Instantiated public let nextBuilder: SendableInstantiator<Screen>"))],
				mock: "footerSendableBuilder: { TestFooter() }",
				checks: inBothRounds("footerSendableBuilder.instantiate() is TestFooter"),
			)
		case .builderOfAnotherPlace:
			app(
				[mocked(type("Screen", isSeam: true, erased("Footer", as: "bottom"), erased("Header", as: "footerBuilder"), next))],
				mock: "footerBuilder: { TestFooter() }, headerBuilder: { TestHeader() }",
				checks: inBothRounds("bottom.instantiate() is TestFooter", "footerBuilder.instantiate() is TestHeader"),
			)
		case .builderOfAnotherPlaceBeneath:
			app(
				[footerDetail, screenHoldingDetail],
				mock: "footerBuilder: { TestFooter() }",
				checks: ["screen.footer is TestFooter", "screen.detail.footerBuilder.instantiate() is TestFooter"],
			)
		case .builderOfAnotherPlaceInAnotherLibrary:
			app(
				ofLibrary: [footerDetail],
				[screenHoldingDetail],
				mock: "footerBuilder: { TestFooter() }",
				checks: ["screen.footer is TestFooter", "screen.detail.footerBuilder.instantiate() is TestFooter"],
			)
		case .placesEntered:
			app(
				[mocked(type("Screen", isSeam: true, "@Instantiated public let entered: any Entered", next))],
				mock: "enteredBuilder: { TestEntered() }",
				checks: inBothRounds("entered is TestEntered"),
			)
		case .functionOfChild:
			app(
				[
					type("Box", "@Instantiated public let header: any Header"),
					type("Room", "@Instantiated public let headerBuilder: Instantiator<Box>"),
					mocked(type("Screen", isSeam: true, erased("Header", as: "headerBuilder"), "@Instantiated public let room: Room")),
				],
				mock: "headerBuilder: { TestHeader() }",
				checks: ["screen.headerBuilder.instantiate() is TestHeader", "screen.room.headerBuilder.instantiate().header is TestHeader"],
			)
		case .forwardedValuesOfPublicMock:
			app(
				[
					type("Hall", isSendable: true, "@Forwarded public let id: String", "@Received public let screenBuilder: SendableInstantiator<Screen>")
						.replacingOccurrences(of: "public init(", with: #"public init(title: String = "hall", "#),
					type("Screen", isSendable: true, "@Received public let forwarded: SendableInstantiator<Hall>"),
				].map { $0.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n") },
				mock: "",
				checks: [
					#"screen.forwarded.instantiate("east").id == "east""#,
					#"screen.forwarded.instantiate("east").screenBuilder.instantiate().forwarded.instantiate("west").id == "west""#,
				],
			)
		case .optionalPlaceBeneath:
			app(
				[
					type("Room", "@Instantiated(onlyIfAvailable: true) public let header: (any Header)?"),
					mocked(type("Screen", isSeam: true, "@Instantiated public let header: LazilyInstantiated<any Header>", "@Instantiated public let room: Room")),
				],
				mock: "headerBuilder: { TestHeader() }",
				checks: [
					"screen.header.instance is TestHeader",
					"screen.room.header == nil",
					"Screen.mock(headerBuilder: { TestHeader() }, safeDIOverrides: .init(header: TestHeader())).room.header is TestHeader",
				],
			)
		case .optionalPlaceBeneathPlainPlace:
			app(
				[
					type("Room", "@Instantiated(onlyIfAvailable: true) public let header: (any Header)?"),
					mocked(type("Screen", isSeam: true, "@Instantiated public let header: any Header", "@Instantiated public let roomBuilder: Instantiator<Room>")),
				],
				mock: "headerBuilder: { TestHeader() }",
				checks: [
					"screen.header is TestHeader",
					"screen.roomBuilder.instantiate().header == nil",
					"Screen.mock(headerBuilder: { TestHeader() }, safeDIOverrides: .init(header: TestHeader())).roomBuilder.instantiate().header is TestHeader",
				],
			)
		}
	}

	/// An app that gives a value the label `inventedLabel` where the code would invent a name spelled like it.
	private static func app(_ inventedLabel: InventedLabel, reversed: Bool) -> App {
		let (label, named) = (inventedLabel.spelling, inventedLabel.inventedFor)
		func type(_ name: String, isSeam: Bool = false, isRoot: Bool = false, fulfilling fulfilled: String? = nil, isSendable: Bool = false, _ declarations: String...) -> String {
			self.type(name, isSeam: isSeam, isRoot: isRoot, fulfilling: fulfilled, isSendable: isSendable, declaring: declarations, reversed: reversed)
		}
		func type(_ name: String, isRoot: Bool = false, _ declarations: [String]) -> String {
			self.type(name, isSeam: false, isRoot: isRoot, fulfilling: nil, declaring: declarations, reversed: reversed)
		}
		return switch inventedLabel.kind {
		case .function:
			// `Leaf` is built plainly by `Root` and in a `Sendable` builder by `Holder`, which takes two functions.
			App(
				modules: [("App", [
					type("User", isSendable: true),
					type("Leaf", isSendable: true, "@Received public let user: User"),
					type("Bud", "@Received public let user: User"),
					type("Holder", "@Instantiated public let user: User", "@Instantiated public let \(named): SendableInstantiator<Leaf>", "@Instantiated public let \(label): Instantiator<Bud>"),
					type("Root", isRoot: true, "@Instantiated public let user: User", "@Instantiated public let \(named): Instantiator<Leaf>", "@Instantiated public let \(label): Instantiator<Bud>", "@Instantiated public let holder: Holder"),
				])],
				setUp: ["let root = Root()"],
				checks: ["root", "root.holder"].flatMap { ["\($0).\(named).instantiate().user === \($0).user", "\($0).\(label).instantiate().user === \($0).user"] },
			)
		case .maker:
			// The builders of `First` and `Second` read each other, so a function makes each.
			App(
				modules: [("App", [
					type("User"),
					type("First", "@Received public let secondBuilder: Instantiator<Second>", "@Received public let user: User"),
					type("Second", "@Received public let \(named): Instantiator<First>", "@Received public let user: User"),
					type("Third", "@Received public let \(named): Instantiator<First>", "@Received public let user: User"),
					type("Holder", "@Instantiated public let user: User", "@Instantiated public let \(named): Instantiator<First>", "@Instantiated public let secondBuilder: Instantiator<Second>", "@Instantiated public let \(label): Instantiator<Third>"),
					type("Root", isRoot: true, "@Instantiated public let user: User", "@Instantiated public let \(named): Instantiator<First>", "@Instantiated public let secondBuilder: Instantiator<Second>", "@Instantiated public let \(label): Instantiator<Third>", "@Instantiated public let holder: Holder"),
				])],
				setUp: ["let root = Root()"],
				checks: ["root", "root.holder"].flatMap { ["\($0).\(label).instantiate().user === \($0).user", "\($0).\(label).instantiate().\(named).instantiate().secondBuilder.instantiate().user === \($0).user"] },
			)
		case .giver, .takers:
			// `Root` and `Holder` each declare the loop, and a function builds `label`’s `Bud` for both.
			App(
				modules: [("App", loopsWithActor(of: named, reversed: reversed) + [
					type("User"),
					type("Bud", "@Received public let user: User"),
					type("Holder", ["@Instantiated public let user: User", "@Instantiated public let \(label): Instantiator<Bud>"] + loops(of: named)),
					type("Root", isRoot: true, ["@Instantiated public let user: User", "@Instantiated public let \(label): Instantiator<Bud>", "@Instantiated public let holder: Holder"] + loops(of: named)),
				])],
				setUp: ["let root = Root()"],
				checks: ["root", "root.holder"].flatMap { ["\($0).\(label).instantiate().user === \($0).user", "\($0).screenBuilder.instantiate().first.\(named).instantiate().screenBuilder.instantiate().second !== \($0).screenBuilder.instantiate().second"] },
			)
		case .sharedLazyValue:
			// `label` is a lazy value, which a function makes.
			App(
				modules: [("App", loopThatShares(named, reversed: reversed) + [
					type("Token"),
					type("Root", isRoot: true, "@Instantiated public let \(named): LazilyInstantiated<Leaf>", "@Instantiated public let pageBuilder: Instantiator<Page>", "@Instantiated public let \(label): LazilyInstantiated<Token>"),
				])],
				setUp: ["let root = Root()", "let page = root.pageBuilder.instantiate()", "let token = root.\(label).instance"],
				checks: ["page.\(named) === root.\(named).instance", "page.detailBuilder.instantiate().pageBuilder.instantiate().\(named) === root.\(named).instance", "token === root.\(label).instance"],
			)
		case .sharer:
			// `Pages` holds an actor, whose `Pin` reads `ledger` from the app, and a function makes `label`’s `Bud`.
			App(
				modules: [
					("Feature", moduleOfActorWithPlace(reversed: reversed)),
					("App", [
						type("User"),
						type("Ledger", isSendable: true),
						type("Bud", "@Received public let user: User"),
						type("Pin", fulfilling: "Place", "@Received public let \(named): Ledger"),
						type("Root", isRoot: true, "@Instantiated public let user: User", "@Instantiated public let \(named): Ledger", "@Instantiated public let \(label): Instantiator<Bud>", "@Instantiated public let pages: Pages"),
					]),
				],
				setUp: ["let root = Root()", "let pin = root.pages.clerk.place as! Pin"],
				checks: ["pin.\(named) === root.\(named)", "root.\(label).instantiate().user === root.user"],
			)
		case .fromAbove:
			// The function of `Leaf` takes `theme` as `Leaf` reads it and as `Sub` does, and `Leaf` declares `label` itself.
			App(
				modules: [("App", [
					type("Theme"),
					type("Sub", "@Received(onlyIfAvailable: true) public let \(named): LazilyInstantiated<Theme>?", "@Received public let \(label): Theme"),
					type("Leaf", "@Received(onlyIfAvailable: true) public let \(named): Theme?", "@Instantiated public let \(label): Theme", "@Instantiated public let sub: Sub"),
					type("First", "@Instantiated public let \(named): Theme", "@Instantiated public let leafBuilder: Instantiator<Leaf>"),
					type("Second", "@Instantiated public let \(named): LazilyInstantiated<Theme>", "@Instantiated public let leafBuilder: Instantiator<Leaf>"),
					type("Third", "@Instantiated public let leafBuilder: Instantiator<Leaf>"),
					type("Root", isRoot: true, "@Instantiated public let first: First", "@Instantiated public let second: Second", "@Instantiated public let third: Third"),
				])],
				setUp: ["let root = Root()", "let first = root.first.leafBuilder.instantiate()", "let second = root.second.leafBuilder.instantiate()", "let third = root.third.leafBuilder.instantiate()"],
				checks: ["first.\(named) === root.first.\(named)", "second.\(named) === root.second.\(named).instance", "second.sub.\(named)?.instance === root.second.\(named).instance", "third.\(named) == nil"] + ["first", "second", "third"].flatMap { ["\($0).sub.\(label) === \($0).\(label)", "\($0).\(label) !== \($0).\(named)"] },
			)
		case .keptByLoop:
			// `Screen`’s mock hands `Reader` a test’s `theme` until `Hall` needs a value of another type under that label, which
			// no finished app can hold, so the app has no root. `Reader` takes `label` from the `Screen` that builds it.
			App(
				modules: [("App", [
					type("Theme"),
					type("Lamp"),
					type("Reader", "@Received(onlyIfAvailable: true) public let \(named): Theme?", "@Received public let \(label): Theme"),
					type("Hall", "@Received public let \(named): Lamp", "@Instantiated public let screenBuilder: Instantiator<Screen>"),
					type("Screen", "@Instantiated public let \(label): Theme", "@Instantiated public let reader: Reader", "@Instantiated public let hallBuilder: Instantiator<Hall>")
						.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n"),
				])],
				setUp: ["let screen = Screen.mock()", "let second = screen.hallBuilder.instantiate().screenBuilder.instantiate()"],
				checks: ["screen", "second"].flatMap { ["\($0).reader.\(label) === \($0).\(label)", "\($0).reader.\(named) == nil"] },
			)
		case .handed:
			// The function that fills `Inner`'s places takes `session` from `Outer`, and the closure it hands the places
			// beneath `Screen` takes `Screen`'s.
			App(
				modules: [
					("Feature", [
						"public protocol Service: AnyObject {}",
						type("Session"),
						type("Screen", "@Instantiated public let \(named): Session", "@Instantiated public let \(label): Session", "@Instantiated public let service: any Service"),
						type("Inner", isSeam: true, "@Instantiated public let screenBuilder: Instantiator<Screen>", "@Instantiated public let service: any Service"),
					]),
					("Middle", [
						"public protocol Gadget: AnyObject {}",
						type("LiveService", fulfilling: "Service", "@Instantiated public let gadget: any Gadget"),
						type("Outer", isSeam: true, "@Instantiated public let \(named): Session", "@Instantiated public let \(label): Session", "@Instantiated public let inner: Inner"),
					]),
					("App", [
						type("LiveGadget", fulfilling: "Gadget", "@Received public let \(named): Session", "@Received public let \(label): Session"),
						type("Root", isRoot: true, "@Instantiated public let outer: Outer"),
					]),
				],
				setUp: ["let outer = Root().outer", "let screen = outer.inner.screenBuilder.instantiate()", "let outside = (outer.inner.service as! LiveService).gadget as! LiveGadget", "let inside = (screen.service as! LiveService).gadget as! LiveGadget"],
				checks: ["outside.\(named) === outer.\(named)", "outside.\(label) === outer.\(label)", "inside.\(named) === screen.\(named)", "inside.\(label) === screen.\(label)"],
			)
		case .values:
			// The closure of `Screen`'s place takes `Screen`'s `token`, and the fill reads `label` from the app around it.
			App(
				modules: [
					("Feature", [
						"public protocol Place: AnyObject {}",
						type("Token"),
						type("Screen", isSeam: true, "@Instantiated public let \(named): Token", "@Instantiated public let place: any Place"),
					]),
					("App", [
						type("Fill", fulfilling: "Place", "@Received public let \(named): Token", "@Received public let \(label): Token"),
						type("Page", "@Received public let \(named): Token", "@Instantiated public let \(label): Token", "@Instantiated public let screen: Screen"),
						type("Root", isRoot: true, "@Instantiated public let \(named): Token", "@Instantiated public let page: Page", "@Instantiated public let pageBuilder: Instantiator<Page>"),
					]),
				],
				setUp: ["let root = Root()", "let page = root.page", "let built = root.pageBuilder.instantiate()", "let pagesFill = page.screen.place as! Fill", "let builtsFill = built.screen.place as! Fill"],
				checks: ["page.\(named) === root.\(named)", "pagesFill.\(named) === page.screen.\(named)", "pagesFill.\(label) === page.\(label)", "builtsFill.\(named) === built.screen.\(named)", "builtsFill.\(label) === built.\(label)"],
			)
		case .level:
			// The function of `List` reads the level for `tileBuilder`, with the values `List` binds, before the closure of it.
			App(
				modules: [
					("Feature", [
						"public protocol Badge: AnyObject {}",
						type("Mark"),
						type("Tile", "@Instantiated public let badge: any Badge"),
						type("List", "@Instantiated public let mark: Mark", "@Instantiated public let \(label): Mark", "@Instantiated public let tileBuilder: Instantiator<Tile>"),
						type("Screen", isSeam: true, "@Instantiated public let listBuilder: Instantiator<List>"),
					]),
					("App", [
						type("LiveBadge", fulfilling: "Badge", "@Received public let mark: Mark", "@Received public let \(label): Mark"),
						type("Root", isRoot: true, "@Instantiated public let screen: Screen"),
					]),
				],
				setUp: ["let list = Root().screen.listBuilder.instantiate()", "let badge = list.tileBuilder.instantiate().badge as! LiveBadge"],
				checks: ["badge.mark === list.mark", "badge.\(label) === list.\(label)", "list.mark !== list.\(label)"],
			)
		case .run:
			// `Screen` hands its place the nine tokens and the builder as one struct, which its initializer binds to a constant.
			App(
				modules: [
					("Feature", [
						"public protocol Place: AnyObject {}",
						type("Token"),
						type("Leaf", "@Instantiated public let token: Token"),
						seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: reversed ? screen(holding: label).reversed() : screen(holding: label)),
					]),
					("App", [
						type("Fill", fulfilling: "Place", "@Received public let token1: Token", "@Received public let token9: Token"),
						type("Root", isRoot: true, "@Instantiated public let screen: Screen"),
					]),
				],
				setUp: ["let screen = Root().screen", "let fill = screen.place as! Fill", "let leaf = screen.\(label).instantiate()"],
				checks: ["fill.token1 === screen.token1", "fill.token9 === screen.token9", "leaf.token !== screen.token1"],
			)
		}
	}

	/// The properties of a library type with nine values, a builder labeled `label` and an open place.
	private static func screen(holding label: String) -> [String] {
		(1...9).map { "@Instantiated public let token\($0): Token" } + ["@Instantiated public let \(label): Instantiator<Leaf>", "@Instantiated public let place: any Place"]
	}
}
