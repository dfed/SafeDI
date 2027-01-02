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

/// The mocks whose `@Sendable` functions hand on the overrides `mock()` takes of values that nothing in the module provides,
/// by the conditions that `MockUnprovidedValues` lists.
///
/// Each condition is asked of all the types a mock builds, and mocks share most of theirs, so none is asked with a walk per
/// mock: what one body or call says is found once, with the set of the mocks beneath which it stands.
///
/// Made once per module. For each of the module’s bodies and calls the work takes one more step per 64 mocks,
/// and one for each value a mock takes that nothing in the module builds.
struct RootsHandingValues {
	/// - Parameters:
	///   - roots: The bodies of the mocks to ask.
	///   - callers: By body: the bodies that call it.
	///   - closuresOfPlainValuesByRoot: By root: the closures its mock makes of what it takes plainly.
	///   - valuesAnsweredApart: What the types that read a value only if available are handed.
	init(among roots: [Int], in module: TypeBodies, callers: [Set<Int>], closuresOfPlainValuesByRoot: [Int: Set<Property>], valuesAnsweredApart: MockUnprovidedValues.RowsAnsweredApart) {
		self.module = module
		self.callers = callers
		empty = PositionSet(count: roots.count)
		GenerationWork.record(module.bodies.reduce(module.bodies.count) { $0 + $1.calls.count } * empty.words.count, by: .findingMockValuesAnsweredApart)
		var ownRoot = [PositionSet](repeating: empty, count: module.bodies.count)
		for (position, root) in roots.enumerated() {
			ownRoot[root].insert(position)
			let closures = closuresOfPlainValuesByRoot[root, default: []]
			GenerationWork.record(1 + closures.count, by: .findingMockValuesAnsweredApart)
			for closure in closures {
				mocksMakingClosure[closure, default: empty].insert(position)
			}
			let scope = module.bodies[root].scope
			mocksByRecord[ObjectIdentifier(scope.identity), default: empty].insert(position)
			mocksByType[scope.instantiable.concreteInstantiable, default: empty].insert(position)
		}
		mocks = PositionSet.unions(of: ownRoot, reachedBy: callers, startingWith: empty)
		findForms()
		findOnlyCallers()
		var handing = buildingSendableFunction
		// Around a loop, a type outside `@Sendable` functions has to declare such a value.
		handing = handing.subtracting(buildingLoop.subtracting(mocks { !$0.isSendable && $0.declaresUnprovidedValue }))
		handing = handing.subtracting(mocksEvaluatingValueInFunction)
		handing = handing.subtracting(mocksGivingNilToRenamingReaders(handingDeclaredValue: valuesAnsweredApart.rootsHandingDeclaredValue(reaching: mocks, startingWith: empty)))
		handing = handing.subtracting(mocksBuildingSendableFunctionOtherwise())
		self.roots = Set(roots.enumerated().lazy.filter { handing.contains($0.offset) }.map(\.element))
	}

	private(set) var roots = Set<Int>()

	/// A type, built as one property.
	private struct Built: Hashable {
		let record: ObjectIdentifier
		let property: Property
	}

	/// The mocks in which something stands once, and those in which it stands more often.
	private struct Occurrences {
		init(startingWith empty: PositionSet) {
			any = empty
			several = empty
		}

		private(set) var any: PositionSet
		private(set) var several: PositionSet

		var one: PositionSet {
			any.subtracting(several)
		}

		mutating func add(_ mocks: PositionSet) {
			several.formUnion(any.intersection(mocks))
			any.formUnion(mocks)
		}
	}

	/// The mocks that build a type as properties of one label, lazily and as a constant.
	private struct FormsOfLabel {
		var lazy: PositionSet
		var constant: PositionSet
	}

	/// The mocks in which a type reads a value only if available under another name, by where it is built.
	private struct RenamingReaderPlace: Hashable {
		let owner: ObjectIdentifier
		let built: Built
	}

	private let module: TypeBodies
	private let callers: [Set<Int>]
	private let empty: PositionSet
	/// By body: the mocks that build it, themselves or through the types they build.
	private var mocks = [PositionSet]()
	/// By closure of a value that nothing in the module builds: the mocks that make it of what they take plainly.
	private var mocksMakingClosure = [Property: PositionSet]()
	private var mocksByRecord = [ObjectIdentifier: PositionSet]()
	private var mocksByType = [TypeDescription: PositionSet]()
	/// By what is built: the types that build it, each with the mocks in which it does.
	private var callersByBuilt = [Built: [ObjectIdentifier: PositionSet]]()
	/// By type: the mocks that build it, by as how many properties.
	private var formsByRecord = [ObjectIdentifier: Occurrences]()
	private var formsByLabelByRecord = [ObjectIdentifier: [String: FormsOfLabel]]()
	private var mocksBuildingInSendableWrapper = [ObjectIdentifier: PositionSet]()
	/// By what is built: the mocks in which one call builds it, of a type that is itself built as one property.
	private var mocksWithOneCall = [Built: PositionSet]()
	/// The same, where that type is the mocked one.
	private var mocksCallingItOnceThemselves = [Built: PositionSet]()

	private func record(of body: Int) -> ObjectIdentifier {
		ObjectIdentifier(module.bodies[body].scope.identity)
	}

	private func built(by call: TypeBody.Call, of body: Int) -> Built {
		Built(record: record(of: Int(call.body)), property: module.bodies[body].items[Int(call.spot)].property)
	}

	/// The mocks that build a type of which `condition` holds.
	private func mocks(where condition: (TypeBody) -> Bool) -> PositionSet {
		module.bodies.indices.reduce(into: empty) { mocksOfAll, body in
			if condition(module.bodies[body]) {
				mocksOfAll.formUnion(mocks[body])
			}
		}
	}

	/// The mocks that build a type whose function evaluates a value each time it runs: one that nothing in the module builds
	/// and that mock takes as a `@Sendable` closure, or the default of an initializer’s parameter declared as one. A mock that
	/// takes the value or its builder plainly makes the closure itself, for the functions it shares with other mocks.
	private var mocksEvaluatingValueInFunction: PositionSet {
		var evaluating = empty
		var steps = 0
		for (index, body) in module.bodies.enumerated() where !body.isRoot {
			steps += body.items.count + body.mockConstruction.fieldArguments.count
			for case let .evaluated(closure, _, isBuilder: false) in body.items.lazy.map(\.kind) {
				steps += empty.words.count
				evaluating.formUnion(mocks[index].subtracting(mocksMakingClosure[closure, default: empty]))
			}
			if body.mockConstruction.fieldArguments.contains(where: { MockLowering.isSendableAutoclosure($0.argument.typeDescription) }) {
				steps += empty.words.count
				evaluating.formUnion(mocks[index])
			}
		}
		GenerationWork.record(steps, by: .findingMockValuesAnsweredApart)
		return evaluating
	}

	private var buildingLoop: PositionSet {
		mocks(where: \.isInLoopOfCalls)
	}

	private var buildingSendableFunction: PositionSet {
		mocksBuildingInSendableWrapper.values.reduce(into: empty) { $0.formUnion($1) }
	}

	private mutating func findForms() {
		for body in module.bodies.indices {
			for call in module.bodies[body].calls {
				callersByBuilt[built(by: call, of: body), default: [:]][record(of: body), default: empty].formUnion(mocks[body])
			}
		}
		for (built, callers) in callersByBuilt {
			let mocksOfBuilt = callers.values.reduce(into: empty) { $0.formUnion($1) }
			let type = built.property.propertyType
			formsByRecord[built.record, default: Occurrences(startingWith: empty)].add(mocksOfBuilt)
			if type.isSendable {
				mocksBuildingInSendableWrapper[built.record, default: empty].formUnion(mocksOfBuilt)
			}
			if type.isLazilyInstantiated {
				formsByLabelByRecord[built.record, default: [:]][built.property.label, default: FormsOfLabel(lazy: empty, constant: empty)].lazy.formUnion(mocksOfBuilt)
			}
			if type.isConstant {
				formsByLabelByRecord[built.record, default: [:]][built.property.label, default: FormsOfLabel(lazy: empty, constant: empty)].constant.formUnion(mocksOfBuilt)
			}
		}
	}

	private mutating func findOnlyCallers() {
		for (built, mocksByCaller) in callersByBuilt {
			var callers = Occurrences(startingWith: empty)
			var builtOnce = empty
			var builtOnceByMockedType = empty
			for (caller, mocksOfCaller) in mocksByCaller {
				callers.add(mocksOfCaller)
				let onceBuilt = mocksOfCaller.intersection(properties(of: caller).one)
				builtOnce.formUnion(onceBuilt)
				builtOnceByMockedType.formUnion(onceBuilt.intersection(mocksByRecord[caller, default: empty]))
			}
			mocksWithOneCall[built] = builtOnce.subtracting(callers.several)
			mocksCallingItOnceThemselves[built] = builtOnceByMockedType.subtracting(callers.several)
		}
	}

	/// The mocks by as how many properties they build the type `record`, the mock itself being one.
	private func properties(of record: ObjectIdentifier) -> Occurrences {
		var properties = formsByRecord[record, default: Occurrences(startingWith: empty)]
		properties.add(mocksByRecord[record, default: empty])
		return properties
	}

	/// The mocks that build the type `record` in a `Sendable` wrapper, or lazily and plainly as properties of `property`’s label.
	private func mocksBuildingInConflictingForms(_ record: ObjectIdentifier, as property: Property) -> PositionSet {
		let inSendableWrapper = mocksBuildingInSendableWrapper[record, default: empty]
		guard let forms = formsByLabelByRecord[record]?[property.label] else { return inSendableWrapper }
		return inSendableWrapper.union(forms.lazy.intersection(forms.constant))
	}

	/// The mocks that build a type which reads a value only if available under another name in a `@Sendable` function, and it
	/// also as another property, or by a type that also stands outside such a function, where a nearer declaration answers it.
	private func mocksGivingNilToRenamingReaders(handingDeclaredValue: [Int: PositionSet]) -> PositionSet {
		guard !handingDeclaredValue.isEmpty else { return empty }
		var mocksOutsideByPlace = [RenamingReaderPlace: PositionSet]()
		var mocksBuildingInPlace = [Int: PositionSet]()
		for (body, caller) in module.bodies.enumerated() {
			for call in caller.calls {
				if !caller.isSendable, handingDeclaredValue[Int(call.body)] != nil {
					mocksOutsideByPlace[RenamingReaderPlace(owner: record(of: body), built: built(by: call, of: body)), default: empty].formUnion(mocks[body])
				} else if caller.isSendable, !built(by: call, of: body).property.propertyType.isSendable {
					mocksBuildingInPlace[Int(call.body), default: empty].formUnion(mocks[body])
				}
			}
		}
		var givingNil = empty
		for (body, caller) in module.bodies.enumerated() where caller.isSendable {
			for call in caller.calls {
				guard let handingReader = handingDeclaredValue[Int(call.body)] else { continue }
				let built = built(by: call, of: body)
				givingNil.formUnion(mocks[body].intersection(formsByRecord[built.record, default: Occurrences(startingWith: empty)].several))
				givingNil.formUnion(mocks[body].intersection(handingReader)
					.intersection(mocksBuildingInPlace[body, default: empty])
					.intersection(mocksOutsideByPlace[RenamingReaderPlace(owner: record(of: body), built: built), default: empty]))
			}
		}
		return givingNil
	}

	/// The mocks that build a type in a `@Sendable` function of its own which isn’t built as the conditions ask, or that build
	/// one beneath it so.
	private func mocksBuildingSendableFunctionOtherwise() -> PositionSet {
		let buildingLoop = buildingLoop
		let buildsInFunction = module.bodies.indices.map(buildsInFunction)
		let buildsTypeThatBuildsInFunction = module.bodies.map { $0.calls.contains { buildsInFunction[Int($0.body)] } }
		var otherwise = empty
		/// By body that a `@Sendable` function of its own builds: the mocks, and those in which another type than the mocked one builds it.
		var mocksByFunction = [Int: (all: PositionSet, builtByAnother: PositionSet)]()
		for (body, caller) in module.bodies.enumerated() {
			for call in caller.calls {
				let built = built(by: call, of: body)
				guard built.property.propertyType.isSendable else { continue }
				let called = module.bodies[Int(call.body)]
				if buildsTypeThatBuildsInFunction[Int(call.body)] {
					otherwise.formUnion(mocks[body].intersection(mocksByType[called.scope.instantiable.concreteInstantiable, default: empty]))
				}
				// The mocked type’s own record is on a loop of calls, which its records lay out.
				var asked = mocks[body].subtracting(mocksByRecord[built.record, default: empty])
				if called.calls.isEmpty, !called.declaresUnprovidedValue {
					// The initializer alone, which reads nothing.
					asked = asked.subtracting(buildingLoop)
				}
				otherwise.formUnion(asked.intersection(buildingLoop).subtracting(properties(of: built.record).one))
				otherwise.formUnion(asked.subtracting(mocksWithOneCall[built, default: empty]))
				var function = mocksByFunction[Int(call.body)] ?? (all: empty, builtByAnother: empty)
				function.all.formUnion(asked)
				function.builtByAnother.formUnion(asked.subtracting(mocksCallingItOnceThemselves[built, default: empty]))
				mocksByFunction[Int(call.body)] = function
			}
		}
		// By body: the mocks in which it stands beneath such a function, and those in which what it builds has to be written in place.
		var beneath = [PositionSet](repeating: empty, count: module.bodies.count)
		var writingInPlace = beneath
		for (function, mocksOfFunction) in mocksByFunction {
			for call in module.bodies[function].calls {
				let child = built(by: call, of: function)
				let withOneCall = mocksWithOneCall[child, default: empty]
				if isBuiltInAnotherFunction(child, by: function) {
					otherwise.formUnion(mocksOfFunction.all)
				}
				otherwise.formUnion(mocksOfFunction.all.intersection(buildingLoop).subtracting(withOneCall))
				if !isWrittenInPlace(Int(call.body), as: child.property) {
					otherwise.formUnion(mocksOfFunction.builtByAnother.intersection(withOneCall))
				}
				if module.bodies[Int(call.body)].declaresUnprovidedValue {
					let asSeveral = mocksOfFunction.all.intersection(properties(of: child.record).several)
					otherwise.formUnion(module.roots.count > 1
						? asSeveral.subtracting(withOneCall).union(asSeveral.intersection(mocksBuildingInConflictingForms(child.record, as: child.property)))
						: asSeveral)
				}
				beneath[Int(call.body)].formUnion(mocksOfFunction.all)
				writingInPlace[Int(call.body)].formUnion(mocksOfFunction.builtByAnother.union(mocksOfFunction.all.subtracting(withOneCall)))
			}
		}
		beneath = PositionSet.unions(of: beneath, reachedBy: callers, startingWith: empty)
		writingInPlace = PositionSet.unions(of: writingInPlace, reachedBy: callers, startingWith: empty)
		for (body, caller) in module.bodies.enumerated() where !beneath[body].isEmpty {
			for call in caller.calls {
				let descendant = built(by: call, of: body)
				if isBuiltInAnotherFunction(descendant, by: body) {
					otherwise.formUnion(beneath[body])
				}
				otherwise.formUnion(beneath[body].subtracting(mocksWithOneCall[descendant, default: empty]))
				if module.bodies[Int(call.body)].declaresUnprovidedValue {
					otherwise.formUnion(beneath[body].intersection(properties(of: descendant.record).several))
				}
				if !isWrittenInPlace(Int(call.body), as: descendant.property) {
					otherwise.formUnion(writingInPlace[body])
				}
			}
		}
		return otherwise
	}

	/// Whether what the body at the index `body`, beneath a `@Sendable` function, builds is in a function of its own there.
	private func isBuiltInAnotherFunction(_ built: Built, by body: Int) -> Bool {
		built.property.propertyType.isSendable || module.bodies[body].sendsArgumentsToActor && !built.property.propertyType.isConstant
	}

	/// Whether a call of the body at the index `body` is the type’s initializer alone, without a function around it.
	private func isWrittenInPlace(_ body: Int, as property: Property) -> Bool {
		let body = module.bodies[body]
		return property.propertyType.isConstant && body.calls.isEmpty && !body.declaresUnprovidedValue && !body.mockConstruction.hasConfiguration
	}

	/// Whether the type of the body at the index `body` builds one in a function: a type with a configuration, or in a wrapper.
	private func buildsInFunction(_ body: Int) -> Bool {
		let body = module.bodies[body]
		return body.calls.contains { module.bodies[Int($0.body)].mockConstruction.hasConfiguration || !body.items[Int($0.spot)].property.propertyType.isConstant }
	}
}
