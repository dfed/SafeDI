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

/// The places inside the fills of a mock's calls of another module's public mock (`ScopeGenerator.FillPlace`), read from
/// the mock root's per-type world (`MockTreeNamesFromWorld`) rather than walked from its generator tree: each cell is a mock
/// root whose call fills every builder and whose fill's tree instantiates a type no declaration fulfills, a place of a
/// builder `mock()` takes, and asserts that the world answers with every field equal to the tree's
/// (`MockTreeNamesObservation`), and the world's value of the builders the places shape; a fill whose tree holds another
/// call is refused.
struct SafeDIToolMockTreeNamesFillPlacesTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Answered

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesNames_whenFillOfCallInstantiatesTypeNothingFulfills() async throws {
		// `Screen`'s mock cannot build its `widget`, a place `Root`'s call fills with `AppWidget`, which instantiates a
		// `Gadget` nothing fulfills: a place inside the fill, which `Root`'s `mock()` takes a builder for.
		let reports = try await observingReports(of: Self.modules(appWidgetProperties: ["@Instantiated let gadget: Gadget"]))
		let report = try #require(reports.first)
		#expect(reports.count == 1)
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "builders") == "seam gadgetBuilder: @escaping () -> Gadget; seam widgetBuilder: @escaping () -> Widget")
	}

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesNames_whenFillInstantiatesTypeNothingFulfillsInsideSendableFunction() async throws {
		// `AppWidget` builds a `Panel` inside a `SendableInstantiator`'s builder function, and `Panel` instantiates the
		// `Gadget` nothing fulfills, so the place is of the `@Sendable` family.
		let reports = try await observingReports(of: Self.modules(
			appWidgetProperties: ["@Instantiated let panelBuilder: SendableInstantiator<Panel>"],
			appDeclarations: """
			@Instantiable
			public final class Panel: Instantiable {
			    public init(gadget: Gadget) {
			        self.gadget = gadget
			    }

			    @Instantiated let gadget: Gadget
			}
			""",
		))
		let report = try #require(reports.first)
		#expect(reports.count == 1)
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "builders") == "seam gadgetSendableBuilder: @escaping @Sendable () -> Gadget; seam widgetBuilder: @escaping () -> Widget")
	}

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_equalTreesNames_whenTypesBeneathFillInstantiateTwoTypesNothingFulfills() async throws {
		// `AppWidget` instantiates a `Gadget` nothing fulfills and a `Panel`, which instantiates a `Dial` nothing fulfills
		// and a `Gadget` again: two places of one hole type share one builder, beside the other type's.
		let reports = try await observingReports(of: Self.modules(
			appWidgetProperties: ["@Instantiated let panel: Panel", "@Instantiated let gadget: Gadget"],
			appDeclarations: """
			@Instantiable
			public final class Panel: Instantiable {
			    public init(dial: Dial, gadget: Gadget) {
			        self.dial = dial
			        self.gadget = gadget
			    }

			    @Instantiated let dial: Dial
			    @Instantiated let gadget: Gadget
			}

			public protocol Dial {}
			""",
		))
		let report = try #require(reports.first)
		#expect(reports.count == 1)
		#expect(report.refusal == nil)
		#expect(report.differences == [])
		#expect(report.worldValue(of: "builders") == "seam dialBuilder: @escaping () -> Dial; seam gadgetBuilder: @escaping () -> Gadget; seam widgetBuilder: @escaping () -> Widget")
	}

	// MARK: Refused

	@Test(.mocksByTheWalk)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func treeNames_refusesCallOrPlace_whenFillOfCallHoldsAnotherCall() async throws {
		// `AppWidget` instantiates `Card`, whose public mock `App` must call since `Card`'s initializer is internal: the
		// fill's tree holds a call, whose fills the world's names do not walk, so the root keeps the tree's names.
		let reports = try await observingReports(of: Self.modules(
			appWidgetProperties: ["@Instantiated let card: Card"],
			feedDeclarations: """

			@Instantiable(generateMock: .public)
			public final class Card: Instantiable {
			    init() {}
			}
			""",
		))
		let report = try #require(reports.first)
		#expect(reports.count == 1)
		#expect(report.refusal == "callOrPlace")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Feed`, which declares `Screen`'s public mock with a hole of `Widget` and the protocol `Gadget`, and `App`, whose
	/// `Root` calls it and whose `AppWidget`, with `appWidgetProperties`, fills the hole; `appDeclarations` are `App`'s others, and `feedDeclarations` `Feed`'s.
	private static func modules(appWidgetProperties: [String], appDeclarations: String = "", feedDeclarations: String = "") -> [ModuleFixture] {
		let parameters = appWidgetProperties.map { property in
			property.replacingOccurrences(of: "@Instantiated let ", with: "")
		}
		let initializerBody = parameters.map { parameter in
			let label = parameter.prefix { $0 != ":" }
			return "        self.\(label) = \(label)"
		}.joined(separator: "\n")
		return [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": """
			import SafeDI

			public protocol Widget {}

			public protocol Gadget {}

			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable {
			    init(widget: Widget) {
			        self.widget = widget
			    }

			    @Instantiated let widget: Widget
			}
			\(feedDeclarations)
			"""]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": """
			import Feed
			import SafeDI

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}

			@Instantiable(fulfillingAdditionalTypes: [Widget.self])
			public final class AppWidget: Instantiable, Widget {
			    public init(\(parameters.joined(separator: ", "))) {
			\(initializerBody)
			    }

			    \(appWidgetProperties.joined(separator: "\n    "))
			}

			\(appDeclarations)
			"""], dependencies: ["Feed"]),
		]
	}

	/// The reports of the mock root `Root` of `modules`.
	private mutating func observingReports(of modules: [ModuleFixture]) async throws -> [MockTreeNamesReport] {
		let (stream, continuation) = AsyncStream.makeStream(of: MockTreeNamesReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		try await MockTreeNamesObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
		}
		continuation.finish()
		var reports = [MockTreeNamesReport]()
		for await report in stream where report.root == "Root" {
			reports.append(report)
		}
		return reports
	}
}
