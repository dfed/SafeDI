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

extension PublicMockParameterFacts {
	/// The required parameters of a public mock that no `public` tier takes, before the declarations that receive them are
	/// listed.
	typealias OmittedParameter = PublicMockFinding.OmittedRequiredParameter

	/// Each required parameter of the public mock of `instantiable`, the root at `index` of the facts' roots, that no `public`
	/// tier can take, `parameters` the mock's: each with no receivers but a builder's own place.
	func omittedRequiredParameters(ofRoot index: Int, instantiable: Instantiable, parameters: MockRootParameters) -> [OmittedParameter] {
		let ownModules: Set<String?> = [context.moduleName, instantiable.moduleName]
		let receiverModulesByLabel = receiverModulesByLabel(ofRoot: index)
		var omittedParameters = [OmittedParameter]()
		func check(_ property: Property, kind: OmittedParameter.Kind, admitting receiverModules: Set<String?>) {
			let access = context.access(ofTypes: [property.typeDescription], admittedModules: ownModules.union(receiverModules))
			if access.level < .public, let cause = access.cause {
				omittedParameters.append(OmittedParameter(property: property, kind: kind, level: access.level, cause: cause, receivers: []))
			}
		}
		// A parameter with a default is taken as `T? = nil`, which a tier that cannot take it passes.
		for dependency in parameters.forwardedDependencies where parameters.forwardedParameterDefaults[dependency.property.label] == nil {
			check(dependency.property, kind: .forwarded, admitting: [])
		}
		for property in parameters.flatReceivedProperties where parameters.flatReceivedParameterMockDefaults[property] == nil {
			check(property, kind: .received, admitting: receiverModulesByLabel[property.label, default: []])
		}
		for uncovered in parameters.flatUncoveredParameters {
			check(uncovered.property, kind: .instantiated, admitting: receiverModulesByLabel[uncovered.property.label, default: []])
		}
		// A builder is as visible as the places it builds, and reported once per declaration of a place's property.
		var reportedDeclarations = Set<String>()
		for hole in parameters.mockBuilders?.holes ?? [] where hole.tierAccess < .public {
			guard let cause = hole.accessCause,
			      reportedDeclarations.insert("\(hole.ownerType.asSource) \(hole.property.asSource)").inserted
			else { continue }
			let source = Dependency.Source.instantiated(fulfillingTypeDescription: nil, erasedToConcreteExistential: hole.erasedToConcreteExistential)
			omittedParameters.append(OmittedParameter(
				property: hole.property,
				kind: .builder(hole),
				level: hole.tierAccess,
				cause: cause,
				receivers: [(declaringType: hole.ownerType, dependency: Dependency(property: hole.property, source: source, declarationLocation: hole.declarationLocation))],
			))
		}
		return omittedParameters
	}

	/// What the types around `instantiable` keep its public mock from being generated for.
	func enclosingTypeFindings(of instantiable: Instantiable) -> [PublicMockFinding]? {
		ScopeGenerator.publicMockEnclosingTypeFindings(of: instantiable, context: context)
	}

	/// What keeps the public mock of `instantiable`, the root at `index` of the facts' roots that takes `parameters`, from being
	/// generated.
	func findings(ofRoot index: Int, instantiable: Instantiable, parameters: MockRootParameters) -> [PublicMockFinding] {
		if let enclosingTypeFindings = enclosingTypeFindings(of: instantiable) {
			return enclosingTypeFindings
		} else {
			let omittedParameters = omittedRequiredParameters(ofRoot: index, instantiable: instantiable, parameters: parameters)
			return findings(ofRoot: index, instantiable: instantiable, omittedParameters: omittedParameters, receivers: receivers(ofLabels: Set(omittedParameters.map(\.property.label))))
		}
	}

	/// The findings of the public mock of `instantiable`, the root at `index` of the facts' roots, that leaves
	/// `omittedParameters` to no `public` tier, `receivers` holding who receives each.
	func findings(ofRoot index: Int, instantiable: Instantiable, omittedParameters: [OmittedParameter], receivers: PublicMockReceivers) -> [PublicMockFinding] {
		omittedParameters.map { parameter in
			switch parameter.kind {
			case .forwarded, .builder:
				PublicMockFinding.omittedRequiredParameter(parameter, of: instantiable)
			case .received, .instantiated:
				PublicMockFinding.omittedRequiredParameter(
					OmittedParameter(
						property: parameter.property,
						kind: parameter.kind,
						level: parameter.level,
						cause: parameter.cause,
						// An alias receives the property it is fulfilled by.
						receivers: receivers.receivers(ofRoot: index, instantiable: instantiable, label: parameter.property.label)
							.filter { ($0.dependency.source.fulfillingProperty ?? $0.dependency.property).label == parameter.property.label },
					),
					of: instantiable,
				)
			}
		}
	}

	/// The labels of `plan`'s parameters that some tier of the mock omits, whose receivers the modules that call the mock name.
	static func labelsATierOmits(of plan: PublicMockPlan) -> Set<String> {
		var labels = Set<String>()
		for parameter in plan.parameters + plan.noTierParameters {
			if case let .received(property, _) = parameter.role, parameter.access < .public || parameter.nestedOmission != nil {
				labels.insert(property.label)
			}
		}
		return labels
	}

	/// The plan the module of the public mock of `instantiable`, the root at `index` of the facts' roots, stores for the
	/// modules that call it: `plan`, with the receivers of each label a tier omits.
	func ownPlan(ofRoot index: Int, instantiable: Instantiable, plan: PublicMockPlan, parameters: MockRootParameters, receivers: PublicMockReceivers) -> OwnPublicMockPlan {
		var receiversByLabel = [String: [PublicMockReceivers.Receiver]]()
		for label in Self.labelsATierOmits(of: plan) {
			receiversByLabel[label] = receivers.receivers(ofRoot: index, instantiable: instantiable, label: label).filter { $0.dependency.property.label == label }
		}
		return OwnPublicMockPlan(instantiable: instantiable, plan: plan, receiversByLabel: receiversByLabel, typesDeclaredEscaping: parameters.typesDeclaredEscaping)
	}
}
