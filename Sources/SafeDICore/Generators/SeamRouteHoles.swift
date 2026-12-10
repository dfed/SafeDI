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

// A seam's signature as a module info file stores it holds one hole per case of its place graph, and the tables of what
// each route to a case adds beyond its levels (`SeamSignature.RouteTables`); the reader rebuilds the hole of every route.
// The tables are recorded from the holes of every route the seam's own generation computes.

extension SeamSignature {
	/// The signature as a module info file stores it: one hole per case, the first the seam's tree reaches, holding none of
	/// what the reader rebuilds of each route, each enum place case's sites cut to those holes' sites. A hole of no case,
	/// which a call passes up, stays whole.
	public var storedWithOneHolePerCase: SeamSignature {
		guard caseIndexByHole.count == holes.count, caseIndexByHole.contains(where: { $0 >= 0 }) else { return self }
		var seenCases = Set<Int>()
		var storedHoles = [Hole]()
		var storedCaseIndices = [Int]()
		var rebuiltSites = Set<Hole.Site>()
		for (hole, caseIndex) in zip(holes, caseIndexByHole) where caseIndex >= 0 && !seenCases.insert(caseIndex).inserted {
			rebuiltSites.insert(hole.site)
		}
		seenCases = []
		for (hole, caseIndex) in zip(holes, caseIndexByHole) where caseIndex < 0 || seenCases.insert(caseIndex).inserted {
			storedHoles.append(caseIndex < 0 ? hole : hole.alongRoute(
				sitePath: hole.sitePath,
				declaredSitePath: hole.declaredSitePath,
				fillPropertyStack: hole.fillPropertyStack,
				fillConcreteTypeStack: hole.fillConcreteTypeStack,
				typesToOwner: hole.typesToOwner,
				fields: [],
				uncarriedDeclarations: [],
				declarationsHiddenByFields: [],
				enumPlace: hole.enumPlace,
				cycleReentryDeclarations: [],
			))
			storedCaseIndices.append(caseIndex)
		}
		return SeamSignature(
			seamType: seamType,
			parameters: parameters,
			tiers: tiers,
			noTierParameters: noTierParameters,
			holes: storedHoles,
			builders: builders,
			scopeEnums: Self.scopeEnums(scopeEnums, removingSites: rebuiltSites),
			typesDeclaredEscaping: typesDeclaredEscaping,
			places: places,
			caseIndexByHole: storedCaseIndices,
			routeTables: routeTables,
		)
	}

	/// The signature a module info file stores (`storedWithOneHolePerCase`) with the hole of every route to each case in
	/// place of the case's one hole, and each enum place case's sites those of every route.
	public var expandedToEveryRoute: SeamSignature {
		guard caseIndexByHole.count == holes.count, caseIndexByHole.contains(where: { $0 >= 0 }) else { return self }
		let expandedByHole = routeHolesByCaseHole()
		var routeSitesBySite = [Hole.Site: [(site: Hole.Site, key: [Int])]]()
		for (hole, (caseIndex, expanded)) in zip(holes, zip(caseIndexByHole, expandedByHole)) where caseIndex >= 0 {
			routeSitesBySite[hole.site] = expanded.compactMap { route in route.key.map { (route.hole.site, $0) } }
		}
		let expandedScopeEnums = Self.scopeEnums(scopeEnums, expandingSitesBy: routeSitesBySite)
		// The holes in the order the builders reach their sites, as the seam's own generation orders them: each enum place
		// case's stored sites, the routes of those of a case in the order the seam's tree reaches them where the first stood,
		// as `scopeEnums(_:expandingSitesBy:)` expands the case, read without hashing a route's site.
		let storedIndexBySite = Dictionary(holes.indices.map { (holes[$0].site, $0) }, uniquingKeysWith: { first, _ in first })
		var taken = Set<Int>()
		var ordered = [(hole: Hole, caseIndex: Int)]()
		for sites in ScopeEnum.placeCaseSitesInBuilderOrder(builders: builders, enumsByKey: Dictionary(scopeEnums.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })) {
			var placed = [(hole: Hole, caseIndex: Int)]()
			var routes = [(hole: Hole, caseIndex: Int, key: [Int], offset: Int)]()
			var routesStart: Int?
			for site in sites {
				guard let index = storedIndexBySite[site], taken.insert(index).inserted else { continue }
				let caseIndex = caseIndexByHole[index]
				if caseIndex >= 0 {
					routesStart = routesStart ?? placed.count
					for route in expandedByHole[index] {
						routes.append((route.hole, caseIndex, route.key ?? [], routes.count))
					}
				} else {
					placed.append((holes[index], caseIndex))
				}
			}
			routes.sort { $0.key == $1.key ? $0.offset < $1.offset : $0.key.lexicographicallyPrecedes($1.key) }
			placed.insert(contentsOf: routes.map { ($0.hole, $0.caseIndex) }, at: routesStart ?? placed.count)
			ordered += placed
		}
		// A hole no builder reaches, which the seam's own generation lists no hole of, last.
		for index in holes.indices where !taken.contains(index) {
			ordered += expandedByHole[index].map { ($0.hole, caseIndexByHole[index]) }
		}
		let expandedHoles = ordered.map(\.hole)
		let expandedCaseIndices = ordered.map(\.caseIndex)
		return SeamSignature(
			seamType: seamType,
			parameters: parameters,
			tiers: tiers,
			noTierParameters: noTierParameters,
			holes: expandedHoles,
			builders: builders,
			scopeEnums: expandedScopeEnums,
			typesDeclaredEscaping: typesDeclaredEscaping,
			places: places,
			caseIndexByHole: expandedCaseIndices,
			routeTables: routeTables,
		)
	}

	/// The enums without `removed` among each place case's sites.
	static func scopeEnums(_ scopeEnums: [ScopeEnum], removingSites removed: Set<Hole.Site>) -> [ScopeEnum] {
		scopeEnums.map { scopeEnum in
			var cut = scopeEnum
			for index in cut.cases.indices {
				if case let .place(sites) = cut.cases[index].kind {
					cut.cases[index].kind = .place(sites: sites.filter { !removed.contains($0) })
				}
			}
			return cut
		}
	}

	/// The enums with each place case's sites expanded to the sites of every route of each site's case, in the order the
	/// seam's tree reaches them, where the first of them stood.
	static func scopeEnums(_ scopeEnums: [ScopeEnum], expandingSitesBy routeSitesBySite: [Hole.Site: [(site: Hole.Site, key: [Int])]]) -> [ScopeEnum] {
		scopeEnums.map { scopeEnum in
			var expanded = scopeEnum
			for index in expanded.cases.indices {
				if case let .place(sites) = expanded.cases[index].kind {
					var routeSites = [(site: Hole.Site, key: [Int], offset: Int)]()
					var expandedSites = [Hole.Site]()
					var routesStart: Int?
					for site in sites {
						if let routes = routeSitesBySite[site] {
							routesStart = routesStart ?? expandedSites.count
							for route in routes {
								routeSites.append((route.site, route.key, routeSites.count))
							}
						} else {
							expandedSites.append(site)
						}
					}
					routeSites.sort { $0.key == $1.key ? $0.offset < $1.offset : $0.key.lexicographicallyPrecedes($1.key) }
					expandedSites.insert(contentsOf: routeSites.map(\.site), at: routesStart ?? expandedSites.count)
					expanded.cases[index].kind = .place(sites: expandedSites)
				}
			}
			return expanded
		}
	}

	/// For each of `holes`, in its order, the holes of every route to its case with the route's order key (the positions of
	/// the properties each level goes on through), or the hole alone, with no key, where it is of no case.
	func routeHolesByCaseHole() -> [[(hole: Hole, key: [Int]?)]] {
		let lookup = SeamRouteTablesLookup(tables: routeTables, places: places)
		let query = Places.Query(of: places)
		// Every route to each case hole's case, with its key and its site's path, found once.
		let routesByHole = zip(holes, caseIndexByHole).map { hole, caseIndex -> [(route: Places.Route, key: [Int], sitePath: [Property])] in
			guard caseIndex >= 0, places.cases.indices.contains(caseIndex) else { return [] }
			return lookup.routes(toCase: caseIndex).map { route, key in
				(route, key, route.levels.flatMap { places.levels[$0].pathSegment } + [hole.property])
			}
		}
		// The tree of every route, in the order of the positions of the properties each level goes on through.
		var trieRoutes = [(key: [Int], levels: [Int], site: Hole.Site, offset: Int)]()
		for (hole, routes) in zip(holes, routesByHole) {
			for route in routes {
				trieRoutes.append((route.route.levels.map { places.levels[$0].nextPosition ?? -1 }, route.route.levels, Hole.Site(seamType: hole.scopeSeamType, path: route.sitePath), trieRoutes.count))
			}
		}
		trieRoutes.sort { $0.key == $1.key ? $0.offset < $1.offset : $0.key.lexicographicallyPrecedes($1.key) }
		let trie = SeamRouteTrie(places: places, routes: trieRoutes.map { ($0.levels, $0.site) })
		// An answer's declaration is the same on every route to its case but for the places in the tree, so it is made once.
		struct AnswerAtCase: Hashable {
			let answer: Places.Answer
			let caseIndex: Int
		}
		var uncarriedByAnswer = [AnswerAtCase: (uncarried: Hole.UncarriedDeclaration, level: Int, levelClass: Int?)]()
		var expandedByHole = [[(hole: Hole, key: [Int]?)]]()
		for ((hole, caseIndex), routes) in zip(zip(holes, caseIndexByHole), routesByHole) {
			guard caseIndex >= 0, places.cases.indices.contains(caseIndex) else {
				expandedByHole.append([(hole, nil)])
				continue
			}
			let placeCase = places.cases[caseIndex]
			var expanded = [(hole: Hole, key: [Int]?)]()
			for (route, routeKey, sitePath) in routes {
				let answers = Places.RouteAnswers(route: route, siteOpensSendableFunction: placeCase.siteOpensSendableFunction, places: places, cycleParameterLabelsAtPosition: lookup.cycleParameterLabelsAtPosition(along: route.levels))
				let stack = query.stack(along: route)
				var triePath: SeamRouteTrie.Path?
				let uncarried = answers.uncarried.map { answer in
					let answerAtCase = AnswerAtCase(answer: answer, caseIndex: caseIndex)
					let made = uncarriedByAnswer[answerAtCase] ?? {
						let (declaration, graphDeclaration, level) = query.uncarriedDeclarationAndGraphDeclaration(of: answer, at: caseIndex)
						let levelClass = graphDeclaration.buildability == nil ? nil : trie.levelClass(builtType: places.levels[level].key.builtType, property: graphDeclaration.field.property)
						return (declaration, level, levelClass)
					}()
					uncarriedByAnswer[answerAtCase] = made
					guard let levelClass = made.levelClass, let position = route.levels.lastIndex(of: made.level) else { return made.uncarried }
					let path = triePath ?? trie.path(along: route.levels)
					triePath = path
					var withPlaces = made.uncarried
					withPlaces.placesInTree = trie.sites(beneath: path, prefixLength: position, levelClass: levelClass)
					return withPlaces
				}
				var enumPlace = hole.enumPlace
				if let namingPlace = hole.enumPlace, let steps = lookup.steps(along: route.levels, siteOpensSendableFunction: placeCase.siteOpensSendableFunction, builderLabel: hole.builderLabel) {
					enumPlace = Hole.EnumPlace(
						nestedByTypeIn: namingPlace.enumTypeName,
						rootEnumTypeName: namingPlace.rootEnumTypeName,
						caseName: namingPlace.caseName,
						valuesTypeName: namingPlace.valuesTypeName,
						memberValuesTypeName: namingPlace.memberValuesTypeName,
						isBuiltBySendableBuilder: namingPlace.isBuiltBySendableBuilder,
						route: steps,
						values: namingPlace.values,
					)
				}
				let levels = route.levels
				let cycleReentries = Hole.cycleReentries(
					from: lookup.cycleReentryCandidates(along: levels),
					siteLabel: hole.property.label,
					answers: answers,
					placeIsInFurtherSendableFunction: { frame in
						levels[(frame + 1)...].contains { places.levels[$0].opensSendableFunction != nil }
					},
				)
				expanded.append((hole.alongRoute(
					sitePath: sitePath,
					declaredSitePath: query.declaredPathToOwner(along: route) + hole.declaredSitePath.suffix(1),
					fillPropertyStack: stack.map(\.property),
					fillConcreteTypeStack: stack.map(\.concreteType),
					typesToOwner: query.typesToOwner(along: route),
					fields: answers.fields,
					uncarriedDeclarations: lookup.uncarriedBySitePath[sitePath] ?? uncarried,
					declarationsHiddenByFields: answers.hiddenByFields,
					enumPlace: enumPlace,
					cycleReentryDeclarations: cycleReentries,
				), routeKey))
			}
			expandedByHole.append(expanded)
		}
		return expandedByHole
	}
}

extension SeamSignature.Hole {
	/// The hole with the facts of another route to its case.
	func alongRoute(
		sitePath: [Property],
		declaredSitePath: [DeclaredProperty],
		fillPropertyStack: [Property],
		fillConcreteTypeStack: [TypeDescription],
		typesToOwner: [PathType],
		fields: [Field],
		uncarriedDeclarations: [UncarriedDeclaration],
		declarationsHiddenByFields: [DeclarationHiddenByField],
		enumPlace: EnumPlace?,
		cycleReentryDeclarations: [CycleReentryDeclaration],
	) -> Self {
		var hole = Self(
			storing: ownerType,
			declaringModuleNames: declaringModuleNames,
			property: property,
			instantiatedType: instantiatedType,
			declarationLocation: declarationLocation,
			erasedToConcreteExistential: erasedToConcreteExistential,
			sitePath: sitePath,
			declaredSitePath: declaredSitePath,
			fillPropertyStack: fillPropertyStack,
			fillConcreteTypeStack: fillConcreteTypeStack,
			builderLabel: builderLabel,
			narrowerTierBuilderLabels: narrowerTierBuilderLabels,
			internalName: internalName,
			scopeSeamType: scopeSeamType,
			scopeSeamModule: scopeSeamModule,
			typesToOwner: typesToOwner,
			scopeTypeName: scopeTypeName,
			enumPlace: enumPlace,
			wrapperFunctionName: wrapperFunctionName,
			fields: fields,
			tierAccess: tierAccess,
			accessCause: accessCause,
			uncarriedDeclarations: uncarriedDeclarations,
			cycleReentryDeclarations: cycleReentryDeclarations,
			reenteringCallDeclarations: reenteringCallDeclarations,
			reenteringPlaceFields: reenteringPlaceFields,
			declarationsHiddenByFields: declarationsHiddenByFields,
			innerSeamType: innerSeamType,
			passedUpRoute: passedUpRoute,
			isSendable: isSendable,
		)
		hole.declarationsHiddenByFields = declarationsHiddenByFields
		return hole
	}
}


/// EXPERIMENT: compares the holes a signature of one hole per case rebuilds with the holes of every route, field by field,
/// and appends what differs to the file `SAFEDI_EXP_ORACLE` names.
enum SeamRouteHolesOracle {
	static func describe(levels: [Int], in places: SeamSignature.Places) -> String {
		levels.map { level in
			let placed = places.levels[level]
			return "\(level)[\(placed.key.builtType?.asSource ?? "-")>\(placed.key.nextProperty?.label ?? "-")\(placed.opensSendableFunction != nil ? " S" : "")\(placed.closesOn != nil ? " C" : "") p\(placed.parents)]"
		}.joined(separator: " ")
	}

	static func compare(computed: [SeamSignature.Hole], rebuilt: [SeamSignature.Hole], seamType: TypeDescription, stepTableMismatches: [String], routeLevelsBySite: [SeamSignature.Hole.Site: [Int]] = [:], places: SeamSignature.Places? = nil) {
		guard let path = ProcessInfo.processInfo.environment["SAFEDI_EXP_ORACLE"] else { return }
		var lines = [String]()
		if stepTableMismatches.count > 0 {
			lines.append("STEPTABLE \(seamType.asSource) \(stepTableMismatches.count)")
			if let detailsPath = ProcessInfo.processInfo.environment["SAFEDI_EXP_DETAILS"] {
				appendLine("== STEPTABLE \(seamType.asSource)\n" + stepTableMismatches.prefix(4).joined(separator: "\n") + "\n", to: detailsPath)
			}
		}
		if computed.count != rebuilt.count {
			lines.append("COUNT \(seamType.asSource) computed \(computed.count) rebuilt \(rebuilt.count)")
			if let detailsPath = ProcessInfo.processInfo.environment["SAFEDI_EXP_DETAILS"] {
				func describe(_ hole: SeamSignature.Hole) -> String {
					"\(hole.sitePath.map(\.label).joined(separator: ".")) [\(hole.builderLabel)\(hole.innerSeamType.map { " inner \($0.asSource)" } ?? "")]"
				}
				let routes = places.map { places in computed.map { hole in routeLevelsBySite[hole.site].map { Self.describe(levels: $0, in: places) } ?? "-" }.joined(separator: "\n  ") } ?? ""
				appendLine("== COUNT \(seamType.asSource)\nCOMPUTED \(computed.map(describe))\nREBUILT  \(rebuilt.map(describe))\nROUTES\n  \(routes)\n", to: detailsPath)
			}
		}
		let encoder = JSONEncoder()
		encoder.outputFormatting = .sortedKeys
		var differingFields = [String: Int]()
		var orderDiffers = 0
		let rebuiltBySite = Dictionary(rebuilt.map { ($0.site, $0) }, uniquingKeysWith: { first, _ in first })
		for (index, hole) in computed.enumerated() {
			if index < rebuilt.count, rebuilt[index].site != hole.site {
				orderDiffers += 1
			}
			guard let other = rebuiltBySite[hole.site] else {
				differingFields["<missing site>", default: 0] += 1
				continue
			}
			guard let first = try? encoder.encode(hole), let second = try? encoder.encode(other), first != second,
			      let firstObject = try? JSONSerialization.jsonObject(with: first) as? [String: Any],
			      let secondObject = try? JSONSerialization.jsonObject(with: second) as? [String: Any]
			else { continue }
			for key in Set(firstObject.keys).union(secondObject.keys) {
				let firstValue = firstObject[key].flatMap { try? JSONSerialization.data(withJSONObject: [$0], options: .sortedKeys) }
				let secondValue = secondObject[key].flatMap { try? JSONSerialization.data(withJSONObject: [$0], options: .sortedKeys) }
				if firstValue != secondValue {
					differingFields[key, default: 0] += 1
					if let firstList = firstObject[key] as? [Any], let secondList = secondObject[key] as? [Any] {
						if firstList.count != secondList.count {
							differingFields["\(key).count", default: 0] += 1
						} else {
							for (firstElement, secondElement) in zip(firstList, secondList) {
								guard let firstDictionary = firstElement as? [String: Any], let secondDictionary = secondElement as? [String: Any] else { continue }
								for subkey in Set(firstDictionary.keys).union(secondDictionary.keys) {
									let a = firstDictionary[subkey].flatMap { try? JSONSerialization.data(withJSONObject: [$0], options: .sortedKeys) }
									let b = secondDictionary[subkey].flatMap { try? JSONSerialization.data(withJSONObject: [$0], options: .sortedKeys) }
									if a != b {
										differingFields["\(key).\(subkey)", default: 0] += 1
									}
								}
							}
						}
					}
					if let detailsPath = ProcessInfo.processInfo.environment["SAFEDI_EXP_DETAILS"], ((try? FileManager.default.attributesOfItem(atPath: detailsPath)[.size] as? Int) ?? 0) < 20_000_000, let firstValue, let secondValue {
						func summary(_ list: Any?) -> String {
							guard let list = list as? [Any] else { return "-" }
							return list.map { element in
								guard let dictionary = element as? [String: Any] else { return "?" }
								let label = ((dictionary["property"] as? [String: Any])?["label"] as? String) ?? "?"
								let reason = (dictionary["reason"] as? [String: Any])?.keys.sorted().joined() ?? ""
								let places = (dictionary["placesInTree"] as? [Any])?.count ?? 0
								return "\(label)/\(reason)/p\(places)"
							}.joined(separator: ", ")
						}
						let compact = key == "uncarriedDeclarations" || key == "cycleReentryDeclarations" ? "\nC-SUMMARY \(summary(firstObject[key]))\nR-SUMMARY \(summary(secondObject[key]))" : ""
						let text = "== \(seamType.asSource) \(hole.sitePath.map(\.label).joined(separator: ".")) \(key)\(compact)\nCOMPUTED \(String(decoding: firstValue.prefix(1500), as: UTF8.self))\nREBUILT  \(String(decoding: secondValue.prefix(1500), as: UTF8.self))\n"
						appendLine(text, to: detailsPath)
					}
				}
			}
		}
		if orderDiffers > 0 {
			lines.append("ORDER \(seamType.asSource) \(orderDiffers)")
			if let detailsPath = ProcessInfo.processInfo.environment["SAFEDI_EXP_DETAILS"] {
				func listed(_ holes: [SeamSignature.Hole]) -> String {
					holes.map { "\($0.builderLabel):\($0.sitePath.map(\.label).joined(separator: "."))" }.joined(separator: " ")
				}
				appendLine("== ORDER \(seamType.asSource)\nC \(listed(computed))\nR \(listed(rebuilt))\n", to: detailsPath)
			}
		}
		for (field, count) in differingFields.sorted(by: { $0.key < $1.key }) {
			lines.append("FIELD \(seamType.asSource) \(field) \(count)")
		}
		lines.append("SEAM \(seamType.asSource) holes \(computed.count)")
		appendLine(lines.joined(separator: "\n") + "\n", to: path)
	}

	private static func appendLine(_ text: String, to path: String) {
		let descriptor = open(path, O_WRONLY | O_APPEND | O_CREAT, 0o644)
		guard descriptor >= 0 else { return }
		let data = Array(text.utf8)
		_ = data.withUnsafeBytes { write(descriptor, $0.baseAddress, $0.count) }
		close(descriptor)
	}
}

/// The step levels of a route and the keys of its cycle members, as both the recorder and the lookup of route tables read
/// them.
enum SeamRouteKeys {
	struct StepKey: Hashable {
		let level: Int
		/// The level above a call's level, whose enum the call's case is of; `-1` for another level.
		let parentLevel: Int
		let builderLabel: String
		let opensSendableFunctionBeneath: Bool
		let fillBuildsInSendableFunction: Bool
	}

	struct CycleKey: Hashable {
		let level: Int
		let membersAbove: [Int]
	}

	struct ReentryKey: Hashable {
		let parentLevel: Int
		let level: Int
		let membersAbove: [Int]
	}

	/// The levels of a route that add a step to an enum place's route: all but the owner's, a fill's entry level, and the
	/// level that builds a call of a seam whose fill the route enters, whose step is the call's own level's.
	static func stepLevelPositions(of levels: [Int], in places: SeamSignature.Places) -> [Int] {
		levels.indices.dropLast().filter { position in
			let key = places.levels[levels[position]].key
			guard key.builtType != nil else { return false }
			let nextKey = places.levels[levels[position + 1]].key
			return !(nextKey.builtType != nil && nextKey.nextProperty == nil)
		}
	}

	/// Each step level of `levels` with its key and the length of the route's path through it.
	static func stepKeys(of levels: [Int], siteOpensSendableFunction: Bool, in places: SeamSignature.Places, builderLabel: String) -> [(key: StepKey, pathLength: Int)] {
		var pathLengths = [Int]()
		var pathLength = 0
		for level in levels {
			pathLength += places.levels[level].pathSegment.count
			pathLengths.append(pathLength)
		}
		return stepLevelPositions(of: levels, in: places).map { position in
			let opensBeneath = siteOpensSendableFunction || levels[(position + 1)...].contains { places.levels[$0].opensSendableFunction != nil }
			let fillOpens = position + 2 < levels.count && places.levels[levels[position + 1]].key.builtType == nil && places.levels[levels[position + 2]].opensSendableFunction != nil
			let isCallLevel = places.levels[levels[position]].key.nextProperty == nil && position > 0
			return (StepKey(level: levels[position], parentLevel: isCallLevel ? levels[position - 1] : -1, builderLabel: builderLabel, opensSendableFunctionBeneath: opensBeneath, fillBuildsInSendableFunction: fillOpens), pathLengths[position])
		}
	}

	/// For each position of `levels`, the declarations of every cycle group the route builds above it, in route order.
	static func allMembersAbove(along levels: [Int], memberByLevel: [Int: (group: Int, declaration: Int)]) -> [[Int]] {
		var above = [Int]()
		return levels.map { level in
			defer {
				if let member = memberByLevel[level] {
					above.append(member.declaration)
				}
			}
			return above
		}
	}

	/// For each position of `levels`, the declarations of its level's cycle group the route builds above it, in route
	/// order; empty for a level in no group.
	static func membersAbove(along levels: [Int], memberByLevel: [Int: (group: Int, declaration: Int)]) -> [[Int]] {
		var membersAboveByGroup = [Int: [Int]]()
		return levels.map { level in
			guard let member = memberByLevel[level] else { return [] }
			let above = membersAboveByGroup[member.group, default: []]
			membersAboveByGroup[member.group, default: []].append(member.declaration)
			return above
		}
	}
}

/// Records the route tables of a seam from the holes of every route its own generation computes, in the order the seam's
/// tree reaches their sites. With `checks`, it notes each entry two routes give otherwise (`mismatchDescriptions`).
struct SeamRouteTablesRecorder {
	init(places: SeamSignature.Places, cycleMemberByLevel: [Int: SeamRouteCycleMember], checks: Bool) {
		self.places = places
		self.checks = checks
		// Groups and declarations numbered in level order, which every run gives the same.
		var groupNumbers = [Int32: Int]()
		var declarationNumbers = [Int32: Int]()
		var memberByLevel = [Int: (group: Int, declaration: Int)]()
		for level in cycleMemberByLevel.keys.sorted() {
			guard let member = cycleMemberByLevel[level] else { continue }
			let group = groupNumbers[member.group] ?? groupNumbers.count
			groupNumbers[member.group] = group
			let declaration = declarationNumbers[member.declaration] ?? declarationNumbers.count
			declarationNumbers[member.declaration] = declaration
			memberByLevel[level] = (group, declaration)
		}
		self.memberByLevel = memberByLevel
	}

	private let places: SeamSignature.Places
	private let checks: Bool
	private let memberByLevel: [Int: (group: Int, declaration: Int)]
	private var stateIndexByState = [SeamSignature.RouteTables.RouteState: Int]()
	private var states = [SeamSignature.RouteTables.RouteState]()
	private var edgeIndexByEdge = [SeamSignature.RouteTables.Edge: Int]()
	private var edges = [SeamSignature.RouteTables.Edge]()
	private var edgesByCase = [Int: Set<Int>]()
	private var stepByKey = [SeamRouteKeys.StepKey: SeamSignature.RouteTables.Step]()
	private var stepEncodingByKey = [SeamRouteKeys.StepKey: Data]()
	private var labelsByKey = [SeamRouteKeys.CycleKey: [String]]()
	private var labelsAreListed = false
	private var reentriesByKey = [SeamRouteKeys.ReentryKey: [SeamSignature.Hole.CycleReentryDeclaration]]()
	private var reentryEncodingByKey = [SeamRouteKeys.ReentryKey: Data]()
	private(set) var mismatchDescriptions = [String]()
	private var routeUncarried = [SeamSignature.RouteTables.RouteUncarried]()

	private static func encoding(of value: some Encodable) -> Data {
		let encoder = JSONEncoder()
		encoder.outputFormatting = .sortedKeys
		return (try? encoder.encode(value)) ?? Data()
	}

	mutating func record(hole: SeamSignature.Hole, caseIndex: Int, levels: [Int], cycleParameterLabelsAtPosition: [[String]]?, cycleReentryCandidates: [SeamSignature.Hole.CycleReentryCandidates], storesUncarried: Bool) {
		guard caseIndex >= 0, places.cases.indices.contains(caseIndex) else { return }
		if storesUncarried {
			routeUncarried.append(SeamSignature.RouteTables.RouteUncarried(sitePath: hole.sitePath, declarations: hole.uncarriedDeclarations))
		}
		let stateIndices = zip(levels, SeamRouteKeys.allMembersAbove(along: levels, memberByLevel: memberByLevel)).map { level, membersAbove in
			let state = SeamSignature.RouteTables.RouteState(level: level, membersAbove: membersAbove)
			if let index = stateIndexByState[state] {
				return index
			}
			stateIndexByState[state] = states.count
			states.append(state)
			return states.count - 1
		}
		// The route's edges, from the seam's root (state -1) to its first level and on to the case's end (state
		// -2 - caseIndex), whose order among the edges from one state is the order the tree's walk reaches them in.
		let routeStateIndices = [-1] + stateIndices + [-2 - caseIndex]
		for (parent, child) in zip(routeStateIndices, routeStateIndices.dropFirst()) {
			let edge = SeamSignature.RouteTables.Edge(parent: parent, child: child)
			let index = edgeIndexByEdge[edge] ?? edges.count
			if index == edges.count {
				edgeIndexByEdge[edge] = index
				edges.append(edge)
			}
			edgesByCase[caseIndex, default: []].insert(index)
		}
		let membersAbove = SeamRouteKeys.membersAbove(along: levels, memberByLevel: memberByLevel)
		if let labelsAtPosition = cycleParameterLabelsAtPosition {
			labelsAreListed = true
			if labelsAtPosition.count != levels.count, checks {
				mismatchDescriptions.append("cycle labels for \(labelsAtPosition.count) of \(levels.count) levels")
			}
			for (position, labels) in zip(levels.indices, labelsAtPosition) {
				let key = SeamRouteKeys.CycleKey(level: levels[position], membersAbove: membersAbove[position])
				if let known = labelsByKey[key] {
					if checks, known != labels {
						mismatchDescriptions.append("cycle labels level \(key.level) above \(key.membersAbove) known \(known) new \(labels)")
					}
				} else {
					labelsByKey[key] = labels
				}
			}
		}
		for candidate in cycleReentryCandidates {
			guard candidate.frame > 0, candidate.frame < levels.count else {
				if checks {
					mismatchDescriptions.append("reentry frame \(candidate.frame) of \(levels.count) levels")
				}
				continue
			}
			let key = SeamRouteKeys.ReentryKey(parentLevel: levels[candidate.frame - 1], level: levels[candidate.frame], membersAbove: membersAbove[candidate.frame])
			if reentriesByKey[key] == nil {
				reentriesByKey[key] = candidate.declarations
				if checks {
					reentryEncodingByKey[key] = Self.encoding(of: candidate.declarations)
				}
			} else if checks, reentryEncodingByKey[key] != Self.encoding(of: candidate.declarations) {
				mismatchDescriptions.append("reentries level \(key.level) parent \(key.parentLevel) above \(key.membersAbove) differ")
			}
		}
		guard let enumPlace = hole.enumPlace else { return }
		let keyed = SeamRouteKeys.stepKeys(of: levels, siteOpensSendableFunction: places.cases[caseIndex].siteOpensSendableFunction, in: places, builderLabel: hole.builderLabel)
		guard keyed.count == enumPlace.route.count else {
			if checks {
				mismatchDescriptions.append("steps: \(keyed.count) step levels on \(SeamRouteHolesOracle.describe(levels: levels, in: places)), \(enumPlace.route.count) steps \(enumPlace.route.map(\.caseName))")
			}
			return
		}
		for ((key, pathLength), step) in zip(keyed, enumPlace.route) {
			let entry = SeamSignature.RouteTables.Step(
				level: key.level,
				parentLevel: key.parentLevel,
				builderLabel: key.builderLabel,
				opensSendableFunctionBeneath: key.opensSendableFunctionBeneath,
				fillBuildsInSendableFunction: key.fillBuildsInSendableFunction,
				step: step.atBindingPathLength(0),
				callPathOffset: step.innerScope.map { $0.callPathLength - pathLength },
			)
			if stepByKey[key] == nil {
				stepByKey[key] = entry
				if checks {
					stepEncodingByKey[key] = Self.encoding(of: entry)
				}
			} else if checks, stepEncodingByKey[key] != Self.encoding(of: entry) {
				mismatchDescriptions.append("step level \(key.level) \(key.builderLabel) differs on \(SeamRouteHolesOracle.describe(levels: levels, in: places)): \(SeamRouteHolesOracle.jsonDifferences(stepEncodingByKey[key] ?? Data(), Self.encoding(of: entry)))")
			}
		}
	}

	/// The tables, each sorted by its key.
	var tables: SeamSignature.RouteTables {
		SeamSignature.RouteTables(
			routeStates: states,
			routeEdges: edges,
			routeEdgesByCase: places.cases.indices.map { (edgesByCase[$0] ?? []).sorted() },
			steps: stepByKey.values.sorted { first, second in
				(first.level, first.parentLevel, first.builderLabel, first.opensSendableFunctionBeneath ? 1 : 0, first.fillBuildsInSendableFunction ? 1 : 0)
					< (second.level, second.parentLevel, second.builderLabel, second.opensSendableFunctionBeneath ? 1 : 0, second.fillBuildsInSendableFunction ? 1 : 0)
			},
			cycleMembers: memberByLevel.keys.sorted().compactMap { level in
				memberByLevel[level].map { SeamSignature.RouteTables.CycleMember(level: level, group: $0.group, declaration: $0.declaration) }
			},
			cycleParameterLabels: labelsAreListed ? labelsByKey.map { SeamSignature.RouteTables.CycleParameterLabels(level: $0.key.level, membersAbove: $0.key.membersAbove, labels: $0.value) }.sorted { first, second in
				first.level == second.level ? first.membersAbove.lexicographicallyPrecedes(second.membersAbove) : first.level < second.level
			} : nil,
			cycleReentries: reentriesByKey.map { SeamSignature.RouteTables.CycleReentries(parentLevel: $0.key.parentLevel, level: $0.key.level, membersAbove: $0.key.membersAbove, declarations: $0.value) }.sorted { first, second in
				if first.level != second.level { return first.level < second.level }
				if first.parentLevel != second.parentLevel { return first.parentLevel < second.parentLevel }
				return first.membersAbove.lexicographicallyPrecedes(second.membersAbove)
			},
			routeUncarried: routeUncarried,
		)
	}
}

/// A signature's route tables as the rebuild of its routes' holes reads them.
struct SeamRouteTablesLookup {
	init(tables: SeamSignature.RouteTables, places: SeamSignature.Places) {
		self.places = places
		states = tables.routeStates
		edges = tables.routeEdges
		edgesByCase = tables.routeEdgesByCase
		// Each edge's rank among the edges from its parent state, in the order the tree visits them.
		var childCountByParent = [Int: Int]()
		edgeRanks = tables.routeEdges.map { edge in
			defer { childCountByParent[edge.parent, default: 0] += 1 }
			return childCountByParent[edge.parent, default: 0]
		}
		var stepByKey = [SeamRouteKeys.StepKey: SeamSignature.RouteTables.Step]()
		for step in tables.steps {
			stepByKey[SeamRouteKeys.StepKey(level: step.level, parentLevel: step.parentLevel, builderLabel: step.builderLabel, opensSendableFunctionBeneath: step.opensSendableFunctionBeneath, fillBuildsInSendableFunction: step.fillBuildsInSendableFunction)] = step
		}
		self.stepByKey = stepByKey
		var memberByLevel = [Int: (group: Int, declaration: Int)]()
		for member in tables.cycleMembers {
			memberByLevel[member.level] = (member.group, member.declaration)
		}
		self.memberByLevel = memberByLevel
		labelsByKey = tables.cycleParameterLabels.map { listed in
			Dictionary(listed.map { (SeamRouteKeys.CycleKey(level: $0.level, membersAbove: $0.membersAbove), $0.labels) }, uniquingKeysWith: { first, _ in first })
		}
		uncarriedBySitePath = Dictionary(tables.routeUncarried.map { ($0.sitePath, $0.declarations) }, uniquingKeysWith: { first, _ in first })
		reentriesByKey = Dictionary(tables.cycleReentries.map { (SeamRouteKeys.ReentryKey(parentLevel: $0.parentLevel, level: $0.level, membersAbove: $0.membersAbove), $0.declarations) }, uniquingKeysWith: { first, _ in first })
	}

	private let places: SeamSignature.Places
	private let states: [SeamSignature.RouteTables.RouteState]
	private let edges: [SeamSignature.RouteTables.Edge]
	private let edgesByCase: [[Int]]
	private let edgeRanks: [Int]
	private let stepByKey: [SeamRouteKeys.StepKey: SeamSignature.RouteTables.Step]
	private let memberByLevel: [Int: (group: Int, declaration: Int)]
	private let labelsByKey: [SeamRouteKeys.CycleKey: [String]]?
	private let reentriesByKey: [SeamRouteKeys.ReentryKey: [SeamSignature.Hole.CycleReentryDeclaration]]
	/// The uncarried declarations the tables list whole, by the route's site path (`RouteTables.routeUncarried`).
	let uncarriedBySitePath: [[Property]: [SeamSignature.Hole.UncarriedDeclaration]]

	/// Every route from the seam's root level to the owner level of the case at `caseIndex` along the edges between route
	/// states its routes take, root first, in the order the seam's tree reaches them, with that order's key: the rank of
	/// each edge among those from its parent state.
	func routes(toCase caseIndex: Int) -> [(route: SeamSignature.Places.Route, key: [Int])] {
		guard places.cases.indices.contains(caseIndex), edgesByCase.indices.contains(caseIndex) else { return [] }
		var parentEdgesByState = [Int: [Int]]()
		for edge in edgesByCase[caseIndex] where edges.indices.contains(edge) {
			parentEdgesByState[edges[edge].child, default: []].append(edge)
		}
		var memo = [Int: [(levels: [Int], key: [Int])]]()
		var visiting = Set<Int>()
		func routes(to state: Int) -> [(levels: [Int], key: [Int])] {
			if state == -1 {
				return [([], [])]
			}
			if let known = memo[state] {
				return known
			}
			guard let parentEdges = parentEdgesByState[state], visiting.insert(state).inserted else { return [] }
			let levels = states.indices.contains(state) ? [states[state].level] : []
			var found = [(levels: [Int], key: [Int])]()
			for edge in parentEdges {
				for route in routes(to: edges[edge].parent) {
					found.append((route.levels + levels, route.key + [codeOrderKey(ofEdge: edge)]))
				}
			}
			visiting.remove(state)
			memo[state] = found
			return found
		}
		return routes(to: -2 - caseIndex)
			.sorted { $0.key.lexicographicallyPrecedes($1.key) }
			.map { (SeamSignature.Places.Route(levels: $0.levels), $0.key) }
	}

	/// Where `edge` stands among the edges from its parent state in the order the seam's generated code reaches them.
	private func codeOrderKey(ofEdge edge: Int) -> Int {
		edgeRanks[edge]
	}

	func steps(along levels: [Int], siteOpensSendableFunction: Bool, builderLabel: String) -> [SeamSignature.Hole.RouteStep]? {
		var steps = [SeamSignature.Hole.RouteStep]()
		for (key, pathLength) in SeamRouteKeys.stepKeys(of: levels, siteOpensSendableFunction: siteOpensSendableFunction, in: places, builderLabel: builderLabel) {
			guard let entry = stepByKey[key] else { return nil }
			steps.append(entry.callPathOffset.map { entry.step.atBindingPathLength(pathLength + $0) } ?? entry.step)
		}
		return steps
	}

	func cycleParameterLabelsAtPosition(along levels: [Int]) -> [[String]]? {
		guard let labelsByKey else { return nil }
		let membersAbove = SeamRouteKeys.membersAbove(along: levels, memberByLevel: memberByLevel)
		return levels.indices.map { labelsByKey[SeamRouteKeys.CycleKey(level: levels[$0], membersAbove: membersAbove[$0])] ?? [] }
	}

	func cycleReentryCandidates(along levels: [Int]) -> [SeamSignature.Hole.CycleReentryCandidates] {
		let membersAbove = SeamRouteKeys.membersAbove(along: levels, memberByLevel: memberByLevel)
		return levels.indices.dropFirst().compactMap { position in
			reentriesByKey[SeamRouteKeys.ReentryKey(parentLevel: levels[position - 1], level: levels[position], membersAbove: membersAbove[position])].map {
				SeamSignature.Hole.CycleReentryCandidates(frame: position, declarations: $0)
			}
		}
	}
}

/// A level's declaration in its cycle group, as the seam's facts world numbers them.
struct SeamRouteCycleMember: Hashable {
	let group: Int32
	let declaration: Int32
}

/// Every route to every case of a signature, as a tree of their levels, which lists the sites beneath a scope.
struct SeamRouteTrie {
	private final class Node {
		var children = [(level: Int, node: Node)]()
		var sites = [SeamSignature.Hole.Site]()
		/// The sites of the node's tree, found once (`sites(in:)`).
		var sitesOfTree: [SeamSignature.Hole.Site]?
		/// The sites beneath the node by the class of the level they go on through (`levelClass(builtType:property:)`),
		/// found once.
		var sitesBeneathByLevelClass = [Int: [SeamSignature.Hole.Site]]()
	}

	/// The nodes a route's levels reach, root first, from which the sites beneath any of its scopes are read.
	struct Path {
		fileprivate let nodes: [AnyObject]
	}

	private struct LevelThrough: Hashable {
		let builtType: TypeDescription?
		let property: Property?
	}

	private let root = Node()
	/// The class of each level: its built type and next property, numbered.
	private let levelClassByLevel: [Int]
	private let levelClassByKey: [LevelThrough: Int]

	/// - Parameter routes: The levels of every route to a case and the site at its end, in the order of their keys.
	init(places: SeamSignature.Places, routes: [(levels: [Int], site: SeamSignature.Hole.Site)]) {
		var levelClassByKey = [LevelThrough: Int]()
		levelClassByLevel = places.levels.map { level in
			let key = LevelThrough(builtType: level.key.builtType, property: level.key.nextProperty)
			if let known = levelClassByKey[key] {
				return known
			}
			levelClassByKey[key] = levelClassByKey.count
			return levelClassByKey.count - 1
		}
		self.levelClassByKey = levelClassByKey
		for route in routes {
			var node = root
			for level in route.levels {
				if let child = node.children.first(where: { $0.level == level }) {
					node = child.node
				} else {
					let child = Node()
					node.children.append((level, child))
					node = child
				}
			}
			node.sites.append(route.site)
		}
	}

	/// The class of a level that builds `builtType` and goes on through `property`, or `nil` where no level is of it.
	func levelClass(builtType: TypeDescription?, property: Property) -> Int? {
		levelClassByKey[LevelThrough(builtType: builtType, property: property)]
	}

	/// The nodes `levels` reach.
	func path(along levels: [Int]) -> Path {
		var nodes: [AnyObject] = [root]
		var node = root
		for level in levels {
			guard let child = node.children.first(where: { $0.level == level }) else { break }
			node = child.node
			nodes.append(node)
		}
		return Path(nodes: nodes)
	}

	/// The sites of the routes that run through the first `prefixLength` levels of `path` and then a level of
	/// `levelClass` (`levelClass(builtType:property:)`), in the order the tree's walk lists them.
	func sites(beneath path: Path, prefixLength: Int, levelClass: Int) -> [SeamSignature.Hole.Site] {
		guard path.nodes.indices.contains(prefixLength), let node = path.nodes[prefixLength] as? Node else { return [] }
		if let known = node.sitesBeneathByLevelClass[levelClass] {
			return known
		}
		var found = [SeamSignature.Hole.Site]()
		for (level, child) in node.children.reversed() where levelClassByLevel[level] == levelClass {
			found += Self.sites(in: child)
		}
		node.sitesBeneathByLevelClass[levelClass] = found
		return found
	}

	private static func sites(in node: Node) -> [SeamSignature.Hole.Site] {
		if let known = node.sitesOfTree {
			return known
		}
		// A scope's own places, then its children's, the last edge first, as the tree's walk lists them.
		let found = node.sites + node.children.reversed().flatMap { sites(in: $0.node) }
		node.sitesOfTree = found
		return found
	}
}

extension SeamRouteHolesOracle {
	/// The paths at which two JSON encodings differ, with both values, cut short.
	static func jsonDifferences(_ first: Data, _ second: Data) -> String {
		var found = [String]()
		func visit(_ a: Any?, _ b: Any?, _ path: String) {
			guard found.count < 6 else { return }
			if let a = a as? [String: Any], let b = b as? [String: Any] {
				for key in Set(a.keys).union(b.keys).sorted() {
					visit(a[key], b[key], path + "." + key)
				}
			} else if let a = a as? [Any], let b = b as? [Any], a.count == b.count {
				for index in a.indices {
					visit(a[index], b[index], path + "[\(index)]")
				}
			} else {
				let aText = a.flatMap { try? JSONSerialization.data(withJSONObject: [$0], options: .sortedKeys) }.map { String(decoding: $0, as: UTF8.self) } ?? "nil"
				let bText = b.flatMap { try? JSONSerialization.data(withJSONObject: [$0], options: .sortedKeys) }.map { String(decoding: $0, as: UTF8.self) } ?? "nil"
				if aText != bText {
					found.append("\(path): \(aText.prefix(300)) VS \(bText.prefix(300))")
				}
			}
		}
		visit(try? JSONSerialization.jsonObject(with: first), try? JSONSerialization.jsonObject(with: second), "")
		return found.joined(separator: " | ")
	}

	/// Compares the enums' place sites a stored signature's expansion gives with those computed.
	static func compareEnums(computed: [SeamSignature.ScopeEnum], rebuilt: [SeamSignature.ScopeEnum], seamType: TypeDescription) {
		guard let path = ProcessInfo.processInfo.environment["SAFEDI_EXP_ORACLE"] else { return }
		var differing = 0
		var details = [String]()
		for (computedEnum, rebuiltEnum) in zip(computed, rebuilt) {
			for (computedCase, rebuiltCase) in zip(computedEnum.cases, rebuiltEnum.cases) {
				guard case let .place(computedSites) = computedCase.kind, case let .place(rebuiltSites) = rebuiltCase.kind else { continue }
				if computedSites != rebuiltSites {
					differing += 1
					let sameSet = Set(computedSites) == Set(rebuiltSites)
					details.append("\(computedEnum.typeName).\(computedCase.name) sameSet \(sameSet) computed \(computedSites.map { $0.path.map(\.label).joined(separator: ".") }) rebuilt \(rebuiltSites.map { $0.path.map(\.label).joined(separator: ".") })")
				}
			}
		}
		guard differing > 0 else { return }
		appendLine("ENUMSITES \(seamType.asSource) \(differing)", to: path)
		if let detailsPath = ProcessInfo.processInfo.environment["SAFEDI_EXP_DETAILS"] {
			appendLine("== ENUMSITES \(seamType.asSource)\n" + details.prefix(4).map { String($0.prefix(3000)) }.joined(separator: "\n") + "\n", to: detailsPath)
		}
	}
}

extension SeamSignature.ScopeEnum {
	/// Each place site the builders reach, with the builder that reaches it, in the order they do: builder by builder, each
	/// enum's cases in order, an enum's inner enums after its own cases. Cases can recurse, so with an explicit stack.
	static func sitesInBuilderOrder(builders: [SeamSignature.Builder], enumsByKey: [Key: SeamSignature.ScopeEnum]) -> [(site: SeamSignature.Hole.Site, builder: SeamSignature.Builder)] {
		var ordered = [(site: SeamSignature.Hole.Site, builder: SeamSignature.Builder)]()
		var seenSites = Set<SeamSignature.Hole.Site>()
		visitPlaceCases(builders: builders, enumsByKey: enumsByKey) { sites, builder in
			for site in sites where seenSites.insert(site).inserted {
				ordered.append((site, builder))
			}
		}
		return ordered
	}

	/// The sites of each enum place case the builders reach, in the order they reach the cases (`sitesInBuilderOrder`),
	/// a site of two cases in each.
	static func placeCaseSitesInBuilderOrder(builders: [SeamSignature.Builder], enumsByKey: [Key: SeamSignature.ScopeEnum]) -> [[SeamSignature.Hole.Site]] {
		var ordered = [[SeamSignature.Hole.Site]]()
		visitPlaceCases(builders: builders, enumsByKey: enumsByKey) { sites, _ in
			ordered.append(sites)
		}
		return ordered
	}

	private static func visitPlaceCases(builders: [SeamSignature.Builder], enumsByKey: [Key: SeamSignature.ScopeEnum], _ visit: ([SeamSignature.Hole.Site], SeamSignature.Builder) -> Void) {
		var visitedEnums = Set<Key>()
		for builder in builders {
			var keysToVisit = [builder.enumKey]
			while let key = keysToVisit.popLast() {
				guard visitedEnums.insert(key).inserted, let scopeEnum = enumsByKey[key] else { continue }
				var innerKeys = [Key]()
				for enumCase in scopeEnum.cases {
					switch enumCase.kind {
					case let .place(sites):
						visit(sites, builder)
					case let .nested(innerKey, _, _),
					     let .inner(innerKey, _, _),
					     let .fill(_, _, innerKey, _, _):
						innerKeys.append(innerKey)
					}
				}
				keysToVisit.append(contentsOf: innerKeys.reversed())
			}
		}
	}
}
