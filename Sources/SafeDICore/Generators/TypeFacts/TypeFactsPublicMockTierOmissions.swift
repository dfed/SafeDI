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

/// The values a mock world holds for parameters that tiers of other modules' public mocks it calls omit, folded from the
/// world's graph by IDs, rather than walked from its generator tree (`ScopeGenerator.publicMockTierOmissions(ofTreeRootedAt:)`).
///
/// At each edge into a declaration that calls a public mock, for each parameter the call's tier omits that the call's leaf
/// receives, the fold finds the label's nearest binding scope on every path: a node that binds the label at all, or, along
/// a fill edge, the fill's scope, which binds the fields of its struct and builds the filled property. In that scope, the
/// first binding of the label that provides the leaf's unwrapped form is the provider, as the walk takes it. A provider the
/// scope binds at or after the edge the path leaves it by is still to be built, or being built, where the call is made:
/// generation passes the leaf `nil`, so nothing is omitted. A field a fill binds is always bound before the fill's tree.
///
/// The module's error lists every root's omissions together and reports each distinct diagnostic once, sorted by source
/// location, so the fold owes the walk the same set. Calls and fills are never shared between mock worlds
/// (`MockWorldsTable`), so every call and every declaration above it is in its world's own graph.
///
/// The fold reads IDs only. `TypeFactsPublicMockTierOmissions+Values.swift` hands it each call's omitted parameters by
/// label and unwrapped property ID, and spells what it finds.
struct TypeFactsPublicMockTierOmissionFold: Sendable {
	/// A parameter a call's tier omits that the call's leaf receives.
	struct OmittedParameter: Sendable {
		/// The parameter's position among the call's omitted parameters.
		let index: Int32
		let label: Int32
		/// The property ID of the leaf's receive, unwrapped, or -1 where the world interned no such property: then no binding
		/// provides it.
		let unwrappedProperty: Int32
	}

	/// What the fold found: the provider whose value a call drops.
	struct Found: Equatable, Sendable {
		let callNode: Int32
		/// The parameter's position among the call's omitted parameters.
		let parameterIndex: Int32
		let providerProperty: Int32
		/// The type ID that declares the provider.
		let providerDeclaringType: Int32
		/// The index of the provider's location in `TypeFactsGraph.declarationLocations`, or -1 for the location of
		/// `providerFallbackNode`'s type.
		let providerLocation: Int32
		let providerFallbackNode: Int32
		let providerIsHandedToFill: Bool
	}

	/// - Parameter omittedParameters: Each call node's omitted parameters its leaf receives, by node.
	init(facts: TypeFactsGraph, omittedParameters: [Int32: [OmittedParameter]]) {
		guard !omittedParameters.isEmpty else {
			found = []
			return
		}
		let graph = facts.graph
		let nodeCount = graph.nodes.count
		let propertyFacts = facts.propertyFacts
		var sourceByEdge = [Int32](repeating: 0, count: graph.edgeCount)
		var edgesInto = [[Int32]](repeating: [], count: nodeCount)
		for node in 0..<nodeCount {
			for edge in graph.edgeIndices(from: node) {
				sourceByEdge[edge] = Int32(node)
				edgesInto[Int(graph.edgeTargets[edge])].append(Int32(edge))
			}
		}
		var fillIndexByEdge = [Int32: Int]()
		for (fillIndex, fill) in facts.fills.enumerated() {
			fillIndexByEdge[fill.edge] = fillIndex
		}
		var nodesByComponent = [[Int]](repeating: [], count: graph.componentCount)
		for node in 0..<nodeCount {
			nodesByComponent[graph.component(of: node)].append(node)
		}

		func provides(_ property: Int32, _ unwrappedProperty: Int32) -> Bool {
			guard unwrappedProperty >= 0 else { return false }
			if propertyFacts.unwrapped[Int(property)] == unwrappedProperty {
				return true
			}
			let instance = propertyFacts.instances[Int(property)]
			return instance >= 0 && propertyFacts.unwrapped[Int(instance)] == unwrappedProperty
		}
		/// Whether the scope the path leaves by `edge` binds `label`: a fill's scope for a fill edge, else the edge's source.
		func bindsLabel(along edge: Int32, _ label: Int32) -> Bool {
			if let fillIndex = fillIndexByEdge[edge] {
				let filledProperty = facts.nodeProperties[Int(graph.edgeTargets[Int(edge)])]
				return (filledProperty >= 0 && propertyFacts.labels[Int(filledProperty)] == label)
					|| facts.fillBoundFields(ofFillAt: fillIndex).contains { propertyFacts.labels[Int($0)] == label }
			} else {
				return facts.worldBindings(of: Int(sourceByEdge[Int(edge)])).contains { $0.label == label }
			}
		}

		var referencesByNode = [Set<FoundLocation>?](repeating: nil, count: nodeCount)
		var fillReferencesByNode = [Set<FoundLocation>??](repeating: nil, count: nodeCount)
		/// The edges whose scope is the nearest to bind `label` above each node, on every path to it.
		var contextsByLabel = [Int32: [Set<Int32>]]()
		func contexts(ofLabel label: Int32) -> [Set<Int32>] {
			if let contexts = contextsByLabel[label] {
				return contexts
			}
			var contexts = [Set<Int32>](repeating: [], count: nodeCount)
			// Components are numbered sinks first, so the root's comes last; a cycle's members settle together.
			for component in nodesByComponent.reversed() {
				let isCycle = component.count > 1 || edgesInto[component[0]].contains { sourceByEdge[Int($0)] == Int32(component[0]) }
				var changed = true
				while changed {
					changed = false
					for node in component {
						var nodeContexts = contexts[node]
						for edge in edgesInto[node] {
							if bindsLabel(along: edge, label) {
								nodeContexts.insert(edge)
							} else {
								nodeContexts.formUnion(contexts[Int(sourceByEdge[Int(edge)])])
							}
						}
						if nodeContexts.count != contexts[node].count {
							changed = isCycle
							contexts[node] = nodeContexts
						}
					}
				}
			}
			contextsByLabel[label] = contexts
			return contexts
		}

		/// Where a fill passed along `edge` locates a value it binds: where the scope that makes the outermost call declares
		/// the dependency that leads to it, by each path.
		func references(ofCallAt callNode: Int) -> Set<FoundLocation> {
			if let references = referencesByNode[callNode] {
				return references
			}
			// A cycle of calls inside fills reaches the call again before it settles, by no other path.
			referencesByNode[callNode] = []
			var callReferences = Set<FoundLocation>()
			for edge in edgesInto[callNode] {
				let parent = Int(sourceByEdge[Int(edge)])
				if fillIndexByEdge[edge] != nil {
					callReferences.formUnion(references(ofCallAt: parent))
				} else if let insideFill = fillReferences(of: parent) {
					callReferences.formUnion(insideFill)
				} else {
					callReferences.insert(location(ofChildAt: edge))
				}
			}
			referencesByNode[callNode] = callReferences
			return callReferences
		}
		/// The references of the outermost calls whose fills hold `node`, or `nil` for a node no fill holds.
		func fillReferences(of node: Int) -> Set<FoundLocation>? {
			if let references = fillReferencesByNode[node] {
				return references
			}
			// A cycle inside a fill reaches the node again before it settles: its members are held by no other fill.
			fillReferencesByNode[node] = .some(nil)
			var nodeReferences: Set<FoundLocation>?
			for edge in edgesInto[node] {
				let parent = Int(sourceByEdge[Int(edge)])
				let parentReferences = fillIndexByEdge[edge] != nil ? references(ofCallAt: parent) : fillReferences(of: parent)
				if let parentReferences {
					nodeReferences = (nodeReferences ?? []).union(parentReferences)
				}
			}
			fillReferencesByNode[node] = .some(nodeReferences)
			return nodeReferences
		}
		func location(ofChildAt edge: Int32) -> FoundLocation {
			let parent = Int(sourceByEdge[Int(edge)])
			let bindings = facts.worldBindings(of: parent)
			let position = bindings.startIndex + Int(facts.edgeFacts[Int(edge)].bindingsBefore)
			let location = position < bindings.endIndex ? bindings[position].declarationLocation : -1
			return FoundLocation(location: location, fallbackNode: Int32(parent))
		}

		var found = [Found]()
		for (callNode, parameters) in omittedParameters.sorted(by: { $0.key < $1.key }) {
			for parameter in parameters {
				let contexts = contexts(ofLabel: parameter.label)
				for intoCall in edgesInto[Int(callNode)] {
					let callParent = sourceByEdge[Int(intoCall)]
					let sites = bindsLabel(along: intoCall, parameter.label) ? [intoCall] : contexts[Int(callParent)]
					for site in sites.sorted() {
						let source = Int(sourceByEdge[Int(site)])
						if let fillIndex = fillIndexByEdge[site] {
							// The fill's own property is being built where its tree makes the call.
							guard let provider = facts.fillBoundFields(ofFillAt: fillIndex).first(where: { propertyFacts.labels[Int($0)] == parameter.label && provides($0, parameter.unwrappedProperty) }) else { continue }
							for reference in references(ofCallAt: source).sorted() {
								found.append(Found(callNode: callNode, parameterIndex: parameter.index, providerProperty: provider, providerDeclaringType: facts.fills[fillIndex].calledType, providerLocation: reference.location, providerFallbackNode: reference.fallbackNode, providerIsHandedToFill: true))
							}
						} else {
							let bindings = facts.worldBindings(of: source)
							guard let position = bindings.firstIndex(where: { $0.label == parameter.label && provides($0.property, parameter.unwrappedProperty) }),
							      position - bindings.startIndex < Int(facts.edgeFacts[Int(site)].bindingsBefore)
							else { continue }
							let binding = bindings[position]
							// A property no dependency declares, which a mock root promotes, is the type's that makes the call.
							let declaringType = binding.declarationLocation < 0 ? facts.builtTypes[Int(callParent)] : binding.declaringType
							found.append(Found(callNode: callNode, parameterIndex: parameter.index, providerProperty: binding.property, providerDeclaringType: declaringType, providerLocation: binding.declarationLocation, providerFallbackNode: Int32(source), providerIsHandedToFill: false))
						}
					}
				}
			}
		}
		self.found = found
	}

	/// A location the fold found: a declaration's, or the type's of a node.
	struct FoundLocation: Hashable, Comparable, Sendable {
		let location: Int32
		let fallbackNode: Int32

		static func < (lhs: Self, rhs: Self) -> Bool {
			(lhs.location, lhs.fallbackNode) < (rhs.location, rhs.fallbackNode)
		}
	}

	/// Every value found, by call node, parameter and site: compared with the walk's as a set of diagnostics.
	let found: [Found]
}
