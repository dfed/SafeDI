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

/// What a generated public `mock()` builds where the loop it enters leads through another module’s public mock and back to
/// the mocked type. The code published SafeDI 2.4.6 wrote for these modules doesn’t compile. Under
/// `SAFEDI_SKIP_COMPILE_CHECK` only the generation runs.
struct SafeDIToolPublicMockLoopThroughTwoMocksTests: ~Copyable {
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

	/// Nothing in its module builds the `Sensor` each `Reader` needs, so `Gallery`’s mock takes a builder for it. A `Reader` opens
	/// a `Frame`, whose own mock takes what stands in its panel, here a `Gallery` again. Every round reads the sensor from that
	/// one builder, an override reaches the round its owner builds, and a content passed to `mock()` ends the loop.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsPassedSensorOnEveryRound_whenLoopLeadsThroughOtherModulesPublicMockBackToMockedType(isReversed: Bool) async throws {
		let modules = Self.modules(isReversed: isReversed)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(output: output, modules: modules),
			running: #"""
			final class Thermometer: Sensor {
			    init(_ name: String) { self.name = name }
			    let name: String
			}
			struct Picture: Content {}
			func rounds(from gallery: Gallery) -> String {
			    var described = [String]()
			    var content: any Content = gallery
			    while let gallery = content as? Gallery, described.count < 3 {
			        let reader = gallery.readerBuilder.instantiate()
			        described.append(reader.sensor.name)
			        content = reader.frameBuilder.instantiate().panel.content
			    }
			    return described.joined(separator: ", ") + ", then \(type(of: content))"
			}
			print("nothing set: \(rounds(from: .mock(sensorBuilder: { Thermometer("passed") })))")
			print("content passed: \(rounds(from: .mock(sensorBuilder: { Thermometer("passed") }, contentBuilder: { Picture() })))")
			print("reader set: \(rounds(from: .mock(sensorBuilder: { Thermometer("passed") }, safeDIOverrides: .init(readerBuilder: .init { _, frameBuilder in Reader(sensor: Thermometer("set"), frameBuilder: frameBuilder) }))))")
			"""#,
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		guard let printed else { return }
		#expect(printed == """
		nothing set: passed, passed, passed, then Gallery
		content passed: passed, then Picture
		reader set: set, passed, passed, then Gallery

		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func modules(isReversed: Bool) -> [ModuleFixture] {
		let properties = [
			"    @Instantiated public let sensor: any Sensor",
			"    @Instantiated public let frameBuilder: Instantiator<Frame>",
		]
		return [
			ModuleFixture(name: "Frames", packageName: "frames", swiftFileContentByFilePath: ["Frames.swift": """
			public protocol Content {}

			public protocol Sensor {
			    var name: String { get }
			}

			@Instantiable(generateMock: .public)
			public final class Frame: Instantiable {
			    public init(panel: Panel) {
			        self.panel = panel
			    }

			    @Instantiated public let panel: Panel
			}

			@Instantiable
			public final class Panel: Instantiable {
			    public init(content: any Content) {
			        self.content = content
			    }

			    @Instantiated public let content: any Content
			}
			"""]),
			ModuleFixture(name: "Galleries", packageName: "galleries", swiftFileContentByFilePath: ["Galleries.swift": """
			import Frames

			@Instantiable(fulfillingAdditionalTypes: [Content.self], generateMock: .public)
			public final class Gallery: Instantiable, Content {
			    init(readerBuilder: Instantiator<Reader>) {
			        self.readerBuilder = readerBuilder
			    }

			    @Instantiated public let readerBuilder: Instantiator<Reader>
			}

			@Instantiable
			public final class Reader: Instantiable {
			    public init(sensor: any Sensor, frameBuilder: Instantiator<Frame>) {
			        self.sensor = sensor
			        self.frameBuilder = frameBuilder
			    }

			\((isReversed ? properties.reversed() : properties).joined(separator: "\n"))
			}
			"""], dependencies: ["Frames"]),
		]
	}
}
