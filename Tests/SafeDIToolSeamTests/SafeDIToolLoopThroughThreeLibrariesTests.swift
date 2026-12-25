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

/// A loop through three libraries, `B` -> `C` -> `A` -> `B`, each a library type of its own module, that closes over a place
/// each of them fills for the one beneath: `C` fills `B`'s, and `A` fills `C`'s. One of the three also declares a `gone` that
/// only the app can build. The modules' generated code has to hand every later round of the loop what it handed the first, as
/// one module does, with the properties as written and with every type's in reverse.
struct SafeDIToolLoopThroughThreeLibrariesTests: ~Copyable {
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

	@Test(arguments: ["A", "B", "C"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsValueInEveryRound_whenLibraryDeclaresItOnlyIfAvailableAndAppBuildsIt(holder: String, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.app(holder: holder), reversed: reversed)
	}

	@Test(arguments: ["A", "B", "C"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesValueOutInEveryRound_whenLibraryDeclaresItOnlyIfAvailableAndAppDoesNotBuildIt(holder: String, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.app(holder: holder, buildsGone: false), reversed: reversed)
	}

	@Test(arguments: ["A", "B", "C"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsValueInEveryRound_whenLibraryRequiresIt(holder: String, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.app(holder: holder, requiresGone: true), reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsValueInEveryRound_whenFirstLibraryAlsoBuildsItself(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.app(holder: "C", firstLibraryBuildsItself: true), reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_generatesCodeThatCompiles_whenLoopClosesOverSendableBuilder(reversed: Bool) async throws {
		// A later round gets `nil` for `gone`, as on 2.4.6: `C` builds `A` inside a `@Sendable` function, and `A` publishes no
		// `Sendable` level that leads back to the places of its own initializer.
		_ = try await executeSafeDIToolMultiModuleTest(
			modules: Self.app(holder: "C", closingBuilder: "SendableErasedInstantiator").modules(reversed: reversed),
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsLevelCannotBeHanded_whenLoopClosesOverSendableBuilderAndLibraryRequiresValue(reversed: Bool) async {
		// The error stands where the module being built leads to the place, at the property of `A` that builds `B`, not at `gone` in
		// `Middle`, whose file a project may not even have.
		let modules = Self.app(holder: "C", requiresGone: true, closingBuilder: "SendableErasedInstantiator").modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "Upper", diagnostics: { fixtures in
			"""
			\(fixtures["Upper"]!["Upper.swift"]):10:5: error: SafeDI cannot hand every `C` in `C`’s dependency tree what the caller of `C` builds for `gone: any Gone`: the tree builds `C` again inside a `@Sendable` function, which cannot read it. To fix this, declare an @Instantiable type that fulfills `Gone` in module `Upper` or a module it lists among its SafeDI dependencies, so `C`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsLevelCannotBeHandedForFirstPlace_whenAnotherTypeOfTheLibraryDeclaresTheSamePlace(reversed: Bool) async {
		// `Keeper`, which `C` builds, declares a `gone` too. The error names the one of `C`, once, and stands where `A` builds `B`.
		let modules = Self.app(holder: "C", requiresGone: true, secondTypeDeclaresGone: true, closingBuilder: "SendableErasedInstantiator").modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "Upper", diagnostics: { fixtures in
			"""
			\(fixtures["Upper"]!["Upper.swift"]):10:5: error: SafeDI cannot hand every `C` in `C`’s dependency tree what the caller of `C` builds for `gone: any Gone`: the tree builds `C` again inside a `@Sendable` function, which cannot read it. To fix this, declare an @Instantiable type that fulfills `Gone` in module `Upper` or a module it lists among its SafeDI dependencies, so `C`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects three rounds of the loop to hold what they hold where the same types are one module.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectSameValuesAsOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			filesToDelete: &filesToDelete,
		)
	}

	/// The loop, with `gone` declared by the library type `holder`.
	private static func app(
		holder: String,
		requiresGone: Bool = false,
		buildsGone: Bool = true,
		firstLibraryBuildsItself: Bool = false,
		secondTypeDeclaresGone: Bool = false,
		closingBuilder: String = "ErasedInstantiator",
	) -> LibraryOwnTreeApp {
		func type(_ name: String, arguments: String? = nil, fulfilling fulfilled: String? = nil, declaring declarations: [String]) -> String {
			let allArguments = [arguments, fulfilled.map { "fulfillingAdditionalTypes: [\($0).self]" }].compactMap(\.self)
			return seamFixtureType(named: name, isFinalClass: true, declarations: declarations, conformances: (fulfilled.map { ", \($0)" } ?? "") + ", @unchecked Sendable")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable\(allArguments.isEmpty ? "" : "(\(allArguments.joined(separator: ", ")))")\n")
		}
		func library(_ name: String, fulfilling fulfilled: String?, declaring declarations: [String]) -> String {
			let gone = requiresGone ? "@Instantiated public let gone: any Gone" : "@Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?"
			return type(name, arguments: "generateDependencyTree: true", fulfilling: fulfilled, declaring: declarations + (name == holder ? [gone] : []))
		}
		let modules = [
			"// module: Base package: Shop\npublic protocol Gone: Sendable {}\npublic protocol CP: Sendable {}",
			library("B", fulfilling: nil, declaring: ["@Instantiated public let c: any CP"] + (firstLibraryBuildsItself ? ["@Instantiated public let bBuilder: Instantiator<B>"] : [])),
			"// module: Middle package: Shop\nimport Base\npublic protocol AP: Sendable {}",
			library("C", fulfilling: "CP", declaring: ["@Instantiated(fulfilledByType: \"A\") public let aBuilder: \(closingBuilder)<(), any AP>"] + (secondTypeDeclaresGone ? ["@Instantiated public let keeper: Keeper"] : [])),
		] + (secondTypeDeclaresGone ? [type("Keeper", declaring: ["@Instantiated public let gone: any Gone"])] : []) + [
			"// module: Upper package: Shop\nimport Base\nimport Middle",
			library("A", fulfilling: "AP", declaring: ["@Instantiated public let b: B"]),
			"// module: App package: Shop\nimport Base\nimport Middle\nimport Upper",
			type("Root", arguments: "isRoot: true", declaring: ["@Instantiated public let a: A"]),
		] + (buildsGone ? [type("LiveGone", fulfilling: "Gone", declaring: [])] : [])
		return LibraryOwnTreeApp(
			name: "loop-through-three-libraries-\(holder)",
			text: modules.joined(separator: "\n\n"),
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			openedValues: "{ let first = Root().a; let second = (first.b.c as! C).aBuilder.instantiate() as! A; let third = (second.b.c as! C).aBuilder.instantiate() as! A; return [first, second, third] }()",
		)
	}
}
