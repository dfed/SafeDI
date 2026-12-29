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

/// Which overrides an ordinary mock offers of a value that nothing in the module builds and that types of the mock instantiate
/// only if available: one for each value that some type gets, and none for a value that every call on the way leaves out. The
/// programs print the entries that `SafeDIOverrides` holds and what a test’s value reaches.
struct SafeDIToolMockOverrideReachingNoTypeTests: ~Copyable {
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

	/// A thread-safe builder in the loop builds each `Desk` again, so no desk gets the badge. A second mock shares the loop.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_offersNoOverride_whenThreadSafeBuilderInLoopBuildsEachTypeThatDeclaresValueAgain(swiftLanguageMode: String, reversed: Bool) async throws {
		let printed = try await output(
			ofTypes: Self.loopOfDesk + [
				("Home", ["@Instantiated desk: LazilyInstantiated<Desk>"]),
				("HomeWithPlainDesk", ["@Instantiated desk: Desk"]),
			],
			reversed: reversed,
			swiftLanguageMode: swiftLanguageMode,
			running: """
			print(entries(of: Home.SafeDIOverrides()), entries(of: HomeWithPlainDesk.SafeDIOverrides()))
			let desk = Home.mock().desk.instance
			print(desk.badge == nil, desk.drawer.doorBuilder.instantiate().desk.badge == nil)
			""",
		)
		guard let printed else { return }
		#expect(printed == """
		["desk"] ["desk"]
		true true

		""")
	}

	/// The label belongs to the desk itself outside the loop, and to its badge inside it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_offersOverrideOfOtherValueOnly_whenValueNoTypeGetsSharesItsLabel(reversed: Bool) async throws {
		let printed = try await output(
			ofTypes: [
				("Desk", ["@Instantiated(onlyIfAvailable: true) item: Badge?", "@Instantiated drawerBuilder: Instantiator<Drawer>"]),
				("Drawer", ["@Instantiated item: SendableLazilyInstantiated<Desk>"]),
				("Reader", ["@Received item: Desk"]),
				("Home", ["@Instantiated reader: Reader"]),
			],
			reversed: reversed,
			running: """
			print(entries(of: Home.SafeDIOverrides()))
			let desk = Home.mock().reader.item
			print(desk.item == nil, desk.drawerBuilder.instantiate().item.instance.item == nil)
			""",
		)
		guard let printed else { return }
		#expect(printed == """
		["item", "reader"]
		true true

		""")
	}

	/// `Shelf` stands beside the loop and gets the badge, which the desks don’t.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_offersOverride_whenOneTypeBesideLoopGetsValue(reversed: Bool) async throws {
		let printed = try await output(
			ofTypes: Self.loopOfDesk + [
				("Shelf", ["@Instantiated(onlyIfAvailable: true) badge: Badge?"]),
				("Home", ["@Instantiated desk: LazilyInstantiated<Desk>", "@Instantiated shelf: Shelf"]),
			],
			reversed: reversed,
			running: """
			let mine = Badge()
			print(entries(of: Home.SafeDIOverrides()))
			let home = Home.mock(safeDIOverrides: .init(badge: mine))
			print(home.shelf.badge === mine, home.desk.instance.badge == nil)
			""",
		)
		guard let printed else { return }
		#expect(printed == """
		["badge", "desk", "shelf"]
		true true

		""")
	}

	/// The mocked type’s own initializer reads the badge.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_offersOverride_whenMockedTypeAloneGetsValue(reversed: Bool) async throws {
		let printed = try await output(
			ofTypes: Self.loopOfDesk + [
				("Home", ["@Instantiated desk: LazilyInstantiated<Desk>", "@Instantiated(onlyIfAvailable: true) badge: Badge?"]),
			],
			reversed: reversed,
			running: """
			let mine = Badge()
			print(entries(of: Home.SafeDIOverrides()))
			let home = Home.mock(safeDIOverrides: .init(badge: mine))
			print(home.badge === mine, home.desk.instance.badge == nil)
			""",
		)
		guard let printed else { return }
		#expect(printed == """
		["badge", "desk"]
		true true

		""")
	}

	/// More loops, each with a value of its own that no type gets.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsOverridesReachingNoTypeInWorkThatGrowsWithTheLoops() async throws {
		var steps = [Int]()
		for count in [10, 20, 40] {
			let types: [DeclaredType] = (100..<(100 + count)).flatMap { number -> [DeclaredType] in
				[
					("Desk\(number)", ["@Instantiated(onlyIfAvailable: true) badge\(number): Badge?", "@Instantiated drawer: Drawer\(number)"]),
					("Drawer\(number)", ["@Instantiated deskBuilder: SendableInstantiator<Desk\(number)>"]),
				]
			} + [("Home", (100..<(100 + count)).map { "@Instantiated desk\($0): LazilyInstantiated<Desk\($0)>" })]
			let workTotals = GenerationWorkTotals()
			let files = Self.fixtureFiles(ofTypes: types, reversed: false)
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: [],
					swiftFileContentByFilePath: files,
					buildCombinedOutput: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
					activeCompilationConditions: ["DEBUG"],
				)
			}
			steps.append(workTotals.recorded.first { $0.step == .findingOverridesReachingNoType }?.elementCount ?? 0)
		}
		#expect(steps[0] > 0)
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}

	// MARK: Private

	private typealias DeclaredType = (name: String, properties: [String])

	private static let loopOfDesk: [DeclaredType] = [
		("Desk", ["@Instantiated(onlyIfAvailable: true) badge: Badge?", "@Instantiated drawer: Drawer"]),
		("Drawer", ["@Instantiated doorBuilder: SendableInstantiator<Door>"]),
		("Door", ["@Instantiated desk: Desk"]),
	]

	private var filesToDelete: [URL]

	/// What `running` prints, or `nil` where compile verification is off.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func output(ofTypes types: [DeclaredType], reversed: Bool, swiftLanguageMode: String = "6", running: String) async throws -> String? {
		let fixtureFiles = Self.fixtureFiles(ofTypes: types, reversed: reversed)
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [],
			swiftFileContentByFilePath: fixtureFiles,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			verificationCompilerSettings: VerificationCompilerSettings(swiftLanguageMode: swiftLanguageMode),
		)
		return try await DifferentialValueOracle.output(
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles), swiftLanguageMode: swiftLanguageMode),
			running: """
			func entries(of overrides: Any) -> [String] {
				Mirror(reflecting: overrides).children.flatMap { child in
					child.label == "__safeDI_storage" ? Mirror(reflecting: child.value).children.compactMap { $0.label } : [child.label ?? ""]
				}.sorted()
			}
			\(running)
			""",
			filesToDelete: &filesToDelete,
		)
	}

	/// `types` beside `Badge`, which no type in the module instantiates. A type whose name starts with `Home` has a mock.
	private static func fixtureFiles(ofTypes types: [DeclaredType], reversed: Bool) -> [String: String] {
		var files = ["Badge.swift": "public final class Badge: Sendable {\n\tpublic init() {}\n}\n"]
		for type in types {
			let members = (reversed ? type.properties.reversed() : type.properties).map { property in
				let parts = property.components(separatedBy: ": ")
				let typeName = parts[parts.count - 1]
				let labelAndAttribute = parts.dropLast().joined(separator: ": ")
				let space = labelAndAttribute.lastIndex(of: " ") ?? labelAndAttribute.startIndex
				return (attribute: labelAndAttribute[..<space], label: labelAndAttribute[space...].dropFirst(), type: typeName)
			}
			files["\(type.name).swift"] = """
			import SafeDI

			@Instantiable\(type.name.hasPrefix("Home") ? "(generateMock: true)" : "")
			public final class \(type.name): Instantiable, @unchecked Sendable {
				public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "\t\tself.\($0.label) = \($0.label)\n" }.joined())\t}

			\(members.map { "\t\($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		return files
	}
}
