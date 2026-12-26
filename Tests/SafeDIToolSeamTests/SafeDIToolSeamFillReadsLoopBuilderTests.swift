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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// A library type holds a builder of another library’s type, whose place it fills with a type that receives the builder again.
/// The function that builds that type makes the builder again at its top, and an app’s type that fills an open place beneath
/// it reads that builder, as it does where the same types stand in one module.
struct SafeDIToolSeamFillReadsLoopBuilderTests: ~Copyable {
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

	@Test(arguments: ["Instantiator", "SendableInstantiator"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenTypeOfTheAppReadsBuilderThatALibrarysFillReceives(builder: String, isReversed: Bool) async throws {
		try await expectInlineValues(builder: builder, holdsSecondBuilder: false, isReversed: isReversed)
	}

	/// The loop has a second builder, whose type receives the first, and the app’s type reads both.
	@Test(arguments: ["Instantiator", "SendableInstantiator"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenTypeOfTheAppReadsTwoBuildersOfTheLoopThatALibrarysFillReceives(builder: String, isReversed: Bool) async throws {
		try await expectInlineValues(builder: builder, holdsSecondBuilder: true, isReversed: isReversed)
	}

	/// The value that the app’s type reads has to be handed on where it needs it, too, or its initializer is passed `nil` and
	/// doesn’t compile.
	@Test(arguments: ["Instantiator", "SendableInstantiator"], [false, true])
	mutating func generate_compiles_whenTypeOfTheAppNeedsBuilderThatALibrarysFillReceives(builder: String, isReversed: Bool) async throws {
		let modules = Self.modules(builder: builder, holdsSecondBuilder: false, badgeNeedsBuilder: true, isReversed: isReversed) { $0 }
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let generated = try #require(output.modules["App"]?.generatedFiles["App.swift"])
		#expect(generated == Self.expectedApp(builder: builder))
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects `Root` to build, in the first round of the loop and in the next, the values it builds where no type is a seam.
	private mutating func expectInlineValues(builder: String, holdsSecondBuilder: Bool, isReversed: Bool, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let seamModules = Self.modules(builder: builder, holdsSecondBuilder: holdsSecondBuilder, isReversed: isReversed) { $0 }
		let inlineModules = Self.modules(builder: builder, holdsSecondBuilder: holdsSecondBuilder, isReversed: isReversed) { inlineFixture([$0])[0] }
		let output = try await executeSafeDIToolMultiModuleTest(modules: seamModules, integration: .moduleInfo, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		guard compileVerificationIsEnabled else { return }
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: seamModules),
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: ["Root()", "Root().screen.rowBuilder.instantiate()", "(Root().screen.rowBuilder.instantiate().cell as! Cell).rowBuilder.instantiate()"].map { DifferentialValueProbe($0) },
			limits: holdsSecondBuilder ? .loopsOfBuildersFuzzerGraph : DifferentialValueLimits(),
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}

	/// `Row` of `Rows` has a place that `Cell` of `Shop` fills, `Screen` of `Shop` holds `rowBuilder`, which `Cell` receives, and
	/// `Cell` leaves a place open that the app’s `RealBadge` fills. `holdsSecondBuilder` gives the loop a second member, a type that
	/// receives `rowBuilder`.
	private static func modules(builder: String, holdsSecondBuilder: Bool, badgeNeedsBuilder: Bool = false, isReversed: Bool, libraryType: (String) -> String) -> [ModuleFixture] {
		func plainType(_ name: String, _ declarations: [String], conformances: String = "") -> String {
			seamFixtureType(named: name, isFinalClass: true, declarations: isReversed ? declarations.reversed() : declarations, conformances: conformances)
		}
		func library(_ name: String, _ declarations: [String]) -> String {
			libraryType(seamFixtureType(named: name, isSeam: true, isFinalClass: true, declarations: isReversed ? declarations.reversed() : declarations))
		}
		let rowBuilder = "public let rowBuilder: \(builder)<Row>"
		let menuBuilder = "public let menuBuilder: \(builder)<Menu>"
		let reads = badgeNeedsBuilder ? "@Received" : "@Received(onlyIfAvailable: true)"
		let form = badgeNeedsBuilder ? "" : "?"
		let badge = seamFixtureType(named: "RealBadge", isFinalClass: true, declarations: ["\(reads) \(rowBuilder)\(form)"] + (holdsSecondBuilder ? ["\(reads) \(menuBuilder)\(form)"] : []), conformances: ", Badge")
			.replacingOccurrences(of: "@Instantiable", with: "@Instantiable(fulfillingAdditionalTypes: [Badge.self])")
		return [
			ModuleFixture(name: "Rows", packageName: "Shop", swiftFileContent: ["public protocol Content: AnyObject {}\n\npublic protocol Badge: AnyObject {}", library("Row", ["@Instantiated(fulfilledByType: \"Cell\") public let cell: any Content"])]),
			ModuleFixture(name: "Shop", packageName: "Shop", swiftFileContent: ([
				library("Screen", ["@Instantiated \(rowBuilder)"] + (holdsSecondBuilder ? ["@Instantiated \(menuBuilder)"] : [])),
				plainType("Cell", ["@Received \(rowBuilder)", "@Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?"] + (holdsSecondBuilder ? ["@Received \(menuBuilder)"] : []), conformances: ", Content"),
			] + (holdsSecondBuilder ? [plainType("Menu", ["@Received \(rowBuilder)"])] : [])).map { "import Rows\n\n\($0)" }, dependencies: ["Rows"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				badge,
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let screen: Screen"]),
			].map { "import Rows\nimport Shop\n\n\($0)" }, dependencies: ["Rows", "Shop"]),
		]
	}

	private static func expectedApp(builder: String) -> String {
		builder == "Instantiator" ? """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Rows)
		import Rows
		#endif
		#if canImport(Shop)
		import Shop
		#endif

		nonisolated func __safeDI_level_Row_AE4C52E2EFE4203B<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> Row.__safeDI_Cell_ContentCarrier<__safeDI_Built> {
		    .init(cell: { __safeDI_placeBuilder() })
		}

		extension Root {
		    public convenience init() {
		        func __safeDI_badgeOptionalBuilder() -> Screen.SafeDIScope_BadgeOptional.__safeDI_Builder<(any Badge)?> {
		            .init(rowBuilder_cell_ContentBuilder: { values in __safeDI_level_Row_AE4C52E2EFE4203B(__safeDI_placeBuilder: { [values_rowBuilder = values.rowBuilder] in __safeDI_rowBuilder_cell_ContentBuilder(rowBuilder: values_rowBuilder) }) })
		        }
		        func __safeDI_rowBuilder_cell_ContentBuilder(rowBuilder: Instantiator<Row>) -> Screen.SafeDIScope_BadgeOptional.Cell_Scope.__safeDI_Builder<(any Badge)?> {
		            .init(badge: { _ in RealBadge(rowBuilder: rowBuilder) })
		        }
		        func __safeDI_screen() -> Screen {
		            _ = Screen.__safeDI_Screen_419293C3701216E1.self // If this line does not compile, compile the code SafeDI generates for module Shop into Shop: under Bazel, add Shop’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen(__safeDI_badgeOptionalBuilder: __safeDI_badgeOptionalBuilder())
		        }
		        let screen: Screen = __safeDI_screen()
		        self.init(screen: screen)
		    }
		}
		""" : """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Rows)
		import Rows
		#endif
		#if canImport(Shop)
		import Shop
		#endif

		nonisolated func __safeDI_level_Row_63713ED17FC6696C<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> Row.__safeDI_Cell_ContentCarrier<__safeDI_Built> {
		    .init(cell: { __safeDI_placeBuilder() })
		}

		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_badgeOptionalSendableBuilder() -> Screen.SafeDISendableScope_BadgeOptional.__safeDI_Builder<(any Badge)?> {
		            .init(rowBuilder_cell_ContentBuilder: { values in __safeDI_level_Row_63713ED17FC6696C(__safeDI_placeBuilder: { [values_rowBuilder = values.rowBuilder] in __safeDI_rowBuilder_cell_ContentBuilder(rowBuilder: values_rowBuilder) }) })
		        }
		        @Sendable nonisolated func __safeDI_rowBuilder_cell_ContentBuilder(rowBuilder: SendableInstantiator<Row>) -> Screen.SafeDIScope_BadgeOptional.Cell_Scope.__safeDI_Builder<(any Badge)?> {
		            .init(badge: { _ in RealBadge(rowBuilder: rowBuilder) })
		        }
		        func __safeDI_screen() -> Screen {
		            _ = Screen.__safeDI_Screen_E7CC134E28191230.self // If this line does not compile, compile the code SafeDI generates for module Shop into Shop: under Bazel, add Shop’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen(__safeDI_badgeOptionalSendableBuilder: __safeDI_badgeOptionalSendableBuilder())
		        }
		        let screen: Screen = __safeDI_screen()
		        self.init(screen: screen)
		    }
		}
		"""
	}
}
