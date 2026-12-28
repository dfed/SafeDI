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

extension MockTypeConfigurations {
	/// The members of a public configuration, or of a public mock's `SafeDIOverrides`, for what the body at `index` builds,
	/// in build order.
	/// - Parameter tellingWhetherSet: What the mock builds with its own override first, where the members are its overrides.
	static func publicMembers(of index: Int, in module: TypeBodies, places: MockTypePlaces, tellingWhetherSet: MockOverridesBeforePassedValues? = nil) -> [MockLowering.PublicConstructionRecord.ChildMember] {
		let body = module.bodies[index]
		return body.callsInConfigurationOrder.compactMap { call in
			let called = body.calls[call]
			guard !places.calls[index][call].isCut else { return nil }
			let built = module.bodies[Int(called.body)]
			let instantiable = built.scope.instantiable
			let property = body.items[Int(called.spot)].property
			let propertyBeforePassedValue = tellingWhetherSet?.contains(call, ofBody: index) == true ? property : nil
			switch built.mockConstruction.override {
			case .closure, .configuration:
				break
			case .none, .overridesOfCalledMock, .closureInPlaceOfCall:
				return built.memberOverridingCall(named: body.name(of: property), isSendable: body.requiresSendableOverride(ofMockCalledAt: Int32(call)), tellsWhetherSet: propertyBeforePassedValue != nil).map { member in
					MockLowering.PublicConstructionRecord.ChildMember(
						name: member.name,
						propertyBeforePassedValue: propertyBeforePassedValue,
						concreteType: instantiable.concreteInstantiable,
						source: .calledMockOverrides(typeSource: member.typeSource, defaultValue: member.defaultValue, sendableForm: member.sendableForm),
					)
				}
			}
			// Only a member without a configuration reads the builder's type, which grows with the called type's initializer.
			let hasConfiguration = built.mockConstruction.hasConfiguration
			return MockLowering.PublicConstructionRecord.ChildMember(
				name: body.name(of: property),
				propertyBeforePassedValue: propertyBeforePassedValue,
				concreteType: instantiable.concreteInstantiable,
				source: .built(
					isConfigured: hasConfiguration,
					builderClosureType: hasConfiguration ? "" : MockLowering.BuilderParameters(of: instantiable, usesMockInitializer: built.usesHandWrittenMock)
						.closureType(returning: property.typeDescription.asInstantiatedTypeSpelledAsDeclared.asSource),
					requiresSendable: body.requiresSendableOverride(at: Int32(call)),
					accessTypes: hasConfiguration ? [] : (instantiable.initializer?.arguments ?? []).map(\.typeDescription) + [property.typeDescription.asInstantiatedType],
				),
			)
		}
	}

	/// The construction function a public mock calls to build the type of the body at `index`, whose configuration `record` is.
	///
	/// A type is recorded wherever a public mock builds it, also where nothing overrides it: the mock calls the function
	/// there too.
	/// - Parameter tellsWhetherSet: Whether the type's configuration tells whether a test set it.
	/// - Parameter describesConfiguration: Whether the type's configuration is declared from this construction, since a mock's
	///   overrides reach it.
	static func publicConstruction(recordedBy record: MockLowering.ConfigurationRecord, ofBody index: Int, describesConfiguration: Bool, in module: TypeBodies, places: MockTypePlaces, tellsWhetherSet: Bool) -> MockLowering.PublicConstructionRecord {
		let body = module.bodies[index]
		var construction = MockLowering.PublicConstructionRecord(
			building: body.scope.instantiable,
			usesMockInitializer: body.usesHandWrittenMock,
			childMembers: publicMembers(of: index, in: module, places: places),
			defaultFields: record.defaultFields,
		)
		construction.describesConfiguration = describesConfiguration
		construction.tellsWhetherSet = tellsWhetherSet
		construction.fulfillers = record.fulfillers
		return construction
	}
}

extension TypeBody {
	/// Whether the body is that of a public mock, whose configurations and functions its module's internal mocks don't share.
	var isPublicMockRoot: Bool {
		isRoot && scope.instantiable.generateMock == .public
	}
}
