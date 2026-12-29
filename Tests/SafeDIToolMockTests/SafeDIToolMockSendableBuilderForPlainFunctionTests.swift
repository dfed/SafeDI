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

/// Mocks of one module that take the builder of the same value in different forms: one takes it as `@Sendable`, the other as a
/// plain closure. A type both build has a function for each form, and each mock's functions read the builder that mock takes.
/// Each app is compiled in Swift 6 mode and compared by what its mocks hold.
struct SafeDIToolMockSendableBuilderForPlainFunctionTests: ~Copyable {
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

	/// Nothing in the module builds `any Paint`. `Barn` builds `Box` in a `@Sendable` function and in an ordinary one, so its
	/// mock takes only the `@Sendable` builder, which the ordinary function calls too. `Shed`’s mock takes a plain one.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsEachValueWithTheBuilderItTakes_whenAnotherMockTakesPlainBuilderOfTheValue() async throws {
		try await expectReleasedValues(
			of: [
				ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
					Self.paint,
					releasedValueType(named: "Box", conformances: ", Sendable", declarations: ["@Instantiated let paint: any Paint"]),
					releasedValueType(named: "Shed", attribute: "generateDependencyTree: true, generateMock: true", conformances: ", Sendable", declarations: ["@Instantiated let paint: any Paint"]),
					releasedValueType(named: "Barn", attribute: "generateDependencyTree: true, generateMock: true", conformances: ", Sendable", declarations: ["@Instantiated let boxBuilder: SendableInstantiator<Box>", "@Instantiated let box: Box"]),
				], activeCompilationConditions: ["DEBUG"]),
			],
			showing: #"""
			let plain = walk.passed(Stain())
			walk.show("Shed.mock", Shed.mock(paintBuilder: { plain }))
			let stain = walk.passed(Stain())
			walk.show("Barn.mock", Barn.mock(paintSendableBuilder: { stain }))
			"""#,
			printed: #"""
			Shed.mock = Shed#1
			Shed#1: paint=Stain passed
			Barn.mock = Barn#1
			Barn#1: boxBuilder=builder box=Box#1
			Barn#1.boxBuilder() = Box#2
			Box#2: paint=Stain passed
			Box#1: paint=Stain passed
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Room`’s module leaves `panel` to its callers, so the mocks call `Room`’s with a `Wall`, whose `paint` nothing builds.
	/// `Attic` builds `Room` only in a `@Sendable` function and its mock takes only the `@Sendable` builder; `Den`’s takes a
	/// plain one.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWhatItPassesToAnotherModulesMockWithTheBuilderItTakes_whenAnotherMockTakesPlainBuilderOfTheValue() async throws {
		try await expectReleasedValues(
			of: [
				ModuleFixture(name: "Feature", packageName: "Feature", swiftFileContent: [
					"""
					public protocol Panel: Sendable {}
					""",
					"""
					@Instantiable(generateDependencyTree: true, generateMock: .public)
					public final class Room: Instantiable, Sendable {
					    init(panel: any Panel) {
					        self.panel = panel
					    }

					    @Instantiated public let panel: any Panel
					}
					""",
				]),
				ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
					Self.paint,
					releasedValueType(importing: "Feature", named: "Wall", attribute: "fulfillingAdditionalTypes: [Panel.self]", conformances: ", Panel", declarations: ["@Instantiated let paint: any Paint"]),
					releasedValueType(importing: "Feature", named: "Den", attribute: "generateMock: true", conformances: ", Sendable", declarations: ["@Instantiated let room: Room"]),
					releasedValueType(importing: "Feature", named: "Attic", attribute: "generateMock: true", conformances: ", Sendable", declarations: ["@Instantiated let roomBuilder: SendableInstantiator<Room>"]),
				], dependencies: ["Feature"], activeCompilationConditions: ["DEBUG"]),
			],
			showing: #"""
			let plain = walk.passed(Stain())
			walk.show("Den.mock", Den.mock(paintBuilder: { plain }))
			let stain = walk.passed(Stain())
			walk.show("Attic.mock", Attic.mock(paintSendableBuilder: { stain }))
			"""#,
			printed: #"""
			Den.mock = Den#1
			Den#1: room=Room#1
			Room#1: panel=Wall#1
			Wall#1: paint=Stain passed
			Attic.mock = Attic#1
			Attic#1: roomBuilder=builder
			Attic#1.roomBuilder() = Room#2
			Room#2: panel=Wall#2
			Wall#2: paint=Stain passed
			"""#,
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let paint = """
	public protocol Paint: AnyObject, Sendable {}

	public final class Stain: Paint {
	    public init() {}
	}
	"""
}
