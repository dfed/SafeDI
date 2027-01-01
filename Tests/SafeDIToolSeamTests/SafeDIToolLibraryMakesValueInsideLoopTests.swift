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

/// A loop leads from `House`, a library type, through the app’s `Lamp` and `Hall` into another library type, `Barn`, and back
/// through a `Glower`. `Hall` makes a lock that its `@Sendable` builder of a `Barn` can’t take along, but beneath it `Nook`, a type
/// of `Barn`’s tree, makes its own, the one that a `Shade` in the next round reads. SafeDI took `Hall`’s lock for the one that the
/// `Shade` reads and refused the app, though no `Shade` ever stands nearer to it than to `Nook`’s.
struct SafeDIToolLibraryMakesValueInsideLoopTests: ~Copyable {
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
	mutating func generate_handsEachRoundTheLockOneModuleDoes_whenLibraryMakesItOnEveryWayBeneathTheTypeThatCannotHandItOn(reversed: Bool) async throws {
		let app = Self.app(hasWayWithoutLock: false)
		var files = [URL]()
		defer { filesToDelete += files }
		// The locks of the first three rounds that a `Shade` in a cellar reads: none, then one for each round.
		let nook = "barnBuilder.instantiate().nookBuilder.instantiate()"
		let probe = """
		{ () -> [Bool] in
			func light(of house: House) -> Lamp { house.cellarBuilder.instantiate().shelf.light as! Lamp }
			func lock(of light: Lamp) -> Lock? { (light.shade as! Shade).lock }
			let first = light(of: Root().shop.house)
			let secondNook = first.hallBuilder.instantiate().\(nook)
			let second = light(of: (secondNook.glow as! Glower).houseBuilder.instantiate())
			let thirdNook = second.hallBuilder.instantiate().\(nook)
			let third = light(of: (thirdNook.glow as! Glower).houseBuilder.instantiate())
			return [lock(of: first) == nil, lock(of: second) === secondNook.lock, lock(of: third) === thirdNook.lock]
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

	/// The same loop with plain builders, but for the one that opens the `Barn`. The library’s types hold each other directly where they
	/// can. SafeDI 2.4.6 builds this app with the right locks.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRoundTheLockOneModuleDoes_whenOnlyTheBuilderOfTheLibraryThatMakesItIsSendable(reversed: Bool) async throws {
		let app = Self.appOfPlainBuilders
		var files = [URL]()
		defer { filesToDelete += files }
		let probe = """
		{ () -> [Bool] in
			func light(of house: House) -> Lamp { house.cellar.shelf.lightBuilder.instantiate() as! Lamp }
			func lock(of light: Lamp) -> Lock? { (light.shadeBuilder.instantiate() as! Shade).lock }
			func atticHandsOnItsLock(_ house: House) -> Bool {
				let attic = house.atticBuilder.instantiate()
				return lock(of: attic.shelf.lightBuilder.instantiate() as! Lamp) === attic.lock
			}
			let firstHouse = Root().shop.house
			let first = light(of: firstHouse)
			let secondNook = first.hallBuilder.instantiate().barnBuilder.instantiate().nook
			let secondHouse = (secondNook.glow as! Glower).houseBuilder.instantiate()
			let second = light(of: secondHouse)
			let thirdNook = second.hallBuilder.instantiate().barnBuilder.instantiate().nook
			let third = light(of: (thirdNook.glow as! Glower).houseBuilder.instantiate())
			return [lock(of: first) == nil, lock(of: second) === secondNook.lock, lock(of: third) === thirdNook.lock, atticHandsOnItsLock(firstHouse), atticHandsOnItsLock(secondHouse)]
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

	/// Where the `Glow` also stands in a `Porch`, which makes no lock, a `Shade` beneath the porch would read `Hall`’s.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsDeclarationBoundOnPathToReenteringCall_whenOneWayOfTheLibraryMakesNoLock(reversed: Bool) async {
		let modules = Self.app(hasWayWithoutLock: true).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "@Received(onlyIfAvailable: true) public let lock: Lock?", in: "App", of: modules)):2: error: `Shade` receives `lock: Lock?`, which `Hall` declares between the builder for `Shelf`’s `light: any Light` (`light` of `lightSendableBuilder`) and the call by which `Glower` instantiates `House` again (`houseBuilder`), but that call passes the builder on as module `Feature` fills it, which cannot hand it `Hall`’s values. SafeDI hands the builder for `Shelf`’s `light: any Light` (`light` of `lightSendableBuilder`) only what a `@Sendable` function binds, so no value `House` receives reaches it: move the type that fulfills `Light`, and the types it instantiates, to module `Kit` or a module that `Kit` lists among its SafeDI dependencies.
			\(fixtures["Feature"]!.compilerPath(of: "Feature.swift")):\(Self.line(of: "@Instantiated public let lock: Lock", in: "Feature", of: modules)):2: note: `Hall` declares `lock: Lock` here.
			\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "@Received(onlyIfAvailable: true) public let lock: Lock?", in: "App", of: modules)):2: error: `Shade` receives `lock: Lock?`, which `Attic` declares outside the `@Sendable` function that builds `light: any Light`, and SafeDI hands the builder for `Lamp`’s `shade: any Shading` (`shade` of `shadingSendableBuilder`) only what that function binds. Move `Shade` to module `Feature` or a module that `Feature` lists among its SafeDI dependencies.
			\(fixtures["Kit"]!.compilerPath(of: "Kit.swift")):\(Self.line(of: "@Instantiated public let lock: Lock", in: "Kit", of: modules)):2: note: `Attic` declares `lock: Lock` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// A `Porch` of the library that makes its lock lazily holds the `Nook`: the `@Sendable` function in which the next round’s `Shade`
	/// stands can’t take the wrapper along.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsDeclarationBoundOnPathToReenteringCall_whenLibraryMakesTheLockLazilyAboveSendablePlace(reversed: Bool) async {
		let modules = Self.app(lockInPorch: "LazilyInstantiated<Lock>", hasWayWithoutLock: false).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "@Received(onlyIfAvailable: true) public let lock: Lock?", in: "App", of: modules)):2: error: `Shade` receives `lock: Lock?`, which `Porch` declares between the builder for `Shelf`’s `light: any Light` (`light` of `lightSendableBuilder`) and the call by which `Glower` instantiates `House` again (`houseBuilder`), but that call passes the builder on as module `Feature` fills it, which cannot hand it `Porch`’s values. SafeDI hands the builder for `Shelf`’s `light: any Light` (`light` of `lightSendableBuilder`) only what a `@Sendable` function binds, and none can bind a `LazilyInstantiated`: declare `lock` on `Porch` as `Lock`, or, to keep it lazy where `Porch` instantiates it, as `SendableLazilyInstantiated<Lock>`, which needs macOS 15, iOS 18, tvOS 18, watchOS 11 or visionOS 2.
			\(fixtures["Kit"]!.compilerPath(of: "Kit.swift")):\(Self.line(of: "@Instantiated public let lock: LazilyInstantiated<Lock>", in: "Kit", of: modules)):2: note: `Porch` declares `lock: LazilyInstantiated<Lock>` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Either form that the error above advises is captured there: a `SendableLazilyInstantiated` lock, and one made at once. Where
	/// `House` holds plain builders, no such function stands around the `Shade`, so a `LazilyInstantiated` one is, too: each round’s
	/// `Shade` reads its own round’s.
	@Test(arguments: [("SendableLazilyInstantiated<Lock>", "SendableInstantiator"), ("Lock", "SendableInstantiator"), ("LazilyInstantiated<Lock>", "Instantiator")], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRoundTheLockOneModuleDoes_whenLibraryMakesItInFormThatTheShadesFunctionCaptures(forms: (lock: String, builderOfHouse: String), reversed: Bool) async throws {
		let app = Self.app(lockInPorch: forms.lock, builderOfHouse: forms.builderOfHouse, hasWayWithoutLock: false)
		try await compareLocksOfPorches(in: app, lockOfPorch: forms.lock == "Lock" ? "lock" : "lock.instance", reversed: reversed)
	}

	/// Where Swift 5 builds the app, the `@Sendable` function captures a `LazilyInstantiated` too.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRoundTheLockOneModuleDoes_whenSwift5LetsTheShadesFunctionCaptureLazyLock(reversed: Bool) async throws {
		var app = Self.app(lockInPorch: "LazilyInstantiated<Lock>", hasWayWithoutLock: false)
		app.swiftLanguageMode = "5"
		try await compareLocksOfPorches(in: app, lockOfPorch: "lock.instance", reversed: reversed)
	}

	/// What each way of `Barn` binds is found once for the fills, so twice the nooks are twice the work.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsWhatEveryWayBindsInProportionToTheWays_whenManyNooksMakeALock() async throws {
		var counts = [Int]()
		for nookCount in [8, 16, 32] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = Self.app(nookCount: nookCount, hasWayWithoutLock: false).modules(reversed: false)
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
			}
			counts.append(work.recorded.filter { [.makingStatesInsideFills, .findingDeclarationsHiddenByReenteringCalls].contains($0.step) }.reduce(0) { $0 + $1.elementCount })
		}
		#expect(counts[0] > 0)
		#expect((counts[2] - counts[1]) * 10 <= (counts[1] - counts[0]) * 2 * 11)
	}

	/// Of `House`’s two ways to the `Lamp` only one stands in a `@Sendable` function. The walk that looks for the lock in hand comes to
	/// the `Porch` on both.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsUnreachableOpenPlace_whenOnlyOneWayToTheLampStandsInSendableFunction(reversed: Bool) async {
		let modules = Self.appOfTwoWaysToTheLamp.modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "Feature", diagnostics: { fixtures in
			"""
			\(fixtures["Feature"]!.compilerPath(of: "Feature.swift")):\(Self.line(of: "@Instantiated public let shade: any Shading", in: "Feature", of: modules)):2: error: SafeDI cannot hand every `Lamp` in `Shop`’s dependency tree what the caller of `Shop` builds for `shade: any Shading`: the tree builds `Lamp` again inside a `@Sendable` function, which cannot read it. To fix this, declare an @Instantiable type that fulfills `Shading` in module `Feature` or a module it lists among its SafeDI dependencies, so `Shop`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Hall`, `Porch` and `Nook` make their locks lazily, which a `@Sendable` function can’t take along. The `Glower` further in makes a
	/// plain one, which it can, so every `Shade` of the next round reads that one.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRoundTheLockOneModuleDoes_whenGlowerMakesPlainLockBeneathLazyOnes(reversed: Bool) async throws {
		let app = Self.appOfPlainLockBeneathLazyOnes
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops, filesToDelete: &files)
	}

	// MARK: Apps

	/// - Parameters:
	///   - nookCount: How many types of `Barn`’s tree each make a lock and hold a `Glow`.
	///   - lockInPorch: Where not `nil`, a `Porch` declares the lock as this type and holds the one `Nook`, which makes none. The
	///     `Glower` then opens a `Barn` too.
	///   - builderOfHouse: The builder that `House` holds of the `Attic` and the `Cellar`.
	///   - hasWayWithoutLock: Whether a `Porch` holds one too, without a lock.
	private static func app(nookCount: Int = 1, lockInPorch: String? = nil, builderOfHouse: String = "SendableInstantiator", hasWayWithoutLock: Bool) -> LibraryOwnTreeApp {
		let nooks = (0..<nookCount).map { $0 == 0 ? "Nook" : "Nook\($0)" }
		let nookDeclarations = nooks.map { type($0, holding: (lockInPorch == nil ? ["@Instantiated public let lock: Lock"] : []) + ["@Instantiated public let glow: any Glow"]) }
		var buildersOfBarn = nooks.map { "@Instantiated public let \($0.lowercased())Builder: SendableInstantiator<\($0)>" }
		if lockInPorch != nil {
			buildersOfBarn = ["@Instantiated public let porchBuilder: SendableInstantiator<Porch>"]
		}
		if hasWayWithoutLock {
			buildersOfBarn.append("@Instantiated public let porchBuilder: SendableInstantiator<Porch>")
		}
		let modules: [(name: String, declarations: [String])] = [
			("Kit", [
				"public protocol Light: AnyObject, Sendable {}\npublic protocol Glow: AnyObject, Sendable {}",
				type("Lock", holding: []),
				type("Shelf", holding: ["@Instantiated public let light: any Light"]),
				type("Attic", holding: ["@Instantiated public let shelf: Shelf", "@Instantiated public let lock: Lock"]),
				type("Cellar", holding: ["@Instantiated public let shelf: Shelf"]),
				type("House", "generateDependencyTree: true", holding: [
					"@Instantiated public let atticBuilder: \(builderOfHouse)<Attic>",
					"@Instantiated public let cellarBuilder: \(builderOfHouse)<Cellar>",
				]),
				nookDeclarations.joined(separator: "\n"),
				lockInPorch.map { type("Porch", holding: ["@Instantiated public let lock: \($0)", "@Instantiated public let nook: Nook"]) } ?? "",
				hasWayWithoutLock ? type("Porch", holding: ["@Instantiated public let glow: any Glow"]) : "",
				type("Barn", "generateDependencyTree: true", holding: buildersOfBarn),
			]),
			("Feature", [
				"public protocol Shading: AnyObject, Sendable {}",
				type("Lamp", "fulfillingAdditionalTypes: [(any Light).self]", conformingTo: "Light", holding: [
					"@Instantiated public let hallBuilder: SendableInstantiator<Hall>",
					"@Instantiated public let shade: any Shading",
				]),
				type("Hall", holding: [
					"@Instantiated public let lock: Lock",
					"@Instantiated public let barnBuilder: SendableInstantiator<Barn>",
				]),
				type("Glower", "fulfillingAdditionalTypes: [(any Glow).self]", conformingTo: "Glow", holding: ["@Instantiated public let houseBuilder: Instantiator<House>"]
					+ (lockInPorch == nil ? [] : ["@Instantiated public let barnBuilder: Instantiator<Barn>"])),
				type("Shop", "generateDependencyTree: true", holding: ["@Instantiated public let house: House"]),
			]),
			("App", [
				type("Shade", "fulfillingAdditionalTypes: [(any Shading).self]", conformingTo: "Shading", holding: ["@Received(onlyIfAvailable: true) public let lock: Lock?"]),
				type("Root", "isRoot: true", holding: ["@Instantiated public let shop: Shop"]),
			]),
		]
		return app(named: "makes-value-inside-loop-\((lockInPorch ?? "value").filter(\.isLetter))-\(builderOfHouse)-\(hasWayWithoutLock)", of: modules)
	}

	private static var appOfPlainBuilders: LibraryOwnTreeApp {
		app(named: "makes-value-inside-loop-of-plain-builders", of: [
			("Kit", [
				"public protocol Light: AnyObject, Sendable {}\npublic protocol Glow: AnyObject, Sendable {}",
				type("Lock", holding: []),
				type("Shelf", holding: ["@Instantiated(fulfilledByType: \"Lamp\") public let lightBuilder: ErasedInstantiator<(), any Light>"]),
				type("Attic", holding: ["@Instantiated public let lock: Lock", "@Instantiated public let shelf: Shelf"]),
				type("Cellar", holding: ["@Instantiated public let shelf: Shelf"]),
				type("House", "generateDependencyTree: true", holding: ["@Instantiated public let atticBuilder: Instantiator<Attic>", "@Instantiated public let cellar: Cellar"]),
				type("Nook", holding: ["@Instantiated public let lock: Lock", "@Instantiated public let glow: any Glow"]),
				type("Barn", "generateDependencyTree: true", holding: ["@Instantiated public let nook: Nook"]),
			]),
			("Feature", [
				"public protocol Shading: AnyObject, Sendable {}",
				type("Lamp", "fulfillingAdditionalTypes: [(any Light).self]", conformingTo: "Light", holding: [
					"@Instantiated public let hallBuilder: Instantiator<Hall>",
					"@Instantiated(fulfilledByType: \"Shade\") public let shadeBuilder: ErasedInstantiator<(), any Shading>",
				]),
				type("Hall", holding: ["@Instantiated public let lock: Lock", "@Instantiated public let barnBuilder: SendableInstantiator<Barn>"]),
				type("Glower", "fulfillingAdditionalTypes: [(any Glow).self]", conformingTo: "Glow", holding: ["@Instantiated public let houseBuilder: Instantiator<House>"]),
				type("Shop", "generateDependencyTree: true", holding: ["@Instantiated public let house: House"]),
			]),
			("App", [
				type("Shade", "fulfillingAdditionalTypes: [(any Shading).self]", conformingTo: "Shading", holding: ["@Received(onlyIfAvailable: true) public let lock: Lock?"]),
				type("Root", "isRoot: true", holding: ["@Instantiated public let shop: Shop"]),
			]),
		])
	}

	private static var appOfTwoWaysToTheLamp: LibraryOwnTreeApp {
		app(named: "makes-value-inside-loop-of-two-ways", of: [
			("Kit", [
				"public protocol Light: AnyObject, Sendable {}\npublic protocol Glow: AnyObject, Sendable {}",
				type("Lock", holding: []),
				type("Shelf", holding: ["@Instantiated public let light: any Light"]),
				type("Attic", holding: ["@Instantiated public let shelf: Shelf"]),
				type("Cellar", holding: ["@Instantiated public let shelf: Shelf"]),
				type("House", "generateDependencyTree: true", holding: ["@Instantiated public let atticBuilder: SendableInstantiator<Attic>", "@Instantiated public let cellar: Cellar"]),
				type("Nook", holding: ["@Instantiated public let glow: any Glow"]),
				type("Porch", holding: ["@Instantiated public let lock: LazilyInstantiated<Lock>", "@Instantiated public let nook: Nook"]),
				type("Barn", "generateDependencyTree: true", holding: ["@Instantiated public let porchBuilder: Instantiator<Porch>"]),
			]),
			("Feature", [
				"public protocol Shading: AnyObject, Sendable {}",
				type("Lamp", "fulfillingAdditionalTypes: [(any Light).self]", conformingTo: "Light", holding: [
					"@Instantiated public let lock: Lock",
					"@Instantiated public let hallBuilder: SendableInstantiator<Hall>",
					"@Instantiated public let shade: any Shading",
				]),
				type("Hall", holding: ["@Instantiated public let barnBuilder: SendableInstantiator<Barn>"]),
				type("Glower", "fulfillingAdditionalTypes: [(any Glow).self]", conformingTo: "Glow", holding: [
					"@Instantiated public let barnBuilder: SendableInstantiator<Barn>",
					"@Instantiated public let houseBuilder: Instantiator<House>",
				]),
				type("Shop", "generateDependencyTree: true", holding: ["@Instantiated public let house: House"]),
			]),
			appModule,
		])
	}

	private static var appOfPlainLockBeneathLazyOnes: LibraryOwnTreeApp {
		app(named: "makes-value-inside-loop-of-lazy-locks", of: [
			("Kit", [
				"public protocol Light: AnyObject, Sendable {}\npublic protocol Glow: AnyObject, Sendable {}",
				type("Lock", holding: []),
				type("Shelf", holding: ["@Instantiated public let light: any Light", "@Received(onlyIfAvailable: true) public let lock: Lock?"]),
				type("Attic", holding: ["@Instantiated public let shelf: Shelf"]),
				type("Cellar", holding: ["@Instantiated public let shelf: Shelf"]),
				type("House", "generateDependencyTree: true", holding: ["@Instantiated public let cellarBuilder: Instantiator<Cellar>", "@Instantiated public let attic: Attic"]),
				type("Nook", holding: ["@Instantiated public let glow: any Glow", "@Instantiated public let lock: LazilyInstantiated<Lock>"]),
				type("Porch", holding: ["@Instantiated public let lock: LazilyInstantiated<Lock>", "@Instantiated public let nook: Nook"]),
				type("Barn", "generateDependencyTree: true", holding: ["@Instantiated public let porch: Porch"]),
			]),
			("Feature", [
				"public protocol Shading: AnyObject, Sendable {}",
				type("Lamp", "fulfillingAdditionalTypes: [(any Light).self]", conformingTo: "Light", holding: [
					"@Instantiated public let hallBuilder: Instantiator<Hall>",
					"@Instantiated public let shade: any Shading",
				]),
				type("Hall", holding: ["@Instantiated public let barnBuilder: SendableInstantiator<Barn>", "@Instantiated public let lock: LazilyInstantiated<Lock>"]),
				type("Glower", "fulfillingAdditionalTypes: [(any Glow).self]", conformingTo: "Glow", holding: [
					"@Instantiated public let lock: Lock",
					"@Instantiated public let houseBuilder: Instantiator<House>",
					"@Instantiated public let barnBuilder: Instantiator<Barn>",
				]),
				type("Shop", "generateDependencyTree: true", holding: ["@Instantiated public let house: House"]),
			]),
			appModule,
		])
	}

	private static var appModule: (name: String, declarations: [String]) {
		("App", [
			type("Shade", "fulfillingAdditionalTypes: [(any Shading).self]", conformingTo: "Shading", holding: ["@Received(onlyIfAvailable: true) public let lock: Lock?"]),
			type("Root", "isRoot: true", holding: ["@Instantiated public let shop: Shop"]),
		])
	}

	private static func app(named name: String, of modules: [(name: String, declarations: [String])]) -> LibraryOwnTreeApp {
		let text = modules.enumerated().flatMap { index, module in
			["// module: \(module.name) package: Town"] + modules.prefix(index).map { "import \($0.name)" } + module.declarations
		}.joined(separator: "\n")
		return LibraryOwnTreeApp(name: name, text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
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

	/// Expects the locks that a `Shade` in a cellar reads in the first three rounds to be those of one module: none, then its round’s `Porch`’s.
	///
	/// - Parameter lockOfPorch: How the probe reads the lock of a `Porch`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareLocksOfPorches(in app: LibraryOwnTreeApp, lockOfPorch: String, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		let probe = """
		{ () -> [Bool] in
			func light(of house: House) -> Lamp { house.cellarBuilder.instantiate().shelf.light as! Lamp }
			func lock(of light: Lamp) -> Lock? { (light.shade as! Shade).lock }
			let first = light(of: Root().shop.house)
			let secondPorch = first.hallBuilder.instantiate().barnBuilder.instantiate().porchBuilder.instantiate()
			let second = light(of: (secondPorch.nook.glow as! Glower).houseBuilder.instantiate())
			let thirdPorch = second.hallBuilder.instantiate().barnBuilder.instantiate().porchBuilder.instantiate()
			let third = light(of: (thirdPorch.nook.glow as! Glower).houseBuilder.instantiate())
			return [lock(of: first) == nil, lock(of: second) === secondPorch.\(lockOfPorch), lock(of: third) === thirdPorch.\(lockOfPorch)]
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
}
