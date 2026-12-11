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

/// A node of a mock root's tree as the records path of promotion walks it: the mock root, made of its promotion plan,
/// whose children are the mocked type's own and the promoted ones, as the Scope path's mock root scope holds them; or a
/// record of the frozen map beneath it, read through `rows`.
struct PromotionTreeNode {
	/// What names a node within one walk: the mock root, which is in no map, or a record.
	enum Identity: Hashable {
		case mockRoot
		case record(ObjectIdentifier)
	}

	/// The mock root of `plan`.
	static func mockRoot(of plan: MockRootPromotionPlan, rows: any PromotionRows) -> Self {
		Self(kind: .mockRoot(plan), rows: rows)
	}

	/// The node of `record`.
	init(record: ScopeRecord, rows: any PromotionRows) {
		self.init(kind: .record(record), rows: rows)
	}

	var identity: Identity {
		switch kind {
		case .mockRoot:
			.mockRoot
		case let .record(record):
			.record(ObjectIdentifier(record))
		}
	}

	var instantiable: Instantiable {
		switch kind {
		case let .mockRoot(plan):
			plan.instantiable
		case let .record(record):
			record.instantiable
		}
	}

	/// The node's call of a seam's generated initializer; the mock root makes none.
	var seamCall: SeamCall? {
		switch kind {
		case .mockRoot:
			nil
		case let .record(record):
			record.seamCall
		}
	}

	/// The node's call of another module's public mock; the mock root makes none.
	var publicMockCall: PublicMockCall? {
		switch kind {
		case .mockRoot:
			nil
		case let .record(record):
			record.publicMockCall
		}
	}

	/// Each property the node instantiates, as it builds it, with the node that builds it, in order: at the mock root,
	/// the mocked type's own children, an instantiated property the tree receives a `LazilyInstantiated` of built as
	/// that wrapper, then the promoted children.
	var instantiatedChildren: [(property: Property, node: Self)] {
		switch kind {
		case let .mockRoot(plan):
			var ownChildRecords = rows.instantiatedChildren(of: plan.rootRecord).makeIterator()
			var children = [(property: Property, node: Self)]()
			for (propertyToGenerate, property) in zip(rows.propertiesToGenerate(of: plan.rootRecord), plan.ownChildProperties) {
				guard case .instantiated = propertyToGenerate, let child = ownChildRecords.next() else { continue }
				children.append((property, Self(record: child.record, rows: rows)))
			}
			for promotedChild in plan.promoted {
				children.append((promotedChild.property, Self(record: promotedChild.record, rows: rows)))
			}
			return children
		case let .record(record):
			return rows.instantiatedChildren(of: record).map { ($0.property, Self(record: $0.record, rows: rows)) }
		}
	}

	/// Each place of the node's call that a fill fulfills, with the fill's node, in order; none at the mock root.
	var holeFills: [(hole: SeamSignature.Hole, node: Self)] {
		switch kind {
		case .mockRoot:
			[]
		case let .record(record):
			rows.holeFills(of: record).map { ($0.hole, Self(record: $0.record, rows: rows)) }
		}
	}

	private enum Kind {
		case mockRoot(MockRootPromotionPlan)
		case record(ScopeRecord)
	}

	private init(kind: Kind, rows: any PromotionRows) {
		self.kind = kind
		self.rows = rows
	}

	private let kind: Kind
	private let rows: any PromotionRows
}

extension DependencyTreeGenerator {
	// MARK: Section D: the declarations of the mock's tree

	/// The checks of the declarations a mock root's tree builds, from its promotion plan, as `promoteMockRootScope` runs
	/// them on its scopes, in order, throwing the first that finds anything: the forwarded properties of what the tree
	/// builds as a constant or lazily, every one reported, in source order; labels declared twice; renames the macro
	/// rejects; and, where the build compiles the generated mocks, hand-written mocks the tree calls that take a parameter
	/// it cannot pass.
	static func validateDeclarations(
		inMockTreeOf plan: MockRootPromotionPlan,
		rows: any PromotionRows,
		compilesGeneratedMocks: Bool,
		recordsWithValidatedDeclarations: inout Set<ObjectIdentifier>,
	) throws {
		let mockRoot = PromotionTreeNode.mockRoot(of: plan, rows: rows)
		var instantiablesInMockTree = [Instantiable]()
		var visitedNodes = Set<PromotionTreeNode.Identity>()
		var visitedRecords = [ObjectIdentifier]()
		var nodesToVisit = [mockRoot]
		var forwardedPropertyErrors = [DependencyTreeGeneratorError]()
		while let node = nodesToVisit.popLast() {
			// A tree an earlier mock root's walk validated is not walked again.
			guard visitedNodes.insert(node.identity).inserted else { continue }
			if case let .record(recordIdentifier) = node.identity {
				guard !recordsWithValidatedDeclarations.contains(recordIdentifier) else { continue }
				visitedRecords.append(recordIdentifier)
			}
			instantiablesInMockTree.append(node.instantiable)
			// The node's instantiated dependencies by property, the first of each in declaration order: finding each child's by
			// a scan of every dependency grew with the square of a wide node's children.
			let instantiatedChildren = node.instantiatedChildren
			let instantiatedDependencies = instantiatedChildren.isEmpty
				? [:]
				: Dictionary(
					node.instantiable.dependencies.filter(\.source.isInstantiated).map { ($0.property, $0) },
					uniquingKeysWith: { first, _ in first },
				)
			GenerationWork.record(instantiatedChildren.isEmpty ? 0 : node.instantiable.dependencies.count + instantiatedChildren.count, by: .checkingForwardedPropertiesOfMockTree)
			for (property, child) in instantiatedChildren {
				nodesToVisit.append(child)
				// A promoted dependency is one the mocked type receives, which production builds above it.
				if let dependency = instantiatedDependencies[property],
				   let error = forwardedPropertyError(for: dependency, instantiable: child.instantiable, parent: node.instantiable)
				{
					forwardedPropertyErrors.append(error)
				}
			}
		}
		GenerationWork.record(instantiablesInMockTree.count, by: .promotingMockRoot)
		if let error = DependencyTreeGeneratorError.reportingAll(of: forwardedPropertyErrors) {
			throw error
		}
		try validateDependencyLabelsAreDistinct(in: instantiablesInMockTree)
		try validateRenamesAreSpelledAsTheMacroAccepts(in: instantiablesInMockTree)
		// The generated mocks are under the module's mock condition, so a build that leaves it inactive never compiles the
		// call of a hand-written mock that the check rejects, and the shape builds there, inside a fill too
		// (`Initializer.createHandWrittenMockArgumentList`).
		if compilesGeneratedMocks {
			try validateHandWrittenMocksTakeOnlyFulfilledParameters(inMockTreeRootedAt: mockRoot, recordsWithValidatedDeclarations: recordsWithValidatedDeclarations)
		}
		// Only a walk that completed is kept, as every memo shared across roots keeps them. The mock root is made for this
		// root alone, so it is never kept; the records of the map outlive every root.
		recordsWithValidatedDeclarations.formUnion(visitedRecords)
	}

	/// `validateHandWrittenMocksTakeOnlyFulfilledParameters(inMockTreeRootedAt:)` over the nodes of a mock root's tree.
	/// A record of `recordsWithValidatedDeclarations` is checked where this tree builds it with its hand-written mock, but
	/// what it builds is not walked again: an earlier root's walk reached it and found nothing beneath it, since a walk that
	/// finds something throws before its records are kept, and the walk's edges beneath a node, with whether each child is
	/// built with its hand-written mock, are the node's own, whatever root reaches it. An error lists its parameters in
	/// source order, so the walk's order reaches no output. Each record is so walked once per module, not once per root
	/// that reaches it: over a chain of mocked types that each mock the next, the walks grow with the chain's length.
	private static func validateHandWrittenMocksTakeOnlyFulfilledParameters(inMockTreeRootedAt mockRoot: PromotionTreeNode, recordsWithValidatedDeclarations: Set<ObjectIdentifier>) throws {
		var unfulfilledMockParameters = [DependencyTreeGeneratorError.UnfulfilledMockParameter]()
		var checkedNodes = Set<PromotionTreeNode.Identity>()
		var visitedNodes = Set<PromotionTreeNode.Identity>()
		var nodesToVisit = [(node: mockRoot, isBuiltWithHandWrittenMock: true)]
		while let (node, isBuiltWithHandWrittenMock) = nodesToVisit.popLast() {
			// A call of another module's public mock, or of a seam's generated initializer, calls no hand-written mock.
			if isBuiltWithHandWrittenMock,
			   node.publicMockCall == nil,
			   node.seamCall == nil,
			   checkedNodes.insert(node.identity).inserted
			{
				unfulfilledMockParameters += DependencyTreeGeneratorError.UnfulfilledMockParameter.parameters(ofMockOf: node.instantiable)
			}
			guard visitedNodes.insert(node.identity).inserted else { continue }
			GenerationWork.record(1, by: .checkingHandWrittenMocksOfMockTree)
			if case let .record(record) = node.identity, recordsWithValidatedDeclarations.contains(record) {
				continue
			}
			for (property, child) in node.instantiatedChildren {
				nodesToVisit.append((child, child.instantiable.mockReturnTypeIsCompatible(withPropertyType: property.typeDescription.asInstantiatedType)))
			}
			for (hole, fill) in node.holeFills {
				nodesToVisit.append((fill, fill.instantiable.mockReturnTypeIsCompatible(withPropertyType: hole.property.typeDescription.asInstantiatedType)))
			}
		}
		if !unfulfilledMockParameters.isEmpty {
			throw DependencyTreeGeneratorError.unfulfilledMockParameters(unfulfilledMockParameters)
		}
	}
}

extension DependencyTreeGenerator {
	// MARK: Section F: forwarded properties hidden in promoted trees, and receives passed nil

	/// The checks of a mock root's promoted trees and of the receives of the labels it binds in several forms, from its
	/// promotion plan, as `promoteMockRootScope` runs them on its scopes, in order: a forwarded property a promoted
	/// dependency's tree reads under a receive of its label in another form, then a receive hidden in the mock's tree.
	/// Returns the receives only if available the mock passes `nil`.
	static func receivesPassedNil(
		inMockTreeOf plan: MockRootPromotionPlan,
		rows: any PromotionRows,
	) throws -> MockReceivesPassedNil {
		let instantiable = plan.instantiable
		let forwardedProperties = instantiable.forwardedReceivableProperties
		func isForwarded(_ property: Property) -> Bool {
			forwardedProperties.contains(property) || forwardedProperties.contains(property.asUnwrappedProperty)
		}
		let promotedProperties = Set(plan.promoted.map(\.property))
		func isReceivedUnderItsLabel(_ property: Property) -> Bool {
			property.typeDescription.lazilyInstantiatedInstanceType == nil || promotedProperties.contains(property.asUnwrappedProperty)
		}
		let forwardedDependencies = instantiable.dependencies.filter { dependency in
			dependency.isForwarded && plan.allReceived.contains { receivedProperty in
				receivedProperty.label == dependency.property.label && !isForwarded(receivedProperty) && isReceivedUnderItsLabel(receivedProperty)
			}
		}
		let promotedNodes = plan.promoted.map { (property: $0.property, node: PromotionTreeNode(record: $0.record, rows: rows)) }
		if let forwardedPropertyHiddenInPromotedTree = forwardedPropertyHiddenInPromotedTree(
			forwardedDependencies: forwardedDependencies,
			of: instantiable,
			promotedChildren: promotedNodes,
			isReceivedUnderItsLabel: isReceivedUnderItsLabel,
		) {
			throw DependencyTreeGeneratorError.forwardedPropertyHiddenInPromotedTree(forwardedPropertyHiddenInPromotedTree)
		}
		var formsByLabel = [String: Set<Property>]()
		for receivedProperty in plan.allReceived {
			formsByLabel[receivedProperty.label, default: []].insert(receivedProperty.asUnwrappedProperty)
		}
		for dependency in instantiable.dependencies where !dependency.source.isReceived {
			formsByLabel[dependency.property.label, default: []].insert(dependency.property.asUnwrappedProperty)
		}
		let labelsBoundInSeveralForms = Set(formsByLabel.lazy.filter { $0.value.count > 1 }.map(\.key))
		return labelsBoundInSeveralForms.isEmpty
			? MockReceivesPassedNil()
			: try receivesPassedNilInMockTree(
				labels: labelsBoundInSeveralForms,
				of: instantiable,
				mockedTypeNode: PromotionTreeNode(record: plan.rootRecord, rows: rows),
				promotedChildren: promotedNodes,
			)
	}

	/// `forwardedPropertyHiddenInPromotedTree(forwardedDependencies:of:promotedChildren:isReceivedUnderItsLabel:)` over
	/// the nodes of the promoted children's trees.
	private static func forwardedPropertyHiddenInPromotedTree(
		forwardedDependencies: [Dependency],
		of instantiable: Instantiable,
		promotedChildren: [(property: Property, node: PromotionTreeNode)],
		isReceivedUnderItsLabel: (Property) -> Bool,
	) -> DependencyTreeGeneratorError.ForwardedPropertyHiddenInPromotedTree? {
		struct NodeVisit: Hashable {
			let node: PromotionTreeNode.Identity
			let isBeneathHidingReceive: Bool
		}
		struct NodeToWalk {
			let node: PromotionTreeNode
			let hidingReceive: (dependency: Dependency, chain: [TypeDescription])?
		}
		let forwardedProperties = instantiable.forwardedReceivableProperties
		func receivedProperty(of dependency: Dependency) -> Property? {
			switch dependency.source {
			case .received:
				dependency.property
			case let .aliased(fulfillingProperty, _, _):
				fulfillingProperty
			case .instantiated, .forwarded:
				nil
			}
		}
		for forwardedDependency in forwardedDependencies {
			let label = forwardedDependency.property.label
			func isForwardedProperty(_ property: Property) -> Bool {
				property.label == label && (forwardedProperties.contains(property) || forwardedProperties.contains(property.asUnwrappedProperty))
			}
			var walkedNodes = Set<NodeVisit>()
			var promotedNodesToWalk = [NodeToWalk]()
			for (_, promotedNode) in promotedChildren
				where walkedNodes.insert(NodeVisit(node: promotedNode.identity, isBeneathHidingReceive: false)).inserted
			{
				promotedNodesToWalk.append(NodeToWalk(node: promotedNode, hidingReceive: nil))
			}
			// The node walked next is the last one on the stack, so the first goes last.
			var nodesToWalk = Array(promotedNodesToWalk.reversed())
			while let nodeToWalk = nodesToWalk.popLast() {
				let node = nodeToWalk.node
				if let hidingReceive = nodeToWalk.hidingReceive,
				   let hiddenReceive = node.instantiable.dependencies.lazy
				   	.compactMap({ dependency in receivedProperty(of: dependency).map { (dependency: dependency, property: $0) } })
				   	.first(where: { isForwardedProperty($0.property) })
				{
					return .init(
						property: hiddenReceive.property,
						declarationLocation: hiddenReceive.dependency.declarationLocation,
						mockedType: instantiable.concreteInstantiable,
						forwardedProperty: forwardedDependency.property,
						hidingProperty: hidingReceive.dependency.property,
						hidingDeclarationLocation: hidingReceive.dependency.declarationLocation,
						chain: hidingReceive.chain,
					)
				} else {
					let hidingReceive = node.instantiable.dependencies
						.first { dependency in
							dependency.source.isReceived
								&& dependency.property.label == label
								&& !isForwardedProperty(dependency.property)
								&& isReceivedUnderItsLabel(dependency.property)
						}
						.map { (dependency: $0, chain: [node.instantiable.concreteInstantiable]) }
						?? nodeToWalk.hidingReceive
					let declaresLabel = node.instantiable.dependencies.contains { !$0.source.isReceived && $0.property.label == label }
					let firstChildIndex = nodesToWalk.endIndex
					if !declaresLabel {
						for (_, child) in node.instantiatedChildren
							where walkedNodes.insert(NodeVisit(node: child.identity, isBeneathHidingReceive: hidingReceive != nil)).inserted
						{
							nodesToWalk.append(NodeToWalk(
								node: child,
								hidingReceive: hidingReceive.map { ($0.dependency, $0.chain + [child.instantiable.concreteInstantiable]) },
							))
						}
					}
					// The node walked next is the last one on the stack, so the first child goes last.
					nodesToWalk.reverseElements(from: firstChildIndex)
				}
			}
		}
		return nil
	}

	/// `propertiesReadByRequiredReceives(of:beneath:)` over the nodes beneath `node`.
	private static func propertiesReadByRequiredReceives(of label: String, beneath node: PromotionTreeNode) -> [Set<Property>] {
		var propertiesRead = [Set<Property>]()
		var visitedNodes: Set<PromotionTreeNode.Identity> = [node.identity]
		var nodesToVisit = [node]
		while let nodeToVisit = nodesToVisit.popLast() {
			for (_, child) in nodeToVisit.instantiatedChildren
				where visitedNodes.insert(child.identity).inserted
			{
				let (declaredLabels, receives) = declaredLabelsAndReceivesFromAbove(of: child.instantiable, publicMockCall: child.publicMockCall)
				for receive in receives where receive.isRequired && receive.property.label == label {
					propertiesRead.append(receive.propertiesRead)
				}
				if !declaredLabels.contains(label) {
					nodesToVisit.append(child)
				}
			}
		}
		return propertiesRead
	}

	/// `receivesPassedNilInMockTree(labels:of:scope:promotedChildren:)` over the nodes of the mocked type's own tree and
	/// of the promoted children's trees.
	private static func receivesPassedNilInMockTree(
		labels: Set<String>,
		of instantiable: Instantiable,
		mockedTypeNode: PromotionTreeNode,
		promotedChildren: [(property: Property, node: PromotionTreeNode)],
	) throws -> MockReceivesPassedNil {
		struct NodeVisit: Hashable {
			let node: PromotionTreeNode.Identity
			let hidingPropertiesReadByLabel: [String: [Set<Property>]]
			let requiredPropertiesReadAboveByLabel: [String: [Set<Property>]]
			let declaredLabels: Set<String>
		}
		struct NodeToWalk {
			let node: PromotionTreeNode
			let tree: DependencyTreeGeneratorError.ReceivedPropertyHiddenInMockTree.Tree
			let chain: [TypeDescription]
			let hidingReceivesByLabel: [String: [HidingReceive]]
			let requiredReceivesAboveByLabel: [String: [HidingReceive]]
			let declaredLabels: Set<String>
		}
		var walkedNodes = Set<NodeVisit>()
		var nodesToWalk = [NodeToWalk]()
		// The mocked type's own tree is walked first: it is what the mock builds above its promoted children's trees.
		walkedNodes.insert(NodeVisit(node: mockedTypeNode.identity, hidingPropertiesReadByLabel: [:], requiredPropertiesReadAboveByLabel: [:], declaredLabels: []))
		nodesToWalk.append(NodeToWalk(
			node: mockedTypeNode,
			tree: .mockedType,
			chain: [mockedTypeNode.instantiable.concreteInstantiable],
			hidingReceivesByLabel: [:],
			requiredReceivesAboveByLabel: [:],
			declaredLabels: [],
		))
		for (_, promotedNode) in promotedChildren
			where walkedNodes.insert(NodeVisit(node: promotedNode.identity, hidingPropertiesReadByLabel: [:], requiredPropertiesReadAboveByLabel: [:], declaredLabels: [])).inserted
		{
			let promotedType = promotedNode.instantiable.concreteInstantiable
			nodesToWalk.append(NodeToWalk(
				node: promotedNode,
				tree: .promotedDependency(promotedType),
				chain: [promotedType],
				hidingReceivesByLabel: [:],
				requiredReceivesAboveByLabel: [:],
				declaredLabels: [],
			))
		}
		var receivesPassedNil = MockReceivesPassedNil()
		// The node walked next is the last one on the stack, so the first goes last.
		nodesToWalk.reverse()
		while let nodeToWalk = nodesToWalk.popLast() {
			let node = nodeToWalk.node
			let (labelsDeclaredByNode, receives) = declaredLabelsAndReceivesFromAbove(of: node.instantiable, publicMockCall: node.publicMockCall)
			var receivesByLabel = [String: [HidingReceive]]()
			for receive in receives
				where labels.contains(receive.property.label) && !nodeToWalk.declaredLabels.contains(receive.property.label)
			{
				let receivesAbove = nodeToWalk.hidingReceivesByLabel[receive.property.label, default: []]
				let earlierReceives = receivesAbove + receivesByLabel[receive.property.label, default: []]
				let propertiesRead = receive.propertiesRead
				func isHiddenBy(_ earlierReceive: HidingReceive) -> Bool {
					earlierReceive.isRequired && !oneDeclarationFulfills(propertiesRead, and: earlierReceive.propertiesRead)
				}
				let hidingReceive: (receive: HidingReceive, isOnItsOwnType: Bool)? = if !receive.isRequired {
					nil
				} else if let hidingReceiveIndex = earlierReceives.firstIndex(where: isHiddenBy) {
					(earlierReceives[hidingReceiveIndex], hidingReceiveIndex >= receivesAbove.count)
				} else {
					nodeToWalk.requiredReceivesAboveByLabel[receive.property.label]?.first(where: isHiddenBy).map { ($0, false) }
				}
				if let hidingReceive {
					throw DependencyTreeGeneratorError.receivedPropertyHiddenInMockTree(.init(
						property: receive.property,
						declarationLocation: receive.dependency.declarationLocation,
						mockedType: instantiable.concreteInstantiable,
						tree: nodeToWalk.tree,
						hidingProperty: hidingReceive.receive.property,
						hidingDeclarationLocation: hidingReceive.receive.dependency.declarationLocation,
						hidingType: hidingReceive.receive.hidingType,
						isHiddenOnItsOwnType: hidingReceive.isOnItsOwnType,
						chain: nodeToWalk.chain,
					))
				} else {
					receivesByLabel[receive.property.label, default: []].append(receive)
				}
			}
			let nodeType = node.instantiable.concreteInstantiable
			for (label, receivesOfLabel) in receivesByLabel {
				var requiredPropertiesReadBeneath: [Set<Property>]?
				for receive in receivesOfLabel where !receive.isRequired {
					let propertiesRead = receive.propertiesRead
					func pins(_ requiredReceivePropertiesRead: Set<Property>) -> Bool {
						!oneDeclarationFulfills(propertiesRead, and: requiredReceivePropertiesRead)
					}
					let isPinnedWhereverBuilt: Bool
					if receivesOfLabel.contains(where: { $0.isRequired && pins($0.propertiesRead) }) {
						isPinnedWhereverBuilt = true
					} else {
						let propertiesReadBeneath = requiredPropertiesReadBeneath ?? propertiesReadByRequiredReceives(of: label, beneath: node)
						requiredPropertiesReadBeneath = propertiesReadBeneath
						isPinnedWhereverBuilt = propertiesReadBeneath.contains(where: pins)
					}
					if isPinnedWhereverBuilt {
						receivesPassedNil.pinnedWhereverBuilt[label, default: [:]][nodeType, default: []].insert(receive.property)
					} else if nodeToWalk.requiredReceivesAboveByLabel[label, default: []].contains(where: { pins($0.propertiesRead) }) {
						receivesPassedNil.labelsPinnedFromAbove.insert(label)
					}
				}
			}
			var hidingReceivesByLabel = nodeToWalk.hidingReceivesByLabel.merging(receivesByLabel) { _, receivesOfNode in receivesOfNode }
			var requiredReceivesAboveByLabel = nodeToWalk.requiredReceivesAboveByLabel
			for (label, receivesOfLabel) in receivesByLabel {
				for receive in receivesOfLabel where receive.isRequired {
					let propertiesRead = receive.propertiesRead
					if !requiredReceivesAboveByLabel[label, default: []].contains(where: { $0.propertiesRead == propertiesRead }) {
						requiredReceivesAboveByLabel[label, default: []].append(receive)
					}
				}
			}
			var declaredLabels = nodeToWalk.declaredLabels
			for label in labelsDeclaredByNode where labels.contains(label) {
				declaredLabels.insert(label)
				hidingReceivesByLabel[label] = nil
				requiredReceivesAboveByLabel[label] = nil
			}
			let hidingPropertiesReadByLabel = hidingReceivesByLabel.mapValues { $0.map(\.propertiesRead) }
			let requiredPropertiesReadAboveByLabel = requiredReceivesAboveByLabel.mapValues { $0.map(\.propertiesRead) }
			let firstChildIndex = nodesToWalk.endIndex
			for (_, child) in node.instantiatedChildren
				where walkedNodes.insert(NodeVisit(node: child.identity, hidingPropertiesReadByLabel: hidingPropertiesReadByLabel, requiredPropertiesReadAboveByLabel: requiredPropertiesReadAboveByLabel, declaredLabels: declaredLabels)).inserted
			{
				nodesToWalk.append(NodeToWalk(
					node: child,
					tree: nodeToWalk.tree,
					chain: nodeToWalk.chain + [child.instantiable.concreteInstantiable],
					hidingReceivesByLabel: hidingReceivesByLabel,
					requiredReceivesAboveByLabel: requiredReceivesAboveByLabel,
					declaredLabels: declaredLabels,
				))
			}
			// The node walked next is the last one on the stack, so the first child goes last.
			nodesToWalk.reverseElements(from: firstChildIndex)
		}
		if !receivesPassedNil.labelsPinnedFromAbove.isEmpty {
			// The mocked type's own receives are above its own children, not above the children it promotes, whose trees
			// production builds above it.
			for (promotedProperty, _) in promotedChildren {
				receivesPassedNil.promotedProperties.insert(promotedProperty)
			}
		}
		return receivesPassedNil
	}
}

extension DependencyTreeGenerator {
	// MARK: Section H: the constructions of the mock's tree

	/// The check of the constructions a mock root's tree emits, from its promotion plan, as `promoteMockRootScope` runs it
	/// on its scopes: every construction the emitting module cannot reach, reported together.
	static func validateConstructions(
		inMockTreeOf plan: MockRootPromotionPlan,
		rows: any PromotionRows,
		emittingModule: EmittingModule,
		extendedTypes: ExtendedTypeDeclarations,
		compilesGeneratedMocks: Bool,
	) throws {
		let instantiable = plan.instantiable
		// The mock of a type declared in this module refers to its tree from the type's declaration; the mock of a type
		// this module lists in `additionalMocksToGenerate`, from the `#SafeDIConfiguration` that lists it.
		let rootReferenceLocation = instantiable.sourceFilePath.map(emittingModule.isOwnFile) ?? false
			? instantiable.declarationLocation
			: emittingModule.additionalMocksToGenerateLocation
		let constructions = mockConstructions(
			inTreeRootedAt: PromotionTreeNode.mockRoot(of: plan, rows: rows),
			rootIsConstructedWithMockMethod: instantiable.mockInitializer != nil,
			rootReferenceLocation: rootReferenceLocation,
			emittingModule: emittingModule,
			extendedTypes: extendedTypes,
			walksFillsOfPublicMockCalls: compilesGeneratedMocks,
		)
		GenerationWork.record(constructions.count, by: .promotingMockRoot)
		let inaccessibleConstructions = inaccessibleConstructions(
			constructions,
			from: emittingModule,
			extendedTypes: extendedTypes,
			mockRoot: DependencyTreeGeneratorError.InaccessibleConstruction.MockRoot(type: instantiable.concreteInstantiable, declarationLocation: instantiable.declarationLocation),
		)
		guard inaccessibleConstructions.isEmpty else {
			throw DependencyTreeGeneratorError.inaccessibleConstructions(inaccessibleConstructions)
		}
	}

	/// `constructions(inTreeRootedAt:rootIsConstructedWithMockMethod:rootReferenceLocation:isMock:emittingModule:extendedTypes:leavingOut:walksFillsOfPublicMockCalls:)`
	/// of a mock's tree, over its nodes. A mock's tree has no seam candidate and builds no seam inline, so every path
	/// agrees on none.
	private static func mockConstructions(
		inTreeRootedAt root: PromotionTreeNode,
		rootIsConstructedWithMockMethod: Bool,
		rootReferenceLocation: Dependency.DeclarationLocation?,
		emittingModule: EmittingModule,
		extendedTypes: ExtendedTypeDeclarations,
		walksFillsOfPublicMockCalls: Bool,
	) -> [Construction] {
		struct ConstructionKey: Hashable {
			let node: PromotionTreeNode.Identity
			let usesMockMethod: Bool
		}
		func candidate(of instantiable: Instantiable) -> PublicMockCandidate? {
			publicMockCandidate(of: instantiable, emittingModule: emittingModule, extendedTypes: extendedTypes)
		}
		var constructionsByKey = [ConstructionKey: Construction]()
		var nodesToWalk = [(node: root, usesMockMethod: rootIsConstructedWithMockMethod, referenceLocation: rootReferenceLocation, publicMockCandidate: candidate(of: root.instantiable), isInMockFill: false)]
		while let (node, usesMockMethod, referenceLocation, publicMockCandidate, isInMockFill) = nodesToWalk.popLast() {
			let key = ConstructionKey(node: node.identity, usesMockMethod: usesMockMethod)
			let walkedConstruction = constructionsByKey[key]
			let isEarliestPath = walkedConstruction.map { Dependency.DeclarationLocation.precedesInSourceOrder(referenceLocation, $0.referenceLocation) } ?? true
			guard isEarliestPath else { continue }
			constructionsByKey[key] = Construction(
				instantiable: node.instantiable,
				usesMockMethod: usesMockMethod,
				referenceLocation: referenceLocation,
				isSeamLeaf: node.seamCall != nil,
				extendedTypes: extendedTypes,
				publicMockCandidate: publicMockCandidate,
			)
			let isDeclaredInOwnFile = node.instantiable.sourceFilePath.map(emittingModule.isOwnFile) ?? false
			for (property, child) in node.instantiatedChildren {
				// A dependency the mock promotes to its root, or retypes there, is declared by no type of the tree.
				let childReferenceLocation = isDeclaredInOwnFile
					? node.instantiable.dependencies.first(where: { $0.property == property })?.declarationLocation ?? referenceLocation
					: referenceLocation
				nodesToWalk.append((
					node: child,
					usesMockMethod: child.instantiable.mockReturnTypeIsCompatible(withPropertyType: property.typeDescription.asInstantiatedType),
					referenceLocation: childReferenceLocation,
					// A mock's fill offers only the remedy its production twin's error offers: widening the declaration.
					publicMockCandidate: isInMockFill ? nil : publicMockCandidate ?? candidate(of: child.instantiable),
					isInMockFill: isInMockFill,
				))
			}
			if walksFillsOfPublicMockCalls {
				for (hole, fill) in node.holeFills {
					nodesToWalk.append((
						node: fill,
						usesMockMethod: fill.instantiable.mockReturnTypeIsCompatible(withPropertyType: hole.property.typeDescription.asInstantiatedType),
						referenceLocation: referenceLocation,
						publicMockCandidate: nil,
						isInMockFill: true,
					))
				}
			}
		}
		return Array(constructionsByKey.values)
	}
}

/// What the records path's checks of sections D, F and H find for one mock root, as text, where a test compares them
/// with the Scope path's (`MockRootPromotionObservation.comparesChecks`). `nil` for a check the Scope path does not run.
struct MockRootPromotionCheckOutcomes {
	/// What a check that throws nothing finds.
	static let passes = "passes"

	/// `receivesPassedNil` as text: the checks of the promoted trees pass on it.
	static func text(of receivesPassedNil: MockReceivesPassedNil) -> String {
		var lines = [passes]
		for (label, pinnedByType) in receivesPassedNil.pinnedWhereverBuilt.sorted(by: { $0.key < $1.key }) {
			for (type, properties) in pinnedByType.sorted(by: { $0.key.asSource < $1.key.asSource }) {
				lines.append("pinned wherever built \(label) on \(type.asSource): \(properties.map(\.asSource).sorted().joined(separator: ", "))")
			}
		}
		lines.append("labels pinned from above: \(receivesPassedNil.labelsPinnedFromAbove.sorted().joined(separator: ", "))")
		lines.append("promoted: \(receivesPassedNil.promotedProperties.map(\.asSource).sorted().joined(separator: ", "))")
		return lines.joined(separator: "\n")
	}

	let declarations: String?
	let promotedTrees: String?
	let constructions: String?
}

extension DependencyTreeGenerator {
	/// The record of the mock root `plan` promotes, frozen from the plan in `frozenScopeMap`, the map the plan's rows
	/// read (section I of promotion off Scope): the mocked type's own record's properties, then each promoted child, built
	/// from its record, so no `Scope` of the root is made or walked.
	static func freezingMockRoot(of plan: MockRootPromotionPlan, in frozenScopeMap: FrozenScopeMap) -> (table: ScopeTable, record: ScopeRecord) {
		frozenScopeMap.freezing(
			mockRootOf: plan.instantiable,
			ownRecord: plan.rootRecord,
			ownChildProperties: plan.ownChildProperties,
			promoted: plan.promoted.map { child in
				(property: child.property, id: child.id, erasedToConcreteExistential: child.erasedToConcreteExistential)
			},
		)
	}
}

extension MockRootPromotionCheckOutcomes {
	/// What generation reads of a mock root's record, frozen in `table`, as text in which each record the root builds is
	/// named by its concrete type, never by its position, so that a root frozen from its `Scope` and one frozen from its
	/// plan compare.
	static func text(ofMockRoot record: ScopeRecord, in table: ScopeTable) -> String {
		var lines = ["mock root \(record.instantiable.concreteInstantiable.asSource)"]
		for propertyToGenerate in record.propertiesToGenerate {
			if case let .instantiated(property, id, erasedToConcreteExistential, _) = propertyToGenerate {
				lines.append("instantiated \(property.asSource) \(table[id].instantiable.concreteInstantiable.asSource) erased \(erasedToConcreteExistential)")
			} else {
				// A hole or an alias names no record.
				lines.append("\(propertyToGenerate)")
			}
		}
		lines.append("call \(record.seamCall != nil) \(record.publicMockCall != nil) \(record.holeArguments.count) \(false) \(record.isUnavailableDependency) \(record.builtInlineSeamComment ?? "")")
		lines.append("labels \(record.declaredLabels.sorted().joined(separator: ", "))")
		lines.append("declares \(record.propertiesToDeclare.map(\.asSource).sorted().joined(separator: ", "))")
		lines.append("not generated \(record.instantiatedDependenciesNotGenerated.map(\.property.asSource).joined(separator: ", "))")
		lines.append("forwarded instances \(record.forwardedLazilyInstantiatedInstanceProperties.map(\.asSource).joined(separator: ", "))")
		lines.append("declared instances \(record.declaredLazilyInstantiatedInstanceProperties.map(\.asSource).sorted().joined(separator: ", "))")
		for (property, forms) in record.sortedDeclaredPropertyForms {
			lines.append("forms of \(property.asSource): \(forms.map(\.asSource).sorted().joined(separator: ", "))")
		}
		lines.append("holds call \(record.holdsCall) holds Sendable wrapper \(record.holdsSendableWrapper)")
		lines.append("fill fields empty \(record.labelsSomeInnerRouteLacksBySite.isEmpty) \(record.caseFieldsByCaseKey.isEmpty) \(record.fillReceivedProperties.isEmpty) \(record.fillLabelsReadOnlyIfAvailable.isEmpty) \(true)")
		for property in record.propertiesToDeclare.sorted() {
			lines.append("created binding of \(property.asSource): \(record.createdBinding(of: property)?.asSource ?? "none")")
		}
		return lines.joined(separator: "\n")
	}
}
