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

extension TypeBody {
	/// Where a value that a body binds comes from. It is known where the value is bound, from what brings it there, and never
	/// worked out from a label and a type: a mock root binds one label for its own type and for types beneath it.
	enum ValueOrigin: Sendable {
		/// A dependency of the body's type is the value, so it is the nearest declaration to what the type builds.
		case declaredByType
		/// A dependency of the mocked type is the value, and `mock()` offers an override in front of it, for the types beneath.
		case declaredByTypeBehindOverride
		/// The mocked type is forwarded the value, and `mock()` takes an override in front of it for the types beneath. A type
		/// that renames the value as an optional (`TypeBody.ReadValue.isRenamedAsOptional`) names the forwarded one, and no
		/// other type reads it here.
		case declaredByTypeBesideOverride
		/// `mock()` takes the value for types beneath the mocked type, in front of the optional form the type is forwarded.
		case takenInFrontOfForwarded
		/// `mock()` offers the value as an override of what is received only if available, also inside a lazy wrapper.
		case overrideOfOnlyIfAvailable
		/// `mock()` takes the value for types beneath the mocked type, which require it.
		case takenForTypesBeneath
		/// `mock()` takes the value for the types beneath the mocked type that instantiate it, where nothing in the module
		/// builds it. It may hold another of the same label and type for those that receive it.
		case takenForInstantiatingType
		/// The mock makes the value for types beneath the mocked type.
		case madeForTypesBeneath

		/// Whether a test that sets the override of what is received only if available sets the value.
		var isOverride: Bool {
			switch self {
			case .declaredByTypeBehindOverride, .overrideOfOnlyIfAvailable: true
			case .declaredByType, .declaredByTypeBesideOverride, .takenInFrontOfForwarded, .takenForTypesBeneath, .takenForInstantiatingType, .madeForTypesBeneath: false
			}
		}

		/// Whether the value stands nearer to what the body's type builds than a declaration that the type reads from above.
		var isNearerThanReadsOfType: Bool {
			switch self {
			case .declaredByType, .declaredByTypeBehindOverride, .declaredByTypeBesideOverride, .takenInFrontOfForwarded: true
			case .overrideOfOnlyIfAvailable, .takenForTypesBeneath, .takenForInstantiatingType, .madeForTypesBeneath: false
			}
		}
	}

	/// Whether the root's mock offers an override of what is received only if available.
	var offersOverridesOfOnlyIfAvailable: Bool {
		originsOfValuesOfRoot.contains(where: \.isOverride)
	}

	/// Whether the body is a public mock's root. What a caller passes to it stands for what an app has above the mocked type.
	var isPublicMock: Bool {
		isRoot && scope.instantiable.generateMock == .public
	}

	/// Where the value `forwarded` holds at `position` comes from. What the initializer of a library’s own root takes counts as
	/// the type’s own: it holds a label once, or in forms that don’t give one another.
	func origin(ofForwarded position: Int32) -> ValueOrigin {
		originsOfValuesOfRoot.isEmpty ? .declaredByType : originsOfValuesOfRoot[Int(position)]
	}

	/// Whether the body's type instantiates the item at `spot` itself. What a mock root builds for types beneath its own stands
	/// above its type, and is no dependency it instantiates.
	func isInstantiatedByType(atSpot spot: Int32) -> Bool {
		let dependencies = scope.instantiable.dependencies
		let position = Int(items[Int(spot)].dependency)
		return dependencies.indices.contains(position) && dependencies[position].isInstantiated
	}

	/// Where the value that `answer` names comes from, where the body binds it.
	func origin(of answer: Answer) -> ValueOrigin? {
		switch answer {
		case let .item(index), let .made(index): items[Int(index)].origin
		case let .forwarded(position): origin(ofForwarded: position)
		case .row, .field, .handed, .level, .nothing, .notBoundYet: nil
		}
	}
}

/// Which value of a label a reader gets, where the types beneath a mock ask for the label in several forms. Everything that
/// decides it is here, the order in which a read tries the values a body binds (`valuesInOrder`), and beside it which reads made
/// only if available get `nil` because the tree needs the label in another form (`answersPinnedInTreesOfMocks(bodiesWithPinnableRows:)`).
/// Whether a `@Sendable` function may capture an override is another question (`MockUnprovidedValues`).
extension TypeBodies {
	/// The bindings of one label in the order a read of `value` tries them. An app's type binds a label once. A mock root may
	/// bind it in several forms, for the types beneath it that ask for each. What the root hands on comes first from a value
	/// that `mock()` takes for the types beneath in front of a forwarded one. Then comes what the root's type declares itself,
	/// as in an app. Then a read made only if available takes the override the mock offers for it, and not what the mock takes
	/// or makes for a type that requires the value. Then a read by value takes the binding of the value itself, and only
	/// without one the instance of a lazy wrapper, a `Sendable` one first where a `@Sendable` function reads it. Every such
	/// wrapper stands before the read.
	///
	/// What the mock makes for a type that receives it stands above the mocked type, so no value that the type is forwarded
	/// reaches it in an app. It takes the override alone where `mock()` offers one in front of a forwarded value. In a public
	/// mock a type that renames the value as an optional still gets the forwarded one there, as in 2.4.6.
	///
	/// `mock()` may take one value for the types that instantiate it, where nothing builds it, and hold another of the same
	/// label and type for those that receive it. Each reads its own.
	///
	/// A read past a type that instantiates the value only if available, where nothing builds it, finds an override of `mock()`
	/// alone. An argument of `mock()`, and what the mock makes for a type that names what fulfills it, stay above that type, as
	/// in an app, where the type’s own `nil` hides them. So does the override, for a type that renames the value as the
	/// optional the mocked type is forwarded: that one names the forwarded value.
	///
	/// A value that only an override gives (`TypeBody.ReadValue.isGivenOnlyByOverride`) finds the overrides alone. A type
	/// between the root and the one that hands the value on declares no value of the label that gives it: that one needs the
	/// label from above in another form, which such a declaration would hide, and SafeDI reports that before it writes code.
	func valuesInOrder(_ bindings: [Binding], for value: TypeBody.ReadValue, at spot: Int32, in body: TypeBody) -> [Binding] {
		var bindings = bindings
		if value.isGivenOnlyByOverride || value.passesUnprovided {
			let isRenamedPastOwnOptional = value.passesUnprovided && value.isRenamedAsOptional && bindings.contains { origin(of: $0, in: body) == .declaredByTypeBesideOverride }
			bindings = body.isRoot && !isRenamedPastOwnOptional ? bindings.filter { binding in
				switch origin(of: binding, in: body) {
				case .overrideOfOnlyIfAvailable: true
				case .declaredByType, .declaredByTypeBehindOverride, .declaredByTypeBesideOverride, .takenInFrontOfForwarded, .takenForTypesBeneath, .takenForInstantiatingType, .madeForTypesBeneath: false
				}
			} : []
		}
		// A library's own root binds a label once too, and a closure of a value apart from what the closure gives. Its values
		// are all its type's own, so only what a memo gives needs to be kept from the ranks.
		guard body.isRoot, body.labelsOfMemos.isEmpty, bindings.count > 1 else { return bindings }
		// A read by the root's own construction stands after its last item.
		let (isReadInSendableFunction, isHandedOn, standsAboveMockedType) = if body.items.indices.contains(Int(spot)), case let .built(built, _, _) = body.items[Int(spot)].kind {
			(bodies[Int(built)].isSendable, true, !body.isInstantiatedByType(atSpot: spot))
		} else {
			(false, false, false)
		}
		func isReceived(_ binding: Binding) -> Bool {
			switch binding {
			case let .item(item): !body.isInstantiatedByType(atSpot: item)
			case .forwarded: true
			}
		}
		func rank(_ binding: Binding) -> Int? {
			let (property, givenForm) = switch binding {
			case let .item(item): (body.items[Int(item)].boundProperty, Self.form(of: value, givenBy: body.items[Int(item)].boundProperty))
			case let .forwarded(position): (body.forwarded[Int(position)], Self.form(of: value, givenByForwarded: position, in: body))
			}
			guard let form = givenForm else { return nil }
			let isWrapper = form.contains(.isLazy)
			let rankOfWrapper = property.propertyType.isSendable == isReadInSendableFunction ? 5 : 6
			return switch origin(of: binding, in: body) {
			case .takenInFrontOfForwarded: isHandedOn ? 0 : 1
			// An app’s type that is received stands beside the mocked type, and reads none of what that type declares. The mock
			// hands it such a value only where it holds no other for the types above.
			case .declaredByType: standsAboveMockedType && !isReceived(binding) ? 7 : 1
			// The override alone is bound beside it, but for an instance that a lazy wrapper gives.
			case .declaredByTypeBehindOverride: standsAboveMockedType ? 7 : 1
			case .declaredByTypeBesideOverride: value.isRenamedAsOptional && (body.isPublicMock || !standsAboveMockedType) ? 0 : nil
			case .overrideOfOnlyIfAvailable: isWrapper ? rankOfWrapper : 2
			case .takenForInstantiatingType: isWrapper ? rankOfWrapper : value.isTakenForItself ? 0 : 4
			case .takenForTypesBeneath, .madeForTypesBeneath: isWrapper ? rankOfWrapper : 3
			}
		}
		return (0...7).flatMap { sought in bindings.filter { rank($0) == sought } }
	}

	/// By root, the values of the overrides that its mock offers for what is received only if available and that a type beneath
	/// reads under a rename. A read that a nearer declaration answers, also one of what nothing in the module builds, and one
	/// beneath a type that needs the label in another form, don’t count, nor does an override that the mock offers under the
	/// label itself, as no type asks for the label as another type. The work grows with the bodies’ dependencies and reads and
	/// what their calls hand.
	func overridesReadUnderRename() -> [Int: Set<Property>] {
		var isRead = Set(bodies.indices.lazy.flatMap { index in rowsRenamed(by: bodies[index]).map { RowOfBody(body: index, row: $0) } })
		var steps = bodies.reduce(0) { $0 + $1.reads.count }
		guard !isRead.isEmpty else {
			GenerationWork.record(steps, by: .answeringReadsFromAbove)
			return [:]
		}
		var callersByRow = [RowOfBody: [RowOfBody]]()
		var overridesByRow = [RowOfBody: [(root: Int, value: Property)]]()
		for index in bodies.indices {
			let body = bodies[index]
			let dependencies = body.scope.instantiable.dependencies
			let neededByType = neededFromAbove(by: body)
			let namesOfOverrides = namesOfOverrides(ofRoot: body)
			steps += dependencies.count + namesOfOverrides.count
			for call in body.calls {
				steps += call.answers.count
				for (row, answer) in call.answers.enumerated() {
					let called = RowOfBody(body: Int(call.body), row: row)
					let held = values[Int(bodies[called.body].rows[row].value)]
					guard !held.passesUnprovided, !Self.isHidden(held, by: neededByType) else { continue }
					if case let .row(above) = answer {
						callersByRow[called, default: []].append(RowOfBody(body: index, row: Int(above)))
					} else if body.isRoot, [.overrideOfOnlyIfAvailable, .declaredByTypeBehindOverride].contains(body.origin(of: answer)), namesOfOverrides[held.property.instanceOrValue, default: held.property.label] != held.property.label {
						let value = held.property
						overridesByRow[called, default: []].append((index, value.instanceOrValue))
					}
				}
			}
		}
		var pending = Array(isRead)
		var overridesRead = [Int: Set<Property>]()
		while let row = pending.popLast() {
			steps += 1
			for (root, value) in overridesByRow[row, default: []] {
				overridesRead[root, default: []].insert(value)
			}
			pending += callersByRow[row, default: []].filter { isRead.insert($0).inserted }
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
		return overridesRead
	}

	/// The name that a mock's root binds each override of what is received only if available under, by the value, also for one
	/// that types read inside a lazy wrapper, whose own name says nothing of the override's; empty for every other body. The
	/// work grows with what the root binds.
	private func namesOfOverrides(ofRoot body: TypeBody) -> [Property: String] {
		guard body.isRoot, body.offersOverridesOfOnlyIfAvailable else { return [:] }
		var names = [Property: String]()
		for (position, value) in body.forwarded.enumerated() where !value.propertyType.isLazilyInstantiated && body.origin(ofForwarded: Int32(position)) == .overrideOfOnlyIfAvailable {
			names[value.asUnwrappedProperty] = body.name(ofForwarded: position, isHandedOn: true)
		}
		return names
	}

	/// The rows of `body` that its type reads under a rename: none where the body is a call of another module’s type, whose
	/// module settles what that type reads. The work grows with what the body reads.
	private func rowsRenamed(by body: TypeBody) -> [Int] {
		guard case .type = body.kind else { return [] }
		let dependencies = body.scope.instantiable.dependencies
		return body.reads.compactMap { read in
			guard case let .row(row) = read.answer, !values[Int(read.value)].isUnprovidedInSendableFunction, dependencies.indices.contains(Int(read.dependency)), case .aliased = dependencies[Int(read.dependency)].source else { return nil }
			return Int(row)
		}
	}

	private func origin(of binding: Binding, in body: TypeBody) -> TypeBody.ValueOrigin {
		switch binding {
		case let .item(item): body.items[Int(item)].origin
		case let .forwarded(position): body.origin(ofForwarded: position)
		}
	}

	/// The reads that a mock’s root answers with the instance of a lazy wrapper, and not with what the mocked type is forwarded
	/// under the label. An app builds a type that the mocked type receives above it, where the one declaration of the label is
	/// the wrapper that something in the received type’s tree requires, and everything else in that tree reads its instance.
	/// What the mocked type is forwarded stands beneath that, so it reaches the tree only where nothing there requires a wrapper.
	///
	/// The work grows with what the roots of the mocks hand to the types they build for the mocked type to receive.
	func instancesOfWrappersRequiredBesideThem() -> [(root: Int, call: Int, row: Int, wrapper: TypeBody.Answer, form: ReadForm)] {
		var steps = 0
		defer { GenerationWork.record(steps, by: .answeringReadsFromAbove) }
		var instances = [(root: Int, call: Int, row: Int, wrapper: TypeBody.Answer, form: ReadForm)]()
		for root in roots where !bodies[root].forwarded.isEmpty {
			let body = bodies[root]
			for (index, call) in body.calls.enumerated() where !body.isInstantiatedByType(atSpot: call.spot) {
				steps += call.answers.count
				let rows = bodies[Int(call.body)].rows
				var wrappersByInstance = [Property: (answer: TypeBody.Answer, property: Property)]()
				for (row, answer) in call.answers.enumerated() where rows[row].isRequired {
					let property = values[Int(rows[row].value)].property
					if let instanceType = property.typeDescription.lazilyInstantiatedInstanceType, body.origin(of: answer)?.isNearerThanReadsOfType == false {
						wrappersByInstance[Property(label: property.label, typeDescription: instanceType)] = (answer, property)
					}
				}
				guard !wrappersByInstance.isEmpty else { continue }
				for (row, answer) in call.answers.enumerated() {
					let value = values[Int(rows[row].value)]
					guard case .forwarded = answer, body.origin(of: answer) == .declaredByType,
					      let wrapper = wrappersByInstance[value.property],
					      let form = Self.form(of: value, givenBy: wrapper.property)
					else { continue }
					instances.append((root, index, row, wrapper.answer, form))
				}
			}
		}
		return instances
	}

	/// What a mock makes for a type that requires it and also offers an override of, since another type declares a value of the
	/// label that nothing in the module builds: for each type that receives the value only if available, not beneath such a
	/// declaration, the call of the root that hands it and the item that makes it. An app gives such a type the value made, so
	/// the mock does wherever no test sets the override. A type that receives the value in a lazy wrapper keeps the override alone: a
	/// value made in that wrapper is of the same property and answers the type by itself, and an app gives it nothing of a value made
	/// in the other wrapper.
	///
	/// The work grows with the items of the roots whose mocks offer such an override and with what their calls hand.
	func valuesMadeBehindOverrides() -> [(root: Int, call: Int, row: Int, item: Int32, override: Int32)] {
		var steps = 0
		defer { GenerationWork.record(steps, by: .answeringReadsFromAbove) }
		var handed = [(root: Int, call: Int, row: Int, item: Int32, override: Int32)]()
		for root in roots where bodies[root].offersOverridesOfOnlyIfAvailable {
			let body = bodies[root]
			steps += body.items.count
			var itemsByValue = [Property: Int32]()
			for (index, item) in body.items.enumerated() where item.origin == .madeForTypesBeneath && !item.property.typeDescription.isOptional && itemsByValue[item.property.instanceOrValue] == nil {
				itemsByValue[item.property.instanceOrValue] = Int32(index)
			}
			guard !itemsByValue.isEmpty else { continue }
			for (index, call) in body.calls.enumerated() {
				steps += call.answers.count
				for (row, (held, answer)) in zip(bodies[Int(call.body)].rows, call.answers).enumerated() {
					let value = values[Int(held.value)]
					guard !held.isRequired, !held.readers.contains(.declaring), !isUnprovided(held),
					      case let .forwarded(override) = answer, body.origin(of: answer) == .overrideOfOnlyIfAvailable,
					      value.property.typeDescription.unwrapped.lazilyInstantiatedInstanceType == nil,
					      let item = itemsByValue[value.property.instanceOrValue], item < call.spot
					else { continue }
					handed.append((root, index, row, item, override))
				}
			}
		}
		return handed
	}

	/// Whether a type that needs `needed` from above, by label, has no value to give a read of `value` that is further out.
	static func isHidden(_ value: TypeBody.ReadValue, by needed: [String: [TypeBody.ReadValue]]) -> Bool {
		needed[value.property.label, default: []].contains { form(of: value, givenBy: $0.property) == nil && form(of: $0, givenBy: value.property) == nil }
	}

	/// Whether what a type declares, `declared` by label, hides `value` from above it and gives it in no form.
	static func isHidden(_ value: TypeBody.ReadValue, byDeclarations declared: [String: [Property]]) -> Bool {
		declared[value.property.label]?.allSatisfy { form(of: value, givenBy: $0) == nil } == true
	}

	/// What the type of `body` itself needs from above, by label.
	func neededFromAbove(by body: TypeBody) -> [String: [TypeBody.ReadValue]] {
		[String: [TypeBody.ReadValue]](grouping: body.scope.instantiable.dependencies.compactMap { dependency in
			switch dependency.source {
			case .received(onlyIfAvailable: false):
				dependency.property
			case let .aliased(fulfillingProperty, _, onlyIfAvailable: false):
				fulfillingProperty
			case .received(onlyIfAvailable: true), .aliased(_, _, onlyIfAvailable: true), .instantiated, .forwarded:
				nil
			}
		}.map { TypeBody.ReadValue(property: $0.asUnwrappedProperty, acceptsOptional: $0.typeDescription.isOptional) }, by: \.property.label)
	}
}

/// A row of a body, by the body's index and the row's.
struct RowOfBody: Hashable, Sendable {
	let body: Int
	let row: Int
}

extension Dependency {
	/// Whether `value`, which a mock binds under the dependency’s label, is the dependency. What a type receives or
	/// instantiates only if available declares no value: the mock offers an override for it, and a value of its unwrapped
	/// type is one that a type beneath requires.
	func declares(_ value: Property) -> Bool {
		let isOnlyIfAvailable = switch source {
		case .received(onlyIfAvailable: true): true
		case .received(onlyIfAvailable: false), .aliased, .forwarded, .instantiated: isInstantiatedOnlyIfAvailable
		}
		return property == value || !isOnlyIfAvailable && property.asUnwrappedProperty == value.asUnwrappedProperty
	}
}

extension Property {
	/// The property itself, or where it is a lazy wrapper the instance it holds, its type unwrapped.
	var instanceOrValue: Property {
		Property(label: label, typeDescription: typeDescription.lazilyInstantiatedInstanceType ?? typeDescription).asUnwrappedProperty
	}
}
