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

/// What the levels of the libraries a call passes through hand on (`FillDispatcher.CarriedLevels`), for levels that no app
/// is known to write: apps reach the rest of it in the library tests.
struct FillDispatcherCarriedLevelsTests {
	/// The way through each level lists the libraries whose deferred parameters it hands on in the order it meets them. The
	/// levels below lead to one another in several loops, on which passes that each started over would list the same three
	/// libraries in another order every time, and so never end.
	@Test
	func handedThrough_endsWithEveryLibraryOnTheWays_whenLevelsLeadToOneAnotherInSeveralLoops() {
		let first = Self.key(ofLibrary: "First")
		let second = Self.key(ofLibrary: "Second")
		let third = Self.key(ofLibrary: "Third")
		let levels = ScopeGenerator.FillDispatcher.CarriedLevels(
			entered: [first],
			enumsByKey: [
				first: Self.level(first, cases: [
					Self.place(),
					Self.fill(of: third, thenAtLevel: second, handingOnParameterOf: "First"),
				]),
				second: Self.level(second, cases: [
					Self.fill(of: second, thenAtLevel: third, handingOnParameterOf: "Second"),
					.init(name: "nested", kind: .nested(enumKey: first, enumType: first.seamType, isIndirect: true)),
				]),
				third: Self.level(third, cases: [
					Self.place(handingOnParameterOf: "Third"),
					Self.fill(of: second, thenAtLevel: first),
					Self.place(),
				]),
			],
		)

		var origins = [TypeDescription: SeamSignature.Hole.Field.SeamParameterOrigin]()
		let handedThrough = levels.handedThrough(ofLabel: Self.label, memoOriginBySeamType: &origins)

		#expect(handedThrough.mapValues { $0.ownForms.memoSeamTypes.map(\.asSource).sorted() } == [
			first: ["First", "Second", "Third"],
			second: ["First", "Second", "Third"],
			third: ["First", "Second", "Third"],
		])
		#expect(handedThrough.mapValues(\.handsOnWhatItIsHanded) == [first: true, second: true, third: true])
	}

	private static let label = "lamp"

	private static func key(ofLibrary name: String) -> SeamSignature.ScopeEnum.Key {
		.init(seamType: .simple(name: name), holeType: .init(instantiatedType: .simple(name: "Window"), builtType: .simple(name: "Window")), isSendable: false)
	}

	private static func level(_ key: SeamSignature.ScopeEnum.Key, cases: [SeamSignature.ScopeEnum.Case]) -> SeamSignature.ScopeEnum {
		.init(key: key, typeName: "Level", builderLabel: "window", cases: cases, describesActor: false)
	}

	private static func place(handingOnParameterOf library: String? = nil) -> SeamSignature.ScopeEnum.Case {
		.init(name: "place", kind: .place(sites: []), values: library.map(values(ofParameterOf:)))
	}

	private static func fill(of filled: SeamSignature.ScopeEnum.Key, thenAtLevel next: SeamSignature.ScopeEnum.Key, handingOnParameterOf library: String? = nil) -> SeamSignature.ScopeEnum.Case {
		.init(name: "fill", kind: .fill(innerKey: filled, innerEnumType: filled.seamType, enumKey: next, enumType: next.seamType, isIndirect: true), values: library.map(values(ofParameterOf:)))
	}

	/// What a case holds that hands on `library`'s deferred parameter.
	private static func values(ofParameterOf library: String) -> SeamSignature.ScopeEnum.Values {
		let seamType = TypeDescription.simple(name: library)
		return .init(typeName: "Values", fields: [.init(
			property: Property(label: label, typeDescription: .simple(name: "Lamp")),
			access: .public,
			declaringType: seamType,
			declarationLocation: nil,
			deferral: .deferred(isSendable: false),
			isSeamParameter: true,
			seamParameterOrigin: .init(seamType: seamType, seamDeclarationLocation: nil, isPassThrough: false, receivers: []),
		)])
	}
}
