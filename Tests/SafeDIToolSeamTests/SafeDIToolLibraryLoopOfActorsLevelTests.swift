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

/// `Room` and `Pole` are actors that open each other: `Room` through a library type of another module, whose place `Pole` fills.
/// Each round hands both the level of `Room` in a closure, so that Swift lets their initializers take what is built from it.
struct SafeDIToolLibraryLoopOfActorsLevelTests: ~Copyable {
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

	/// The app’s closure for `Room`’s level counts its calls. A round reads the level through as many closures as lie between it
	/// and the app’s, so one that wrapped the closure of the round before would call the app’s again in each round, from
	/// deeper and deeper.
	@Test(arguments: LibraryOfRoom.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_readsTheAppsLevelOnce_whenActorsOpenEachOtherInManyRounds(library: LibraryOfRoom) async throws {
		let modules = [
			ModuleFixture(
				name: "Porches",
				packageName: "Shop",
				swiftFileContent: [
					"public protocol Post: Sendable {}",
					seamFixtureType(named: "Shed", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let post: any Post"]),
					seamFixtureType(named: "Gate", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let shed: Shed"]),
				],
			),
			ModuleFixture(
				name: "Houses",
				packageName: "Shop",
				swiftFileContent: [
					"public protocol Window {}",
					"""
					import Porches

					@Instantiable
					public actor Room: Instantiable {
					    public init(\(library.property), window: any Window) {
					        self.\(library.label) = \(library.label)
					        self.window = window
					    }

					    public func openPole() -> any Post {
					        \(library.label).instantiate()\(library.wayToPost)
					    }

					    @Instantiated let \(library.property)
					    @Instantiated let window: any Window
					}
					""",
					"""
					import Porches

					@Instantiable(fulfillingAdditionalTypes: [(any Post).self])
					public actor Pole: Instantiable, Post {
					    public init(room: Instantiator<Room>) {
					        self.room = room
					    }

					    public func openRoom() -> Room {
					        room.instantiate()
					    }

					    @Instantiated let room: Instantiator<Room>
					}
					""",
					seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let room: Instantiator<Room>"]),
				],
				dependencies: ["Porches"],
				// Swift 6 takes such actors only where every builder on the loop is `Sendable`, and those take the level itself.
				compilerSettings: VerificationCompilerSettings(swiftLanguageMode: "5"),
			),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(of: DifferentialValuePath(output: output, modules: modules), running: """
		final class Calls: @unchecked Sendable {
		    var count = 0
		}

		final class Pane: Window {}

		// Written outside the program’s top level, whose closures only the main actor can call.
		func makeHouse(counting calls: Calls) -> House {
		    House(__safeDI_windowBuilder: .init(room: { _ in
		        calls.count += 1
		        return .init(window: { _ in Pane() })
		    }))
		}

		let calls = Calls()
		var room = makeHouse(counting: calls).room.instantiate()
		for _ in 1...20 {
		    room = await (room.openPole() as! Pole).openRoom()
		}
		print("calls after 20 rounds: \\(calls.count)")
		""", filesToDelete: &filesToDelete)
		guard let printed else { return }
		#expect(printed == "calls after 20 rounds: 1\n")
	}

	// MARK: LibraryOfRoom

	enum LibraryOfRoom: CaseIterable, CustomTestStringConvertible {
		/// `Room` opens the library type whose place `Pole` fills.
		case shed
		/// `Room` opens a second library type that builds that one.
		case gate

		var testDescription: String {
			"Room opens \(label)"
		}

		var label: String {
			switch self {
			case .shed: "shed"
			case .gate: "gate"
			}
		}

		var property: String {
			switch self {
			case .shed: "shed: Instantiator<Shed>"
			case .gate: "gate: Instantiator<Gate>"
			}
		}

		var wayToPost: String {
			switch self {
			case .shed: ".post"
			case .gate: ".shed.post"
			}
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
