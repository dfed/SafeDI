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
@testable import SafeDIToolTestSupport

/// `House` opens `C1`, which opens `C2`, and so on until the last one opens `C1` again, each through an `ErasedInstantiator`.
/// Every one of them is a library type of a module of its own that sees none of the others: `Top`, which builds `House`, is the
/// first that sees them all. So `Top` alone can lead from one round of the ring to the next, through what each module’s
/// builder returns. It handed on the builder itself where the level that the builder makes was needed, which didn’t compile.
/// The app’s module lists every module beneath it, as one that declares a root has to.
struct SafeDIToolLibrariesInRingTests: ~Copyable {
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

	@Test(arguments: [2, 3], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceOutInEveryRound_whenAppFillsNoPlaceOfRing(moduleCount: Int, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Ring(moduleCount: moduleCount, lampModule: 1, isFilled: false), reversed: reversed)
	}

	@Test(arguments: [2, 3], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceOutInEveryRound_whenAppFillsNoPlaceOfRingEnteredInModuleBeneathIt(moduleCount: Int, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Ring(moduleCount: moduleCount, lampModule: 1, isFilled: false, isEntryBeneath: true), reversed: reversed)
	}

	@Test(arguments: [2, 3], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValueOfItsRound_whenModuleOfThePlaceMakesIt(moduleCount: Int, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Ring(moduleCount: moduleCount, lampModule: 1), reversed: reversed)
	}

	@Test(arguments: [2, 3], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValueOfItsRound_whenModuleOfRequiredPlaceMakesIt(moduleCount: Int, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Ring(moduleCount: moduleCount, lampModule: 1, isRequired: true), reversed: reversed)
	}

	@Test(arguments: [(3, [1]), (2, [1, 2]), (3, [1, 2, 3])], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValueOfItsRound_whenBuildersOfRingForwardValues(ring: (moduleCount: Int, forwardingModules: [Int]), reversed: Bool) async throws {
		// The level of a later round is what the builder of the round before returns for the value it is called with.
		try await expectSameValuesAsOneModule(Ring(moduleCount: ring.moduleCount, lampModule: 1, forwardingModules: ring.forwardingModules), reversed: reversed)
	}

	/// One module hands `Window` the `Lamp` from the second round on. The place’s builder, which `Top` passes up, takes none, and
	/// SafeDI 2.4.6 refuses the app alike.
	@Test(arguments: [(2, true, "Erased"), (2, false, "Erased"), (2, true, "Lazily"), (2, false, "Lazily"), (2, false, "SendableErased"), (3, true, "Erased"), (3, false, "Erased")], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValueBuiltAbovePassedUpPlace_whenLastModuleOfRingMakesIt(ring: (moduleCount: Int, isRequired: Bool, firstBuilder: String), reversed: Bool) async {
		let count = ring.moduleCount
		let modules = Ring(moduleCount: count, lampModule: count, isRequired: ring.isRequired, firstBuilder: ring.firstBuilder).app.modules(reversed: reversed)
		let type = ring.isRequired ? "any V" : "(any V)?"
		let builder = ring.isRequired ? "vBuilder" : "vOptionalBuilder"
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "public let lamp: Lamp?", in: "App", of: modules)):2: error: `Window` receives `lamp: Lamp?`, which `C\(count)` builds above `Street`’s call of `C1`, but `Street` passes the builder for `C1`’s `value: \(type)` (`value` of `\(builder)`) on from its own caller, which cannot hand it that value. Declare `@Received(onlyIfAvailable: true) let lamp: Lamp?` on `C1`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `V` in module `Top` or a module it lists among its SafeDI dependencies, so `Street` fills the builder itself.
			\(fixtures["M\(count)"]!.compilerPath(of: "M\(count).swift")):\(Self.line(of: "public let lamp: Lamp", in: "M\(count)", of: modules)):2: note: `C\(count)` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [2, 3], [false, true])
	mutating func generate_throwsValueBuiltAbovePassedUpPlace_whenLastModuleOfRingEnteredInModuleBeneathItMakesIt(moduleCount: Int, reversed: Bool) async {
		await assertRefusesLampOfLastModule(moduleCount: moduleCount, isEntryBeneath: true, reversed: reversed)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// One module hands `Window` the `Lamp` from the second round on. The place’s builder, which `Street` passes up, takes none.
	private mutating func assertRefusesLampOfLastModule(moduleCount: Int, isEntryBeneath: Bool, reversed: Bool) async {
		let modules = Ring(moduleCount: moduleCount, lampModule: moduleCount, isEntryBeneath: isEntryBeneath).app.modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: {
			"""
			\($0["App"]!["App.swift"]):\(moduleCount + 6):2: error: `Window` receives `lamp: Lamp?`, which `C\(moduleCount)` builds above `Street`’s call of `C1`, but `Street` passes the builder for `C1`’s `value: (any V)?` (`value` of `vOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received(onlyIfAvailable: true) let lamp: Lamp?` on `C1`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `V` in module `Top` or a module it lists among its SafeDI dependencies, so `Street` fills the builder itself.
			\($0["M\(moduleCount)"]!["M\(moduleCount).swift"]):\(reversed ? 5 : 6):2: note: `C\(moduleCount)` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	private static func line(of declaration: String, in moduleName: String, of modules: [ModuleFixture]) -> Int {
		let content = modules.first { $0.name == moduleName }!.swiftFileContentByFilePath["\(moduleName).swift"]!
		return content.split(separator: "\n", omittingEmptySubsequences: false).firstIndex { $0.contains(declaration) }! + 1
	}

	/// Compiles `ring` in its modules and in one, and expects the same objects in every round.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectSameValuesAsOneModule(_ ring: Ring, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: ring.app.name,
			modules: ring.app.modules(reversed: reversed),
			oneModule: ring.app.oneModule(reversed: reversed),
			probe: ring.app.probe,
			filesToDelete: &files,
		)
	}

	private struct Ring {
		/// How many modules open one another. `C1` declares the place, `value`.
		let moduleCount: Int
		/// Which of them makes a `Lamp`, which the app’s `Window` reads if it’s handed one.
		let lampModule: Int
		var isRequired = false
		var isFilled = true
		/// Whether `House` is a library type of the module beneath the ring, and not a type of `Top`’s.
		var isEntryBeneath = false
		/// What `C1` opens the next one through: an `ErasedInstantiator`, a `SendableErasedInstantiator` or a `LazilyInstantiated`.
		var firstBuilder = "Erased"
		/// Which of them are forwarded an `Int`, by which the test tells the rounds apart.
		var forwardingModules = [Int]()

		var app: LibraryOwnTreeApp {
			LibraryOwnTreeApp(name: "libraries-in-ring", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, openedValues: forwardingModules.isEmpty ? nil : stages, dependsOnlyOnImports: true)
		}

		/// What two rounds of the ring and a half build, each opened with a value of its own.
		private var stages: String {
			let count = moduleCount * 5 / 2
			let first = "let stage1 = Root().street.house.p1Builder.instantiate(\(forwardingModules.contains(1) ? "1" : "()"))"
			let later = (2...count).map { "let stage\($0) = stage\($0 - 1).opened(with: \($0))" }
			return "{ \(([first] + later).joined(separator: "; ")); return [\((1...count).map { "stage\($0)" }.joined(separator: ", "))] as [any Sendable] }()"
		}

		private var text: String {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let house = type.type("House", isLibraryType: isEntryBeneath, [opening(1)])
			let modules = (1...moduleCount).map { number in
				let next = number % moduleCount + 1
				return """
				// module: M\(number) package: shop
				import Base
				\(type.type("C\(number)", isLibraryType: true, conformance: "P\(number)", fulfilling: "P\(number)", [opening(next, through: number == 1 ? firstBuilder : "Erased")]
						+ (number == lampModule ? ["@Instantiated let lamp: Lamp"] : [])
						+ (number == 1 ? [isRequired ? "@Instantiated let value: any V" : "@Instantiated(onlyIfAvailable: true) let value: (any V)?"] : [])
						+ (forwardingModules.contains(number) ? ["@Forwarded let id\(number): Int"] : [])))
				extension C\(number) {
					public func opened(with value: Int) -> any P\(next) { p\(next)Builder\(number == 1 && firstBuilder == "Lazily" ? ".instance" : ".instantiate(\(forwardingModules.contains(next) ? "value" : "()"))") }
				}
				"""
			}
			return """
			// module: Base package: shop
			\((1...moduleCount).map { "public protocol P\($0): Sendable { func opened(with value: Int) -> any P\($0 % moduleCount + 1) }" }.joined(separator: "\n"))
			public protocol V: Sendable {}
			\(type.type("Lamp", []))
			\(isEntryBeneath ? house : "")
			\(modules.joined(separator: "\n"))
			// module: Top package: shop
			import Base
			\((1...moduleCount).map { "import M\($0)" }.joined(separator: "\n"))
			\(isEntryBeneath ? "" : house)
			\(type.type("Street", isLibraryType: true, ["@Instantiated let house: House"]))
			// module: App package: shop
			import Base
			\((1...moduleCount).map { "import M\($0)" }.joined(separator: "\n"))
			import Top
			\(isFilled ? type.type("Window", conformance: "V", fulfilling: "V", ["@Received(onlyIfAvailable: true) let lamp: Lamp?"]) : "")
			\(type.type("Root", isRoot: true, ["@Instantiated let street: Street"]))
			"""
		}

		/// The builder by which a type opens the ring’s type `number`, which the module that declares the builder can’t name.
		private func opening(_ number: Int, through builder: String = "Erased") -> String {
			if builder == "Lazily" {
				"@Instantiated let p\(number)Builder: LazilyInstantiated<any P\(number)>"
			} else {
				"@Instantiated(fulfilledByType: \"C\(number)\") let p\(number)Builder: \(builder)Instantiator<\(forwardingModules.contains(number) ? "Int" : "()"), any P\(number)>"
			}
		}
	}
}
