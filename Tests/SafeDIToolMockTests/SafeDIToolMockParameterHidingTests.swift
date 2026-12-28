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

/// The names of a mock’s parameters where a loop has more ways round than SafeDI follows
/// (`MockParameterHiding.LoopWays`). Two types of the loop read a `lamp`, each of another type, and whether one of them
/// stands beneath the other’s takes a search of every way. On one more way than the limit, both names have to stay fixed,
/// and code that uses them has to hand each type its own value.
struct SafeDIToolMockParameterHidingTests: ~Copyable {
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

	/// The names are those of SafeDI 2.4.6, which took half a minute for a loop with one step more.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_namesValueByItsLabel_whenLoopHasAsManyWaysAsSafeDIFollows(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		let signature = try await signatureOfMock(ofLadderWithLeap: false, order: order, arguments: "lamp_Shade: Shade(name: \"shade\"), lamp: Lamp(name: \"lamp\")")

		#expect(signature == """
		    static func mock(
		        lamp_Shade: Shade,
		        lamp: Lamp,
		""")
	}

	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_namesValueByItsTypeAndSaysWhy_whenLoopHasOneWayMoreThanSafeDIFollows(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		let signature = try await signatureOfMock(ofLadderWithLeap: true, order: order, arguments: "lamp: Shade(name: \"shade\"), lamp_Lamp: Lamp(name: \"lamp\")")

		#expect(signature == """
		    /// - Parameter lamp_Lamp: Named with its type, as a loop here has more ways round than SafeDI follows to tell whether `lamp` alone would do.
		    static func mock(
		        lamp: Shade,
		        lamp_Lamp: Lamp,
		""")
	}

	/// A call of `mock()` written from the report compiles on both sides of the limit: the report names each value as `mock()`
	/// does (`signatureOfMock(ofLadderWithLeap:order:arguments:)` compiles and runs such a call with these names).
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases, [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func query_namesEachValueAsMockDoes_whenLoopHasAsManyWaysAsSafeDIFollowsOrOneMore(order: MockLibraryTypesApplication.PropertyOrder, leap: Bool) async throws {
		let application = MockLibraryTypesApplication(
			modules: [MockLibraryTypesApplication.Module(name: "App", dependencies: [], types: Self.ladder(leap: leap, mockedStepCount: 1))],
			program: { _ in "" },
		)

		let output = try await executeSafeDIToolQuery(
			typeName: "Step0",
			modules: application.moduleFixtures(order: order).map { QueryTestModule($0.name, $0.swiftFileContent, swiftFileContentByFilePath: $0.swiftFileContentByFilePath) },
			filesToDelete: &filesToDelete,
		)

		let parameters = output.result.mock?.unfulfilledDependencies.map { "\($0.label): \($0.type)" }
		#expect(parameters == (leap ? ["lamp: Shade", "lamp_Lamp: Lamp"] : ["lamp_Shade: Shade", "lamp: Lamp"]))
	}

	/// The loop is searched once for the module, whichever mocks enter it.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func mockParameterFacts_searchesLoopOnce_whenManyMocksEnterIt() async throws {
		var counts = [Int]()
		for mockCount in [1, 10, 100] {
			let screens = (0..<mockCount).map { index in
				Self.type("Screen\(index)", ["@Instantiated let step0: Step0"], isMocked: true)
			}
			let source = ([Self.ladder(leap: true, mockedStepCount: 0)] + screens).joined(separator: "\n\n")
			let count = GenerationWorkCount(of: [.workingOutMockParameters])
			_ = try await GenerationWork.$observer.withValue(count.observer) {
				try await MockParameterFactsAnswers(ofMocksIn: source)
			}
			counts.append(count.elementCount)
		}

		#expect(counts[0] > 1 << 18, "\(counts)")
		#expect(counts[1] - counts[0] < 1 << 10, "\(counts)")
		#expect(counts[2] - counts[1] < 1 << 13, "\(counts)")
	}

	/// Each mocked type of the loop enters it elsewhere, and all of them share the ways that SafeDI follows.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func mockParameterFacts_sharesItsSearchesOverTheLoop_whenEveryTypeOfTheLadderMocks() async throws {
		var counts = [Int]()
		for mockedStepCount in [1, Self.stepCount] {
			let count = GenerationWorkCount(of: [.workingOutMockParameters])
			_ = try await GenerationWork.$observer.withValue(count.observer) {
				try await MockParameterFactsAnswers(ofMocksIn: Self.ladder(leap: true, mockedStepCount: mockedStepCount))
			}
			counts.append(count.elementCount)
		}

		#expect(counts[0] > 1 << 18, "\(counts)")
		#expect(counts[1] < 2 * counts[0], "\(counts)")
	}

	/// The searches follow each way once for all labels whose names aren’t settled yet, so every further label adds the same
	/// small part.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func mockParameterFacts_followsEachWayOnceForAllLabels_whenLoopHoldsMoreContestedLabels() async throws {
		var counts = [Int]()
		for contestedLabelCount in [1, 2, 4] {
			let count = GenerationWorkCount(of: [.workingOutMockParameters])
			_ = try await GenerationWork.$observer.withValue(count.observer) {
				try await MockParameterFactsAnswers(ofMocksIn: Self.ladder(leap: true, mockedStepCount: 1, contestedLabelCount: contestedLabelCount))
			}
			counts.append(count.elementCount)
		}

		#expect(counts == [7_426_967, 7_433_615, 7_446_695])
	}

	// MARK: Private

	/// The steps of a ladder on which the searches follow almost as many ways as they may.
	private static let stepCount = 16

	private var filesToDelete: [URL]

	/// The lines of the generated `mock()` of `Step0` from its comment to its second parameter, once a program that calls it
	/// has found each type’s own value on both rounds of the loop.
	private mutating func signatureOfMock(ofLadderWithLeap leap: Bool, order: MockLibraryTypesApplication.PropertyOrder, arguments: String) async throws -> String {
		let modules = MockLibraryTypesApplication(
			modules: [MockLibraryTypesApplication.Module(name: "App", dependencies: [], types: Self.ladder(leap: leap, mockedStepCount: 1))],
			program: { _ in "" },
		).moduleFixtures(order: order)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(output: output, modules: modules),
			running: """
			func show(_ round: String, _ step: Step\(Self.stepCount - 1)) {
			    let near = step.nearBuilder.instantiate()
			    print(round, step.far.shade.lamp.name, step.far.last.lampHolder.lamp.name, near.shade.lamp.name, near.far.last.lampHolder.lamp.name)
			}
			let step = Step0.mock(\(arguments))
			show("first", step\(String(repeating: ".next", count: Self.stepCount - 1)))
			let again = step\(String(repeating: ".next", count: Self.stepCount - 1)).far.last.againBuilder.instantiate()
			show("second", again\(String(repeating: ".next", count: Self.stepCount - 1)))
			""",
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		if let printed {
			#expect(printed == """
			first shade lamp shade lamp
			second shade lamp shade lamp

			""")
		}
		let lines = (output.modules["App"]?.generatedFiles["App.swift"] ?? "").split(separator: "\n", omittingEmptySubsequences: false)
		guard let declaration = lines.firstIndex(of: "    static func mock(") else { return "" }
		let comment = lines[..<declaration].reversed().prefix { $0.hasPrefix("    ///") }
		return lines[(declaration - comment.count)..<(declaration + 3)].joined(separator: "\n")
	}

	/// Steps that each lead to the next two, so that the ways to the last grow with every step. From there `Near` and `Far`
	/// both lead to the type that reads one lamp, but only a way through both goes on from it to the type that makes the other.
	private static func ladder(leap: Bool, mockedStepCount: Int, contestedLabelCount: Int = 1) -> String {
		let labels = ["lamp"] + (1..<contestedLabelCount).map { "lamp\($0)" }
		let values = ["Shade", "Lamp"].map { name in
			"""
			public final class \(name) {
			    public init(name: String) { self.name = name }
			    public let name: String
			}
			"""
		}
		let steps = (0..<stepCount).map { index in
			type(
				"Step\(index)",
				[index + 1 < stepCount ? "@Instantiated let next: Step\(index + 1)" : "@Instantiated let nearBuilder: Instantiator<Near>"]
					+ [index + 2 < stepCount ? "@Instantiated let shortcut: Instantiator<Step\(index + 2)>" : "@Instantiated let far: Far"]
					+ (leap && index == 0 ? ["@Instantiated let leap: Instantiator<Step3>"] : []),
				isMocked: index < mockedStepCount,
			)
		}
		return (values + steps + [
			type("Near", ["@Instantiated let far: Far", "@Instantiated let shade: ShadeHolder"]),
			type("Far", ["@Instantiated let shade: ShadeHolder", "@Instantiated let last: Last"]),
			type("ShadeHolder", labels.map { "@Received let \($0): Shade" } + ["@Instantiated let nearBuilder: Instantiator<Near>"]),
			type("Last", ["@Instantiated let lampHolder: LampHolder", "@Instantiated let againBuilder: Instantiator<Step0>"]),
			type("LampHolder", labels.map { "@Instantiated let \($0): Lamp" }),
		]).joined(separator: "\n\n")
	}

	private static func type(_ name: String, _ declarations: [String], isMocked: Bool = false) -> String {
		let properties = declarations.map { $0.split(separator: " ", maxSplits: 2)[2] }
		let assignments = properties.map { property in
			let label = property.prefix { $0 != ":" }
			return "self.\(label) = \(label)"
		}
		return """
		@Instantiable\(isMocked ? "(generateMock: true)" : "")
		public final class \(name): Instantiable {
		    public init(\(properties.joined(separator: ", "))) {
		        \(assignments.joined(separator: "\n        "))
		    }
		    \(declarations.map { $0.replacing(" let ", with: " public let ") }.joined(separator: "\n    "))
		}
		"""
	}
}
