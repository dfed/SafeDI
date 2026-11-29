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

/// The values side of `TypeFactsPublicMockTierOmissionFold`: what each call omits, by IDs, and the omissions it found,
/// spelled. The only place the fold's inputs and results meet properties and labels.
enum TypeFactsPublicMockTierOmissions {
	/// The omissions of public mock tiers in one mock world's graph, folded.
	static func omissions(of facts: TypeFactsGraph) -> [ScopeGenerator.PublicMockTierOmission] {
		let nodes = facts.graph.nodes
		let callNodes = nodes.indices.filter { nodes[$0].key.leaf == .none && nodes[$0].scope.publicMockCall != nil }
		guard !callNodes.isEmpty else { return [] }
		var labelIDByText = [String: Int32]()
		for (id, text) in facts.labelTexts.enumerated() {
			labelIDByText[text] = Int32(id)
		}
		var propertyIDByProperty = [Property: Int32]()
		for (id, property) in facts.propertyTable.enumerated() where propertyIDByProperty[property] == nil {
			propertyIDByProperty[property] = Int32(id)
		}
		var omittedParameters = [Int32: [TypeFactsPublicMockTierOmissionFold.OmittedParameter]]()
		for callNode in callNodes {
			let scope = nodes[callNode].scope
			guard let publicMockCall = scope.publicMockCall else { continue }
			for (index, parameter) in publicMockCall.omittedParameters.enumerated() {
				// The leaf receives the parameter only if available, as its optional form.
				guard case let .received(property, _) = parameter.role,
				      let leafDependency = scope.instantiable.dependencies.first(where: { $0.property.label == property.label }),
				      let label = labelIDByText[property.label]
				else { continue }
				omittedParameters[Int32(callNode), default: []].append(TypeFactsPublicMockTierOmissionFold.OmittedParameter(
					index: Int32(index),
					label: label,
					unwrappedProperty: propertyIDByProperty[leafDependency.property.asUnwrappedProperty] ?? -1,
				))
			}
		}
		let fold = TypeFactsPublicMockTierOmissionFold(facts: facts, omittedParameters: omittedParameters)
		return fold.found.compactMap { found in
			let scope = nodes[Int(found.callNode)].scope
			guard let publicMockCall = scope.publicMockCall,
			      case let .received(receivedProperty, _) = publicMockCall.omittedParameters[Int(found.parameterIndex)].role
			else { return nil }
			return ScopeGenerator.PublicMockTierOmission(
				publicMockCall: publicMockCall,
				parameter: publicMockCall.omittedParameters[Int(found.parameterIndex)],
				receivedProperty: receivedProperty,
				providerProperty: facts.propertyTable[Int(found.providerProperty)],
				providerDeclaringType: facts.typeTable[Int(found.providerDeclaringType)],
				providerDeclarationLocation: found.providerLocation >= 0 ? facts.declarationLocations[Int(found.providerLocation)] : nodes[Int(found.providerFallbackNode)].scope.instantiable.declarationLocation,
				providerIsHandedToFill: found.providerIsHandedToFill,
			)
		}
	}
}

/// The omissions the fold finds of each mock root's world beside those the walk of its generator tree finds, handed to
/// `comparesWalk`, which the tests set, never the tool: the two must give the same diagnostics, on every test and fuzzer
/// graph.
public enum TypeFactsPublicMockTierOmissionsObservation {
	@TaskLocal public static var comparesWalk: TaskLocalFunction<@Sendable (TypeFactsPublicMockTierOmissionsComparison) -> Void>?
}

/// One module's omission diagnostics, from the fold and from the walk, each as the module's error lists them.
public struct TypeFactsPublicMockTierOmissionsComparison: Sendable {
	public let folded: [String]
	public let walked: [String]
}
