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

/// The parameters of the functions lazy cycles close on, read from the per-type facts alone: for each place the tree
/// builds such a function, the labels it takes in the order its body first receives them (`CycleParameter`), and the
/// labels no one parameter can pass (`UnpassableCycleLabel`).
struct TypeFactsCycleFunctionParameters {
	/// A declaration where the tree builds its function: the declaration, beneath the declarations of its component
	/// that are being built above it, outermost first. A call of one of those closes a cycle on it, so the declaration's
	/// body ends there, and two places of one declaration beneath other such declarations have other bodies.
	struct Place: Hashable {
		let declaration: DeclarationID
		let componentMembersAbove: [DeclarationID]
	}

	/// One parameter of a place's function.
	struct Parameter: Hashable {
		/// The property the parameter binds (`CycleParameter.property`).
		let property: Property
		/// The declaration of the label between the function and a call that closes a cycle on it that precedes the
		/// others in source order (`CycleParameter.redeclaration`).
		let redeclaration: CycleParameter.Redeclaration
		/// Whether that declaration is a property its type forwards.
		let isForwarded: Bool
	}

	/// A label no one parameter can pass at one place of a function: the forms the function's body receives of it, in
	/// property order, and the declaration of it between the function and a call that closes a cycle on it that precedes
	/// the others in source order (`CycleParameter.Redeclaration.preceding(_:)`).
	struct UnpassableLabel {
		let place: Place
		let label: String
		let forms: [Property]
		let redeclaration: CycleParameter.Redeclaration
	}

	/// Every place of a declaration on a cycle, in the order a walk from the root first meets each, with its function's
	/// parameters; empty for a world where no function a cycle closes on can take one
	/// (`TypeFactsGraph.mayPassCycleFunctionParameter(in:)`).
	let places: [(place: Place, parameters: [Parameter])]
	/// The labels no one parameter can pass, each at a place of its function, in the order a walk from the root first
	/// meets the places, then in label order.
	let unpassableLabels: [UnpassableLabel]
	/// For each place whose function takes a parameter, each call in its body that closes a cycle on it, in the order the
	/// body's walk meets them, each once with what it passes.
	let closingCallsByPlace: [Place: [ClosingCall]]

	/// A call that closes a cycle on a place's function, with what it passes each of the function's parameters.
	struct ClosingCall: Hashable {
		/// The declaration the call builds again.
		let closer: DeclarationID
		/// For each parameter, in the function's order, the declaration of its label nearest the call between the function
		/// and the call, which the call passes, or `nil` where none is, and the call passes the function's own parameter.
		let passed: [PassedDeclaration]
	}

	/// What a closing call passes one parameter.
	struct PassedDeclaration: Hashable {
		let label: String
		let declaration: CycleParameter.Redeclaration?
	}

	/// For each declaration, the group of declarations whose functions can close on one another: its strongly connected
	/// component joined with those of the other declarations of its cycle identity (`TypeFactsWorld.cycle(of:)`), or -1
	/// for a declaration on no cycle that has no such twin. A place's `componentMembersAbove` are of its group.
	let cycleGroups: [Int32]
	/// For each declaration of a group, the cycle identities of the declarations a call beneath it can build
	/// (`TypeFactsGraph.closableCycles(cycleGroups:)`): a member of its group above it that none of them shares is closed on
	/// by no call beneath it, so it is no part of a place.
	let closableCycles: ClosableCycles
	/// Which members above it each place keeps (`Place.componentMembersAbove`).
	let placeMembers: TypeFactsCyclePlaceMembers

	/// Each declaration's closable cycle identities as bits, one bit for each identity of the declarations of its group, so
	/// that joining two declarations' identities copies a few words. A declaration's calls can close on no member of another
	/// group, so each group has its own bits and words: separate cycles add up, and a declaration of no group has none.
	struct ClosableCycles {
		/// The closable identities of each of `declarations`, none of any at first. `cycleGroups` gives each declaration's group,
		/// and `cycle` its cycle identity. `groupsJoinedByTwins` are the groups of more than one component.
		init(of declarations: DeclarationsBeneath, cycleGroups: [Int32], groupsJoinedByTwins: Set<Int32>, cycle: (Int32) -> CycleID) {
			var bitByIdentity = [Identity: Int]()
			var bitCountByGroup = [Int32: Int]()
			bits = declarations.declarations.map { declaration in
				let group = cycleGroups[Int(declaration)]
				guard group >= 0 else { return -1 }
				let identity = Identity(group: group, cycle: cycle(declaration))
				if let bit = bitByIdentity[identity] {
					return bit
				} else {
					let bit = bitCountByGroup[group, default: 0]
					bitByIdentity[identity] = bit
					bitCountByGroup[group] = bit + 1
					return bit
				}
			}
			var wordCount = 0
			firstWords = declarations.declarations.map { declaration in
				let firstWord = wordCount
				wordCount += (bitCountByGroup[cycleGroups[Int(declaration)], default: 0] + 63) / 64
				return firstWord
			}
			self.declarations = declarations
			self.cycleGroups = cycleGroups
			self.groupsJoinedByTwins = groupsJoinedByTwins
			self.bitByIdentity = bitByIdentity
			words = [UInt64](repeating: 0, count: wordCount)
			GenerationWork.record(wordCount, by: .sizingClosableCycles)
		}

		/// No identities, of no declaration.
		init() {
			self.init(of: DeclarationsBeneath(count: 0), cycleGroups: [], groupsJoinedByTwins: [], cycle: { $0 })
		}

		/// Adds `cycle` to what `declaration`, of a group, can close on, where its group holds that identity: one outside the
		/// group is closed on by no call beneath a member.
		mutating func insert(_ cycle: CycleID, of declaration: Int32) {
			guard let bit = bitByIdentity[Identity(group: cycleGroups[Int(declaration)], cycle: cycle)] else { return }
			words[firstWords[declarations.index(of: declaration)] + bit / 64] |= 1 << UInt64(bit % 64)
		}

		/// Whether `declaration`, of a group, can close on its own cycle identity.
		func containsOwnCycle(of declaration: Int32) -> Bool {
			containsCycle(of: declaration, beneath: declaration)
		}

		/// Whether `declaration`, of a group, can close on the cycle identity of `member`, of the same group.
		func containsCycle(of member: Int32, beneath declaration: Int32) -> Bool {
			let bit = bits[declarations.index(of: member)]
			return words[firstWords[declarations.index(of: declaration)] + bit / 64] & (1 << UInt64(bit % 64)) != 0
		}

		/// The groups that twins join from several components.
		let groupsJoinedByTwins: Set<Int32>

		/// The identities that any of some declarations of one group can close on.
		struct UnionOfOneGroup {
			/// `nil` for no declarations.
			init?(of declarations: [Int32], in closableCycles: ClosableCycles) {
				guard let first = declarations.first else { return nil }
				self.closableCycles = closableCycles
				words = Array(closableCycles.words(of: first))
				for declaration in declarations.dropFirst() {
					formUnion(declaration)
				}
			}

			/// Whether one of the declarations can close on the cycle identity of `member`, of their group.
			func containsCycle(of member: Int32) -> Bool {
				let bit = closableCycles.bits[closableCycles.declarations.index(of: member)]
				return words[bit / 64] & (1 << UInt64(bit % 64)) != 0
			}

			/// Adds what `declaration`, of the group, can close on.
			mutating func formUnion(_ declaration: Int32) {
				for (index, word) in closableCycles.words(of: declaration).enumerated() {
					words[index] |= word
				}
			}

			private let closableCycles: ClosableCycles
			private var words: [UInt64]
		}

		private func words(of declaration: Int32) -> ArraySlice<UInt64> {
			let index = declarations.index(of: declaration)
			let next = index + 1
			return words[firstWords[index]..<(next < firstWords.count ? firstWords[next] : words.count)]
		}

		/// A cycle identity among those of one group. Two groups can hold one identity, which compares by class: twins that
		/// spell a protocol with `any` are a group apart from the cycle that spells it without.
		private struct Identity: Hashable {
			let group: Int32
			let cycle: CycleID
		}

		private let declarations: DeclarationsBeneath
		private let cycleGroups: [Int32]
		private let bitByIdentity: [Identity: Int]
		/// The bit of each declaration's own identity in its group, or -1 for a declaration of no group.
		private let bits: [Int]
		/// Where each declaration's words begin: as many words as its group's identities take.
		private let firstWords: [Int]
		private var words: [UInt64]
	}

	/// The declarations of a graph that a walk reads: all of them, or those beneath one, which are numbered anew so that a
	/// table of them holds no row for the others.
	struct DeclarationsBeneath {
		/// Every declaration of a graph of `count`, each at its own index.
		init(count: Int) {
			declarations = Array(0..<Int32(count))
			indexByDeclaration = nil
		}

		/// `root` and every declaration beneath it, `root` first.
		init(root: Int32, in graph: OrderedGraph<some Any>) {
			var declarations = [root]
			var indexByDeclaration = [root: 0]
			var next = 0
			while next < declarations.count {
				for child in graph.edges(from: Int(declarations[next])) where indexByDeclaration[child] == nil {
					indexByDeclaration[child] = declarations.count
					declarations.append(child)
				}
				next += 1
			}
			self.declarations = declarations
			self.indexByDeclaration = indexByDeclaration
		}

		let declarations: [Int32]

		/// Where a table of the declarations holds `declaration`, one of them.
		func index(of declaration: Int32) -> Int {
			indexByDeclaration?[declaration] ?? Int(declaration)
		}

		/// Each declaration's index, `nil` where that is the declaration's own number.
		private let indexByDeclaration: [Int32: Int]?
	}
}

extension TypeFactsGraph {
	typealias CyclePlace = TypeFactsCycleFunctionParameters.Place

	/// A visit of the walk that finds the places: a declaration's place, with the members above it of each group joined by
	/// twins that the declaration, itself no member, leads back into.
	private struct CycleVisit: Hashable {
		let declaration: Int32
		let membersAbove: TypeFactsCyclePlaceMembers.ListID
		let membersOfOtherGroupsAbove: [Int32]
	}

	/// What a walk of one function's body has met of the labels its component declares.
	private struct BodyReceives {
		var formsByLabel = [String: Set<Property>]()
		var requiredForms = Set<Property>()
		var labelsDeclaredBeforeACloser = [String: CycleParameter.Redeclaration]()

		/// Receives `property` beneath the forms `hidden` declares, unless they hide it (`hides`).
		mutating func receive(_ property: Property, isRequired: Bool, beneath hidden: Set<Property>, hides: (Set<Property>, Property, Bool) -> Bool) {
			guard !hides(hidden, property, isRequired) else { return }
			formsByLabel[property.label, default: []].insert(property)
			if isRequired {
				requiredForms.insert(property)
			}
		}
	}

	/// A call in a function's body that closes a cycle on another function, by that function's place, with the forms
	/// declared above the call that hide a receive.
	private struct ClosedOnReceive: Hashable {
		let closedOn: CyclePlace
		let hidden: Set<Property>
	}

	/// The states a walk of one function's body visits, each once: a declaration with the members of its component above
	/// it, which decide where a call closes a cycle, and the forms declared above it that hide a receive, which decide what
	/// it receives. The labels declared above a state are no part of it: they differ from path to path, and keeping them
	/// apart made the walk visit every path. They are merged over the parents after the walk instead, which gives every
	/// path's own, since the paths through a state go on alike beneath it.
	private struct BodyWalk {
		struct State: Hashable {
			let declaration: Int32
			let membersAbove: TypeFactsCyclePlaceMembers.ListID
			let hidden: Set<Property>
		}

		var indexByState = [State: Int]()
		/// Each state's declaration, by the order the walk first meets the state.
		var declarations = [Int32]()
		/// The states each state is met beneath.
		var parents = [Set<Int>]()
		/// The states in the order the walk leaves them: each after every state beneath it.
		var finishingOrder = [Int]()
		/// Each call that closes a cycle on the function, with the state it is met beneath, in the order the walk meets it.
		var closers = [(closer: Int32, state: Int)]()
	}

	/// The parameters of each function a cycle closes on, and the labels no one parameter can pass: the one fold both the
	/// parameters and the unpassable labels' diagnostics (`unpassableCycleLabelValues(of:)`) read.
	///
	/// A function's body is its declaration's tree down to each call that closes a cycle on a declaration being built
	/// above the call. Such a call hands the closed-on function its parameters, so it receives, of a label, the one
	/// parameter that function takes for it: the functions' parameters are solved together, to a fixed point, as the
	/// tree's are.
	///
	/// - Parameter root: The declaration the walk starts from, whose tree's declarations alone are read, where the graph joins
	///   the worlds of several roots: the work grows with that tree, never with the graph. Its caller asks once for the graph
	///   whether any function can take a parameter (`mayPassCycleFunctionParameter(in:)`), and calls this only where one can.
	///   `nil` for the one world of a graph, which starts from its root.
	func cycleFunctionParameters(in cycleFacts: TypeFactsCycleFacts, beneath root: Int32? = nil) -> TypeFactsCycleFunctionParameters {
		let read: TypeFactsCycleFunctionParameters.DeclarationsBeneath
		// Each declaration's immediate dominator, both by their index in `read`.
		let dominators: [Int]
		if let root {
			read = .init(root: root, in: graph)
			GenerationWork.record(read.declarations.count, by: .workingOutMockParameters)
			dominators = MockTreeNamesFromWorld.immediateDominators(count: read.declarations.count, root: 0, successors: read.declarations.map { declaration in
				graph.edges(from: Int(declaration)).map { read.index(of: $0) }
			})
		} else {
			read = .init(count: declarationCount)
			dominators = Self.immediateDominators(of: graph, followsEdge: { _ in true })
		}
		// Where no function can take a parameter no place is kept apart: the places are one per route into the groups.
		guard root != nil || mayPassCycleFunctionParameter(in: cycleFacts) else {
			return TypeFactsCycleFunctionParameters(places: [], unpassableLabels: [], closingCallsByPlace: [:], cycleGroups: cycleFacts.cycleGroups, closableCycles: closableCycles(of: read, cycleGroups: cycleFacts.cycleGroups, dominators: dominators), placeMembers: TypeFactsCyclePlaceMembers())
		}
		var ownReceives = [[(property: Property, isRequired: Bool)]]()
		var declaredLabels = [[String: CycleParameter.Redeclaration]]()
		// The forms each declaration provides to the scopes beneath it, as `ScopeGenerator.providedProperties` lists them.
		var declaredForms = [Set<Property>]()
		/// Whether a scope that provides `forms` hides a receive of `property` from the scopes above it, as the tree decides
		/// it (`ScopeGenerator.receives(children:…)`): it provides the property, the unwrapped form of an optional one, or,
		/// for a receive only if available, a form such a receive reads.
		func hides(_ forms: Set<Property>, _ property: Property, isRequired: Bool) -> Bool {
			forms.contains(property)
				|| (property.typeDescription.isOptional && forms.contains(property.asUnwrappedProperty))
				|| (!isRequired && property.formsReadByOnlyIfAvailableReceive.contains { forms.contains($0) })
		}
		var forwardedRedeclarations = Set<CycleParameter.Redeclaration>()
		for declaration in read.declarations {
			var declared = [String: CycleParameter.Redeclaration]()
			var forms = Set<Property>()
			let instantiable = graph.nodes[Int(declaration)].scope.instantiable
			let dependencies = graph.nodes[Int(declaration)].key.leaf == .none ? instantiable.dependencies : []
			// A declaration is noted at the dependency that declares its label, as the tree notes it.
			func declare(_ property: Property) {
				let dependency = dependencies.first { !$0.source.isReceived && $0.property.label == property.label }
				let redeclaration = CycleParameter.Redeclaration(
					property: dependency?.property ?? property,
					declaringType: instantiable.concreteInstantiable,
					declarationLocation: dependency?.declarationLocation,
				)
				declared[property.label] = declared[property.label].map { $0.preceding(redeclaration) } ?? redeclaration
				for declaredProperty in [property, redeclaration.property] {
					forms.insert(declaredProperty)
					if let instanceProperty = declaredProperty.asLazilyInstantiatedInstancePropertyOfDeclaredBinding {
						forms.insert(instanceProperty)
					}
				}
				if dependency?.source == .forwarded {
					forwardedRedeclarations.insert(redeclaration)
				}
			}
			for child in edges(from: declaration) {
				if let property = graph.nodes[Int(child)].property {
					declare(property)
				}
			}
			for dependency in dependencies {
				switch dependency.source {
				case .instantiated, .forwarded:
					declare(dependency.property)
				case .received, .aliased:
					break
				}
			}
			var receives = [(property: Property, isRequired: Bool)]()
			var aliasProperties = [Property]()
			for dependency in dependencies {
				switch dependency.source {
				case let .received(onlyIfAvailable):
					receives.append((dependency.property, !onlyIfAvailable))
				case let .aliased(fulfillingProperty, _, onlyIfAvailable):
					// An alias of a property its own type declares reads that declaration: it receives nothing.
					if !(onlyIfAvailable ? fulfillingProperty.formsReadByOnlyIfAvailableReceive : [fulfillingProperty]).contains(where: forms.contains) {
						receives.append((fulfillingProperty, !onlyIfAvailable))
					}
					// The alias declares its own label to the scopes beneath it.
					aliasProperties.append(dependency.property)
				case .instantiated, .forwarded:
					break
				}
			}
			for aliasProperty in aliasProperties {
				declare(aliasProperty)
			}
			ownReceives.append(receives)
			declaredLabels.append(declared)
			declaredForms.append(forms)
		}
		// The forms some receive reads, the only ones whose declaration above a receive can hide it (`hides`): a walk keeps
		// no other apart.
		var receivedForms = Set<Property>()
		for receives in ownReceives {
			for receive in receives {
				receivedForms.insert(receive.property)
				receivedForms.insert(receive.property.asUnwrappedProperty)
				receivedForms.formUnion(receive.property.formsReadByOnlyIfAvailableReceive)
			}
		}
		// A parameter passes a label that a receive reads, so the walk hands on the declarations of no other label. A loop whose
		// types each declare a label of their own would hand each of them past every type else.
		let receivedLabels = Set(ownReceives.lazy.flatMap(\.self).map(\.property.label))
		declaredLabels = declaredLabels.map { $0.filter { receivedLabels.contains($0.key) } }
		func closes(_ declaration: Int32, on other: Int32) -> Bool {
			closesCycle(declaration, on: other)
		}
		func reenters(_ child: Int32, in path: [Int32]) -> Bool {
			reentersFill(child, in: path, closesOn: { closes(child, on: $0) })
		}
		let cycleGroups = cycleFacts.cycleGroups
		let closableCycles = closableCycles(of: read, cycleGroups: cycleGroups, dominators: dominators)
		var placeMembers = TypeFactsCyclePlaceMembers(of: read, cycleGroups: cycleGroups, closableCycles: closableCycles, in: self)
		var mergedLabelCount = 0
		defer { GenerationWork.record(mergedLabelCount, by: .mergingLabelsOfLoopBodies) }
		/// `redeclarations` with those of `others`, each label keeping the declaration that comes first in source order.
		func merging(_ redeclarations: [String: CycleParameter.Redeclaration], _ others: [String: CycleParameter.Redeclaration]) -> [String: CycleParameter.Redeclaration] {
			mergedLabelCount += others.count
			return redeclarations.merging(others) { $0.preceding($1) }
		}
		// Every place of a declaration on a cycle, in the order a walk from the root first meets each.
		var places = [CyclePlace]()
		var membersAbovePlaces = [TypeFactsCyclePlaceMembers.ListID]()
		var visitedPlaces = Set<CycleVisit>()
		// What lies beneath a declaration depends on the members above it of a group it leads back into, too. Only twins'
		// components lie so: the members of a component have none but members between them.
		let entriesOfJoinedGroups = entriesOfGroupsJoinedByTwins(closableCycles.groupsJoinedByTwins, cycleGroups: cycleGroups)
		var visits = Set<CycleVisit>()
		// An explicit stack keeps the recursive order (a place before the places beneath it, children in edge order), so a
		// deep tree takes no frame per level. `visitPath` holds the declaration of each frame, outermost first.
		var visitPath = [Int32]()
		var visitFrames = [(declaration: Int32, membersAbove: TypeFactsCyclePlaceMembers.ListID, children: ArraySlice<Int32>)]()
		func enterVisit(_ declaration: Int32, membersAbove: TypeFactsCyclePlaceMembers.ListID) {
			let entriesBeneath = entriesOfJoinedGroups.isEmpty ? [:] : entriesOfJoinedGroups[Int(graph.componentByNode[Int(declaration)])]
			let membersOfOtherGroupsAbove = entriesBeneath.isEmpty ? [] : entriesBeneath.keys.sorted().filter { $0 != cycleGroups[Int(declaration)] }.flatMap { group in
				self.componentMembers(ofGroup: group, closableBeneath: entriesBeneath[group] ?? [], in: visitPath, cycleGroups: cycleGroups, closableCycles: closableCycles)
			}
			guard visits.insert(CycleVisit(declaration: declaration, membersAbove: membersAbove, membersOfOtherGroupsAbove: membersOfOtherGroupsAbove)).inserted else { return }
			// A declaration no call beneath it can build again has no function a cycle closes on: its body hands nothing to
			// one above it that the body of that one's own place does not walk.
			if cycleGroups[Int(declaration)] >= 0, closableCycles.containsOwnCycle(of: declaration), visitedPlaces.insert(CycleVisit(declaration: declaration, membersAbove: membersAbove, membersOfOtherGroupsAbove: [])).inserted {
				places.append(CyclePlace(declaration: declaration, componentMembersAbove: placeMembers.members(of: membersAbove)))
				membersAbovePlaces.append(membersAbove)
			}
			visitFrames.append((declaration, membersAbove, edges(from: declaration)))
			visitPath.append(declaration)
		}
		for start in root.map({ [$0] }) ?? graph.rootNodes.map(Int32.init) {
			enterVisit(start, membersAbove: placeMembers.list(of: start, on: [], in: self))
			while let frame = visitFrames.last {
				guard let child = frame.children.first else {
					visitFrames.removeLast()
					visitPath.removeLast()
					continue
				}
				visitFrames[visitFrames.count - 1].children = frame.children.dropFirst()
				if !isBuiltAbove(child, on: visitPath, cycleGroups: cycleGroups) {
					enterVisit(child, membersAbove: placeMembers.list(of: child, calledBy: frame.declaration, keeping: frame.membersAbove, on: visitPath, in: self))
				}
			}
		}
		GenerationWork.record(visits.count, by: .walkingCycleFunctionBodies)

		var parameters = [CyclePlace: [String: (property: Property, passedForms: Set<Property>, requiredForms: Set<Property>)]]()
		// The labels declared between each place's function and a call that closes a cycle on it, with those of every
		// function whose body holds such a call: where that function is called beneath a declaration, so is the call.
		var labelsDeclaredBeforeACloser = [CyclePlace: [String: CycleParameter.Redeclaration]]()
		var redeclarationsOfParameters = [CyclePlace: [String: CycleParameter.Redeclaration]]()
		var unpassableByDeclaration = [Int32: Set<String>]()
		var unpassableLabels = [TypeFactsCycleFunctionParameters.UnpassableLabel]()
		// Each place's body, walked once: what a pass hands down the calls that close a cycle changes only what those calls
		// receive, never the body's states, so the walk, the labels declared before its closers and its own receives are
		// found once, and each pass only hands the closed-on functions' parameters to the frames that call them.
		var walksByPlace = [CyclePlace: BodyWalk]()
		// Each place's own body, by the place's index in `places`: what it receives of its own declarations.
		var ownBodies = [BodyReceives]()
		// Each call in a place's body that closes a cycle on another function, by that function's place, with the forms
		// declared above the call that hide a receive: each distinct one once, in the order the walk first meets it.
		var closedOnReceivesOfPlaces = [[(closedOn: CyclePlace, hidden: Set<Property>)]]()
		// The functions above each place's own that a call in its body closes on, which are called again wherever it is.
		var closedOnPlacesOfPlaces = [Set<CyclePlace>]()
		// What a library type's call hands each fill of its own, by the fill's edge, found where a walk first enters the fill: it
		// grows with the fields of the places filled inside the loops, once each.
		var formsHandedToFills = [Int: Set<Property>]()
		/// The forms that a call at `edge` hands a fill, which the fill so doesn't receive of the function around the call: each
		/// value of its own that the called library type hands the place on every way to it.
		func formsHandedToFill(at edge: Int, before lastEdge: Int) -> Set<Property> {
			if let known = formsHandedToFills[edge] {
				return known
			} else {
				let call = Self.source(ofEdge: edge, in: graph)
				let scope = graph.nodes[call].scope
				let hole = scope.hole(ofFillBeforeLast: lastEdge - edge)
				let forms = hole.map { ScopeGenerator.fieldForms(of: $0.fields, boundLabels: $0.labelsOfOwnValuesOnEveryWay).intersection(receivedForms) } ?? []
				GenerationWork.record(1 + (hole?.fields.count ?? 0), by: .walkingCycleFunctionBodies)
				formsHandedToFills[edge] = forms
				return forms
			}
		}
		for (place, membersAbovePlace) in zip(places, membersAbovePlaces) {
			var body = BodyReceives()
			var closedOnPlaces = Set<CyclePlace>()
			var closedOnReceives = [(closedOn: CyclePlace, hidden: Set<Property>)]()
			var seenClosedOnReceives = Set<ClosedOnReceive>()
			// The body's walk visits each state once (`BodyWalk`); the labels declared above a state, which differ from path to
			// path, are merged over the paths after the walk, so they keep no path apart.
			var walk = BodyWalk()
			// An explicit stack keeps the recursive order, so a deep body takes no frame per level. `walkPath` holds the
			// component members above the place, then the declaration of each frame, outermost first.
			var walkPath = place.componentMembersAbove
			let placesAbove = place.componentMembersAbove.enumerated().map { position, member in
				CyclePlace(declaration: member, componentMembersAbove: placeMembers.members(above: member, on: place.componentMembersAbove[..<position], in: self))
			}
			var walkFrames = [(state: Int, declaration: Int32, membersAbove: TypeFactsCyclePlaceMembers.ListID, hiddenBeneath: Set<Property>, children: ArraySlice<Int32>)]()
			func enterWalk(_ declaration: Int32, membersAbove: TypeFactsCyclePlaceMembers.ListID, hidden: Set<Property>, from parent: Int?) {
				let key = BodyWalk.State(declaration: declaration, membersAbove: membersAbove, hidden: hidden)
				if let state = walk.indexByState[key] {
					if let parent {
						walk.parents[state].insert(parent)
					}
					return
				}
				let state = walk.declarations.count
				walk.indexByState[key] = state
				walk.declarations.append(declaration)
				walk.parents.append(parent.map { [$0] } ?? [])
				for ownReceive in ownReceives[read.index(of: declaration)] {
					body.receive(ownReceive.property, isRequired: ownReceive.isRequired, beneath: hidden, hides: hides)
				}
				walkFrames.append((state, declaration, membersAbove, hidden.union(declaredForms[read.index(of: declaration)]).intersection(receivedForms), edges(from: declaration)))
				walkPath.append(declaration)
			}
			enterWalk(place.declaration, membersAbove: membersAbovePlace, hidden: [], from: nil)
			while let frame = walkFrames.last {
				guard let child = frame.children.first else {
					walk.finishingOrder.append(frame.state)
					walkFrames.removeLast()
					walkPath.removeLast()
					continue
				}
				walkFrames[walkFrames.count - 1].children = frame.children.dropFirst()
				let pathBeneath = walkPath
				if reenters(child, in: pathBeneath) {
					continue
				} else if closes(child, on: place.declaration) {
					walk.closers.append((closer: child, state: frame.state))
				} else if let position = pathBeneath.firstIndex(where: { closes(child, on: $0) }) {
					// A call that closes a cycle on another function hands it its parameters.
					let closedOn = if position < place.componentMembersAbove.count {
						placesAbove[position]
					} else {
						CyclePlace(declaration: pathBeneath[position], componentMembersAbove: placeMembers.members(of: walkFrames[position - place.componentMembersAbove.count].membersAbove))
					}
					// Only a function above this one is called again wherever this one is: one built inside this
					// function's body is called beneath this function's own declarations alone.
					if position < place.componentMembersAbove.count {
						closedOnPlaces.insert(closedOn)
					}
					// The closing scope receives what the function's body receives under each parameter's label, which each
					// pass hands it.
					if seenClosedOnReceives.insert(ClosedOnReceive(closedOn: closedOn, hidden: frame.hiddenBeneath)).inserted {
						closedOnReceives.append((closedOn, frame.hiddenBeneath))
					}
				} else {
					let handed = graph.nodes[Int(child)].key.isFill ? formsHandedToFill(at: frame.children.startIndex, before: frame.children.endIndex - 1) : []
					enterWalk(child, membersAbove: placeMembers.list(of: child, calledBy: frame.declaration, keeping: frame.membersAbove, on: pathBeneath, in: self), hidden: frame.hiddenBeneath.union(handed), from: frame.state)
				}
			}
			GenerationWork.record(walk.declarations.count, by: .walkingCycleFunctionBodies)
			// The labels declared beneath each state, over every path to it: each state's parents finish after it, so the
			// reversed finishing order meets every parent before its children.
			var declaredBeneath = [[String: CycleParameter.Redeclaration]](repeating: [:], count: walk.declarations.count)
			for state in walk.finishingOrder.reversed() {
				var declaredAbove = [String: CycleParameter.Redeclaration]()
				for parent in walk.parents[state] {
					declaredAbove = merging(declaredAbove, declaredBeneath[parent])
				}
				let declaration = walk.declarations[state]
				declaredBeneath[state] = declaration == place.declaration ? declaredAbove : merging(declaredAbove, declaredLabels[read.index(of: declaration)])
			}
			for (_, state) in walk.closers {
				body.labelsDeclaredBeforeACloser = merging(body.labelsDeclaredBeforeACloser, declaredBeneath[state])
			}
			walksByPlace[place] = walk
			ownBodies.append(body)
			closedOnReceivesOfPlaces.append(closedOnReceives)
			closedOnPlacesOfPlaces.append(closedOnPlaces)
		}
		// Each pass hands what the last found down the calls that close a cycle, until a pass changes nothing.
		for _ in 0...(places.count * 4) {
			var changed = false
			unpassableByDeclaration = [:]
			unpassableLabels = []
			for (index, place) in places.enumerated() {
				var body = ownBodies[index]
				for (closedOn, hidden) in closedOnReceivesOfPlaces[index] {
					for parameter in parameters[closedOn, default: [:]].values {
						for form in parameter.passedForms.union(parameter.requiredForms) {
							body.receive(form, isRequired: parameter.requiredForms.contains(form), beneath: hidden, hides: hides)
						}
					}
				}
				let declaredBeforeACloser = merging(body.labelsDeclaredBeforeACloser, labelsDeclaredBeforeACloser[place, default: [:]])
				for closedOn in closedOnPlacesOfPlaces[index] {
					let handedOn = merging(labelsDeclaredBeforeACloser[closedOn, default: [:]], declaredBeforeACloser)
					if handedOn != labelsDeclaredBeforeACloser[closedOn, default: [:]] {
						labelsDeclaredBeforeACloser[closedOn] = handedOn
						changed = true
					}
				}
				redeclarationsOfParameters[place] = declaredBeforeACloser
				// The function's own label is no parameter, nor is a label its type declares or forwards itself, as in the tree.
				let ownLabels = Set(declaredLabels[read.index(of: place.declaration)].keys).union([graph.nodes[Int(place.declaration)].property?.label].compactMap(\.self))
				for (label, redeclaration) in declaredBeforeACloser.sorted(by: { $0.key < $1.key }) where !ownLabels.contains(label) {
					guard let forms = body.formsByLabel[label] else { continue }
					let requiredForms = body.requiredForms.intersection(forms)
					if let (property, passedForms) = CycleParameter.property(passing: forms, requiredForms: requiredForms) {
						let previous = parameters[place, default: [:]][label]
						if previous?.property != property || previous?.passedForms != passedForms || previous?.requiredForms != requiredForms {
							parameters[place, default: [:]][label] = (property, passedForms, requiredForms)
							changed = true
						}
					} else {
						unpassableByDeclaration[place.declaration, default: []].insert(label)
						unpassableLabels.append(.init(place: place, label: label, forms: forms.sorted(), redeclaration: redeclaration))
					}
				}
			}
			guard changed else { break }
		}
		let placesWithParameters: [(place: CyclePlace, parameters: [TypeFactsCycleFunctionParameters.Parameter])] = places.map { place in
			let taken = parameters[place, default: [:]].filter { !unpassableByDeclaration[place.declaration, default: []].contains($0.key) }
			// Only the labels the function takes are ordered, so the walk stops once each is met.
			let labelIDs = GenerationWork.taking(labelIDsByText, by: .orderingCycleParameters)
			let order = taken.isEmpty ? [] : parameterOrder(of: place.declaration, among: Set(taken.keys.compactMap { labelIDs.existingID(of: $0) }), in: cycleFacts)
			var orderedLabels = order.map { labelTexts[Int($0)] }
			orderedLabels.append(contentsOf: Set(taken.keys).subtracting(orderedLabels).sorted())
			return (place, orderedLabels.compactMap { label in
				guard let property = taken[label]?.property, let redeclaration = redeclarationsOfParameters[place]?[label] else { return nil }
				return TypeFactsCycleFunctionParameters.Parameter(property: property, redeclaration: redeclaration, isForwarded: forwardedRedeclarations.contains(redeclaration))
			})
		}
		// What each closing call passes: the declaration of each label nearest it on its path beneath the function, the
		// function's own declarations being no parameter's. The passes of the paths to each state are handed down the
		// body's states, parents before children, each distinct one once, so no path is walked.
		var closingCallsByPlace = [CyclePlace: [TypeFactsCycleFunctionParameters.ClosingCall]]()
		for (place, parameters) in placesWithParameters where !parameters.isEmpty {
			guard let walk = walksByPlace[place] else { continue }
			let labels = parameters.map(\.property.label)
			var passesBeneath = [[[CycleParameter.Redeclaration?]]](repeating: [], count: walk.declarations.count)
			for state in walk.finishingOrder.reversed() {
				let declaration = walk.declarations[state]
				guard declaration != place.declaration else {
					passesBeneath[state] = [labels.map { _ in nil }]
					continue
				}
				var passes = [[CycleParameter.Redeclaration?]]()
				var seen = Set<[CycleParameter.Redeclaration?]>()
				for parent in walk.parents[state].sorted() {
					for passAbove in passesBeneath[parent] {
						let pass = zip(labels, passAbove).map { label, declarationAbove in declaredLabels[read.index(of: declaration)][label] ?? declarationAbove }
						if seen.insert(pass).inserted {
							passes.append(pass)
						}
					}
				}
				passesBeneath[state] = passes
			}
			var closingCalls = [TypeFactsCycleFunctionParameters.ClosingCall]()
			for (closer, state) in walk.closers {
				for pass in passesBeneath[state] {
					let closingCall = TypeFactsCycleFunctionParameters.ClosingCall(closer: closer, passed: zip(labels, pass).map { TypeFactsCycleFunctionParameters.PassedDeclaration(label: $0, declaration: $1) })
					if !closingCalls.contains(closingCall) {
						closingCalls.append(closingCall)
					}
				}
			}
			closingCallsByPlace[place] = closingCalls
		}
		return TypeFactsCycleFunctionParameters(
			places: placesWithParameters,
			unpassableLabels: unpassableLabels,
			closingCallsByPlace: closingCallsByPlace,
			cycleGroups: cycleGroups,
			closableCycles: closableCycles,
			placeMembers: placeMembers,
		)
	}

	/// For each declaration of a group, the cycle identities of the declarations a call beneath it can build, and empty for
	/// every other declaration. A walk beneath a declaration stops at each call that builds again one of the declarations
	/// of its group that dominate it, which are above it on every path, so a search that stops there reaches every call a
	/// walk beneath it on any path reaches. It doesn't stop at a dominator of another group, which can have the identity of
	/// a declaration beneath, as where a fill of another module's mock builds a loop the mock builds too: no call beneath
	/// closes on it. One search per group member, each within what that member reaches: it grows with a group's members times
	/// the edges beneath them, never with the paths to them.
	///
	/// `dominators` are those of the declarations `read` from the world's root, by their index in it.
	private func closableCycles(of read: TypeFactsCycleFunctionParameters.DeclarationsBeneath, cycleGroups: [Int32], dominators: [Int]) -> TypeFactsCycleFunctionParameters.ClosableCycles {
		var closableCycles = TypeFactsCycleFunctionParameters.ClosableCycles(of: read, cycleGroups: cycleGroups, groupsJoinedByTwins: groupsJoinedByTwins(cycleGroups: cycleGroups), cycle: cycle(of:))
		for (index, declaration) in read.declarations.enumerated() where cycleGroups[Int(declaration)] >= 0 {
			var dominatingCycles = Set<CycleID>()
			var dominator = index
			while dominator >= 0 {
				if cycleGroups[Int(read.declarations[dominator])] == cycleGroups[Int(declaration)] {
					dominatingCycles.insert(cycle(of: read.declarations[dominator]))
				}
				dominator = dominators[dominator] == dominator ? -1 : dominators[dominator]
			}
			var isReached: Set<Int32> = [declaration]
			var declarationsToVisit = [declaration]
			while let node = declarationsToVisit.popLast() {
				for child in edges(from: node) {
					closableCycles.insert(cycle(of: child), of: declaration)
					if !dominatingCycles.contains(cycle(of: child)), isReached.insert(child).inserted {
						declarationsToVisit.append(child)
					}
				}
			}
		}
		return closableCycles
	}

	/// Whether a call of `declaration` closes a cycle on `other`, a declaration of its cycle identity being built above it:
	/// itself, or its twin, a value and a lazily instantiated wrapper of one label and type.
	func closesCycle(_ declaration: Int32, on other: Int32) -> Bool {
		declaration == other || cycle(of: declaration) == cycle(of: other)
	}

	/// Whether a call of `declaration` beneath `path` closes a cycle on a declaration of `path`, so that a walk of the places
	/// stops at it. Only a declaration of its own group is closed on (`TypeFactsCycleFunctionParameters.cycleGroups`): a type
	/// that a fill builds again has functions of its own beside those of the loop around the fill. A walk that stopped there
	/// would find them or not by which property of a type it follows first, since it meets what lies beneath the fill once.
	func isBuiltAbove(_ declaration: Int32, on path: [Int32], cycleGroups: [Int32]) -> Bool {
		path.contains { cycleGroups[Int($0)] == cycleGroups[Int(declaration)] && closesCycle(declaration, on: $0) }
	}

	/// The members of `declaration`'s group (`TypeFactsCycleFunctionParameters.cycleGroups`) on `path`, outermost first, that a
	/// call beneath it on any path can close on (`closableCycles`), with those such a member can close on in turn and each fill;
	/// none for a declaration in no group. They are every member its place keeps (`TypeFactsCyclePlaceMembers`) and, in a loop of
	/// several ways, more: those that lie only behind others. The members are read innermost first, so each kept member adds
	/// what lies above it.
	func componentMembers(of declaration: Int32, in path: some BidirectionalCollection<Int32>, cycleGroups: [Int32], closableCycles: TypeFactsCycleFunctionParameters.ClosableCycles) -> [Int32] {
		let group = cycleGroups[Int(declaration)]
		guard group >= 0 else { return [] }
		return componentMembers(ofGroup: group, closableBeneath: [declaration], in: path, cycleGroups: cycleGroups, closableCycles: closableCycles)
	}

	/// The members of `group` on `path`, outermost first, that a call beneath one of `declarations`, members of it, can
	/// close on, with those the places of these keep.
	private func componentMembers(ofGroup group: Int32, closableBeneath declarations: [Int32], in path: some BidirectionalCollection<Int32>, cycleGroups: [Int32], closableCycles: TypeFactsCycleFunctionParameters.ClosableCycles) -> [Int32] {
		// The declarations, then each kept member whose own closable identities count too.
		guard var closing = TypeFactsCycleFunctionParameters.ClosableCycles.UnionOfOneGroup(of: declarations, in: closableCycles) else { return [] }
		var kept = [Int32]()
		for member in path.reversed() where cycleGroups[Int(member)] == group {
			if closing.containsCycle(of: member) {
				kept.append(member)
				closing.formUnion(member)
			} else if graph.nodes[Int(member)].key.isFill {
				kept.append(member)
			}
		}
		return kept.reversed()
	}

	/// The groups that twins join from several components.
	private func groupsJoinedByTwins(cycleGroups: [Int32]) -> Set<Int32> {
		var componentByGroup = [Int32: Int32]()
		var joinedGroups = Set<Int32>()
		for (group, component) in zip(cycleGroups, graph.componentByNode) where group >= 0 {
			if let first = componentByGroup[group] {
				if first != component {
					joinedGroups.insert(group)
				}
			} else {
				componentByGroup[group] = component
			}
		}
		return joinedGroups
	}

	/// For each component, the members beneath it, of each of `joinedGroups`, those that twins join from several components, that
	/// a declaration outside the group builds: where a route enters the group again. Empty where twins join no group.
	private func entriesOfGroupsJoinedByTwins(_ joinedGroups: Set<Int32>, cycleGroups: [Int32]) -> [[Int32: [Int32]]] {
		guard !joinedGroups.isEmpty else { return [] }
		// A component is numbered after every one it leads to, along every edge but a re-entered fill.
		var entriesByComponent = [[Int32: Set<Int32>]](repeating: [:], count: Int(graph.componentByNode.max() ?? -1) + 1)
		for node in graph.nodes.indices.sorted(by: { (graph.componentByNode[$0], $0) < (graph.componentByNode[$1], $1) }) {
			let component = Int(graph.componentByNode[node])
			for target in edges(from: Int32(node)) where Int(graph.componentByNode[Int(target)]) < component {
				let group = cycleGroups[Int(target)]
				var entries = entriesByComponent[Int(graph.componentByNode[Int(target)])]
				if joinedGroups.contains(group), group != cycleGroups[node] {
					entries[group, default: []].insert(target)
				}
				GenerationWork.record(entries.values.reduce(0) { $0 + $1.count }, by: .findingEntriesOfGroupsJoinedByTwins)
				entriesByComponent[component].merge(entries) { $0.union($1) }
			}
		}
		return entriesByComponent.map { $0.mapValues { $0.sorted() } }
	}
}
