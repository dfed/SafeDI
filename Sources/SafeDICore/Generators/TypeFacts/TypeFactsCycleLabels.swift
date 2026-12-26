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

extension TypeFactsGraph {
	/// Whether the tree of the world's root may hold a label no one parameter of a builder function a cycle closes on can
	/// pass (`UnpassableCycleLabel`), decided from the world alone.
	///
	/// Today's tree reports a label only at a function a cycle closes on: the label is declared by a declaration between
	/// the function and a declaration that calls it again, and the function's body receives it from above in two forms or
	/// more, since one form is always carried by a parameter of that form. A call that closes a cycle on a declaration of
	/// the same property is an edge of the world to a declaration on a cycle with it, so the function, the declaration
	/// between and the caller are in one strongly connected component of the world. So a world none of whose declarations
	/// on a cycle receives from above, in forms one parameter cannot pass, a label its component declares holds no such
	/// label, and the tree's walk can find nothing. The world holds every form the declaration's subtree receives, but not
	/// which of them the function's body receives or requires, so the forms are judged as `CycleParameter.property(passing:requiredForms:)`
	/// judges them under every such choice (`passesEveryReceive(of:)`): fewer forms, or other forms required, can leave a
	/// label unpassable that all of them would pass. Its answer may be `true` where the tree holds none.
	///
	/// - A cycle the tree closes through twins, a value and a lazy wrapper of one label that cycle validation sees as one
	///   property (`twins`), has no edge back in the world, so the declarations between the two are on no cycle of it. A
	///   world with a twin answers `true`. A fill and a child of one property and type are twins too, but such a pair
	///   closes a cycle in the tree only where one is on the other's path, and then the world holds the cycle itself: the
	///   two build one record, so the edges beneath the upper one lead back to the lower one. So a twin counts only where
	///   it is a twin among the declarations that are no fill (`holdsTwinOutsideFills`), which the module's fold of the
	///   mock roots' worlds sees from each declaration alone (`TypeFactsWorldAnswersFold`).
	/// - A loop of builders (`madeAgain`) closes no cycle in the tree: a scope closes one only where it repeats a
	///   declaration on its path of instantiations, while a loop member rebinds the builders it receives at the top of its
	///   function, which declares nothing between a function and a call of it. A member's body passes its mates' functions
	///   what they receive from its own scope, which no edge leads to, so a member counts the forms its mates' subtrees
	///   receive with its own.
	/// - A fill's subtree is reached along the fill's edge (`TypeFactsDeclaration.edges`), so a cycle through it is the
	///   world's too, and what a fill's tree receives is counted with what its call's subtree receives
	///   (`TypeFactsReceives.receivedIncludingFills(inRow:)`): the received rows alone leave fills out, so a fill's
	///   receive of a second form, on a cycle around its call, went unreported and the mock did not compile. A second
	///   form of a label that only a fill's receive makes, on a cycle that declares the label, is one a mock reports hidden
	///   before any tree is checked (`ReceivedPropertyHiddenInMockTree`), as it reports a plain receive's.
	///
	/// Linear in the world's declarations, their received rows and the members their loops make again.
	var mayHoldUnpassableCycleLabel: Bool {
		guard !holdsTwinOutsideFills else { return true }
		let declaring = cycleDeclarations(groupedBy: { graph.isOnCycle($0) ? graph.componentByNode[$0] : nil })
		return holds(declaring) { formsByLabel in
			formsByLabel.values.contains { $0.count > 1 && !Self.passesEveryReceive(of: $0) }
		}
	}

	/// The groups of declarations (`TypeFactsCycleFacts.cycleGroups`) that may hold such a label, by the rule of
	/// `mayHoldUnpassableCycleLabel`: a group joins a cycle the tree closes through twins, so no twin is asked about. Read
	/// where the graph joins the worlds of several roots, each of which reaches only some of the groups.
	///
	/// Linear in the declarations of the groups, their received rows and the members their loops make again.
	func groupsThatMayHoldUnpassableCycleLabels(in cycleFacts: TypeFactsCycleFacts) -> Set<Int32> {
		groups(of: cycleDeclarations(groupedBy: { cycleFacts.cycleGroups[$0] >= 0 ? cycleFacts.cycleGroups[$0] : nil })) { formsByLabel in
			formsByLabel.values.contains { $0.count > 1 && !Self.passesEveryReceive(of: $0) }
		}
	}

	/// Whether some function a cycle of the world closes on can take a parameter: one whose body receives from above a label
	/// that a declaration between the function and a call that closes on it declares, so that the call passes another value
	/// than the function's first caller does. The function, the declaration between and the caller are of one group
	/// (`TypeFactsCycleFacts.cycleGroups`), which joins twins' components, so where no declaration of a group receives a
	/// label its group declares, every function's parameters are empty and `cycleFunctionParameters(in:)` walks no place.
	///
	/// A declaration's received row leaves out what the call of a fill beneath it passes the fill, which a function's body
	/// still reads of its caller where it enters again a fill it is beneath. So a world some group of which declares a label
	/// a fill receives may pass it too.
	///
	/// Linear in the received rows of the declarations on the world's cycles and of its fills, and in the members their
	/// loops make again: rows the world holds, with nothing beneath a declaration walked.
	func mayPassCycleFunctionParameter(in cycleFacts: TypeFactsCycleFacts) -> Bool {
		let declaring = cycleDeclarations(groupedBy: { cycleFacts.cycleGroups[$0] >= 0 ? cycleFacts.cycleGroups[$0] : nil })
		if holds(declaring, receiving: { !$0.isEmpty }) {
			return true
		} else {
			let declaredLabels = declaring.labelsByGroup.values.reduce(into: Set<String>()) { $0.formUnion($1) }
			return graph.nodes.indices.contains { index in
				guard graph.nodes[index].key.isFill else { return false }
				let received = receives.receivedIncludingFills(inRow: index)
				GenerationWork.record(1 + received.count, by: .findingLabelsReceivedInCycles)
				return received.contains { declaredLabels.contains(propertyTable[Int($0)].label) }
			}
		}
	}

	/// The declarations on the world's cycles, each with its group, and the labels the declarations of each group declare or
	/// forward: `groupedBy` gives a declaration's group, or `nil` for one on no cycle.
	private func cycleDeclarations(groupedBy group: (Int) -> Int32?) -> (members: [(index: Int, group: Int32)], labelsByGroup: [Int32: Set<String>]) {
		let nodes = graph.nodes
		let members = nodes.indices.compactMap { index in
			nodes[index].key.leaf == .none ? group(index).map { (index: index, group: $0) } : nil
		}
		var labelsByGroup = [Int32: Set<String>]()
		for member in members {
			labelsByGroup[member.group, default: []].formUnion(nodes[member.index].scope.declaredLabels)
			// What a mock's root declares for the types beneath it is among its children alone.
			for child in edges(from: Int32(member.index)) {
				if let property = nodes[Int(child)].property {
					labelsByGroup[member.group, default: []].insert(property.label)
				}
			}
		}
		return (members, labelsByGroup)
	}

	/// Whether `isSought` holds for what one of `declaring`'s declarations receives from above of the labels its group
	/// declares, in which forms.
	private func holds(_ declaring: (members: [(index: Int, group: Int32)], labelsByGroup: [Int32: Set<String>]), receiving isSought: ([String: Set<Property>]) -> Bool) -> Bool {
		!groups(of: declaring, stoppingAtFirst: true, receiving: isSought).isEmpty
	}

	/// The groups of `declaring` one of whose declarations receives from above of the labels its group declares, in forms
	/// `isSought` holds for.
	private func groups(of declaring: (members: [(index: Int, group: Int32)], labelsByGroup: [Int32: Set<String>]), stoppingAtFirst: Bool = false, receiving isSought: ([String: Set<Property>]) -> Bool) -> Set<Int32> {
		var groups = Set<Int32>()
		for member in declaring.members where !groups.contains(member.group) {
			let declaredLabels = declaring.labelsByGroup[member.group, default: []]
			// What the subtree receives with the receives inside fills counted: a fill's receive is the function's body's too.
			var receivedForms = Set(receives.receivedIncludingFills(inRow: member.index))
			for mate in madeAgain?.targets(of: member.index) ?? [] {
				receivedForms.formUnion(receives.receivedIncludingFills(inRow: Int(mate)))
			}
			GenerationWork.record(1 + receivedForms.count, by: .findingLabelsReceivedInCycles)
			var formsByLabel = [String: Set<Property>]()
			for property in receivedForms where declaredLabels.contains(propertyTable[Int(property)].label) {
				formsByLabel[propertyTable[Int(property)].label, default: []].insert(propertyTable[Int(property)])
			}
			guard isSought(formsByLabel) else { continue }
			groups.insert(member.group)
			if stoppingAtFirst {
				break
			}
		}
		return groups
	}

	/// Whether some label the world's declarations receive, gathered over every declaration, is received in forms one
	/// parameter may not pass (`passesEveryReceive(of:)`): the receives and aliases' fulfilling properties
	/// `cycleFunctionParameters(in:)` reads of each declaration. Every form a function's body receives of a label is one of
	/// them, its own receives' or those a closing call hands on from another function's parameters, which are forms that
	/// function's body receives, and the forms a receiver requires are some of those; `passesEveryReceive(of:)` judges
	/// every such choice. So where this is `false`, no function a cycle closes on has a label no one parameter can pass,
	/// twins or not, and the parameters need not be found to report none.
	///
	/// Linear in the world's declarations and their dependencies.
	var receivesSomeLabelInFormsOneParameterMayNotPass: Bool {
		var formsByLabel = [String: Set<Property>]()
		for node in graph.nodes where node.key.leaf == .none {
			for dependency in node.scope.instantiable.dependencies {
				switch dependency.source {
				case .received:
					formsByLabel[dependency.property.label, default: []].insert(dependency.property)
				case let .aliased(fulfillingProperty, _, _):
					formsByLabel[fulfillingProperty.label, default: []].insert(fulfillingProperty)
				case .instantiated, .forwarded:
					break
				}
			}
		}
		return formsByLabel.values.contains { !Self.passesEveryReceive(of: $0) }
	}

	/// Whether two declarations of the world that are no fill are twins (`TypeFactsGraph.cycleIdentitiesAndTwins`): the
	/// twins with a fill set aside. Linear in the world's declarations, and asked only of a world that holds a twin.
	private var holdsTwinOutsideFills: Bool {
		guard twins.contains(where: { $0 >= 0 }) else { return false }
		let nodes = graph.nodes
		return Self.cycleIdentitiesAndTwins(count: nodes.count) { nodes[$0].key.isFill ? nil : nodes[$0] }.twins.contains { $0 >= 0 }
	}

	/// Whether one parameter passes the forms of a label a function's body receives, whichever of them the tree's body
	/// receives and whichever of those a receiver requires (`CycleParameter.property(passing:requiredForms:)`): the
	/// world holds the forms the function's subtree receives, not which receives the body makes or which of them only if
	/// available, so the label is passable only where every such choice is. A label received in more than
	/// `largestJudgedFormCount` forms is not judged.
	///
	/// Constant per label: at most 3^`largestJudgedFormCount` choices.
	private static func passesEveryReceive(of forms: Set<Property>) -> Bool {
		let sortedForms = forms.count <= largestJudgedFormCount ? forms.sorted() : []
		guard !sortedForms.isEmpty else { return false }
		// Each form is not received, received only if available, or required: three choices a form.
		var choices = [0]
		for _ in sortedForms {
			choices = choices.flatMap { [$0 * 3, $0 * 3 + 1, $0 * 3 + 2] }
		}
		return choices.allSatisfy { choice in
			var receivedForms = Set<Property>()
			var requiredForms = Set<Property>()
			var remaining = choice
			for form in sortedForms.reversed() {
				let receive = remaining % 3
				remaining /= 3
				if receive > 0 {
					receivedForms.insert(form)
				}
				if receive == 2 {
					requiredForms.insert(form)
				}
			}
			return receivedForms.isEmpty || CycleParameter.property(passing: receivedForms, requiredForms: requiredForms) != nil
		}
	}

	/// The most forms of one label `passesEveryReceive(of:)` judges.
	private static let largestJudgedFormCount = 3
}
