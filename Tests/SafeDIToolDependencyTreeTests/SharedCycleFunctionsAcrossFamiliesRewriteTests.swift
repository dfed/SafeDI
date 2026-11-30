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
@testable import SafeDIToolTestSupport

/// Entry 24 across families (`SharedCycleFunctionsAcrossFamiliesRewrite`): node records write one `@Sendable` set of a
/// cycle's functions that the plain family calls too, where the tree writes a set per family. The records' texts here
/// are what the tool lays out for the fixtures of `SafeDIToolPerTypePlanShapesTests` and
/// `SafeDIToolSharedCycleAcrossFamiliesValueTests`, the trees' what release 2.4.5 writes for them; each mutation is one
/// the reader-mutation check makes of a records text.
struct SharedCycleFunctionsAcrossFamiliesRewriteTests {
	// MARK: Tests – shapes approved

	@Test(arguments: Self.approvedShapes)
	func rewrite_writesTheTreesText_whenRecordsShareOneSendableSetOfCycleFunctionsAcrossFamilies(shape: Shape) {
		#expect(SharedCycleFunctionsAcrossFamiliesRewrite.rewritten(shape.records, treeText: shape.tree) == shape.tree)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: shape.records, treeText: shape.tree)?.entries == [24])
	}

	@Test
	func rewrite_returnsNil_whenTextsAreEqual() {
		#expect(SharedCycleFunctionsAcrossFamiliesRewrite.rewritten(Self.midTree, treeText: Self.midTree) == nil)
	}

	@Test
	func rewrite_returnsNil_whenNoRecordsFunctionStandsForAPlainAndASendableFunction() {
		// The records name one `@Sendable` function otherwise and build the same values: entry 58's difference, not this one's.
		let nodeRecordsText = Self.midTree.replacingOccurrences(of: "__safeDI_sendableBuilder", with: "__safeDI_otherBuilder")
		#expect(nodeRecordsText != Self.midTree)
		#expect(SharedCycleFunctionsAcrossFamiliesRewrite.rewritten(nodeRecordsText, treeText: Self.midTree) == nil)
	}

	// MARK: Tests – mutations rejected

	@Test(arguments: Self.mutations)
	func rewrite_returnsNil_whenRecordsBuildAnotherValue(mutation: Mutation) {
		let nodeRecordsText = mutation.records.replacingOccurrences(of: mutation.replacing, with: mutation.with)
		#expect(nodeRecordsText != mutation.records)
		#expect(SharedCycleFunctionsAcrossFamiliesRewrite.rewritten(nodeRecordsText, treeText: mutation.tree) == nil)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: nodeRecordsText, treeText: mutation.tree) == nil)
	}

	@Test
	func rewrite_returnsNil_whenTreesSendableFunctionIsPlainInRecords() {
		let nodeRecordsText = Self.midRecords.replacingOccurrences(of: "@Sendable nonisolated func __safeDI_againBuilder", with: "func __safeDI_againBuilder")
		#expect(nodeRecordsText != Self.midRecords)
		#expect(SharedCycleFunctionsAcrossFamiliesRewrite.rewritten(nodeRecordsText, treeText: Self.midTree) == nil)
	}

	@Test
	func rewrite_returnsNil_whenRecordsDeclareAFunctionTheTreeReadsAsAValue() {
		let nodeRecordsText = Self.midRecords.replacingOccurrences(of: "SendableInstantiator<T3>(__safeDI_againBuilder)", with: "SendableInstantiator<T3>(__safeDI_unknown)")
		#expect(SharedCycleFunctionsAcrossFamiliesRewrite.rewritten(nodeRecordsText, treeText: Self.midTree) == nil)
		let treeText = Self.midTree.replacingOccurrences(of: "SendableInstantiator<T3>(__safeDI_sendableBuilder)", with: "SendableInstantiator<T3>(__safeDI_unknown)")
		#expect(SharedCycleFunctionsAcrossFamiliesRewrite.rewritten(Self.midRecords, treeText: treeText) == nil)
	}

	@Test
	func rewrite_writesTheTreesText_whenFunctionsAreNestedAndResolvedNearestFirst() {
		// Each text nests its cycle's functions in the function that builds `Mid`, under names the root's body also declares.
		let outer = """
		        func __safeDI_plainBuilder() -> T4 {
		            return T4()
		        }
		        let unrelated = Instantiator<T4>(__safeDI_plainBuilder)

		"""
		func nested(_ text: String) -> String {
			let lines = text.components(separatedBy: "\n")
			guard let midStart = lines.firstIndex(where: { $0.contains("func __safeDI_mid()") }),
			      let midEnd = lines[midStart...].firstIndex(of: "        }")
			else { return text }
			let cycleFunctions = lines[2..<midStart].map { "    " + $0 }
			var result = Array(lines[..<2])
			result.append(outer.trimmingCharacters(in: .newlines))
			result.append(lines[midStart])
			result += cycleFunctions
			result += lines[(midStart + 1)...midEnd]
			result += lines[(midEnd + 1)...]
			return result.joined(separator: "\n")
		}
		let nodeRecordsText = nested(Self.midRecords)
		let treeText = nested(Self.midTree)
		#expect(nodeRecordsText.contains("            @Sendable nonisolated func __safeDI_againBuilder() -> T3 {"))
		#expect(treeText.contains("            @Sendable nonisolated func __safeDI_sendableBuilder() -> T3 {"))
		// Read outermost first, `__safeDI_plainBuilder` inside `__safeDI_mid` would be the root's `T4` builder in both texts.
		#expect(SharedCycleFunctionsAcrossFamiliesRewrite.rewritten(nodeRecordsText, treeText: treeText) == treeText)
		// The root's own line reads the `T4` builder; reading the nested cycle function instead is another value.
		let treeReadingNested = treeText.replacingOccurrences(of: "let unrelated = Instantiator<T4>(__safeDI_plainBuilder)", with: "let unrelated = Instantiator<T4>(__safeDI_mid)")
		#expect(SharedCycleFunctionsAcrossFamiliesRewrite.rewritten(nodeRecordsText, treeText: treeReadingNested) == nil)
	}

	// MARK: Shapes

	struct Shape: CustomTestStringConvertible, Sendable {
		let name: String
		let records: String
		let tree: String
		var testDescription: String {
			name
		}
	}

	struct Mutation: CustomTestStringConvertible, Sendable {
		let name: String
		let records: String
		let tree: String
		let replacing: String
		let with: String
		var testDescription: String {
			name
		}
	}

	static let approvedShapes = [
		Shape(name: "type below the root holds both builders", records: midRecords, tree: midTree),
		Shape(name: "a plain and a Sendable builder each reach the cycle through another type", records: sendableThroughOtherTypeRecords, tree: sendableThroughOtherTypeTree),
		Shape(name: "root holds both builders of a two-type cycle", records: twoTypeCycleRecords, tree: twoTypeCycleTree),
		Shape(name: "functions take a value", records: parameterRecords, tree: parameterTree),
	]

	static let mutations = [
		Mutation(name: "argument set to nil", records: midRecords, tree: midTree, replacing: "    return T3(againBuilder: againBuilder)\n        }\n        func __safeDI_mid", with: "    return T3(againBuilder: nil)\n        }\n        func __safeDI_mid"),
		Mutation(name: "argument dropped", records: midRecords, tree: midTree, replacing: "Mid(plainBuilder: plainBuilder, sendableBuilder: sendableBuilder)", with: "Mid(plainBuilder: plainBuilder)"),
		Mutation(name: "arguments swapped", records: midRecords, tree: midTree, replacing: "Mid(plainBuilder: plainBuilder, sendableBuilder: sendableBuilder)", with: "Mid(plainBuilder: sendableBuilder, sendableBuilder: plainBuilder)"),
		Mutation(name: "shared function's argument set to nil", records: sendableThroughOtherTypeRecords, tree: sendableThroughOtherTypeTree, replacing: "return C(dBuilder: dBuilder)", with: "return C(dBuilder: nil)"),
		Mutation(name: "plain function calls another cycle member", records: sendableThroughOtherTypeRecords, tree: sendableThroughOtherTypeTree, replacing: "    let cBuilder = Instantiator<C>(__safeDI_cBuilder)\n            return B(", with: "    let cBuilder = Instantiator<C>(__safeDI_dBuilder)\n            return B("),
		Mutation(name: "cycle closed on the other member", records: twoTypeCycleRecords, tree: twoTypeCycleTree, replacing: "let aBuilder = Instantiator<A>(__safeDI_aBuilder)", with: "let aBuilder = Instantiator<A>(__safeDI_bBuilder)"),
		Mutation(name: "another value of the same type handed", records: parameterRecords, tree: parameterTree, replacing: "SendableInstantiator<T3> { __safeDI_againBuilder(token: token) }", with: "SendableInstantiator<T3> { __safeDI_againBuilder(token: backup) }"),
		Mutation(name: "handed argument dropped", records: parameterRecords, tree: parameterTree, replacing: "Instantiator<T3> { __safeDI_plainBuilder(token: token) }", with: "Instantiator<T3> { __safeDI_plainBuilder() }"),
		Mutation(name: "handed arguments swapped", records: parameterRecords, tree: parameterTree, replacing: "    return T3(againBuilder: againBuilder, token: token, backup: backup)\n        }\n        let", with: "    return T3(againBuilder: againBuilder, token: backup, backup: token)\n        }\n        let"),
		Mutation(name: "parameter dropped", records: parameterRecords, tree: parameterTree, replacing: "@Sendable nonisolated func __safeDI_againBuilder(token: Token) -> T3 {", with: "@Sendable nonisolated func __safeDI_againBuilder() -> T3 {"),
	]

	static let midRecords = """
	extension Root {
	    public convenience init() {
	        func __safeDI_plainBuilder() -> T3 {
	            let againBuilder = Instantiator<T3>(__safeDI_againBuilder)
	            return T3(againBuilder: againBuilder)
	        }
	        @Sendable nonisolated func __safeDI_againBuilder() -> T3 {
	            let againBuilder = Instantiator<T3>(__safeDI_againBuilder)
	            return T3(againBuilder: againBuilder)
	        }
	        func __safeDI_mid() -> Mid {
	            let plainBuilder = Instantiator<T3>(__safeDI_plainBuilder)
	            let sendableBuilder = SendableInstantiator<T3>(__safeDI_againBuilder)
	            return Mid(plainBuilder: plainBuilder, sendableBuilder: sendableBuilder)
	        }
	        let mid: Mid = __safeDI_mid()
	        self.init(mid: mid)
	    }
	}
	"""

	static let midTree = """
	extension Root {
	    public convenience init() {
	        func __safeDI_plainBuilder() -> T3 {
	            let againBuilder = Instantiator<T3>(__safeDI_plainBuilder)
	            return T3(againBuilder: againBuilder)
	        }
	        @Sendable nonisolated func __safeDI_sendableBuilder() -> T3 {
	            let againBuilder = Instantiator<T3>(__safeDI_sendableBuilder)
	            return T3(againBuilder: againBuilder)
	        }
	        func __safeDI_mid() -> Mid {
	            let plainBuilder = Instantiator<T3>(__safeDI_plainBuilder)
	            let sendableBuilder = SendableInstantiator<T3>(__safeDI_sendableBuilder)
	            return Mid(plainBuilder: plainBuilder, sendableBuilder: sendableBuilder)
	        }
	        let mid: Mid = __safeDI_mid()
	        self.init(mid: mid)
	    }
	}
	"""

	static let sendableThroughOtherTypeRecords = """
	extension Root {
	    public convenience init() {
	        @Sendable nonisolated func __safeDI_cBuilder() -> C {
	            let dBuilder = Instantiator<D>(__safeDI_dBuilder)
	            return C(dBuilder: dBuilder)
	        }
	        @Sendable nonisolated func __safeDI_dBuilder() -> D {
	            let cBuilder = Instantiator<C>(__safeDI_cBuilder)
	            return D(cBuilder: cBuilder)
	        }
	        @Sendable nonisolated func __safeDI_aBuilder() -> A {
	            let cBuilder = Instantiator<C>(__safeDI_cBuilder)
	            return A(cBuilder: cBuilder)
	        }
	        let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder)
	        func __safeDI_bBuilder() -> B {
	            let cBuilder = Instantiator<C>(__safeDI_cBuilder)
	            return B(cBuilder: cBuilder)
	        }
	        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
	        self.init(aBuilder: aBuilder, bBuilder: bBuilder)
	    }
	}
	"""

	static let sendableThroughOtherTypeTree = """
	extension Root {
	    public convenience init() {
	        @Sendable nonisolated func __safeDI_cBuilder() -> C {
	            let dBuilder = Instantiator<D>(__safeDI_dBuilder)
	            return C(dBuilder: dBuilder)
	        }
	        @Sendable nonisolated func __safeDI_dBuilder() -> D {
	            let cBuilder = Instantiator<C>(__safeDI_cBuilder)
	            return D(cBuilder: cBuilder)
	        }
	        @Sendable nonisolated func __safeDI_aBuilder() -> A {
	            let cBuilder = Instantiator<C>(__safeDI_cBuilder)
	            return A(cBuilder: cBuilder)
	        }
	        let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder)
	        func __safeDI_cBuilder_() -> C {
	            let dBuilder = Instantiator<D>(__safeDI_dBuilder_)
	            return C(dBuilder: dBuilder)
	        }
	        func __safeDI_dBuilder_() -> D {
	            let cBuilder = Instantiator<C>(__safeDI_cBuilder_)
	            return D(cBuilder: cBuilder)
	        }
	        func __safeDI_bBuilder() -> B {
	            let cBuilder = Instantiator<C>(__safeDI_cBuilder_)
	            return B(cBuilder: cBuilder)
	        }
	        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
	        self.init(aBuilder: aBuilder, bBuilder: bBuilder)
	    }
	}
	"""

	static let twoTypeCycleRecords = """
	extension Root {
	    public convenience init() {
	        @Sendable nonisolated func __safeDI_bBuilder() -> B {
	            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
	            return B(aBuilder: aBuilder)
	        }
	        @Sendable nonisolated func __safeDI_aBuilder() -> A {
	            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
	            return A(bBuilder: bBuilder)
	        }
	        func __safeDI_plainBuilder() -> A {
	            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
	            return A(bBuilder: bBuilder)
	        }
	        let plainBuilder = Instantiator<A>(__safeDI_plainBuilder)
	        let sendableBuilder = SendableInstantiator<A>(__safeDI_aBuilder)
	        self.init(plainBuilder: plainBuilder, sendableBuilder: sendableBuilder)
	    }
	}
	"""

	static let twoTypeCycleTree = """
	extension Root {
	    public convenience init() {
	        func __safeDI_plainBuilder() -> A {
	            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
	            return A(bBuilder: bBuilder)
	        }
	        func __safeDI_bBuilder() -> B {
	            let aBuilder = Instantiator<A>(__safeDI_plainBuilder)
	            return B(aBuilder: aBuilder)
	        }
	        let plainBuilder = Instantiator<A>(__safeDI_plainBuilder)
	        @Sendable nonisolated func __safeDI_sendableBuilder() -> A {
	            let bBuilder = Instantiator<B>(__safeDI_bBuilder_)
	            return A(bBuilder: bBuilder)
	        }
	        @Sendable nonisolated func __safeDI_bBuilder_() -> B {
	            let aBuilder = Instantiator<A>(__safeDI_sendableBuilder)
	            return B(aBuilder: aBuilder)
	        }
	        let sendableBuilder = SendableInstantiator<A>(__safeDI_sendableBuilder)
	        self.init(plainBuilder: plainBuilder, sendableBuilder: sendableBuilder)
	    }
	}
	"""

	/// Written by hand: no shape the records lay out yet hands a cycle's functions a value, but the rewrite reads one as it
	/// would read a generated text, and the reader-mutation check's mutations of a handed value need one.
	static let parameterRecords = """
	extension Root {
	    public convenience init(token: Token, backup: Token) {
	        func __safeDI_plainBuilder(token: Token) -> T3 {
	            let againBuilder = Instantiator<T3> { __safeDI_againBuilder(token: token) }
	            return T3(againBuilder: againBuilder, token: token, backup: backup)
	        }
	        @Sendable nonisolated func __safeDI_againBuilder(token: Token) -> T3 {
	            let againBuilder = Instantiator<T3> { __safeDI_againBuilder(token: token) }
	            return T3(againBuilder: againBuilder, token: token, backup: backup)
	        }
	        let plainBuilder = Instantiator<T3> { __safeDI_plainBuilder(token: token) }
	        let sendableBuilder = SendableInstantiator<T3> { __safeDI_againBuilder(token: token) }
	        self.init(plainBuilder: plainBuilder, sendableBuilder: sendableBuilder)
	    }
	}
	"""

	static let parameterTree = """
	extension Root {
	    public convenience init(token: Token, backup: Token) {
	        func __safeDI_plainBuilder(token: Token) -> T3 {
	            let againBuilder = Instantiator<T3> { __safeDI_plainBuilder(token: token) }
	            return T3(againBuilder: againBuilder, token: token, backup: backup)
	        }
	        let plainBuilder = Instantiator<T3> { __safeDI_plainBuilder(token: token) }
	        @Sendable nonisolated func __safeDI_sendableBuilder(token: Token) -> T3 {
	            let againBuilder = Instantiator<T3> { __safeDI_sendableBuilder(token: token) }
	            return T3(againBuilder: againBuilder, token: token, backup: backup)
	        }
	        let sendableBuilder = SendableInstantiator<T3> { __safeDI_sendableBuilder(token: token) }
	        self.init(plainBuilder: plainBuilder, sendableBuilder: sendableBuilder)
	    }
	}
	"""
}
