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

/// Library types that are forwarded more values than a level hands on one by one
/// (`SeamCarrierValues.maximumPositionalValues`), and hold places in `Sendable` builders: another library opens them, and
/// the app’s fills read the values. Each app is judged against the same types in one module.
struct SafeDIToolLibraryManyForwardedValuesTests: ~Copyable {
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

	@Test(arguments: ["final class", "actor"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachScreenItsOwnValues_whenPanelOpensScreen(kind: String, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			text: Self.panelText(kind: kind),
			openedValues: Self.valuesReadByFills(ofScreensBuiltBy: "Root().panel.screenBuilder.instantiate(values)"),
			reversed: reversed,
		)
	}

	@Test(arguments: ["final class", "actor"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachScreenItsOwnValues_whenScreenFillsPlaceOfPanel(kind: String, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			text: Self.filledPanelText(kind: kind),
			openedValues: Self.valuesReadByFills(ofScreensBuiltBy: "Root().home.panel.screenBuilder.instantiate(values) as! Screen"),
			reversed: reversed,
		)
	}

	/// `Page` opens two libraries that are each forwarded another of its values again, so each call leaves out another one of
	/// them, or none where `Page` is forwarded too many. `Page` may also bind more than eight values before a place of its own.
	@Test(arguments: [3, 8, 9], [(first: 0, second: 1), (first: 1, second: 0)])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachLibraryTheValuesOfItsPage_whenEachIsForwardedAnotherOfThemAgain(valueCount: Int, forwarded: (first: Int, second: Int)) async throws {
		for toolCount in [0, 9] {
			for reversed in [false, true] {
				try await expectSameValuesAsOneModule(
					text: Self.twoLibrariesText(valueCount: valueCount, forwarded: forwarded, toolCount: toolCount),
					openedValues: Self.valuesReadThroughTwoLibraries(valueCount: valueCount, forwarded: forwarded),
					reversed: reversed,
				)
			}
		}
	}

	/// The first library is an actor, and one of `Page`’s values, which no fill reads, isn’t `Sendable`. A call that is
	/// forwarded some of nine values again takes them all, and still hands the actor only what Swift lets it have. SafeDI
	/// 2.4.6’s code for such a library doesn’t compile.
	@Test(arguments: [8, 9], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsActorTheValuesOfItsPage_whenItIsForwardedOneOfThemAgain(valueCount: Int, reversed: Bool) async throws {
		let forwarded = (first: 0, second: 1)
		try await expectSameValuesAsOneModule(
			text: Self.twoLibrariesText(valueCount: valueCount, forwarded: forwarded, toolCount: 0, firstIsActor: true),
			openedValues: Self.valuesReadThroughTwoLibraries(valueCount: valueCount, forwarded: forwarded),
			reversed: reversed,
		)
	}

	/// `size` libraries are each forwarded another two of the page’s values again. Looking up which struct each call’s member
	/// takes, and which values it hands on, takes as many steps for each library more.
	@Test(arguments: [8, 40])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_looksAtEachCallAsOften_whenMoreLibrariesAreForwardedDifferentValuesAgain(valueCount: Int) async throws {
		var work = [Int]()
		for size in [7, 14, 28] {
			let pairs = (0..<valueCount).flatMap { first in (first + 1..<valueCount).map { (first, $0) } }.prefix(size)
			try await work.append(countedElements(of: .declaringLevelsOfHoleTypes, generating: [ModuleFixture(
				name: "Library",
				packageName: "shop",
				swiftFileContent: [
					"public protocol Badge {}",
					seamFixtureType(named: "Page", isSeam: true, isFinalClass: true, declarations: (0..<valueCount).map { "@Forwarded public let value\($0): Int" } + pairs.indices.map { "@Instantiated public let panel\($0)Builder: Instantiator<Panel\($0)>" }),
				] + pairs.enumerated().map { index, pair in
					seamFixtureType(named: "Panel\(index)", isSeam: true, isFinalClass: true, declarations: ["@Forwarded public let value\(pair.0): Int", "@Forwarded public let value\(pair.1): Int", "@Instantiated public let badge: any Badge"])
				},
			)]))
		}
		#expect(work[0] > 0)
		#expect(work[2] - work[1] == 2 * (work[1] - work[0]), "\(work)")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// How many elements `step` counts while the code of `modules` is generated.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func countedElements(of step: GenerationWork.Step, generating modules: [ModuleFixture]) async throws -> Int {
		let work = GenerationWorkTotals()
		var files = [URL]()
		defer { filesToDelete += files }
		_ = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(
				modules: modules,
				integration: .moduleInfo,
				compileVerification: .skipped,
				checksEveryWorldReport: false,
				filesToDelete: &files,
			)
		}
		return work.recorded.reduce(0) { $0 + ($1.step == step ? $1.elementCount : 0) }
	}

	/// Whether the fills of two pages, each built with values of its own, read those, but for the value that each library is
	/// forwarded again.
	private static func valuesReadThroughTwoLibraries(valueCount: Int, forwarded: (first: Int, second: Int)) -> String {
		"""
		(0..<2).flatMap { _ in
			let values = (\((0..<valueCount).map { "value\($0): Value\($0)()" }.joined(separator: ", ")))
			let page = Root().pageBuilder.instantiate(values)
			let (first, second) = (Value\(forwarded.first)(), Value\(forwarded.second)())
			let badge = page.firstBuilder.instantiate(first).badge as! Badge
			let label = page.secondBuilder.instantiate(second).label as! Label
			return [
				badge.value\(forwarded.first) === first, badge.value\(forwarded.second) === values.value\(forwarded.second), badge.value\(valueCount - 1) === values.value\(valueCount - 1),
				label.value\(forwarded.second) === second, label.value\(forwarded.first) === values.value\(forwarded.first), label.value\(valueCount - 1) === values.value\(valueCount - 1),
			]
		}
		"""
	}

	private static func twoLibrariesText(valueCount: Int, forwarded: (first: Int, second: Int), toolCount: Int, firstIsActor: Bool = false) -> String {
		func type(_ attribute: String, _ name: String, _ properties: [(macro: String, label: String, type: String)], conformance: String = "", isActor: Bool = false) -> String {
			"""
			@Instantiable\(attribute)
			public \(isActor ? "actor" : "final class") \(name): Instantiable\(conformance) {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(properties.map { "    \($0.macro) public \(isActor ? "nonisolated " : "")let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}
			"""
		}
		let isLibraryType = "(generateDependencyTree: true)"
		let read = Set([forwarded.first, forwarded.second, valueCount - 1]).sorted().map { (macro: "@Received", label: "value\($0)", type: "Value\($0)") }
		// The probe reads the actor’s fill from outside, so the fill and what it reads are `Sendable`.
		let conformance = firstIsActor ? ", Sendable" : ""
		let instances = (0..<valueCount).map { "Value\($0)" } + (0..<toolCount).map { "Tool\($0)" }
		return """
		// module: Base package: shop

		\(instances.map { "@Instantiable\npublic final class \($0): Instantiable\($0 == "Value2" ? "" : conformance) {\n    public init() {}\n}" }.joined(separator: "\n\n"))

		public protocol Badging\(firstIsActor ? ": Sendable" : "") {}

		public protocol Labeling {}

		\(type(isLibraryType, "First", [("@Forwarded", "value\(forwarded.first)", "Value\(forwarded.first)"), ("@Instantiated", "badge", "any Badging")], isActor: firstIsActor))

		\(type(isLibraryType, "Second", [("@Forwarded", "value\(forwarded.second)", "Value\(forwarded.second)"), ("@Instantiated", "label", "any Labeling")]))

		\(type(isLibraryType, "Page", (0..<valueCount).map { ("@Forwarded", "value\($0)", "Value\($0)") } + (0..<toolCount).map { ("@Instantiated", "tool\($0)", "Tool\($0)") } + [("@Instantiated", "firstBuilder", "Instantiator<First>"), ("@Instantiated", "secondBuilder", "Instantiator<Second>"), ("@Instantiated", "badge", "any Badging"), ("@Instantiated", "label", "any Labeling")]))

		// module: App package: shop
		import Base

		\(type("(fulfillingAdditionalTypes: [(any Badging).self])", "Badge", read, conformance: ", Badging" + conformance))

		\(type("(fulfillingAdditionalTypes: [(any Labeling).self])", "Label", read, conformance: ", Labeling"))

		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(pageBuilder: Instantiator<Page>) {
		        self.pageBuilder = pageBuilder
		    }

		    @Instantiated public let pageBuilder: Instantiator<Page>
		}
		"""
	}

	private static let valueIndices = 0..<9
	private static let forwardedType = "(\(valueIndices.map { "value\($0): Value\($0)" }.joined(separator: ", ")))"

	/// Whether the fills of two screens, each built with values of its own, read those.
	private static func valuesReadByFills(ofScreensBuiltBy building: String) -> String {
		"""
		(0..<2).flatMap { _ in
			let values = (\(valueIndices.map { "value\($0): Value\($0)()" }.joined(separator: ", ")))
			let screen = \(building)
			return [(screen.badge.instantiate() as! Badge).value8 === values.value8, (screen.label.instantiate() as! Label).value0 === values.value0]
		}
		"""
	}

	private static func panelText(kind: String) -> String {
		"""
		// module: Base package: shop

		\(valuesAndPlacesText)

		\(screenText(kind: kind, attribute: "@Instantiable(generateDependencyTree: true)", conformance: ""))

		// module: Middle package: shop
		import Base

		@Instantiable(generateDependencyTree: true)
		public final class Panel: Instantiable, @unchecked Sendable {
		    public init(screenBuilder: Instantiator<Screen>) {
		        self.screenBuilder = screenBuilder
		    }

		    @Instantiated public let screenBuilder: Instantiator<Screen>
		}

		// module: App package: shop
		import Base
		import Middle

		\(fillsText)

		\(rootText(holding: "panel", ofType: "Panel"))
		"""
	}

	private static func filledPanelText(kind: String) -> String {
		"""
		// module: Base package: shop

		public protocol Content: Sendable {}

		\(valuesAndPlacesText)

		@Instantiable(generateDependencyTree: true)
		public final class Panel: Instantiable, @unchecked Sendable {
		    public init(screenBuilder: SendableErasedInstantiator<\(forwardedType), any Content>) {
		        self.screenBuilder = screenBuilder
		    }

		    @Instantiated(fulfilledByType: "Screen") public let screenBuilder: SendableErasedInstantiator<\(forwardedType), any Content>
		}

		// module: Middle package: shop
		import Base

		\(screenText(kind: kind, attribute: "@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Content).self])", conformance: ", Content"))

		// module: Upper package: shop
		import Base
		import Middle

		@Instantiable(generateDependencyTree: true)
		public final class Home: Instantiable, @unchecked Sendable {
		    public init(panel: Panel) {
		        self.panel = panel
		    }

		    @Instantiated public let panel: Panel
		}

		// module: App package: shop
		import Base
		import Middle
		import Upper

		\(fillsText)

		\(rootText(holding: "home", ofType: "Home"))
		"""
	}

	private static let valuesAndPlacesText = valueIndices.map { index in
		"""
		@Instantiable
		public final class Value\(index): Instantiable, Sendable {
		    public init() {}
		}
		"""
	}.joined(separator: "\n\n") + """


	public protocol Badging: Sendable {}

	public protocol Labeling: Sendable {}
	"""

	private static func screenText(kind: String, attribute: String, conformance: String) -> String {
		"""
		\(attribute)
		public \(kind) Screen: Instantiable\(conformance)\(kind == "actor" ? "" : ", @unchecked Sendable") {
		    public init(\(valueIndices.map { "value\($0): Value\($0)" }.joined(separator: ", ")), badge: SendableErasedInstantiator<(), any Badging>, label: SendableErasedInstantiator<(), any Labeling>) {
		\(valueIndices.map { "        self.value\($0) = value\($0)" }.joined(separator: "\n"))
		        self.badge = badge
		        self.label = label
		    }

		\(valueIndices.map { "    @Forwarded public let value\($0): Value\($0)" }.joined(separator: "\n"))
		    @Instantiated(fulfilledByType: "Badge") public nonisolated let badge: SendableErasedInstantiator<(), any Badging>
		    @Instantiated(fulfilledByType: "Label") public nonisolated let label: SendableErasedInstantiator<(), any Labeling>
		}
		"""
	}

	private static let fillsText = """
	@Instantiable(fulfillingAdditionalTypes: [(any Badging).self])
	public final class Badge: Instantiable, Badging {
	    public init(value8: Value8) {
	        self.value8 = value8
	    }

	    @Received public let value8: Value8
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Labeling).self])
	public final class Label: Instantiable, Labeling {
	    public init(value0: Value0) {
	        self.value0 = value0
	    }

	    @Received public let value0: Value0
	}
	"""

	private static func rootText(holding label: String, ofType type: String) -> String {
		"""
		@Instantiable(isRoot: true)
		public final class Root: Instantiable, @unchecked Sendable {
		    public init(\(label): \(type)) {
		        self.\(label) = \(label)
		    }

		    @Instantiated public let \(label): \(type)
		}
		"""
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectSameValuesAsOneModule(text: String, openedValues: String, reversed: Bool) async throws {
		let app = LibraryOwnTreeApp(name: "many-forwarded-values", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, openedValues: openedValues)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}
}
