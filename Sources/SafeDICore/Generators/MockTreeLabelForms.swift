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

/// A type a mock builds, in the mocked type's own tree or in the tree of a dependency the mock promotes, as the walks of the
/// labels those trees receive read it: a node of the records of promotion, or, where a test compares the two, a scope.
protocol MockTreeNode {
	associatedtype Identity: Hashable

	/// What names the node within one walk.
	var identity: Identity { get }
	/// The type the node builds.
	var instantiable: Instantiable { get }
	/// The node's call of another module's public mock.
	var publicMockCall: PublicMockCall? { get }
	/// The nodes of the types it instantiates, in order.
	var nodesItBuilds: [Self] { get }
}

extension PromotionTreeNode: MockTreeNode {
	var nodesItBuilds: [PromotionTreeNode] {
		instantiatedChildren.map(\.node)
	}
}

/// A scope of a mock's tree, which only a test that compares the scopes with the records walks.
struct MockTreeScope: MockTreeNode {
	let scope: Scope

	var identity: ObjectIdentifier {
		ObjectIdentifier(scope)
	}

	var instantiable: Instantiable {
		scope.instantiable
	}

	var publicMockCall: PublicMockCall? {
		scope.publicMockCall
	}

	var nodesItBuilds: [MockTreeScope] {
		scope.propertiesToGenerate.compactMap { propertyToGenerate in
			if case let .instantiated(_, childScope, _) = propertyToGenerate {
				MockTreeScope(scope: childScope)
			} else {
				nil
			}
		}
	}
}

extension DependencyTreeGenerator {
	/// A tree a mock builds whose receives from above it all resolve to what production declares above its top.
	struct MockTree<Node: MockTreeNode> {
		let top: Node
		let kind: DependencyTreeGeneratorError.ReceivedPropertyHiddenInMockTree.Tree
	}

	/// Throws for the first of `trees` in which two types require one of `labels` from above the tree in forms that no one
	/// declaration provides, as no app can build that tree: every receive of a label, back to a type in the tree that
	/// declares it, resolves to the one declaration of the label above the tree, wherever the two types stand in it.
	///
	/// `trees` are the mocked type's own tree, then the trees of the dependencies the mock promotes, in the mock's order.
	/// Each stands for itself: a promoted dependency is built above the mocked type, and two of them may be built apart.
	static func validateEachLabelIsRequiredInFormsOneDeclarationProvides(
		labels: Set<String>,
		in trees: [MockTree<some MockTreeNode>],
		ofMockOf instantiable: Instantiable,
	) throws {
		let identitiesWithContradiction = identitiesOfNodesRequiringOneLabelInTwoForms(labels: labels, beneath: trees.map(\.top))
		if let tree = trees.first(where: { identitiesWithContradiction.contains($0.top.identity) }),
		   let hiddenProperty = firstPropertyHiddenInMockTree(tree, labels: labels, ofMockOf: instantiable)
		{
			throw DependencyTreeGeneratorError.receivedPropertyHiddenInMockTree(hiddenProperty)
		}
	}

	/// The identities of the nodes at or beneath `tops` whose trees require one of `labels` from above them in two forms
	/// that no one declaration provides.
	///
	/// Each node hands the forms it requires from above it to the nodes that build it, and each of those hands them on
	/// unless it declares the label, so a tree that many tops share is read once, and the work grows with the nodes and
	/// the types they instantiate, times the forms one declaration provides together, not with the tops. A node stops
	/// taking forms of a label once it holds two that contradict each other.
	private static func identitiesOfNodesRequiringOneLabelInTwoForms<Node: MockTreeNode>(labels: Set<String>, beneath tops: [Node]) -> Set<Node.Identity> {
		var indexByIdentity = [Node.Identity: Int]()
		var nodes = [Node]()
		func index(of node: Node) -> Int {
			if let index = indexByIdentity[node.identity] {
				return index
			} else {
				indexByIdentity[node.identity] = nodes.count
				nodes.append(node)
				return nodes.count - 1
			}
		}
		for top in tops {
			_ = index(of: top)
		}
		var buildersByNode = [[Int]](repeating: [], count: nodes.count)
		var declaredLabelsByNode = [Set<String>]()
		var formsToHandOn = [RequiredForm]()
		var nextNode = 0
		while nextNode < nodes.count {
			let node = nodes[nextNode]
			let (declaredLabels, receives) = declaredLabelsAndReceivesFromAbove(of: node.instantiable, publicMockCall: node.publicMockCall)
			declaredLabelsByNode.append(declaredLabels)
			for receive in receives where receive.isRequired && labels.contains(receive.property.label) {
				formsToHandOn.append(RequiredForm(node: nextNode, label: receive.property.label, propertiesRead: receive.propertiesRead))
			}
			for child in node.nodesItBuilds {
				let childIndex = index(of: child)
				if childIndex == buildersByNode.count {
					buildersByNode.append([])
				}
				buildersByNode[childIndex].append(nextNode)
			}
			GenerationWork.record(1, by: .collectingRequiredFormsOfMockTree)
			nextNode += 1
		}
		var formsByLabelAndNode = [[String: [Set<Property>]]](repeating: [:], count: nodes.count)
		var identitiesWithContradiction = Set<Node.Identity>()
		var contradictedLabelsByNode = [Set<String>](repeating: [], count: nodes.count)
		while let form = formsToHandOn.popLast() {
			let knownForms = formsByLabelAndNode[form.node][form.label, default: []]
			guard !contradictedLabelsByNode[form.node].contains(form.label), !knownForms.contains(form.propertiesRead) else { continue }
			formsByLabelAndNode[form.node][form.label, default: []].append(form.propertiesRead)
			if knownForms.contains(where: { !oneDeclarationFulfills($0, and: form.propertiesRead) }) {
				contradictedLabelsByNode[form.node].insert(form.label)
				identitiesWithContradiction.insert(nodes[form.node].identity)
			}
			for builder in buildersByNode[form.node] where !declaredLabelsByNode[builder].contains(form.label) {
				GenerationWork.record(1, by: .collectingRequiredFormsOfMockTree)
				formsToHandOn.append(RequiredForm(node: builder, label: form.label, propertiesRead: form.propertiesRead))
			}
		}
		return identitiesWithContradiction
	}

	/// The first required receive of `tree`, walked depth first in declaration order, that reads one of `labels` in a form
	/// no declaration provides together with a form an earlier receive requires: one of the types above it, closest first,
	/// then one on its own type, then one of a type beside it. Only a tree known to hold one is walked.
	private static func firstPropertyHiddenInMockTree<Node: MockTreeNode>(
		_ tree: MockTree<Node>,
		labels: Set<String>,
		ofMockOf instantiable: Instantiable,
	) -> DependencyTreeGeneratorError.ReceivedPropertyHiddenInMockTree? {
		// A node is read once for each label, however many ways lead to it.
		var walkedLabelsByNode: [Node.Identity: Set<String>] = [tree.top.identity: labels]
		var nodesToWalk = [NodeToWalk(
			node: tree.top,
			chain: [tree.top.instantiable.concreteInstantiable],
			requiredReceivesAboveByLabel: [:],
			receivedLabels: labels,
		)]
		var earlierReceivesByLabel = [String: [HidingReceive]]()
		while let nodeToWalk = nodesToWalk.popLast() {
			let node = nodeToWalk.node
			let (declaredLabels, receives) = declaredLabelsAndReceivesFromAbove(of: node.instantiable, publicMockCall: node.publicMockCall)
			var ownReceivesByLabel = [String: [HidingReceive]]()
			for receive in receives where receive.isRequired && nodeToWalk.receivedLabels.contains(receive.property.label) {
				let label = receive.property.label
				let propertiesRead = receive.propertiesRead
				func isHiddenBy(_ earlierReceive: HidingReceive) -> Bool {
					!oneDeclarationFulfills(propertiesRead, and: earlierReceive.propertiesRead)
				}
				let hiding: (receive: HidingReceive, position: DependencyTreeGeneratorError.ReceivedPropertyHiddenInMockTree.HidingPosition)? =
					if let receiveAbove = nodeToWalk.requiredReceivesAboveByLabel[label]?.first(where: isHiddenBy) {
						(receiveAbove, .above)
					} else if let ownReceive = ownReceivesByLabel[label]?.first(where: isHiddenBy) {
						(ownReceive, .onItsOwnType)
					} else {
						earlierReceivesByLabel[label]?.first(where: isHiddenBy).map { ($0, .beside) }
					}
				if let hiding {
					return .init(
						property: receive.property,
						declarationLocation: receive.dependency.declarationLocation,
						mockedType: instantiable.concreteInstantiable,
						tree: tree.kind,
						hidingProperty: hiding.receive.property,
						hidingDeclarationLocation: hiding.receive.dependency.declarationLocation,
						hidingType: hiding.receive.hidingType,
						hidingPosition: hiding.position,
						chain: nodeToWalk.chain,
					)
				} else {
					ownReceivesByLabel[label, default: []].append(receive)
					if !earlierReceivesByLabel[label, default: []].contains(where: { $0.propertiesRead == propertiesRead }) {
						earlierReceivesByLabel[label, default: []].append(receive)
					}
				}
			}
			let receivedLabels = nodeToWalk.receivedLabels.subtracting(declaredLabels)
			let requiredReceivesAboveByLabel = ownReceivesByLabel
				.merging(nodeToWalk.requiredReceivesAboveByLabel) { ownReceives, receivesAbove in ownReceives + receivesAbove }
				.filter { receivedLabels.contains($0.key) }
			let firstChildIndex = nodesToWalk.endIndex
			for child in node.nodesItBuilds {
				let labelsToWalk = receivedLabels.subtracting(walkedLabelsByNode[child.identity, default: []])
				if !labelsToWalk.isEmpty {
					walkedLabelsByNode[child.identity, default: []].formUnion(labelsToWalk)
					nodesToWalk.append(NodeToWalk(
						node: child,
						chain: nodeToWalk.chain + [child.instantiable.concreteInstantiable],
						requiredReceivesAboveByLabel: requiredReceivesAboveByLabel,
						receivedLabels: labelsToWalk,
					))
				}
			}
			// The node walked next is the last one on the stack, so the first child goes last.
			nodesToWalk.reverseElements(from: firstChildIndex)
		}
		return nil
	}
}

/// A form that a node’s tree requires a label in from above the node, which the nodes that build it have yet to take.
private struct RequiredForm {
	/// The node’s position.
	let node: Int
	let label: String
	let propertiesRead: Set<Property>
}

/// A node of a tree known to hold a contradiction that the search for its place has yet to walk.
private struct NodeToWalk<Node: MockTreeNode> {
	let node: Node
	let chain: [TypeDescription]
	/// The required receives of each label of the types above, closest first, back to the closest type that declares it.
	let requiredReceivesAboveByLabel: [String: [DependencyTreeGenerator.HidingReceive]]
	/// The labels to read at the node, which no type above declares.
	let receivedLabels: Set<String>
}
