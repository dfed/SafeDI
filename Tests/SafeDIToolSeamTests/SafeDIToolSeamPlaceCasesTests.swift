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

/// A place case of a seam's scope enums by its cases (`SeamSignature.ScopeEnum.Case.Kind.place`): the cases of the seam's
/// places (`Places.cases`) whose owner is the case's type, property and family, in their order, beside the sites, which
/// every reader still reads.
struct SafeDIToolSeamPlaceCasesTests: ~Copyable {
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func scopeEnums_listThreeCasesForEightyOneSites_whenFourLayersOfThreeLeadToOnePlace() async throws {
		let output = try await layeredSeamOutput()
		let signature = try #require(output.modules["Feature"]?.generateOutput?.seamSignaturesWrittenToModuleInfo?.first?.signature)
		let (cases, sites) = try #require(Self.gadgetPlace(of: signature))
		// Eighty-one paths to `Panel`'s `gadget` in the plain family: the place graph keys `Panel`'s level by the edge into it
		// (`panel1`, `panel2`, `panel3` of `Tile`), so the enum case lists three cases of twenty-seven places each, in their
		// order in `Places.cases`, which hold every site it lists.
		#expect(sites.count == 81)
		#expect(cases.count == 3)
		#expect(cases == cases.sorted())
		let sitesByCase = cases.map { caseIndex in signature.holes.indices.filter { signature.caseIndexByHole[$0] == caseIndex }.map { signature.holes[$0].site } }
		#expect(sitesByCase.map(\.count) == [27, 27, 27])
		#expect(Set(sitesByCase.joined()) == Set(sites))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func scopeEnums_listTheCasesAnObservedRunLists_whenNoTestObservesTheRun() async throws {
		// A run no test observes, as a production run is, holds the place graph the seam's facts assemble, so its place case
		// lists the case an observed run's does.
		let output = try await layeredSeamOutput()
		let observed = try #require(output.modules["Feature"]?.generateOutput?.seamSignaturesWrittenToModuleInfo?.first?.signature)
		let unobserved = try #require(output.modules["Feature"]?.unobservedGenerateOutput?.seamSignaturesWrittenToModuleInfo?.first?.signature)
		let (cases, sites) = try #require(Self.gadgetPlace(of: unobserved))
		#expect(cases.count == 3)
		#expect(cases == Self.gadgetPlace(of: observed)?.cases)
		#expect(sites.count == 81)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func guardTypeName_isEqual_whenCaseOfPlaceHoldsOneSiteOrEightyOne() async throws {
		let output = try await layeredSeamOutput()
		let signature = try #require(output.modules["Feature"]?.generateOutput?.seamSignaturesWrittenToModuleInfo?.first?.signature)
		let (cases, sites) = try #require(Self.gadgetPlace(of: signature))
		// The same seam with its case listing one site, and with it listing no case: a caller depends on a case's payload,
		// never on how many places it has, so neither moves the guard.
		var oneSite = signature
		oneSite.scopeEnums = Self.replacingGadgetPlace(in: signature.scopeEnums, with: .place(cases: cases, sites: [sites[0]]))
		var noCase = signature
		noCase.scopeEnums = Self.replacingGadgetPlace(in: signature.scopeEnums, with: .place(cases: [], sites: sites))
		#expect(oneSite.guardTypeName == signature.guardTypeName)
		#expect(noCase.guardTypeName == signature.guardTypeName)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Host`, a seam, builds three `Row`s, each three `Card`s, each three `Tile`s, each three `Panel`s, each of which builds
	/// a `gadget` nothing in the module fulfills.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func layeredSeamOutput() async throws -> MultiModuleTestOutput {
		func layer(named name: String, building built: String, labeled label: String) -> String {
			seamFixtureType(named: name, isSeam: name == "Host", declarations: (1...3).map { "@Instantiated let \(label)\($0): \(built)" })
		}
		return try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					"public protocol Gadget {}",
					layer(named: "Host", building: "Row", labeled: "row"),
					layer(named: "Row", building: "Card", labeled: "card"),
					layer(named: "Card", building: "Tile", labeled: "tile"),
					layer(named: "Tile", building: "Panel", labeled: "panel"),
					seamFixtureType(named: "Panel", declarations: ["@Instantiated let gadget: any Gadget"]),
				]),
			],
			integration: .moduleInfo,
			compileVerification: .skipped,
			filesToDelete: &filesToDelete,
		)
	}

	/// The cases and sites of the case of `Panel`'s `gadget` in `signature`'s enums.
	private static func gadgetPlace(of signature: SeamSignature) -> (cases: [Int], sites: [SeamSignature.Hole.Site])? {
		for scopeEnum in signature.scopeEnums where scopeEnum.typeName == "Panel_Scope" {
			for enumCase in scopeEnum.cases where enumCase.name == "gadget" {
				if case let .place(cases, sites) = enumCase.kind {
					return (cases, sites)
				}
			}
		}
		return nil
	}

	/// `scopeEnums` with the kind of the case of `Panel`'s `gadget` replaced by `kind`.
	private static func replacingGadgetPlace(in scopeEnums: [SeamSignature.ScopeEnum], with kind: SeamSignature.ScopeEnum.Case.Kind) -> [SeamSignature.ScopeEnum] {
		var scopeEnums = scopeEnums
		for enumIndex in scopeEnums.indices where scopeEnums[enumIndex].typeName == "Panel_Scope" {
			for caseIndex in scopeEnums[enumIndex].cases.indices where scopeEnums[enumIndex].cases[caseIndex].name == "gadget" {
				scopeEnums[enumIndex].cases[caseIndex].kind = kind
			}
		}
		return scopeEnums
	}
}
