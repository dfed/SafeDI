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

/// What the tests read of each mock root's promotion: set by the tests, never by the tool.
public enum MockRootPromotionObservation {
	/// When set, called once for every mock root, failing ones included, before any check of the root runs, with its
	/// promotion as generation decides it, from the plan of its records (`DependencyTreeGenerator.promoteMockRoot(_:rootRecord:rows:)`),
	/// and as the Scope path, which only this comparison runs, decides it, as text.
	@TaskLocal public static var comparesRecords: TaskLocalFunction<@Sendable (MockRootPromotionComparison) -> Void>?

	/// When set, with `comparesRecords`, called for every check of a mock root's declarations, promoted trees and
	/// constructions the Scope path runs, with what the Scope path and the records path, run on the root's promotion
	/// plan, find.
	@TaskLocal public static var comparesChecks: TaskLocalFunction<@Sendable (MockRootPromotionCheckComparison) -> Void>?
}

/// What one check of a mock root finds, as the Scope path and the records path run it.
public struct MockRootPromotionCheckComparison: Sendable {
	/// The mocked type.
	public let mockedType: String
	/// The checks compared: `declarations` (section D), `promoted trees` (section F) or `constructions` (section H).
	public let checks: String
	/// What the Scope path's checks find: `passes`, with what it passes on where it passes anything, or the error.
	public let scopes: String
	/// What the records path's checks find, spelled alike.
	public let records: String
}

/// One mock root's promotion, as the Scope path and the records path decide it.
public struct MockRootPromotionComparison: Sendable {
	/// The mocked type.
	public let mockedType: String
	/// The Scope path's promotion, as `MockRootPromotionComparison.text` spells it.
	public let scopes: String
	/// The records path's promotion, spelled alike.
	public let records: String

	/// A promotion as text: the mocked type; the mock root's own children and its promoted children in order, each by its
	/// property and the concrete type it builds, and whether that is erased; and what the tree receives, only if
	/// available, requires, and surfaces from the calls of other modules' public mocks, each sorted by its spelling, so
	/// that the spelling each property is kept in counts.
	static func text(
		mockedType: TypeDescription,
		ownChildProperties: [Property],
		promoted: [(property: Property, concreteType: TypeDescription, erasedToConcreteExistential: Bool)],
		allReceived: Set<Property>,
		allOnlyIfAvailable: Set<Property>,
		allRequired: Set<Property>,
		surfacedByPublicMockCalls: Set<Property>,
	) -> String {
		var lines = ["mock of \(mockedType.asSource)"]
		func append(_ heading: String, _ properties: [String]) {
			lines.append(properties.isEmpty ? "\(heading):" : "\(heading): \(properties.joined(separator: ", "))")
		}
		append("own", ownChildProperties.map(\.asSource))
		for child in promoted {
			lines.append("promoted \(child.property.asSource) -> \(child.concreteType.asSource)\(child.erasedToConcreteExistential ? " erased" : "")")
		}
		append("received", allReceived.map(\.asSource).sorted())
		append("only if available", allOnlyIfAvailable.map(\.asSource).sorted())
		append("required", allRequired.map(\.asSource).sorted())
		append("surfaced by public mock calls", surfacedByPublicMockCalls.map(\.asSource).sorted())
		return lines.joined(separator: "\n")
	}
}

extension MockRootPromotionPlan {
	/// The plan as `MockRootPromotionComparison.text` spells it.
	var text: String {
		MockRootPromotionComparison.text(
			mockedType: instantiable.concreteInstantiable,
			ownChildProperties: ownChildProperties,
			promoted: promoted.map { (property: $0.property, concreteType: $0.record.instantiable.concreteInstantiable, erasedToConcreteExistential: $0.erasedToConcreteExistential) },
			allReceived: allReceived,
			allOnlyIfAvailable: allOnlyIfAvailable,
			allRequired: allRequired,
			surfacedByPublicMockCalls: surfacedByPublicMockCalls,
		)
	}
}
