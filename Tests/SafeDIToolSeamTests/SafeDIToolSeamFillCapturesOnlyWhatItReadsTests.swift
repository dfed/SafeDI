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

/// What a closure of an app’s call of a library keeps of the values the library hands it. A library with more than eight
/// values at a place hands them as one struct, and an object of the library’s that nothing else holds lives as long as a
/// closure that captures the struct, so a closure that outlives the call captures only what it reads.
struct SafeDIToolSeamFillCapturesOnlyWhatItReadsTests: ~Copyable {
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

	@Test
	mutating func generate_capturesOnlyTheValueTheFillReads_whenPlaceIsHeldInInstantiator() async throws {
		// An instantiator builds a type that is `Instantiable`, which a protocol the library declares for a place is not.
		let modules = [
			Self.feature([
				"open class Panel: Instantiable {\n    public init() {}\n}",
				seamFixtureType(named: "Screen", isSeam: true, declarations: Self.values(store: "Store") + ["@Instantiated public let panelBuilder: Instantiator<Panel>"]),
			]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				"""
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [Panel.self], conformsElsewhere: true)
				public final class LivePanel: Panel {
				    public init(store: Store) {
				        self.store = store
				        super.init()
				    }

				    @Received let store: Store
				}
				""",
				"import Feature\n" + seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let screen: Screen"]),
			], dependencies: ["Feature"]),
		]
		#expect(try await levelMembers(in: modules) == [
			".init(panelBuilder: { values in { [values_store = values.store] _ in __safeDI_panelBuilder_(store: values_store) } })",
		])
	}

	@Test
	mutating func generate_capturesOnlyTheValueAnInnerLibrarysFillReads_whenLevelIsMadeInFunctionDeclaredOncePerModule() async throws {
		// The app fills `place` beneath `LiveNest`, which `Feature` fills `Inner`’s place with.
		let modules = [
			ModuleFixture(name: "Core", packageName: "Shop", swiftFileContent: [
				"public protocol Nest {}",
				seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated public let nest: any Nest"]),
			]),
			Self.feature([
				Self.fulfilling("Nest", seamFixtureType(named: "LiveNest", declarations: ["@Instantiated public let place: any Place"], conformances: ", Nest")),
				seamFixtureType(named: "Screen", isSeam: true, declarations: Self.values(store: "Store") + ["@Instantiated public let inner: Inner"]),
			], importing: ["Core"]),
			Self.app(live: "@Received public let store: Store", calling: ["Core", "Feature"]),
		]
		#expect(try await levelMembers(in: modules) == [
			".init(nest: { __safeDI_placeBuilder() })",
			".init(inner_nestBuilder: { values in __safeDI_level_Inner_A5F97A6DE379DBF4(__safeDI_placeBuilder: { [values_store = values.store] in __safeDI_inner_nestBuilder(store: values_store) }) })",
			".init(place: { _ in Live(store: store) })",
		])
	}

	@Test
	mutating func generate_capturesOnlyTheValueItWraps_whenFillTakesWrapperThatOnlyTheOtherPlaceHands() async throws {
		let place = "@Instantiated public let place: any Place"
		let modules = [
			Self.feature([
				seamFixtureType(named: "One", declarations: Self.values(store: "Store") + [place]),
				seamFixtureType(named: "Two", declarations: Self.values(store: "LazilyInstantiated<Store>") + [place]),
				seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated public let one: One", "@Instantiated public let two: Two"]),
			]),
			Self.app(live: "@Instantiated public let readerBuilder: Instantiator<Reader>"),
		]
		#expect(try await levelMembers(in: modules) == [
			".init(one: __safeDI_one(), two: { values_one in __safeDI_two() })",
			".init(place: { values in __safeDI_place(store: { [values_store = values.store] in LazilyInstantiated<Store> { values_store } }) })",
			".init(place: { values in __safeDI_place(store: { [values_store = values.store] in values_store }) })",
		])
	}

	@Test
	mutating func generate_capturesOnlyTheValueTheFillReads_whenStructHoldsItInTheStructOfAnEarlierPlace() async throws {
		// `Later` receives what `place` builds, so the place of `panelBuilder` hands one value more than that of `place`: a
		// struct of its own, which holds the other's.
		let modules = [
			Self.feature([
				"open class Panel: Instantiable {\n    public init() {}\n}",
				seamFixtureType(named: "Later", declarations: ["@Received public let place: any Place"]),
				seamFixtureType(named: "Screen", isSeam: true, declarations: Self.values(store: "Store") + ["@Instantiated public let place: any Place", "@Instantiated public let later: Later", "@Instantiated public let panelBuilder: Instantiator<Panel>"]),
			]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				"""
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [Panel.self], conformsElsewhere: true)
				public final class LivePanel: Panel {
				    public init(store: Store, later: Later) {
				        self.store = store
				        self.later = later
				        super.init()
				    }

				    @Received let store: Store
				    @Received let later: Later
				}
				""",
				"import Feature\n" + Self.fulfilling("Place", seamFixtureType(named: "Live", declarations: ["@Received public let store: Store"], conformances: ", Place")),
				"import Feature\n" + seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let screen: Screen"]),
			], dependencies: ["Feature"]),
		]
		#expect(try await levelMembers(in: modules) == [
			".init(place: { values in Live(store: values.store) })",
			".init(panelBuilder: { values in { [values1_store = values.previous.store, values_later = values.later] _ in __safeDI_panelBuilder_(store: values1_store, later: values_later) } })",
		])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Nine values, the first of type `store`.
	private static func values(store: String) -> [String] {
		["@Instantiated public let store: \(store)"] + (1...8).map { "@Instantiated public let value\($0): Value\($0)" }
	}

	private static func fulfilling(_ protocolName: String, _ type: String) -> String {
		type.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [\(protocolName).self])\n")
	}

	private static func feature(_ types: [String], importing imports: [String] = []) -> ModuleFixture {
		ModuleFixture(
			name: "Feature",
			packageName: "Shop",
			swiftFileContent: (["public protocol Place {}", seamFixtureType(named: "Store", declarations: [])] + (1...8).map { seamFixtureType(named: "Value\($0)", declarations: []) } + types).map { type in
				imports.map { "import \($0)\n" }.joined() + type
			},
			dependencies: imports,
		)
	}

	/// `Live`, which declares `live`, fills `place` beneath `Root`’s `screen`; `Reader` reads `store`.
	private static func app(live: String, calling libraries: [String] = ["Feature"]) -> ModuleFixture {
		ModuleFixture(
			name: "App",
			packageName: "Shop",
			swiftFileContent: [
				seamFixtureType(named: "Reader", declarations: ["@Received public let store: Store"]),
				fulfilling("Place", seamFixtureType(named: "Live", declarations: [live], conformances: ", Place")),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let screen: Screen"]),
			].map { "import Feature\n\($0)" },
			dependencies: libraries,
		)
	}

	/// The carriers and builder structs the app’s root forms, in order. Only these lines are compared, since only they hold the
	/// capture lists the tests are about.
	private mutating func levelMembers(in modules: [ModuleFixture]) async throws -> [String] {
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		return try #require(output.modules["App"]?.generatedFiles["App.swift"])
			.split(separator: "\n")
			.map { $0.trimmingCharacters(in: .whitespaces) }
			.filter { $0.hasPrefix(".init(") }
	}
}
