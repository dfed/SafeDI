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

/// Which declarations decide whether `generate` follows every way through a public mock’s tree to find the receives that the mock binds
/// again. `House`’s mock holds a `Lamp` under the label `light`, which a reader beside it requires. One other type of the tree declares `light` in a
/// form that gives no `Lamp`, each time in another place that a build’s declarations come from.
struct SafeDIToolPublicMockFormsAskedForTests: ~Copyable {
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

	@Test(arguments: OtherForm.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_followsWaysForReceivesBoundAgain_whenOneDeclarationGivesReceivedLabelInAnotherForm(otherForm: OtherForm) async throws {
		// With the other declaration under a label that nothing else uses, the tree is the same, but no way is followed.
		let workWithOtherForm = try await walkingWork(of: otherForm, label: "light")
		let workWithOneForm = try await walkingWork(of: otherForm, label: "torch")
		#expect(workWithOneForm > 0)
		#expect(workWithOtherForm > workWithOneForm)
	}

	// MARK: Private

	/// Where the tree declares `light` in a form that gives no `Lamp`.
	enum OtherForm: CaseIterable {
		/// Another type instantiates a `Candle`.
		case instantiatedValue
		/// Another type holds its `Candle` as `any Flame`.
		case alias
		/// Another type instantiates a `Gas`, which the mock’s caller passes.
		case placeOfMock
		/// The mock’s caller passes a `Candle` to another type’s builder.
		case forwardedValue
		/// A loop hands the value of each round on, as the `Lamp?` that a type of it receives only if available.
		case parameterOfLoopsFunction
		/// A type opens itself through a `@Sendable` builder, so that its function can’t capture the value and takes it as `Lamp?`.
		case valueTakenBySendableFunction
	}

	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func walkingWork(of otherForm: OtherForm, label: String) async throws -> Int {
		let workTotals = GenerationWorkTotals()
		try await GenerationWork.$observer.withValue(workTotals.observer) {
			_ = try await executeSafeDIToolTest(
				swiftFileContent: [Self.source(of: otherForm, label: label)],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				// Only the counted work is checked.
				skipCompileVerification: true,
			)
		}
		return workTotals.recorded.filter { $0.step == .walkingTreeForBuilders }.map(\.elementCount).reduce(0, +)
	}

	private static func source(of otherForm: OtherForm, label: String) -> String {
		let (childOfHouse, otherTypes): (Property, [String]) = switch otherForm {
		case .instantiatedValue:
			(("@Instantiated", "shed", "Shed"), [declaration(of: "Shed", properties: [("@Instantiated", label, "Candle")])])
		case .alias:
			(("@Instantiated", "shed", "Shed"), [declaration(of: "Shed", properties: [
				("@Instantiated", "candle", "Candle"),
				("@Received(fulfilledByDependencyNamed: \"candle\", ofType: Candle.self)", label, "any Flame"),
			])])
		case .placeOfMock:
			(("@Instantiated", "shed", "Shed"), [declaration(of: "Shed", properties: [("@Instantiated", label, "Gas")])])
		case .forwardedValue:
			(("@Instantiated", "shedBuilder", "Instantiator<Shed>"), [declaration(of: "Shed", properties: [("@Forwarded", label, "Candle")])])
		case .parameterOfLoopsFunction:
			(("@Instantiated", "porch", "Porch"), porchAndStep(label: label, builderOfStep: ("@Instantiated", "porchBuilder", "Instantiator<Porch>")))
		case .valueTakenBySendableFunction:
			(("@Instantiated", "porch", "Porch"), porchAndStep(label: label, builderOfStep: ("@Instantiated", "stepBuilder", "SendableInstantiator<Step>")))
		}
		return ([
			"""
			public final class Gas: Sendable {}

			public protocol Flame {}

			extension Candle: Flame {}
			""",
			declaration(of: "Lamp", properties: []),
			declaration(of: "Candle", properties: []),
			declaration(of: "House", isMocked: true, properties: [("@Instantiated", "gas", "Gas"), ("@Instantiated", "hall", "Hall"), childOfHouse]),
			declaration(of: "Hall", properties: [("@Instantiated", "light", "Lamp"), ("@Instantiated", "reader", "Reader")]),
			declaration(of: "Reader", properties: [("@Received", "light", "Lamp")]),
		] + otherTypes).joined(separator: "\n\n")
	}

	/// `Porch`, which instantiates a `Lamp` and opens `Step`, which receives it only if available and holds `builderOfStep`.
	private static func porchAndStep(label: String, builderOfStep: Property) -> [String] {
		[
			declaration(of: "Porch", properties: [("@Instantiated", label, "Lamp"), ("@Instantiated", "stepBuilder", "Instantiator<Step>")]),
			declaration(of: "Step", properties: [("@Received(onlyIfAvailable: true)", label, "Lamp?"), builderOfStep]),
		]
	}

	private static func declaration(of type: String, isMocked: Bool = false, properties: [Property]) -> String {
		"""
		@Instantiable\(isMocked ? "(generateMock: .public)" : "")
		public final class \(type): Instantiable, @unchecked Sendable {
		    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
		    }

		\(properties.map { "    \($0.attribute) let \($0.label): \($0.type)" }.joined(separator: "\n"))
		}
		"""
	}

	private typealias Property = (attribute: String, label: String, type: String)

	private var filesToDelete: [URL]
}
