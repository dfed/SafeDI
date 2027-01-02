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

/// Which types a public mock builds are handed a value that `mock()` takes and otherwise builds after them
/// (`TypeBodies.readParametersOfItemsBoundLater()`): those that production builds with the value of the type above.
@Suite(.enabled(if: compileVerificationIsEnabled, "Compiles Swift only when compile verification is enabled"))
struct SafeDIToolPublicMockPassedInValueTests: ~Copyable {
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

	/// How a type reads the value and how the type is built.
	struct Reader: CustomTestStringConvertible, Sendable {
		let testDescription: String
		/// The type `Screen` declares `detail` with.
		var detailType = "Detail"
		/// The type the mocked type receives `holder` as, and what the others read of it.
		var holderType = "Holder"
		var detail = "flow.screen.detail"
		var instance = ""
	}

	/// `Holder` receives the `screen` that `Flow` instantiates, so `mock()` builds its own `holder` after `screen`. 2.4.6
	/// hands on the `holder` passed in too, but for one that is a `LazilyInstantiated`.
	@Test(arguments: [
		Reader(testDescription: "type built in place"),
		Reader(testDescription: "type built by an `Instantiator`", detailType: "Instantiator<Detail>", detail: "flow.screen.detail.instantiate()"),
		Reader(testDescription: "type built by a `SendableInstantiator`", detailType: "SendableInstantiator<Detail>", detail: "flow.screen.detail.instantiate()"),
		Reader(testDescription: "value received lazily", holderType: "LazilyInstantiated<Holder>", instance: ".instance"),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsWhatMockedTypeInstantiatesTheValuePassedIn_whenPublicMockBuildsThatValueAfterIt(_ reader: Reader, declaringPropertiesReversed: Bool) async throws {
		func ordered(_ dependencies: [(attribute: String, label: String, type: String)]) -> [(attribute: String, label: String, type: String)] {
			declaringPropertiesReversed ? dependencies.reversed() : dependencies
		}
		let optionalInstance = reader.instance.isEmpty ? "" : "?\(reader.instance)"
		try await expectMockAgreesWithProduction(
			fixture: [
				Self.typeDeclaration("Holder", isSendable: true, dependencies: [("@Received", "screen", "Screen")]),
				Self.typeDeclaration("Detail", dependencies: [("@Received(onlyIfAvailable: true)", "holder", "\(reader.holderType)?")]),
				Self.typeDeclaration("Screen", isSendable: true, dependencies: ordered([("@Instantiated", "detail", reader.detailType), ("@Received(onlyIfAvailable: true)", "holder", "\(reader.holderType)?")])),
				Self.typeDeclaration("Flow", attributeArguments: "(generateMock: .public)", dependencies: ordered([("@Instantiated", "screen", "Screen"), ("@Received", "holder", reader.holderType)])),
				Self.typeDeclaration("Root", attributeArguments: "(isRoot: true)", dependencies: ordered([("@Instantiated", "screen", "Screen"), ("@Instantiated", "holder", reader.holderType), ("@Instantiated", "flowBuilder", "Instantiator<Flow>")])),
			],
			// Any other instance does as the one passed in, so production’s own root makes it.
			passing: "holder: Root().holder",
			probes: [
				"\(reader.detail).holder\(optionalInstance) === flow.holder\(reader.instance)",
				"flow.screen.holder\(optionalInstance) === flow.holder\(reader.instance)",
			],
			agreeingOn: "Bool true",
		)
	}

	/// Production binds `holder` beside `screen` and after it, above `Flow`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNilToReceivedTypeThatReadsTheValuePassedIn_whenPublicMockBuildsThatValueAfterIt() async throws {
		try await expectMockAgreesWithProduction(
			fixture: [
				Self.typeDeclaration("Holder", dependencies: [("@Received", "screen", "Screen")]),
				Self.typeDeclaration("Screen", dependencies: [("@Received(onlyIfAvailable: true)", "holder", "Holder?")]),
				Self.typeDeclaration("Flow", attributeArguments: "(generateMock: .public)", dependencies: [("@Received", "screen", "Screen"), ("@Received", "holder", "Holder")]),
				Self.typeDeclaration("Root", attributeArguments: "(isRoot: true)", dependencies: [("@Instantiated", "screen", "Screen"), ("@Instantiated", "holder", "Holder"), ("@Instantiated", "flowBuilder", "Instantiator<Flow>")]),
			],
			passing: "holder: Root().holder",
			probes: ["flow.screen.holder == nil"],
			agreeingOn: "Bool true",
		)
	}

	/// `Detail` gets the answer `Screen` gets, `nil` as in production and in 2.4.6. Where `Holder` can do
	/// without `Screen` and `Screen` doesn’t read `holder`, `Detail` gets the value passed in
	/// (`SafeDIToolMockPassedNilByPlaceTests`).
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNilToTypeBeneathReceivedTypeThatAlsoReadsTheValuePassedIn_whenPublicMockBuildsThatValueAfterIt() async throws {
		try await expectMockAgreesWithProduction(
			fixture: [
				Self.typeDeclaration("Holder", dependencies: [("@Received", "screen", "Screen")]),
				Self.typeDeclaration("Detail", dependencies: [("@Received(onlyIfAvailable: true)", "holder", "Holder?")]),
				Self.typeDeclaration("Screen", dependencies: [("@Instantiated", "detail", "Detail"), ("@Received(onlyIfAvailable: true)", "holder", "Holder?")]),
				Self.typeDeclaration("Flow", attributeArguments: "(generateMock: .public)", dependencies: [("@Received", "screen", "Screen"), ("@Received", "holder", "Holder")]),
				Self.typeDeclaration("Root", attributeArguments: "(isRoot: true)", dependencies: [("@Instantiated", "screen", "Screen"), ("@Instantiated", "holder", "Holder"), ("@Instantiated", "flowBuilder", "Instantiator<Flow>")]),
			],
			passing: "holder: Root().holder",
			probes: ["flow.screen.holder == nil", "flow.screen.detail.holder == nil"],
			agreeingOn: "Bool true",
		)
	}

	/// `Holder` needs the `screen`, itself or through `Frame`, so production builds `Detail` before any `holder`, also where
	/// `Screen` doesn’t read it.
	@Test(arguments: ["Screen", "Frame"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNilToTypeBeneathWhatTheValuePassedInNeeds_whenPublicMockReceivesBoth(typeHolderNeeds: String, declaringPropertiesReversed: Bool) async throws {
		func ordered(_ dependencies: [(attribute: String, label: String, type: String)]) -> [(attribute: String, label: String, type: String)] {
			declaringPropertiesReversed ? dependencies.reversed() : dependencies
		}
		try await expectMockAgreesWithProduction(
			fixture: [
				Self.typeDeclaration("Holder", dependencies: [("@Received", typeHolderNeeds.lowercased(), typeHolderNeeds)]),
				Self.typeDeclaration("Frame", dependencies: [("@Received", "screen", "Screen")]),
				Self.typeDeclaration("Detail", dependencies: [("@Received(onlyIfAvailable: true)", "holder", "Holder?")]),
				Self.typeDeclaration("Screen", dependencies: [("@Instantiated", "detail", "Detail")]),
				Self.typeDeclaration("Panel", dependencies: ordered([("@Received", "screen", "Screen"), ("@Received", "holder", "Holder")])),
				Self.typeDeclaration("Flow", attributeArguments: "(generateMock: .public)", dependencies: ordered([("@Instantiated", "panel", "Panel"), ("@Instantiated", "detail", "Detail"), ("@Received", "holder", "Holder")])),
				Self.typeDeclaration("Root", attributeArguments: "(isRoot: true)", dependencies: ordered([("@Instantiated", "screen", "Screen"), ("@Instantiated", "frame", "Frame"), ("@Instantiated", "holder", "Holder"), ("@Instantiated", "flowBuilder", "Instantiator<Flow>")])),
			],
			passing: "holder: Root().holder",
			probes: ["flow.panel.screen.detail.holder == nil", "flow.detail.holder === flow.holder"],
			agreeingOn: "Bool true",
		)
	}

	/// `mock()` takes both `holder`s under names apart from their label: an app builds `Second` above `Flow`, beneath
	/// another `holder`.
	@Test(arguments: ["Holder", "LazilyInstantiated<Holder>"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsTheValuePassedInUnderNameApart_whenPublicMockTakesItsLabelInTwoTypes(holderType: String) async throws {
		let otherHolderType = holderType.replacingOccurrences(of: "Holder", with: "OtherHolder")
		let fixture = [
			Self.typeDeclaration("Holder", dependencies: [("@Received", "screen", "Screen")]),
			Self.typeDeclaration("OtherHolder", dependencies: []),
			Self.typeDeclaration("Detail", dependencies: [("@Received(onlyIfAvailable: true)", "holder", "\(holderType)?")]),
			Self.typeDeclaration("Screen", dependencies: [("@Instantiated", "detail", "Detail")]),
			Self.typeDeclaration("First", dependencies: [("@Received", "holder", holderType)]),
			Self.typeDeclaration("Second", dependencies: [("@Received", "holder", otherHolderType)]),
			Self.typeDeclaration("Flow", attributeArguments: "(generateMock: .public)", dependencies: [("@Instantiated", "screen", "Screen"), ("@Instantiated", "first", "First"), ("@Received", "second", "Second")]),
		]
		let fixtureFiles = Self.files(of: fixture)
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let holder = "Holder(screen: Screen(detail: Detail(holder: nil)))"
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			probes: [DifferentialValueProbe(name: "same holder", expression: "{ let flow = Flow.mock(holder_Holder: \(holderType == "Holder" ? holder : "\(holderType) { \(holder) }")); return flow.screen.detail.holder.map { $0 === flow.first.holder } ?? false }()")],
			filesToDelete: &filesToDelete,
		)
		#expect(description == """
		probe same holder
		Bool true

		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func files(of fixture: [String]) -> [String: String] {
		Dictionary(uniqueKeysWithValues: fixture.enumerated().map { ("File\($0.offset).swift", $0.element) })
	}

	private static func typeDeclaration(_ name: String, attributeArguments: String = "", isSendable: Bool = false, dependencies: [(attribute: String, label: String, type: String)]) -> String {
		"""
		@Instantiable\(attributeArguments)
		public final class \(name): Instantiable\(isSendable ? ", @unchecked Sendable" : "") {
		    public init(\(dependencies.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(dependencies.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
		    }

		\(dependencies.map { "    \($0.attribute) let \($0.label): \($0.type)" }.joined(separator: "\n"))
		}
		"""
	}

	/// Expects `probes`, read of a `flow`, to give `expected` for the `Flow` that `mock()` builds, passed `arguments`, and for
	/// the one the root of `fixture` builds.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectMockAgreesWithProduction(fixture: [String], passing arguments: String, probes: [String], agreeingOn expected: String) async throws {
		let fixtureFiles = Self.files(of: fixture)
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		for flow in ["Flow.mock(\(arguments))", "Root().flowBuilder.instantiate()"] {
			let description = try await DifferentialValueOracle.describe(
				DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
				probes: probes.map { DifferentialValueProbe(name: $0, expression: "{ let flow = \(flow); return \($0) }()") },
				filesToDelete: &filesToDelete,
			)
			#expect(description == probes.map { "probe \($0)\n\(expected)\n" }.joined(), "\(flow)")
		}
	}
}
