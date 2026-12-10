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

// EXPERIMENT: the holes of every route to each case, rebuilt from a signature that holds one hole per case and the place
// graph.

extension SeamSignature.Places {
	/// Every route from the seam's root level to `ownerLevel`, root first, in the order the seam's tree reaches them.
	func routes(toLevel ownerLevel: Int, edges: Set<SeamRouteEdge>? = nil) -> [Route] {
		var memo = [Int: [[Int]]]()
		func routesTo(_ level: Int, depth: Int) -> [[Int]] {
			if let known = memo[level] {
				return known
			}
			let parents = levels[level].parents
			guard !parents.isEmpty, depth < levels.count else {
				return [[level]]
			}
			var found = [[Int]]()
			for parent in parents where levels[parent].closesOn == nil && edges.map({ $0.contains(SeamRouteEdge(parent: parent, child: level)) }) ?? true {
				for route in routesTo(parent, depth: depth + 1) {
					found.append(route + [level])
				}
			}
			memo[level] = found
			return found
		}
		let found = routesTo(ownerLevel, depth: 0)
		// The tree reaches the routes in the order of the properties each level goes on through.
		func key(_ route: [Int]) -> [Int] {
			route.map { levels[$0].nextPosition ?? -1 }
		}
		return found.map { (route: $0, key: key($0)) }
			.enumerated()
			.sorted { first, second in
				first.element.key == second.element.key ? first.offset < second.offset : first.element.key.lexicographicallyPrecedes(second.element.key)
			}
			.map { Route(levels: $0.element.route) }
	}
}

extension SeamSignature {
	/// The holes of every route to each case of `holes`, in place of the case's one hole; a hole of no case stays.
	func routeHoles(stepTable: SeamRouteStepTable, cycleLabels: SeamRouteCycleLabels) -> [Hole] {
		guard !places.levels.isEmpty, caseIndexByHole.contains(where: { $0 >= 0 }) else { return holes }
		let query = Places.Query(of: places)
		let trie = SeamRouteTrie(signature: self, edgesByCase: stepTable.edgesByCase)
		var expanded = [Hole]()
		for (hole, caseIndex) in zip(holes, caseIndexByHole) {
			guard caseIndex >= 0, places.cases.indices.contains(caseIndex) else {
				expanded.append(hole)
				continue
			}
			let placeCase = places.cases[caseIndex]
			for route in places.routes(toLevel: placeCase.ownerLevel, edges: stepTable.edgesByCase[caseIndex] ?? []) {
				let answers = Places.RouteAnswers(route: route, siteOpensSendableFunction: placeCase.siteOpensSendableFunction, places: places, cycleParameterLabelsAtPosition: cycleLabels.labelsAtPosition(along: route.levels))
				let stack = query.stack(along: route)
				let sitePath = route.levels.flatMap { places.levels[$0].pathSegment } + [hole.property]
				let uncarried = answers.uncarried.map { answer in
					let (declaration, graphDeclaration, level) = query.uncarriedDeclarationAndGraphDeclaration(of: answer, at: caseIndex)
					guard graphDeclaration.buildability != nil, let position = route.levels.lastIndex(of: level) else { return declaration }
					var withPlaces = declaration
					withPlaces.placesInTree = trie.sites(beneath: Array(route.levels.prefix(position)), atLevelOfType: places.levels[level].key, goingOnThrough: graphDeclaration.field.property)
					return withPlaces
				}
				var enumPlace = hole.enumPlace
				if let namingPlace = hole.enumPlace, let steps = stepTable.steps(along: route.levels, siteOpensSendableFunction: placeCase.siteOpensSendableFunction, places: places, builderLabel: hole.builderLabel) {
					enumPlace = SeamSignature.Hole.EnumPlace(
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
				expanded.append(hole.alongRoute(
					sitePath: sitePath,
					declaredSitePath: query.declaredPathToOwner(along: route) + hole.declaredSitePath.suffix(1),
					fillPropertyStack: stack.map(\.property),
					fillConcreteTypeStack: stack.map(\.concreteType),
					typesToOwner: query.typesToOwner(along: route),
					fields: answers.fields,
					uncarriedDeclarations: uncarried,
					declarationsHiddenByFields: answers.hiddenByFields,
					enumPlace: enumPlace,
				))
			}
		}
		return expanded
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
	static func compare(computed: [SeamSignature.Hole], rebuilt: [SeamSignature.Hole], seamType: TypeDescription, stepTableMismatches: [String]) {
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
				appendLine("== COUNT \(seamType.asSource)\nCOMPUTED \(computed.map(describe))\nREBUILT  \(rebuilt.map(describe))\n", to: detailsPath)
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
			guard let first = try? encoder.encode(hole), let second = try? encoder.encode(other),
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
						let text = "== \(seamType.asSource) \(hole.sitePath.map(\.label).joined(separator: ".")) \(key)\nCOMPUTED \(String(decoding: firstValue.prefix(3000), as: UTF8.self))\nREBUILT  \(String(decoding: secondValue.prefix(3000), as: UTF8.self))\n"
						appendLine(text, to: detailsPath)
					}
				}
			}
		}
		if orderDiffers > 0 {
			lines.append("ORDER \(seamType.asSource) \(orderDiffers)")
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

extension SeamSignature.Places {
	/// Whether `route` builds its place inside a `@Sendable` function: a level on it opens one.
	func isSendableRoute(_ route: Route) -> Bool {
		// The innermost function the route opens decides: a `@Sendable` one a level records, or a plain builder's.
		var isSendable = false
		for level in route.levels {
			if levels[level].opensSendableFunction != nil {
				isSendable = true
			} else if let property = levels[level].pathSegment.last, ScopeGenerator.isBuilder(property) || property.propertyType == .lazilyInstantiated {
				isSendable = false
			}
		}
		return isSendable
	}
}

/// EXPERIMENT: the step each level adds to an enum place's route, by the level and the builder that reaches it.
struct SeamRouteStepTable {
	private struct Key: Hashable {
		let level: Int
		let builderLabel: String
		/// Whether a level beneath this one on the route, or the site, opens a `@Sendable` function: a fill's case on such a
		/// route carries no inner scope.
		let opensSendableBeneath: Bool
		/// For a fill's call, whether the type the fill builds is built in a `@Sendable` function of its own, which makes the
		/// call's case one that carries no inner scope.
		let fulfillerOpensSendable: Bool
	}

	/// A step with its route-dependent length as an offset from the length of the route's path through its level.
	private struct Entry {
		let step: SeamSignature.Hole.RouteStep
		let callPathOffset: Int?
	}

	private var entryByKey = [Key: Entry]()
	private var stepEncodingByKey = [Key: Data]()
	private var routeDescriptionByKey = [Key: String]()
	private(set) var mismatches = 0
	private(set) var mismatchDescriptions = [String]()

	/// The levels of `route` that add a step: all but the owner's, a fill's entry level, and the level that builds a call of
	/// a seam whose fill the route enters, whose step is the call's own level's.
	static func stepLevels(of levels: [Int], in places: SeamSignature.Places) -> [Int] {
		levels.indices.dropLast().filter { position in
			let key = places.levels[levels[position]].key
			guard key.builtType != nil else { return false }
			let nextKey = places.levels[levels[position + 1]].key
			return !(nextKey.builtType != nil && nextKey.nextProperty == nil)
		}.map { levels[$0] }
	}

	/// Each step level of `levels` with its key facts: whether a deeper level opens a `@Sendable` function, and the length of
	/// the route's path through it.
	private static func keyedStepLevels(of levels: [Int], siteOpensSendableFunction: Bool, in places: SeamSignature.Places, builderLabel: String) -> [(key: Key, pathLength: Int)] {
		var result = [(key: Key, pathLength: Int)]()
		var pathLength = 0
		let stepLevels = Set(stepLevels(of: levels, in: places))
		for (position, level) in levels.enumerated() {
			pathLength += places.levels[level].pathSegment.count
			guard stepLevels.contains(level) else { continue }
			let opensBeneath = siteOpensSendableFunction || levels[(position + 1)...].contains { places.levels[$0].opensSendableFunction != nil }
			let fulfillerOpens = position + 2 < levels.count && places.levels[levels[position + 1]].key.builtType == nil && places.levels[levels[position + 2]].opensSendableFunction != nil
			result.append((Key(level: level, builderLabel: builderLabel, opensSendableBeneath: opensBeneath, fulfillerOpensSendable: fulfillerOpens), pathLength))
		}
		return result
	}

	/// The edges between levels that the routes to each case take, by the case.
	private(set) var edgesByCase = [Int: Set<SeamRouteEdge>]()

	mutating func recordRoute(levels: [Int], caseIndex: Int) {
		for (parent, child) in zip(levels, levels.dropFirst()) {
			edgesByCase[caseIndex, default: []].insert(SeamRouteEdge(parent: parent, child: child))
		}
	}

	mutating func record(levels allLevels: [Int], caseIndex: Int, places: SeamSignature.Places, enumPlace: SeamSignature.Hole.EnumPlace, builderLabel: String) {
		let siteOpens = places.cases.indices.contains(caseIndex) ? places.cases[caseIndex].siteOpensSendableFunction : false
		let keyed = Self.keyedStepLevels(of: allLevels, siteOpensSendableFunction: siteOpens, in: places, builderLabel: builderLabel)
		guard keyed.count == enumPlace.route.count else {
			mismatches += 1
			mismatchDescriptions.append("count levels \(allLevels) step levels \(keyed.count) steps \(enumPlace.route.map(\.caseName))")
			return
		}
		let encoder = JSONEncoder()
		encoder.outputFormatting = .sortedKeys
		let routeDescription = allLevels.map { level in
			let placed = places.levels[level]
			return "\(level)[\(placed.key.builtType?.asSource ?? "-")>\(placed.key.nextProperty?.label ?? "-")\(placed.opensSendableFunction != nil ? " S" : "")]"
		}.joined(separator: " ")
		for ((key, pathLength), step) in zip(keyed, enumPlace.route) {
			let offset = step.innerScope.map { $0.callPathLength - pathLength }
			let normalized = step.atBindingPathLength(0)
			var encoding = (try? encoder.encode(normalized)) ?? Data()
			encoding.append(contentsOf: Array("offset \(offset.map(String.init) ?? "-")".utf8))
			if let known = stepEncodingByKey[key] {
				if known != encoding {
					mismatches += 1
					mismatchDescriptions.append("route known \(routeDescriptionByKey[key] ?? "") new \(routeDescription)")
					mismatchDescriptions.append("step level \(key.level) \(builderLabel) beneath \(key.opensSendableBeneath) known \(String(decoding: known.prefix(300), as: UTF8.self))...\(String(decoding: known.suffix(12), as: UTF8.self)) new \(String(decoding: encoding.prefix(300), as: UTF8.self))...\(String(decoding: encoding.suffix(12), as: UTF8.self))")
				}
			} else {
				entryByKey[key] = Entry(step: normalized, callPathOffset: offset)
				stepEncodingByKey[key] = encoding
				routeDescriptionByKey[key] = routeDescription
			}
		}
	}

	func steps(along levels: [Int], siteOpensSendableFunction: Bool, places: SeamSignature.Places, builderLabel: String) -> [SeamSignature.Hole.RouteStep]? {
		var steps = [SeamSignature.Hole.RouteStep]()
		for (key, pathLength) in Self.keyedStepLevels(of: levels, siteOpensSendableFunction: siteOpensSendableFunction, in: places, builderLabel: builderLabel) {
			guard let entry = entryByKey[key] else { return nil }
			steps.append(entry.callPathOffset.map { entry.step.atBindingPathLength(pathLength + $0) } ?? entry.step)
		}
		return steps
	}
}

/// EXPERIMENT: every route to every case of a signature, as a tree of their levels, which lists the sites beneath a scope.
struct SeamRouteTrie {
	private final class Node {
		var children = [(level: Int, node: Node)]()
		var sites = [SeamSignature.Hole.Site]()
	}

	private let root = Node()
	private let places: SeamSignature.Places

	init(signature: SeamSignature, edgesByCase: [Int: Set<SeamRouteEdge>]) {
		places = signature.places
		var routes = [(key: [Int], levels: [Int], site: SeamSignature.Hole.Site)]()
		for (hole, caseIndex) in zip(signature.holes, signature.caseIndexByHole) where caseIndex >= 0 && signature.places.cases.indices.contains(caseIndex) {
			let placeCase = signature.places.cases[caseIndex]
			for route in signature.places.routes(toLevel: placeCase.ownerLevel, edges: edgesByCase[caseIndex] ?? []) {
				let sitePath = route.levels.flatMap { signature.places.levels[$0].pathSegment } + [hole.property]
				routes.append((route.levels.map { signature.places.levels[$0].nextPosition ?? -1 }, route.levels, SeamSignature.Hole.Site(seamType: hole.scopeSeamType, path: sitePath)))
			}
		}
		for route in routes.enumerated().sorted(by: { $0.element.key == $1.element.key ? $0.offset < $1.offset : $0.element.key.lexicographicallyPrecedes($1.element.key) }).map(\.element) {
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

	/// The sites of the routes that run through `prefix` and then a level of `key`'s type going on through `property`, in
	/// the order the tree reaches them.
	func sites(beneath prefix: [Int], atLevelOfType key: SeamSignature.Places.LevelKey, goingOnThrough property: Property) -> [SeamSignature.Hole.Site] {
		var node = root
		for level in prefix {
			guard let child = node.children.first(where: { $0.level == level }) else { return [] }
			node = child.node
		}
		var found = [SeamSignature.Hole.Site]()
		for (level, child) in node.children.reversed() where places.levels[level].key.builtType == key.builtType && places.levels[level].key.nextProperty == property {
			found += Self.sites(in: child)
		}
		return found
	}

	private static func sites(in node: Node) -> [SeamSignature.Hole.Site] {
		// A scope's own places, then its children's, the last edge first, as the tree's walk lists them.
		node.sites + node.children.reversed().flatMap { sites(in: $0.node) }
	}
}

/// EXPERIMENT: an edge of the place graph a route to a case takes.
struct SeamRouteEdge: Hashable {
	let parent: Int
	let child: Int
}

/// EXPERIMENT: a level's declaration in its cycle group.
struct SeamRouteCycleMember: Hashable {
	let group: Int32
	let declaration: Int32
}

/// EXPERIMENT: the labels a level's function takes as cycle parameters at its place, by the level and the declarations of
/// its group the route builds above it: what `TypeFactsVariantCycleParameters.parameterLabelsAtEachPlace` reads.
struct SeamRouteCycleLabels {
	private struct Key: Hashable {
		let level: Int
		let membersAbove: [Int32]
	}

	let memberByLevel: [Int: SeamRouteCycleMember]
	private var labelsByKey = [Key: [String]]()
	/// Whether any route's levels list the labels their places take (else every cycle parameter of a level is taken).
	private(set) var isListed = false
	private(set) var mismatchDescriptions = [String]()

	init(memberByLevel: [Int: SeamRouteCycleMember]) {
		self.memberByLevel = memberByLevel
	}

	private func keys(along levels: [Int]) -> [Key] {
		var membersAboveByGroup = [Int32: [Int32]]()
		return levels.map { level in
			guard let member = memberByLevel[level] else { return Key(level: level, membersAbove: []) }
			let above = membersAboveByGroup[member.group, default: []]
			membersAboveByGroup[member.group, default: []].append(member.declaration)
			return Key(level: level, membersAbove: above)
		}
	}

	mutating func record(levels: [Int], labelsAtPosition: [[String]]) {
		isListed = true
		guard levels.count == labelsAtPosition.count else {
			mismatchDescriptions.append("cycle count levels \(levels.count) labels \(labelsAtPosition.count)")
			return
		}
		for (key, labels) in zip(keys(along: levels), labelsAtPosition) {
			if let known = labelsByKey[key] {
				if known != labels {
					mismatchDescriptions.append("cycle level \(key.level) above \(key.membersAbove) known \(known) new \(labels)")
				}
			} else {
				labelsByKey[key] = labels
			}
		}
	}

	func labelsAtPosition(along levels: [Int]) -> [[String]]? {
		guard isListed else { return nil }
		return keys(along: levels).map { labelsByKey[$0] ?? [] }
	}
}
