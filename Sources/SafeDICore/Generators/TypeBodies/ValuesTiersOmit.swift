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

extension TypeBodies {
	/// The values each root's tree holds for parameters that the tiers of the library types it calls omit, or that no tier
	/// takes, by the root's position among `roots`: what the receivers inside the library would be handed were its tree built
	/// inline, and are handed `nil` for instead. A value that several roots' trees hold stands under the first of them, unless
	/// its error names the root. Empty for a module that drops no value, which reports nothing.
	///
	/// A call reads such a parameter from the nearest type above it, on each way there, that declares its label. That type's
	/// declaration gives the value where it is of the parameter's type, or a lazy wrapper of it, and is bound before what leads
	/// to the call. A call inside a library's place is not judged: its ways end at the level the place is filled in.
	///
	/// What gives the calls a value for one property is looked for once, for the calls of every root together, among the types
	/// that some root builds outside every library's place. Whatever builds a type that provides a value builds the call beneath
	/// it, so a value found there is one that each root above the type that provides it drops.
	/// - Parameters:
	///   - signatures: The signature of the library type each root is, by the root's position; `nil` for any other root.
	///   - isReadableFile: Whether the run can read a file a declaration records.
	///   - isOwnFile: Whether a file a declaration records is one of the module's own files.
	func valuesTiersOmit(signatures: [SeamSignature?], isReadableFile: (String) -> Bool, isOwnFile: (String) -> Bool) -> [Int: [ScopeGenerator.SeamTierOmission]] {
		var omissions = [OmittedParameter]()
		for (index, body) in bodies.enumerated() {
			guard case .libraryCall = body.kind, let seamCall = body.scope.seamCall else { continue }
			for (parameters, isNoTierParameter) in [(seamCall.omittedParameters, false), (seamCall.noTierParameters, true)] {
				for parameter in parameters {
					guard let leafDependency = body.scope.instantiable.dependencies.first(where: { $0.property.label == parameter.property.label }) else { continue }
					omissions.append(OmittedParameter(body: index, seamCall: seamCall, parameter: parameter, isNoTierParameter: isNoTierParameter, read: leafDependency.property.asUnwrappedProperty))
				}
			}
		}
		guard !omissions.isEmpty else { return [:] }
		let firstRootByBody = firstRootsAbove()
		var callers = [[Caller]](repeating: [], count: bodies.count)
		for (index, body) in bodies.enumerated() where firstRootByBody[index] != nil {
			for call in body.calls {
				callers[Int(call.body)].append((index, call.spot))
			}
		}
		var signatureByRootBody = [Int: SeamSignature]()
		for (root, signature) in zip(roots, signatures) {
			signatureByRootBody[root] = signature
		}
		var callsByRead = [Property: [Int]]()
		for omission in omissions {
			callsByRead[omission.read, default: []].append(omission.body)
		}
		let providersByRead = callsByRead.reduce(into: [Property: OmittedValueProviders]()) { providersByRead, callsOfRead in
			providersByRead[callsOfRead.key] = providers(of: callsOfRead.key, forCalls: callsOfRead.value, callers: callers, signatureByRootBody: signatureByRootBody, isReadableFile: isReadableFile, isOwnFile: isOwnFile)
		}
		guard !providersByRead.isEmpty else { return [:] }
		let positionsByRootBody = Dictionary(grouping: roots.indices, by: { roots[$0] })
		var steps = 0
		var omissionsByRoot = [Int: [ScopeGenerator.SeamTierOmission]]()
		for omission in omissions {
			guard let providers = providersByRead[omission.read] else { continue }
			for provided in providers.provided(toCall: omission.body) {
				// An error names the root above a provider only where the root is a library type that takes the value from its
				// callers. Nothing in the module calls the body of such a root, so no other root stands above it. Any other error
				// is reported for the first of the roots above.
				let positions = if provided.provider.declaringType == nil {
					positionsByRootBody[provided.bodyARootIsAbove, default: []]
				} else {
					firstRootByBody[provided.bodyARootIsAbove].map { [$0] } ?? []
				}
				steps += 1 + positions.count
				for position in positions {
					omissionsByRoot[position, default: []].append(ScopeGenerator.SeamTierOmission(
						seam: bodies[omission.body].scope.instantiable,
						seamCall: omission.seamCall,
						parameter: omission.parameter,
						isNoTierParameter: omission.isNoTierParameter,
						providerProperty: provided.provider.property,
						providerDeclaringType: provided.provider.declaringType,
						providerDeclarationLocation: provided.provider.location,
						referenceLocation: provided.referenceLocation,
						providerReceivers: provided.provider.receivers,
					))
				}
			}
		}
		GenerationWork.record(steps, by: .judgingValuesTiersOmit)
		return omissionsByRoot
	}

	/// A body of a type that calls another, and the item it makes the call for.
	private typealias Caller = (body: Int, spot: Int32)

	/// A parameter that the tier a library type is called on omits, or that no tier takes.
	private struct OmittedParameter {
		/// The body of the call.
		let body: Int
		let seamCall: SeamCall
		let parameter: SeamSignature.Parameter
		let isNoTierParameter: Bool
		/// What the call would read for it, its type unwrapped.
		let read: Property
	}

	/// The declaration that gives a call the value its tier omits.
	private struct OmittedValueProvider {
		let property: Property
		/// Whether the declaration binds the property as it is spelled, as a rename and a value handed to the type do.
		let isDeclaredBinding: Bool
		/// `nil` for a value the library type whose own tree this is takes from its caller and doesn't declare itself.
		let declaringType: TypeDescription?
		let location: Dependency.DeclarationLocation?
		/// Who in the library's tree receives a value that no type declares.
		var receivers = [SeamSignature.Receiver]()
	}

	/// A value that a call would be handed were the library type's tree built inline.
	private struct ProvidedValue {
		let provider: OmittedValueProvider
		/// Where the module refers to what leads to the call, read only where the provider's file can't be.
		let referenceLocation: Dependency.DeclarationLocation?
		/// Each root above this body drops the value.
		let bodyARootIsAbove: Int
	}

	/// What gives the calls that read one property a value for it, told apart by whether a provider's file can be read: only a
	/// value whose provider's file can't is reported where the module refers to what leads to the call.
	private struct OmittedValueProviders {
		/// The values whose provider's file can be read, by the body of the type that provides each.
		let readable: [Int: ProvidedValue]
		/// The bodies of the types that provide each call's value.
		let providersAbove: ElementsAbove
		/// The values whose provider's file can't be read, one for each place where the module refers to what leads to a call.
		let referred: [ProvidedValue]
		/// The positions among `referred` of each call's values.
		let referredAbove: ElementsAbove

		func provided(toCall call: Int) -> [ProvidedValue] {
			providersAbove[call].sorted().compactMap { readable[$0] } + referredAbove[call].sorted().map { referred[$0] }
		}
	}

	/// The elements that each of some bodies or a body above it holds. Equal sets are kept once, and a body that holds none
	/// of its own beneath callers of one set takes that set, so a chain of them, or layers of bodies that each call every one
	/// of the next, cost a step for each call, however many elements stand above them.
	private struct ElementsAbove {
		/// No element above any body.
		init() {}

		/// - Parameters:
		///   - bodies: The bodies asked about.
		///   - ownElements: The elements a body itself holds.
		///   - callers: The bodies whose elements a body takes.
		init(bodies: [Int], ownElements: [Int: [Int]], callers: (Int) -> [Int]) {
			var steps = 0
			var positionBySet: [Set<Int>: Int] = [[]: 0]
			// A component comes after every component that calls it.
			for component in DependencyTreeGenerator.stronglyConnectedComponents(of: bodies, edges: callers) {
				var elements = Set<Int>()
				var positionsAbove = Set<Int>()
				for body in component {
					elements.formUnion(ownElements[body, default: []])
					steps += ownElements[body, default: []].count
					for caller in callers(body) where !component.contains(caller) {
						positionsAbove.insert(positionByBody[caller, default: 0])
					}
					steps += 1 + callers(body).count
				}
				positionsAbove.remove(0)
				let position: Int
				if elements.isEmpty, positionsAbove.count <= 1 {
					position = positionsAbove.first ?? 0
				} else {
					for positionAbove in positionsAbove {
						elements.formUnion(sets[positionAbove])
						steps += sets[positionAbove].count
					}
					if let positionOfEqualSet = positionBySet[elements] {
						position = positionOfEqualSet
					} else {
						position = sets.count
						positionBySet[elements] = position
						sets.append(elements)
					}
				}
				for body in component {
					positionByBody[body] = position
				}
			}
			GenerationWork.record(steps, by: .judgingValuesTiersOmit)
		}

		subscript(body: Int) -> Set<Int> {
			sets[positionByBody[body, default: 0]]
		}

		/// The different sets, the empty one first.
		private var sets: [Set<Int>] = [[]]
		private var positionByBody = [Int: Int]()
	}

	/// What gives the calls whose bodies are `calls` a value for `read`, on every way to them through `callers`: each body above
	/// them visited once. `nil` where nothing does.
	private func providers(of read: Property, forCalls calls: [Int], callers: [[Caller]], signatureByRootBody: [Int: SeamSignature], isReadableFile: (String) -> Bool, isOwnFile: (String) -> Bool) -> OmittedValueProviders? {
		var providerByBody = [Int: OmittedValueProvider]()
		// The bodies that hand each body met a value, and those above it that declare nothing under the label.
		var providersOfBody = [Int: [Int]]()
		var callersThatPassOn = [Int: [Int]]()
		// What each body met declares under the label, found once, however many of its calls lead to `calls`.
		var declarationByBody = [Int: OmittedValueDeclaration]()
		var visited = Set(calls)
		var toVisit = calls
		var steps = 0
		while let visitedBody = toVisit.popLast() {
			for (caller, spot) in callers[visitedBody] {
				steps += 1
				let body = bodies[caller]
				let declaration: OmittedValueDeclaration
				if let known = declarationByBody[caller] {
					declaration = known
				} else {
					steps += body.items.count
					declaration = body.declaration(ofLabel: read.label, signature: signatureByRootBody[caller])
					declarationByBody[caller] = declaration
				}
				let provider: OmittedValueProvider?
				switch declaration {
				case let .forwarded(position):
					provider = OmittedValueProvider(property: body.forwarded[position], isDeclaredBinding: true, declaringType: body.concreteType, location: body.locationOfDependency(body.forwardedDependencies[position]))
				case let .item(position):
					let item = body.items[position]
					let isBoundBefore = position < Int(spot) && (item.loop < 0 || item.loop != body.items[Int(spot)].loop)
					provider = isBoundBefore ? OmittedValueProvider(property: item.property, isDeclaredBinding: item.isAlias, declaringType: body.concreteType, location: body.locationOfDependency(item.dependency)) : nil
				case let .parameter(parameter):
					let instantiable = body.scope.instantiable
					let ownDependency = instantiable.dependencies.first { $0.property == parameter.property }
					provider = OmittedValueProvider(
						property: parameter.property,
						isDeclaredBinding: true,
						declaringType: ownDependency.map { _ in body.concreteType },
						location: ownDependency?.declarationLocation ?? instantiable.declarationLocation,
						receivers: ownDependency == nil ? parameter.receivers : [],
					)
				case .none:
					provider = nil
					callersThatPassOn[visitedBody, default: []].append(caller)
					if visited.insert(caller).inserted {
						toVisit.append(caller)
					}
				}
				if let provider, TierOmissionLevels.provides(read, provider.property, asDeclaredBinding: provider.isDeclaredBinding) {
					providerByBody[caller] = provider
					providersOfBody[visitedBody, default: []].append(caller)
				}
			}
		}
		GenerationWork.record(steps, by: .judgingValuesTiersOmit)
		guard !providerByBody.isEmpty else { return nil }
		let providersAbove = ElementsAbove(bodies: calls, ownElements: providersOfBody, callers: { callersThatPassOn[$0, default: []] })
		let unreadableProviders = providerByBody.filter { $0.value.location.map { isOwnFile($0.filePath) || isReadableFile($0.filePath) } == false }
		let referred = unreadableProviders.isEmpty ? (values: [], above: ElementsAbove()) : referredValues(
			ofProviders: unreadableProviders,
			toCalls: calls,
			providersOfBody: providersOfBody.mapValues { $0.filter { unreadableProviders[$0] != nil } },
			callersThatPassOn: callersThatPassOn,
			callers: callers,
			isOwnFile: isOwnFile,
		)
		return OmittedValueProviders(
			readable: providerByBody.reduce(into: [:]) { readable, provider in
				guard unreadableProviders[provider.key] == nil else { return }
				readable[provider.key] = ProvidedValue(provider: provider.value, referenceLocation: nil, bodyARootIsAbove: provider.key)
			},
			providersAbove: providersAbove,
			referred: referred.values,
			referredAbove: referred.above,
		)
	}

	/// The values of `providers`, whose files can't be read, one for each place where the module refers to what leads through a
	/// provider to one of `calls`, and the positions of each call's values among them. The place is the nearest dependency above
	/// the call that a type in one of the module's own files declares: between the call and the provider, or above it, where
	/// what a type declares under the label decides nothing. Every root is such a type, so each way has a place.
	private func referredValues(
		ofProviders providers: [Int: OmittedValueProvider],
		toCalls calls: [Int],
		providersOfBody: [Int: [Int]],
		callersThatPassOn: [Int: [Int]],
		callers: [[Caller]],
		isOwnFile: (String) -> Bool,
	) -> (values: [ProvidedValue], above: ElementsAbove) {
		var steps = 0
		func isOwnType(_ body: Int) -> Bool {
			bodies[body].scope.instantiable.sourceFilePath.map(isOwnFile) == true
		}
		func locationOfCall(_ caller: Caller) -> Dependency.DeclarationLocation? {
			bodies[caller.body].locationOfDependency(bodies[caller.body].items[Int(caller.spot)].dependency)
		}
		// Above the providers.
		var places = [Caller]()
		var placesOfBody = [Int: [Int]]()
		var otherCallersOfBody = [Int: [Int]]()
		var visited = Set(providers.keys)
		var toVisit = providers.keys.sorted()
		while let body = toVisit.popLast() {
			for caller in callers[body] {
				steps += 1
				if isOwnType(caller.body) {
					placesOfBody[body, default: []].append(places.count)
					places.append(caller)
				} else {
					otherCallersOfBody[body, default: []].append(caller.body)
					if visited.insert(caller.body).inserted {
						toVisit.append(caller.body)
					}
				}
			}
		}
		let placesAbove = ElementsAbove(bodies: providers.keys.sorted(), ownElements: placesOfBody, callers: { otherCallersOfBody[$0, default: []] })
		var values = [ProvidedValue]()
		var valuesOfProvider = [Int: Range<Int>]()
		for (body, provider) in providers {
			let firstValue = values.count
			for place in placesAbove[body] {
				values.append(ProvidedValue(provider: provider, referenceLocation: locationOfCall(places[place]), bodyARootIsAbove: places[place].body))
			}
			valuesOfProvider[body] = firstValue..<values.count
		}
		// Between the calls and the providers. The values of a provider stand under a key of its own, below zero, so each body
		// that it builds takes them as it takes those of a caller, without a copy.
		func keyOfValues(ofProvider provider: Int) -> Int {
			-1 - provider
		}
		let providersAbove = ElementsAbove(bodies: calls, ownElements: providersOfBody, callers: { callersThatPassOn[$0, default: []] })
		var valuesOfBody = [Int: [Int]]()
		for (provider, values) in valuesOfProvider {
			valuesOfBody[keyOfValues(ofProvider: provider)] = Array(values)
		}
		var takenFrom = [Int: [Int]]()
		visited = Set(calls)
		toVisit = calls
		while let body = toVisit.popLast() {
			for provider in Set(providersOfBody[body, default: []]) {
				steps += 1
				takenFrom[body, default: []].append(keyOfValues(ofProvider: provider))
			}
			let passersOn = Set(callersThatPassOn[body, default: []])
			for caller in callers[body] where passersOn.contains(caller.body) {
				steps += 1
				if isOwnType(caller.body) {
					for providerBody in providersAbove[caller.body] {
						guard let provider = providers[providerBody] else { continue }
						valuesOfBody[body, default: []].append(values.count)
						values.append(ProvidedValue(provider: provider, referenceLocation: locationOfCall(caller), bodyARootIsAbove: providerBody))
					}
				} else {
					takenFrom[body, default: []].append(caller.body)
					if visited.insert(caller.body).inserted {
						toVisit.append(caller.body)
					}
				}
			}
		}
		steps += values.count
		GenerationWork.record(steps, by: .judgingValuesTiersOmit)
		return (values, ElementsAbove(bodies: calls, ownElements: valuesOfBody, callers: { takenFrom[$0, default: []] }))
	}

	/// The position of the first root above each body of a type that some root builds outside every library's place, the roots'
	/// own bodies included. Each body is visited once, from the first root that leads to it.
	private func firstRootsAbove() -> [Int: Int] {
		var firstRootByBody = [Int: Int]()
		var toVisit = [Int]()
		var steps = 0
		func visit(_ body: Int, from root: Int) {
			guard firstRootByBody[body] == nil else { return }
			firstRootByBody[body] = root
			toVisit.append(body)
		}
		for (root, rootBody) in roots.enumerated() {
			visit(rootBody, from: root)
			while let body = toVisit.popLast() {
				for call in bodies[body].calls {
					steps += 1
					if case .type = bodies[Int(call.body)].kind {
						visit(Int(call.body), from: root)
					}
				}
			}
		}
		GenerationWork.record(steps, by: .judgingValuesTiersOmit)
		return firstRootByBody
	}
}

extension TypeBody {
	fileprivate var concreteType: TypeDescription {
		scope.instantiable.concreteInstantiable
	}

	/// What the body's type declares under `label`, other than by receiving it. For the root of a library type's own tree,
	/// whose signature is `signature`, what its caller hands it answers where the type declares nothing.
	fileprivate func declaration(ofLabel label: String, signature: SeamSignature?) -> OmittedValueDeclaration {
		if let position = forwarded.indices.first(where: { forwarded[$0].label == label && forwardedDependencies[$0] >= 0 }) {
			.forwarded(position)
		} else if let position = items.firstIndex(where: { $0.property.label == label }) {
			.item(position)
		} else if let parameter = signature?.parameters.first(where: { $0.property.label == label }) {
			.parameter(parameter)
		} else {
			.none
		}
	}

	/// Where the type declares its dependency at `position`.
	fileprivate func locationOfDependency(_ position: Int32) -> Dependency.DeclarationLocation? {
		scope.instantiable.dependencies[Int(position)].declarationLocation
	}
}

extension TypeBody.Item {
	fileprivate var isAlias: Bool {
		if case .alias = kind {
			true
		} else {
			false
		}
	}
}

/// What a body declares under the label of a parameter a tier omits, by its position among the body's.
private enum OmittedValueDeclaration {
	case forwarded(Int)
	case item(Int)
	case parameter(SeamSignature.Parameter)
	case none
}
