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
	/// inline, and are handed `nil` for instead. Empty for a module that drops no value, which reports nothing.
	///
	/// A call reads such a parameter from the nearest type above it, on each way there, that declares its label. That type's
	/// declaration gives the value where it is of the parameter's type, or a lazy wrapper of it, and is bound before what leads
	/// to the call. A call inside a library's place is not judged: its ways end at the level the place is filled in.
	///
	/// Whether any value is dropped is asked once per omitted parameter, for the calls of every root together, among the types
	/// that some root builds outside every library's place. Whatever builds a type that provides a value builds the call beneath
	/// it, so a value found there is one that a root drops: only a module that reports an error looks root by root.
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
		var callers = [[Caller]](repeating: [], count: bodies.count)
		for (index, body) in bodies.enumerated() {
			guard case .type = body.kind else { continue }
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
		let reachedByAnyRoot = typesReached(from: roots)
		let readsWithProvider = Set(callsByRead.filter { read, calls in
			!providers(of: read, forCalls: calls, callers: callers, within: reachedByAnyRoot, signatureByRootBody: signatureByRootBody).isEmpty
		}.keys)
		guard !readsWithProvider.isEmpty else { return [:] }
		var omissionsByRoot = [Int: [ScopeGenerator.SeamTierOmission]]()
		for (position, root) in roots.enumerated() {
			let reached = typesReached(from: [root])
			for omission in omissions where readsWithProvider.contains(omission.read) {
				for provider in providers(of: omission.read, forCalls: [omission.body], callers: callers, within: reached, signatureByRootBody: signatureByRootBody) {
					// Where the module refers to what leads to the call is read only where the provider's file can't be.
					let referenceLocations: [Dependency.DeclarationLocation?] = if provider.location.map({ isReadableFile($0.filePath) }) == true {
						[nil]
					} else {
						self.referenceLocations(of: omission, handedBy: provider, callers: callers, within: reached, isOwnFile: isOwnFile)
					}
					for referenceLocation in referenceLocations {
						omissionsByRoot[position, default: []].append(ScopeGenerator.SeamTierOmission(
							seam: bodies[omission.body].scope.instantiable,
							seamCall: omission.seamCall,
							parameter: omission.parameter,
							isNoTierParameter: omission.isNoTierParameter,
							providerProperty: provider.property,
							providerDeclaringType: provider.declaringType,
							providerDeclarationLocation: provider.location,
							referenceLocation: referenceLocation,
							providerReceivers: provider.receivers,
						))
					}
				}
			}
		}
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
		/// The body of the type that declares it.
		let body: Int
		let property: Property
		/// Whether the declaration binds the property as it is spelled, as a rename and a value handed to the type do.
		let isDeclaredBinding: Bool
		/// `nil` for a value the library type whose own tree this is takes from its caller and doesn't declare itself.
		let declaringType: TypeDescription?
		let location: Dependency.DeclarationLocation?
		/// Who in the library's tree receives a value that no type declares.
		var receivers = [SeamSignature.Receiver]()
	}

	/// What gives the calls whose bodies are `calls` a value for `read`, on every way to them through `callers` of `reached`:
	/// each body above them visited once.
	private func providers(of read: Property, forCalls calls: [Int], callers: [[Caller]], within reached: Set<Int>, signatureByRootBody: [Int: SeamSignature]) -> [OmittedValueProvider] {
		var providers = [OmittedValueProvider]()
		// What each body met declares under the label, found once, however many of its calls lead to `calls`.
		var declarationByBody = [Int: OmittedValueDeclaration]()
		var providingBodies = Set<Int>()
		var visited = Set(calls)
		var toVisit = calls
		var steps = 0
		while let visitedBody = toVisit.popLast() {
			for (caller, spot) in callers[visitedBody] where reached.contains(caller) {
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
					provider = OmittedValueProvider(body: caller, property: body.forwarded[position], isDeclaredBinding: true, declaringType: body.concreteType, location: body.locationOfDependency(body.forwardedDependencies[position]))
				case let .item(position):
					let item = body.items[position]
					let isBoundBefore = position < Int(spot) && (item.loop < 0 || item.loop != body.items[Int(spot)].loop)
					provider = isBoundBefore ? OmittedValueProvider(body: caller, property: item.property, isDeclaredBinding: item.isAlias, declaringType: body.concreteType, location: body.locationOfDependency(item.dependency)) : nil
				case let .parameter(parameter):
					let instantiable = body.scope.instantiable
					let ownDependency = instantiable.dependencies.first { $0.property == parameter.property }
					provider = OmittedValueProvider(
						body: caller,
						property: parameter.property,
						isDeclaredBinding: true,
						declaringType: ownDependency.map { _ in body.concreteType },
						location: ownDependency?.declarationLocation ?? instantiable.declarationLocation,
						receivers: ownDependency == nil ? parameter.receivers : [],
					)
				case .none:
					provider = nil
					if visited.insert(caller).inserted {
						toVisit.append(caller)
					}
				}
				if let provider, TierOmissionLevels.provides(read, provider.property, asDeclaredBinding: provider.isDeclaredBinding), providingBodies.insert(caller).inserted {
					providers.append(provider)
				}
			}
		}
		GenerationWork.record(steps, by: .judgingValuesTiersOmit)
		return providers
	}

	/// Where the module refers to what leads to the call of `omission`, on each way there from `provider` through `callers` of `reached`:
	/// at the nearest dependency above the call that a type in one of the module's own files declares, or, where no type on the
	/// way is, at the declaration of the root. Each once.
	private func referenceLocations(of omission: OmittedParameter, handedBy provider: OmittedValueProvider, callers: [[Caller]], within reached: Set<Int>, isOwnFile: (String) -> Bool) -> [Dependency.DeclarationLocation?] {
		struct Way: Hashable {
			let body: Int
			/// Whether the way has passed the provider, above which a declaration of the label decides nothing.
			let isAboveProvider: Bool
			let location: Dependency.DeclarationLocation?
		}
		var locations = [Dependency.DeclarationLocation?]()
		var visited = Set<Way>()
		var toVisit = [Way(body: omission.body, isAboveProvider: false, location: nil)]
		var steps = 0
		while let way = toVisit.popLast() {
			let callersOfWay = callers[way.body].filter { reached.contains($0.body) }
			if way.isAboveProvider, way.location != nil || callersOfWay.isEmpty {
				locations.append(way.location ?? bodies[way.body].scope.instantiable.declarationLocation)
				continue
			}
			for (caller, spot) in callersOfWay {
				steps += 1
				let body = bodies[caller]
				let isProvider = caller == provider.body
				guard way.isAboveProvider || isProvider || body.declaration(ofLabel: omission.read.label, signature: nil).isNone else { continue }
				let ownLocation = body.scope.instantiable.sourceFilePath.map(isOwnFile) == true ? body.locationOfDependency(body.items[Int(spot)].dependency) : nil
				let next = Way(body: caller, isAboveProvider: way.isAboveProvider || isProvider, location: way.location ?? ownLocation)
				if visited.insert(next).inserted {
					toVisit.append(next)
				}
			}
		}
		GenerationWork.record(steps, by: .judgingValuesTiersOmit)
		return locations.uniqued()
	}

	/// The bodies of types that the roots whose bodies are `rootBodies` build outside every library's place, their own included.
	private func typesReached(from rootBodies: [Int]) -> Set<Int> {
		var reached = Set(rootBodies)
		var toVisit = rootBodies
		var steps = 0
		while let body = toVisit.popLast() {
			for call in bodies[body].calls {
				steps += 1
				if case .type = bodies[Int(call.body)].kind, reached.insert(Int(call.body)).inserted {
					toVisit.append(Int(call.body))
				}
			}
		}
		GenerationWork.record(steps, by: .judgingValuesTiersOmit)
		return reached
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

	var isNone: Bool {
		if case .none = self {
			true
		} else {
			false
		}
	}
}
