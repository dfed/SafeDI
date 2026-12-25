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

	// MARK: Private

	private var filesToDelete: [URL]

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
