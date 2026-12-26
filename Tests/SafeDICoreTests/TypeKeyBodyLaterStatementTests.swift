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

import Testing
@testable import SafeDICore

/// The walk that reads a body's places shares a place's function where all that its function reads is declared alike. For a
/// member of a loop of builders that includes what the members declared after it read, which the walk hasn't reached when
/// it reaches the first member: these tests build places a walk reads in that order.
struct TypeKeyBodyLaterStatementTests {
	@Test
	func read_keepsMembersApart_whenALaterMemberReadsADeclarationOfAnotherTypeTheWalkHasNotReached() {
		let layout = Self.layout(ofXTypes: ["Int", "String"])
		#expect(Self.placesOfViews(named: "__safeDI_aBuilder", in: layout) == [1, 1])
	}

	@Test
	func read_sharesMember_whenALaterMemberReadsDeclarationsOfOneTypeTheWalkHasNotReached() {
		let layout = Self.layout(ofXTypes: ["Int", "Int"])
		#expect(Self.placesOfViews(named: "__safeDI_aBuilder", in: layout) == [2])
	}

	@Test
	func read_keepsMembersApart_whenALaterMemberReadsAnotherBindingOfTextTheWalkHasNotReached() {
		// The text binds `y` first and `x` beside it, so `x` is one of its other bindings.
		let layout = Self.layout(ofXTypes: ["Int", "String"], bindsYFirst: true)
		#expect(Self.placesOfViews(named: "__safeDI_aBuilder", in: layout) == [1, 1])
	}

	@Test
	func read_keepsMembersApart_whenALaterMemberReadsAPlaceTheWalkHasNotReached() {
		let layout = Self.layout(ofXTypes: ["Int", "String"], buildsX: true)
		#expect(Self.placesOfViews(named: "__safeDI_aBuilder", in: layout) == [1, 1])
	}

	@Test
	func keyed_findsNothing_whenNoStatementDeclaresTheLabelWhereTheReadResolved() throws {
		let layout = Self.layout(ofXTypes: ["Int"])
		let position = try #require(layout.bodies[1].positionsByLabel["x"]?.first)
		#expect(layout.keyed(.statement(body: 1, index: position), label: "x", byKind: true) == .outside(kind: .statement, type: "Int"))
		#expect(layout.keyed(.statement(body: 1, index: layout.bodies[1].statements.count), label: "x", byKind: true) == nil)
	}

	// MARK: Private

	/// What the walk reads of a root that builds one place for each of `xTypes`, the type of its `x`. Each builds `aBuilder`,
	/// then binds `x`, then `z`, which nothing reads, then builds `bBuilder`: a loop whose members make each other again, of
	/// which `B` receives `x`.
	private static func layout(ofXTypes xTypes: [String], bindsYFirst: Bool = false, buildsX: Bool = false) -> TypeKeyLayout {
		let nodeOfA = PlanNode()
		let nodeOfB = PlanNode()
		let root = xTypes.enumerated().map { index, xType in
			let x = Property(label: "x", typeDescription: .simple(name: xType))
			let bindingOfX: GeneratedCode = if buildsX {
				built(x, functionName: "", children: [], reads: [], node: PlanNode())
			} else if bindsYFirst {
				bound(Property(label: "y", typeDescription: .simple(name: "Bool")), otherBindings: [x])
			} else {
				bound(x, otherBindings: [])
			}
			return built(Property(label: "holder\(index)", typeDescription: .simple(name: "Holder\(index)")), functionName: "__safeDI_holder\(index)", children: [
				built(builderProperty("a"), functionName: "__safeDI_aBuilder", children: [rebinding("b")], reads: [builderProperty("b")], node: nodeOfA),
				bindingOfX,
				bound(Property(label: "z", typeDescription: .simple(name: "Bool")), otherBindings: []),
				built(builderProperty("b"), functionName: "__safeDI_bBuilder", children: [rebinding("a")], reads: [builderProperty("a"), x], node: nodeOfB),
			], reads: [builderProperty("a"), builderProperty("b")], node: PlanNode())
		}
		var layout = TypeKeyLayout()
		layout.declareOuter([])
		let isRead = layout.read(root)
		#expect(isRead)
		return layout
	}

	/// For each function named `name` the walk tells apart, in the order it reached them, how many places share it.
	private static func placesOfViews(named name: String, in layout: TypeKeyLayout) -> [Int] {
		layout.bodies.filter { $0.record?.functionName == name }.map(\.edges.count)
	}

	/// The place that builds `property`, in a function named `functionName` that holds `children`, or in place where the name
	/// is empty, from `reads`.
	private static func built(_ property: Property, functionName: String, children: [GeneratedCode], reads: [Property], node: PlanNode) -> GeneratedCode {
		let type = property.typeDescription.asInstantiatedType
		return .place(PlacePlan(code: .empty, record: .built(BuiltPlaceRecord(
			property: property,
			isErased: false,
			concreteType: type,
			isExtension: false,
			target: .initializer(type),
			arguments: reads.map { PlaceRead(argumentLabel: $0.label, label: $0.label, property: $0, source: .binding(label: $0.label)) },
			forwardedProperties: [],
			cycleParameters: [],
			callCycleArguments: [],
			functionName: functionName,
			isSendable: false,
			typesDeclaredEscaping: [],
			lineEnd: "",
			hasFunction: !functionName.isEmpty,
			children: children,
			node: node,
		))))
	}

	/// A place written as text that binds `property` and `otherBindings`.
	private static func bound(_ property: Property, otherBindings: [Property]) -> GeneratedCode {
		var record = AliasPlaceRecord(property: property, fulfillingProperty: nil, text: "let \(property.label) = value", reads: [])
		record.otherBindings = otherBindings
		return .place(PlacePlan(code: .empty, record: .alias(record)))
	}

	/// The place that makes `<label>Builder`, a member of a loop of builders, again.
	private static func rebinding(_ label: String) -> GeneratedCode {
		.place(PlacePlan(code: .empty, record: .closer(ClosingPlaceRecord(
			property: builderProperty(label),
			isErased: false,
			isExtension: false,
			closedOnFunctionName: "__safeDI_\(label)Builder",
			forwardedProperties: [],
			cycleArguments: [],
			rebindsLoopMember: true,
		))))
	}

	private static func builderProperty(_ label: String) -> Property {
		Property(label: "\(label)Builder", typeDescription: .simple(name: "Instantiator", generics: [.simple(name: label.uppercased())]))
	}
}
