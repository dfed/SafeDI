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

/// The values that a public mock takes and builds with their own override where a test sets it, whatever it is passed.
///
/// A public mock takes a builder for each builder that its type receives, and builds what it is passed none for, reading
/// the override that its `SafeDIOverrides` hold. The builder that a caller passes comes before that override. One of a
/// builder that can be in a loop with the mocked type’s own builder where a caller builds both is the exception: such a
/// caller always has one to pass, so the override would never be read. The mock builds such a loop itself where a type
/// requires the mocked type’s builder, and takes that builder as a value where types only receive it if available.
///
/// Made once per module, from the items of the bodies of its public mocks’ roots.
struct MockOverridesBeforePassedValues: Sendable {
	init(of module: TypeBodies) {
		for root in module.roots where module.bodies[root].isPublicMockRoot {
			let body = module.bodies[root]
			let mockedType = body.scope.instantiable.concreteInstantiable
			func builtType(at call: TypeBody.Call) -> TypeDescription {
				module.bodies[Int(call.body)].scope.instantiable.concreteInstantiable
			}
			let typesOfMockedType = Set(body.scope.instantiable.instantiableTypes)
			let takesOwnBuilder = body.forwarded.contains { value in
				!value.propertyType.isConstant && typesOfMockedType.contains(value.typeDescription.builtTypeOfWrapper)
			}
			let loopsOfMockedType = Set(body.calls.filter { builtType(at: $0) == mockedType }.map { body.items[Int($0.spot)].loop })
			for (index, call) in body.calls.enumerated() {
				let loop = body.items[Int(call.spot)].loop
				guard loop >= 0, takesOwnBuilder || loopsOfMockedType.contains(loop), builtType(at: call) != mockedType else { continue }
				callsByRoot[root, default: []].insert(index)
				if module.bodies[Int(call.body)].mockConstruction.hasConfiguration {
					configuredTypes.insert(builtType(at: call))
				}
			}
		}
		// A mock that hands on what a test sets, and `nil` where none does, asks the configuration too.
		for root in module.roots {
			for call in module.bodies[root].calls {
				for (row, form) in call.forms.enumerated() where form.contains(.isOnlyWhereSet) {
					guard case let .item(item) = call.answers[row], case let .built(built, _, _) = module.bodies[root].items[Int(item)].kind, module.bodies[Int(built)].mockConstruction.hasConfiguration else { continue }
					let instantiable = module.bodies[Int(built)].scope.instantiable.concreteInstantiable
					if module.bodies[root].isPublicMockRoot {
						configuredTypes.insert(instantiable)
					} else {
						configuredTypesOfInternalMocks.insert(instantiable)
					}
				}
			}
		}
	}

	/// Whether the override of what `call` of the body `body` builds comes before a value the mock is passed.
	func contains(_ call: Int, ofBody body: Int) -> Bool {
		callsByRoot[body]?.contains(call) ?? false
	}

	/// The types whose configuration tells whether a test set it.
	private(set) var configuredTypes = Set<TypeDescription>()
	/// The types whose configurations the module’s internal mocks ask whether a test set them
	/// (`TypeBodies.instancesThatTestsSet()`).
	private(set) var configuredTypesOfInternalMocks = Set<TypeDescription>()
	private var callsByRoot = [Int: Set<Int>]()
}

extension MockTypeCodeForm {
	/// Whether no test set the override of what `call` builds, where the override comes before what the mock is passed; `nil`
	/// where the passed value comes first.
	func isOverrideUnset(at call: TypeCodeCall) -> String? {
		types.overridesBeforePassedValues.contains(Int(call.call), ofBody: call.caller) ? conditionOfUnsetOverride(at: call) : nil
	}

	/// What says that no test set the override of what `call` builds; `nil` where it has none.
	func conditionOfUnsetOverride(at call: TypeCodeCall) -> String? {
		switch bodies[Int(bodies[call.caller].calls[Int(call.call)].body)].mockConstruction.override {
		case .configuration:
			"\(overrideOperand(at: call)).\(ReservedName.mockConfigurationIsUnsetPropertyName)"
		case .closure, .closureInPlaceOfCall:
			"\(overrideOperand(at: call)) == nil"
		case .overridesOfCalledMock:
			"\(heldMember(at: call)) == nil"
		case .none:
			nil
		}
	}
}
