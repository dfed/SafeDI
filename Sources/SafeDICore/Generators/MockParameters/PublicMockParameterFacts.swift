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

/// What the parameters of a public mock need of its tree beside what every mock's do (`MockParameterFacts`), worked out once
/// for the module: the modules of the types that receive each label, which decide the narrowest tier that takes a value.
///
/// Every row is keyed by a declaration, never by a root, and holds a label once per module whose types receive it. So the
/// work and the memory here grow with the module's declarations times the labels a declaration's subtree receives, and
/// with no number of public mocks.
struct PublicMockParameterFacts {
	/// A label, and a module that declares a type that receives it: `nil` for a type no module's info names.
	private struct Receiver {
		let label: String
		let moduleName: String?
	}

	/// What the plan of a public mock reads of the calls of other modules' public mocks its tree makes.
	private enum CallItem: Hashable, Sendable {
		/// A property the called mock receives that the call omits.
		case omits(Property)
		/// A property a call passes that the called mock builds when passed `nil`, with the wrapper it builds of it.
		case buildsWhenNil(Property, wrapper: Property?)
	}

	init(facts: MockParameterFacts, context: PublicMockContext) {
		// Each receiver once: its label's ID, and above it the ID of its module, or of no module.
		var receiverKeys = TypeFactsInterner<Int64>()
		var labelIDs = TypeFactsInterner<String>()
		var moduleIDs = TypeFactsInterner<String>()
		var receivers = [Receiver]()
		let ownReceivers = facts.graph.nodes.map { node -> [Int32] in
			// A mock root's own type is of the module that generates the mock, which every tier admits.
			guard node.property != nil, node.key.leaf == .none else { return [] }
			let moduleName = context.moduleNameByType[node.scope.instantiable.concreteInstantiable]
			var labels = [String]()
			for dependency in node.scope.instantiable.dependencies {
				switch dependency.source {
				case .received:
					labels.append(dependency.property.label)
				case let .aliased(fulfillingProperty, _, _):
					labels.append(fulfillingProperty.label)
				case .instantiated, .forwarded:
					break
				}
			}
			let moduleID = moduleName.map { Int64(moduleIDs.id(of: $0)) + 1 } ?? 0
			return labels.map { label in
				let (id, isNew) = receiverKeys.insertingID(of: moduleID << 32 | Int64(labelIDs.id(of: label)))
				if isNew {
					receivers.append(Receiver(label: label, moduleName: moduleName))
				}
				return id
			}
		}
		let states = MockParameterStates(targets: facts.children.map { children in children.built.map { Int32($0.node) } })
		receiverRows = states.folded(columnCount: receivers.count, ownReceivers)
		self.receivers = receivers

		// A call's fills are built right after it, before its children.
		let nodes = facts.graph.nodes
		let callTargets = nodes.indices.map { node in
			(nodes[node].scope.publicMockCall == nil ? [] : facts.fills.fillTargets(ofCallAt: node)) + facts.children[node].built.map { Int32($0.node) }
		}
		var items = TypeFactsInterner<CallItem>()
		let ownItems = nodes.map { node -> [Int32] in
			guard let call = node.scope.publicMockCall else { return [] }
			var ownItems = [Int32]()
			for parameter in call.omittedParameters {
				switch parameter.role {
				case let .received(property, _):
					ownItems.append(items.id(of: .omits(property)))
				case .forwarded, .constructionDefault, .overrides, .optionalBuilder:
					break
				}
			}
			for parameter in call.passedParameters where parameter.isBuiltWhenNil && parameter.dependency.source == .received(onlyIfAvailable: true) {
				ownItems.append(items.id(of: .buildsWhenNil(parameter.dependency.property.asUnwrappedProperty, wrapper: parameter.builtWrapper)))
			}
			return ownItems
		}
		let callStates = MockParameterStates(targets: callTargets)
		callItems = MockParameterLists(states: callStates, items: items.values, ownItems: ownItems, rows: callStates.folded(columnCount: items.values.count, ownItems), children: callTargets)
		self.facts = facts
		self.context = context
	}

	/// The parameters of the public mock of `instantiable`, whose tree has the names `names` and which takes `builders` for
	/// its own places.
	static func parameters(
		of instantiable: Instantiable,
		names: MockParameterFacts.RootNames,
		builders: DependencyTreeGenerator.ShapedBuilders?,
		mockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault],
	) -> MockRootParameters {
		var inputs = names.inputs
		inputs.mockBuilders = builders
		return ScopeGenerator.mockRootParameters(instantiable: instantiable, mockDefaults: mockDefaults, treeNames: names.treeNames.names, inputs: inputs)
	}

	/// The modules of the types that receive each label in the tree of the root at `index` of the facts' roots.
	func receiverModulesByLabel(ofRoot index: Int) -> [String: Set<String?>] {
		var receiverModulesByLabel = [String: Set<String?>]()
		for column in receiverRows.columns(of: Int32(facts.roots[index])) {
			let receiver = receivers[Int(column)]
			receiverModulesByLabel[receiver.label, default: []].insert(receiver.moduleName)
		}
		return receiverModulesByLabel
	}

	/// The plan of the public mock of `instantiable`, the root at `index` of the facts' roots, whose tree has the names `names`
	/// and which takes `parameters`.
	func plan(
		ofRoot index: Int,
		instantiable: Instantiable,
		names: MockParameterFacts.RootNames,
		parameters: MockRootParameters,
	) -> PublicMockPlan {
		let parameterNames = ScopeGenerator.mockRootParameterNames(of: parameters)
		let root = facts.roots[index]
		let rootLevelProperties = facts.children[root].built.map(\.property)
		// The first call that omits each property, and the first that builds each when passed `nil`, answer as every call does.
		var calls = [PublicMockCall]()
		var isListed = Set<Int32>()
		for (_, node) in callItems.itemsWithStates(from: facts.children[root].built.map { Int32($0.node) }) where isListed.insert(node).inserted {
			if let call = facts.graph.nodes[Int(node)].scope.publicMockCall {
				calls.append(call)
			}
		}
		var plan = ScopeGenerator.publicMockPlan(
			of: instantiable,
			forwardedDependencies: parameters.forwardedDependencies,
			forwardedDefaults: parameters.forwardedParameterDefaults,
			rootDefaultParameters: parameters.rootDefaultParameters,
			flatReceivedParameters: zip(parameters.flatReceivedProperties, parameterNames.flatReceivedNames).map { (property: $0, name: $1) },
			flatReceivedParameterMockDefaults: parameters.flatReceivedParameterMockDefaults,
			flatUncoveredParameters: parameters.flatUncoveredParameters,
			promotedNodes: ScopeGenerator.publicMockPromotedProperties(of: instantiable, amongRootLevelProperties: rootLevelProperties).map { property in
				(property: property, name: ScopeGenerator.disambiguatedLabel(for: property, labelMap: parameters.rootLabelMap))
			},
			onlyIfAvailableOverrides: parameterNames.onlyIfAvailableOverrides,
			wrapperParameterByInstance: parameters.publicMockWrapperParameterByInstance,
			calls: PublicMockPlanCalls(calls: calls),
			builders: parameters.mockBuilders,
			hasOverrides: !rootLevelProperties.isEmpty,
			typesDeclaredEscaping: parameters.typesDeclaredEscaping,
			receiverModulesByLabel: receiverModulesByLabel(ofRoot: index),
			filledFamilies: ScopeGenerator.publicMockFilledFamilies(ofWorldNames: names.treeNames.names),
			context: context,
		)
		plan.noTierParameters = ScopeGenerator.noTierParameters(ofCalls: calls, leftOut: parameters.receivedOnlyByPublicMockCallsLeftOut)
		return plan
	}

	/// Who receives each of `labels` in the tree of each public mock.
	func receivers(ofLabels labels: Set<String>) -> PublicMockReceivers {
		PublicMockReceivers(facts: facts, labels: labels)
	}

	private let facts: MockParameterFacts
	let context: PublicMockContext
	private let receivers: [Receiver]
	private let receiverRows: MockParameterStates.Rows
	private let callItems: MockParameterLists<CallItem>
}

extension PublicMockPlanCalls {
	/// `calls`, in tree order.
	fileprivate init(calls: [PublicMockCall]) {
		self.calls = calls
	}
}
