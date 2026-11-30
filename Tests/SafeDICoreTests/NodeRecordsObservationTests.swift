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

/// The comparison every test makes of node records' root body with the tree's (`NodeRecordsObservation.differences`):
/// node records match the tree at every place of every test, so each way they can differ is shown here, on bodies made
/// by hand.
struct NodeRecordsObservationTests {
	@Test
	func differences_areNone_whenEachPlaceRecordsTheSameFields() {
		let comparison = NodeRecordsObservation.differences(between: [Self.place(Self.record("a", children: [Self.place(Self.record("b"))]))], and: [Self.place(Self.record("a", children: [Self.place(Self.record("b"))]))])
		#expect(comparison.differences == [])
		#expect(comparison.treePlaceCount == 2)
	}

	@Test
	func differences_nameTheCounts_whenTheTreeBuildsAnotherNumberOfStatements() {
		let comparison = NodeRecordsObservation.differences(between: [Self.place(Self.record("a")), Self.place(Self.record("b"))], and: [Self.place(Self.record("a"))])
		#expect(comparison.differences == ["root: the tree builds 2 statements, node records 1"])
	}

	@Test
	func differences_nameTheStatement_whenNodeRecordsMakeOneThatIsNoPlace() {
		let comparison = NodeRecordsObservation.differences(between: [Self.place(Self.record("a"))], and: [.text("let a = A()")])
		#expect(comparison.differences == ["root: node records made a statement that is no place"])
	}

	@Test
	func differences_nameThePlace_whenTheTreeWritesTextThere() {
		let comparison = NodeRecordsObservation.differences(between: [.indented(.text("let a = A()"), by: "    ")], and: [Self.place(Self.record("a"))])
		#expect(comparison.differences == ["root.a: the tree writes no place’s record"])
	}

	@Test
	func differences_nameTheIndentation_whenThePlacesAreIndentedApart() {
		let comparison = NodeRecordsObservation.differences(between: [.indented(.place(PlacePlan(code: .empty, record: .built(Self.record("a")))), by: "        ")], and: [Self.place(Self.record("a"))])
		#expect(comparison.differences == ["root.a: indented 8 in the tree, 4 by node records"])
	}

	@Test
	func differences_nameTheFieldAndItsPath_whenAChildsRecordDiffers() {
		let comparison = NodeRecordsObservation.differences(between: [Self.place(Self.record("a", children: [Self.place(Self.record("b", hasFunction: true))]))], and: [Self.place(Self.record("a", children: [Self.place(Self.record("b"))]))])
		#expect(comparison.differences == ["root.a.b: hasFunction is true in the tree, false by node records"])
	}

	@Test
	func differences_areNone_whenEachRenameRecordsTheSameFields() {
		let comparison = NodeRecordsObservation.differences(between: [Self.place(Self.renameRecord(text: "let b = a"))], and: [Self.place(Self.renameRecord(text: "let b = a"))])
		#expect(comparison.differences == [])
		#expect(comparison.treePlaceCount == 1)
	}

	@Test
	func differences_nameTheField_whenARenamesRecordDiffers() {
		let comparison = NodeRecordsObservation.differences(between: [Self.place(Self.renameRecord(text: "let b: A? = a"))], and: [Self.place(Self.renameRecord(text: "let b = a"))])
		#expect(comparison.differences == ["root.b: text is let b: A? = a in the tree, let b = a by node records"])
	}

	@Test
	func differences_nameThePlace_whenTheTreeWritesAnotherKindOfPlace() {
		let closer = ClosingPlaceRecord(property: Property(label: "a", typeDescription: .simple(name: "A")), isErased: false, isExtension: false, closedOnFunctionName: "__safeDI_a", forwardedProperties: [], cycleArguments: [])
		let comparison = NodeRecordsObservation.differences(
			between: [Self.place(Self.renameRecord(text: "let a = b")), Self.place(Self.record("a"))],
			and: [Self.place(Self.record("a")), .indented(.place(PlacePlan(code: .empty, record: .closer(closer))), by: "    ")],
		)
		#expect(comparison.differences == ["root.a: the tree writes another kind of place than node records", "root.a made again: the tree writes another kind of place than node records"])
	}

	@Test
	func differences_areNone_whenEachRebindingRecordsTheSameFields() {
		let comparison = NodeRecordsObservation.differences(between: [Self.rebinding(callingFunctionNamed: "__safeDI_aBuilder")], and: [Self.rebinding(callingFunctionNamed: "__safeDI_aBuilder")])
		#expect(comparison.differences == [])
		#expect(comparison.treePlaceCount == 1)
	}

	@Test
	func differences_nameTheField_whenARebindingCallsAnotherFunction() {
		let comparison = NodeRecordsObservation.differences(between: [Self.rebinding(callingFunctionNamed: "__safeDI_aBuilder")], and: [Self.rebinding(callingFunctionNamed: "__safeDI_bBuilder")])
		#expect(comparison.differences == ["root.aBuilder made again: closedOnFunctionName is __safeDI_aBuilder in the tree, __safeDI_bBuilder by node records"])
	}

	@Test
	func differences_areNone_whenAHolesPlacesWriteTheSameText() {
		let hole = GeneratedCode.sequence([Self.textPlace("binding"), Self.textPlace("site")])
		let comparison = NodeRecordsObservation.differences(between: [Self.place(Self.record("a", children: [.indented(hole, by: "    ")]))], and: [Self.place(Self.record("a", children: [.indented(hole, by: "    ")]))])
		#expect(comparison.differences == [])
		#expect(comparison.treePlaceCount == 3)
	}

	@Test
	func differences_nameTheCounts_whenTheTreeBindsAnotherNumberOfPayloadsBeforeAPlace() {
		let comparison = NodeRecordsObservation.differences(
			between: [.sequence([Self.textPlace("payload"), Self.textPlace("site")])],
			and: [Self.textPlace("site")],
		)
		#expect(comparison.differences == ["root: the tree builds 2 statements, node records 1"])
	}

	@Test
	func differences_nameTheIndentation_whenASequencesPlacesAreIndentedApart() {
		let comparison = NodeRecordsObservation.differences(
			between: [.indented(.sequence([Self.textPlace("site")]), by: "    ")],
			and: [.sequence([.indented(Self.textPlace("site"), by: "        ")])],
		)
		#expect(comparison.differences == ["root.site: indented 4 in the tree, 8 by node records"])
	}

	@Test
	func differences_nameThePayload_whenAPayloadBoundBeforeAPlaceDiffers() {
		let comparison = NodeRecordsObservation.differences(
			between: [.sequence([Self.textPlace("payload", text: "let payload = a"), .place(PlacePlan(code: .empty, record: .built(Self.record("b"))))])],
			and: [.sequence([Self.textPlace("payload", text: "let payload = c"), .place(PlacePlan(code: .empty, record: .built(Self.record("b"))))])],
		)
		#expect(comparison.differences == ["root.payload: text is let payload = a in the tree, let payload = c by node records"])
	}

	/// A place written as `text`, with a rename's record that binds `label` and reads nothing, as a hole's site and the
	/// payloads before it are.
	private static func textPlace(_ label: String, text: String? = nil) -> GeneratedCode {
		let text = text ?? "let \(label) = \(label)Value"
		return .place(PlacePlan(code: .text(text), record: .alias(AliasPlaceRecord(property: Property(label: label, typeDescription: .simple(name: "T")), fulfillingProperty: nil, text: text))))
	}

	@Test
	func differences_nameTheField_whenTheClosingPlacesDiffer() {
		let comparison = NodeRecordsObservation.differences(between: [Self.place(Self.closingRecord("a", closedOnFunctionName: "__safeDI_a_"))], and: [Self.place(Self.closingRecord("a"))])
		#expect(comparison.differences == ["root.a made again: closedOnFunctionName is __safeDI_a_ in the tree, __safeDI_a by node records"])
		#expect(comparison.treePlaceCount == 1)
	}

	@Test
	func enclosingFunctionDifferences_nameTheFunctionAndWhereEachTextDeclaresIt_whenTheRecordsLayOutAFunctionInAnotherBody() {
		// A real layout's two texts: the tree declares `__safeDI_midBuilder` in the body of the function that calls it, and
		// the layout from node records declared it in the root's body, place for place the same records.
		let differences = NodeRecordsObservation.enclosingFunctionDifferences(tree: Self.textDeclaringMidBuilder(inABuilder: true), nodeRecords: Self.textDeclaringMidBuilder(inABuilder: false))
		#expect(differences == ["root: __safeDI_midBuilder is declared in [__safeDI_aBuilder] in the tree, in [the root’s body] by node records"])
	}

	@Test
	func enclosingFunctionDifferences_areNone_whenEachTextDeclaresEveryFunctionInTheSameBody() {
		#expect(NodeRecordsObservation.enclosingFunctionDifferences(tree: Self.textDeclaringMidBuilder(inABuilder: true), nodeRecords: Self.textDeclaringMidBuilder(inABuilder: true)) == [])
	}

	@Test
	func enclosingFunctionDifferences_nameTheFunction_whenOnlyOneTextDeclaresIt() {
		let differences = NodeRecordsObservation.enclosingFunctionDifferences(tree: Self.textDeclaringMidBuilder(inABuilder: true), nodeRecords: """
		extension Root {
		    public convenience init() {
		        @Sendable func __safeDI_aBuilder() -> A {
		            return A()
		        }
		        self.init(aBuilder: Instantiator<A>(__safeDI_aBuilder))
		    }
		}
		""")
		#expect(differences == [
			"root: __safeDI_midBuilder is declared in [__safeDI_aBuilder] in the tree, in [] by node records",
			"root: __safeDI_xBuilder is declared in [__safeDI_midBuilder] in the tree, in [] by node records",
		])
	}

	/// A root's code that declares `__safeDI_midBuilder` in the body of `__safeDI_aBuilder`, which calls it, or in the
	/// root's body before it.
	private static func textDeclaringMidBuilder(inABuilder: Bool) -> String {
		let midBuilder = """
		func __safeDI_midBuilder() -> Mid {
		    func __safeDI_xBuilder() -> X {
		        let renamed: Instantiator<X>? = Instantiator<X>(__safeDI_xBuilder)
		        return X(renamed: renamed)
		    }
		    let xBuilder = Instantiator<X>(__safeDI_xBuilder)
		    let renamed: Instantiator<X>? = xBuilder // Declared as Mid.renamed
		    let aBuilder = Instantiator<A> {
		        __safeDI_aBuilder(renamed: renamed)
		    }
		    return Mid(xBuilder: xBuilder, renamed: renamed, aBuilder: aBuilder)
		}
		"""
		func indented(_ text: String, by count: Int) -> String {
			text.split(separator: "\n").map { String(repeating: " ", count: count) + $0 }.joined(separator: "\n")
		}
		return """
		extension Root {
		    public convenience init() {
		        func __safeDI_aBuilder(renamed: Instantiator<X>?) -> A {
		\(inABuilder ? indented(midBuilder, by: 12) + "\n" : "")\
		            let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
		            return A(renamed: renamed, midBuilder: midBuilder)
		        }
		\(inABuilder ? "" : indented(midBuilder, by: 8) + "\n")\
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(renamed: nil)
		        }
		        self.init(aBuilder: aBuilder)
		    }
		}
		"""
	}

	/// `record` as a place, indented as a child of a builder function is.
	private static func place(_ record: ClosingPlaceRecord) -> GeneratedCode {
		.indented(.place(PlacePlan(code: .empty, record: .closer(record))), by: "    ")
	}

	/// A place that closes a cycle on the function that builds `<label>: <Label>`.
	private static func closingRecord(_ label: String, closedOnFunctionName: String? = nil) -> ClosingPlaceRecord {
		ClosingPlaceRecord(
			property: Property(label: label, typeDescription: .simple(name: label.uppercased())),
			isErased: false,
			isExtension: false,
			closedOnFunctionName: closedOnFunctionName ?? "__safeDI_\(label)",
			forwardedProperties: [],
			cycleArguments: [],
		)
	}

	/// `record` as a place, indented as a child of a builder function is.
	private static func place(_ record: BuiltPlaceRecord) -> GeneratedCode {
		.indented(.place(PlacePlan(code: .empty, record: .built(record))), by: "    ")
	}

	/// `record` as a place, indented as a child of a builder function is.
	private static func place(_ record: AliasPlaceRecord) -> GeneratedCode {
		.indented(.place(PlacePlan(code: .text(record.text), record: .alias(record))), by: "    ")
	}

	/// A loop member's rebinding of `aBuilder: Instantiator<A>`, calling `functionName`, indented as a child of a builder
	/// function is.
	private static func rebinding(callingFunctionNamed functionName: String) -> GeneratedCode {
		.indented(.place(PlacePlan(code: .empty, record: .closer(ClosingPlaceRecord(
			property: Property(label: "aBuilder", typeDescription: .simple(name: "Instantiator", generics: [.simple(name: "A")])),
			isErased: false,
			isExtension: false,
			closedOnFunctionName: functionName,
			forwardedProperties: [],
			cycleArguments: [],
			rebindsLoopMember: true,
		)))), by: "    ")
	}

	/// A rename of `a: A` as `b: A`, written as `text`.
	private static func renameRecord(text: String) -> AliasPlaceRecord {
		let type = TypeDescription.simple(name: "A")
		return AliasPlaceRecord(property: Property(label: "b", typeDescription: type), fulfillingProperty: Property(label: "a", typeDescription: type), text: text)
	}

	/// A place that builds `<label>: <Label>`, with `children`.
	private static func record(_ label: String, hasFunction: Bool = false, children: [GeneratedCode] = []) -> BuiltPlaceRecord {
		let type = TypeDescription.simple(name: label.uppercased())
		return BuiltPlaceRecord(
			property: Property(label: label, typeDescription: type),
			isErased: false,
			concreteType: type,
			isExtension: false,
			target: .initializer(type),
			arguments: [],
			forwardedProperties: [],
			cycleParameters: [],
			callCycleArguments: [],
			functionName: "__safeDI_\(label)",
			isSendable: false,
			typesDeclaredEscaping: [],
			lineEnd: "",
			hasFunction: hasFunction,
			children: children,
			node: PlanNode(),
		)
	}
}
