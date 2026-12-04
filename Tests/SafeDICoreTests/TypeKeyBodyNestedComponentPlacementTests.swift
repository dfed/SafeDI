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

/// Where the type key nests functions as the path key does (`declaresLoopMembersAsThePathKeyDoes`), a cycle that two
/// bodies each build alike, which the path key writes once in each, is declared once, in the nearest body that encloses
/// both (`TypeKeyLayout.nearestBodyEnclosing(_:)`).
struct TypeKeyBodyNestedComponentPlacementTests {
	@Test
	func statements_declaresTheCycleInTheBodyEnclosingBothCallers_whenTwoBodiesBuildItAlike() throws {
		// `P`'s body and `Q`'s each build `aBuilder`, so the cycle of `A` and `B` is declared once, in the root's body,
		// which encloses both, before `P`'s statement, the first that reaches it.
		let statements = try #require(TypeKeyBody.statements(ofRootBody: Self.rootBody(), laysOutEveryLoop: true, declaresLoopMembersAsThePathKeyDoes: true))
		#expect(GeneratedCode.lines(statements).spelled() == """
		        func __safeDI_aBuilder() -> A {
		            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
		            return A(bBuilder: bBuilder)
		        }
		        func __safeDI_bBuilder() -> B {
		            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
		            return B(aBuilder: aBuilder)
		        }
		        func __safeDI_pBuilder() -> P {
		            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
		            return P(aBuilder: aBuilder)
		        }
		        let pBuilder = Instantiator<P>(__safeDI_pBuilder)
		        func __safeDI_qBuilder() -> Q {
		            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
		            return Q(aBuilder: aBuilder)
		        }
		        let qBuilder = Instantiator<Q>(__safeDI_qBuilder)
		""")
	}

	@Test
	func statements_declaresTheCycleBeforeTheStatementLeadingToTheDeeperCaller_whenOneCallerIsNestedTwoBodiesDown() throws {
		// `P`'s body builds `R`, whose body builds `aBuilder`, and `Q`'s body builds it too: the root's body encloses both
		// callers, and the cycle is declared before `P`'s statement, which leads to `R`'s body. `R`'s function, which only
		// `P`'s body calls, is declared in the root's body too, ahead of the cycle it calls.
		let rootBody: [GeneratedCode] = [
			Self.built("p", children: [Self.built("r", children: [Self.cycle()], reads: ["a"])], reads: ["r"]),
			Self.built("q", children: [Self.cycle()], reads: ["a"]),
		]
		let statements = try #require(TypeKeyBody.statements(ofRootBody: rootBody, laysOutEveryLoop: true, declaresLoopMembersAsThePathKeyDoes: true))
		#expect(GeneratedCode.lines(statements).spelled() == """
		        func __safeDI_rBuilder() -> R {
		            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
		            return R(aBuilder: aBuilder)
		        }
		        func __safeDI_aBuilder() -> A {
		            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
		            return A(bBuilder: bBuilder)
		        }
		        func __safeDI_bBuilder() -> B {
		            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
		            return B(aBuilder: aBuilder)
		        }
		        func __safeDI_pBuilder() -> P {
		            let rBuilder = Instantiator<R>(__safeDI_rBuilder)
		            return P(rBuilder: rBuilder)
		        }
		        let pBuilder = Instantiator<P>(__safeDI_pBuilder)
		        func __safeDI_qBuilder() -> Q {
		            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
		            return Q(aBuilder: aBuilder)
		        }
		        let qBuilder = Instantiator<Q>(__safeDI_qBuilder)
		""")
	}

	// MARK: Private

	/// The root's `pBuilder: Instantiator<P>` and `qBuilder: Instantiator<Q>`, whose `P` and `Q` each build
	/// `aBuilder: Instantiator<A>`, whose `A` builds `bBuilder`, whose `B` closes the cycle on `aBuilder`.
	private static func rootBody() -> [GeneratedCode] {
		[
			built("p", children: [cycle()], reads: ["a"]),
			built("q", children: [cycle()], reads: ["a"]),
		]
	}

	private static func cycle() -> GeneratedCode {
		let b = built("b", children: [closer("a")], reads: ["a"])
		return built("a", children: [b], reads: ["b"])
	}

	/// The place `<label>Builder: Instantiator<Label>`, whose function holds `children` and builds its type with
	/// `<read>Builder` for each of `reads`.
	private static func built(_ label: String, children: [GeneratedCode], reads: [String]) -> GeneratedCode {
		let type = TypeDescription.simple(name: label.uppercased())
		let record = BuiltPlaceRecord(
			property: builderProperty(label),
			isErased: false,
			concreteType: type,
			isExtension: false,
			target: .initializer(type),
			arguments: reads.map { read("\($0)Builder", type: builderProperty($0).typeDescription) },
			forwardedProperties: [],
			cycleParameters: [],
			callCycleArguments: [],
			functionName: "__safeDI_\(label)Builder",
			isSendable: false,
			typesDeclaredEscaping: [],
			lineEnd: "",
			hasFunction: true,
			children: children.map { .indented($0, by: "    ") },
			node: PlanNode(),
		)
		return .place(PlacePlan(code: .text("let \(label)Builder = Instantiator<\(label.uppercased())>(__safeDI_\(label)Builder)"), record: .built(record)))
	}

	/// A call of `<label>Builder`'s function, which closes a cycle on it.
	private static func closer(_ label: String) -> GeneratedCode {
		.place(PlacePlan(code: .empty, record: .closer(ClosingPlaceRecord(
			property: builderProperty(label),
			isErased: false,
			isExtension: false,
			closedOnFunctionName: "__safeDI_\(label)Builder",
			forwardedProperties: [],
			cycleArguments: [],
			rebindsLoopMember: false,
		))))
	}

	private static func builderProperty(_ label: String) -> Property {
		Property(label: "\(label)Builder", typeDescription: .simple(name: "Instantiator", generics: [.simple(name: label.uppercased())]))
	}

	private static func read(_ label: String, type: TypeDescription) -> PlaceRead {
		PlaceRead(argumentLabel: label, label: label, property: Property(label: label, typeDescription: type), source: .binding(label: label))
	}
}
