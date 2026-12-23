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

/// Whether a mock gives a type that a `@Sendable` function builds the override `mock()` takes of a value that the type
/// declares and nothing in the module provides.
///
/// An app gives the type `nil` and captures nothing, so a mock that captured an override that isn’t `Sendable` would not
/// compile although nobody sets it. 2.4.6 hands the override over only in mocks simple enough for its node records, and
/// tests rely on it there. The conditions are those of its records:
///
/// - no loop enters places, and a mocked type built again in a `@Sendable` function builds no type that builds another in
///   a function, as a configured or a wrapped one is;
/// - the mock doesn’t build an actor beside a type whose `Sendable` configuration holds a value for a parameter;
/// - each type built in a `@Sendable` function of its own is built by one call, and no type it builds is built in another;
/// - each type further beneath such a function is built by one call, and declares no value of the kind;
/// - no actor beneath such a function is sent a wrapper; and
/// - a type that such a function builds itself and that declares one is built as one property, or has a mock and is
///   built by one call.
///
/// Made once per module. The work grows with the module’s bodies and their calls, in a module that has such a value.
struct MockUnprovidedValues: Sendable {
	init(of module: TypeBodies, sendableConfigurationTypeNames: Set<String>) {
		guard module.bodies.contains(where: \.declaresUnprovidedValue) else { return }
		GenerationWork.record(module.bodies.reduce(module.bodies.count) { $0 + $1.calls.count }, by: .findingHomesOfMockTypes)
		let callers = MockTypeHomes.callers(in: module)
		let buildsActor = MockTypeHomes.reaching(module.bodies.indices.filter { module.bodies[$0].sendsArgumentsToActor }, callers: callers)
		let buildsSendableField = MockTypeHomes.reaching(module.bodies.indices.filter { index in
			let body = module.bodies[index]
			return !body.isRoot && !body.mockConstruction.fieldArguments.isEmpty && sendableConfigurationTypeNames.contains(body.scope.instantiable.concreteInstantiable.asSource)
		}, callers: callers)
		rootsBuildingActorBesideField = Set(module.roots.filter { buildsActor[$0] && buildsSendableField[$0] })
	}

	private var rootsBuildingActorBesideField = Set<Int>()

	/// A type, built as one property.
	private struct Built: Hashable {
		let record: ObjectIdentifier
		let property: Property
	}

	/// The work grows with the functions the root writes and their calls, as `RootReads` does, in a mock that takes an
	/// override of what is received only if available.
	/// - Parameter isShared: Whether the root calls a function for the body that it doesn’t write, where the walk ends.
	func areHanded(bySendableFunctionsOf root: Int, in module: TypeBodies, takingPlaces takesPlaces: [Bool], isShared: (_ body: Int) -> Bool) -> Bool {
		let overrides = module.bodies[root].overridesOfOnlyIfAvailable
		guard !overrides.isEmpty, !rootsBuildingActorBesideField.contains(root) else { return false }
		func built(by call: TypeBody.Call, of body: Int) -> Built {
			Built(record: ObjectIdentifier(module.bodies[Int(call.body)].scope.identity), property: module.bodies[body].items[Int(call.spot)].property)
		}
		/// Whether what `call`, of a body beneath a `@Sendable` function, builds is in a function of its own there.
		func isBuiltInAnother(_ built: Built, by body: Int) -> Bool {
			built.property.propertyType.isSendable || module.bodies[body].sendsArgumentsToActor && !built.property.propertyType.isConstant
		}
		let rootRecord = ObjectIdentifier(module.bodies[root].scope.identity)
		var visitedRecords: Set = [rootRecord]
		var propertyCountByRecord = [rootRecord: 1]
		var callersByBuilt = [Built: [ObjectIdentifier]]()
		var builtInSendableFunctions = [(built: Built, body: Int)]()
		var pending = [root]
		while let body = pending.popLast() {
			guard !takesPlaces[body] else { return false }
			for call in module.bodies[body].calls {
				let built = built(by: call, of: body)
				if callersByBuilt[built] == nil {
					propertyCountByRecord[built.record, default: 0] += 1
					if built.property.propertyType.isSendable {
						builtInSendableFunctions.append((built, Int(call.body)))
					}
				}
				callersByBuilt[built, default: []].append(ObjectIdentifier(module.bodies[body].scope.identity))
				if !isShared(Int(call.body)), visitedRecords.insert(built.record).inserted {
					pending.append(Int(call.body))
				}
			}
		}
		GenerationWork.record(visitedRecords.count + callersByBuilt.count, by: .settlingReadsOfRoot)
		func hasOneCall(_ built: Built) -> Bool {
			callersByBuilt[built, default: []].reduce(0) { $0 + propertyCountByRecord[$1, default: 0] } == 1
		}
		let namesOverridesApart = overrides.contains { module.bodies[root].name(of: $0) != $0.label }
		let mockedType = module.bodies[root].scope.instantiable.concreteInstantiable
		var walkedRecords = Set<ObjectIdentifier>()
		for (sendable, body) in builtInSendableFunctions {
			let calls = module.bodies[body].calls
			guard module.bodies[body].scope.instantiable.concreteInstantiable != mockedType || !calls.contains(where: { buildsInFunction($0.body, in: module) }) else { return false }
			// The mocked type’s own record is on a loop of calls, which its records lay out.
			guard sendable.record != rootRecord else { continue }
			guard hasOneCall(sendable) else { return false }
			for call in calls {
				let child = built(by: call, of: body)
				guard !isBuiltInAnother(child, by: body) else { return false }
				if module.bodies[Int(call.body)].declaresUnprovidedValue {
					let hasMock = !namesOverridesApart && module.bodies[Int(call.body)].scope.instantiable.generateMock != .none
					guard propertyCountByRecord[child.record] == 1 || hasMock && hasOneCall(child) else { return false }
				}
				var beneath = walkedRecords.insert(child.record).inserted ? [Int(call.body)] : []
				while let parent = beneath.popLast() {
					for call in module.bodies[parent].calls {
						let descendant = built(by: call, of: parent)
						guard hasOneCall(descendant), !isBuiltInAnother(descendant, by: parent), !module.bodies[Int(call.body)].declaresUnprovidedValue else { return false }
						beneath.append(Int(call.body))
					}
				}
			}
		}
		return true
	}

	/// Whether the type of the body at the index `body` builds one in a function: a type with a configuration, or in a wrapper.
	private func buildsInFunction(_ body: Int32, in module: TypeBodies) -> Bool {
		let body = module.bodies[Int(body)]
		return body.calls.contains { module.bodies[Int($0.body)].mockConstruction.hasConfiguration || !body.items[Int($0.spot)].property.propertyType.isConstant }
	}
}
