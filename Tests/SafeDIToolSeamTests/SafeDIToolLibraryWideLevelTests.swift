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

/// A library type, `Room`, whose level binds more values than it hands on one by one, so each struct of them holds the one
/// before it (`SeamCarrierValues`). Another library fills all but a few of its doors, so the app is told of a few of the
/// structs, and its `Pane` reads values out of those it isn’t told of. Each app is judged against the same types in one
/// module.
struct SafeDIToolLibraryWideLevelTests: ~Copyable {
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

	@Test(arguments: Shape.all, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsAppsTypeTheValuesBeforeEveryDoor_whenLibraryBetweenFillsTheOtherDoors(shape: Shape, reversed: Bool) async throws {
		try await compareWithOneModule(shape, reversed: reversed, integration: .moduleInfo)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsAppsTypeTheValuesBeforeEveryDoor_whenPluginBuildsTheApp(reversed: Bool) async throws {
		try await compareWithOneModule(Shape.all[0], reversed: reversed, integration: .swiftPackagePlugin)
	}

	/// The app looks up the structs of each member that it is told of, however many `Room` has.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksUpStructsInProportionToTheOpenDoors_whenRoomHasManyDoors() async throws {
		var steps = [[Int]]()
		for openCount in [2, 4, 8] {
			var stepsOfApp = [Int]()
			for doorCount in [16, 32, 64] {
				let app = Shape(name: "many-doors", doorCount: doorCount, openDoors: Array(0..<openCount), builders: [.value]).app
				let workLog = GenerationWorkLog(of: [.declaringLevelsOfHoleTypes])
				try await GenerationWork.$observer.withValue(workLog.observer) {
					_ = try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
				}
				stepsOfApp.append(workLog.recorded.map(\.elementCount).reduce(0, +))
			}
			steps.append(stepsOfApp)
		}
		#expect(steps == [[338, 642, 1_250], [378, 682, 1_290], [458, 762, 1_370]])
	}

	// MARK: Internal

	/// An app around a `Room` of `doorCount` doors.
	struct Shape: CustomTestStringConvertible {
		enum Builder {
			case value
			case lazy
			case erased
			case sendable
		}

		let name: String
		let doorCount: Int
		/// The doors whose types have a window, which only the app has a type for.
		let openDoors: [Int]
		/// The builders of the doors in turn.
		let builders: [Builder]
		/// How many porches `House`, which opens `Room`, leaves to `Street`, a library above it, those of `openDoors` with a
		/// window too, or `nil` where the app opens `House`.
		var porchCount: Int?

		static let all = [
			Shape(name: "nine doors", doorCount: 9, openDoors: [7], builders: [.value]),
			Shape(name: "doors of every builder", doorCount: 12, openDoors: [1, 7, 10], builders: [.value, .lazy, .erased, .sendable]),
			Shape(name: "nine doors beneath two libraries", doorCount: 9, openDoors: [6], builders: [.lazy, .value], porchCount: 0),
			Shape(name: "two wide libraries", doorCount: 9, openDoors: [4], builders: [.value, .erased], porchCount: 11),
		]

		var testDescription: String {
			name
		}

		var app: LibraryOwnTreeApp {
			LibraryOwnTreeApp(name: "wide-level", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true)
		}

		private var text: String {
			let places = (0..<doorCount).map { "Door\($0)" } + (0..<(porchCount ?? 0)).map { "Porch\($0)" }
			let doors = (0..<doorCount).map { index in
				switch builders[index % builders.count] {
				case .value: "@Instantiated public let door\(index): any Door\(index)"
				case .lazy: "@Instantiated public let door\(index): LazilyInstantiated<any Door\(index)>"
				case .erased: "@Instantiated(fulfilledByType: \"DoorType\(index)\") public let door\(index): ErasedInstantiator<(), any Door\(index)>"
				case .sendable: "@Instantiated(fulfilledByType: \"DoorType\(index)\") public let door\(index): SendableErasedInstantiator<(), any Door\(index)>"
				}
			}
			var modules = [Self.module("Base", importing: [], [
				"public protocol Window: AnyObject, Sendable {}",
				places.map { "public protocol \($0): AnyObject, Sendable {}" }.joined(separator: "\n"),
				Self.type("Lamp", declarations: []),
				Self.type("Badge", declarations: []),
			])]
			modules.append(Self.module("Rooms", importing: ["Base"], [
				Self.type("Room", arguments: "generateDependencyTree: true", declarations: doors + ["@Received public let lamp: Lamp", "@Received(onlyIfAvailable: true) public let badge: Badge?"]),
			]))
			modules.append(Self.module("Doors", importing: ["Base"], (0..<doorCount).map { typeAtPlace("Door", $0) }))
			modules.append(Self.module("Houses", importing: ["Base", "Rooms", "Doors"], [
				Self.type("House", arguments: "generateDependencyTree: true", declarations: (0..<(porchCount ?? 0)).map { "@Instantiated public let porch\($0): any Porch\($0)" } + ["@Instantiated public let room: Room"]),
			]))
			if let porchCount {
				if porchCount > 0 {
					modules.append(Self.module("Porches", importing: ["Base"], (0..<porchCount).map { typeAtPlace("Porch", $0) }))
				}
				modules.append(Self.module("Streets", importing: ["Base", "Rooms", "Doors", "Houses"] + (porchCount > 0 ? ["Porches"] : []), [
					Self.type("Street", arguments: "generateDependencyTree: true", declarations: ["@Instantiated public let house: House"]),
				]))
			}
			let opened = porchCount == nil ? (label: "house", type: "House") : (label: "street", type: "Street")
			modules.append(Self.module("App", importing: ["Base", "Rooms", "Doors", "Houses"] + ((porchCount ?? 0) > 0 ? ["Porches"] : []) + (porchCount == nil ? [] : ["Streets"]), [
				Self.type("Pane", arguments: "fulfillingAdditionalTypes: [(any Window).self]", conformance: "Window", declarations: ["@Received public let lamp: Lamp", "@Received(onlyIfAvailable: true) public let badge: Badge?"]),
				Self.type("Root", arguments: "isRoot: true", declarations: ["@Instantiated public let lamp: Lamp", "@Instantiated public let badge: Badge", "@Instantiated public let \(opened.label): \(opened.type)"]),
			]))
			return modules.joined(separator: "\n")
		}

		/// The library type at the place `kind` and `index` name.
		private func typeAtPlace(_ kind: String, _ index: Int) -> String {
			Self.type("\(kind)Type\(index)", arguments: "generateDependencyTree: true, fulfillingAdditionalTypes: [(any \(kind)\(index)).self]", conformance: "\(kind)\(index)", declarations: openDoors.contains(index) ? ["@Instantiated public let window: any Window"] : [])
		}

		private static func module(_ name: String, importing modules: [String], _ declarations: [String]) -> String {
			(["// module: \(name) package: shop"] + (modules + ["SafeDI"]).map { "import \($0)" } + declarations.map { "\n\($0)" }).joined(separator: "\n") + "\n"
		}

		private static func type(_ name: String, arguments: String? = nil, conformance: String? = nil, declarations: [String]) -> String {
			let properties = declarations.map { $0.components(separatedBy: " let ")[1].components(separatedBy: ": ") }
			return """
			@Instantiable\(arguments.map { "(\($0))" } ?? "")
			public final class \(name): Instantiable\(conformance.map { ", \($0)" } ?? ""), @unchecked Sendable {
			    public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0[0]) = \($0[0])" }.joined(separator: "\n"))
			    }

			\(declarations.map { "    \($0)" }.joined(separator: "\n"))
			}
			"""
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ shape: Shape, reversed: Bool, integration: MultiModuleIntegration) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: shape.app.name,
			modules: shape.app.modules(reversed: reversed),
			integration: integration,
			oneModule: shape.app.oneModule(reversed: reversed),
			probe: shape.app.probe,
			filesToDelete: &files,
		)
	}
}
