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

	/// Each declaration's closable cycle identities as bits, one bit for each identity of the declarations of its group, so
	/// that joining two declarations' identities copies a few words. A declaration's calls can close on no member of another
	/// group, so each group has its own bits and words: separate cycles add up, and a declaration of no group has none.
	struct ClosableCycles {
		/// The closable identities of every declaration of `cycleGroups`, none of any at first. `cycle` gives the cycle
		/// identity of a declaration.
		init(cycleGroups: [Int32], cycle: (Int32) -> CycleID) {
			var bitByIdentity = [Identity: Int]()
			var bitCountByGroup = [Int32: Int]()
			bits = cycleGroups.enumerated().map { declaration, group in
				guard group >= 0 else { return -1 }
				let identity = Identity(group: group, cycle: cycle(Int32(declaration)))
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
			firstWords = cycleGroups.map { group in
				let firstWord = wordCount
				wordCount += (bitCountByGroup[group, default: 0] + 63) / 64
				return firstWord
			}
			self.cycleGroups = cycleGroups
			self.bitByIdentity = bitByIdentity
			words = [UInt64](repeating: 0, count: wordCount)
			GenerationWork.record(wordCount, by: .sizingClosableCycles)
		}

		/// No identities, of no declaration.
		init() {
			self.init(cycleGroups: [], cycle: { $0 })
		}

		/// Adds `cycle` to what `declaration`, of a group, can close on, where its group holds that identity: one outside the
		/// group is closed on by no call beneath a member.
		mutating func insert(_ cycle: CycleID, of declaration: Int32) {
			guard let bit = bitByIdentity[Identity(group: cycleGroups[Int(declaration)], cycle: cycle)] else { return }
			words[firstWords[Int(declaration)] + bit / 64] |= 1 << UInt64(bit % 64)
		}

		/// The identities `declaration`, of a group, can close on.
		func identities(of declaration: Int32) -> Identities {
			let firstWord = firstWords[Int(declaration)]
			let end = Int(declaration) + 1 < firstWords.count ? firstWords[Int(declaration) + 1] : words.count
			return Identities(words: words[firstWord..<end])
		}

		/// Identities of one group that calls can close on.
		struct Identities {
			fileprivate var words: ArraySlice<UInt64>

			/// Whether the cycle identity of `member`, of the same group, is among them.
			func contains(cycleOf member: Int32, in closableCycles: ClosableCycles) -> Bool {
				let bit = closableCycles.bits[Int(member)]
				return words[words.startIndex + bit / 64] & (1 << UInt64(bit % 64)) != 0
			}

			/// Adds what `member`, of the same group, can close on.
			mutating func formUnion(of member: Int32, in closableCycles: ClosableCycles) {
				let firstWord = closableCycles.firstWords[Int(member)]
				for offset in 0..<words.count {
					words[words.startIndex + offset] |= closableCycles.words[firstWord + offset]
				}
			}
		}

		/// A cycle identity among those of one group. Two groups can hold one identity, which compares by class: twins that
		/// spell a protocol with `any` are a group apart from the cycle that spells it without.
		private struct Identity: Hashable {
			let group: Int32
			let cycle: CycleID
		}

		private let cycleGroups: [Int32]
		private let bitByIdentity: [Identity: Int]
		/// The bit of each declaration's own identity in its group, or -1 for a declaration of no group.
		private let bits: [Int]
		/// Where each declaration's words begin: as many words as its group's identities take.
		private let firstWords: [Int]
		private var words: [UInt64]
	}
}

extension TypeFactsGraph {
	typealias CyclePlace = TypeFactsCycleFunctionParameters.Place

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
			let membersAbove: [Int32]
			/// Whether a fill stands above it in the body: no call beneath closes a cycle on a function above that fill.
			let isBeneathFill: Bool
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
	func cycleFunctionParameters(in cycleFacts: TypeFactsCycleFacts) -> TypeFactsCycleFunctionParameters {
		// Where no function can take a parameter no place is kept apart: the places are one per route into the groups.
		guard mayPassCycleFunctionParameter(in: cycleFacts) else {
			return TypeFactsCycleFunctionParameters(places: [], unpassableLabels: [], closingCallsByPlace: [:], cycleGroups: cycleFacts.cycleGroups, closableCycles: closableCycles(cycleGroups: cycleFacts.cycleGroups))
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
		for index in 0..<declarationCount {
			var declared = [String: CycleParameter.Redeclaration]()
			var forms = Set<Property>()
			let instantiable = graph.nodes[index].scope.instantiable
			let dependencies = graph.nodes[index].key.leaf == .none ? instantiable.dependencies : []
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
			for child in edges(from: Int32(index)) {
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
		let cycleGroups = cycleFacts.cycleGroups
		let closableCycles = closableCycles(cycleGroups: cycleGroups)
		func componentMembers(of declaration: Int32, in path: [Int32]) -> [Int32] {
			self.componentMembers(of: declaration, in: path, cycleGroups: cycleGroups, closableCycles: closableCycles)
		}
		/// `redeclarations` with those of `others`, each label keeping the declaration that comes first in source order.
		func merging(_ redeclarations: [String: CycleParameter.Redeclaration], _ others: [String: CycleParameter.Redeclaration]) -> [String: CycleParameter.Redeclaration] {
			redeclarations.merging(others) { $0.preceding($1) }
		}
		// Every place of a declaration on a cycle, in the order a walk from the root first meets each.
		var places = [CyclePlace]()
		var visitedPlaces = Set<CyclePlace>()
		// An explicit stack keeps the recursive order (a place before the places beneath it, children in edge order), so a
		// deep tree takes no frame per level. `visitPath` holds the declaration of each frame, outermost first.
		var visitPath = [Int32]()
		var visitFrames = [(declaration: Int32, children: ArraySlice<Int32>)]()
		func enterVisit(_ declaration: Int32) {
			let place = CyclePlace(declaration: declaration, componentMembersAbove: componentMembers(of: declaration, in: visitPath))
			guard visitedPlaces.insert(place).inserted else { return }
			// A declaration no call beneath it can build again has no function a cycle closes on: its body hands nothing to
			// one above it that the body of that one's own place does not walk.
			if cycleGroups[Int(declaration)] >= 0, closableCycles.identities(of: declaration).contains(cycleOf: declaration, in: closableCycles) {
				places.append(place)
			}
			visitFrames.append((declaration, edges(from: declaration)))
			visitPath.append(declaration)
		}
		for root in graph.rootNodes {
			enterVisit(Int32(root))
			while let frame = visitFrames.last {
				guard let child = frame.children.first else {
					visitFrames.removeLast()
					visitPath.removeLast()
					continue
				}
				visitFrames[visitFrames.count - 1].children = frame.children.dropFirst()
				if !reentersFill(child, in: visitPath), positionClosedOn(by: child, in: visitPath) == nil {
					enterVisit(child)
				}
			}
		}
		GenerationWork.record(visitedPlaces.count, by: .walkingCycleFunctionBodies)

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
		for place in places {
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
			var walkFrames = [(state: Int, isBeneathFill: Bool, hiddenBeneath: Set<Property>, children: ArraySlice<Int32>)]()
			func enterWalk(_ declaration: Int32, hidden: Set<Property>, isBeneathFill: Bool, from parent: Int?) {
				let key = BodyWalk.State(declaration: declaration, membersAbove: componentMembers(of: declaration, in: walkPath), isBeneathFill: isBeneathFill, hidden: hidden)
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
				for ownReceive in ownReceives[Int(declaration)] {
					body.receive(ownReceive.property, isRequired: ownReceive.isRequired, beneath: hidden, hides: hides)
				}
				walkFrames.append((state, isBeneathFill, hidden.union(declaredForms[Int(declaration)]).intersection(receivedForms), edges(from: declaration)))
				walkPath.append(declaration)
			}
			enterWalk(place.declaration, hidden: [], isBeneathFill: false, from: nil)
			while let frame = walkFrames.last {
				guard let child = frame.children.first else {
					walk.finishingOrder.append(frame.state)
					walkFrames.removeLast()
					walkPath.removeLast()
					continue
				}
				walkFrames[walkFrames.count - 1].children = frame.children.dropFirst()
				let pathBeneath = walkPath
				if reentersFill(child, in: pathBeneath) {
					continue
				} else if let position = positionClosedOn(by: child, in: pathBeneath) {
					guard position != place.componentMembersAbove.count else {
						walk.closers.append((closer: child, state: frame.state))
						continue
					}
					// A call that closes a cycle on another function hands it its parameters.
					let closedOn = CyclePlace(declaration: pathBeneath[position], componentMembersAbove: componentMembers(of: pathBeneath[position], in: Array(pathBeneath[..<position])))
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
					enterWalk(child, hidden: frame.hiddenBeneath, isBeneathFill: frame.isBeneathFill || graph.nodes[Int(child)].key.isFill, from: frame.state)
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
				declaredBeneath[state] = declaration == place.declaration ? declaredAbove : merging(declaredAbove, declaredLabels[Int(declaration)])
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
				let ownLabels = Set(declaredLabels[Int(place.declaration)].keys).union([graph.nodes[Int(place.declaration)].property?.label].compactMap(\.self))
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
						let pass = zip(labels, passAbove).map { label, declarationAbove in declaredLabels[Int(declaration)][label] ?? declarationAbove }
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
		)
	}

	/// For each declaration of a group, the cycle identities of the declarations a call beneath it can build, and empty for
	/// every other declaration. A walk beneath a declaration stops at each call that builds again one of the declarations
	/// of its group that dominate it, which are above it on every path, so a search that stops there reaches every call a
	/// walk beneath it on any path reaches. It stops at a fill too, whose body closes on nothing built above it, so a fill
	/// starts a tree of dominators of its own. It doesn't stop at a dominator of another group, which can have the identity of
	/// a declaration beneath, as where a fill of another module's mock builds a loop the mock builds too: no call beneath
	/// closes on it. One search per group member, each within what that member reaches: it grows with a group's members times
	/// the edges beneath them, never with the paths to them.
	private func closableCycles(cycleGroups: [Int32]) -> TypeFactsCycleFunctionParameters.ClosableCycles {
		let dominators = Self.immediateDominators(of: graph, followsEdge: { _ in true }, startsAnew: { graph.nodes[$0].key.isFill })
		var closableCycles = TypeFactsCycleFunctionParameters.ClosableCycles(cycleGroups: cycleGroups, cycle: cycle(of:))
		for declaration in 0..<declarationCount where cycleGroups[declaration] >= 0 {
			var dominatingCycles = Set<CycleID>()
			var dominator = declaration
			while dominator >= 0 {
				if cycleGroups[dominator] == cycleGroups[declaration] {
					dominatingCycles.insert(cycle(of: Int32(dominator)))
				}
				dominator = dominators[dominator] == dominator ? -1 : dominators[dominator]
			}
			var isReached: Set<Int32> = [Int32(declaration)]
			var declarationsToVisit = [Int32(declaration)]
			while let node = declarationsToVisit.popLast() {
				for child in edges(from: node) {
					closableCycles.insert(cycle(of: child), of: Int32(declaration))
					if !graph.nodes[Int(child)].key.isFill, !dominatingCycles.contains(cycle(of: child)), isReached.insert(child).inserted {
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

	/// The members of `declaration`'s group (`TypeFactsCycleFunctionParameters.cycleGroups`) on `path`, outermost first;
	/// none for a declaration in no group.
	/// A member a call beneath `declaration` can close on (`closableCycles`) is part of the place, as is each member the
	/// place of such a member keeps, since a call that closes on it names that member's place, and a fill, which such a
	/// call reenters (`reentersFill(_:in:)`). Keeping the others would make a place for every path through a group.
	///
	/// A member that some declaration between leaves out is no part of the place either: no call beneath that declaration
	/// closes on it. So the members are read outermost first, each keeping some of what the one above keeps, and two paths
	/// that meet at one place of a declaration name the same places beneath it.
	func componentMembers(of declaration: Int32, in path: some BidirectionalCollection<Int32>, cycleGroups: [Int32], closableCycles: TypeFactsCycleFunctionParameters.ClosableCycles) -> [Int32] {
		let group = cycleGroups[Int(declaration)]
		guard group >= 0 else { return [] }
		var kept = [Int32]()
		/// Drops the members that no place beneath `builder` keeps.
		func keepMembers(beneath builder: Int32) {
			if graph.nodes[Int(builder)].key.isFill {
				kept.removeAll { !graph.nodes[Int($0)].key.isFill }
			}
			guard cycleGroups[Int(builder)] == group else { return }
			// What a call beneath the builder can close on, then what its kept members add, read innermost first.
			var closable = closableCycles.identities(of: builder)
			for position in kept.indices.reversed() {
				let member = kept[position]
				if closable.contains(cycleOf: member, in: closableCycles) {
					closable.formUnion(of: member, in: closableCycles)
				} else if !graph.nodes[Int(member)].key.isFill {
					kept.remove(at: position)
				}
			}
		}
		for member in path {
			keepMembers(beneath: member)
			if cycleGroups[Int(member)] == group {
				kept.append(member)
			}
		}
		keepMembers(beneath: declaration)
		return kept
	}
}
