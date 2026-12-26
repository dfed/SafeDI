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

/// A mock configuration takes its arguments in the order the type builds its children in, whether a child is built there
/// or closes a loop on a type being built above, and though a child that holds a value a public mock cannot make is built
/// after its siblings.
struct SafeDIToolMockConfigurationOrderTests: ~Copyable {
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

	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesConfigurationsArgumentsInDeclarationOrder_whenChildThatClosesLoopIsDeclaredFirst(isSendable: Bool, isReversed: Bool) async throws {
		let builder = isSendable ? "SendableInstantiator" : "Instantiator"
		let sendable = isSendable ? "@Sendable " : ""
		let initializer = try await initializerOfConfigurationOfA(
			builtWith: ["leaf: \(builder)<Leaf>", "bBuilder: \(builder)<B>", "cBuilder: \(builder)<C>"],
			isSendable: isSendable,
			isReversed: isReversed,
		)
		#expect(initializer == """
		    public init(
		        leaf: __safeDI_App_Leaf_MockConfiguration = .init(),
		        bBuilder: (\(sendable)(Engine) -> B)? = nil,
		        cBuilder: (\(sendable)(Engine) -> C)? = nil,
		        _ safeDIBuilder: (\(sendable)(\(builder)<Leaf>, \(builder)<B>, \(builder)<C>) -> A)? = nil
		    ) {
		""")
	}

	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesConfigurationsArgumentsInDeclarationOrder_whenChildThatClosesLoopIsDeclaredBetweenItsSiblings(isSendable: Bool, isReversed: Bool) async throws {
		let builder = isSendable ? "SendableInstantiator" : "Instantiator"
		let sendable = isSendable ? "@Sendable " : ""
		let initializer = try await initializerOfConfigurationOfA(
			builtWith: ["bBuilder: \(builder)<B>", "leaf: \(builder)<Leaf>", "cBuilder: \(builder)<C>"],
			isSendable: isSendable,
			isReversed: isReversed,
		)
		#expect(initializer == """
		    public init(
		        bBuilder: (\(sendable)(Engine) -> B)? = nil,
		        leaf: __safeDI_App_Leaf_MockConfiguration = .init(),
		        cBuilder: (\(sendable)(Engine) -> C)? = nil,
		        _ safeDIBuilder: (\(sendable)(\(builder)<B>, \(builder)<Leaf>, \(builder)<C>) -> A)? = nil
		    ) {
		""")
	}

	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesConfigurationsArgumentsInDeclarationOrder_whenChildThatClosesLoopIsDeclaredLast(isSendable: Bool, isReversed: Bool) async throws {
		let builder = isSendable ? "SendableInstantiator" : "Instantiator"
		let sendable = isSendable ? "@Sendable " : ""
		let initializer = try await initializerOfConfigurationOfA(
			builtWith: ["bBuilder: \(builder)<B>", "cBuilder: \(builder)<C>", "leaf: \(builder)<Leaf>"],
			isSendable: isSendable,
			isReversed: isReversed,
		)
		#expect(initializer == """
		    public init(
		        bBuilder: (\(sendable)(Engine) -> B)? = nil,
		        cBuilder: (\(sendable)(Engine) -> C)? = nil,
		        leaf: __safeDI_App_Leaf_MockConfiguration = .init(),
		        _ safeDIBuilder: (\(sendable)(\(builder)<B>, \(builder)<C>, \(builder)<Leaf>) -> A)? = nil
		    ) {
		""")
	}

	/// `App` reads one field of what the mock publishes with each builder of a dependency cycle that leads to an open place, as
	/// code written for 2.4.6 may, so it compiles only while each value is published where 2.4.6 publishes it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_publishesValuesOfReleasedVersion_whenBuildersOfCycleStandBesidePlace(isReversed: Bool) async throws {
		let booth = "@Instantiated let boothBuilder: Instantiator<Booth>"
		let clerk = "@Instantiated let clerkBuilder: Instantiator<Clerk>"
		let drawer = "@Instantiated let drawerBuilder: Instantiator<Drawer>"
		let ledger = "@Instantiated let ledger: Ledger"
		func type(_ name: String, _ declarations: [String]) -> String {
			seamFixtureType(named: name, isFinalClass: true, declarations: isReversed ? declarations.reversed() : declarations)
		}
		let library = [
			"public final class Ledger {\n    public init(title: String) {}\n}",
			type("Kiosk", [booth, drawer, ledger]).replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n"),
			type("Booth", [clerk, drawer]),
			type("Clerk", [booth, drawer, ledger]),
			type("Drawer", [booth]),
		]
		let readers = isReversed ? """
		func drawerBuilder(_ values: Kiosk.SafeDIMockScope_Ledger.Booth_Scope.clerkBuilder_Values) -> Instantiator<Drawer> { values.drawerBuilder }
		func ledger(_ values: Kiosk.SafeDIMockScope_Ledger.Clerk_Scope.drawerBuilder_Values) -> Ledger { values.ledger }
		""" : """
		func clerkBuilder(_ values: Kiosk.SafeDIMockScope_Ledger.Booth_Scope.drawerBuilder_Values) -> Instantiator<Clerk> { values.clerkBuilder }
		func drawerBuilder(_ values: Kiosk.SafeDIMockScope_Ledger.Clerk_Scope.ledger_Values) -> Instantiator<Drawer> { values.drawerBuilder }
		"""
		_ = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Library", packageName: "Shop", swiftFileContent: library),
				ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ["import Library\nimport SafeDI\n\n\(readers)"], dependencies: ["Library"]),
			],
			integration: .moduleInfo,
			compileVerification: .recordingIssues,
			filesToDelete: &filesToDelete,
		)
	}

	/// The same for a loop that goes through a fill: `Page` fills the place of `Screen`, a type of another module whose
	/// initializer isn’t public, so the mock can only call `Screen`’s public mock. 2.4.6 builds the way back, `screenBuilder`,
	/// before the place where the loop is entered at `Frame` alone, and in declared order where it is entered at `Screen` too.
	@Test(arguments: [["Frame"], ["Frame", "Screen"], ["Screen", "Frame"]], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_publishesValuesOfReleasedVersion_whenCycleGoesThroughFillOfAnotherModulesPublicMock(entries: [String], isReversed: Bool) async throws {
		func type(_ name: String, _ declarations: [String], conformances: String = "") -> String {
			seamFixtureType(named: name, isFinalClass: true, declarations: declarations, conformances: "\(conformances), Sendable")
		}
		func mocked(_ type: String) -> String {
			type.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n")
		}
		let badge = "@Instantiated let badge: any Badge"
		let screen = "@Instantiated let screenBuilder: SendableInstantiator<Screen>"
		let base = [
			"public protocol Content: AnyObject, Sendable {}",
			mocked(type("Screen", ["@Instantiated let frameBuilder: SendableInstantiator<Frame>"])).replacingOccurrences(of: "public init(", with: "init("),
			type("Frame", ["@Instantiated(fulfilledByType: \"Page\") let contentBuilder: SendableErasedInstantiator<(), any Content>"]),
		]
		let library = [
			"public protocol Badge: AnyObject, Sendable {}",
			mocked(type("Shelf", entries.map { "@Instantiated let \($0.lowercased())Builder: SendableInstantiator<\($0)>" })),
			type("Page", isReversed ? [screen, badge] : [badge, screen], conformances: ", Content")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Content.self])\n"),
		]
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Base", packageName: "Shop", swiftFileContent: base),
				ModuleFixture(name: "Library", packageName: "Shop", swiftFileContent: library.map { "import Base\n\n\($0)" }, dependencies: ["Base"]),
			],
			integration: .moduleInfo,
			compileVerification: .returningOutcomeOnly,
			filesToDelete: &filesToDelete,
		)

		let generated = try #require(output.modules["Library"]?.generatedFiles["Library.swift"])
		let start = try #require(generated.range(of: "nonisolated public struct badge_Values")).lowerBound
		let end = try #require(generated.range(of: "\n\n", range: start..<generated.endIndex)).lowerBound
		#expect(generated[start..<end] == (isReversed || entries == ["Frame"] ? """
		nonisolated public struct badge_Values {
		                public let screenBuilder: SendableInstantiator<Screen>
		            }
		""" : "nonisolated public struct badge_Values {}"))
		// As in 2.4.6, the mock’s code compiles with a warning: `Page`’s mock is handed a builder it doesn’t read.
		#expect(try !compileVerificationIsEnabled || #require(output.compilation).modules.map(\.exitCode) == [0, 0])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The signature of the initializer of `A`'s configuration in the public mock of a module where `Reader` builds `Leaf`,
	/// `Leaf` builds `A`, and `A` builds `children`, of which `Leaf` closes the loop and `B` and `C` each hold an `Engine`,
	/// which the mock cannot make. The types are declared in that order, or in the reverse.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func initializerOfConfigurationOfA(builtWith children: [String], isSendable: Bool, isReversed: Bool) async throws -> String {
		let builder = isSendable ? "SendableInstantiator" : "Instantiator"
		let conformances = isSendable ? "Instantiable, Sendable" : "Instantiable"
		func type(_ name: String, building children: [String], attribute: String = "@Instantiable") -> String {
			let labels = children.map { String($0.prefix { $0 != ":" }) }
			return """
			\(attribute)
			public final class \(name): \(conformances) {
			    public init(\(children.joined(separator: ", "))) {
			\(labels.map { "        self.\($0) = \($0)" }.joined(separator: "\n"))
			    }

			\(children.map { "    @Instantiated let \($0)" }.joined(separator: "\n"))
			}
			"""
		}
		let types = [
			"""
			public final class Engine\(isSendable ? ": Sendable" : "") {
			    public init() {}
			}
			""",
			type("Reader", building: ["leaf: \(builder)<Leaf>"], attribute: "@Instantiable(generateMock: .public)"),
			type("Leaf", building: ["aBuilder: \(builder)<A>"]),
			type("A", building: children),
			type("B", building: ["engine: Engine"]),
			type("C", building: ["engine: Engine"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
					(isReversed ? types.reversed() : types).joined(separator: "\n\n"),
				]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		let generatedCode = try #require(output.modules["App"]?.generatedFiles["App.swift"])
		let configuration = try #require(generatedCode.components(separatedBy: "public struct __safeDI_App_A_MockConfiguration").dropFirst().first)
		let initializer = try #require(configuration.components(separatedBy: "    public init(").dropFirst().first?.components(separatedBy: " {\n").first)
		return "    public init(" + initializer + " {"
	}
}
