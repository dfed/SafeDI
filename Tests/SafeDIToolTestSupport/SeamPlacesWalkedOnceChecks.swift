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

/// Deleted when places come from facts: the place graph one walk of a seam's tree builds
/// (`DependencyTreeGenerator.placesWalkingTreeOnce`) must equal the graph the per-site walk builds, level for level and case
/// for case, numbered alike, and the walk must visit the per-site walk's sites with the same cases and routes.
/// `SeamPlacesOracle.mismatches(of:)` reports what this finds beside its own.
public enum SeamPlacesWalkedOnceChecks {
	public static func mismatches(of observation: SeamSignature.Places.Observation) -> [String] {
		siteWalkMismatches(of: observation) + walkedOnceMismatches(of: observation)
	}

	/// The walk of the seam's tree from facts (`SeamSiteWalk`) must reach the tree's own sites, path for path, in the
	/// tree's order.
	private static func siteWalkMismatches(of observation: SeamSignature.Places.Observation) -> [String] {
		guard let siteWalk = observation.siteWalk else { return [] }
		let tree = siteWalk.treeSitePaths.map(spelled)
		let facts = siteWalk.factsSitePaths.map(spelled)
		guard tree != facts else {
			// Each own site's hole contents read off the graph from facts along its route are the per-site walk's hole's.
			var holeByPath = [String: SeamSignature.Hole]()
			for hole in siteWalk.treeOwnHoles where holeByPath[spelled(hole.sitePath)] == nil {
				holeByPath[spelled(hole.sitePath)] = hole
			}
			var differing = [String]()
			for (path, (route, (contents, cycleParameterLabelsAtPosition))) in zip(facts, zip(siteWalk.factsRoutes, zip(siteWalk.factsHoleContents, siteWalk.factsCycleParameterLabelsAtPosition))) {
				guard let hole = holeByPath[path] else { continue }
				guard let route, let contents else {
					differing.append("\(path): unassembled")
					continue
				}
				if json(contents.typesToOwner) != json(hole.typesToOwner) {
					differing.append("\(path): types to owner")
				}
				if json(contents.declaredPathToOwner) != json(Array(hole.declaredSitePath.dropLast())) {
					differing.append("\(path): declared path")
				}
				if contents.stack.map({ "\($0.property.asSource)@\($0.concreteType.asSource)" }) != zip(hole.fillPropertyStack, hole.fillConcreteTypeStack).map({ "\($0.asSource)@\($1.asSource)" }) {
					differing.append("\(path): stack")
				}
				if contents.fields.map({ json($0) }) != hole.fields.map({ json($0) }) {
					let factsFields = contents.fields.map { json($0) }
					let treeFields = hole.fields.map { json($0) }
					let first = factsFields.indices.first { $0 >= treeFields.count || factsFields[$0] != treeFields[$0] } ?? factsFields.count
					func describe(_ route: SeamSignature.Places.Route, in places: SeamSignature.Places) -> String {
						route.levels.map { level in
							let key = places.levels[level].key
							let declared = places.declarationsBeforeAnyNextProperty(ofLevel: level).map { "\($0.field.property.label)@\($0.field.declaringType.asSource)" }
							return "\(key.builtType?.asSource ?? "fill").\(key.nextProperty?.label ?? "-")\(declared)"
						}.joined(separator: " / ")
					}
					let treeRoute = observation.siteHoles.firstIndex { $0.innerSeamType == nil && spelled($0.sitePath) == path }.map { observation.routeBySite[$0] }
					differing.append("\(path): facts route \(describe(route, in: siteWalk.factsPlaces)), cycle parameters taken \(cycleParameterLabelsAtPosition.map { "\($0)" } ?? "as listed"); tree route \(treeRoute.map { describe($0, in: observation.places) } ?? "none")")
					differing.append("\(path): fields \(contents.fields.map(\.property.label)), per site \(hole.fields.map(\.property.label)); first differing facts \(factsFields.dropFirst(first).first ?? "none"), tree \(treeFields.dropFirst(first).first ?? "none")")
				}
				// The site's own uncarried declarations come first in the hole, but for a declaration bound from the caller's
				// argument, which a path to a call that presents the place can bind otherwise; the calls' additions follow.
				let ownFacts = contents.uncarriedDeclarations
				let treeUncarried = hole.uncarriedDeclarations
				let ownDiffer = ownFacts.count > treeUncarried.count || zip(ownFacts, treeUncarried).contains { facts, tree in
					!facts.isBoundFromCallersArgument && !uncarriedAgree(facts, tree)
				}
				if ownDiffer {
					let firstDiffering = zip(ownFacts, treeUncarried).first { facts, tree in !facts.isBoundFromCallersArgument && !uncarriedAgree(facts, tree) }
					differing.append("\(path): uncarried \(ownFacts.map(\.property.label)), per site \(treeUncarried.map(\.property.label)); first differing facts \(firstDiffering.map { uncarriedJSON($0.0) } ?? "none"), tree \(firstDiffering.map { uncarriedJSON($0.1) } ?? "none")")
				}
				// What the hole holds after its own: the copies inside the fills on its route leave uncarried. The calls that
				// present the site add theirs before those (not from facts yet), so only a hole without them is compared.
				let treeAdded = Array(treeUncarried.dropFirst(ownFacts.count))
				let factsAdded = contents.calledCopyDeclarations
				if treeAdded.count != factsAdded.count || zip(treeAdded, factsAdded).contains(where: { !uncarriedAgree($0, $1) }) {
					differing.append("\(path): called copies \(contents.calledCopyDeclarations.map(\.property.label)), per site \(treeUncarried.dropFirst(ownFacts.count).map(\.property.label))")
				}
				if contents.declarationsHiddenByFields.map({ json($0) }) != hole.declarationsHiddenByFields.map({ json($0) }) {
					differing.append("\(path): hidden by fields")
				}
				if contents.cycleReentryDeclarations.map({ json($0) }) != hole.cycleReentryDeclarations.map({ json($0) }) {
					func spelled(_ reentries: [SeamSignature.Hole.CycleReentryDeclaration]) -> [String] {
						reentries.map { "\($0.declaringType.asSource).\($0.property.label) closing on \($0.closedOnProperty.label)" }
					}
					differing.append("\(path): cycle re-entries \(spelled(contents.cycleReentryDeclarations)), per site \(spelled(hole.cycleReentryDeclarations))")
				}
			}
			reportFactsOracle(of: observation, siteWalk: siteWalk, holeByPath: holeByPath)
			guard !differing.isEmpty else { return [] }
			return ["The facts walk of `\(observation.seamType.asSource)` answers \(differing.count) route questions otherwise: " + differing.prefix(4).joined(separator: "; ")]
		}
		let firstDifference = tree.indices.first { $0 >= facts.count || tree[$0] != facts[$0] } ?? tree.count
		return ["The facts walk of `\(observation.seamType.asSource)` reaches \(facts.count) sites, the tree \(tree.count); first difference at \(firstDifference): tree \(tree.dropFirst(firstDifference).first ?? "none"), facts \(facts.dropFirst(firstDifference).first ?? "none")"]
	}

	/// Prints what the places oracle finds when the seam's own sites are placed by the facts walk in the graph from facts:
	/// each site's hole contents read along its facts route, against the hole the tree's walk built. A count, not a
	/// failure, until the hole contents come from facts (`SEAM_SITE_WALK_ORACLE` names the file the lines go to).
	private static func reportFactsOracle(of observation: SeamSignature.Places.Observation, siteWalk: SeamSignature.Places.Observation.SiteWalk, holeByPath: [String: SeamSignature.Hole]) {
		guard let file = ProcessInfo.processInfo.environment["SEAM_SITE_WALK_ORACLE"] else { return }
		var holes = [SeamSignature.Hole]()
		var caseIndices = [Int]()
		var routes = [SeamSignature.Places.Route]()
		var unplaced = 0
		for (path, (route, caseIndex)) in zip(siteWalk.factsSitePaths.map(spelled), zip(siteWalk.factsRoutes, siteWalk.factsCaseIndices)) {
			guard let hole = holeByPath[path], let route, let caseIndex else {
				unplaced += 1
				continue
			}
			holes.append(hole)
			caseIndices.append(caseIndex)
			routes.append(route)
		}
		let factsObservation = SeamSignature.Places.Observation(seamType: observation.seamType, places: siteWalk.factsPlaces, siteHoles: holes, caseIndexBySite: caseIndices, routeBySite: routes, calledPlaces: observation.calledPlaces)
		let report = SeamPlacesOracle.report(of: factsObservation)
		let line = "\(observation.seamType.asSource)\tsites \(holes.count)\tunplaced \(unplaced)\tmismatches \(report.mismatchCount)\t\(report.mismatches.prefix(3).joined(separator: " | "))\n"
		if let handle = FileHandle(forWritingAtPath: file) {
			handle.seekToEndOfFile()
			handle.write(Data(line.utf8))
			handle.closeFile()
		} else {
			FileManager.default.createFile(atPath: file, contents: Data(line.utf8))
		}
	}

	private static func walkedOnceMismatches(of observation: SeamSignature.Places.Observation) -> [String] {
		guard let walked = observation.walkedOnce else { return [] }
		var found = [String]()
		func record(_ mismatch: String) {
			if found.count < 8 {
				found.append(mismatch)
			}
		}
		// The sites: every site of the seam's own tree, each once, with the per-site walk's case and route.
		let ownSiteIndices = observation.siteHoles.indices.filter { observation.siteHoles[$0].innerSeamType == nil }
		let ownPaths = ownSiteIndices.map { spelled(observation.siteHoles[$0].sitePath) }
		let walkedPaths = walked.sitePaths.map(spelled)
		if ownPaths.sorted() != walkedPaths.sorted() {
			record("sites: the per-site walk has \(ownPaths.count), the one walk \(walkedPaths.count); first only per-site \(Set(ownPaths).subtracting(walkedPaths).sorted().first ?? "none"), first only walked \(Set(walkedPaths).subtracting(ownPaths).sorted().first ?? "none")")
		}
		for index in observation.caseIndexBySite.indices {
			let path = spelled(observation.siteHoles[index].sitePath)
			if observation.caseIndexBySite[index] != walked.caseIndexBySite[index] {
				record("site \(path): case \(observation.caseIndexBySite[index]) per site, \(walked.caseIndexBySite[index]) walked once")
			}
			if observation.routeBySite[index] != walked.routeBySite[index] {
				record("site \(path): route \(observation.routeBySite[index].levels) per site, \(walked.routeBySite[index].levels) walked once")
			}
		}
		// The graph, record for record.
		let perSite = observation.places
		if perSite.levels.count != walked.places.levels.count {
			record("levels: \(perSite.levels.count) per site, \(walked.places.levels.count) walked once")
		}
		for (index, (level, walkedLevel)) in zip(perSite.levels, walked.places.levels).enumerated() where json(level) != json(walkedLevel) {
			record("level \(index): per site \(json(level)), walked once \(json(walkedLevel))")
		}
		if perSite.cases.count != walked.places.cases.count {
			record("cases: \(perSite.cases.count) per site, \(walked.places.cases.count) walked once")
		}
		for (index, (placeCase, walkedCase)) in zip(perSite.cases, walked.places.cases).enumerated() where json(placeCase) != json(walkedCase) {
			record("case \(index): per site \(json(placeCase)), walked once \(json(walkedCase))")
		}
		guard !found.isEmpty else { return [] }
		return ["The place graph one walk of `\(observation.seamType.asSource)` builds differs from the per-site walk's: " + found.joined(separator: "; ")]
	}

	/// An uncarried declaration's record, the labels held above the seam sorted.
	/// Whether two uncarried declarations agree: their records but for the sites of the places their trees hold, as
	/// `uncarriedJSON` spells them, and those sites compared apart (`withoutPlacesInTree`).
	private static func uncarriedAgree(_ first: SeamSignature.Hole.UncarriedDeclaration, _ second: SeamSignature.Hole.UncarriedDeclaration) -> Bool {
		first.placesInTree == second.placesInTree && uncarriedJSON(first.withoutPlacesInTree) == uncarriedJSON(second.withoutPlacesInTree)
	}

	private static func uncarriedJSON(_ value: SeamSignature.Hole.UncarriedDeclaration) -> String {
		let encoder = JSONEncoder()
		encoder.outputFormatting = .sortedKeys
		guard let data = try? encoder.encode(value), var object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return "unencodable" }
		if let labels = object["labelsHeldAboveSeam"] as? [String] {
			object["labelsHeldAboveSeam"] = labels.sorted()
		}
		return (try? JSONSerialization.data(withJSONObject: object, options: .sortedKeys)).map { String(decoding: $0, as: UTF8.self) } ?? "unencodable"
	}

	private static func spelled(_ path: [Property]) -> String {
		path.map(\.label).joined(separator: ".")
	}

	private static func json(_ value: some Encodable) -> String {
		let encoder = JSONEncoder()
		encoder.outputFormatting = .sortedKeys
		return (try? encoder.encode(value)).flatMap { String(data: $0, encoding: .utf8) } ?? "unencodable"
	}
}
