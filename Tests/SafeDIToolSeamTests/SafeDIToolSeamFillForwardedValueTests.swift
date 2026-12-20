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

/// A value a seam forwards, read by the implementation of a place beneath it that isn't handed the value: the
/// implementation reads the value only where its caller writes the fill inside the call that forwards it. Where a seam
/// makes that call, or the implementation makes it again, the fill is written outside, and reading the value is an error.
struct SafeDIToolSeamFillForwardedValueTests: ~Copyable {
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

	/// A place beneath `Screen`, which forwards `user`, that isn't handed `user`.
	enum Place: String, CaseIterable {
		case valueInSection
		case builderInSection
		case sendableBuilderInSection
		case sendableBuilderInScreen

		/// The seam that holds the place.
		var owner: String {
			switch self {
			case .valueInSection, .builderInSection, .sendableBuilderInSection: "Section"
			case .sendableBuilderInScreen: "Screen"
			}
		}

		var property: String {
			switch self {
			case .valueInSection: "detail: any Detail"
			case .builderInSection: "detail: ErasedInstantiator<(), any Detail>"
			case .sendableBuilderInSection, .sendableBuilderInScreen: "detail: SendableErasedInstantiator<(), any Detail>"
			}
		}

		/// The place in a message that names it by the builder its fill is.
		var described: String {
			switch self {
			case .valueInSection, .builderInSection: "`\(owner)`’s `\(property)` (`detail` of `defaultDetail_DetailBuilder`)"
			case .sendableBuilderInSection, .sendableBuilderInScreen: "`\(owner)`’s `\(property)` (`detail` of `defaultDetail_DetailSendableBuilder`)"
			}
		}

		/// What the app's remedy adds where a `@Sendable` function builds the place: the received builder is `Sendable` too.
		var receivedBuilderForm: String {
			switch self {
			case .valueInSection, .builderInSection: ""
			case .sendableBuilderInSection, .sendableBuilderInScreen: ", and make it a `SendableErasedInstantiator` or `SendableInstantiator` there and where it is instantiated"
			}
		}

		/// The remedy that hands the place `user`, read as `receive`.
		func remedy(receive: String) -> String {
			switch self {
			case .valueInSection, .builderInSection:
				"in the module that declares `Section`, declare `\(receive)` on `Section`, so SafeDI hands it to the builder"
			case .sendableBuilderInSection:
				"in the module that declares `Section`, make its `detail` a `SendableErasedInstantiator` or `SendableInstantiator` that forwards `user`, which `Section` then receives, and declare `@Forwarded let user: User` on `DefaultDetail`"
			case .sendableBuilderInScreen:
				"in the module that declares `Screen`, make its `detail` a `SendableErasedInstantiator` or `SendableInstantiator` that forwards `user`, and declare `@Forwarded let user: User` on `DefaultDetail`"
			}
		}

		/// The declarations of `Feature`: `Screen` and, where it holds the place, `Section`, a seam `Screen` calls.
		func feature(screenDeclarations: [String] = [], sectionDeclarations: [String] = []) -> [String] {
			let place = #"@Instantiated(fulfilledByType: "DefaultDetail") public let \#(property)"#
			return switch self {
			case .valueInSection, .builderInSection, .sendableBuilderInSection:
				[
					seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Forwarded public let user: User", "@Instantiated public let section: Section"] + screenDeclarations),
					seamFixtureType(named: "Section", isSeam: true, isFinalClass: true, declarations: sectionDeclarations + [place]),
				]
			case .sendableBuilderInScreen:
				[seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Forwarded public let user: User", place] + screenDeclarations)]
			}
		}
	}

	@Test(arguments: Place.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsForwardedValue_whenFillInstantiatesForwardingSeamAgain(place: Place, onlyIfAvailable: Bool) async {
		// `App` opens `Screen`, and `DefaultDetail`, in the first `Screen`, opens the next: one fill serves every `Screen`, so
		// `DefaultDetail` would read the first `Screen`'s `user` in each.
		let receive = Self.receive(onlyIfAvailable: onlyIfAvailable)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["DefaultDetail.swift"]):10:5: error: `DefaultDetail` receives `user: User\(onlyIfAvailable ? "?" : "")`, which `Screen` forwards where `DefaultDetail` instantiates it again (`screenBuilder`), but that call passes the builder on as module `App` fills it, which cannot hand it `Screen`’s values, so it would read the first `user` every time. Declare `screenBuilder` on `DefaultDetail` as `@Received` in place of `@Instantiated`\(place.receivedBuilderForm), so that the builder that opens the first `Screen` opens every one, or \(place.remedy(receive: receive)), or declare an @Instantiable type that fulfills `DefaultDetail` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Screen.swift"]):8:5: note: `Screen` forwards `user: User` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: SafeDIToolSeamBuilderParameterTests.modules(feature: Self.values + place.feature(), app: [
					Self.root,
					Self.detail(declarations: ["\(Self.publicReceive(onlyIfAvailable: onlyIfAvailable))", "@Instantiated public let screenBuilder: Instantiator<Screen>"]),
				]),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test(arguments: Place.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsForwardedValue_whenAnotherSeamInstantiatesForwardingSeam(place: Place, onlyIfAvailable: Bool) async {
		// `Home`, a seam of `Feature`, opens `Screen`, and passes the place's builder on from `App`, which fills it where it
		// calls `Home`: there is no `user` there.
		let receive = Self.receive(onlyIfAvailable: onlyIfAvailable)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["DefaultDetail.swift"]):9:5: error: `DefaultDetail` receives `user: User\(onlyIfAvailable ? "?" : "")`, which `Screen` forwards, but it is `Home` that instantiates `Screen`, and `Home` passes the builder for \(place.described) on from its own caller, which cannot hand it that value. \(place.remedy(receive: receive).capitalizedFirst), or declare an @Instantiable type that fulfills `DefaultDetail` in module `Feature` or a module it lists among its SafeDI dependencies, so `Home` fills the builder itself.
			\(fixtures["Feature"]!["Screen.swift"]):8:5: note: `Screen` forwards `user: User` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: SafeDIToolSeamBuilderParameterTests.modules(
					feature: Self.values + place.feature() + [seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated public let screenBuilder: Instantiator<Screen>"])],
					app: [
						seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let home: Home"]),
						Self.detail(declarations: [Self.publicReceive(onlyIfAvailable: onlyIfAvailable)]),
					],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test(arguments: Place.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsForwardedValue_whenForwardingSeamInstantiatesItselfAgain(place: Place) async {
		// `App` opens the first `Screen`, and each `Screen` the next, passing the place's builder on: every later `Screen`
		// would hand `DefaultDetail` the first one's `user`.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["DefaultDetail.swift"]):9:5: error: `DefaultDetail` receives `user: User`, which `Screen` forwards, but `Screen`’s tree instantiates `Screen` again and passes the builder for \(place.described) on from its own caller, which cannot hand it that value. \(place.remedy(receive: "@Received let user: User").capitalizedFirst), or declare an @Instantiable type that fulfills `DefaultDetail` in module `Feature` or a module it lists among its SafeDI dependencies, so `Screen` fills the builder itself.
			\(fixtures["Feature"]!["Screen.swift"]):9:5: note: `Screen` forwards `user: User` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: SafeDIToolSeamBuilderParameterTests.modules(
					feature: Self.values + place.feature(screenDeclarations: ["@Instantiated public let nextScreenBuilder: Instantiator<Screen>"]),
					app: [Self.root, Self.detail(declarations: ["@Received public let user: User"])],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	/// An app whose `DefaultDetail` reads each `Screen`'s own `user`, though every `Screen` but the first is opened in it.
	enum RightApp: String, CaseIterable {
		/// `Section`, which holds the place, receives `user`, so its builder is handed it: the remedy in the seam's module.
		case sectionReceivesValue
		/// `DefaultDetail` receives the builder `Root` opens the first `Screen` with: the remedy in the app.
		case fillReceivesBuilder
		/// `DefaultDetail` generates its own dependency tree, which writes the fill again inside its own call of `Screen`.
		case fillGeneratesItsOwnTree
		/// `Screen` is the app's, so its own tree writes the fill.
		case forwardingSeamIsTheApps
	}

	@Test(arguments: RightApp.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillEachScreensOwnForwardedValue_whenFillIsWrittenInsideForwardingCallOrHandedValue(app: RightApp) async throws {
		let place = Place.valueInSection
		let feature = Self.values + place.feature(sectionDeclarations: app == .sectionReceivesValue ? ["@Received public let user: User"] : [])
		let featuresScreen = seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Forwarded public let user: User", "@Instantiated public let section: Section"])
		let screenBuilder = "\(app == .fillReceivesBuilder ? "@Received" : "@Instantiated") public let screenBuilder: Instantiator<Screen>"
		let detail = Self.detail(isSeam: app == .fillGeneratesItsOwnTree, declarations: ["@Received public let user: User", screenBuilder])
		let modules = app == .forwardingSeamIsTheApps
			? SafeDIToolSeamBuilderParameterTests.modules(feature: feature.filter { $0 != featuresScreen }, app: [Self.root, featuresScreen, detail])
			: SafeDIToolSeamBuilderParameterTests.modules(feature: feature, app: [Self.root, detail])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		guard compileVerificationIsEnabled else { return }
		let visibleModules = [ModuleFixture(name: "App", packageName: "Other", swiftFileContent: feature + [Self.root, detail])]
		let visibleOutput = try await executeSafeDIToolMultiModuleTest(modules: visibleModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		let first = #"Root().screenBuilder.instantiate(User(name: "first")).section.detail"#
		let second = #"(\#(first) as! DefaultDetail).screenBuilder.instantiate(User(name: "second")).section.detail"#
		let third = #"(\#(second) as! DefaultDetail).screenBuilder.instantiate(User(name: "third")).section.detail"#
		try await expectDifferentialValuesAgree(
			feature: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: output, modules: modules),
			knownRight: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: visibleOutput, modules: visibleModules),
			probes: [first, second, third].map { DifferentialValueProbe("(\($0) as! DefaultDetail).user.name") },
			filesToDelete: &filesToDelete,
		)
	}

	@Test(arguments: [(valueCount: 2, placeCount: 4), (valueCount: 4, placeCount: 4), (valueCount: 8, placeCount: 4), (valueCount: 4, placeCount: 8), (valueCount: 4, placeCount: 16)])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_judgesForwardedValuesInWorkGrowingWithValuesTimesPlaces_whenAnotherSeamInstantiatesForwardingSeam(valueCount: Int, placeCount: Int) async throws {
		// `Home` passes up `Section`'s places from its call of `Screen`, which forwards values no place is handed. Each value is
		// judged for each place in the pass that settles `Home`'s signature, and again in the one that confirms it in a test.
		let feature = [
			seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated public let screenBuilder: Instantiator<Screen>"]),
			seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: (0..<valueCount).map { "@Forwarded public let value\($0): Value\($0)" } + ["@Instantiated public let section: Section"]),
			seamFixtureType(named: "Section", isSeam: true, isFinalClass: true, declarations: (0..<placeCount).map { #"@Instantiated(fulfilledByType: "Detail\#($0)") public let detail\#($0): any Detail"# }),
			"public protocol Detail {}",
		] + (0..<valueCount).map { "public struct Value\($0) { public init() {} }" }
		let app = [seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let home: Home"])]
			+ (0..<placeCount).map { seamFixtureType(named: "Detail\($0)", declarations: [], conformances: ", Detail") }
		let workTotals = GenerationWorkTotals()
		_ = try await GenerationWork.$observer.withValue(workTotals.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(feature: feature, app: app), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
		let work = workTotals.recorded.filter { $0.step == .judgingForwardedValuesAtPassedUpPlaces }.map(\.elementCount).reduce(0, +)
		#expect(work == 2 * valueCount * placeCount)
	}

	// MARK: Private

	private static let values = [
		"public struct User: Sendable {\n    public init(name: String) {\n        self.name = name\n    }\n\n    public let name: String\n}",
		"public protocol Detail {}",
	]

	private static let root = seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let screenBuilder: Instantiator<Screen>"])

	private static func detail(isSeam: Bool = false, declarations: [String]) -> String {
		seamFixtureType(named: "DefaultDetail", isSeam: isSeam, isFinalClass: true, declarations: declarations, conformances: ", Detail")
	}

	/// The receive of `user` as a message spells it.
	private static func receive(onlyIfAvailable: Bool) -> String {
		onlyIfAvailable ? "@Received(onlyIfAvailable: true) let user: User?" : "@Received let user: User"
	}

	private static func publicReceive(onlyIfAvailable: Bool) -> String {
		onlyIfAvailable ? "@Received(onlyIfAvailable: true) public let user: User?" : "@Received public let user: User"
	}

	private var filesToDelete: [URL]
}

extension String {
	/// The text with its first letter a capital, as a remedy that starts a sentence is spelled.
	fileprivate var capitalizedFirst: String {
		prefix(1).uppercased() + dropFirst()
	}
}
