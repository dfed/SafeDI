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

extension SeamSignature.Places {
	/// A route from the seam's root to a case's owner level: the levels on it, root first.
	public struct Route: Hashable, Sendable {
		public init(levels: [Int]) {
			self.levels = levels
		}

		public let levels: [Int]
	}

	/// The questions a case's places ask of the graph, each answered over every route to the case's owner level in the
	/// case's family, and memoized per level, label and what the route has crossed, so one query serves every case and
	/// label of one signature.
	///
	/// Every walk goes up the graph with an explicit stack, since a seam's tree can be deeper than a concurrency thread's
	/// stack allows a recursive walk to go (`cycle-generation.md`, "Walks"). A lazy cycle can build one level variant again
	/// beneath itself, so the graph can hold a cycle: a walk that meets a level it is still walking takes nothing from it at
	/// first, and then computes the levels of that cycle again until none of their answers grows, which is the union over
	/// every route, however often it goes around.
	///
	/// It holds its memos for as long as its owner keeps it: one computation of a seam's holes, or one caller's reads of a
	/// signature.
	public final class Query {
		/// A query over every route of a case's family.
		public init(of places: SeamSignature.Places) {
			self.places = places
			// Labels are the same before every next property, so each list's are found once.
			let lastIndexByLabelByList = places.declarationLists.map { declarations in
				var indexByLabel = [String: Int]()
				for (index, declaration) in declarations.enumerated() {
					indexByLabel[declaration.field.property.label] = index
				}
				return indexByLabel
			}
			lastDeclarationIndexByLabel = places.levels.map { lastIndexByLabelByList[$0.declarationList] }
			(plainReach, openReach) = Self.reaches(of: places.levels)
		}

		public let places: SeamSignature.Places

		// MARK: Answers

		/// What the places of the case at `caseIndex` read of `label`: one answer per distinct answer over the routes to the
		/// case, the answer on the case's representative route first.
		public func answers(ofLabel label: String, at caseIndex: Int) -> [SeamSignature.Places.Answer] {
			let placeCase = places.cases[caseIndex]
			guard let start = startState(of: placeCase) else { return [] }
			let crossedAtSite = placeCase.siteOpensSendableFunction
			let answers = answerFold.value(
				of: AnswerKey(level: placeCase.ownerLevel, label: label, state: start, crossed: crossedAtSite),
				direct: directAnswers(of:),
				children: answerChildren(of:),
			)
			guard crossedAtSite else { return answers }
			return answers.map { $0.crossingFunction(at: SeamSignature.Places.Answer.siteFunction) }
		}

		/// The uncarried declaration `answer` is for a place of the case at `caseIndex`, or `nil` for a field or the caller's own.
		/// Its `placesInTree` is left empty: the cases are in the declaration's `buildability`.
		public func uncarriedDeclaration(of answer: SeamSignature.Places.Answer, at caseIndex: Int) -> SeamSignature.Hole.UncarriedDeclaration? {
			uncarriedDeclarationAndGraphDeclaration(of: answer, at: caseIndex)?.uncarried
		}

		/// The same, with the graph's declaration it is made from and the level that declares it.
		func uncarriedDeclarationAndGraphDeclaration(of answer: SeamSignature.Places.Answer, at caseIndex: Int) -> (uncarried: SeamSignature.Hole.UncarriedDeclaration, graphDeclaration: SeamSignature.Places.Declaration, level: Int)? {
			let reason: SeamSignature.Hole.UncarriedDeclaration.Reason
			let builtAfter: Property?
			let declaration: SeamSignature.Places.Declaration
			let declaringLevel: Int
			switch answer {
			case .field, .callersOwn:
				return nil
			case let .uncarried(level, index):
				declaration = places.declaration(level: level, declaration: index)
				declaringLevel = level
				reason = declaration.reason
				builtAfter = declaration.builtAfter
			case let .boundOutsideSendableFunction(level, index, functionLevel):
				declaration = places.declaration(level: level, declaration: index)
				declaringLevel = level
				let function = sendableFunction(at: functionLevel, of: caseIndex)
				reason = .boundOutsideSendableFunction(functionProperty: function.property, function: function.function, isForwarded: declaration.isForwarded, cycleParameter: declaration.cycleParameterOrigin, alias: declaration.alias)
				builtAfter = nil
			}
			var uncarried = SeamSignature.Hole.UncarriedDeclaration(
				property: declaration.field.property,
				declaringType: declaration.field.declaringType,
				declarationLocation: declaration.field.declarationLocation,
				parameterTakingType: declaration.field.parameterTakingType,
				builtAfter: builtAfter,
				reason: reason,
				isBoundFromCallersArgument: answer.isBoundOutsideSendableFunction && declaration.isBoundFromCallersArgument,
			)
			if let buildability = declaration.buildability {
				uncarried.isBuildableAboveSeam = true
				uncarried.labelsHeldAboveSeam = Set(buildability.labelsHeldAboveSeam)
			}
			return (uncarried, declaration, declaringLevel)
		}

		/// The `@Sendable` function opened at `functionLevel` on a route to the case at `caseIndex`.
		private func sendableFunction(at functionLevel: Int, of caseIndex: Int) -> SeamSignature.Places.SendableFunctionOpened {
			if functionLevel != SeamSignature.Places.Answer.siteFunction, let opened = places.levels[functionLevel].opensSendableFunction {
				opened
			} else {
				// A `Sendable` wrapper the seam builds around the builder is a function of its own, which binds nothing.
				SeamSignature.Places.SendableFunctionOpened(property: sitePropertyOrPlaceholder(of: caseIndex), function: .other)
			}
		}

		private func sitePropertyOrPlaceholder(of caseIndex: Int) -> Property {
			places.levels[places.cases[caseIndex].ownerLevel].key.nextProperty ?? Property(label: "", typeDescription: .void(.tuple))
		}

		/// The labels any level on a route to the case at `caseIndex` declares: those of the representative route in the order
		/// it binds them, a label bound again moving to its later place, then those only other routes declare, in the order a
		/// walk of the routes meets them.
		public func labels(reaching caseIndex: Int) -> [String] {
			var labels = [String]()
			if let route = representativeRoute(of: caseIndex) {
				for level in route.levels {
					for declaration in places.declarationsBeforeAnyNextProperty(ofLevel: level) {
						let label = declaration.field.property.label
						labels.removeAll { $0 == label }
						labels.append(label)
					}
				}
			}
			var seen = Set(labels)
			for level in levelsReaching(caseIndex) {
				for declaration in places.declarationsBeforeAnyNextProperty(ofLevel: level) where seen.insert(declaration.field.property.label).inserted {
					labels.append(declaration.field.property.label)
				}
			}
			return labels
		}

		// MARK: Cycle re-entry

		// MARK: Declarations hidden by fields

		// MARK: Routes

		/// The route the case at `caseIndex` is named by where a diagnostic or a name made from a path names one place: its
		/// first place's in builder-label order (`Case.namingRoute`). `nil` only for a case no place reaches, which no
		/// computation makes.
		public func representativeRoute(of caseIndex: Int) -> Route? {
			let namingRoute = places.cases[caseIndex].namingRoute
			return namingRoute.isEmpty ? nil : Route(levels: namingRoute)
		}

		/// The properties from the seam's root to the hole's property along `route`, as `Hole.sitePath` spells them.
		public func sitePath(along route: Route) -> [Property] {
			var path = route.levels.flatMap { places.levels[$0].pathSegment }
			if let owner = route.levels.last, let property = places.levels[owner].key.nextProperty {
				path.append(property)
			}
			return path
		}

		/// The types from the seam, itself excluded, to the hole's owner along `route` (`Hole.typesToOwner`).
		public func typesToOwner(along route: Route) -> [SeamSignature.Hole.PathType] {
			route.levels.flatMap { places.levels[$0].pathTypes }
		}

		/// The properties the code declares from the root to the owner's level along `route`, each read on the edge it is
		/// declared on (`Hole.declaredSitePath` but the hole's own property).
		public func declaredPathToOwner(along route: Route) -> [SeamSignature.Hole.DeclaredProperty] {
			var path = [SeamSignature.Hole.DeclaredProperty]()
			for (parent, level) in zip(route.levels, route.levels.dropFirst()) {
				guard let parentPosition = places.levels[level].parents.firstIndex(of: parent) else { continue }
				path += places.levels[level].declaredSegmentByParent[parentPosition]
			}
			return path
		}

		/// The stack the owner of a place at the end of `route` is built with, innermost first (`Hole.fillPropertyStack` and
		/// `fillConcreteTypeStack`, zipped): each property on the way up to the seam's root or to the nearest fill, a lazily
		/// instantiated one preceded by its instance, then that fill's base stack.
		public func stack(along route: Route) -> [SeamSignature.Places.StackEntry] {
			var entries = [SeamSignature.Places.StackEntry]()
			for (parent, level) in zip(route.levels, route.levels.dropFirst()).reversed() {
				guard let builtType = places.levels[level].key.builtType else {
					return entries + places.levels[level].fillBaseStack
				}
				guard let property = places.levels[parent].key.nextProperty else { continue }
				entries += Self.entries(of: property, builtAs: builtType)
			}
			// A case's route starts at the seam's root, which builds the seam, so no fill's base stack ends it there.
			return entries
		}

		/// The entries `property`, built for `concreteType`, puts on the stack, innermost first: where it is lazily
		/// instantiated, its instance first and then the wrapper, as `Scope.createScopeGenerator` stacks them.
		static func entries(of property: Property, builtAs concreteType: TypeDescription) -> [SeamSignature.Places.StackEntry] {
			var entries = [SeamSignature.Places.StackEntry]()
			if let instance = property.asLazilyInstantiatedInstanceProperty {
				entries.append(SeamSignature.Places.StackEntry(property: instance, concreteType: concreteType))
			}
			entries.append(SeamSignature.Places.StackEntry(property: property, concreteType: concreteType))
			return entries
		}

		/// The levels on any route to the case at `caseIndex` in its family, in the order a walk up from the owner meets them.
		public func levelsReaching(_ caseIndex: Int) -> [Int] {
			let placeCase = places.cases[caseIndex]
			guard let start = startState(of: placeCase) else { return [] }
			struct Step: Hashable {
				let level: Int
				let state: RouteState
			}
			var levels = [Int]()
			var seenLevels = Set<Int>()
			var visited = Set<Step>()
			var toVisit = [Step(level: placeCase.ownerLevel, state: start)]
			while let step = toVisit.popLast() {
				guard visited.insert(step).inserted else { continue }
				if seenLevels.insert(step.level).inserted {
					levels.append(step.level)
				}
				for (parent, state) in transitions(from: step.level, state: step.state).reversed() {
					toVisit.append(Step(level: parent, state: state))
				}
			}
			return levels
		}

		// MARK: Private

		private let lastDeclarationIndexByLabel: [[String: Int]]
		/// Per level, whether some route from the seam's root reaches it with no level on it, the level included, opening a
		/// `@Sendable` function.
		private let plainReach: [Bool]
		/// Per level, whether some route from the seam's root reaches it with some level on it, the level included, opening one.
		private let openReach: [Bool]
		private var answerFold = Fold<AnswerKey, SeamSignature.Places.Answer>()

		/// What a walk up from a case's owner still requires of the rest of its route to keep it in the case's family.
		private enum Family: Hashable {
			/// A plain place: no level on the route may open a `@Sendable` function.
			case plainOnly
			/// A place of the `@Sendable` family that no function encloses yet: some level above must open one.
			case needsOpenAbove
			/// Any route will do.
			case any
		}

		private struct RouteState: Hashable {
			let family: Family
		}

		private struct AnswerKey: Hashable {
			let level: Int
			let label: String
			let state: RouteState
			/// Whether a `@Sendable` function lies between the level and the place.
			let crossed: Bool
		}

		private func startState(of placeCase: SeamSignature.Places.Case) -> RouteState? {
			let family: Family
			if !placeCase.isBuiltInSendableFunction {
				guard plainReach[placeCase.ownerLevel], !placeCase.siteOpensSendableFunction else { return nil }
				family = .plainOnly
			} else if placeCase.siteOpensSendableFunction {
				family = .any
			} else {
				guard openReach[placeCase.ownerLevel] else { return nil }
				family = .needsOpenAbove
			}
			let state = RouteState(family: family)
			return isValid(placeCase.ownerLevel, state) ? state : nil
		}

		/// Whether a route that ends its walk at `level`, in `state`, is of the case's family.
		private func isValid(_ level: Int, _ state: RouteState) -> Bool {
			switch state.family {
			case .plainOnly, .any:
				true
			case .needsOpenAbove:
				openReach[level]
			}
		}

		/// The parents a walk at `level` in `state` may go on to, each with the state there, in the order of `parents`.
		private func transitions(from level: Int, state: RouteState) -> [(parent: Int, state: RouteState)] {
			Self.familyParents(of: level, family: state.family, in: places.levels, plainReach: plainReach, openReach: openReach).map { ($0.parent, RouteState(family: $0.family)) }
		}

		/// The parents a walk at `level` with `family` may go on to in its family, each with the family there.
		private static func familyParents(of level: Int, family: Family, in levels: [SeamSignature.Places.Level], plainReach: [Bool], openReach: [Bool]) -> [(parent: Int, family: Family)] {
			let opens = levels[level].opensSendableFunction.isPresent
			let parents = levels[level].parents
			switch family {
			case .plainOnly:
				// Only levels a plain route reaches are asked about in this family, and none of them opens a `@Sendable` function:
				// `startState(of:)` and this filter keep to `plainReach`.
				return parents.filter { plainReach[$0] }.map { ($0, .plainOnly) }
			case .needsOpenAbove:
				if opens {
					return parents.map { ($0, .any) }
				}
				return parents.filter { openReach[$0] }.map { ($0, .needsOpenAbove) }
			case .any:
				return parents.map { ($0, .any) }
			}
		}

		private func directAnswers(of key: AnswerKey) -> [SeamSignature.Places.Answer]? {
			if let index = lastDeclarationIndexByLabel[key.level][key.label] {
				guard isValid(key.level, key.state) else { return [] }
				let declaration = places.declaration(level: key.level, declaration: index)
				guard declaration.isBoundBeforeNextProperty else { return [.uncarried(level: key.level, declaration: index)] }
				guard key.crossed else { return [.field(level: key.level, declaration: index)] }
				// A parameter of the seam is the caller's own, which a fill reads from its own scope.
				return declaration.isSeamParameter ? [.callersOwn] : [.boundOutsideSendableFunction(level: key.level, declaration: index, functionLevel: SeamSignature.Places.Answer.pendingFunction)]
			}
			if places.levels[key.level].parents.isEmpty {
				return isValid(key.level, key.state) ? [.callersOwn] : []
			}
			return nil
		}

		private func answerChildren(of key: AnswerKey) -> [(AnswerKey, (SeamSignature.Places.Answer) -> SeamSignature.Places.Answer?)] {
			let opens = places.levels[key.level].opensSendableFunction.isPresent
			let crossesHere = opens && !key.crossed
			return transitions(from: key.level, state: key.state).map { parent, state in
				let level = key.level
				return (AnswerKey(level: parent, label: key.label, state: state, crossed: key.crossed || opens), { answer in
					crossesHere ? answer.crossingFunction(at: level) : answer
				})
			}
		}

		/// Which levels some route reaches in plain code, and which some route reaches inside a `@Sendable` function: a fixed
		/// point over the parents, since the graph can hold a cycle.
		private static func reaches(of levels: [SeamSignature.Places.Level]) -> (plain: [Bool], open: [Bool]) {
			var plain = [Bool](repeating: false, count: levels.count)
			var open = [Bool](repeating: false, count: levels.count)
			var children = [[Int]](repeating: [], count: levels.count)
			for (index, level) in levels.enumerated() {
				for parent in level.parents {
					children[parent].append(index)
				}
			}
			var toVisit = [Int]()
			for (index, level) in levels.enumerated() where level.parents.isEmpty {
				let opens = level.opensSendableFunction.isPresent
				plain[index] = !opens
				open[index] = opens
				toVisit.append(index)
			}
			while let level = toVisit.popLast() {
				for child in children[level] {
					let opens = levels[child].opensSendableFunction.isPresent
					let reachesPlain = plain[child] || plain[level] && !opens
					let reachesOpen = open[child] || open[level] || opens && (plain[level] || open[level])
					guard reachesPlain != plain[child] || reachesOpen != open[child] else { continue }
					plain[child] = reachesPlain
					open[child] = reachesOpen
					toVisit.append(child)
				}
			}
			return (plain, open)
		}
	}
}

extension SeamSignature.Places.Answer {
	/// A placeholder for the function a walk crosses further down, which the level that opens it fills in.
	fileprivate static let pendingFunction = -2

	fileprivate var isBoundOutsideSendableFunction: Bool {
		if case .boundOutsideSendableFunction = self {
			true
		} else {
			false
		}
	}

	/// The answer with the function a walk crosses at `level` filled in, where it is still pending.
	fileprivate func crossingFunction(at level: Int) -> Self {
		guard case let .boundOutsideSendableFunction(declarationLevel, declaration, functionLevel) = self, functionLevel == Self.pendingFunction else { return self }
		return .boundOutsideSendableFunction(level: declarationLevel, declaration: declaration, functionLevel: level)
	}
}

extension Optional {
	fileprivate var isPresent: Bool {
		self != nil
	}
}

/// A memoized fold up a graph that can hold a cycle: each key's value is its own answer, or the union of its children's,
/// each transformed, in children order, with no element twice. A transform that gives `nil` drops the element: the route
/// it stands for is none a tree builds.
///
/// A key met again while it is still being walked gives nothing at first; every key whose value took from such a key is
/// then computed again, in the order the walk finished them, until none grows, so each value is the union over every
/// route, as a value computed from a finite graph of routes must be. It holds its memo as long as its owner does.
private struct Fold<Key: Hashable, Element: Hashable> {
	private var memo = [Key: [Element]]()

	mutating func value(
		of start: Key,
		direct: (Key) -> [Element]?,
		children: (Key) -> [(Key, (Element) -> Element?)],
	) -> [Element] {
		if let known = memo[start] {
			return known
		}
		var onStack = Set<Key>()
		var provisional = [Key]()
		var provisionalSet = Set<Key>()
		var childrenByKey = [Key: [(Key, (Element) -> Element?)]]()
		var stack = [(key: start, isExpanded: false)]
		while let (key, isExpanded) = stack.popLast() {
			if isExpanded {
				let keyChildren = childrenByKey[key] ?? []
				var isPartial = false
				memo[key] = Self.union(of: keyChildren, in: memo) { child in
					if onStack.contains(child) {
						isPartial = true
					} else if provisionalSet.contains(child) {
						isPartial = true
					}
				}
				onStack.remove(key)
				if isPartial {
					provisional.append(key)
					provisionalSet.insert(key)
				}
				continue
			}
			guard memo[key] == nil, !onStack.contains(key) else { continue }
			if let value = direct(key) {
				memo[key] = value
				continue
			}
			let keyChildren = children(key)
			childrenByKey[key] = keyChildren
			onStack.insert(key)
			stack.append((key, true))
			for (child, _) in keyChildren.reversed() where memo[child] == nil && !onStack.contains(child) {
				stack.append((child, false))
			}
		}
		// The keys of a cycle grow together until none does.
		var grew = !provisional.isEmpty
		while grew {
			grew = false
			for key in provisional {
				let value = Self.union(of: childrenByKey[key] ?? [], in: memo) { _ in }
				if value.count != memo[key]?.count {
					memo[key] = value
					grew = true
				}
			}
		}
		return memo[start] ?? []
	}

	private static func union(of children: [(Key, (Element) -> Element?)], in memo: [Key: [Element]], noting: (Key) -> Void) -> [Element] {
		var elements = [Element]()
		var seen = Set<Element>()
		for (child, transform) in children {
			noting(child)
			for element in memo[child] ?? [] {
				guard let transformed = transform(element) else { continue }
				if seen.insert(transformed).inserted {
					elements.append(transformed)
				}
			}
		}
		return elements
	}
}
