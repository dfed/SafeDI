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

/// The places of other modules' public mocks that the module's mocks build inline, not by a call: a type beneath such a
/// mock instantiates there what the module that declares the mock sees nothing for. A mock that takes a builder for those
/// places, since a call of a public mock has places of their kind too, builds them with it, as a call hands it on.
///
/// Made once per module. A body is visited once for each module that declares a public mock built inline above it, since
/// each of these modules sees types of its own.
struct MockInlinePlaces: Sendable {
	/// - Parameter holeTypes: What the mocks of the module take builders for.
	init(of module: TypeBodies, takingBuildersFor holeTypes: Set<SeamSignature.HoleType>, foreignPublicMocks: [TypeDescription: SeamResolution.ForeignPublicMock]) throws {
		guard !holeTypes.isEmpty, !foreignPublicMocks.isEmpty else { return }
		let publicMocks = module.bodies.map { body in
			body.isRoot || body.scope.calledBuilders != nil ? nil : foreignPublicMocks[body.scope.instantiable.concreteInstantiable]
		}
		var bodiesByModule = [(publicMock: SeamResolution.ForeignPublicMock, bodies: [Int])]()
		var positionByModule = [ModuleIdentity: Int]()
		for (index, publicMock) in publicMocks.enumerated() {
			guard let publicMock else { continue }
			if let position = positionByModule[publicMock.declaringModule] {
				bodiesByModule[position].bodies.append(index)
			} else {
				positionByModule[publicMock.declaringModule] = bodiesByModule.count
				bodiesByModule.append((publicMock: publicMock, bodies: [index]))
			}
		}
		var sight = ScopeGenerator.DeclaringModulesSight()
		var visits = module.bodies.count
		for (publicMock, bodies) in bodiesByModule {
			var isVisited = [Bool](repeating: false, count: module.bodies.count)
			var pending = bodies
			while let index = pending.popLast() {
				guard !isVisited[index] else { continue }
				isVisited[index] = true
				let body = module.bodies[index]
				visits += 1 + body.calls.count
				// The types beneath another public mock built inline are that mock's.
				pending += body.calls.lazy.map { Int($0.body) }.filter { publicMocks[$0] == nil }
				guard case .type = body.kind else { continue }
				let dependencies = body.scope.instantiable.dependencies
				for (spot, item) in body.items.enumerated() where dependencies.indices.contains(Int(item.dependency)) {
					let dependency = dependencies[Int(item.dependency)]
					guard case .instantiated = dependency.source, dependency.property == item.property else { continue }
					let holeType = SeamSignature.HoleType(instantiatedType: dependency.asInstantiatedType.spelledCanonically, builtType: item.property.typeDescription.builtTypeOfWrapper.spelledCanonically)
					guard holeTypes.contains(holeType), try !sight.sees(dependency.asInstantiatedType, declaredBesides: publicMock) else { continue }
					holeTypesByBody[index, default: [:]][spot] = holeType
				}
			}
		}
		GenerationWork.record(visits, by: .findingInlinePlacesOfMockTypes)
	}

	/// By body: what each item that is such a place builds, by the item's index.
	private var holeTypesByBody = [Int: [Int: SeamSignature.HoleType]]()

	/// The bodies that build such a place.
	var bodies: [Int] {
		holeTypesByBody.keys.sorted()
	}

	func holeType(ofItem spot: Int, ofBody body: Int) -> SeamSignature.HoleType? {
		holeTypesByBody[body]?[spot]
	}
}

extension MockTypeCodeForm {
	/// A place of a public mock built inline is built by the builder `mock()` takes for it, unless an override of its own is
	/// set, which comes first.
	func built(_ value: String, atPlace spot: Int, ofBody index: Int) -> String? {
		let body = bodies[index]
		let item = body.items[spot]
		// A public mock's calls alone read its builders: its own tree has none of another's places.
		guard publicMock == nil, let holeType = types.inlinePlaces.holeType(ofItem: spot, ofBody: index),
		      let builder = builders[MockFilledCallBuilder.Family(holeType: holeType, isSendable: body.isSendable || item.property.propertyType.isSendable)]
		else { return nil }
		let call = "\(builder.name)(\(builder.takesForwardedValue ? "()" : ""))"
		let wrapper = item.property.typeDescription.unwrapped.spelledForConstruction
		let built = if item.property.propertyType.isConstant {
			call
		} else if builder.takesForwardedValue {
			"\(wrapper)(\(builder.name))"
		} else {
			"\(wrapper) { \(call) }"
		}
		let isNotOverridden: String? = switch item.kind {
		case let .built(_, call, _):
			hasNoOverride(at: TypeCodeCall(caller: index, call: call))
		case .alias, .evaluated, .unavailable, .place:
			nil
		}
		let conditions = [builder.isOptional ? "let \(builder.name)" : nil, isNotOverridden].compactMap(\.self)
		return conditions.isEmpty ? built : "if \(conditions.joined(separator: ", ")) { \(built) } else { \(value) }"
	}

	/// Whether no closure of the caller's overrides replaces what `call` builds; `nil` where none can.
	private func hasNoOverride(at call: TypeCodeCall) -> String? {
		let called = Int(bodies[call.caller].calls[Int(call.call)].body)
		let isCut = types.places.calls[call.caller][Int(call.call)].isCut
		switch bodies[called].mockConstruction.override {
		case .none, .overridesOfCalledMock:
			return nil
		case .closure, .closureInPlaceOfCall:
			return isCut ? nil : "\(override(at: call)) == nil"
		case .configuration:
			let builder = ReservedName.configurationBuilderPropertyName
			guard types.places.takesPlaces[called] else {
				return isCut ? nil : "\(override(at: call)).\(builder) == nil"
			}
			return arguments(of: call).first.map { "\($0.value).\(ReservedName.mockEnteredConfigurationMemberName).\(builder) == nil" }
		}
	}
}
