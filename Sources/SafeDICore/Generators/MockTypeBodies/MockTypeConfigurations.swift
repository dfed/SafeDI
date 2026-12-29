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

/// The configurations of the types a module's mocks build, each with the first mock that reaches the type, in the order a
/// walk from the mock finishes them, and the members of each mock's `SafeDIOverrides`.
///
/// Each body is visited once where a mock's overrides reach it and once where none does, whatever the number of mocks. The
/// module's public mocks share configurations of their own, so their walks visit a body as often again.
struct MockTypeConfigurations: Sendable {
	init(of module: TypeBodies, places: MockTypePlaces, homes: MockTypeHomes, overridesBeforePassedValues: MockOverridesBeforePassedValues, handWrittenMockDefaultParameters: [TypeDescription: [ScopeGenerator.DefaultParameter]], sendableConfigurationTypeNames: Set<String>) {
		actorsCalledInHomes = homes.actorsCalledInHomes
		self.overridesBeforePassedValues = overridesBeforePassedValues
		// By body, then by whether a call the configurations leave out is above it and whether a public mock reaches it.
		var isVisited = [[Bool]](repeating: [Bool](repeating: false, count: 4), count: module.bodies.count)
		var visitCount = 0
		for root in module.roots {
			let isPublic = module.bodies[root].isPublicMockRoot
			var records = [MockLowering.ConfigurationRecord]()
			var toVisit = [Visit(body: root, isBeneathCut: false)]
			while var visit = toVisit.popLast() {
				let body = module.bodies[visit.body]
				if visit.next == 0, !body.isRoot {
					visit.order = visitCount
				}
				if visit.next < body.calls.count {
					let call = body.call(atConfigurationPosition: visit.next)
					visit.next += 1
					toVisit.append(visit)
					let called = Int(body.calls[call].body)
					let isBeneathCut = visit.isBeneathCut || module.bodies[called].isBuiltInFill || places.calls[visit.body][call].isCut
					let visitIndex = (isBeneathCut ? 1 : 0) + (isPublic ? 2 : 0)
					let isInFill = module.bodies[called].isBuiltInFill
					guard module.bodies[called].mockConstruction.hasConfiguration || isInFill || module.bodies[called].scope.publicMockCall != nil, !isVisited[called][visitIndex] else { continue }
					isVisited[called][visitIndex] = true
					visitCount += 1
					// A call, a level and what a fill builds have no configuration.
					guard module.bodies[called].mockConstruction.hasConfiguration else {
						toVisit.append(Visit(body: called, isBeneathCut: isBeneathCut))
						continue
					}
					toVisit.append(Visit(body: called, isBeneathCut: isBeneathCut, property: body.items[Int(body.calls[call].spot)].property, parentConcreteType: body.isRoot ? nil : body.scope.instantiable.concreteInstantiable.asSource))
				} else if let property = visit.property, isPublic || !places.readsNoConfiguration[visit.body] || places.declaresConfigurationUnread[visit.body] {
					var record = Self.record(of: visit, builtAs: property, in: module, places: places, handWrittenMockDefaultParameters: handWrittenMockDefaultParameters)
					if isPublic {
						record.publicConstruction = Self.publicConstruction(
							recordedBy: record,
							ofBody: visit.body,
							describesConfiguration: !visit.isBeneathCut && !places.readsNoConfiguration[visit.body],
							in: module,
							places: places,
						)
					}
					records.append(record)
				}
			}
			recordsByRoot.append(records)
		}
		tellingWhetherSet = MockConfigurationsTellingWhetherSet(
			asked: overridesBeforePassedValues.configuredTypesOfInternalMocks,
			askedByPublicMocks: overridesBeforePassedValues.configuredTypes,
			recordsByRoot: recordsByRoot,
			sendableConfigurationTypeNames: sendableConfigurationTypeNames,
		)
		GenerationWork.record(visitCount, by: .recordingConfigurationsOfMockTypes)
	}

	private let overridesBeforePassedValues: MockOverridesBeforePassedValues
	/// By the root's position among the module's.
	private(set) var recordsByRoot = [[MockLowering.ConfigurationRecord]]()
	let tellingWhetherSet: MockConfigurationsTellingWhetherSet
	private let actorsCalledInHomes: Set<TypeDescription>

	/// What `mock()` of the root at `position` declares of what it builds.
	func surface(ofRoot position: Int, in module: TypeBodies, places: MockTypePlaces) -> MockLowering.RootSurface {
		let index = module.roots[position]
		let body = module.bodies[index]
		var surface = MockLowering.RootSurface(
			hasNodes: !body.items.isEmpty,
			buildsPropertyNode: !body.calls.isEmpty,
			overridesFields: Self.members(of: index, in: module, places: places, sendsArgumentsToActor: sendsArgumentsToActor(rootOf: body)).map(\.overridesField),
			configurations: recordsByRoot[position],
		)
		if body.isPublicMockRoot {
			surface.publicOverridesMembers = Self.publicMembers(of: index, in: module, places: places, tellingWhetherSet: overridesBeforePassedValues)
		}
		return surface
	}

	/// Whether the overrides of the mock whose root is `body` are read for an actor's initializer.
	///
	/// The hand-written mock of an actor is sent nothing. Where the type's home calls it and `mock()` could be one call of
	/// the home (`MockTypeHomes.actorsCalledInHomes`), the overrides are closures that aren’t `Sendable`, as the members of
	/// the home's configuration are. Elsewhere they are `Sendable`, and so is `SafeDIOverrides`.
	private func sendsArgumentsToActor(rootOf body: TypeBody) -> Bool {
		body.sendsArgumentsToActor && !actorsCalledInHomes.contains(body.scope.instantiable.concreteInstantiable)
	}

	/// What the construction of the type of `body` reads of the type's configuration.
	static func requirements(of body: TypeBody) -> MockLowering.OneWayConstruction.Requirements {
		MockLowering.OneWayConstruction.Requirements(
			of: ScopeGenerator.MockConstruction(instantiable: body.scope.instantiable, useMockInitializer: body.usesHandWrittenMock, builderTypesDeclaredEscaping: []),
			childProperties: body.callsInConfigurationOrder.map { body.items[Int(body.calls[$0].spot)].property },
		)
	}

	/// A body the walk is in.
	private struct Visit {
		let body: Int
		let isBeneathCut: Bool
		/// The property the body is first built as; `nil` for a root, which has no configuration.
		var property: Property?
		var parentConcreteType: String?
		var next = 0
		var order = 0
	}

	/// The members the configuration of the body at `index` holds for what it builds, in build order.
	private static func members(of index: Int, in module: TypeBodies, places: MockTypePlaces, sendsArgumentsToActor: Bool) -> [MockLowering.ConfigurationRecord.ChildFieldSource] {
		let body = module.bodies[index]
		return body.callsInConfigurationOrder.compactMap { call in
			let called = body.calls[call]
			guard !places.calls[index][call].isCut || places.calls[index][call].hasUnreadMember else { return nil }
			let built = module.bodies[Int(called.body)]
			let property = body.items[Int(called.spot)].property
			switch built.mockConstruction.override {
			case .closure, .configuration:
				break
			case .none, .overridesOfCalledMock, .closureInPlaceOfCall:
				return built.memberOverridingCall(named: body.name(of: property), isSendable: body.requiresSendableOverride(ofMockCalledAt: Int32(call))).map { .spelled($0) }
			}
			return .built(
				bindingName: body.name(of: property),
				hasConfiguration: built.mockConstruction.hasConfiguration,
				requiresSendable: body.requiresSendableOverride(ofMockCalledAt: Int32(call)) || sendsArgumentsToActor,
				concreteType: built.scope.instantiable.concreteInstantiable,
				builderParameters: MockLowering.BuilderParameters(of: built.scope.instantiable, usesMockInitializer: built.usesHandWrittenMock),
				propertyType: property.typeDescription,
			)
		}
	}

	private static func record(of visit: Visit, builtAs property: Property, in module: TypeBodies, places: MockTypePlaces, handWrittenMockDefaultParameters: [TypeDescription: [ScopeGenerator.DefaultParameter]]) -> MockLowering.ConfigurationRecord {
		let body = module.bodies[visit.body]
		let instantiable = body.scope.instantiable
		let construction = ScopeGenerator.MockConstruction(instantiable: instantiable, useMockInitializer: body.usesHandWrittenMock, builderTypesDeclaredEscaping: [])
		let handWrittenDefaults = handWrittenMockDefaultParameters[instantiable.concreteInstantiable, default: []]
		let fieldLabels = Set(body.mockConstruction.fieldArguments.map(\.argument.label))
		var record = MockLowering.ConfigurationRecord(
			concreteType: instantiable.concreteInstantiable,
			usesMockInitializer: body.usesHandWrittenMock,
			childFieldSources: members(of: visit.body, in: module, places: places, sendsArgumentsToActor: body.sendsArgumentsToActor),
			builderParameters: MockLowering.BuilderParameters(of: instantiable, usesMockInitializer: body.usesHandWrittenMock),
			defaultFields: construction.defaultParameters.filter { fieldLabels.contains($0.label) }.map { MockLowering.DefaultField(of: $0, handWrittenMockDefaultParameters: handWrittenDefaults) },
		)
		record.fulfillers = FulfillerImports.Fulfiller.fulfillers(
			building: instantiable,
			forPropertyOfType: property.typeDescription.asInstantiatedType,
			callingHandWrittenMock: !handWrittenDefaults.isEmpty,
		)
		record.oneWayConstruction = MockLowering.OneWayConstruction(
			property: property,
			construction: construction,
			childProperties: body.callsInConfigurationOrder.map { body.items[Int(body.calls[$0].spot)].property },
			parentConcreteType: visit.parentConcreteType,
			isBeneathCycleEdge: visit.isBeneathCut,
			walkOrder: visit.order,
		)
		return record
	}
}
