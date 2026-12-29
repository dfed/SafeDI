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

/// The labels of the builders a mock takes for the places of other modules’ public mocks that nothing fills, where a
/// `@Sendable` builder function calls those mocks. Such a function can capture no plain closure, so the builder is
/// `@Sendable`. Its label still says how the called mock takes it where only the fill of another call calls that mock, so
/// that a test written for SafeDI 2.4.6 compiles.
struct SafeDIToolPublicMockFillBuilderLabelTests: ~Copyable {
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

	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesBuilderUnderPlainLabel_whenSendableFunctionCallsMockInFillAlone(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		let hub = try await mock(of: "Hub", properties: ["@Instantiated let widgetBuilder: SendableInstantiator<Widget>"], gadgetProperties: [Self.part], order: order, running: """
		let hub = Hub.mock(partBuilder: { Part(name: "test") })
		print((hub.widgetBuilder.instantiate().gadget as! Gadget).part.name)
		""")

		#expect(hub.parameters == [
			"gadgetServiceSendableBuilder: (@Sendable () -> any GadgetService)? = nil",
			"partBuilder: @escaping @Sendable () -> Part",
			"safeDIOverrides: SafeDIOverrides = .init()",
		])
		// Nothing is printed where compile verification is off.
		if let printed = hub.printed {
			#expect(printed == "test\n")
		}
	}

	/// The called mock takes a plain and a `@Sendable` builder of one type. Each keeps its own label and its own value.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesBothBuildersUnderTheirLabels_whenMockCalledInFillTakesPlainAndSendableOne(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		let hub = try await mock(of: "Hub", properties: ["@Instantiated let widgetBuilder: SendableInstantiator<Widget>"], gadgetProperties: [Self.part, "@Instantiated(fulfilledByType: \"Part\") let spareBuilder: SendableErasedInstantiator<(), Part>"], order: order, running: """
		let hub = Hub.mock(partBuilder: { Part(name: "plain") }, partSendableBuilder: { Part(name: "sendable") })
		let gadget = hub.widgetBuilder.instantiate().gadget as! Gadget
		print(gadget.part.name, gadget.spareBuilder.instantiate(()).name)
		""")

		#expect(hub.parameters == [
			"gadgetServiceSendableBuilder: (@Sendable () -> any GadgetService)? = nil",
			"partBuilder: @escaping @Sendable () -> Part",
			"partSendableBuilder: @escaping @Sendable () -> Part",
			"safeDIOverrides: SafeDIOverrides = .init()",
		])
		if let printed = hub.printed {
			#expect(printed == "plain sendable\n")
		}
	}

	/// A call outside every fill takes the same builder, so the label says that a `@Sendable` function captures it.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesBuilderUnderSendableLabel_whenMockIsCalledOutsideFillToo(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		let hub = try await mock(of: "Hub", properties: ["@Instantiated let widgetBuilder: SendableInstantiator<Widget>", "@Instantiated let gadget: Gadget"], gadgetProperties: [Self.part], order: order, running: """
		let hub = Hub.mock(partSendableBuilder: { Part(name: "test") })
		print((hub.widgetBuilder.instantiate().gadget as! Gadget).part.name, hub.gadget.part.name)
		""")

		#expect(hub.parameters == [
			"gadgetServiceSendableBuilder: (@Sendable () -> any GadgetService)? = nil",
			"partSendableBuilder: @escaping @Sendable () -> Part",
			"safeDIOverrides: SafeDIOverrides = .init()",
		])
		if let printed = hub.printed {
			#expect(printed == "test test\n")
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let part = "@Instantiated let part: Part"

	/// What `program` prints in an app whose `App` module mocks `name`, and the parameters `name`’s `mock()` takes. `Widget` has
	/// a place for a `GadgetService`, which `Gadget` of another module fills. Neither has a public initializer, so `App` can
	/// build them through their public mocks alone.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func mock(of name: String, properties: [String], gadgetProperties: [String], order: MockLibraryTypesApplication.PropertyOrder, running program: String) async throws -> (parameters: [String], printed: String?) {
		let modules = MockLibraryTypesApplication(
			modules: [
				MockLibraryTypesApplication.Module(name: "Widgets", dependencies: [], types: """
				public protocol GadgetService: Sendable {}

				""" + Self.type("Widget", ["@Instantiated public let gadget: any GadgetService"], attribute: "@Instantiable(generateMock: .public)", initializerAccess: "")),
				MockLibraryTypesApplication.Module(name: "Gadgets", dependencies: ["Widgets"], types: """
				import Widgets

				public struct Part: Sendable {
				    public init(name: String) {
				        self.name = name
				    }

				    public let name: String
				}

				""" + Self.type("Gadget", gadgetProperties.map { $0.replacing(" let ", with: " public let ") }, attribute: "@Instantiable(fulfillingAdditionalTypes: [GadgetService.self], generateMock: .public)", initializerAccess: "", conformance: "GadgetService")),
				MockLibraryTypesApplication.Module(name: "App", dependencies: ["Widgets", "Gadgets"], types: "import Gadgets\nimport Widgets\n\n" + Self.type(name, properties, attribute: "@Instantiable(generateMock: true)", initializerAccess: "public ")),
			],
			program: { _ in "" },
		).moduleFixtures(order: order)

		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(output: output, modules: modules),
			running: program,
			filesToDelete: &filesToDelete,
		)
		let generated = output.modules["App"]?.generatedFiles["App.swift"] ?? ""
		let parameters = generated
			.split(separator: "\n")
			.drop { $0 != "    static func mock(" }
			.dropFirst()
			.prefix { !$0.hasPrefix("    )") }
			.map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " ,")) }
		return (parameters, printed)
	}

	private static func type(_ name: String, _ properties: [String], attribute: String, initializerAccess: String, conformance: String = "Sendable") -> String {
		let labelsAndTypes = properties.map { property in
			let declaration = property.components(separatedBy: " let ")[1].components(separatedBy: ": ")
			return (label: declaration[0], type: declaration[1])
		}
		return """
		\(attribute)
		public final class \(name): Instantiable, \(conformance) {
		    \(initializerAccess)init(\(labelsAndTypes.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(labelsAndTypes.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
		    }

		\(properties.map { "    " + $0 }.joined(separator: "\n"))
		}
		"""
	}
}
