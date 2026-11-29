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

import SafeDICore

extension SeamPlaceLevels {
	/// Deleted when places come from facts: each route a seam's enums nested by type computed whose steps differ from its
	/// edges' steps (`SeamRouteStepObservation`), each bound at the step's own path length. Holds while the seam's tree reads a
	/// route per place, and lets that tree read the steps by edge instead.
	var routeStepMismatches: [String] {
		routeSteps.compactMap { observation in
			ConstructionMemoChecks.difference(between: observation.computed, and: observation.rebuilt).map { difference in
				"The route of \(observation.seamType.asSource) to \(observation.sitePath.map(\.label).joined(separator: ".")) differs from its edges’ steps:\n\(difference)"
			}
		}
	}
}

extension SeamPlaceLevels {
	/// Each own place of a case whose names from its case (`SeamSignature.Places.CaseNames`) differ from the names its own
	/// site gives it: every name a builder settles, and where the scope enums carry the place but for its route. Holds while
	/// a place of no case is named from its site, and lets every place of a case take its case's names.
	var caseNameMismatches: [String] {
		caseNamesComparisons.compactMap { comparison in
			let byCase = Self.caseNameParts(of: comparison.namedByCase)
			let bySite = Self.caseNameParts(of: comparison.namedBySite)
			guard byCase != bySite else { return nil }
			return "The place \(comparison.sitePath.map(\.label).joined(separator: ".")) of \(seamType.asSource) is named \(byCase) by its case and \(bySite) by its site"
		}
	}

	private static func caseNameParts(of hole: SeamSignature.Hole) -> String {
		let narrowerTierLabels = hole.narrowerTierBuilderLabels.sorted { $0.key < $1.key }.map { "\($0.key):\($0.value)" }
		let enumPlace = hole.enumPlace.map { enumPlace in
			"\(enumPlace.rootEnumTypeName ?? "-").\(enumPlace.enumTypeName).\(enumPlace.caseName) values \(enumPlace.valuesTypeName ?? "-") member \(enumPlace.memberValuesTypeName ?? "-") sendable \(enumPlace.isBuiltBySendableBuilder) fields \(enumPlace.values)"
		} ?? "none"
		return "[label \(hole.builderLabel) narrower \(narrowerTierLabels) internal \(hole.internalName) isSendable \(hole.isSendable) wrapper \(hole.wrapperFunctionName ?? "-") scope type \(hole.scopeTypeName) enum place \(enumPlace)]"
	}
}

extension SeamPlaceLevels {
	/// Each own place case of the scope enums whose cases hold other sites than it lists (`ScopeEnum.Case.Kind.place`).
	/// Holds while a place case lists its sites beside its cases, and lets a reader of the sites read the cases. Dropping
	/// a place case's last case where `scopeEnumsByType` writes it fails `SafeDIToolSeamPlaceCasesTests` here.
	var placeCaseSiteMismatches: [String] {
		placeCaseSiteComparisons.compactMap { comparison in
			guard comparison.sitesOfCases != Set(comparison.listedSites) else { return nil }
			func spelled(_ sites: some Sequence<SeamSignature.Hole.Site>) -> String {
				sites.map { $0.path.map(\.label).joined(separator: ".") }.sorted().joined(separator: ", ")
			}
			return "The place case \(comparison.enumTypeName).\(comparison.caseName) of \(seamType.asSource) lists the sites [\(spelled(comparison.listedSites))] and its cases \(comparison.cases) hold [\(spelled(comparison.sitesOfCases))]"
		}
	}
}

extension SeamPlaceLevels {
	/// Each builder whose access or type found from the cases of its places differs from the one found from its sites, and
	/// each place whose case's builder differs from the first builder whose walk of the enums meets its site. Holds while a
	/// builder can be found from its sites, and lets every builder and place read the cases.
	var builderFromCasesMismatches: [String] {
		guard let comparison = buildersFromCasesComparison else { return [] }
		var mismatches = [String]()
		for builder in comparison.builders {
			let byCase = Self.spelled(builder.byCase)
			let bySite = Self.spelled(builder.bySite)
			if byCase != bySite {
				mismatches.append("The builder \(builder.label) of \(seamType.asSource) is \(byCase) by its cases and \(bySite) by its sites")
			}
		}
		for place in comparison.places where place.builderLabelByCase != place.builderLabelBySite {
			mismatches.append("The place \(place.sitePath.map(\.label).joined(separator: ".")) of \(seamType.asSource) takes \(place.builderLabelByCase) by its case and \(place.builderLabelBySite) by its site")
		}
		return mismatches
	}

	private static func spelled(_ answer: SeamBuildersFromCasesComparison.Answer) -> String {
		"[access \(answer.tierAccess) cause \(answer.accessCause.map { "\($0)" } ?? "-") narrowed by \(answer.narrowingInnerSeam?.asSource ?? "-") type \(answer.readableParameterType.asSource)]"
	}
}
